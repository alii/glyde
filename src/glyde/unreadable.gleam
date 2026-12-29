import gleam/dict
import gleam/dynamic/decode.{type Decoder}
import gleam/json.{type Json}

pub type Unreadable {
  Unreadable(type_: Int, data: Json)
}

pub type Readable(a) =
  Result(a, Unreadable)

pub fn to_json(value: Readable(a), with encode: fn(a) -> Json) -> Json {
  case value {
    Ok(known) -> encode(known)
    Error(Unreadable(type_: _, data:)) -> data
  }
}

@internal
pub fn decoder(inner: Decoder(Result(a, Int))) -> Decoder(Readable(a)) {
  use found <- decode.then(inner)
  case found {
    Ok(known) -> decode.success(Ok(known))
    Error(type_) -> {
      use data <- decode.map(json_decoder())
      Error(Unreadable(type_:, data:))
    }
  }
}

fn json_decoder() -> Decoder(Json) {
  use <- decode.recursive
  decode.one_of(decode.map(decode.string, json.string), or: [
    decode.map(decode.bool, json.bool),
    decode.map(decode.int, json.int),
    decode.map(decode.float, json.float),
    decode.map(decode.list(json_decoder()), json.preprocessed_array),
    decode.map(decode.dict(decode.string, json_decoder()), fn(entries) {
      json.object(dict.to_list(entries))
    }),
    decode.success(json.null()),
  ])
}
