import gleam/list
import gleam/option.{None, Some}
import glyde/rest/headers
import glyde/rest/limiter
import support/outcome.{outcome}

fn seconds_table() -> List(#(String, Result(Int, Nil))) {
  [
    #("2", Ok(2000)),
    #("2.5", Ok(2500)),
    #("0", Ok(0)),
    #("0.0", Ok(0)),
    #("65", Ok(65_000)),
    #("64.57", Ok(64_570)),
    #("1336.57", Ok(1_336_570)),
    #(".5", Ok(500)),
    #("5.", Ok(5000)),
    #(" 2 ", Ok(2000)),
    #("1.0005", Ok(1001)),
    #("1.9999", Ok(2000)),
    #("0.1", Ok(100)),
    #("-1", Ok(0)),
    #("-0.5", Ok(0)),
    #("", Error(Nil)),
    #("-", Error(Nil)),
    #("potato", Error(Nil)),
    #("99999999999999999", Error(Nil)),
    #("1.2x", Error(Nil)),
    #("1.2.3", Error(Nil)),
  ]
}

pub fn seconds_to_ms_table_test() {
  list.each(seconds_table(), fn(row) {
    let #(raw, expected) = row
    assert headers.seconds_to_ms(raw) == expected
  })
}

pub fn tenth_of_a_second_is_exact_test() {
  assert headers.seconds_to_ms("0.1") == Ok(100)
  assert headers.seconds_to_ms("0.3") == Ok(300)
  assert headers.seconds_to_ms("0.7") == Ok(700)
}

fn full_headers() -> List(#(String, String)) {
  [
    #("x-ratelimit-bucket", "abcd1234"),
    #("x-ratelimit-limit", "5"),
    #("x-ratelimit-remaining", "4"),
    #("x-ratelimit-reset-after", "1.5"),
  ]
}

pub fn learns_from_a_normal_response_test() {
  assert outcome(200, full_headers(), "")
    == limiter.Learned(limiter.Counters(
      bucket: Some("abcd1234"),
      limit: Some(5),
      remaining: Some(4),
      reset_after_ms: Some(1500),
    ))
}

pub fn header_names_fold_test() {
  let shouted =
    list.map(full_headers(), fn(pair) {
      let #(name, value) = pair
      #(uppercase(name), value)
    })
  assert outcome(200, shouted, "") == outcome(200, full_headers(), "")
}

fn uppercase(name: String) -> String {
  case name {
    "x-ratelimit-bucket" -> "X-RateLimit-Bucket"
    "x-ratelimit-limit" -> "X-RATELIMIT-LIMIT"
    "x-ratelimit-remaining" -> "X-RateLimit-Remaining"
    "x-ratelimit-reset-after" -> "X-RateLimit-Reset-After"
    other -> other
  }
}

pub fn absolute_reset_is_never_read_test() {
  assert outcome(
      200,
      [
        #("x-ratelimit-bucket", "abcd1234"),
        #("x-ratelimit-reset", "0"),
        #("x-ratelimit-reset-after", "5"),
      ],
      "",
    )
    == limiter.Learned(limiter.Counters(
      bucket: Some("abcd1234"),
      limit: None,
      remaining: None,
      reset_after_ms: Some(5000),
    ))
}

pub fn missing_counters_stay_absent_test() {
  assert outcome(200, [#("x-ratelimit-bucket", "h")], "")
    == limiter.Learned(limiter.Counters(
      bucket: Some("h"),
      limit: None,
      remaining: None,
      reset_after_ms: None,
    ))
}

pub fn malformed_counters_fall_back_test() {
  assert outcome(
      200,
      [
        #("x-ratelimit-bucket", "h"),
        #("x-ratelimit-limit", "potato"),
        #("x-ratelimit-remaining", "-"),
        #("x-ratelimit-reset-after", ""),
      ],
      "",
    )
    == limiter.Learned(limiter.Counters(
      bucket: Some("h"),
      limit: None,
      remaining: None,
      reset_after_ms: None,
    ))
}

pub fn oversized_counters_are_absent_test() {
  assert outcome(
      200,
      [
        #("x-ratelimit-bucket", "h"),
        #("x-ratelimit-limit", "99999999999999999"),
        #("x-ratelimit-remaining", "99999999999999999"),
      ],
      "",
    )
    == limiter.Learned(limiter.Counters(
      bucket: Some("h"),
      limit: None,
      remaining: None,
      reset_after_ms: None,
    ))
}

pub fn negative_remaining_clamps_test() {
  let outcome =
    outcome(
      200,
      [#("x-ratelimit-bucket", "h"), #("x-ratelimit-remaining", "-3")],
      "",
    )
  assert outcome
    == limiter.Learned(limiter.Counters(
      bucket: Some("h"),
      limit: None,
      remaining: Some(0),
      reset_after_ms: None,
    ))
}

pub fn bucket_hash_round_trips_test() {
  assert outcome(200, [#("x-ratelimit-bucket", "")], "")
    == limiter.Learned(limiter.Counters(
      bucket: Some(""),
      limit: None,
      remaining: None,
      reset_after_ms: None,
    ))
}

pub fn no_rate_limit_headers_teaches_nothing_test() {
  assert outcome(200, [], "") == limiter.Opaque
  assert outcome(200, [#("content-type", "application/json")], "")
    == limiter.Opaque
  assert outcome(500, [], "") == limiter.Opaque
}

pub fn counters_are_learned_without_a_bucket_hash_test() {
  assert outcome(
      200,
      [#("x-ratelimit-remaining", "0"), #("x-ratelimit-reset-after", "30")],
      "",
    )
    == limiter.Learned(limiter.Counters(
      bucket: None,
      limit: None,
      remaining: Some(0),
      reset_after_ms: Some(30_000),
    ))
}

pub fn counters_are_read_independently_test() {
  assert outcome(
      200,
      [
        #("x-ratelimit-limit", "5"),
        #("x-ratelimit-remaining", "potato"),
        #("x-ratelimit-reset-after", "1.5"),
      ],
      "",
    )
    == limiter.Learned(limiter.Counters(
      bucket: None,
      limit: Some(5),
      remaining: None,
      reset_after_ms: Some(1500),
    ))
}

pub fn any_status_with_counters_teaches_test() {
  let expected =
    limiter.Learned(limiter.Counters(
      bucket: Some("h"),
      limit: None,
      remaining: None,
      reset_after_ms: None,
    ))
  assert outcome(204, [#("x-ratelimit-bucket", "h")], "") == expected
  assert outcome(404, [#("x-ratelimit-bucket", "h")], "") == expected
  assert outcome(500, [#("x-ratelimit-bucket", "h")], "") == expected
}

pub fn rejections_are_their_own_outcome_test() {
  assert outcome(401, full_headers(), "")
    == limiter.Rejected(limiter.Unauthorized)
  assert outcome(403, full_headers(), "") == limiter.Rejected(limiter.Forbidden)
}

fn scope_table() -> List(#(List(#(String, String)), limiter.Outcome)) {
  [
    #(
      [
        #("retry-after", "65"),
        #("x-ratelimit-scope", "user"),
        #("x-ratelimit-bucket", "h"),
      ],
      limiter.Throttled(65_000, limiter.UserScope, Some("h")),
    ),
    #(
      [
        #("retry-after", "1337"),
        #("x-ratelimit-scope", "shared"),
        #("x-ratelimit-bucket", "h"),
        #("x-ratelimit-reset-after", "64.57"),
      ],
      limiter.Throttled(1_337_000, limiter.SharedScope, Some("h")),
    ),
    #(
      [
        #("retry-after", "65"),
        #("x-ratelimit-scope", "global"),
        #("x-ratelimit-global", "true"),
      ],
      limiter.Throttled(65_000, limiter.GlobalScope, None),
    ),
    #(
      [#("retry-after", "65"), #("x-ratelimit-global", "true")],
      limiter.Throttled(65_000, limiter.GlobalScope, None),
    ),
    #(
      [#("retry-after", "1.5"), #("x-ratelimit-bucket", "h")],
      limiter.Throttled(1500, limiter.UserScope, Some("h")),
    ),
    #(
      [
        #("retry-after", "2"),
        #("x-ratelimit-scope", "moon"),
        #("x-ratelimit-bucket", "h"),
      ],
      limiter.Throttled(2000, limiter.UserScope, Some("h")),
    ),
    #(
      [#("retry-after", "65")],
      limiter.Throttled(65_000, limiter.GlobalScope, None),
    ),
    #(
      [],
      limiter.Throttled(headers.fallback_retry_ms, limiter.GlobalScope, None),
    ),
  ]
}

pub fn throttle_scope_table_test() {
  list.each(scope_table(), fn(row) {
    let #(sent, expected) = row
    assert outcome(429, sent, "") == expected
  })
}

pub fn the_body_flag_answers_for_an_unnamed_scope_test() {
  let body =
    "{\"message\":\"rate limited\",\"retry_after\":1.5,\"global\":true}"

  assert outcome(429, [#("x-ratelimit-scope", "moon")], body)
    == limiter.Throttled(1500, limiter.GlobalScope, None)

  assert outcome(429, [#("x-ratelimit-scope", "user")], body)
    == limiter.Throttled(1500, limiter.UserScope, None)
}

pub fn a_discord_body_rules_out_a_block_test() {
  assert outcome(429, [], "{\"retry_after\":1.5,\"global\":false}")
    == limiter.Throttled(1500, limiter.UserScope, None)

  assert outcome(429, [], "")
    == limiter.Throttled(headers.fallback_retry_ms, limiter.GlobalScope, None)
}

pub fn the_scope_header_is_readable_unresolved_test() {
  let read = fn(raw) { headers.scope_header([#("X-RateLimit-Scope", raw)]) }

  assert read("user") == headers.Named(limiter.UserScope)
  assert read("shared") == headers.Named(limiter.SharedScope)
  assert read("global") == headers.Named(limiter.GlobalScope)
  assert read("moon") == headers.Unnamed("moon")
  assert headers.scope_header([]) == headers.Missing
}

pub fn reset_after_is_never_a_429_wait_test() {
  let scopes = ["user", "shared", "global"]

  list.each(scopes, fn(scope) {
    let outcome =
      outcome(
        429,
        [
          #("x-ratelimit-scope", scope),
          #("x-ratelimit-bucket", "h"),
          #("x-ratelimit-reset-after", "64.57"),
        ],
        "",
      )
    let assert limiter.Throttled(retry_after_ms:, ..) = outcome
    assert #(scope, retry_after_ms) == #(scope, headers.fallback_retry_ms)
  })
}

pub fn fractional_retry_after_test() {
  assert outcome(
      429,
      [
        #("retry-after", "1.5"),
        #("x-ratelimit-scope", "user"),
        #("x-ratelimit-bucket", "h"),
      ],
      "",
    )
    == limiter.Throttled(1500, limiter.UserScope, Some("h"))
}

fn retry_after_body_table() -> List(#(String, String, Int)) {
  [
    #(
      "65",
      "{\"message\":\"You are being rate limited.\",\"retry_after\":64.57,\"global\":false}",
      65_000,
    ),
    #("65", "{\"retry_after\":70}", 70_000),
    #("", "{\"retry_after\":2.5}", 2500),
    #("", "{\"retry_after\":2}", 2000),
    #("65", "<html><title>error</title></html>", 65_000),
    #("", "", headers.fallback_retry_ms),
    #("", "{\"message\":\"nope\"}", headers.fallback_retry_ms),
  ]
}

pub fn retry_after_is_the_longer_of_header_and_body_test() {
  list.each(retry_after_body_table(), fn(row) {
    let #(header, body, want) = row
    let sent = case header {
      "" -> [#("x-ratelimit-scope", "user"), #("x-ratelimit-bucket", "h")]
      _ -> [
        #("retry-after", header),
        #("x-ratelimit-scope", "user"),
        #("x-ratelimit-bucket", "h"),
      ]
    }
    let assert limiter.Throttled(retry_after_ms:, ..) = outcome(429, sent, body)
    assert #(header, body, retry_after_ms) == #(header, body, want)
  })
}

pub fn an_unreadably_large_body_retry_after_falls_back_test() {
  let assert limiter.Throttled(retry_after_ms:, ..) =
    outcome(
      429,
      [#("retry-after", "65"), #("x-ratelimit-bucket", "h")],
      "{\"retry_after\":1.0e16}",
    )
  assert retry_after_ms == 65_000
}

pub fn body_retry_after_is_exact_test() {
  let table = [
    #("{\"retry_after\":0.1}", 100),
    #("{\"retry_after\":64.57}", 64_570),
    #("{\"retry_after\":1336.57}", 1_336_570),
    #("{\"retry_after\":0.0}", 0),
    #("{\"retry_after\":1.0001}", 1001),
    #("{\"retry_after\":-1.5}", 0),
    #("{\"retry_after\":0.00001}", 1),
    #("{\"retry_after\":0}", 0),
  ]

  list.each(table, fn(row) {
    let #(body, want) = row
    let assert limiter.Throttled(retry_after_ms:, ..) =
      outcome(429, [#("x-ratelimit-bucket", "h")], body)
    assert #(body, retry_after_ms) == #(body, want)
  })
}

pub fn a_429_whose_body_is_not_text_falls_back_to_the_headers_test() {
  assert headers.outcome(429, [#("retry-after", "2")], <<0xFF, 0xFE>>)
    == outcome(429, [#("retry-after", "2")], "")
}
