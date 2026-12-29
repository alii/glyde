import gleam/dynamic/decode.{type Decoder}
import gleam/option.{type Option}
import glyde/emoji
import glyde/guild
import glyde/id
import glyde/member
import glyde/role
import glyde/user
import glyde/wire

pub type MembersChunk {
  MembersChunk(
    guild_id: id.GuildId,
    members: List(member.GuildMember),
    chunk_index: Int,
    chunk_count: Int,
    not_found: List(id.UserId),
    nonce: Option(String),
  )
}

pub fn create_decoder(
  available available: fn(guild.Guild) -> event,
  unavailable unavailable: fn(id.GuildId) -> event,
) -> Decoder(event) {
  use maybe <- decode.then(guild.maybe_available_decoder())
  decode.success(case maybe {
    guild.AvailableGuild(up) -> available(up)
    guild.OfflineGuild(offline) -> unavailable(offline)
  })
}

pub fn delete_decoder(
  outage outage: fn(id.GuildId) -> event,
  removed removed: fn(id.GuildId) -> event,
) -> Decoder(event) {
  use departure <- decode.then(guild.departure_decoder())
  decode.success(case departure {
    guild.GuildOutage(offline) -> outage(offline)
    guild.GuildGone(gone) -> removed(gone)
  })
}

pub fn member_decoder(
  build: fn(id.GuildId, member.GuildMember) -> event,
) -> Decoder(event) {
  use guild_id <- decode.field("guild_id", id.decoder())
  use found <- decode.then(member.decoder())
  decode.success(build(guild_id, found))
}

pub fn user_decoder(
  build: fn(id.GuildId, user.User) -> event,
) -> Decoder(event) {
  keyed_decoder("user", user.decoder(), build)
}

pub fn role_decoder(
  build: fn(id.GuildId, role.Role) -> event,
) -> Decoder(event) {
  keyed_decoder("role", role.decoder(), build)
}

pub fn role_delete_decoder(
  build: fn(id.GuildId, id.RoleId) -> event,
) -> Decoder(event) {
  use guild_id <- decode.field("guild_id", id.decoder())
  use role_id <- decode.field("role_id", id.decoder())
  decode.success(build(guild_id, role_id))
}

pub fn emojis_update_decoder(
  build: fn(id.GuildId, List(emoji.GuildEmoji)) -> event,
) -> Decoder(event) {
  use guild_id <- decode.field("guild_id", id.decoder())
  use emojis <- decode.field("emojis", decode.list(emoji.guild_emoji_decoder()))
  decode.success(build(guild_id, emojis))
}

pub fn members_chunk_decoder() -> Decoder(MembersChunk) {
  use guild_id <- decode.field("guild_id", id.decoder())
  use members <- decode.field("members", decode.list(member.decoder()))
  use chunk_index <- decode.field("chunk_index", wire.integer())
  use chunk_count <- decode.field("chunk_count", wire.integer())
  use not_found <- wire.list_field("not_found", id.lenient_decoder())
  use nonce <- wire.opt_field("nonce", decode.string)
  decode.success(MembersChunk(
    guild_id:,
    members:,
    chunk_index:,
    chunk_count:,
    not_found:,
    nonce:,
  ))
}

fn keyed_decoder(
  key: String,
  inner: Decoder(a),
  build: fn(id.GuildId, a) -> event,
) -> Decoder(event) {
  use guild_id <- decode.field("guild_id", id.decoder())
  use value <- decode.field(key, inner)
  decode.success(build(guild_id, value))
}
