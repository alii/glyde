import gleam/bit_array
import gleam/dynamic/decode.{type Decoder}
import gleam/http.{Delete, Get, Https, Patch, Post, Put}
import gleam/http/request.{type Request, Request}
import gleam/int
import gleam/json
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import glyde/internal/percent
import glyde/internal/version
import glyde/rest/body.{type Body, type Boundary, type Wire}
import glyde/rest/error.{type ApiError}
import glyde/rest/query.{type Param}
import glyde/rest/route.{
  type Route, Aged, Named, method as route_method, with_sublimit,
} as _
import glyde/rest/seg.{type Seg}

pub const host: String = "discord.com"

pub const api_version: Int = version.number

pub const base_url: String = "https://discord.com/api/v10"

pub const user_agent: String =
  "DiscordBot (https://github.com/alii/glyde, 1.0.0)"

pub const boundary: Boundary = body.default_boundary

pub opaque type Token {
  Token(authorization: fn() -> Option(String))
}

pub fn bot(token: String) -> Token {
  Token(fn() { Some("Bot " <> token) })
}

pub fn bearer(token: String) -> Token {
  Token(fn() { Some("Bearer " <> token) })
}

pub fn unauthenticated() -> Token {
  Token(fn() { None })
}

pub type Config {
  Config(
    token: Token,
    host: String,
    api_version: Int,
    user_agent: String,
    boundary: Boundary,
  )
}

pub fn config(token: Token) -> Config {
  Config(token:, host:, api_version:, user_agent:, boundary:)
}

pub fn with_token(config: Config, token: Token) -> Config {
  Config(..config, token:)
}

pub opaque type Call(a) {
  Call(
    route: Route,
    path: String,
    query: List(Param),
    reason: Option(String),
    body: Body,
    expect: Expect(a),
    auth: Auth,
  )
}

type Auth {
  FromConfig
  InPath
}

pub type Expect(a) {
  Decoded(Decoder(a))
  NoContent(a)
}

pub type Failure =
  ApiError

pub fn get(segments: List(Seg), expect: Expect(a)) -> Call(a) {
  build(Get, segments, body.NoBody, expect)
}

pub fn post(segments: List(Seg), body: Body, expect: Expect(a)) -> Call(a) {
  build(Post, segments, body, expect)
}

pub fn patch(segments: List(Seg), body: Body, expect: Expect(a)) -> Call(a) {
  build(Patch, segments, body, expect)
}

pub fn put(segments: List(Seg), body: Body, expect: Expect(a)) -> Call(a) {
  build(Put, segments, body, expect)
}

pub fn delete(segments: List(Seg), expect: Expect(a)) -> Call(a) {
  build(Delete, segments, body.NoBody, expect)
}

fn build(
  method: http.Method,
  segments: List(Seg),
  content: Body,
  expect: Expect(a),
) -> Call(a) {
  let seg.Resolved(path:, route:, in_path_auth:) = seg.resolve(method, segments)
  let auth = case in_path_auth {
    True -> InPath
    False -> FromConfig
  }
  Call(route:, path:, query: [], reason: None, body: content, expect:, auth:)
}

pub fn query(call: Call(a), params: List(Param)) -> Call(a) {
  Call(..call, query: list.append(call.query, params))
}

pub fn reason(call: Call(a), why: String) -> Call(a) {
  case why {
    "" -> Call(..call, reason: None)
    _ -> Call(..call, reason: Some(why))
  }
}

pub fn split_bucket(call: Call(a), name: String) -> Call(a) {
  Call(..call, route: with_sublimit(call.route, Named(name)))
}

pub fn age_bucket(call: Call(a), created_at_ms: Int) -> Call(a) {
  Call(..call, route: with_sublimit(call.route, Aged(created_at_ms)))
}

pub fn route(call: Call(a)) -> Route {
  call.route
}

pub fn request(config: Config, call: Call(a)) -> Request(Wire) {
  let #(content_type, wire) = body.encode(call.body, boundary: config.boundary)
  Request(
    method: route_method(call.route),
    headers: headers_for(config, call, content_type),
    body: wire,
    scheme: Https,
    host: config.host,
    port: None,
    path: "/api/v" <> int.to_string(config.api_version) <> call.path,
    query: query.to_string(call.query),
  )
}

pub fn request_bytes(config: Config, call: Call(a)) -> Request(BitArray) {
  request.map(request(config, call), body.to_bits)
}

pub fn response(
  call: Call(a),
  status status: Int,
  headers headers: List(#(String, String)),
  body body: BitArray,
) -> Result(a, Failure) {
  case status >= 200 && status < 300, call.expect {
    True, NoContent(value) -> Ok(value)
    True, Decoded(decoder) -> {
      use text <- result.try(read_body(status, headers, body))
      json.parse(text, decoder)
      |> result.map_error(error.malformed(status:, error: _, raw: text))
    }
    False, _ -> {
      use text <- result.try(read_body(status, headers, body))
      Error(error.from_response(status:, headers:, body: text))
    }
  }
}

fn read_body(
  status: Int,
  headers: List(#(String, String)),
  body: BitArray,
) -> Result(String, Failure) {
  case bit_array.to_string(body) {
    Ok(text) -> Ok(text)
    Error(Nil) ->
      Error(error.not_text(status:, headers:, bytes: bit_array.byte_size(body)))
  }
}

fn headers_for(
  config: Config,
  call: Call(a),
  content_type: Option(String),
) -> List(#(String, String)) {
  let authorization = case call.auth {
    FromConfig -> config.token.authorization()
    InPath -> None
  }
  [
    option.map(authorization, fn(value) { #("authorization", value) }),
    Some(#("user-agent", config.user_agent)),
    option.map(content_type, fn(value) { #("content-type", value) }),
    option.map(call.reason, fn(why) {
      #("x-audit-log-reason", percent.encode(why))
    }),
  ]
  |> list.filter_map(option.to_result(_, Nil))
}
