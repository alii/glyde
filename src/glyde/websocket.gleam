import gleam/list
import gleam/option.{type Option, None, Some}
import glyde/internal/websocket/erlang
import glyde/transport.{
  type CloseCause, type Event, BinaryMessage, Closed, Opened, TextMessage,
  TransportFailed, UpgradeRefused,
}
import glyde/websocket/frame
import glyde/websocket/sendcode

pub const dial_timeout: Int = 10_000

pub const max_buffered_bytes: Int = 33_554_432

pub opaque type Socket {
  Dialled(live: erlang.Socket)

  Reading(live: erlang.Socket)

  EndingClean

  EndingFailed(reason: String)

  EndingRefused(status: Int, reason: String)

  Done
}

pub fn open(url: String) -> Socket {
  let dialled =
    erlang.connect(
      url:,
      nonce: strong_rand_bytes(16),
      headers: [],
      timeout: dial_timeout,
      max_bytes: max_buffered_bytes,
    )

  case dialled {
    Ok(live) -> Dialled(live)
    Error(error) -> {
      let reason = erlang.error_to_string(error)
      case erlang.refusal_status(error) {
        Ok(status) -> EndingRefused(status:, reason:)
        Error(Nil) -> EndingFailed(reason)
      }
    }
  }
}

pub fn failed(reason: String) -> Socket {
  EndingFailed(reason)
}

pub fn send_text(socket: Socket, text: String) -> Socket {
  case socket {
    Dialled(live) | Reading(live) ->
      wrote(socket, erlang.send_text(live, text, mask()))
    EndingClean | EndingFailed(..) | EndingRefused(..) | Done -> socket
  }
}

pub fn send_bytes(socket: Socket, bytes: BitArray) -> Socket {
  case socket {
    Dialled(live) | Reading(live) ->
      wrote(socket, erlang.send_bytes(live, bytes, mask()))
    EndingClean | EndingFailed(..) | EndingRefused(..) | Done -> socket
  }
}

pub fn close(
  socket: Socket,
  code: sendcode.SendCode,
  reason: String,
) -> Socket {
  hang_up(socket, code, reason)
  hung_up(socket)
}

@internal
pub fn hang_up(socket: Socket, code: sendcode.SendCode, reason: String) -> Nil {
  case socket {
    Dialled(live) | Reading(live) ->
      erlang.close(live, sendcode.to_int(code), reason, mask())
    EndingClean | EndingFailed(..) | EndingRefused(..) | Done -> Nil
  }
}

fn hung_up(socket: Socket) -> Socket {
  case socket {
    Dialled(..) | Reading(..) -> EndingClean
    EndingClean | EndingFailed(..) | EndingRefused(..) | Done -> socket
  }
}

pub fn drop(socket: Socket) -> Socket {
  cut(socket)
  hung_up(socket)
}

@internal
pub fn cut(socket: Socket) -> Nil {
  case socket {
    Dialled(live) | Reading(live) -> erlang.drop(live)
    EndingClean | EndingFailed(..) | EndingRefused(..) | Done -> Nil
  }
}

pub fn live(socket: Socket) -> Bool {
  case socket {
    Dialled(_) | Reading(_) -> True
    EndingClean | EndingFailed(..) | EndingRefused(..) | Done -> False
  }
}

pub fn finished(socket: Socket) -> Bool {
  case socket {
    Done -> True
    Dialled(_)
    | Reading(_)
    | EndingClean
    | EndingFailed(..)
    | EndingRefused(..) -> False
  }
}

pub fn turn(
  socket: Socket,
  timeout timeout: Int,
  report report: fn(Event) -> Nil,
) -> Socket {
  let #(socket, events) = poll(socket, timeout:)
  list.each(events, report)
  socket
}

pub fn poll(socket: Socket, timeout timeout: Int) -> #(Socket, List(Event)) {
  case socket {
    Done -> #(socket, [])

    EndingClean -> ended(1006, "", None)

    EndingFailed(reason) -> ended(1006, "", Some(TransportFailed(reason)))

    EndingRefused(status:, reason:) ->
      ended(1006, "", Some(UpgradeRefused(status:, detail: reason)))

    Dialled(live) -> #(Reading(live), [Opened])

    Reading(live) -> read(live, timeout)
  }
}

fn read(live: erlang.Socket, timeout: Int) -> #(Socket, List(Event)) {
  case erlang.receive(live, timeout) {
    erlang.Silent(live) -> #(Reading(live), [])

    erlang.Dropped(erlang.Closed) -> ended(1006, "", None)

    erlang.Dropped(error) ->
      ended(1006, "", Some(TransportFailed(erlang.live_error_to_string(error))))

    erlang.Arrived(live, message) ->
      case message {
        frame.TextMessage(text) -> #(Reading(live), [TextMessage(text:)])

        frame.BinaryMessage(bytes) -> #(Reading(live), [BinaryMessage(bytes:)])

        frame.PingMessage(payload) -> {
          let sent = erlang.send_pong(live, payload, mask())
          #(wrote(Reading(live), sent), [])
        }

        frame.PongMessage(_) -> #(Reading(live), [])

        frame.CloseMessage(body) -> closing(live, body)
      }
  }
}

fn closing(
  live: erlang.Socket,
  body: frame.CloseBody,
) -> #(Socket, List(Event)) {
  case body {
    frame.CloseCode(code:, reason:) -> {
      erlang.close(live, 1000, "", mask())
      ended(code, reason, None)
    }

    frame.NoCloseCode -> {
      erlang.close(live, 1000, "", mask())
      ended(1005, "", None)
    }

    frame.UnreadableReason(code) -> {
      erlang.close(live, 1002, "", mask())
      ended(code, "close reason is not utf-8", None)
    }

    frame.TruncatedCloseBody -> {
      erlang.close(live, 1002, "", mask())
      ended(1006, "close frame carries no readable code", None)
    }
  }
}

fn ended(
  code: Int,
  reason: String,
  cause: Option(CloseCause),
) -> #(Socket, List(Event)) {
  #(Done, [Closed(code:, reason:, cause:)])
}

fn wrote(socket: Socket, sent: Result(Nil, erlang.LiveError)) -> Socket {
  case sent {
    Ok(Nil) -> socket
    Error(error) -> EndingFailed(erlang.live_error_to_string(error))
  }
}

fn mask() -> frame.Mask {
  let drawn = decode_unsigned(strong_rand_bytes(4))
  frame.Mask(
    a: drawn / 16_777_216,
    b: drawn / 65_536 % 256,
    c: drawn / 256 % 256,
    d: drawn % 256,
  )
}

@external(erlang, "crypto", "strong_rand_bytes")
fn strong_rand_bytes(count: Int) -> BitArray

@external(erlang, "binary", "decode_unsigned")
fn decode_unsigned(bytes: BitArray) -> Int
