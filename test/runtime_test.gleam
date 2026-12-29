import gleam/erlang/process
import gleam/json
import gleam/list
import gleam/option.{None}
import glyde/event
import glyde/gateway
import glyde/intents
import glyde/internal/runtime
import glyde/internal/timing
import glyde/testing/frames
import glyde/token
import glyde/transport

pub fn events_wait_for_handlers_that_are_down_test() {
  let handlers = process.new_name("late_handlers")
  let inbox = process.new_subject()
  let event = fn(name, seq) {
    [transport.TextMessage(frames.dispatch(name, seq, json.object([])))]
  }
  let session = [
    [transport.Opened],
    [transport.TextMessage(frames.hello(41_250))],
    [transport.TextMessage(frames.ready(1, "late", "gateway.discord.gg"))],
    event("FIRST", 2),
    event("SECOND", 3),
    [transport.Closed(4004, "Authentication failed", None)],
  ]

  let assert Ok(shard) =
    runtime.start(
      process.new_name("late_shard"),
      gateway.config(
        token: token.new(frames.token),
        intents: intents.new([intents.Guilds]),
      ),
      transport.Transport(
        open: fn(_) { socket(session) },
        request: fn(_) { panic as "this bot never calls REST" },
        now: timing.now,
        idle: fn(_) { Nil },
      ),
      handlers,
      fn(_) { Nil },
    )

  process.sleep(200)
  assert process.is_alive(shard.pid)

  let assert Ok(_) =
    runtime.start_handlers(handlers, Nil, fn(_state, event) {
      case event {
        event.Raw(name:, data: _) -> process.send(inbox, name)
        _ -> process.send(inbox, "READY")
      }
    })

  assert list.map([1, 2, 3], fn(_) { process.receive(inbox, 1000) })
    == [Ok("READY"), Ok("FIRST"), Ok("SECOND")]
}

fn socket(remaining: List(List(transport.Event))) -> transport.Socket {
  transport.Socket(
    send: fn(_) { True },
    close: fn(_) { Nil },
    drop: fn() { Nil },
    turn: fn(_) {
      case remaining {
        [] -> #(socket([]), [])
        [next, ..rest] -> #(socket(rest), next)
      }
    },
  )
}
