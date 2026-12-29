import gleam/http
import gleam/http/request
import gleam/option.{Some}
import glyde/transport
import glyde/transport/erlang as erlang_transport
import glyde/websocket

pub fn an_unmodelled_httpc_failure_is_an_answer_not_a_crash_test() {
  let built =
    request.new()
    |> request.set_method(http.Get)
    |> request.set_scheme(http.Http)
    |> request.set_host("not a host")
    |> request.set_port(1)
    |> request.set_path("/")
    |> request.set_body(<<>>)

  let assert Error(transport.Other(_)) =
    erlang_transport.default().request(built)
}

pub fn a_dial_that_raised_comes_back_as_an_ending_socket_test() {
  let socket =
    websocket.failed("error: badarg at {public_key,cacerts_get,0,[]}")

  assert websocket.live(socket) == False

  let #(socket, events) = websocket.poll(socket, timeout: 0)

  assert events
    == [
      transport.Closed(
        1006,
        "",
        Some(transport.TransportFailed(
          "error: badarg at {public_key,cacerts_get,0,[]}",
        )),
      ),
    ]
  assert websocket.finished(socket)
}
