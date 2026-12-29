import gleam/dynamic/decode
import gleam/int
import gleam/io
import gleam/option.{None, Some}
import glyde/gateway
import glyde/gateway/frame
import glyde/internal/decode_error
import glyde/rest/limiter

pub type Status {
  Connecting(host: String)
  Reconnecting(in_ms: Int, resuming: Bool, why: gateway.Why)
  Halted(reason: gateway.Halt)
  Sent(op: frame.SendOp)
  Undecodable(name: String, errors: List(decode.DecodeError))
  Note(gateway.Notice)
  Paced(limiter.Notice)
}

pub fn printing(status: Status) -> Nil {
  case status {
    Sent(_) | Note(_) | Paced(_) | Undecodable(..) -> Nil
    Connecting(..) | Reconnecting(..) | Halted(..) ->
      io.println_error("glyde: " <> describe(status))
  }
}

pub fn describe(status: Status) -> String {
  case status {
    Connecting(host:) -> "connecting to " <> host
    Reconnecting(in_ms:, resuming:, why:) ->
      "reconnecting in "
      <> int.to_string(in_ms)
      <> "ms, "
      <> case resuming {
        True -> "resuming"
        False -> "fresh identify"
      }
      <> ": "
      <> gateway.describe_why(why)
    Halted(reason:) -> "halted: " <> gateway.describe_halt(reason)
    Sent(op:) -> "sent op " <> int.to_string(frame.send_op_to_int(op))
    Undecodable(name:, errors:) ->
      "could not decode " <> name <> ": " <> decode_error.describe(errors)
    Note(notice) -> "note: " <> gateway.describe(notice)
    Paced(notice) -> "rate limit: " <> describe_pacing(notice)
  }
}

pub fn describe_pacing(notice: limiter.Notice) -> String {
  case notice {
    limiter.BucketLearned(route_key:, bucket:) ->
      route_key <> " is bucket " <> bucket
    limiter.GloballyFrozen(for_ms:) ->
      "global limit, nothing goes for " <> int.to_string(for_ms) <> "ms"
    limiter.InvalidBudgetLow(remaining:) ->
      int.to_string(remaining) <> " invalid requests left before a ban"
    limiter.SharedThrottle(bucket:, for_ms:) ->
      case bucket {
        Some(b) ->
          "bucket "
          <> b
          <> " is busy with someone else for "
          <> int.to_string(for_ms)
          <> "ms"
        None ->
          "a shared bucket is busy with someone else for "
          <> int.to_string(for_ms)
          <> "ms"
      }
  }
}
