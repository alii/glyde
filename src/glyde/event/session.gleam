import gleam/dynamic/decode.{type Decoder}
import gleam/float
import gleam/option.{type Option, None, Some}
import glyde/id
import glyde/wire

pub type RateLimited {
  RateLimited(opcode: Int, retry_after: Float, meta: Option(RateLimitMeta))
}

pub type RateLimitMeta {
  MemberRequestMeta(guild_id: id.GuildId, nonce: Option(String))
}

pub fn retry_after_ms(limited: RateLimited) -> Int {
  let ms = limited.retry_after *. 1000.0
  case ms >. 0.0, ms <. 9_007_199_254_740_992.0 {
    True, True -> float.round(ms)
    True, False -> 9_007_199_254_740_991
    False, _ -> 0
  }
}

pub fn rate_limited_decoder() -> Decoder(RateLimited) {
  use opcode <- decode.field("opcode", wire.integer())
  use retry_after <- decode.field("retry_after", wire.number())
  use meta <- wire.soft_field("meta", meta_decoder(opcode))
  decode.success(RateLimited(opcode:, retry_after:, meta: option.flatten(meta)))
}

fn meta_decoder(opcode: Int) -> Decoder(Option(RateLimitMeta)) {
  case opcode {
    8 -> member_request_meta_decoder() |> decode.map(Some)
    _ -> decode.success(None)
  }
}

fn member_request_meta_decoder() -> Decoder(RateLimitMeta) {
  use guild_id <- decode.field("guild_id", id.decoder())
  use nonce <- wire.opt_field("nonce", decode.string)
  decode.success(MemberRequestMeta(guild_id:, nonce:))
}
