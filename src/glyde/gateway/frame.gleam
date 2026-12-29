import gleam/dynamic.{type Dynamic}
import gleam/dynamic/decode.{type Decoder}
import gleam/int
import gleam/json.{type Json}
import gleam/option.{type Option, None, Some}
import glyde/internal/decode_error
import glyde/token
import glyde/wire

const min_heartbeat_interval_ms: Int = 1000

const max_heartbeat_interval_ms: Int = 600_000

pub type Opcode {
  OpDispatch
  OpHeartbeat
  OpIdentify
  OpPresenceUpdate
  OpVoiceStateUpdate
  OpResume
  OpReconnect
  OpRequestGuildMembers
  OpInvalidSession
  OpHello
  OpHeartbeatAck
}

pub fn opcode_to_int(op: Opcode) -> Int {
  case op {
    OpDispatch -> 0
    OpHeartbeat -> 1
    OpIdentify -> 2
    OpPresenceUpdate -> 3
    OpVoiceStateUpdate -> 4
    OpResume -> 6
    OpReconnect -> 7
    OpRequestGuildMembers -> 8
    OpInvalidSession -> 9
    OpHello -> 10
    OpHeartbeatAck -> 11
  }
}

pub fn opcode_from_int(value: Int) -> Option(Opcode) {
  case value {
    0 -> Some(OpDispatch)
    1 -> Some(OpHeartbeat)
    2 -> Some(OpIdentify)
    3 -> Some(OpPresenceUpdate)
    4 -> Some(OpVoiceStateUpdate)
    6 -> Some(OpResume)
    7 -> Some(OpReconnect)
    8 -> Some(OpRequestGuildMembers)
    9 -> Some(OpInvalidSession)
    10 -> Some(OpHello)
    11 -> Some(OpHeartbeatAck)
    _ -> None
  }
}

pub type SendOp {
  SendHeartbeat
  SendIdentify
  SendPresenceUpdate
  SendVoiceStateUpdate
  SendResume
  SendRequestGuildMembers
}

pub fn send_op_to_int(op: SendOp) -> Int {
  case op {
    SendHeartbeat -> 1
    SendIdentify -> 2
    SendPresenceUpdate -> 3
    SendVoiceStateUpdate -> 4
    SendResume -> 6
    SendRequestGuildMembers -> 8
  }
}

pub type Inbound {
  Dispatch(seq: Int, name: String, data: Dynamic)
  HeartbeatRequest
  Reconnect
  InvalidSession(resumable: Bool)
  Hello(interval: HeartbeatInterval)
  HeartbeatAck
  UnknownOp(op: Int)
  Undecodable(reason: Unreadable)
}

pub type Unreadable {
  BadEnvelope(errors: List(decode.DecodeError))
  NotJson(error: json.DecodeError)
  DispatchWithoutSequence
  DispatchWithoutName
  HelloIntervalUnreadable(errors: List(decode.DecodeError))
}

pub fn describe_unreadable(why: Unreadable) -> String {
  case why {
    NotJson(error:) -> "not JSON: " <> decode_error.describe_json(error)
    BadEnvelope(errors:) ->
      "not an {op, s, t, d} envelope: " <> decode_error.describe(errors)
    DispatchWithoutSequence -> "dispatch with no sequence number"
    DispatchWithoutName -> "dispatch with no event name"
    HelloIntervalUnreadable(errors:) ->
      "hello whose heartbeat_interval could not be read: "
      <> decode_error.describe(errors)
  }
}

pub opaque type HeartbeatInterval {
  HeartbeatInterval(ms: Int)
}

pub fn heartbeat_interval_ms(interval: HeartbeatInterval) -> Int {
  interval.ms
}

pub fn parse(text: String) -> Inbound {
  case json.parse(text, decoder()) {
    Ok(inbound) -> inbound
    Error(json.UnableToDecode(errors)) -> Undecodable(BadEnvelope(errors:))
    Error(error) -> Undecodable(NotJson(error:))
  }
}

fn decoder() -> Decoder(Inbound) {
  use op <- decode.field("op", wire.integer())
  use seq <- wire.soft_field("s", wire.integer())
  use name <- wire.soft_field("t", decode.string)
  use data <- decode.optional_field("d", dynamic.nil(), decode.dynamic)
  decode.success(classify(op, seq, name, data))
}

fn classify(
  op: Int,
  seq: Option(Int),
  name: Option(String),
  data: Dynamic,
) -> Inbound {
  case opcode_from_int(op) {
    Some(OpDispatch) ->
      case seq, name {
        Some(seq), Some(name) -> Dispatch(seq:, name:, data:)
        None, _ -> Undecodable(DispatchWithoutSequence)
        _, None -> Undecodable(DispatchWithoutName)
      }
    Some(OpHeartbeat) -> HeartbeatRequest
    Some(OpReconnect) -> Reconnect
    Some(OpInvalidSession) -> InvalidSession(resumable: resumable(data))
    Some(OpHello) ->
      case decode.run(data, hello_decoder()) {
        Ok(interval) ->
          Hello(
            HeartbeatInterval(int.clamp(
              interval,
              min: min_heartbeat_interval_ms,
              max: max_heartbeat_interval_ms,
            )),
          )
        Error(errors) -> Undecodable(HelloIntervalUnreadable(errors:))
      }
    Some(OpHeartbeatAck) -> HeartbeatAck
    Some(OpIdentify)
    | Some(OpPresenceUpdate)
    | Some(OpVoiceStateUpdate)
    | Some(OpResume)
    | Some(OpRequestGuildMembers)
    | None -> UnknownOp(op:)
  }
}

fn hello_decoder() -> Decoder(Int) {
  use interval <- decode.field("heartbeat_interval", wire.integer())
  decode.success(interval)
}

fn resumable(data: Dynamic) -> Bool {
  case decode.run(data, decode.bool) {
    Ok(resumable) -> resumable
    Error(_) -> False
  }
}

pub fn resume(
  token secret: token.Token,
  session_id session_id: String,
  seq seq: Int,
) -> Outbound {
  outbound(
    SendResume,
    json.object([
      #("token", json.string(token.reveal(secret))),
      #("session_id", json.string(session_id)),
      #("seq", json.int(seq)),
    ]),
  )
}

pub fn heartbeat(seq: Option(Int)) -> Outbound {
  outbound(SendHeartbeat, json.nullable(seq, json.int))
}

pub opaque type Outbound {
  Outbound(op: SendOp, text: String)
}

pub fn outbound_op(outbound: Outbound) -> SendOp {
  outbound.op
}

pub fn outbound_text(outbound: Outbound) -> String {
  outbound.text
}

pub fn outbound(op: SendOp, data: Json) -> Outbound {
  Outbound(
    op:,
    text: json.to_string(
      json.object([#("op", json.int(send_op_to_int(op))), #("d", data)]),
    ),
  )
}
