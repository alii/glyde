import gleam/list
import gleam/option.{None, Some}
import glyde/gateway/close
import glyde/websocket/sendcode

fn table() -> List(#(option.Option(Int), close.Disposition)) {
  [
    #(None, close.ReconnectResume),
    #(Some(1000), close.ReconnectResume),
    #(Some(1001), close.ReconnectResume),
    #(Some(1005), close.ReconnectResume),
    #(Some(1006), close.ReconnectResume),
    #(Some(1012), close.ReconnectResume),
    #(Some(4000), close.ReconnectResume),
    #(Some(4001), close.ReconnectResume),
    #(Some(4002), close.ReconnectResume),
    #(Some(4003), close.ReconnectFresh),
    #(Some(4004), close.Fatal(close.BadToken)),
    #(Some(4005), close.ReconnectFresh),
    #(Some(4007), close.ReconnectFresh),
    #(Some(4008), close.ReconnectThrottled),
    #(Some(4009), close.ReconnectFresh),
    #(Some(4010), close.Fatal(close.InvalidShard)),
    #(Some(4011), close.Fatal(close.ShardingRequired)),
    #(Some(4012), close.Fatal(close.InvalidApiVersion)),
    #(Some(4013), close.Fatal(close.InvalidIntents)),
    #(Some(4014), close.Fatal(close.DisallowedIntents)),
  ]
}

pub fn inbound_disposition_table_test() {
  list.each(table(), fn(row) {
    let #(code, expected) = row
    assert close.from_gateway(code) == expected
  })
}

pub fn direction_changes_the_meaning_of_1000_test() {
  assert close.from_gateway(Some(1000)) == close.ReconnectResume

  assert sendcode.to_int(close.code(close.Terminal)) == 1000
  assert !close.intent_keeps_session(close.Terminal)
}

pub fn transport_failure_resumes_test() {
  assert close.from_gateway(None) == close.ReconnectResume
  assert close.from_gateway(None) == close.from_gateway(Some(1006))
}

pub fn no_gateway_4006_test() {
  assert close.from_gateway(Some(4006)) == close.ReconnectResume
  assert close.parse(4006) == close.UnknownCode(4006)
  assert close.describe(close.parse(4006)) == "unrecognised close code"
}

pub fn unknown_codes_resume_test() {
  list.each([4100, 4999, 1011, 3000, 5000], fn(code) {
    assert close.from_gateway(Some(code)) == close.ReconnectResume
  })
}

pub fn keeping_the_session_never_sends_a_killing_code_test() {
  list.each([close.Reconnect, close.FreshIdentify, close.Terminal], fn(intent) {
    let code = sendcode.to_int(close.code(intent))
    case close.intent_keeps_session(intent) {
      True -> {
        assert #(intent, code != 1000 && code != 1001) == #(intent, True)
      }
      False -> Nil
    }
  })
}

pub fn our_own_close_keeps_its_intent_test() {
  assert close.intent_keeps_session(close.Reconnect)
  assert !close.intent_keeps_session(close.FreshIdentify)
  assert !close.intent_keeps_session(close.Terminal)

  assert sendcode.to_int(close.code(close.Reconnect)) == 4000
  assert sendcode.to_int(close.code(close.FreshIdentify)) == 4000
  assert sendcode.to_int(close.code(close.Terminal)) == 1000
}

pub fn fatal_codes_never_reconnect_test() {
  list.each([4004, 4010, 4011, 4012, 4013, 4014], fn(code) {
    case close.from_gateway(Some(code)) {
      close.Fatal(reason) -> {
        assert close.remedy(reason) != ""
      }
      _ -> panic as "fatal close code was classified as reconnectable"
    }
  })
}

pub fn parse_marks_exactly_the_fatal_codes_unfixable_test() {
  list.each([4004, 4010, 4011, 4012, 4013, 4014], fn(code) {
    case close.parse(code) {
      close.Unfixable(reason) -> {
        assert close.from_gateway(Some(code)) == close.Fatal(reason)
      }
      _ -> panic as "fatal close code did not parse as unfixable"
    }
  })
}

pub fn session_survives_only_on_resume_test() {
  assert close.session_survives(close.ReconnectResume)
  assert close.session_survives(close.ReconnectThrottled)
  assert !close.session_survives(close.ReconnectFresh)
  assert !close.session_survives(close.Fatal(close.BadToken))
}

pub fn every_known_code_has_a_name_test() {
  list.each(table(), fn(row) {
    case row.0 {
      Some(code) -> {
        assert close.describe(close.parse(code)) != "unrecognised close code"
      }
      None -> Nil
    }
  })
}
