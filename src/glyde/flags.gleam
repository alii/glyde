import gleam/dynamic/decode.{type Decoder}
import gleam/int
import gleam/json.{type Json}
import glyde/wire

pub opaque type Flags(kind) {
  Flags(bits: Int)
}

pub const none: Flags(kind) = Flags(0)

pub fn to_int(flags: Flags(kind)) -> Int {
  flags.bits
}

pub fn from_int(bits: Int) -> Flags(kind) {
  Flags(bits)
}

pub fn to_json(flags: Flags(kind)) -> Json {
  json.int(flags.bits)
}

pub fn decoder() -> Decoder(Flags(kind)) {
  wire.integer() |> decode.map(from_int)
}

pub fn has_bit(flags: Flags(kind), bit: Int) -> Bool {
  int.bitwise_and(flags.bits, bit) != 0
}

pub fn set_bit(flags: Flags(kind), bit: Int) -> Flags(kind) {
  Flags(int.bitwise_or(flags.bits, bit))
}

pub fn clear_bit(flags: Flags(kind), bit: Int) -> Flags(kind) {
  Flags(int.bitwise_and(flags.bits, int.bitwise_not(bit)))
}
