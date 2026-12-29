import gleam/dynamic/decode.{type Decoder}
import gleam/option.{type Option}
import glyde/id
import glyde/wire

pub fn server_update_decoder(
  build: fn(String, id.GuildId, Option(String)) -> event,
) -> Decoder(event) {
  use token <- decode.field("token", decode.string)
  use guild_id <- decode.field("guild_id", id.decoder())
  use endpoint <- wire.nullable_field("endpoint", decode.string)
  decode.success(build(token, guild_id, endpoint))
}

pub fn channel_status_decoder(
  build: fn(id.ChannelId, id.GuildId, Option(String)) -> event,
) -> Decoder(event) {
  use channel_id <- decode.field("id", id.decoder())
  use guild_id <- decode.field("guild_id", id.decoder())
  use status <- wire.opt_field("status", decode.string)
  decode.success(build(channel_id, guild_id, status))
}

pub fn channel_start_time_decoder(
  build: fn(id.ChannelId, id.GuildId, Option(Int)) -> event,
) -> Decoder(event) {
  use channel_id <- decode.field("id", id.decoder())
  use guild_id <- decode.field("guild_id", id.decoder())
  use started <- wire.opt_field("voice_start_time", wire.integer())
  decode.success(build(channel_id, guild_id, started))
}
