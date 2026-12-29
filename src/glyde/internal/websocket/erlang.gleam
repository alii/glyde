import gleam/bit_array
import gleam/bool
import gleam/dynamic.{type Dynamic}
import gleam/erlang/charlist
import gleam/int
import gleam/option
import gleam/result
import gleam/uri
import glyde/internal/timing
import glyde/websocket/frame
import glyde/websocket/handshake
import glyde/websocket/stream

pub type SslSocket

pub type Socket {
  Socket(ssl: SslSocket, stream: stream.Stream)
}

pub type UrlProblem {
  NotParseable
  NotWss
  NoHost

  NonAsciiHost
}

pub type SocketProblem {
  TimedOut

  Broke(reason: String)

  Crashed(reason: String)
}

pub type Error {
  BadUrl(url: String, problem: UrlProblem)

  BadNonce(bytes: Int)

  ConnectFailed(reason: String)

  SslUnavailable(reason: String)

  HandshakeRefused(failure: handshake.Failure)

  HandshakeUnreadable(reason: handshake.ParseError)

  HeadTooLong(bytes: Int)
}

pub type LiveError {
  Closed

  SocketFailed(problem: SocketProblem)

  ProtocolFailed(reason: frame.Violation)

  BufferFull(bytes: Int)
}

pub fn refusal_status(error: Error) -> Result(Int, Nil) {
  case error {
    HandshakeRefused(handshake.NotSwitching(status)) -> Ok(status)
    _ -> Error(Nil)
  }
}

pub fn error_to_string(error: Error) -> String {
  case error {
    BadUrl(url:, problem:) -> "bad url: " <> url_problem_to_string(problem, url)
    BadNonce(bytes) ->
      "handshake nonce is " <> int.to_string(bytes) <> " bytes, not 16"
    ConnectFailed(reason) -> "could not connect: " <> reason
    SslUnavailable(reason) -> "the ssl application will not start: " <> reason
    HandshakeRefused(failure) ->
      "handshake failed: " <> handshake.failure_to_string(failure)
    HandshakeUnreadable(reason) ->
      "handshake failed: " <> handshake.parse_error_to_string(reason)
    HeadTooLong(bytes) ->
      "handshake failed: response head never ended in "
      <> int.to_string(bytes)
      <> " bytes"
  }
}

pub fn live_error_to_string(error: LiveError) -> String {
  case error {
    Closed -> "connection closed"
    SocketFailed(problem) ->
      "socket failed: " <> socket_problem_to_string(problem)
    ProtocolFailed(reason) ->
      "protocol violated: " <> frame.violation_to_string(reason)
    BufferFull(bytes) ->
      "buffer full at "
      <> int.to_string(bytes)
      <> " bytes with no message in it"
  }
}

fn url_problem_to_string(problem: UrlProblem, url: String) -> String {
  case problem {
    NotParseable -> "cannot be parsed: " <> url
    NotWss -> "only wss is supported: " <> url
    NoHost -> "no host: " <> url
    NonAsciiHost -> "host is not ascii: " <> url
  }
}

fn socket_problem_to_string(problem: SocketProblem) -> String {
  case problem {
    TimedOut -> "timed out"
    Broke(reason) -> reason
    Crashed(reason) -> "ssl raised " <> reason
  }
}

pub type Received {
  Arrived(socket: Socket, message: frame.Message)

  Silent(socket: Socket)

  Dropped(error: LiveError)
}

pub fn connect(
  url url: String,
  nonce nonce: BitArray,
  headers headers: List(handshake.Header),
  timeout timeout: Int,
  max_bytes max_bytes: Int,
) -> Result(Socket, Error) {
  use target <- result.try(target_of(url))
  use key <- result.try(
    handshake.key(nonce) |> result.map_error(fn(bytes) { BadNonce(bytes) }),
  )
  use ssl <- result.try(dial(target, timeout))

  case upgrade(ssl, target, key, headers, timeout) {
    Ok(leftover) -> Ok(Socket(ssl:, stream: stream.new(leftover, max_bytes)))
    Error(error) -> {
      ssl_close(ssl)
      Error(error)
    }
  }
}

pub fn send_text(
  socket: Socket,
  text: String,
  mask: frame.Mask,
) -> Result(Nil, LiveError) {
  send(socket, frame.SendText, bit_array.from_string(text), mask)
}

pub fn send_bytes(
  socket: Socket,
  bytes: BitArray,
  mask: frame.Mask,
) -> Result(Nil, LiveError) {
  send(socket, frame.SendBinary, bytes, mask)
}

pub fn send_pong(
  socket: Socket,
  payload: BitArray,
  mask: frame.Mask,
) -> Result(Nil, LiveError) {
  send(socket, frame.SendPong, payload, mask)
}

pub fn receive(socket: Socket, timeout timeout: Int) -> Received {
  receive_by(socket, timing.now() + timeout)
}

fn receive_by(socket: Socket, deadline: Int) -> Received {
  case stream.next(socket.stream) {
    stream.Ready(message:, stream: read) ->
      Arrived(Socket(..socket, stream: read), message)

    stream.Failed(reason) -> dropped(socket, ProtocolFailed(reason))

    stream.Overflowed(bytes) -> dropped(socket, BufferFull(bytes))

    stream.Waiting(stream: read) -> {
      let socket = Socket(..socket, stream: read)
      case ssl_recv_or_wake(socket.ssl, left_of(deadline)) {
        Ok(bytes) ->
          receive_by(
            Socket(..socket, stream: stream.feed(read, bytes)),
            deadline,
          )
        Error(Stalled) -> Silent(socket)
        Error(trouble) -> dropped(socket, trouble_to_error(trouble))
      }
    }
  }
}

fn left_of(deadline: Int) -> Int {
  int.max(0, deadline - timing.now())
}

fn dropped(socket: Socket, error: LiveError) -> Received {
  ssl_close(socket.ssl)
  Dropped(error)
}

pub fn close(
  socket: Socket,
  code: Int,
  reason: String,
  mask: frame.Mask,
) -> Nil {
  let _ = send(socket, frame.SendClose, frame.close_payload(code, reason), mask)
  ssl_close(socket.ssl)
}

pub fn drop(socket: Socket) -> Nil {
  ssl_close(socket.ssl)
}

pub fn accept_for(key: handshake.Key) -> handshake.Accept {
  handshake.accept(hash(Sha, handshake.challenge(key)))
}

fn send(
  socket: Socket,
  kind: frame.Sendable,
  payload: BitArray,
  mask: frame.Mask,
) -> Result(Nil, LiveError) {
  case ssl_send(socket.ssl, frame.encode(kind, payload, mask)) {
    Ok(Nil) -> Ok(Nil)
    Error(trouble) -> {
      ssl_close(socket.ssl)
      Error(trouble_to_error(trouble))
    }
  }
}

type Target {
  Target(host: String, port: Int, path: String)
}

fn target_of(url: String) -> Result(Target, Error) {
  use parsed <- result.try(case uri.parse(url) {
    Ok(parsed) -> Ok(parsed)
    Error(Nil) -> Error(BadUrl(url:, problem: NotParseable))
  })

  use <- bool.guard(
    parsed.scheme != option.Some("wss"),
    Error(BadUrl(url:, problem: NotWss)),
  )

  case parsed.host {
    option.Some("") | option.None -> Error(BadUrl(url:, problem: NoHost))
    option.Some(host) -> {
      use <- bool.guard(
        !ascii(host),
        Error(BadUrl(url:, problem: NonAsciiHost)),
      )
      let port = case parsed.port {
        option.Some(port) -> port
        option.None -> 443
      }
      let path = case parsed.path {
        "" -> "/"
        path -> path
      }
      let path = case parsed.query {
        option.Some(query) -> path <> "?" <> query
        option.None -> path
      }
      Ok(Target(host:, port:, path:))
    }
  }
}

fn ascii(host: String) -> Bool {
  all_ascii(bit_array.from_string(host))
}

fn all_ascii(bytes: BitArray) -> Bool {
  case bytes {
    <<byte, rest:bytes>> if byte < 0x80 -> all_ascii(rest)
    <<>> -> True
    _ -> False
  }
}

fn dial(target: Target, timeout: Int) -> Result(SslSocket, Error) {
  use _ <- result.try(
    ensure_all_started(Ssl)
    |> result.map_error(fn(reason) { SslUnavailable(describe(reason)) }),
  )

  let host = charlist.from_string(target.host)
  let options = [
    Binary,
    Active(False),
    Verify(VerifyPeer),
    Cacerts(cacerts()),
    ServerNameIndication(host),
    CustomizeHostnameCheck([MatchFun(https_match_fun(Https))]),
    Nodelay(True),
    SendTimeout(timeout),
    SendTimeoutClose(True),
  ]

  ssl_connect(host, target.port, options, timeout)
  |> result.map_error(fn(trouble) { ConnectFailed(said(trouble)) })
}

fn said(trouble: Trouble) -> String {
  case trouble {
    Hangup -> "closed"
    Stalled -> "timed out"
    Broken(reason) -> reason
    Raised(reason) -> "ssl raised " <> reason
  }
}

const max_head_bytes: Int = 8192

fn upgrade(
  ssl: SslSocket,
  target: Target,
  key: handshake.Key,
  headers: List(handshake.Header),
  timeout: Int,
) -> Result(BitArray, Error) {
  let request =
    handshake.request(
      host: target.host,
      port: target.port,
      path: target.path,
      key:,
      headers:,
    )

  use _ <- result.try(
    ssl_send(ssl, request)
    |> result.map_error(fn(trouble) { ConnectFailed(said(trouble)) }),
  )
  use head <- result.try(read_head(
    ssl,
    handshake.new(max_head_bytes),
    timing.now() + timeout,
  ))
  let #(response, leftover) = head

  handshake.check(response, accept: accept_for(key))
  |> result.map_error(HandshakeRefused)
  |> result.replace(leftover)
}

fn read_head(
  ssl: SslSocket,
  reader: handshake.Reader,
  deadline: Int,
) -> Result(#(handshake.Response, BitArray), Error) {
  case handshake.next(reader) {
    handshake.Head(response:, rest:) -> Ok(#(response, rest))
    handshake.Malformed(reason) -> Error(HandshakeUnreadable(reason))
    handshake.TooLong(bytes) -> Error(HeadTooLong(bytes))
    handshake.Partial -> {
      case ssl_recv(ssl, left_of(deadline)) {
        Ok(bytes) -> read_head(ssl, handshake.feed(reader, bytes), deadline)
        Error(trouble) -> Error(ConnectFailed(said(trouble)))
      }
    }
  }
}

type Trouble {
  Hangup
  Stalled
  Broken(reason: String)
  Raised(reason: String)
}

fn trouble_to_error(trouble: Trouble) -> LiveError {
  case trouble {
    Hangup -> Closed
    Stalled -> SocketFailed(TimedOut)
    Broken(reason) -> SocketFailed(Broke(reason))
    Raised(reason) -> SocketFailed(Crashed(reason))
  }
}

type Digest {
  Sha
}

type Application {
  Ssl
}

type Scheme {
  Https
}

type Verification {
  VerifyPeer
}

type HostnameCheck {
  MatchFun(Dynamic)
}

type Opt {
  Binary
  Active(Bool)
  Verify(Verification)
  Cacerts(Dynamic)
  ServerNameIndication(charlist.Charlist)
  CustomizeHostnameCheck(List(HostnameCheck))
  Nodelay(Bool)
  SendTimeout(Int)
  SendTimeoutClose(Bool)
}

@external(erlang, "application", "ensure_all_started")
fn ensure_all_started(application: Application) -> Result(Dynamic, Dynamic)

@external(erlang, "public_key", "cacerts_get")
fn cacerts() -> Dynamic

@external(erlang, "public_key", "pkix_verify_hostname_match_fun")
fn https_match_fun(scheme: Scheme) -> Dynamic

@external(erlang, "crypto", "hash")
fn hash(algorithm: Digest, data: BitArray) -> BitArray

@external(erlang, "glyde_websocket_ffi", "connect")
fn ssl_connect(
  host: charlist.Charlist,
  port: Int,
  options: List(Opt),
  timeout: Int,
) -> Result(SslSocket, Trouble)

@external(erlang, "glyde_websocket_ffi", "close")
fn ssl_close(ssl: SslSocket) -> Nil

@external(erlang, "glyde_websocket_ffi", "send")
fn ssl_send(ssl: SslSocket, bytes: BitArray) -> Result(Nil, Trouble)

@external(erlang, "glyde_websocket_ffi", "recv")
fn ssl_recv(ssl: SslSocket, timeout: Int) -> Result(BitArray, Trouble)

@external(erlang, "glyde_websocket_ffi", "recv_or_wake")
fn ssl_recv_or_wake(ssl: SslSocket, timeout: Int) -> Result(BitArray, Trouble)

@external(erlang, "glyde_term_ffi", "describe")
fn describe(reason: Dynamic) -> String
