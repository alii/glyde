import gleam/dynamic.{type Dynamic}
import gleam/dynamic/decode
import gleam/json
import gleam/option.{None, Some}
import glyde/channel
import glyde/event
import glyde/id

fn payload(text: String) -> Dynamic {
  let assert Ok(value) = json.parse(text, decode.dynamic)
  value
}

fn decoded(name: String, text: String) -> event.Event {
  event.decode(name, payload(text))
}

pub fn thread_delete_is_a_four_key_payload_test() {
  assert decoded(
      "THREAD_DELETE",
      "{\"id\":\"21\",\"guild_id\":\"10\",\"parent_id\":\"20\",\"type\":11}",
    )
    == event.ThreadDelete(
      id: id.from_string("21"),
      guild_id: id.from_string("10"),
      parent_id: Some(id.from_string("20")),
      type_: Ok(channel.PublicThread),
    )
}

pub fn an_unknown_thread_type_is_kept_test() {
  let future =
    "{\"id\":\"40\",\"guild_id\":\"10\",\"parent_id\":\"20\",\"type\":99}"
  assert decoded("THREAD_DELETE", future)
    == event.ThreadDelete(
      id: id.from_string("40"),
      guild_id: id.from_string("10"),
      parent_id: Some(id.from_string("20")),
      type_: Error(99),
    )
}

pub fn channel_pins_update_tolerates_a_missing_pin_test() {
  assert decoded("CHANNEL_PINS_UPDATE", "{\"channel_id\":\"20\"}")
    == event.ChannelPinsUpdate(
      guild_id: None,
      channel_id: id.from_string("20"),
      last_pin_timestamp: None,
    )

  assert decoded(
      "CHANNEL_PINS_UPDATE",
      "{\"channel_id\":\"20\",\"last_pin_timestamp\":null}",
    )
    == event.ChannelPinsUpdate(
      guild_id: None,
      channel_id: id.from_string("20"),
      last_pin_timestamp: None,
    )
}
