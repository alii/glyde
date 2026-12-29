import gleam/bit_array
import gleam/list
import glyde/gateway/reassembly

const message = <<0x78, 0x9C, 0xAA, 0x56, 0x4A, 0xCE, 0x00, 0x00, 0xFF, 0xFF>>

const cap = 1024

fn drive(max_bytes: Int, messages: List(BitArray)) -> List(reassembly.Intake) {
  drive_loop(reassembly.empty, max_bytes, messages, [])
}

fn drive_loop(
  buffer: BitArray,
  max_bytes: Int,
  messages: List(BitArray),
  acc: List(reassembly.Intake),
) -> List(reassembly.Intake) {
  case messages {
    [] -> list.reverse(acc)
    [message, ..rest] -> {
      let taken = reassembly.feed(buffer, message:, max_bytes:)
      let next = case taken {
        reassembly.Partial(held) -> held
        reassembly.Payload(_) | reassembly.Overflow(_) -> reassembly.empty
      }
      drive_loop(next, max_bytes, rest, [taken, ..acc])
    }
  }
}

fn payloads(taken: List(reassembly.Intake)) -> List(BitArray) {
  list.filter_map(taken, fn(row) {
    case row {
      reassembly.Payload(bytes) -> Ok(bytes)
      _ -> Error(Nil)
    }
  })
}

fn joined(parts: List(BitArray)) -> BitArray {
  bit_array.concat(parts)
}

fn offsets(last: Int) -> List(Int) {
  offsets_loop(last, [])
}

fn offsets_loop(n: Int, acc: List(Int)) -> List(Int) {
  case n < 0 {
    True -> acc
    False -> offsets_loop(n - 1, [n, ..acc])
  }
}

fn suffix_table() -> List(#(BitArray, Bool)) {
  [
    #(<<>>, False),
    #(<<0xFF>>, False),
    #(<<0xFF, 0xFF>>, False),
    #(<<0x00, 0xFF, 0xFF>>, False),
    #(<<0x00, 0x00, 0xFF>>, False),
    #(<<0x00, 0x00, 0xFF, 0xFF>>, True),
    #(<<0x09, 0x00, 0x00, 0xFF, 0xFF>>, True),
    #(<<0x00, 0x00, 0x00, 0xFF, 0xFF>>, True),
    #(<<0x00, 0x00, 0xFF, 0xFF, 0x09>>, False),
    #(<<0xFF, 0xFF, 0x00, 0x00>>, False),
    #(<<0x00, 0x00, 0xFF, 0x00>>, False),
  ]
}

pub fn ends_with_sync_table_test() {
  list.each(suffix_table(), fn(row) {
    let #(bytes, expected) = row
    assert reassembly.ends_with_sync(bytes) == expected
  })
}

pub fn sync_suffix_is_four_bytes_test() {
  assert bit_array.byte_size(reassembly.sync_suffix) == 4
  assert reassembly.ends_with_sync(reassembly.sync_suffix)
}

pub fn empty_buffer_holds_nothing_test() {
  assert bit_array.byte_size(reassembly.empty) == 0
}

pub fn completion_comes_from_the_terminator_test() {
  let terminated = <<0x01, 0x00, 0x00, 0xFF, 0xFF>>
  let open = <<0x01, 0x02>>

  let outcome = fn(message) {
    reassembly.feed(reassembly.empty, message:, max_bytes: cap)
  }

  assert outcome(terminated) == reassembly.Payload(terminated)
  assert outcome(open) == reassembly.Partial(open)
  assert outcome(<<>>) == reassembly.Partial(<<>>)
}

pub fn three_messages_complete_on_the_last_test() {
  let one = <<0x78, 0x9C, 0xAA>>
  let two = <<0x56, 0x4A, 0xCE>>
  let three = <<0x03, 0x00, 0x00, 0xFF, 0xFF>>

  assert drive(cap, [one, two, three])
    == [
      reassembly.Partial(one),
      reassembly.Partial(joined([one, two])),
      reassembly.Payload(joined([one, two, three])),
    ]
}

pub fn split_at_every_offset_test() {
  let size = bit_array.byte_size(message)

  list.each(offsets(size), fn(at) {
    let assert Ok(head) = bit_array.slice(message, 0, at)
    let assert Ok(tail) = bit_array.slice(message, at, size - at)

    let terminator_is_whole = at <= size - 4 || at == size

    let taken = drive(cap, [head, tail])
    case terminator_is_whole {
      True -> {
        assert payloads(taken) == [message]
      }
      False -> {
        assert payloads(taken) == []
      }
    }
  })
}

pub fn one_message_is_one_payload_test() {
  assert drive(cap, [message]) == [reassembly.Payload(message)]
}

pub fn payloads_in_sequence_test() {
  let head = <<0x01, 0x02>>
  let tail = <<0x03, 0x00, 0x00, 0xFF, 0xFF>>

  assert drive(cap, [message, head, tail])
    == [
      reassembly.Payload(message),
      reassembly.Partial(head),
      reassembly.Payload(joined([head, tail])),
    ]
}

pub fn terminator_in_the_middle_is_not_the_end_test() {
  let held = <<0x01, 0x00, 0x00, 0xFF, 0xFF, 0x02>>

  assert drive(cap, [held]) == [reassembly.Partial(held)]
}

pub fn a_split_terminator_does_not_complete_test() {
  let one = <<0x01, 0x00, 0x00, 0xFF>>
  let two = <<0xFF>>

  assert drive(cap, [one, two])
    == [reassembly.Partial(one), reassembly.Partial(joined([one, two]))]
}

pub fn an_internal_terminator_at_a_message_boundary_does_not_flush_test() {
  let one = <<0x78, 0x9C, 0x00, 0x00, 0xFF, 0xFF>>
  let two = <<0xAA>>
  let three = <<0x56, 0x00, 0x00, 0xFF, 0xFF>>

  assert drive(cap, [one, two, three])
    == [
      reassembly.Payload(one),
      reassembly.Partial(two),
      reassembly.Payload(joined([two, three])),
    ]
}

pub fn empty_message_keeps_the_buffer_test() {
  let one = <<0x01, 0x02>>

  assert drive(cap, [one, <<>>])
    == [reassembly.Partial(one), reassembly.Partial(one)]
}

pub fn buffer_past_the_bound_overflows_test() {
  let four = <<0x01, 0x02, 0x03, 0x04>>

  assert drive(6, [four, four])
    == [reassembly.Partial(four), reassembly.Overflow(8)]
}

pub fn the_bound_is_exclusive_test() {
  let four = <<0x01, 0x02, 0x03, 0x04>>

  assert drive(8, [four, four])
    == [reassembly.Partial(four), reassembly.Partial(joined([four, four]))]
}

pub fn a_complete_payload_over_the_bound_is_delivered_test() {
  assert drive(4, [message]) == [reassembly.Payload(message)]
}

pub fn a_terminating_message_past_the_bound_is_delivered_test() {
  let head = <<0x01, 0x02, 0x03, 0x04>>
  let tail = <<0x05, 0x00, 0x00, 0xFF, 0xFF>>

  assert drive(5, [head, tail])
    == [reassembly.Partial(head), reassembly.Payload(joined([head, tail]))]
}

pub fn overflow_starts_over_test() {
  let big = <<0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07, 0x08, 0x09, 0x0A, 0x0B>>

  assert drive(10, [big, message])
    == [reassembly.Overflow(11), reassembly.Payload(message)]
}

pub fn a_zero_bound_overflows_on_the_first_byte_test() {
  assert drive(0, [<<0x01>>]) == [reassembly.Overflow(1)]
}

pub fn reset_drops_a_stranded_half_message_test() {
  let stranded = <<0xDE, 0xAD>>
  assert reassembly.feed(reassembly.empty, message: stranded, max_bytes: cap)
    == reassembly.Partial(stranded)

  assert reassembly.feed(reassembly.empty, message:, max_bytes: cap)
    == reassembly.Payload(message)
}
