import gleam/option.{Some}
import glyde/internal/timing
import glyde/transport
import glyde/transport/erlang as erlang_transport

fn finished() -> transport.Socket {
  let socket = erlang_transport.default().open("ws://gateway.discord.gg/")
  let #(socket, events) = socket.turn(0)
  let assert [transport.Closed(1006, "", Some(transport.TransportFailed(_)))] =
    events
  socket
}

pub fn turning_a_finished_socket_waits_out_the_timeout_test() {
  let socket = finished()

  let before = timing.now()
  let #(_socket, events) = socket.turn(50)

  assert events == []
  assert timing.now() - before >= 50
}

pub fn a_finished_socket_waits_no_longer_than_asked_test() {
  let socket = finished()

  let before = timing.now()
  let #(_socket, _) = socket.turn(0)

  assert timing.now() - before < 1000
}
