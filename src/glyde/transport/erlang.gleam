import gleam/http/request.{type Request}
import gleam/httpc
import glyde/internal/timing
import glyde/transport.{type Answer, type Socket, type Transport}
import glyde/websocket

pub fn default() -> Transport {
  transport.Transport(
    open: dial,
    request: send,
    now: timing.now,
    idle: timing.sleep,
  )
}

fn dial(url: String) -> Socket {
  case rescue(fn() { websocket.open(url) }) {
    Ok(live) -> over(live)
    Error(reason) -> over(websocket.failed(reason))
  }
}

fn over(socket: websocket.Socket) -> Socket {
  transport.Socket(
    send: fn(text) { websocket.live(websocket.send_text(socket, text)) },
    close: fn(code) {
      let _ = websocket.close(socket, code, "")
      Nil
    },
    drop: fn() {
      let _ = websocket.drop(socket)
      Nil
    },
    turn: fn(in_ms) {
      case websocket.finished(socket) {
        True -> {
          timing.sleep(in_ms)
          #(over(socket), [])
        }
        False -> {
          let #(socket, events) = websocket.poll(socket, timeout: in_ms)
          #(over(socket), events)
        }
      }
    },
  )
}

const rest_timeout: Int = 10_000

fn send(built: Request(BitArray)) -> Answer {
  let dispatch = fn() {
    httpc.configure()
    |> httpc.timeout(rest_timeout)
    |> httpc.dispatch_bits(built)
  }

  case rescue(dispatch) {
    Ok(Ok(response)) -> Ok(response)
    Ok(Error(failure)) -> Error(unreachable(failure))
    Error(raised) -> Error(transport.Other(raised))
  }
}

fn unreachable(failure: httpc.HttpError) -> transport.Unreachable {
  case failure {
    httpc.FailedToConnect(ip4:, ip6:) -> transport.ConnectFailed(ip4, ip6)
    httpc.ResponseTimeout -> transport.TimedOut
    httpc.InvalidUtf8Response -> transport.Unreadable
  }
}

@external(erlang, "glyde_transport_ffi", "rescue")
fn rescue(attempt: fn() -> a) -> Result(a, String)
