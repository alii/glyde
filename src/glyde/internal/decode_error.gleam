import gleam/dynamic/decode
import gleam/json
import gleam/string

pub fn describe(errors: List(decode.DecodeError)) -> String {
  case errors {
    [] -> "it was not the shape we expected"
    [decode.DecodeError(expected:, found:, path:), ..] ->
      "expected "
      <> expected
      <> ", found "
      <> found
      <> case path {
        [] -> ""
        path -> " at " <> string.join(path, ".")
      }
  }
}

pub fn describe_json(error: json.DecodeError) -> String {
  case error {
    json.UnexpectedEndOfInput -> "the JSON stopped early"
    json.UnexpectedByte(byte) -> "unexpected byte " <> byte
    json.UnexpectedSequence(text) -> "unexpected " <> text
    json.UnableToDecode(errors) -> describe(errors)
  }
}
