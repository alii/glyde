import gleam/bit_array
import gleam/bool
import glyde/websocket/frame

pub opaque type Stream {
  Stream(buffer: BitArray, assembly: frame.Assembly, max_bytes: Int)
}

pub fn new(leftover: BitArray, max_bytes: Int) -> Stream {
  Stream(buffer: leftover, assembly: frame.Idle, max_bytes:)
}

pub fn feed(stream: Stream, bytes: BitArray) -> Stream {
  Stream(..stream, buffer: bit_array.append(stream.buffer, bytes))
}

pub type Next {
  Ready(message: frame.Message, stream: Stream)

  Waiting(stream: Stream)

  Failed(reason: frame.Violation)

  Overflowed(bytes: Int)
}

pub fn next(stream: Stream) -> Next {
  case frame.decode(stream.buffer) {
    frame.Incomplete -> {
      let held = buffered(stream)
      use <- bool.guard(held > stream.max_bytes, Overflowed(held))
      Waiting(stream)
    }
    frame.Invalid(reason) -> Failed(reason)
    frame.Complete(frame: one, rest:) ->
      case frame.take(stream.assembly, one) {
        frame.Broken(reason) -> Failed(reason)
        frame.Whole(message:, assembly:) ->
          Ready(message, Stream(..stream, buffer: rest, assembly:))
        frame.Held(assembly:) -> next(Stream(..stream, buffer: rest, assembly:))
      }
  }
}

pub fn buffered(stream: Stream) -> Int {
  bit_array.byte_size(stream.buffer) + frame.assembly_bytes(stream.assembly)
}
