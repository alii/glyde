import gleam/bit_array
import gleam/json.{type Json}

pub opaque type ImageData {
  ImageData(uri: String)
}

pub type UnsupportedImage {
  ImageEmpty
  UnknownFormat
}

pub fn from_bytes(data: BitArray) -> Result(ImageData, UnsupportedImage) {
  case data {
    <<>> -> Error(ImageEmpty)

    <<0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, _:bytes>> ->
      Ok(data_uri("image/png", data))

    <<0xFF, 0xD8, 0xFF, _:bytes>> -> Ok(data_uri("image/jpeg", data))

    <<0x47, 0x49, 0x46, 0x38, 0x37, 0x61, _:bytes>>
    | <<0x47, 0x49, 0x46, 0x38, 0x39, 0x61, _:bytes>> ->
      Ok(data_uri("image/gif", data))

    _ -> Error(UnknownFormat)
  }
}

pub fn to_string(image: ImageData) -> String {
  image.uri
}

pub fn to_json(image: ImageData) -> Json {
  json.string(image.uri)
}

fn data_uri(mime: String, data: BitArray) -> ImageData {
  ImageData(
    "data:" <> mime <> ";base64," <> bit_array.base64_encode(data, True),
  )
}
