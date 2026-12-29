import gleam/dynamic/decode.{type Decoder}
import gleam/option.{type Option}
import glyde/id
import glyde/member.{type GuildMember}
import glyde/wire

pub type VoiceState {
  VoiceState(
    guild_id: Option(id.GuildId),
    channel_id: Option(id.ChannelId),
    user_id: id.UserId,
    member: Option(GuildMember),
    session_id: String,
    deaf: Bool,
    mute: Bool,
    self_deaf: Bool,
    self_mute: Bool,
    self_stream: Bool,
    self_video: Bool,
    suppress: Bool,
    request_to_speak_timestamp: Option(String),
  )
}

pub fn has_left(state: VoiceState) -> Bool {
  state.channel_id == option.None
}

pub fn decoder() -> Decoder(VoiceState) {
  use guild_id <- wire.opt_field("guild_id", id.decoder())
  use channel_id <- wire.nullable_field("channel_id", id.decoder())
  use user_id <- decode.field("user_id", id.decoder())
  use who <- wire.opt_field("member", member.decoder())
  use session_id <- decode.field("session_id", decode.string)
  use deaf <- wire.flag_field("deaf", False)
  use mute <- wire.flag_field("mute", False)
  use self_deaf <- wire.flag_field("self_deaf", False)
  use self_mute <- wire.flag_field("self_mute", False)
  use self_stream <- wire.flag_field("self_stream", False)
  use self_video <- wire.flag_field("self_video", False)
  use suppress <- wire.flag_field("suppress", False)
  use request_to_speak_timestamp <- wire.opt_field(
    "request_to_speak_timestamp",
    decode.string,
  )
  decode.success(VoiceState(
    guild_id:,
    channel_id:,
    user_id:,
    member: who,
    session_id:,
    deaf:,
    mute:,
    self_deaf:,
    self_mute:,
    self_stream:,
    self_video:,
    suppress:,
    request_to_speak_timestamp:,
  ))
}
