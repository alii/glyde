import gleam/dict.{type Dict}
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/set
import glyde/rest/route.{type Route}

pub type Ticket {
  Ticket(Int)
}

pub type Input {
  Submit(ticket: Ticket, route: Route)
  Retry(ticket: Ticket, route: Route)
  Settled(ticket: Ticket, outcome: Outcome)
  Abandoned(ticket: Ticket)
  Tick
}

pub type Outcome {
  Learned(counters: Counters)
  Throttled(retry_after_ms: Int, scope: Scope, bucket: Option(String))
  Rejected(why: RejectedWhy)
  Opaque
}

pub type RejectedWhy {
  Unauthorized
  Forbidden
}

pub type Counters {
  Counters(
    bucket: Option(String),
    limit: Option(Int),
    remaining: Option(Int),
    reset_after_ms: Option(Int),
  )
}

pub type Scope {
  UserScope
  SharedScope
  GlobalScope
}

pub type Output {
  Send(ticket: Ticket)
  Refuse(ticket: Ticket, why: Refusal)
  Wake(in_ms: Int)
  Note(notice: Notice)
}

pub type Refusal {
  InvalidBudgetSpent
  Backlogged
  DuplicateTicket
}

pub type Notice {
  BucketLearned(route_key: String, bucket: String)
  GloballyFrozen(for_ms: Int)
  InvalidBudgetLow(remaining: Int)
  SharedThrottle(bucket: Option(String), for_ms: Int)
}

pub type Limits {
  Limits(global_per_second: Int, invalid_budget: Int, max_pending: Int)
}

pub opaque type Limiter {
  Limiter(
    limits: Limits,
    hashes: Dict(String, String),
    buckets: Dict(String, Bucket),
    pending: List(Pending),
    inflight: Dict(Ticket, Inflight),
    global: Global,
    invalid: Invalid,
  )
}

type Pending {
  Pending(ticket: Ticket, route: Route)
}

type Inflight {
  Unbounded
  Counted(route_key: String, major_key: String, bucket: String)
}

type Bucket {
  Bucket(
    remaining: Remaining,
    reset_at_ms: Int,
    spent_since_report: Int,
    in_flight: Int,
    parked_until_ms: Int,
  )
}

type Remaining {
  Unknown
  Known(Int)
}

type Global {
  Ready
  Spent(used: Int, until_ms: Int)
  Frozen(until_ms: Int)
}

type Invalid {
  Invalid(count: Int, window_ends_at_ms: Int)
}

type Readiness {
  ReadyNow
  ReadyAt(ms: Int)
  Blocked
}

const global_window_ms: Int = 1000

const invalid_window_ms: Int = 600_000

pub fn defaults() -> Limits {
  Limits(global_per_second: 50, invalid_budget: 9000, max_pending: 512)
}

pub fn new(limits: Limits) -> Limiter {
  Limiter(
    limits:,
    hashes: dict.new(),
    buckets: dict.new(),
    pending: [],
    inflight: dict.new(),
    global: Ready,
    invalid: Invalid(count: 0, window_ends_at_ms: 0),
  )
}

pub fn step(
  limiter: Limiter,
  now_ms now_ms: Int,
  input input: Input,
) -> #(Limiter, List(Output)) {
  let #(limiter, caused) = apply(limiter, now_ms, input)
  let #(limiter, sent) = pump(limiter, now_ms)
  let limiter = prune(limiter, now_ms)
  let woken = case wake_after(limiter, now_ms) {
    Some(in_ms) -> [Wake(in_ms)]
    None -> []
  }
  #(limiter, list.flatten([caused, sent, woken]))
}

pub fn wake_after(limiter: Limiter, now_ms now_ms: Int) -> Option(Int) {
  limiter.pending
  |> list.filter_map(fn(entry) {
    case readiness(limiter, now_ms, entry.route) {
      ReadyNow -> Ok(now_ms)
      ReadyAt(at) -> Ok(at)
      Blocked -> Error(Nil)
    }
  })
  |> list.reduce(int.min)
  |> option.from_result
  |> option.map(fn(at) { int.max(at - now_ms, 0) })
}

fn apply(
  limiter: Limiter,
  now_ms: Int,
  input: Input,
) -> #(Limiter, List(Output)) {
  case input {
    Submit(ticket:, route:) -> enqueue(limiter, ticket, route, False)
    Retry(ticket:, route:) -> enqueue(limiter, ticket, route, True)
    Settled(ticket:, outcome:) -> settle(limiter, now_ms, ticket, outcome)
    Abandoned(ticket:) -> #(abandon(limiter, ticket), [])
    Tick -> #(limiter, [])
  }
}

fn enqueue(
  limiter: Limiter,
  ticket: Ticket,
  on: Route,
  front: Bool,
) -> #(Limiter, List(Output)) {
  case
    dict.has_key(limiter.inflight, ticket)
    || list.any(limiter.pending, fn(entry) { entry.ticket == ticket }),
    list.length(limiter.pending) >= limiter.limits.max_pending
  {
    True, _ -> #(limiter, [Refuse(ticket, DuplicateTicket)])
    _, True -> #(limiter, [Refuse(ticket, Backlogged)])
    _, _ -> {
      let entry = Pending(ticket:, route: on)
      let pending = case front {
        True -> [entry, ..limiter.pending]
        False -> list.append(limiter.pending, [entry])
      }
      #(Limiter(..limiter, pending:), [])
    }
  }
}

fn settle(
  limiter: Limiter,
  now_ms: Int,
  ticket: Ticket,
  outcome: Outcome,
) -> #(Limiter, List(Output)) {
  case dict.get(limiter.inflight, ticket) {
    Error(Nil) -> #(limiter, [])
    Ok(entry) -> {
      let limiter =
        Limiter(..limiter, inflight: dict.delete(limiter.inflight, ticket))
        |> release(entry)
      case outcome {
        Learned(counters) -> learn(limiter, now_ms, entry, counters)
        Throttled(retry_after_ms:, scope:, bucket:) ->
          throttle(limiter, now_ms, entry, retry_after_ms, scope, bucket)
        Rejected(_) -> count_invalid(limiter, now_ms)
        Opaque -> #(limiter, [])
      }
    }
  }
}

fn release(limiter: Limiter, entry: Inflight) -> Limiter {
  case entry {
    Unbounded -> limiter
    Counted(bucket:, ..) ->
      update_bucket(limiter, bucket, fn(bucket) {
        Bucket(..bucket, in_flight: int.max(bucket.in_flight - 1, 0))
      })
  }
}

fn abandon(limiter: Limiter, ticket: Ticket) -> Limiter {
  case dict.get(limiter.inflight, ticket) {
    Ok(entry) ->
      Limiter(
        ..limiter,
        inflight: dict.delete(limiter.inflight, ticket),
        global: case entry {
          Counted(..) -> refund(limiter.global)
          Unbounded -> limiter.global
        },
      )
      |> release(entry)

    Error(Nil) ->
      Limiter(
        ..limiter,
        pending: list.filter(limiter.pending, fn(entry) {
          entry.ticket != ticket
        }),
      )
  }
}

fn learn(
  limiter: Limiter,
  now_ms: Int,
  entry: Inflight,
  counters: Counters,
) -> #(Limiter, List(Output)) {
  case entry {
    Unbounded -> #(limiter, [])
    Counted(route_key:, major_key:, bucket:) -> {
      let #(limiter, notes) = case counters.bucket {
        Some(hash) -> remember(limiter, route_key, hash)
        None -> #(limiter, [])
      }
      let key = settled_key(limiter, route_key, major_key, bucket)
      let limiter =
        update_bucket(limiter, key, settled_bucket(_, now_ms, counters))
      #(limiter, notes)
    }
  }
}

fn settled_key(
  limiter: Limiter,
  route_key: String,
  major_key: String,
  sent_under: String,
) -> String {
  case dict.get(limiter.hashes, route_key) {
    Ok(hash) -> route.compose_key(hash, major_key)
    Error(Nil) -> sent_under
  }
}

fn settled_reset(bucket: Bucket, now_ms: Int, counters: Counters) -> Int {
  case counters.reset_after_ms {
    Some(ms) -> int.max(bucket.reset_at_ms, now_ms + ms)
    None -> bucket.reset_at_ms
  }
}

fn settled_bucket(bucket: Bucket, now_ms: Int, counters: Counters) -> Bucket {
  let #(remaining, spent_since_report) =
    settled_counts(bucket, now_ms, counters)
  Bucket(
    ..bucket,
    remaining:,
    spent_since_report:,
    reset_at_ms: settled_reset(bucket, now_ms, counters),
  )
}

fn settled_counts(
  bucket: Bucket,
  now_ms: Int,
  counters: Counters,
) -> #(Remaining, Int) {
  case counters.limit == Some(0), counters.remaining {
    True, _ -> #(Known(0), bucket.in_flight)
    False, None -> #(bucket.remaining, bucket.spent_since_report)
    False, Some(reported) -> #(
      case bucket.remaining, now_ms >= bucket.reset_at_ms {
        Unknown, _ -> Known(reported)
        Known(_), True -> Known(reported)
        Known(held), False -> Known(int.min(reported, held))
      },
      bucket.in_flight,
    )
  }
}

fn throttle(
  limiter: Limiter,
  now_ms: Int,
  entry: Inflight,
  retry_after_ms: Int,
  scope: Scope,
  bucket: Option(String),
) -> #(Limiter, List(Output)) {
  let #(limiter, budget_notes) = case scope {
    SharedScope -> #(limiter, [])
    UserScope | GlobalScope -> count_invalid(limiter, now_ms)
  }

  let #(limiter, learned_notes) = case bucket, entry {
    Some(hash), Counted(route_key:, ..) -> remember(limiter, route_key, hash)
    _, _ -> #(limiter, [])
  }

  let #(limiter, notes) = case scope {
    GlobalScope -> #(
      Limiter(
        ..limiter,
        global: freeze_until(limiter.global, now_ms + retry_after_ms),
      ),
      [Note(GloballyFrozen(retry_after_ms))],
    )

    SharedScope -> #(park(limiter, now_ms, entry, retry_after_ms), [
      Note(SharedThrottle(bucket:, for_ms: retry_after_ms)),
    ])

    UserScope -> #(user_throttle(limiter, now_ms, entry, retry_after_ms), [])
  }

  #(limiter, list.flatten([budget_notes, learned_notes, notes]))
}

fn freeze_until(global: Global, at_ms: Int) -> Global {
  case global {
    Frozen(until_ms) -> Frozen(int.max(until_ms, at_ms))
    Ready | Spent(..) -> Frozen(at_ms)
  }
}

fn user_throttle(
  limiter: Limiter,
  now_ms: Int,
  entry: Inflight,
  retry_after_ms: Int,
) -> Limiter {
  case entry {
    Unbounded -> limiter
    Counted(route_key:, major_key:, bucket:) -> {
      let key = settled_key(limiter, route_key, major_key, bucket)
      case spare_quota(bucket_at(limiter, key)) > 0 {
        True -> park(limiter, now_ms, entry, retry_after_ms)
        False ->
          update_bucket(limiter, key, fn(bucket) {
            Bucket(
              ..bucket,
              remaining: Known(0),
              reset_at_ms: int.max(bucket.reset_at_ms, now_ms + retry_after_ms),
            )
          })
      }
    }
  }
}

fn spare_quota(bucket: Bucket) -> Int {
  case bucket.remaining {
    Unknown -> 0
    Known(left) -> int.max(left - bucket.spent_since_report, 0)
  }
}

fn park(
  limiter: Limiter,
  now_ms: Int,
  entry: Inflight,
  for_ms: Int,
) -> Limiter {
  case entry {
    Unbounded -> limiter
    Counted(route_key:, major_key:, bucket:) ->
      update_bucket(
        limiter,
        settled_key(limiter, route_key, major_key, bucket),
        fn(bucket) {
          Bucket(
            ..bucket,
            parked_until_ms: int.max(bucket.parked_until_ms, now_ms + for_ms),
          )
        },
      )
  }
}

fn remember(
  limiter: Limiter,
  route_key: String,
  hash: String,
) -> #(Limiter, List(Output)) {
  let changed = dict.get(limiter.hashes, route_key) != Ok(hash)
  let limiter =
    Limiter(..limiter, hashes: dict.insert(limiter.hashes, route_key, hash))
  case changed {
    True -> #(limiter, [Note(BucketLearned(route_key:, bucket: hash))])
    False -> #(limiter, [])
  }
}

fn count_invalid(limiter: Limiter, now_ms: Int) -> #(Limiter, List(Output)) {
  let Invalid(count:, window_ends_at_ms:) = limiter.invalid
  let invalid = case now_ms >= window_ends_at_ms {
    True -> Invalid(count: 1, window_ends_at_ms: now_ms + invalid_window_ms)
    False -> Invalid(count: count + 1, window_ends_at_ms:)
  }
  let before = budget_left(limiter, now_ms)
  let after = int.max(limiter.limits.invalid_budget - invalid.count, 0)
  let mark = limiter.limits.invalid_budget / 10
  let notes = case after <= mark && before > mark {
    True -> [Note(InvalidBudgetLow(after))]
    False -> []
  }
  #(Limiter(..limiter, invalid:), notes)
}

fn budget_left(limiter: Limiter, now_ms: Int) -> Int {
  let Invalid(count:, window_ends_at_ms:) = limiter.invalid
  case now_ms >= window_ends_at_ms {
    True -> limiter.limits.invalid_budget
    False -> int.max(limiter.limits.invalid_budget - count, 0)
  }
}

fn spent_budget(limiter: Limiter, now_ms: Int) -> Bool {
  budget_left(limiter, now_ms) == 0
}

fn pump(limiter: Limiter, now_ms: Int) -> #(Limiter, List(Output)) {
  case spent_budget(limiter, now_ms) {
    True -> #(
      Limiter(..limiter, pending: []),
      list.map(limiter.pending, fn(entry) {
        Refuse(entry.ticket, InvalidBudgetSpent)
      }),
    )
    False -> walk(limiter, now_ms, limiter.pending, [], [])
  }
}

fn walk(
  limiter: Limiter,
  now_ms: Int,
  queue: List(Pending),
  waiting: List(Pending),
  sent: List(Output),
) -> #(Limiter, List(Output)) {
  case queue {
    [] -> #(
      Limiter(..limiter, pending: list.reverse(waiting)),
      list.reverse(sent),
    )
    [entry, ..rest] ->
      case readiness(limiter, now_ms, entry.route) {
        ReadyNow ->
          walk(commit(limiter, now_ms, entry), now_ms, rest, waiting, [
            Send(entry.ticket),
            ..sent
          ])
        ReadyAt(_) | Blocked ->
          walk(limiter, now_ms, rest, [entry, ..waiting], sent)
      }
  }
}

fn commit(limiter: Limiter, now_ms: Int, entry: Pending) -> Limiter {
  case route.unbound(entry.route) {
    True ->
      Limiter(
        ..limiter,
        inflight: dict.insert(limiter.inflight, entry.ticket, Unbounded),
      )

    False -> {
      let key = bucket_key(limiter, entry.route, now_ms)
      let limiter =
        update_bucket(limiter, key, fn(bucket) {
          Bucket(
            ..bucket,
            spent_since_report: bucket.spent_since_report + 1,
            in_flight: bucket.in_flight + 1,
          )
        })

      Limiter(
        ..limiter,
        global: spend_global(limiter.global, now_ms),
        inflight: dict.insert(
          limiter.inflight,
          entry.ticket,
          Counted(
            route_key: route.route_key(entry.route, now_ms),
            major_key: route.major_key(entry.route),
            bucket: key,
          ),
        ),
      )
    }
  }
}

fn spend_global(global: Global, now_ms: Int) -> Global {
  case global {
    Spent(used:, until_ms:) if now_ms < until_ms ->
      Spent(used: used + 1, until_ms:)
    _ -> Spent(used: 1, until_ms: now_ms + global_window_ms)
  }
}

fn refund(global: Global) -> Global {
  case global {
    Spent(used:, until_ms:) -> Spent(used: int.max(used - 1, 0), until_ms:)
    Ready | Frozen(_) -> global
  }
}

fn readiness(limiter: Limiter, now_ms: Int, on: Route) -> Readiness {
  later(
    bucket_readiness(limiter, now_ms, on),
    global_readiness(limiter, now_ms, on),
  )
}

fn bucket_readiness(limiter: Limiter, now_ms: Int, on: Route) -> Readiness {
  case route.unbound(on) {
    True -> ReadyNow
    False -> allows(bucket_at(limiter, bucket_key(limiter, on, now_ms)), now_ms)
  }
}

fn allows(bucket: Bucket, now_ms: Int) -> Readiness {
  let parked = case now_ms < bucket.parked_until_ms {
    True -> ReadyAt(bucket.parked_until_ms)
    False -> ReadyNow
  }
  let quota = case bucket.remaining, now_ms >= bucket.reset_at_ms {
    Unknown, _ | Known(_), True ->
      case bucket.in_flight {
        0 -> ReadyNow
        _ -> Blocked
      }
    Known(_), False ->
      case spare_quota(bucket) > 0 {
        True -> ReadyNow
        False -> ReadyAt(bucket.reset_at_ms)
      }
  }
  later(parked, quota)
}

fn global_readiness(limiter: Limiter, now_ms: Int, on: Route) -> Readiness {
  case limiter.global {
    Frozen(until_ms) if now_ms < until_ms -> ReadyAt(until_ms)
    _ ->
      case route.unbound(on), limiter.global {
        True, _ -> ReadyNow
        False, Spent(used:, until_ms:)
          if used >= limiter.limits.global_per_second && now_ms < until_ms
        -> ReadyAt(until_ms)
        False, _ -> ReadyNow
      }
  }
}

fn later(one: Readiness, other: Readiness) -> Readiness {
  case one, other {
    Blocked, _ | _, Blocked -> Blocked
    ReadyAt(one), ReadyAt(other) -> ReadyAt(int.max(one, other))
    ReadyAt(at), ReadyNow | ReadyNow, ReadyAt(at) -> ReadyAt(at)
    ReadyNow, ReadyNow -> ReadyNow
  }
}

fn bucket_key(limiter: Limiter, on: Route, now_ms: Int) -> String {
  case dict.get(limiter.hashes, route.route_key(on, now_ms)) {
    Ok(hash) -> route.compose_key(hash, route.major_key(on))
    Error(Nil) -> route.key(on, now_ms)
  }
}

fn bucket_at(limiter: Limiter, key: String) -> Bucket {
  case dict.get(limiter.buckets, key) {
    Ok(bucket) -> bucket
    Error(Nil) ->
      Bucket(
        remaining: Unknown,
        reset_at_ms: 0,
        spent_since_report: 0,
        in_flight: 0,
        parked_until_ms: 0,
      )
  }
}

fn update_bucket(
  limiter: Limiter,
  key: String,
  change: fn(Bucket) -> Bucket,
) -> Limiter {
  Limiter(
    ..limiter,
    buckets: dict.insert(limiter.buckets, key, change(bucket_at(limiter, key))),
  )
}

fn prune(limiter: Limiter, now_ms: Int) -> Limiter {
  let wanted =
    limiter.pending
    |> list.map(fn(entry) { bucket_key(limiter, entry.route, now_ms) })
    |> set.from_list

  let buckets =
    dict.filter(limiter.buckets, fn(key, bucket) {
      bucket.in_flight > 0
      || now_ms < bucket.reset_at_ms
      || now_ms < bucket.parked_until_ms
      || set.contains(wanted, key)
    })

  Limiter(..limiter, buckets:)
}
