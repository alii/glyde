import gleam/bit_array
import gleam/int
import gleam/string

pub fn encode(text: String) -> String {
  encode_bytes(<<text:utf8>>, "")
}

fn encode_bytes(bytes: BitArray, acc: String) -> String {
  case bytes {
    <<byte, rest:bits>> -> {
      let encoded = case is_unreserved(byte) {
        True -> keep(byte)
        False -> percent(byte)
      }
      encode_bytes(rest, acc <> encoded)
    }
    _ -> acc
  }
}

fn is_unreserved(byte: Int) -> Bool {
  { byte >= 0x61 && byte <= 0x7A }
  || { byte >= 0x41 && byte <= 0x5A }
  || { byte >= 0x30 && byte <= 0x39 }
  || byte == 0x2D
  || byte == 0x2E
  || byte == 0x5F
  || byte == 0x7E
}

fn keep(byte: Int) -> String {
  case bit_array.to_string(<<byte>>) {
    Ok(character) -> character
    Error(Nil) -> percent(byte)
  }
}

fn percent(byte: Int) -> String {
  "%" <> string.pad_start(int.to_base16(byte), to: 2, with: "0")
}
