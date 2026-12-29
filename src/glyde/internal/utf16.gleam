import gleam/list
import gleam/string

pub fn length(text: String) -> Int {
  string.to_utf_codepoints(text)
  |> list.fold(0, fn(total, codepoint) {
    case string.utf_codepoint_to_int(codepoint) >= 0x10000 {
      True -> total + 2
      False -> total + 1
    }
  })
}
