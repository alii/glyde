import gleam/dynamic.{type Dynamic}
import gleam/erlang/atom
import gleam/erlang/process.{type Name, type Pid, type Subject}
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/otp/actor
import glyde/client
import glyde/event.{type Event}
import glyde/gateway
import glyde/gateway/command
import glyde/gateway/frame
import glyde/status.{
  type Status, Connecting, Halted, Note, Reconnecting, Sent, Undecodable,
}
import glyde/transport.{type Transport}

pub type Message {
  Turn
  Command(command: command.Command)
  Woken
}

type State {
  State(
    driver: client.Bot(Io),
    started: Bool,
    transport: Transport,
    handlers: Name(Event),
    report: fn(Status) -> Nil,
    self: Subject(Message),
  )
}

pub fn start(
  name: Name(Message),
  config: gateway.Config,
  transport: Transport,
  handlers: Name(Event),
  report: fn(Status) -> Nil,
) -> actor.StartResult(Subject(Message)) {
  actor.new_with_initialiser(5000, fn(self) {
    let shard = gateway.new(config:, seed: int.random(2_147_483_647))
    let driver =
      client.from_shard(
        shard:,
        state: Io(dial: None, deadlines: [], inbox: []),
        transport: wiring(transport, report),
      )
      |> client.on_event(dispatch(report))
      |> client.on_notice(fn(io, notice) {
        report(Note(notice))
        io
      })
    process.send(self, Turn)
    State(driver:, started: False, transport:, handlers:, report:, self:)
    |> actor.initialised
    |> actor.selecting(
      process.new_selector()
      |> process.select(self)
      |> process.select_record(atom.create("glyde_wake"), 0, woken),
    )
    |> actor.returning(self)
    |> Ok
  })
  |> actor.on_message(handle)
  |> actor.named(name)
  |> actor.start
}

pub fn start_handlers(
  name: Name(Event),
  state: state,
  step: fn(state, Event) -> state,
) -> actor.StartResult(Subject(Event)) {
  actor.new(state)
  |> actor.on_message(fn(state, event) { actor.continue(step(state, event)) })
  |> actor.named(name)
  |> actor.start
}

const nothing_due: Int = 60_000

const redelivery_ms: Int = 10

fn woken(_wake: Dynamic) -> Message {
  Woken
}

pub fn command(
  name: Name(Message),
  command: command.Command,
) -> Result(Nil, Nil) {
  case process.named(name) {
    Error(Nil) -> Error(Nil)
    Ok(pid) -> {
      process.send(process.named_subject(name), Command(command))
      wake(pid)
      Ok(Nil)
    }
  }
}

@external(erlang, "glyde_websocket_ffi", "wake")
fn wake(pid: Pid) -> Nil

fn handle(state: State, message: Message) -> actor.Next(State, Message) {
  case message {
    Turn -> turn(state)
    Command(command:) ->
      actor.continue(drive(state, client.command(_, command)))
    Woken -> actor.continue(state)
  }
}

fn turn(state: State) -> actor.Next(State, Message) {
  let state = case state.started {
    True -> state
    False -> State(..state, started: True) |> drive(client.start)
  }
  let state = settle(state)
  let delivered = client.state(state.driver).inbox == []
  case client.is_terminal(state.driver) {
    True if delivered -> actor.stop()
    True -> {
      process.sleep(redelivery_ms)
      process.send(state.self, Turn)
      actor.continue(state)
    }
    False -> {
      let state = once(state)
      process.send(state.self, Turn)
      actor.continue(state)
    }
  }
}

fn settle(state: State) -> State {
  let io = client.state(state.driver)
  let inbox = deliver(state.handlers, io.inbox)
  on_io(state, fn(io) { Io(..io, inbox:) })
}

fn deliver(handlers: Name(Event), inbox: List(Event)) -> List(Event) {
  case inbox {
    [] -> []
    [event, ..rest] -> {
      let send = fn() { process.send(process.named_subject(handlers), event) }
      case rescue(send) {
        Ok(Nil) -> deliver(handlers, rest)
        Error(_) -> inbox
      }
    }
  }
}

@external(erlang, "glyde_transport_ffi", "rescue")
fn rescue(attempt: fn() -> a) -> Result(a, String)

fn once(state: State) -> State {
  let io = client.state(state.driver)
  let timeout = waiting(state, io)

  case io.dial {
    Some(Dial(dead: True, ..)) -> gave_up(state)

    Some(dial) -> {
      let #(next, events) = dial.socket.turn(timeout)
      woke(state, next, events)
    }

    None -> {
      state.transport.idle(timeout)
      fire_due(state)
    }
  }
}

fn waiting(state: State, io: Io) -> Int {
  let due = case gateway.soonest(io.deadlines) {
    Some(at) -> int.max(0, at - state.transport.now())
    None -> nothing_due
  }
  case io.inbox {
    [] -> due
    _ -> int.min(due, redelivery_ms)
  }
}

type Io {
  Io(dial: Option(Dial), deadlines: List(gateway.Deadline), inbox: List(Event))
}

type Dial {
  Dial(
    conn: gateway.Conn,
    socket: transport.Socket,
    phase: DialPhase,
    dead: Bool,
  )
}

type DialPhase {
  Dialing
  Live
}

fn drive(state: State, feed: fn(client.Bot(Io)) -> client.Bot(Io)) -> State {
  State(..state, driver: feed(state.driver))
}

fn on_io(state: State, change: fn(Io) -> Io) -> State {
  drive(state, client.update(_, change))
}

fn on_dial(io: Io, change: fn(Dial) -> Dial) -> Io {
  Io(..io, dial: option.map(io.dial, change))
}

fn on_socket(state: State, change: fn(Dial) -> Dial) -> State {
  on_io(state, on_dial(_, change))
}

fn gave_up(state: State) -> State {
  case client.state(state.driver).dial {
    None -> state
    Some(dial) -> {
      let state = on_socket(state, fn(dial) { Dial(..dial, dead: False) })
      case dial.phase {
        Dialing ->
          drive(state, client.open_failed(
            _,
            dial.conn,
            gateway.Unreachable(detail: "write failed"),
          ))
        Live -> drive(state, client.closed(_, dial.conn, None))
      }
    }
  }
}

fn woke(
  state: State,
  next: transport.Socket,
  events: List(transport.Event),
) -> State {
  on_socket(state, fn(dial) { Dial(..dial, socket: next) })
  |> list.fold(events, _, arrived)
  |> fire_due
}

fn arrived(state: State, event: transport.Event) -> State {
  case client.state(state.driver).dial {
    None -> state
    Some(dial) -> from_socket(state, dial, event)
  }
}

fn from_socket(state: State, dial: Dial, event: transport.Event) -> State {
  case event {
    transport.Opened ->
      on_socket(state, fn(dial) { Dial(..dial, phase: Live) })
      |> drive(client.opened(_, dial.conn))

    transport.TextMessage(text:) ->
      drive(state, client.received(_, dial.conn, text))

    transport.BinaryMessage(bytes:) ->
      drive(state, client.received_bytes(_, dial.conn, bytes))

    transport.Closed(code:, reason:, cause:) -> {
      let state = on_io(state, fn(io) { Io(..io, dial: None) })
      case dial.phase {
        Dialing ->
          drive(state, client.open_failed(
            _,
            dial.conn,
            dial_failure(cause, reason),
          ))
        Live -> drive(state, client.closed(_, dial.conn, peer_code(code)))
      }
    }
  }
}

fn dial_failure(
  cause: Option(transport.CloseCause),
  reason: String,
) -> gateway.DialFailure {
  case cause {
    Some(transport.TransportFailed(detail:)) -> gateway.Unreachable(detail:)
    Some(transport.UpgradeRefused(status:, detail:)) ->
      gateway.Refused(status:, detail:)
    None -> gateway.Unreachable(detail: reason)
  }
}

fn fire_due(state: State) -> State {
  let now = state.transport.now()
  let io = client.state(state.driver)

  case list.find(io.deadlines, fn(deadline) { deadline.at <= now }) {
    Error(Nil) -> state
    Ok(gateway.Deadline(timer:, at: _, stamp:)) ->
      on_io(state, fn(io) {
        Io(..io, deadlines: gateway.disarm(io.deadlines, timer))
      })
      |> drive(client.timer_fired(_, timer, stamp))
  }
}

fn peer_code(code: Int) -> Option(Int) {
  case code {
    1005 | 1006 -> None
    code -> Some(code)
  }
}

fn wiring(
  transport: Transport,
  report: fn(Status) -> Nil,
) -> client.Transport(Io) {
  client.Transport(
    open: fn(io, conn, host, path) {
      let host = gateway.host_to_string(host)
      report(Connecting(host))
      Io(
        ..io,
        dial: Some(Dial(
          conn:,
          socket: transport.open("wss://" <> host <> path),
          phase: Dialing,
          dead: False,
        )),
      )
    },
    send: fn(io: Io, payload: frame.Outbound) {
      case io.dial {
        None -> io
        Some(dial) ->
          case dial.socket.send(frame.outbound_text(payload)) {
            True -> {
              report(Sent(frame.outbound_op(payload)))
              io
            }
            False -> on_dial(io, fn(dial) { Dial(..dial, dead: True) })
          }
      }
    },
    close: fn(io: Io, code) {
      case io.dial {
        Some(dial) -> dial.socket.close(code)
        None -> Nil
      }
      io
    },
    drop: fn(io: Io) {
      case io.dial {
        Some(dial) -> dial.socket.drop()
        None -> Nil
      }
      Io(..io, dial: None)
    },
    arm: fn(io: Io, timer, in_ms, stamp) {
      let at = transport.now() + in_ms
      Io(..io, deadlines: [
        gateway.Deadline(timer:, at:, stamp:),
        ..gateway.disarm(io.deadlines, timer)
      ])
    },
    cancel: fn(io: Io, timer) {
      Io(..io, deadlines: gateway.disarm(io.deadlines, timer))
    },
  )
}

fn dispatch(
  report: fn(Status) -> Nil,
) -> fn(Io, gateway.Event) -> client.Next(Io) {
  fn(io, emitted) {
    case emitted {
      gateway.Dispatch(name:, seq: _, data:) -> {
        let decoded = case event.dispatch(name, data).outcome {
          event.Decoded(decoded) -> decoded
          event.Unmodelled -> event.Raw(name:, data:)
          event.Malformed(errors:) -> {
            report(Undecodable(name:, errors:))
            event.Raw(name:, data:)
          }
        }
        client.keep(Io(..io, inbox: list.append(io.inbox, [decoded])))
      }

      gateway.Reconnecting(in_ms:, resuming:, why:) -> {
        report(Reconnecting(in_ms:, resuming:, why:))
        client.keep(io)
      }

      gateway.Halted(reason:) -> {
        report(Halted(reason:))
        client.keep(io)
      }

      gateway.Ready(..) | gateway.Resumed -> client.keep(io)
    }
  }
}
