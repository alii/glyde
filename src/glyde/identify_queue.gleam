import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}

const spacing_ms: Int = 5000

const hold_ms: Int = 30_000

const low_water: Int = 50

pub opaque type Queue {
  Queue(remaining: Int, reset_at_ms: Int, buckets: Buckets)
}

type Buckets {
  Buckets(count: Int, all: List(Bucket))
}

type Bucket {
  Bucket(phase: Phase, waiting: List(Int))
}

type Phase {
  Fresh

  Holding(shard: Int, granted_at_ms: Int)

  Free(free_at_ms: Int)
}

pub type Input {
  Request(shard: Int)

  Release(shard: Int)

  Tick
}

pub type Output {
  Grant(shard: Int)

  Deny(shard: Int, refresh_at_ms: Int)

  Wake(in_ms: Int)

  Note(notice: Notice)
}

pub type Notice {
  BudgetLow(remaining: Int)

  Waiting(shard: Int, behind: Int)
}

pub fn new(
  max_concurrency max_concurrency: Int,
  remaining remaining: Int,
  reset_at_ms reset_at_ms: Int,
) -> Queue {
  let idle = Bucket(phase: Fresh, waiting: [])
  let count = int.max(max_concurrency, 1)
  Queue(
    remaining: int.max(remaining, 0),
    reset_at_ms:,
    buckets: Buckets(count:, all: list.repeat(idle, count)),
  )
}

pub fn solo() -> Queue {
  new(max_concurrency: 1, remaining: 1000, reset_at_ms: 0)
}

pub fn rate_limit_key(queue: Queue, shard shard: Int) -> Int {
  let buckets = queue.buckets.count
  let raw = shard % buckets
  case raw < 0 {
    True -> raw + buckets
    False -> raw
  }
}

pub fn remaining(queue: Queue) -> Int {
  queue.remaining
}

pub fn step(
  queue: Queue,
  now_ms now_ms: Int,
  input input: Input,
) -> #(Queue, List(Output)) {
  let queue = apply(queue, input)
  let #(queue, served) = pump(queue, now_ms)
  let waiting = case input {
    Request(shard:) -> queued_note(queue, shard)
    Release(_) | Tick -> []
  }
  let woken = case wake_after(queue, now_ms) {
    Some(in_ms) -> [Wake(in_ms)]
    None -> []
  }
  #(queue, list.flatten([served, waiting, woken]))
}

pub fn wake_after(queue: Queue, now_ms now_ms: Int) -> Option(Int) {
  queue.buckets.all
  |> list.filter_map(fn(bucket) {
    case bucket.waiting {
      [] -> Error(Nil)
      [_, ..] -> Ok(option.unwrap(next_free(bucket), now_ms))
    }
  })
  |> list.reduce(int.min)
  |> option.from_result
  |> option.map(fn(at) { int.max(at - now_ms, 0) })
}

fn apply(queue: Queue, input: Input) -> Queue {
  case input {
    Request(shard:) -> enqueue(queue, shard)
    Release(shard:) -> withdraw(queue, shard)
    Tick -> queue
  }
}

fn enqueue(queue: Queue, shard: Int) -> Queue {
  use bucket <- change(queue, shard)
  let bucket = Bucket(..bucket, phase: hand_back(bucket.phase, shard))
  case list.contains(bucket.waiting, shard) {
    True -> bucket
    False -> Bucket(..bucket, waiting: list.append(bucket.waiting, [shard]))
  }
}

fn withdraw(queue: Queue, shard: Int) -> Queue {
  use bucket <- change(queue, shard)
  Bucket(
    phase: hand_back(bucket.phase, shard),
    waiting: list.filter(bucket.waiting, fn(one) { one != shard }),
  )
}

fn hand_back(phase: Phase, shard: Int) -> Phase {
  case phase {
    Holding(shard: held, granted_at_ms:) if held == shard ->
      Free(free_at_ms: granted_at_ms + spacing_ms)
    other -> other
  }
}

fn pump(queue: Queue, now_ms: Int) -> #(Queue, List(Output)) {
  let Buckets(count:, all:) = queue.buckets
  let #(#(remaining, outputs), all) =
    list.map_fold(
      over: all,
      from: #(queue.remaining, []),
      with: fn(carried, bucket) {
        serve(carried, bucket, queue.reset_at_ms, now_ms)
      },
    )
  #(Queue(..queue, remaining:, buckets: Buckets(count:, all:)), outputs)
}

fn serve(
  carried: #(Int, List(Output)),
  bucket: Bucket,
  reset_at_ms: Int,
  now_ms: Int,
) -> #(#(Int, List(Output)), Bucket) {
  let #(remaining, outputs) = carried
  let bucket = lapse(bucket, now_ms)
  case bucket.waiting {
    [] -> #(#(remaining, outputs), bucket)

    [_, ..] if remaining <= 0 -> {
      let refresh_at_ms = int.max(reset_at_ms, now_ms + spacing_ms)
      let denied =
        list.map(bucket.waiting, fn(shard) { Deny(shard:, refresh_at_ms:) })
      #(
        #(remaining, list.append(outputs, denied)),
        Bucket(..bucket, waiting: []),
      )
    }

    [shard, ..rest] ->
      case ready(bucket.phase, now_ms) {
        False -> #(#(remaining, outputs), bucket)
        True -> {
          let left = remaining - 1
          let granted =
            Bucket(phase: Holding(shard:, granted_at_ms: now_ms), waiting: rest)
          let notes = case left <= low_water {
            True -> [Note(BudgetLow(remaining: left))]
            False -> []
          }
          #(#(left, list.append(outputs, [Grant(shard:), ..notes])), granted)
        }
      }
  }
}

fn lapse(bucket: Bucket, now_ms: Int) -> Bucket {
  case bucket.phase {
    Holding(granted_at_ms:, ..) if now_ms >= granted_at_ms + hold_ms ->
      Bucket(..bucket, phase: Free(free_at_ms: granted_at_ms + spacing_ms))
    _ -> bucket
  }
}

fn ready(phase: Phase, now_ms: Int) -> Bool {
  case phase {
    Fresh -> True
    Holding(..) -> False
    Free(free_at_ms:) -> now_ms >= free_at_ms
  }
}

fn next_free(bucket: Bucket) -> Option(Int) {
  case bucket.phase {
    Fresh -> None
    Holding(granted_at_ms:, ..) -> Some(granted_at_ms + hold_ms)
    Free(free_at_ms:) -> Some(free_at_ms)
  }
}

fn queued_note(queue: Queue, shard: Int) -> List(Output) {
  let bucket = bucket_of(queue, shard)
  case position(bucket.waiting, shard, 0) {
    None -> []
    Some(behind) -> [Note(Waiting(shard:, behind:))]
  }
}

fn position(items: List(Int), wanted: Int, seen: Int) -> Option(Int) {
  case items {
    [] -> None
    [first, ..] if first == wanted -> Some(seen)
    [_, ..rest] -> position(rest, wanted, seen + 1)
  }
}

fn bucket_of(queue: Queue, shard: Int) -> Bucket {
  case list.drop(queue.buckets.all, rate_limit_key(queue, shard)) {
    [bucket, ..] -> bucket
    [] -> Bucket(phase: Fresh, waiting: [])
  }
}

fn change(queue: Queue, shard: Int, with: fn(Bucket) -> Bucket) -> Queue {
  let key = rate_limit_key(queue, shard)
  let all =
    list.index_map(queue.buckets.all, fn(bucket, index) {
      case index == key {
        True -> with(bucket)
        False -> bucket
      }
    })
  Queue(..queue, buckets: Buckets(..queue.buckets, all:))
}
