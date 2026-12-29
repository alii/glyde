import gleam/bit_array
import gleam/bool
import gleam/int
import gleam/list
import gleam/string

pub const max_control_payload: Int = 125

pub const max_payload_bytes: Int = 9_007_199_254_740_991

const rsv_bits: Int = 0x70

pub type Opcode {
  Continuation
  Text
  Binary
  Close
  Ping
  Pong
}

pub type Sendable {
  SendText
  SendBinary
  SendPing
  SendPong
  SendClose
}

pub type Frame {
  Frame(fin: Bool, opcode: Opcode, payload: BitArray)
}

pub type Violation {
  ReservedBitsSet
  InboundFrameMasked
  PayloadTooLarge
  FragmentedControlFrame(opcode: Opcode)
  ControlPayloadTooLarge(length: Int)
  ReservedOpcode(code: Int)
  ContinuationWithNoMessage
  MessageBeforeLastFinished(opcode: Opcode)
  TextNotUtf8
}

pub fn violation_to_string(violation: Violation) -> String {
  case violation {
    ReservedBitsSet -> "reserved bits set"
    InboundFrameMasked -> "inbound frame is masked"
    PayloadTooLarge -> "payload length above 2^53 - 1"
    FragmentedControlFrame(opcode) ->
      "fragmented control frame, opcode " <> opcode_number(opcode)
    ControlPayloadTooLarge(length) ->
      "control frame payload over "
      <> int.to_string(max_control_payload)
      <> " bytes, declared "
      <> int.to_string(length)
    ReservedOpcode(code) -> "reserved opcode " <> int.to_string(code)
    ContinuationWithNoMessage -> "continuation with no message to continue"
    MessageBeforeLastFinished(opcode) ->
      "new message before the last one finished, opcode "
      <> opcode_number(opcode)
    TextNotUtf8 -> "text message is not valid UTF-8"
  }
}

fn opcode_number(opcode: Opcode) -> String {
  int.to_string(opcode_to_int(opcode))
}

pub type Decoded {
  Complete(frame: Frame, rest: BitArray)

  Incomplete

  Invalid(reason: Violation)
}

pub type Mask {
  Mask(a: Int, b: Int, c: Int, d: Int)
}

pub fn decode(bytes: BitArray) -> Decoded {
  case bytes {
    <<first, second, rest:bytes>> -> {
      use <- bool.guard(
        int.bitwise_and(first, rsv_bits) != 0,
        Invalid(ReservedBitsSet),
      )
      use <- bool.guard(second >= 0x80, Invalid(InboundFrameMasked))

      let fin = first >= 0x80
      let opcode = opcode_from_int(int.bitwise_and(first, 0x0F))

      case length_of(int.bitwise_and(second, 0x7F), rest) {
        NeedMore -> Incomplete
        TooLarge -> Invalid(PayloadTooLarge)
        Length(length:, body:) ->
          case opcode {
            Ok(opcode) -> body_of(fin, opcode, length, body)
            Error(code) -> Invalid(ReservedOpcode(code:))
          }
      }
    }

    _ -> Incomplete
  }
}

type Length {
  Length(length: Int, body: BitArray)
  NeedMore
  TooLarge
}

fn length_of(short: Int, rest: BitArray) -> Length {
  case short {
    126 ->
      case rest {
        <<hi, lo, body:bytes>> -> Length(length: hi * 256 + lo, body:)
        _ -> NeedMore
      }

    127 ->
      case rest {
        <<a, b, c, d, e, f, g, h, body:bytes>> ->
          case a, b <= 0x1F {
            0, True ->
              Length(
                length: b
                  * 281_474_976_710_656
                  + c
                  * 1_099_511_627_776
                  + d
                  * 4_294_967_296
                  + e
                  * 16_777_216
                  + f
                  * 65_536
                  + g
                  * 256
                  + h,
                body:,
              )
            _, _ -> TooLarge
          }
        _ -> NeedMore
      }

    length -> Length(length:, body: rest)
  }
}

fn body_of(fin: Bool, opcode: Opcode, length: Int, body: BitArray) -> Decoded {
  let control = is_control(opcode)
  use <- bool.guard(control && !fin, Invalid(FragmentedControlFrame(opcode)))
  use <- bool.guard(
    control && length > max_control_payload,
    Invalid(ControlPayloadTooLarge(length)),
  )

  case body {
    <<payload:bytes-size(length), rest:bytes>> ->
      Complete(Frame(fin:, opcode:, payload:), rest)
    _ -> Incomplete
  }
}

pub fn encode(kind: Sendable, payload: BitArray, mask: Mask) -> BitArray {
  let payload = bit_array.pad_to_bytes(payload)
  let size = bit_array.byte_size(payload)
  let mask = Mask(byte(mask.a), byte(mask.b), byte(mask.c), byte(mask.d))
  let Mask(a, b, c, d) = mask
  let first = 0x80 + sendable_to_int(kind)

  bit_array.concat([
    <<first>>,
    length_bytes(size),
    <<a, b, c, d>>,
    apply_mask(payload, mask, []),
  ])
}

fn length_bytes(size: Int) -> BitArray {
  case size < 126, size < 65_536 {
    True, _ -> {
      let short = 0x80 + size
      <<short>>
    }
    _, True -> <<0xFE, size:16>>
    _, _ -> <<0xFF, size:64>>
  }
}

fn apply_mask(payload: BitArray, mask: Mask, acc: List(BitArray)) -> BitArray {
  let Mask(a, b, c, d) = mask
  case payload {
    <<w, x, y, z, rest:bytes>> ->
      apply_mask(rest, mask, [
        <<xor(w, a), xor(x, b), xor(y, c), xor(z, d)>>,
        ..acc
      ])
    <<w, x, y>> -> joined([<<xor(w, a), xor(x, b), xor(y, c)>>, ..acc])
    <<w, x>> -> joined([<<xor(w, a), xor(x, b)>>, ..acc])
    <<w>> -> joined([<<xor(w, a)>>, ..acc])
    _ -> joined(acc)
  }
}

fn joined(reversed: List(BitArray)) -> BitArray {
  bit_array.concat(list.reverse(reversed))
}

fn xor(value: Int, key: Int) -> Int {
  int.bitwise_exclusive_or(value, key)
}

fn byte(value: Int) -> Int {
  int.bitwise_and(value, 0xFF)
}

pub fn opcode_to_int(opcode: Opcode) -> Int {
  case opcode {
    Continuation -> 0
    Text -> 1
    Binary -> 2
    Close -> 8
    Ping -> 9
    Pong -> 10
  }
}

fn sendable_to_int(kind: Sendable) -> Int {
  case kind {
    SendText -> 1
    SendBinary -> 2
    SendClose -> 8
    SendPing -> 9
    SendPong -> 10
  }
}

pub fn opcode_from_int(code: Int) -> Result(Opcode, Int) {
  case code {
    0 -> Ok(Continuation)
    1 -> Ok(Text)
    2 -> Ok(Binary)
    8 -> Ok(Close)
    9 -> Ok(Ping)
    10 -> Ok(Pong)
    reserved -> Error(reserved)
  }
}

pub fn is_control(opcode: Opcode) -> Bool {
  opcode_to_int(opcode) >= 8
}

pub type CloseBody {
  NoCloseCode

  CloseCode(code: Int, reason: String)

  TruncatedCloseBody

  UnreadableReason(code: Int)
}

pub fn close_body(payload: BitArray) -> CloseBody {
  case payload {
    <<>> -> NoCloseCode
    <<hi, lo, reason:bytes>> -> {
      let code = hi * 256 + lo
      case bit_array.to_string(reason) {
        Ok(reason) -> CloseCode(code:, reason:)
        Error(Nil) -> UnreadableReason(code:)
      }
    }
    _ -> TruncatedCloseBody
  }
}

pub fn close_payload(code: Int, reason: String) -> BitArray {
  let code = int.bitwise_and(code, 0xFFFF)
  let hi = code / 256
  let lo = code % 256
  let reason =
    fit(string.to_utf_codepoints(reason), max_control_payload - 2, [])
  bit_array.concat([<<hi, lo>>, bit_array.from_string(reason)])
}

fn fit(
  codepoints: List(UtfCodepoint),
  left: Int,
  acc: List(UtfCodepoint),
) -> String {
  case codepoints {
    [] -> string.from_utf_codepoints(list.reverse(acc))
    [next, ..rest] -> {
      let width = utf8_width(string.utf_codepoint_to_int(next))
      case width > left {
        True -> string.from_utf_codepoints(list.reverse(acc))
        False -> fit(rest, left - width, [next, ..acc])
      }
    }
  }
}

fn utf8_width(codepoint: Int) -> Int {
  case codepoint < 0x80, codepoint < 0x800, codepoint < 0x10000 {
    True, _, _ -> 1
    _, True, _ -> 2
    _, _, True -> 3
    _, _, _ -> 4
  }
}

pub type Assembly {
  Idle

  Fragmented(text: Bool, payload: BitArray)
}

pub fn assembly_bytes(assembly: Assembly) -> Int {
  case assembly {
    Idle -> 0
    Fragmented(payload:, ..) -> bit_array.byte_size(payload)
  }
}

pub type Message {
  TextMessage(text: String)
  BinaryMessage(bytes: BitArray)
  PingMessage(payload: BitArray)
  PongMessage(payload: BitArray)
  CloseMessage(body: CloseBody)
}

pub type Taken {
  Whole(message: Message, assembly: Assembly)

  Held(assembly: Assembly)

  Broken(reason: Violation)
}

pub fn take(assembly: Assembly, frame: Frame) -> Taken {
  case frame.opcode {
    Ping -> Whole(PingMessage(frame.payload), assembly)
    Pong -> Whole(PongMessage(frame.payload), assembly)
    Close -> Whole(CloseMessage(close_body(frame.payload)), assembly)

    Continuation ->
      case assembly {
        Idle -> Broken(ContinuationWithNoMessage)
        Fragmented(text:, payload:) -> {
          let payload = bit_array.append(payload, frame.payload)
          case frame.fin {
            False -> Held(Fragmented(text:, payload:))
            True -> deliver(text, payload)
          }
        }
      }

    Text | Binary ->
      case assembly {
        Fragmented(..) -> Broken(MessageBeforeLastFinished(frame.opcode))
        Idle ->
          case frame.fin {
            True -> deliver(frame.opcode == Text, frame.payload)
            False -> Held(Fragmented(frame.opcode == Text, frame.payload))
          }
      }
  }
}

fn deliver(text: Bool, payload: BitArray) -> Taken {
  case text {
    False -> Whole(BinaryMessage(payload), Idle)
    True ->
      case bit_array.to_string(payload) {
        Ok(text) -> Whole(TextMessage(text), Idle)
        Error(Nil) -> Broken(TextNotUtf8)
      }
  }
}
