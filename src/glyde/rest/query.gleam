import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string
import glyde/id.{type Id}
import glyde/internal/percent

pub opaque type Param {
  Param(key: String, value: String)
}

pub fn to_string(params: List(Param)) -> Option(String) {
  case params {
    [] -> None
    _ ->
      params
      |> list.map(fn(param) {
        percent.encode(param.key) <> "=" <> percent.encode(param.value)
      })
      |> string.join("&")
      |> Some
  }
}

pub fn opt(
  key: String,
  value: Option(a),
  with encode: fn(a) -> String,
) -> List(Param) {
  case value {
    None -> []
    Some(value) -> [Param(key, encode(value))]
  }
}

pub fn one(key: String, value: a, with encode: fn(a) -> String) -> List(Param) {
  [Param(key, encode(value))]
}

pub fn repeat(
  key: String,
  values: List(a),
  with encode: fn(a) -> String,
) -> List(Param) {
  list.map(values, fn(value) { Param(key, encode(value)) })
}

pub fn comma(
  key: String,
  values: List(a),
  with encode: fn(a) -> String,
) -> List(Param) {
  case values {
    [] -> []
    _ -> [Param(key, list.map(values, encode) |> string.join(","))]
  }
}

pub fn number(value: Int) -> String {
  int.to_string(value)
}

pub fn flag(value: Bool) -> String {
  case value {
    True -> "true"
    False -> "false"
  }
}

pub fn snowflake(value: Id(kind)) -> String {
  id.to_string(value)
}

pub fn text(value: String) -> String {
  value
}

pub type Page(kind) {
  Before(Id(kind))
  After(Id(kind))
}

pub fn page(cursor: Option(Page(kind))) -> List(Param) {
  case cursor {
    None -> []
    Some(Before(id)) -> one("before", id, snowflake)
    Some(After(id)) -> one("after", id, snowflake)
  }
}
