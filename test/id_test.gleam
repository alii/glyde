import gleam/dynamic/decode
import gleam/json
import gleam/list
import gleam/order
import gleam/string
import glyde/id

pub fn round_trips_exactly_test() {
  let snowflake = "1234567890123456789"
  let channel = id.from_string(snowflake)
  assert id.to_string(channel) == snowflake
}

pub fn decodes_from_a_json_string_test() {
  let assert Ok(channel) =
    json.parse(
      "{\"id\":\"1234567890123456789\"}",
      decode.at(["id"], id.decoder()),
    )
  assert id.to_string(channel) == "1234567890123456789"
}

pub fn refuses_a_json_number_test() {
  let decoded =
    json.parse("{\"id\":1234567890123456789}", decode.at(["id"], id.decoder()))
  assert decoded != Ok(id.from_string("1234567890123456789"))
  let assert Error(_) = decoded
}

pub fn encodes_as_a_json_string_test() {
  let channel: id.ChannelId = id.from_string("41771983423143937")
  assert json.to_string(id.to_json(channel)) == "\"41771983423143937\""
}

pub fn parse_rejects_anything_that_is_not_a_snowflake_test() {
  let bad = [
    "", "@me", "1/../../users/@me", "12 34", "12a", "0123", "-1", "1.0", "١٢٣",
  ]
  list.each(bad, fn(text) {
    let parsed: Result(id.ChannelId, Nil) = id.parse(text)
    assert parsed == Error(Nil)
  })
}

pub fn parse_accepts_real_snowflakes_test() {
  let good = ["0", "1", "41771983423143937", "1234567890123456789"]
  list.each(good, fn(text) {
    let assert Ok(parsed) = id.parse(text)
    let parsed: id.ChannelId = parsed
    assert id.to_string(parsed) == text
  })
}

pub fn parse_rejects_digits_too_wide_to_be_a_snowflake_test() {
  let widest: Result(id.ChannelId, Nil) = id.parse("18446744073709551615")
  let assert Ok(edge) = widest
  assert id.to_string(edge) == "18446744073709551615"

  let twenty_one: Result(id.ChannelId, Nil) = id.parse("999999999999999999999")
  assert twenty_one == Error(Nil)

  let assert Ok(_) = id.created_at_ms(edge)
}

pub fn retag_keeps_the_text_and_changes_the_tag_test() {
  let user: id.UserId = id.from_string("80351110224678912")
  let overwrite: id.OverwriteId = id.retag(user, to: id.overwrite)
  assert id.to_string(overwrite) == id.to_string(user)
  assert id.retag(overwrite, to: id.user) == user
}

pub fn retag_takes_its_destination_from_the_tag_test() {
  let channel: id.ChannelId = id.from_string("41771983423143937")

  let message = id.retag(channel, to: id.message)
  let back: id.ChannelId = id.retag(message, to: id.channel)

  assert id.to_string(message) == "41771983423143937"
  assert back == channel
}

pub fn compare_orders_numerically_not_lexicographically_test() {
  let older: id.MessageId = id.from_string("99999999999999999")
  let newer: id.MessageId = id.from_string("100000000000000000")

  assert string.compare(id.to_string(older), id.to_string(newer)) == order.Gt
  assert id.compare(older, newer) == order.Lt
  assert id.compare(newer, older) == order.Gt
  assert id.compare(older, older) == order.Eq
}

pub fn compare_sorts_a_list_chronologically_test() {
  let ids =
    list.map(
      ["100000000000000000", "99999999999999999", "1234567890123456789"],
      id.from_string,
    )
  let sorted: List(id.MessageId) = list.sort(ids, id.compare)
  assert list.map(sorted, id.to_string)
    == ["99999999999999999", "100000000000000000", "1234567890123456789"]
}

pub fn same_tag_compares_structurally_test() {
  let a = id.from_string("80351110224678912")
  let b = id.from_string("80351110224678912")
  let c = id.from_string("80351110224678913")
  assert a == b
  assert a != c
}

pub fn created_at_ms_test() {
  let assert Ok(at) = id.created_at_ms(id.from_string("175928847299117063"))
  assert at == 1_462_015_105_796

  let assert Ok(zero) = id.created_at_ms(id.from_string("0"))
  assert zero == id.discord_epoch_ms

  let assert Ok(recent) =
    id.created_at_ms(id.from_string("1234567890123456789"))
  assert recent > id.discord_epoch_ms

  assert id.created_at_ms(id.from_string("nonsense")) == Error(Nil)

  assert id.created_at_ms(id.from_string("99999999999999999999999"))
    == Error(Nil)
}

pub fn created_at_ms_or_falls_back_test() {
  let real: id.MessageId = id.from_string("175928847299117063")
  assert id.created_at_ms_or(real, default: 0) == 1_462_015_105_796

  let odd: id.MessageId = id.from_string("not-a-snowflake")
  assert id.created_at_ms_or(odd, default: id.discord_epoch_ms)
    == id.discord_epoch_ms
  assert id.created_at_ms_or(odd, default: 0) == 0
}

pub fn created_at_matches_compare_test() {
  let older: id.MessageId = id.from_string("175928847299117063")
  let newer: id.MessageId = id.from_string("1234567890123456789")

  let assert Ok(a) = id.created_at_ms(older)
  let assert Ok(b) = id.created_at_ms(newer)

  assert id.compare(older, newer) == order.Lt
  assert a < b
}

pub fn decoder_takes_digit_strings_only_test() {
  let ok = fn(text) { json.parse("\"" <> text <> "\"", id.decoder()) }
  let assert Ok(_) = ok("0")
  let assert Ok(_) = ok("41771983423143937")
  let assert Ok(_) = ok("18446744073709551615")
  let assert Error(_) = ok("")
  let assert Error(_) = ok("123456789012345678901")
  let assert Error(_) = ok("12a")
  let assert Error(_) = ok(" 12")
  let assert Error(_) = ok("-1")
  let assert Error(_) = ok("１２")
  let assert Error(_) = json.parse("41771983423143937", id.decoder())
}

pub fn lenient_decoder_reads_a_number_too_test() {
  let assert Ok(a) = json.parse("77", id.lenient_decoder())
  let assert Ok(b) = json.parse("\"77\"", id.lenient_decoder())
  assert id.to_string(a) == "77"
  assert a == b
  let assert Error(_) = json.parse("-1", id.lenient_decoder())
  let assert Error(_) = json.parse("\"x\"", id.lenient_decoder())
}
