import gleam/dict.{type Dict}
import gleam/dynamic/decode.{type Decoder}
import gleam/float
import gleam/int
import gleam/json.{type Json}
import gleam/list
import gleam/option.{type Option, None, Some}
import glyde/field.{type Field, Absent, Null, Present}

pub fn opt(value: Option(a)) -> Field(a) {
  field.from_option(value)
}

pub fn opt_list(values: List(a)) -> Field(List(a)) {
  case values {
    [] -> Absent
    _ -> Present(values)
  }
}

pub fn object(entries: List(#(String, Field(Json)))) -> Json {
  json.object(list.filter_map(entries, resolve))
}

pub fn entries(entries: List(#(String, Field(Json)))) -> List(#(String, Json)) {
  list.filter_map(entries, resolve)
}

fn resolve(entry: #(String, Field(Json))) -> Result(#(String, Json), Nil) {
  let #(key, value) = entry
  case value {
    Absent -> Error(Nil)
    Null -> Ok(#(key, json.null()))
    Present(encoded) -> Ok(#(key, encoded))
  }
}

pub fn put(value: Field(a), with encode: fn(a) -> Json) -> Field(Json) {
  field.map(value, encode)
}

pub fn put_list(
  values: Field(List(a)),
  with encode: fn(a) -> Json,
) -> Field(Json) {
  field.map(values, fn(items) { json.array(items, encode) })
}

pub fn number() -> Decoder(Float) {
  decode.one_of(decode.float, or: [decode.map(decode.int, int.to_float)])
  |> decode.map(fold_negative_zero)
  |> decode.then(exact_float)
}

pub fn integer() -> Decoder(Int) {
  decode.one_of(decode.int, or: [decode.then(decode.float, whole)])
  |> decode.then(exact)
}

pub fn number_json(value: Float) -> Json {
  case float.floor(value) == value && within_exact(value) {
    True -> json.int(float.round(value))
    False -> json.float(value)
  }
}

fn fold_negative_zero(value: Float) -> Float {
  value +. 0.0
}

const max_exact: Int = 9_007_199_254_740_991

fn exact(value: Int) -> Decoder(Int) {
  case value <= max_exact && value >= -max_exact {
    True -> decode.success(value)
    False -> decode.failure(0, "Int within 2^53")
  }
}

fn exact_float(value: Float) -> Decoder(Float) {
  case within_exact(value) {
    True -> decode.success(value)
    False -> decode.failure(0.0, "Float within 2^53")
  }
}

fn within_exact(value: Float) -> Bool {
  float.absolute_value(value) <=. int.to_float(max_exact)
}

fn whole(value: Float) -> Decoder(Int) {
  case float.floor(value) == value {
    True -> decode.success(float.round(value))
    False -> decode.failure(0, "Int")
  }
}

pub fn opt_field(
  name: String,
  inner: Decoder(a),
  next: fn(Option(a)) -> Decoder(b),
) -> Decoder(b) {
  decode.optional_field(name, None, decode.optional(inner), next)
}

pub fn nullable_field(
  name: String,
  inner: Decoder(a),
  next: fn(Option(a)) -> Decoder(b),
) -> Decoder(b) {
  decode.field(name, decode.optional(inner), next)
}

pub fn lenient(inner: Decoder(a), default: a) -> Decoder(a) {
  decode.one_of(inner, or: [decode.success(default)])
}

pub fn soft_field(
  name: String,
  inner: Decoder(a),
  next: fn(Option(a)) -> Decoder(b),
) -> Decoder(b) {
  decode.optional_field(name, None, lenient(decode.optional(inner), None), next)
}

pub fn defaulted_field(
  name: String,
  inner: Decoder(a),
  default: a,
  next: fn(a) -> Decoder(b),
) -> Decoder(b) {
  decode.optional_field(
    name,
    default,
    decode.optional(inner) |> decode.map(null_as(_, default)),
    next,
  )
}

fn null_as(value: Option(a), default: a) -> a {
  case value {
    Some(value) -> value
    None -> default
  }
}

pub fn list_field(
  name: String,
  inner: Decoder(a),
  next: fn(List(a)) -> Decoder(b),
) -> Decoder(b) {
  defaulted_field(name, decode.list(inner), [], next)
}

pub fn known_field(
  name: String,
  from_int: fn(Int) -> Result(a, Int),
  next: fn(Option(Result(a, Int))) -> Decoder(b),
) -> Decoder(b) {
  opt_field(name, integer() |> decode.map(from_int), next)
}

pub fn kind_field(
  name: String,
  from_int: fn(Int) -> Result(a, Int),
  next: fn(Result(a, Int)) -> Decoder(b),
) -> Decoder(b) {
  decode.field(name, integer() |> decode.map(from_int), next)
}

pub fn kind_or(
  name: String,
  from_int: fn(Int) -> Result(a, Int),
  default: a,
  next: fn(Result(a, Int)) -> Decoder(b),
) -> Decoder(b) {
  defaulted_field(name, integer() |> decode.map(from_int), Ok(default), next)
}

pub fn kind_json(value: Result(a, Int), to_int: fn(a) -> Int) -> Json {
  case value {
    Ok(known) -> json.int(to_int(known))
    Error(unknown) -> json.int(unknown)
  }
}

pub fn strict(
  from_int: fn(Int) -> Result(a, Int),
  zero: a,
  expected: String,
) -> Decoder(a) {
  use value <- decode.then(integer())
  case from_int(value) {
    Ok(known) -> decode.success(known)
    Error(unknown) ->
      decode.failure(zero, expected <> ", not " <> int.to_string(unknown))
  }
}

pub fn known_list_field(
  name: String,
  inner: Decoder(Option(a)),
  next: fn(List(a)) -> Decoder(b),
) -> Decoder(b) {
  defaulted_field(
    name,
    decode.list(inner) |> decode.map(option.values),
    [],
    next,
  )
}

pub fn dict_field(
  name: String,
  key: Decoder(k),
  value: Decoder(v),
  next: fn(Dict(k, v)) -> Decoder(b),
) -> Decoder(b) {
  defaulted_field(name, decode.dict(key, value), dict.new(), next)
}

pub fn flag_field(
  name: String,
  default: Bool,
  next: fn(Bool) -> Decoder(a),
) -> Decoder(a) {
  defaulted_field(name, decode.bool, default, next)
}

pub fn tri_field(
  name: String,
  inner: Decoder(a),
  next: fn(Field(a)) -> Decoder(b),
) -> Decoder(b) {
  decode.optional_field(
    name,
    Absent,
    decode.optional(inner) |> decode.map(field.or_null),
    next,
  )
}

pub fn present_field(name: String, next: fn(Bool) -> Decoder(a)) -> Decoder(a) {
  decode.optional_field(name, False, decode.success(True), next)
}

pub fn null_flag(value: Bool) -> Field(Json) {
  case value {
    True -> Null
    False -> Absent
  }
}

pub fn flag(value: Bool) -> Field(Json) {
  case value {
    True -> Present(json.bool(True))
    False -> Absent
  }
}

pub fn int_field(
  name: String,
  default: Int,
  next: fn(Int) -> Decoder(a),
) -> Decoder(a) {
  defaulted_field(name, integer(), default, next)
}

pub fn enum_field(
  name: String,
  from_int: fn(Int) -> a,
  next: fn(a) -> Decoder(b),
) -> Decoder(b) {
  int_field(name, 0, fn(value) { next(from_int(value)) })
}

pub fn string_field(
  name: String,
  default: String,
  next: fn(String) -> Decoder(a),
) -> Decoder(a) {
  defaulted_field(name, decode.string, default, next)
}
