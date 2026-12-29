import gleam/http/request.{type Request}
import gleam/http/response.{type Response}
import gleam/httpc
import gleam/option.{type Option}
import glyde/websocket/sendcode

pub type Unreachable {
  ConnectFailed(ip4: httpc.ConnectError, ip6: httpc.ConnectError)

  TimedOut

  Unreadable

  Other(detail: String)
}

pub type Answer =
  Result(Response(BitArray), Unreachable)

pub type CloseCause {
  TransportFailed(detail: String)

  UpgradeRefused(status: Int, detail: String)
}

pub type Event {
  Opened

  TextMessage(text: String)

  BinaryMessage(bytes: BitArray)

  Closed(code: Int, reason: String, cause: Option(CloseCause))
}

pub type Transport {
  Transport(
    open: fn(String) -> Socket,
    request: fn(Request(BitArray)) -> Answer,
    now: fn() -> Int,
    idle: fn(Int) -> Nil,
  )
}

pub type Socket {
  Socket(
    send: fn(String) -> Bool,
    close: fn(sendcode.SendCode) -> Nil,
    drop: fn() -> Nil,
    turn: fn(Int) -> #(Socket, List(Event)),
  )
}

pub fn describe(reason: Unreachable) -> String {
  case reason {
    ConnectFailed(ip4:, ip6:) ->
      "could not connect: "
      <> "IPv4 "
      <> connect_detail(ip4)
      <> ", IPv6 "
      <> connect_detail(ip6)
    TimedOut -> "no answer in time"
    Unreadable -> "the answer was not a readable HTTP response"
    Other(detail:) -> detail
  }
}

fn connect_detail(error: httpc.ConnectError) -> String {
  case error {
    httpc.Posix(code:) -> code
    httpc.TlsAlert(code:, detail:) -> code <> ", " <> detail
  }
}
