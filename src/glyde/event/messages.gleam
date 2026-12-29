import gleam/dynamic/decode.{type Decoder}
import gleam/option.{type Option}
import glyde/emoji
import glyde/id
import glyde/member
import glyde/message.{type ReactionType}
import glyde/wire

pub type ReactionAdd {
  ReactionAdd(
    user_id: id.UserId,
    channel_id: id.ChannelId,
    message_id: id.MessageId,
    guild_id: Option(id.GuildId),
    member: Option(member.GuildMember),
    emoji: emoji.Emoji,
    message_author_id: Option(id.UserId),
    burst: Bool,
    burst_colors: List(String),
    type_: Result(ReactionType, Int),
  )
}

pub type ReactionRemove {
  ReactionRemove(
    user_id: id.UserId,
    channel_id: id.ChannelId,
    message_id: id.MessageId,
    guild_id: Option(id.GuildId),
    emoji: emoji.Emoji,
    burst: Bool,
    type_: Result(ReactionType, Int),
  )
}

pub type PollVote {
  PollVote(
    user_id: id.UserId,
    channel_id: id.ChannelId,
    message_id: id.MessageId,
    guild_id: Option(id.GuildId),
    answer_id: Int,
  )
}

pub fn poll_vote_decoder() -> Decoder(PollVote) {
  use user_id <- decode.field("user_id", id.decoder())
  use channel_id <- decode.field("channel_id", id.decoder())
  use message_id <- decode.field("message_id", id.decoder())
  use guild_id <- wire.opt_field("guild_id", id.decoder())
  use answer_id <- decode.field("answer_id", wire.integer())
  decode.success(PollVote(
    user_id:,
    channel_id:,
    message_id:,
    guild_id:,
    answer_id:,
  ))
}

pub fn delete_decoder(
  build: fn(id.MessageId, id.ChannelId, Option(id.GuildId)) -> event,
) -> Decoder(event) {
  use message_id <- decode.field("id", id.decoder())
  use channel_id <- decode.field("channel_id", id.decoder())
  use guild_id <- wire.opt_field("guild_id", id.decoder())
  decode.success(build(message_id, channel_id, guild_id))
}

pub fn delete_bulk_decoder(
  build: fn(List(id.MessageId), id.ChannelId, Option(id.GuildId)) -> event,
) -> Decoder(event) {
  use ids <- decode.field("ids", decode.list(id.decoder()))
  use channel_id <- decode.field("channel_id", id.decoder())
  use guild_id <- wire.opt_field("guild_id", id.decoder())
  decode.success(build(ids, channel_id, guild_id))
}

pub fn reaction_add_decoder() -> Decoder(ReactionAdd) {
  use user_id <- decode.field("user_id", id.decoder())
  use channel_id <- decode.field("channel_id", id.decoder())
  use message_id <- decode.field("message_id", id.decoder())
  use guild_id <- wire.opt_field("guild_id", id.decoder())
  use reactor <- wire.opt_field("member", member.decoder())
  use reaction <- decode.field("emoji", emoji.decoder())
  use message_author_id <- wire.opt_field("message_author_id", id.decoder())
  use burst <- wire.flag_field("burst", False)
  use burst_colors <- wire.list_field("burst_colors", decode.string)
  use type_ <- reaction_type_field()
  decode.success(ReactionAdd(
    user_id:,
    channel_id:,
    message_id:,
    guild_id:,
    member: reactor,
    emoji: reaction,
    message_author_id:,
    burst:,
    burst_colors:,
    type_:,
  ))
}

pub fn reaction_remove_decoder() -> Decoder(ReactionRemove) {
  use user_id <- decode.field("user_id", id.decoder())
  use channel_id <- decode.field("channel_id", id.decoder())
  use message_id <- decode.field("message_id", id.decoder())
  use guild_id <- wire.opt_field("guild_id", id.decoder())
  use reaction <- decode.field("emoji", emoji.decoder())
  use burst <- wire.flag_field("burst", False)
  use type_ <- reaction_type_field()
  decode.success(ReactionRemove(
    user_id:,
    channel_id:,
    message_id:,
    guild_id:,
    emoji: reaction,
    burst:,
    type_:,
  ))
}

pub fn reaction_remove_all_decoder(
  build: fn(id.ChannelId, id.MessageId, Option(id.GuildId)) -> event,
) -> Decoder(event) {
  use channel_id <- decode.field("channel_id", id.decoder())
  use message_id <- decode.field("message_id", id.decoder())
  use guild_id <- wire.opt_field("guild_id", id.decoder())
  decode.success(build(channel_id, message_id, guild_id))
}

pub fn reaction_remove_emoji_decoder(
  build: fn(id.ChannelId, id.MessageId, Option(id.GuildId), emoji.Emoji) ->
    event,
) -> Decoder(event) {
  use channel_id <- decode.field("channel_id", id.decoder())
  use message_id <- decode.field("message_id", id.decoder())
  use guild_id <- wire.opt_field("guild_id", id.decoder())
  use reaction <- decode.field("emoji", emoji.decoder())
  decode.success(build(channel_id, message_id, guild_id, reaction))
}

fn reaction_type_field(
  next: fn(Result(ReactionType, Int)) -> Decoder(final),
) -> Decoder(final) {
  wire.kind_or(
    "type",
    message.reaction_type_from_int,
    message.NormalReaction,
    next,
  )
}
