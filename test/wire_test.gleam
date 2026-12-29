import gleam/dynamic/decode
import gleam/json
import gleam/list
import gleam/option.{None, Some}
import glyde/field
import glyde/wire

pub fn an_empty_object_test() {
  assert json.to_string(wire.object([])) == "{}"
}

pub fn absent_keys_are_omitted_not_nulled_test() {
  let body =
    wire.object([
      #("name", field.Present(json.string("general"))),
      #("topic", field.Absent),
      #("parent_id", field.Absent),
    ])

  assert json.to_string(body) == "{\"name\":\"general\"}"
}

pub fn null_keys_are_written_test() {
  let body =
    wire.object([
      #("name", field.Absent),
      #("parent_id", field.Null),
    ])

  assert json.to_string(body) == "{\"parent_id\":null}"
}

pub fn every_field_absent_gives_an_empty_object_test() {
  let body = wire.object([#("a", field.Absent), #("b", field.Absent)])

  assert json.to_string(body) == "{}"
}

pub fn keys_keep_the_order_they_were_written_in_test() {
  let body =
    wire.object([
      #("content", field.Present(json.string("hi"))),
      #("tts", field.Present(json.bool(False))),
      #("nonce", field.Absent),
      #("flags", field.Present(json.int(4))),
    ])

  assert json.to_string(body)
    == "{\"content\":\"hi\",\"tts\":false,\"flags\":4}"
}

pub fn put_encodes_only_a_present_value_test() {
  let assert field.Present(encoded) = wire.put(field.Present("hi"), json.string)
  assert json.to_string(encoded) == "\"hi\""

  assert wire.put(field.Null, json.string) == field.Null
  assert wire.put(field.Absent, json.string) == field.Absent
}

pub fn the_patch_trichotomy_end_to_end_test() {
  let rows = [
    #(field.Absent, "{}"),
    #(field.Null, "{\"parent_id\":null}"),
    #(field.Present("123"), "{\"parent_id\":\"123\"}"),
  ]

  list.each(rows, fn(row) {
    let #(parent_id, expected) = row
    let body = wire.object([#("parent_id", wire.put(parent_id, json.string))])
    assert json.to_string(body) == expected
  })
}

pub fn an_option_omits_rather_than_clears_test() {
  let body =
    wire.object([
      #("nick", wire.put(field.from_option(None), json.string)),
      #("topic", wire.put(field.from_option(Some("hi")), json.string)),
    ])

  assert json.to_string(body) == "{\"topic\":\"hi\"}"
}

pub fn a_repeated_key_is_written_twice_test() {
  let encoded =
    json.to_string(
      json.object([
        #("b", json.int(1)),
        #("a", json.int(2)),
        #("b", json.int(3)),
      ]),
    )

  assert encoded == "{\"b\":1,\"a\":2,\"b\":3}"
}

fn number(literal: String) -> Result(Float, json.DecodeError) {
  json.parse("{\"v\":" <> literal <> "}", decode.at(["v"], wire.number()))
}

fn integer(literal: String) -> Result(Int, json.DecodeError) {
  json.parse("{\"v\":" <> literal <> "}", decode.at(["v"], wire.integer()))
}

pub fn a_bare_float_decoder_refuses_a_json_integer_test() {
  let assert Error(_) = json.parse("{\"v\":1}", decode.at(["v"], decode.float))
}

pub fn number_takes_a_json_number_either_way_it_was_written_test() {
  let rows = [
    #("2", 2.0),
    #("2.0", 2.0),
    #("2.5", 2.5),
    #("0", 0.0),
    #("-1", -1.0),
    #("-1.25", -1.25),
    #("30", 30.0),
  ]

  list.each(rows, fn(row) {
    let #(literal, expected) = row
    assert number(literal) == Ok(expected)
  })
}

pub fn number_refuses_anything_that_is_not_a_number_test() {
  list.each(["\"2\"", "true", "null", "[]", "{}"], fn(literal) {
    let assert Error(_) = number(literal)
  })
}

pub fn integer_takes_a_whole_number_either_way_it_was_written_test() {
  let rows = [
    #("2", 2),
    #("2.0", 2),
    #("0", 0),
    #("-3", -3),
    #("-3.0", -3),
    #("41250", 41_250),
    #("1000000", 1_000_000),
  ]

  list.each(rows, fn(row) {
    let #(literal, expected) = row
    assert integer(literal) == Ok(expected)
  })
}

pub fn integer_refuses_a_fraction_test() {
  list.each(["2.5", "-2.5", "0.1", "\"2\"", "true", "null"], fn(literal) {
    let assert Error(_) = integer(literal)
  })
}

pub fn integer_takes_exponent_notation_for_a_whole_number_test() {
  assert integer("4.125e4") == Ok(41_250)
  let assert Error(_) = integer("4.12505e4")
}

pub fn negative_zero_folds_to_zero_test() {
  assert integer("-0.0") == Ok(0)
  assert number("-0.0") == Ok(0.0)
  assert number("-0.0") == number("0.0")
}

pub fn a_duplicate_key_resolves_to_the_first_value_test() {
  assert json.parse("{\"v\":1,\"v\":2}", decode.at(["v"], decode.int)) == Ok(1)
}

pub fn integer_refuses_a_value_past_2_53_test() {
  let assert Error(_) = integer("1.0e20")
  let assert Error(_) = integer("100000000000000000000")

  assert integer("2.0") == Ok(2)
}

pub fn number_refuses_a_value_past_2_53_test() {
  let assert Error(_) = number("1.0e20")
  let assert Error(_) = number("-1.0e20")
  let assert Error(_) = number("100000000000000000000")

  assert number("9007199254740991") == Ok(9_007_199_254_740_991.0)
  assert number("30.5") == Ok(30.5)
}

pub fn number_json_writes_a_whole_value_as_an_integer_test() {
  let rows = [
    #(3.0, "3"),
    #(0.0, "0"),
    #(-0.0, "0"),
    #(3.5, "3.5"),
    #(-2.0, "-2"),
    #(1.0e20, "1.0e20"),
  ]

  list.each(rows, fn(row) {
    let #(value, expected) = row
    assert json.to_string(wire.number_json(value)) == expected
  })
}
