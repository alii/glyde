import gleam/json
import glyde/gateway/frame

pub const token: String = "scripted.not.a.token"

fn op(op: frame.Opcode) -> json.Json {
  json.int(frame.opcode_to_int(op))
}

pub fn hello(interval_ms: Int) -> String {
  json.to_string(
    json.object([
      #("op", op(frame.OpHello)),
      #("d", json.object([#("heartbeat_interval", json.int(interval_ms))])),
    ]),
  )
}

pub fn ack() -> String {
  json.to_string(json.object([#("op", op(frame.OpHeartbeatAck))]))
}

pub fn beat_request() -> String {
  json.to_string(
    json.object([#("op", op(frame.OpHeartbeat)), #("d", json.null())]),
  )
}

pub fn server_reconnect() -> String {
  json.to_string(json.object([#("op", op(frame.OpReconnect))]))
}

pub fn invalid_session(resumable: Bool) -> String {
  json.to_string(
    json.object([
      #("op", op(frame.OpInvalidSession)),
      #("d", json.bool(resumable)),
    ]),
  )
}

pub fn ready(seq: Int, session_id: String, resume_host: String) -> String {
  dispatch(
    "READY",
    seq,
    json.object([
      #("session_id", json.string(session_id)),
      #("resume_gateway_url", json.string("wss://" <> resume_host)),
      #("user", json.object([#("id", json.string("1000000000000000000"))])),
      #("guilds", json.preprocessed_array([])),
    ]),
  )
}

pub fn resumed(seq: Int) -> String {
  dispatch("RESUMED", seq, json.object([]))
}

pub fn dispatch(name: String, seq: Int, data: json.Json) -> String {
  json.to_string(
    json.object([
      #("op", op(frame.OpDispatch)),
      #("t", json.string(name)),
      #("s", json.int(seq)),
      #("d", data),
    ]),
  )
}
