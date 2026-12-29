import gleam/bit_array

pub type Intake {
  Partial(buffer: BitArray)

  Payload(bytes: BitArray)

  Overflow(bytes: Int)
}

pub const sync_suffix: BitArray = <<0x00, 0x00, 0xFF, 0xFF>>

pub const empty: BitArray = <<>>

pub fn feed(
  buffer: BitArray,
  message message: BitArray,
  max_bytes max_bytes: Int,
) -> Intake {
  case ends_with_sync(message) {
    True -> Payload(bit_array.append(buffer, message))
    False -> {
      let size = bit_array.byte_size(buffer) + bit_array.byte_size(message)
      case size > max_bytes {
        True -> Overflow(size)
        False -> Partial(bit_array.append(buffer, message))
      }
    }
  }
}

pub fn ends_with_sync(bytes: BitArray) -> Bool {
  bit_array.slice(bytes, bit_array.byte_size(bytes), -4) == Ok(sync_suffix)
}
