import gleam/dynamic/decode.{type Decoder}
import gleam/option.{type Option}
import glyde/channel
import glyde/id
import glyde/user
import glyde/wire

pub type ThreadListSync {
  ThreadListSync(
    guild_id: id.GuildId,
    channel_ids: Option(List(id.ChannelId)),
    threads: List(channel.Channel),
    members: List(channel.ThreadMember),
  )
}

pub type ThreadMembersUpdate {
  ThreadMembersUpdate(
    thread_id: id.ChannelId,
    guild_id: id.GuildId,
    member_count: Int,
    added: List(channel.ThreadMember),
    removed: List(id.UserId),
  )
}

pub type InviteCreated {
  InviteCreated(
    code: String,
    channel_id: id.ChannelId,
    guild_id: Option(id.GuildId),
    created_at: String,
    inviter: Option(user.User),
    max_age: Int,
    max_uses: Int,
    temporary: Bool,
    expires_at: Option(String),
    role_ids: List(id.RoleId),
  )
}

pub fn thread_list_sync_decoder() -> Decoder(ThreadListSync) {
  use guild_id <- decode.field("guild_id", id.decoder())
  use channel_ids <- wire.opt_field("channel_ids", decode.list(id.decoder()))
  use threads <- wire.list_field("threads", channel.decoder())
  use members <- wire.list_field("members", channel.thread_member_decoder())
  decode.success(ThreadListSync(guild_id:, channel_ids:, threads:, members:))
}

pub fn thread_members_update_decoder() -> Decoder(ThreadMembersUpdate) {
  use thread_id <- decode.field("id", id.decoder())
  use guild_id <- decode.field("guild_id", id.decoder())
  use member_count <- wire.int_field("member_count", 0)
  use added <- wire.list_field("added_members", channel.thread_member_decoder())
  use removed <- wire.list_field("removed_member_ids", id.decoder())
  decode.success(ThreadMembersUpdate(
    thread_id:,
    guild_id:,
    member_count:,
    added:,
    removed:,
  ))
}

pub fn invite_create_decoder() -> Decoder(InviteCreated) {
  use code <- decode.field("code", decode.string)
  use channel_id <- decode.field("channel_id", id.decoder())
  use guild_id <- wire.opt_field("guild_id", id.decoder())
  use created_at <- wire.string_field("created_at", "")
  use inviter <- wire.opt_field("inviter", user.decoder())
  use max_age <- wire.int_field("max_age", 0)
  use max_uses <- wire.int_field("max_uses", 0)
  use temporary <- wire.flag_field("temporary", False)
  use expires_at <- wire.opt_field("expires_at", decode.string)
  use role_ids <- wire.list_field("role_ids", id.decoder())
  decode.success(InviteCreated(
    code:,
    channel_id:,
    guild_id:,
    created_at:,
    inviter:,
    max_age:,
    max_uses:,
    temporary:,
    expires_at:,
    role_ids:,
  ))
}

pub fn invite_delete_decoder(
  build: fn(String, id.ChannelId, Option(id.GuildId)) -> event,
) -> Decoder(event) {
  use code <- decode.field("code", decode.string)
  use channel_id <- decode.field("channel_id", id.decoder())
  use guild_id <- wire.opt_field("guild_id", id.decoder())
  decode.success(build(code, channel_id, guild_id))
}

pub fn webhooks_update_decoder(
  build: fn(id.GuildId, id.ChannelId) -> event,
) -> Decoder(event) {
  use guild_id <- decode.field("guild_id", id.decoder())
  use channel_id <- decode.field("channel_id", id.decoder())
  decode.success(build(guild_id, channel_id))
}

pub fn pins_update_decoder(
  build: fn(Option(id.GuildId), id.ChannelId, Option(String)) -> event,
) -> Decoder(event) {
  use guild_id <- wire.opt_field("guild_id", id.decoder())
  use channel_id <- decode.field("channel_id", id.decoder())
  use last_pin_timestamp <- wire.opt_field("last_pin_timestamp", decode.string)
  decode.success(build(guild_id, channel_id, last_pin_timestamp))
}

pub fn thread_delete_decoder(
  build: fn(id.ChannelId, id.GuildId, Option(id.ChannelId), channel.ChannelType) ->
    event,
) -> Decoder(event) {
  use thread_id <- decode.field("id", id.decoder())
  use guild_id <- decode.field("guild_id", id.decoder())
  use parent_id <- wire.opt_field("parent_id", id.decoder())
  use type_ <- wire.type_field(
    "type",
    channel.channel_type_from_int,
    channel.GuildText,
    "ChannelType",
  )
  decode.success(build(thread_id, guild_id, parent_id, type_))
}
