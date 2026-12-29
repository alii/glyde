import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string
import glyde/gateway/close.{
  DisallowedIntents, Fatal, FreshIdentify, InvalidApiVersion, InvalidIntents,
  InvalidShard, Reconnect, ReconnectFresh, ReconnectResume, ReconnectThrottled,
  ShardingRequired, Terminal, Unfixable,
}
import glyde/websocket/sendcode

fn inbound_table() -> List(#(Option(Int), close.Disposition)) {
  [
    #(None, ReconnectResume),
    #(Some(1005), ReconnectResume),
    #(Some(1006), ReconnectResume),
    #(Some(1000), ReconnectResume),
    #(Some(1001), ReconnectResume),
    #(Some(1011), ReconnectResume),
    #(Some(1012), ReconnectResume),
    #(Some(4000), ReconnectResume),
    #(Some(4001), ReconnectResume),
    #(Some(4002), ReconnectResume),
    #(Some(4003), ReconnectFresh),
    #(Some(4004), Fatal(close.BadToken)),
    #(Some(4005), ReconnectFresh),
    #(Some(4006), ReconnectResume),
    #(Some(4007), ReconnectFresh),
    #(Some(4008), ReconnectThrottled),
    #(Some(4009), ReconnectFresh),
    #(Some(4010), Fatal(InvalidShard)),
    #(Some(4011), Fatal(ShardingRequired)),
    #(Some(4012), Fatal(InvalidApiVersion)),
    #(Some(4013), Fatal(InvalidIntents)),
    #(Some(4014), Fatal(DisallowedIntents)),
    #(Some(4015), ReconnectResume),
    #(Some(4099), ReconnectResume),
    #(Some(4999), ReconnectResume),
    #(Some(5000), ReconnectResume),
    #(Some(3000), ReconnectResume),
  ]
}

pub fn inbound_disposition_table_test() {
  list.each(inbound_table(), fn(row) {
    let #(code, expected) = row
    assert #(code, close.from_gateway(code)) == #(code, expected)
  })
}

pub fn transport_failure_resumes_test() {
  assert close.from_gateway(None) == ReconnectResume
  assert close.from_gateway(None) == close.from_gateway(Some(1006))
}

pub fn self_initiated_closes_carry_their_intent_test() {
  assert sendcode.to_int(close.code(Terminal)) == 1000
  assert sendcode.to_int(close.code(Reconnect)) == 4000
  assert sendcode.to_int(close.code(FreshIdentify)) == 4000

  assert close.intent_keeps_session(Reconnect)
  assert !close.intent_keeps_session(FreshIdentify)
  assert !close.intent_keeps_session(Terminal)
}

pub fn the_same_code_differs_by_direction_test() {
  assert sendcode.to_int(close.code(Terminal)) == 1000
  assert !close.intent_keeps_session(Terminal)

  assert close.session_survives(close.from_gateway(Some(1000)))
}

pub fn session_survival_follows_the_disposition_test() {
  assert close.session_survives(ReconnectResume)
  assert close.session_survives(ReconnectThrottled)
  assert !close.session_survives(ReconnectFresh)
  assert !close.session_survives(Fatal(close.BadToken))
}

pub fn no_documented_resume_loses_its_session_test() {
  list.each(inbound_table(), fn(row) {
    let #(code, expected) = row
    let survives = close.session_survives(close.from_gateway(code))
    let want = expected == ReconnectResume || expected == ReconnectThrottled
    assert #(code, survives) == #(code, want)
  })
}

pub fn exactly_six_codes_are_fatal_test() {
  list.each([4004, 4010, 4011, 4012, 4013, 4014], fn(code) {
    assert #(code, is_fatal(code)) == #(code, True)
  })
}

pub fn no_other_code_is_fatal_test() {
  list.each([4000, 4001, 4002, 4003, 4005, 4007, 4008, 4009], fn(code) {
    assert #(code, is_fatal(code)) == #(code, False)
  })
}

pub fn unknown_codes_are_never_fatal_test() {
  list.each(
    [1000, 1001, 1005, 1006, 1011, 1012, 3000, 4006, 4099, 4999, 5000],
    fn(code) {
      assert #(code, is_fatal(code)) == #(code, False)
    },
  )
}

pub fn the_fatal_set_is_exactly_six_codes_test() {
  let fatal_count =
    int.range(from: 0, to: 65_536, with: 0, run: fn(acc, code) {
      case is_fatal(code) {
        True -> acc + 1
        False -> acc
      }
    })

  assert fatal_count == 6
}

fn is_fatal(code: Int) -> Bool {
  case close.from_gateway(Some(code)) {
    Fatal(_) -> True
    _ -> False
  }
}

pub fn the_unfixable_codes_are_the_fatal_codes_test() {
  let disagreements =
    int.range(from: 0, to: 65_536, with: 0, run: fn(acc, code) {
      let unfixable = case close.parse(code) {
        Ok(Unfixable(_)) -> True
        _ -> False
      }
      case unfixable == is_fatal(code) {
        True -> acc
        False -> acc + 1
      }
    })

  assert disagreements == 0
}

pub fn intent_failures_are_told_apart_test() {
  assert close.remedy(InvalidIntents) != close.remedy(DisallowedIntents)
  assert close.describe(close.parse(4013)) != close.describe(close.parse(4014))
}

pub fn the_4014_remedy_points_at_the_portal_test() {
  let text = close.remedy(DisallowedIntents)

  assert string.contains(text, "portal")
  assert text != ""
}

pub fn every_fatal_reason_has_a_remedy_test() {
  list.each(
    [
      close.BadToken,
      InvalidShard,
      ShardingRequired,
      InvalidApiVersion,
      InvalidIntents,
      DisallowedIntents,
    ],
    fn(reason) {
      assert close.remedy(reason) != ""
    },
  )
}

pub fn only_a_terminal_close_sends_a_session_ending_code_test() {
  list.each([Reconnect, FreshIdentify, Terminal], fn(intent) {
    let code = sendcode.to_int(close.code(intent))
    let ends = code == 1000 || code == 1001
    assert #(intent, ends) == #(intent, intent == Terminal)
  })
}

pub fn the_classifier_is_total_over_every_close_code_test() {
  let counted =
    int.range(from: 0, to: 65_536, with: 0, run: fn(acc, code) {
      case close.from_gateway(Some(code)) {
        ReconnectResume | ReconnectThrottled | ReconnectFresh | Fatal(_) ->
          acc + 1
      }
    })

  assert counted == 65_536
}

pub fn describe_is_total_test() {
  let named =
    int.range(from: 0, to: 65_536, with: 0, run: fn(acc, code) {
      case close.describe(close.parse(code)) {
        "" -> acc
        _ -> acc + 1
      }
    })

  assert named == 65_536
}

pub fn documented_codes_are_named_test() {
  list.each(
    [1000, 1001, 1005, 1006, 1012, 4000, 4001, 4002, 4003, 4004],
    fn(code) {
      assert #(code, close.describe(close.parse(code)) == unnamed())
        == #(code, False)
    },
  )
}

pub fn code_4006_has_no_gateway_name_test() {
  assert close.describe(close.parse(4006)) == unnamed()
}

fn unnamed() -> String {
  close.describe(close.parse(65_535))
}
