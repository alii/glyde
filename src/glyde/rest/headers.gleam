import gleam/dynamic/decode.{type Decoder}
import gleam/float
import gleam/int
import gleam/json
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string
import glyde/rest/limiter.{GlobalScope, SharedScope, UserScope}
import glyde/wire

pub type Scope =
  limiter.Scope

pub type ScopeHeader {
  Named(Scope)
  Unnamed(String)
  Missing
}

pub type BodyEvidence {
  RateLimitBody(global: Bool)
  UnreadableBody(error: json.DecodeError)
}

pub type Outcome =
  limiter.Outcome

pub const fallback_retry_ms: Int = 5000

const max_exact: Int = 9_007_199_254_740_991

const max_exact_float: Float = 9_007_199_254_740_991.0

pub fn outcome(
  status status: Int,
  headers headers: List(#(String, String)),
  body body: BitArray,
) -> Outcome {
  case status {
    429 -> throttled(headers, body)

    401 -> limiter.Rejected(limiter.Unauthorized)
    403 -> limiter.Rejected(limiter.Forbidden)

    _ ->
      case rate_limit(headers) {
        Some(rate) -> limiter.Learned(rate)
        None -> limiter.Opaque
      }
  }
}

pub fn seconds_to_ms(raw: String) -> Result(Int, Nil) {
  let text = string.trim(raw)
  case string.starts_with(text, "-") {
    True -> string.drop_start(text, 1) |> positive_ms |> result.replace(0)
    False -> positive_ms(text)
  }
}

fn positive_ms(text: String) -> Result(Int, Nil) {
  case string.split_once(text, ".") {
    Error(Nil) -> {
      use seconds <- result.try(int.parse(text))
      exact(seconds * 1000)
    }
    Ok(#(whole, fraction)) -> {
      use seconds <- result.try(seconds_part(whole))
      use millis <- result.try(millis_part(fraction))
      exact(seconds * 1000 + millis)
    }
  }
}

fn exact(value: Int) -> Result(Int, Nil) {
  case value <= max_exact && value >= -max_exact {
    True -> Ok(value)
    False -> Error(Nil)
  }
}

fn seconds_part(text: String) -> Result(Int, Nil) {
  case text {
    "" -> Ok(0)
    _ -> int.parse(text)
  }
}

fn millis_part(text: String) -> Result(Int, Nil) {
  case list.all(string.to_graphemes(text), is_digit) {
    False -> Error(Nil)
    True -> {
      use millis <- result.try(
        string.slice(text, at_index: 0, length: 3)
        |> string.pad_end(to: 3, with: "0")
        |> int.parse,
      )
      case
        string.drop_start(text, 3) |> string.to_graphemes |> list.any(nonzero)
      {
        True -> Ok(millis + 1)
        False -> Ok(millis)
      }
    }
  }
}

fn is_digit(grapheme: String) -> Bool {
  case grapheme {
    "0" | "1" | "2" | "3" | "4" | "5" | "6" | "7" | "8" | "9" -> True
    _ -> False
  }
}

fn nonzero(grapheme: String) -> Bool {
  grapheme != "0"
}

fn rate_limit(headers: List(#(String, String))) -> Option(limiter.Counters) {
  let rate =
    limiter.Counters(
      bucket: header(headers, "x-ratelimit-bucket"),
      limit: whole_number(headers, "x-ratelimit-limit"),
      remaining: whole_number(headers, "x-ratelimit-remaining")
        |> option.map(int.max(_, 0)),
      reset_after_ms: delay(headers, "x-ratelimit-reset-after"),
    )

  case rate {
    limiter.Counters(None, None, None, None) -> None
    _ -> Some(rate)
  }
}

fn throttled(headers: List(#(String, String)), body: BitArray) -> Outcome {
  let #(said_wait, said) = read_body(body)
  limiter.Throttled(
    retry_after_ms: wait(headers, said_wait),
    scope: resolve_scope(headers, said),
    bucket: header(headers, "x-ratelimit-bucket"),
  )
}

fn read_body(body: BitArray) -> #(Option(Int), BodyEvidence) {
  case json.parse_bits(body, rate_limit_body()) {
    Ok(#(seconds, global)) -> #(millis(seconds), RateLimitBody(global:))
    Error(error) -> #(None, UnreadableBody(error:))
  }
}

fn wait(headers: List(#(String, String)), from_body: Option(Int)) -> Int {
  case delay(headers, "retry-after"), from_body {
    Some(from_header), Some(from_body) -> int.max(from_header, from_body)
    Some(ms), None | None, Some(ms) -> ms
    None, None -> fallback_retry_ms
  }
}

fn millis(seconds: Float) -> Option(Int) {
  let ms = seconds *. 1000.0
  case seconds <=. 0.0, ms >. max_exact_float {
    True, _ -> Some(0)
    _, True -> None
    _, _ -> Some(float.round(float.ceiling(ms)))
  }
}

fn rate_limit_body() -> Decoder(#(Float, Bool)) {
  use retry_after <- decode.field("retry_after", wire.number())
  use global <- wire.flag_field("global", False)
  decode.success(#(retry_after, global))
}

pub fn scope_header(headers: List(#(String, String))) -> ScopeHeader {
  case header(headers, "x-ratelimit-scope") {
    Some("user") -> Named(UserScope)
    Some("shared") -> Named(SharedScope)
    Some("global") -> Named(GlobalScope)
    Some(other) -> Unnamed(other)
    None -> Missing
  }
}

pub fn resolve_scope(
  headers: List(#(String, String)),
  body: BodyEvidence,
) -> Scope {
  case scope_header(headers) {
    Named(named) -> named

    Unnamed(_) | Missing ->
      case
        body,
        header(headers, "x-ratelimit-global"),
        header(headers, "x-ratelimit-bucket")
      {
        RateLimitBody(global: True), _, _ -> GlobalScope
        _, Some("true"), _ -> GlobalScope

        UnreadableBody(..), None, None -> GlobalScope

        _, _, _ -> UserScope
      }
  }
}

fn whole_number(headers: List(#(String, String)), name: String) -> Option(Int) {
  use raw <- option.then(header(headers, name))
  string.trim(raw)
  |> int.parse
  |> result.try(exact)
  |> option.from_result
}

fn delay(headers: List(#(String, String)), name: String) -> Option(Int) {
  use raw <- option.then(header(headers, name))
  seconds_to_ms(raw) |> option.from_result
}

pub fn header(
  headers: List(#(String, String)),
  name: String,
) -> Option(String) {
  let name = string.lowercase(name)
  case list.find(headers, fn(pair) { string.lowercase(pair.0) == name }) {
    Ok(#(_, value)) -> Some(value)
    Error(Nil) -> None
  }
}
