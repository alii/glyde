import gleam/dict.{type Dict}
import gleam/erlang/process.{
  type Monitor, type Name, type Pid, type Subject, type Timer,
}
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/otp/actor
import glyde/rest/limiter.{type Limiter, type Outcome, type Refusal, type Ticket}
import glyde/rest/route.{type Route}

pub type Message {
  Acquire(route: Route, retry: Bool, caller: Pid, reply: Subject(Verdict))
  Settle(ticket: Ticket, outcome: Outcome)
  CallerDown(process.Down)
  Tick
}

pub type Verdict {
  Granted(Ticket)
  Refused(Refusal)
}

type Wake {
  Wake(at: Int, timer: Timer)
}

type State {
  State(
    limiter: Limiter,
    next: Int,
    waiting: Dict(Ticket, Subject(Verdict)),
    inflight: Dict(Pid, Ticket),
    monitors: Dict(Ticket, Monitor),
    wake: Option(Wake),
    now: fn() -> Int,
    self: Subject(Message),
    report: fn(limiter.Notice) -> Nil,
  )
}

pub fn start(
  name: Name(Message),
  now: fn() -> Int,
  report: fn(limiter.Notice) -> Nil,
) -> actor.StartResult(Subject(Message)) {
  actor.new_with_initialiser(1000, fn(self) {
    let selector =
      process.new_selector()
      |> process.select(self)
      |> process.select_monitors(CallerDown)
    State(
      limiter: limiter.new(limiter.defaults()),
      next: 0,
      waiting: dict.new(),
      inflight: dict.new(),
      monitors: dict.new(),
      wake: None,
      now:,
      self:,
      report:,
    )
    |> actor.initialised
    |> actor.selecting(selector)
    |> actor.returning(self)
    |> Ok
  })
  |> actor.on_message(handle)
  |> actor.named(name)
  |> actor.start
}

fn handle(state: State, message: Message) -> actor.Next(State, Message) {
  case message {
    Acquire(route:, retry:, caller:, reply:) -> {
      let ticket = limiter.Ticket(state.next)
      let monitor = process.monitor(caller)
      let state =
        State(
          ..state,
          next: state.next + 1,
          waiting: dict.insert(state.waiting, ticket, reply),
          inflight: dict.insert(state.inflight, caller, ticket),
          monitors: dict.insert(state.monitors, ticket, monitor),
        )
      let input = case retry {
        False -> limiter.Submit(ticket:, route:)
        True -> limiter.Retry(ticket:, route:)
      }
      feed(state, input)
    }
    Settle(ticket:, outcome:) -> {
      let state = forget(state, ticket)
      feed(state, limiter.Settled(ticket, outcome))
    }
    CallerDown(process.ProcessDown(pid:, ..)) ->
      case dict.get(state.inflight, pid) {
        Ok(ticket) -> {
          let state = forget(state, ticket)
          feed(state, limiter.Abandoned(ticket))
        }
        Error(Nil) -> actor.continue(state)
      }
    CallerDown(_) -> actor.continue(state)
    Tick -> feed(State(..state, wake: None), limiter.Tick)
  }
}

fn forget(state: State, ticket: Ticket) -> State {
  case dict.get(state.monitors, ticket) {
    Ok(monitor) -> process.demonitor_process(monitor)
    Error(Nil) -> Nil
  }
  State(
    ..state,
    waiting: dict.delete(state.waiting, ticket),
    monitors: dict.delete(state.monitors, ticket),
    inflight: dict.filter(state.inflight, fn(_, t) { t != ticket }),
  )
}

fn feed(state: State, input: limiter.Input) -> actor.Next(State, Message) {
  let #(limiter, outputs) =
    limiter.step(state.limiter, now_ms: state.now(), input:)
  let state = State(..state, limiter:)
  actor.continue(list.fold(outputs, state, apply))
}

fn apply(state: State, output: limiter.Output) -> State {
  case output {
    limiter.Send(ticket) -> answer(state, ticket, Granted(ticket))
    limiter.Refuse(ticket, why) -> {
      let state = forget(state, ticket)
      answer(state, ticket, Refused(why))
    }
    limiter.Wake(in_ms) -> {
      let due = state.now() + in_ms
      case state.wake {
        None -> wake(state, due, in_ms)
        Some(Wake(at:, ..)) if at <= due -> state
        Some(Wake(timer:, ..)) ->
          case process.cancel_timer(timer) {
            process.TimerNotFound -> state
            process.Cancelled(..) -> wake(state, due, in_ms)
          }
      }
    }
    limiter.Note(notice) -> {
      state.report(notice)
      state
    }
  }
}

fn wake(state: State, at: Int, in_ms: Int) -> State {
  let timer = process.send_after(state.self, in_ms, Tick)
  State(..state, wake: Some(Wake(at:, timer:)))
}

fn answer(state: State, ticket: Ticket, verdict: Verdict) -> State {
  case dict.get(state.waiting, ticket) {
    Ok(reply) -> {
      process.send(reply, verdict)
      State(..state, waiting: dict.delete(state.waiting, ticket))
    }
    Error(Nil) -> state
  }
}

pub fn acquire(
  limiter: Subject(Message),
  route: Route,
  retry: Bool,
) -> Verdict {
  let caller = process.self()
  process.call_forever(limiter, Acquire(route:, retry:, caller:, reply: _))
}

pub fn settle(
  limiter: Subject(Message),
  ticket: Ticket,
  outcome: Outcome,
) -> Nil {
  process.send(limiter, Settle(ticket:, outcome:))
}
