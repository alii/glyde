import gleam/bit_array
import gleam/int
import gleam/json.{type Json}
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/set.{type Set}
import gleam/string

const json_type = "application/json"

const multipart_type = "multipart/form-data"

pub type Body {
  NoBody

  Form(payload: List(#(String, Json)), files: List(File))

  Finished(payload: Json, files: List(File))

  JsonArray(items: List(Json))
}

pub fn json(fields: List(#(String, Json))) -> Body {
  Form(payload: fields, files: [])
}

pub fn json_array(items: List(Json)) -> Body {
  JsonArray(items:)
}

pub type File {
  File(filename: String, content_type: String, data: BitArray)
}

pub type Wire {
  Empty
  Text(String)
  Bytes(BitArray)
}

pub opaque type Boundary {
  Boundary(text: String)
}

pub type InvalidBoundary {
  BoundaryEmpty
  BoundaryTooLong(length: Int)
  BoundaryIllegalCharacter(character: String)
  BoundaryTrailingSpace
}

pub const default_boundary: Boundary =
  Boundary("glydeBoundary7Zx3Qv9Kw1Mn5Bt2Rc8Yd4Hj6Fs")

pub fn boundary(text: String) -> Result(Boundary, InvalidBoundary) {
  let points = string.to_utf_codepoints(text)
  case list.length(points) {
    0 -> Error(BoundaryEmpty)
    length if length > 70 -> Error(BoundaryTooLong(length:))
    _ ->
      case list.find(points, fn(point) { !is_bchar(point) }) {
        Ok(bad) ->
          Error(BoundaryIllegalCharacter(string.from_utf_codepoints([bad])))
        Error(Nil) ->
          case string.ends_with(text, " ") {
            True -> Error(BoundaryTrailingSpace)
            False -> Ok(Boundary(text))
          }
      }
  }
}

pub fn boundary_to_string(boundary: Boundary) -> String {
  boundary.text
}

fn is_bchar(point: UtfCodepoint) -> Bool {
  case string.utf_codepoint_to_int(point) {
    code if code >= 48 && code <= 57 -> True
    code if code >= 65 && code <= 90 -> True
    code if code >= 97 && code <= 122 -> True
    32 | 39 | 40 | 41 | 43 | 44 | 45 | 46 | 47 | 58 | 61 | 63 | 95 -> True
    _ -> False
  }
}

pub fn encode(
  body: Body,
  boundary boundary: Boundary,
) -> #(Option(String), Wire) {
  case body {
    NoBody -> #(None, Empty)

    Form(payload, []) -> as_json(json.object(payload))
    Form(payload, files) ->
      as_multipart(
        json.object(with_attachments(payload, files)),
        files,
        boundary,
      )

    Finished(payload, []) -> as_json(payload)
    Finished(payload, files) -> as_multipart(payload, files, boundary)

    JsonArray(items) -> as_json(json.preprocessed_array(items))
  }
}

fn as_json(document: Json) -> #(Option(String), Wire) {
  #(Some(json_type), Text(json.to_string(document)))
}

fn as_multipart(
  document: Json,
  files: List(File),
  boundary: Boundary,
) -> #(Option(String), Wire) {
  let #(written, bytes) =
    uncollided(json.to_string(document), files, boundary.text)
  #(Some(multipart_type <> "; boundary=\"" <> written <> "\""), Bytes(bytes))
}

pub fn to_bits(wire: Wire) -> BitArray {
  case wire {
    Empty -> <<>>
    Text(text) -> bit_array.from_string(text)
    Bytes(data) -> data
  }
}

pub fn boundary_collides(body: Body, boundary: Boundary) -> Bool {
  case body {
    Form(payload, [_, ..] as files) ->
      collides(
        json.to_string(json.object(with_attachments(payload, files))),
        files,
        boundary,
      )

    Finished(payload, [_, ..] as files) ->
      collides(json.to_string(payload), files, boundary)

    _ -> False
  }
}

fn collides(payload: String, files: List(File), boundary: Boundary) -> Bool {
  let bytes = multipart(payload, files, boundary.text)
  list.length(delimiters_in(bytes, boundary.text)) > delimiters_written(files)
}

fn uncollided(
  payload: String,
  files: List(File),
  boundary: String,
) -> #(String, BitArray) {
  let bytes = multipart(payload, files, boundary)
  let found = delimiters_in(bytes, boundary)
  case list.length(found) > delimiters_written(files) {
    True -> uncollided(payload, files, boundary <> escape_run(bytes, found))
    False -> #(boundary, bytes)
  }
}

fn delimiters_written(files: List(File)) -> Int {
  2 + list.length(files)
}

fn delimiters_in(bytes: BitArray, boundary: String) -> List(#(Int, Int)) {
  binary_matches(
    bit_array.pad_to_bytes(bytes),
    bit_array.from_string("--" <> boundary),
  )
}

fn escape_run(bytes: BitArray, found: List(#(Int, Int))) -> String {
  let width = string.length(int.to_string(list.length(found)))
  let taken =
    found
    |> list.filter_map(fn(delimiter) {
      let #(at, size) = delimiter
      bit_array.slice(bytes, at + size, width)
      |> result.try(bit_array.to_string)
    })
    |> set.from_list

  first_free(0, width, taken)
}

fn first_free(from: Int, width: Int, taken: Set(String)) -> String {
  let candidate = string.pad_start(int.to_string(from), to: width, with: "0")
  case set.contains(taken, candidate) {
    True -> first_free(from + 1, width, taken)
    False -> candidate
  }
}

@external(erlang, "binary", "matches")
fn binary_matches(subject: BitArray, pattern: BitArray) -> List(#(Int, Int)) {
  case bit_array.byte_size(pattern) {
    0 -> []
    size -> scan_matches(subject, pattern, size, 0, [])
  }
}

fn scan_matches(
  subject: BitArray,
  pattern: BitArray,
  size: Int,
  at: Int,
  found: List(#(Int, Int)),
) -> List(#(Int, Int)) {
  case bit_array.slice(subject, at, size) {
    Error(Nil) -> list.reverse(found)
    Ok(window) ->
      case window == pattern {
        True ->
          scan_matches(subject, pattern, size, at + size, [#(at, size), ..found])
        False -> scan_matches(subject, pattern, size, at + 1, found)
      }
  }
}

fn multipart(payload: String, files: List(File), boundary: String) -> BitArray {
  let head =
    "--"
    <> boundary
    <> "\r\nContent-Disposition: form-data; name=\"payload_json\"\r\n"
    <> "Content-Type: "
    <> json_type
    <> "\r\n\r\n"
    <> payload
    <> "\r\n"

  let parts =
    list.index_map(files, fn(file, index) { file_part(file, index, boundary) })

  let close = bit_array.from_string("--" <> boundary <> "--")

  bit_array.concat([bit_array.from_string(head), ..list.append(parts, [close])])
}

fn file_part(file: File, index: Int, boundary: String) -> BitArray {
  let head =
    "--"
    <> boundary
    <> "\r\nContent-Disposition: form-data; name=\"files["
    <> int.to_string(index)
    <> "]\"; filename=\""
    <> quoted(file.filename)
    <> "\"\r\nContent-Type: "
    <> header_safe(file.content_type)
    <> "\r\n\r\n"

  bit_array.concat([
    bit_array.from_string(head),
    file.data,
    bit_array.from_string("\r\n"),
  ])
}

fn with_attachments(
  payload: List(#(String, Json)),
  files: List(File),
) -> List(#(String, Json)) {
  case list.key_find(payload, "attachments") {
    Ok(_) -> payload
    Error(Nil) -> list.append(payload, [#("attachments", attachments(files))])
  }
}

fn attachments(files: List(File)) -> Json {
  json.preprocessed_array(
    list.index_map(files, fn(file, index) {
      json.object([
        #("id", json.int(index)),
        #("filename", json.string(file.filename)),
      ])
    }),
  )
}

fn quoted(text: String) -> String {
  string.to_utf_codepoints(text)
  |> list.filter_map(fn(point) {
    case string.utf_codepoint_to_int(point) {
      13 | 10 -> Error(Nil)
      34 -> Ok("\\\"")
      92 -> Ok("\\\\")
      _ -> Ok(string.from_utf_codepoints([point]))
    }
  })
  |> string.concat
}

fn header_safe(text: String) -> String {
  string.to_utf_codepoints(text)
  |> list.filter(fn(point) {
    case string.utf_codepoint_to_int(point) {
      13 | 10 -> False
      _ -> True
    }
  })
  |> string.from_utf_codepoints
}
