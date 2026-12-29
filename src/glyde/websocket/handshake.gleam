import gleam/bit_array
import gleam/bool
import gleam/int
import gleam/list
import gleam/result
import gleam/string

const guid = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"

pub opaque type Key {
  Key(encoded: String)
}

pub opaque type Accept {
  Accept(encoded: String)
}

pub fn key(nonce: BitArray) -> Result(Key, Int) {
  case bit_array.byte_size(nonce) {
    16 -> Ok(Key(bit_array.base64_encode(nonce, True)))
    size -> Error(size)
  }
}

pub fn challenge(key: Key) -> BitArray {
  bit_array.from_string(key.encoded <> guid)
}

pub fn accept(digest: BitArray) -> Accept {
  Accept(bit_array.base64_encode(digest, True))
}

pub opaque type Header {
  Header(name: String, value: String)
}

pub type HeaderProblem {
  Owned(name: String)

  NotAToken(name: String)

  Splittable
}

const tchars = "!#$%&'*+-.^_`|~0123456789abcdefghijklmnopqrstuvwxyz"

pub fn header(name: String, value: String) -> Result(Header, HeaderProblem) {
  let name = string.lowercase(string.trim(name))
  use <- bool.guard(ours(name), Error(Owned(name)))
  use <- bool.guard(!is_token(name), Error(NotAToken(name)))
  use <- bool.guard(splittable(value), Error(Splittable))
  Ok(Header(name:, value:))
}

fn is_token(name: String) -> Bool {
  name != "" && list.all(string.to_graphemes(name), string.contains(tchars, _))
}

pub fn request(
  host host: String,
  port port: Int,
  path path: String,
  key key: Key,
  headers headers: List(Header),
) -> BitArray {
  let authority = case port {
    443 -> host
    port -> host <> ":" <> int.to_string(port)
  }

  let lines = [
    "GET " <> path <> " HTTP/1.1",
    "host: " <> authority,
    "upgrade: websocket",
    "connection: Upgrade",
    "sec-websocket-key: " <> key.encoded,
    "sec-websocket-version: 13",
    ..list.map(headers, written)
  ]

  bit_array.from_string(string.join(lines, "\r\n") <> "\r\n\r\n")
}

fn written(header: Header) -> String {
  header.name <> ": " <> header.value
}

fn ours(name: String) -> Bool {
  case name {
    "host"
    | "upgrade"
    | "connection"
    | "sec-websocket-key"
    | "sec-websocket-version"
    | "sec-websocket-extensions"
    | "sec-websocket-protocol" -> True
    _ -> False
  }
}

fn splittable(text: String) -> Bool {
  string.contains(text, "\r") || string.contains(text, "\n")
}

pub type Response {
  Response(status: Int, headers: List(#(String, String)))
}

pub opaque type Reader {
  Reader(buffer: BitArray, max_bytes: Int)
}

pub fn new(max_bytes: Int) -> Reader {
  Reader(buffer: <<>>, max_bytes:)
}

pub fn feed(reader: Reader, bytes: BitArray) -> Reader {
  Reader(..reader, buffer: bit_array.append(reader.buffer, bytes))
}

pub type Next {
  Head(response: Response, rest: BitArray)

  Partial

  Malformed(reason: ParseError)

  TooLong(bytes: Int)
}

pub type ParseError {
  HeadNotText
  StatusNotHttp(line: String)
  HeaderWithoutColon(line: String)
}

pub fn parse_error_to_string(error: ParseError) -> String {
  case error {
    HeadNotText -> "response head is not text"
    StatusNotHttp(line) -> "status line is not HTTP: " <> line
    HeaderWithoutColon(line) -> "header line has no colon: " <> line
  }
}

pub fn next(reader: Reader) -> Next {
  case scan(reader.buffer, 0) {
    Error(Nil) -> {
      let held = bit_array.byte_size(reader.buffer)
      use <- bool.guard(held > reader.max_bytes, TooLong(held))
      Partial
    }
    Ok(#(length, rest)) ->
      case
        bit_array.slice(reader.buffer, 0, length)
        |> result.try(bit_array.to_string)
      {
        Error(Nil) -> Malformed(HeadNotText)
        Ok(head) -> lines_of(head, rest)
      }
  }
}

fn scan(bytes: BitArray, seen: Int) -> Result(#(Int, BitArray), Nil) {
  case bytes {
    <<13, 10, 13, 10, rest:bytes>> -> Ok(#(seen, rest))
    <<_, more:bytes>> -> scan(more, seen + 1)
    _ -> Error(Nil)
  }
}

fn lines_of(head: String, rest: BitArray) -> Next {
  let #(status, lines) = case string.split_once(head, "\r\n") {
    Ok(#(status, headers)) -> #(status, string.split(headers, "\r\n"))
    Error(Nil) -> #(head, [])
  }

  case status_of(status), headers_of(lines, []) {
    Ok(status), Ok(headers) -> Head(Response(status:, headers:), rest)
    Error(reason), _ | _, Error(reason) -> Malformed(reason)
  }
}

fn status_of(line: String) -> Result(Int, ParseError) {
  case string.split(line, " ") {
    [version, code, ..] ->
      case string.starts_with(version, "HTTP/"), int.parse(code) {
        True, Ok(code) -> Ok(code)
        _, _ -> Error(StatusNotHttp(line))
      }
    _ -> Error(StatusNotHttp(line))
  }
}

fn headers_of(
  lines: List(String),
  acc: List(#(String, String)),
) -> Result(List(#(String, String)), ParseError) {
  case lines {
    [] -> Ok(list.reverse(acc))
    [line, ..rest] ->
      case string.split_once(line, ":") {
        Error(Nil) -> Error(HeaderWithoutColon(line))
        Ok(#(name, value)) -> {
          let name = string.lowercase(string.trim(name))
          headers_of(rest, [#(name, string.trim(value)), ..acc])
        }
      }
  }
}

pub type Failure {
  NotSwitching(status: Int)
  MissingHeader(name: String)
  WrongHeader(name: String, value: String)
  RepeatedHeader(name: String)
  UnwantedHeader(name: String, value: String)
}

pub fn check(
  response: Response,
  accept accept: Accept,
) -> Result(Nil, Failure) {
  use <- bool.guard(
    response.status != 101,
    Error(NotSwitching(response.status)),
  )
  use <- require(response, "upgrade", is_websocket)
  use <- require(response, "connection", has_upgrade)
  use <- require(response, "sec-websocket-accept", fn(value) {
    value == accept.encoded
  })
  use <- refuse(response, "sec-websocket-extensions")
  use <- refuse(response, "sec-websocket-protocol")
  Ok(Nil)
}

fn is_websocket(value: String) -> Bool {
  string.lowercase(value) == "websocket"
}

fn has_upgrade(value: String) -> Bool {
  string.split(value, ",")
  |> list.any(fn(token) { string.lowercase(string.trim(token)) == "upgrade" })
}

fn require(
  response: Response,
  name: String,
  good: fn(String) -> Bool,
  then: fn() -> Result(Nil, Failure),
) -> Result(Nil, Failure) {
  case list.key_filter(response.headers, name) {
    [] -> Error(MissingHeader(name))
    [value] ->
      case good(value) {
        True -> then()
        False -> Error(WrongHeader(name, value))
      }
    [_, _, ..] -> Error(RepeatedHeader(name))
  }
}

fn refuse(
  response: Response,
  name: String,
  then: fn() -> Result(Nil, Failure),
) -> Result(Nil, Failure) {
  case list.filter(list.key_filter(response.headers, name), fn(v) { v != "" }) {
    [] -> then()
    [value, ..] -> Error(UnwantedHeader(name, value))
  }
}

pub fn failure_to_string(failure: Failure) -> String {
  case failure {
    NotSwitching(status) ->
      "upgrade refused with status " <> int.to_string(status)
    MissingHeader(name) -> "no " <> name <> " header"
    WrongHeader(name, value) -> name <> " header says " <> value
    RepeatedHeader(name) -> "more than one " <> name <> " header"
    UnwantedHeader(name, value) ->
      name <> " header offers " <> value <> ", which we did not ask for"
  }
}
