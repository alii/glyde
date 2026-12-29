import gleam/dynamic/decode.{type Decoder}
import gleam/int
import glyde/api
import glyde/identify_queue.{type Queue} as queue
import glyde/internal/host
import glyde/rest.{type Call}
import glyde/rest/seg
import glyde/wire

pub type GatewayInfo {
  GatewayInfo(url: String, dial_host: host.Host)
}

pub type GatewayBot {
  GatewayBot(
    url: String,
    dial_host: host.Host,
    shards: Int,
    session_start_limit: SessionStartLimit,
  )
}

pub type SessionStartLimit {
  SessionStartLimit(
    total: Int,
    remaining: Int,
    reset_after_ms: Int,
    max_concurrency: Int,
  )
}

pub fn decoder() -> Decoder(GatewayInfo) {
  use address <- decode.field("url", decode.string)
  use dial_host <- decode.field("url", host_decoder())
  decode.success(GatewayInfo(url: address, dial_host:))
}

pub fn bot_decoder() -> Decoder(GatewayBot) {
  use address <- decode.field("url", decode.string)
  use dial_host <- decode.field("url", host_decoder())
  use shards <- decode.field("shards", wire.integer())
  use limit <- decode.field(
    "session_start_limit",
    session_start_limit_decoder(),
  )
  decode.success(GatewayBot(
    url: address,
    dial_host:,
    shards:,
    session_start_limit: limit,
  ))
}

fn host_decoder() -> Decoder(host.Host) {
  use address <- decode.then(decode.string)
  case host.host_of(address) {
    Ok(host) -> decode.success(host)
    Error(Nil) -> decode.failure(host.discord_gateway, "GatewayUrl")
  }
}

pub fn session_start_limit_decoder() -> Decoder(SessionStartLimit) {
  use total <- decode.field("total", wire.integer())
  use remaining <- decode.field("remaining", wire.integer())
  use reset_after_ms <- decode.field("reset_after", wire.integer())
  use max_concurrency <- decode.field("max_concurrency", wire.integer())
  decode.success(SessionStartLimit(
    total:,
    remaining:,
    reset_after_ms:,
    max_concurrency:,
  ))
}

pub fn identify_queue(bot: GatewayBot, now_ms now_ms: Int) -> Queue {
  let SessionStartLimit(remaining:, reset_after_ms:, max_concurrency:, ..) =
    bot.session_start_limit
  queue.new(max_concurrency:, remaining:, reset_at_ms: now_ms + reset_after_ms)
}

pub type StartWindow {
  Open(remaining: Int)

  Spent(resets_at_ms: Int)
}

pub fn start_window(bot: GatewayBot, now_ms now_ms: Int) -> StartWindow {
  case bot.session_start_limit {
    SessionStartLimit(remaining:, ..) if remaining > 0 -> Open(remaining:)
    SessionStartLimit(reset_after_ms:, ..) ->
      Spent(resets_at_ms: now_ms + int.max(reset_after_ms, 0))
  }
}

pub fn get(api: api.Api) -> Result(GatewayInfo, api.CallFailure) {
  api.execute(api, get_call())
}

pub fn get_call() -> Call(GatewayInfo) {
  rest.get([seg.lit("gateway")], rest.Decoded(decoder()))
}

pub fn get_bot(api: api.Api) -> Result(GatewayBot, api.CallFailure) {
  api.execute(api, get_bot_call())
}

pub fn get_bot_call() -> Call(GatewayBot) {
  rest.get([seg.lit("gateway"), seg.lit("bot")], rest.Decoded(bot_decoder()))
}
