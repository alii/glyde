import gleam/dynamic/decode
import glyde/internal/decode_error

pub fn describe_names_the_field_test() {
  assert decode_error.describe([
      decode.DecodeError(expected: "String", found: "Int", path: ["user", "id"]),
      decode.DecodeError(expected: "Message", found: "Nil", path: []),
    ])
    == "expected String, found Int at user.id"

  assert decode_error.describe([]) == "it was not the shape we expected"
}

pub fn describe_omits_an_empty_path_test() {
  assert decode_error.describe([
      decode.DecodeError(expected: "Dict", found: "List", path: []),
    ])
    == "expected Dict, found List"
}
