import gleam/dynamic.{type Dynamic}
import gleam/dynamic/decode.{type Decoder}
import gleam/option.{type Option, None, Some}
import glyde/channel
import glyde/emoji
import glyde/event/channels
import glyde/event/guilds
import glyde/event/messages
import glyde/event/presence
import glyde/event/session
import glyde/event/voice
import glyde/guild
import glyde/id
import glyde/interaction
import glyde/member
import glyde/message
import glyde/ready
import glyde/role
import glyde/user
import glyde/voice_state

pub type Event {
  ReadyEvent(ready.Ready)

  ResumedEvent

  RateLimitedEvent(session.RateLimited)

  GuildCreateAvailable(guild: guild.Guild)

  GuildCreateUnavailable(id: id.GuildId)

  GuildUpdate(guild: guild.Guild)

  GuildUnavailable(id: id.GuildId)

  GuildRemoved(id: id.GuildId)

  GuildMemberAdd(guild_id: id.GuildId, member: member.GuildMember)

  GuildMemberRemove(guild_id: id.GuildId, user: user.User)

  GuildMemberUpdate(guild_id: id.GuildId, member: member.GuildMember)

  GuildMembersChunk(guilds.MembersChunk)

  GuildRoleCreate(guild_id: id.GuildId, role: role.Role)

  GuildRoleUpdate(guild_id: id.GuildId, role: role.Role)

  GuildRoleDelete(guild_id: id.GuildId, role_id: id.RoleId)

  GuildBanAdd(guild_id: id.GuildId, user: user.User)

  GuildBanRemove(guild_id: id.GuildId, user: user.User)

  GuildEmojisUpdate(guild_id: id.GuildId, emojis: List(emoji.GuildEmoji))

  ChannelCreate(channel: channel.Channel)

  ChannelUpdate(channel: channel.Channel)

  ChannelDelete(channel: channel.Channel)

  ChannelPinsUpdate(
    guild_id: Option(id.GuildId),
    channel_id: id.ChannelId,
    last_pin_timestamp: Option(String),
  )

  ThreadCreate(channel: channel.Channel)

  ThreadUpdate(channel: channel.Channel)

  ThreadDelete(
    id: id.ChannelId,
    guild_id: id.GuildId,
    parent_id: Option(id.ChannelId),
    type_: channel.ChannelType,
  )

  ThreadListSync(channels.ThreadListSync)

  ThreadMembersUpdate(channels.ThreadMembersUpdate)

  InviteCreate(channels.InviteCreated)

  InviteDelete(
    code: String,
    channel_id: id.ChannelId,
    guild_id: Option(id.GuildId),
  )

  WebhooksUpdate(guild_id: id.GuildId, channel_id: id.ChannelId)

  MessageCreate(message: message.Message)

  MessageUpdate(message: message.MessageUpdate)

  MessageDelete(
    id: id.MessageId,
    channel_id: id.ChannelId,
    guild_id: Option(id.GuildId),
  )

  MessageDeleteBulk(
    ids: List(id.MessageId),
    channel_id: id.ChannelId,
    guild_id: Option(id.GuildId),
  )

  MessageReactionAdd(messages.ReactionAdd)

  MessageReactionRemove(messages.ReactionRemove)

  MessageReactionRemoveAll(
    channel_id: id.ChannelId,
    message_id: id.MessageId,
    guild_id: Option(id.GuildId),
  )

  MessageReactionRemoveEmoji(
    channel_id: id.ChannelId,
    message_id: id.MessageId,
    guild_id: Option(id.GuildId),
    emoji: emoji.Emoji,
  )

  MessagePollVoteAdd(messages.PollVote)

  MessagePollVoteRemove(messages.PollVote)

  InteractionCreate(interaction: interaction.Interaction)

  TypingStartEvent(presence.TypingStart)

  UserUpdate(user: user.User)

  VoiceStateUpdate(voice_state.VoiceState)

  VoiceServerUpdate(
    token: String,
    guild_id: id.GuildId,
    endpoint: Option(String),
  )

  VoiceChannelStatusUpdate(
    channel_id: id.ChannelId,
    guild_id: id.GuildId,
    status: Option(String),
  )

  VoiceChannelStartTimeUpdate(
    channel_id: id.ChannelId,
    guild_id: id.GuildId,
    started: Option(Int),
  )

  Raw(name: String, data: Dynamic)
}

pub type Dispatch {
  Dispatch(name: String, data: Dynamic, outcome: Outcome)
}

pub type Outcome {
  Decoded(Event)
  Unmodelled
  Malformed(errors: List(decode.DecodeError))
}

pub fn decode(name: String, data: Dynamic) -> Event {
  case dispatch(name, data).outcome {
    Decoded(event) -> event
    Unmodelled | Malformed(_) -> Raw(name:, data:)
  }
}

pub fn dispatch(name: String, data: Dynamic) -> Dispatch {
  case decoder_for(name) {
    None -> Dispatch(name:, data:, outcome: Unmodelled)
    Some(decoder) ->
      case decode.run(data, decoder) {
        Ok(event) -> Dispatch(name:, data:, outcome: Decoded(event))
        Error(errors) -> Dispatch(name:, data:, outcome: Malformed(errors:))
      }
  }
}

pub fn is_modelled(name: String) -> Bool {
  option.is_some(decoder_for(name))
}

pub fn name(event: Event) -> String {
  case event {
    ReadyEvent(_) -> "READY"
    ResumedEvent -> "RESUMED"
    RateLimitedEvent(_) -> "RATE_LIMITED"
    GuildCreateAvailable(_) | GuildCreateUnavailable(_) -> "GUILD_CREATE"
    GuildUpdate(_) -> "GUILD_UPDATE"
    GuildUnavailable(_) | GuildRemoved(_) -> "GUILD_DELETE"
    GuildMemberAdd(..) -> "GUILD_MEMBER_ADD"
    GuildMemberRemove(..) -> "GUILD_MEMBER_REMOVE"
    GuildMemberUpdate(..) -> "GUILD_MEMBER_UPDATE"
    GuildMembersChunk(_) -> "GUILD_MEMBERS_CHUNK"
    GuildRoleCreate(..) -> "GUILD_ROLE_CREATE"
    GuildRoleUpdate(..) -> "GUILD_ROLE_UPDATE"
    GuildRoleDelete(..) -> "GUILD_ROLE_DELETE"
    GuildBanAdd(..) -> "GUILD_BAN_ADD"
    GuildBanRemove(..) -> "GUILD_BAN_REMOVE"
    GuildEmojisUpdate(..) -> "GUILD_EMOJIS_UPDATE"
    ChannelCreate(_) -> "CHANNEL_CREATE"
    ChannelUpdate(_) -> "CHANNEL_UPDATE"
    ChannelDelete(_) -> "CHANNEL_DELETE"
    ChannelPinsUpdate(..) -> "CHANNEL_PINS_UPDATE"
    ThreadCreate(_) -> "THREAD_CREATE"
    ThreadUpdate(_) -> "THREAD_UPDATE"
    ThreadDelete(..) -> "THREAD_DELETE"
    ThreadListSync(_) -> "THREAD_LIST_SYNC"
    ThreadMembersUpdate(_) -> "THREAD_MEMBERS_UPDATE"
    InviteCreate(_) -> "INVITE_CREATE"
    InviteDelete(..) -> "INVITE_DELETE"
    WebhooksUpdate(..) -> "WEBHOOKS_UPDATE"
    MessageCreate(_) -> "MESSAGE_CREATE"
    MessageUpdate(_) -> "MESSAGE_UPDATE"
    MessageDelete(..) -> "MESSAGE_DELETE"
    MessageDeleteBulk(..) -> "MESSAGE_DELETE_BULK"
    MessageReactionAdd(_) -> "MESSAGE_REACTION_ADD"
    MessageReactionRemove(_) -> "MESSAGE_REACTION_REMOVE"
    MessageReactionRemoveAll(..) -> "MESSAGE_REACTION_REMOVE_ALL"
    MessageReactionRemoveEmoji(..) -> "MESSAGE_REACTION_REMOVE_EMOJI"
    MessagePollVoteAdd(_) -> "MESSAGE_POLL_VOTE_ADD"
    MessagePollVoteRemove(_) -> "MESSAGE_POLL_VOTE_REMOVE"
    InteractionCreate(_) -> "INTERACTION_CREATE"
    TypingStartEvent(_) -> "TYPING_START"
    UserUpdate(_) -> "USER_UPDATE"
    VoiceStateUpdate(_) -> "VOICE_STATE_UPDATE"
    VoiceServerUpdate(..) -> "VOICE_SERVER_UPDATE"
    VoiceChannelStatusUpdate(..) -> "VOICE_CHANNEL_STATUS_UPDATE"
    VoiceChannelStartTimeUpdate(..) -> "VOICE_CHANNEL_START_TIME_UPDATE"
    Raw(wire_name, _) -> wire_name
  }
}

fn decoder_for(name: String) -> Option(Decoder(Event)) {
  case name {
    "READY" -> Some(decode.map(ready.decoder(), ReadyEvent))
    "RESUMED" -> Some(decode.success(ResumedEvent))
    "RATE_LIMITED" ->
      Some(decode.map(session.rate_limited_decoder(), RateLimitedEvent))

    "GUILD_CREATE" ->
      Some(guilds.create_decoder(
        available: GuildCreateAvailable,
        unavailable: GuildCreateUnavailable,
      ))
    "GUILD_UPDATE" -> Some(decode.map(guild.decoder(), GuildUpdate))
    "GUILD_DELETE" ->
      Some(guilds.delete_decoder(
        outage: GuildUnavailable,
        removed: GuildRemoved,
      ))

    "GUILD_MEMBER_ADD" -> Some(guilds.member_decoder(GuildMemberAdd))
    "GUILD_MEMBER_REMOVE" -> Some(guilds.user_decoder(GuildMemberRemove))
    "GUILD_MEMBER_UPDATE" -> Some(guilds.member_decoder(GuildMemberUpdate))
    "GUILD_MEMBERS_CHUNK" ->
      Some(decode.map(guilds.members_chunk_decoder(), GuildMembersChunk))

    "GUILD_ROLE_CREATE" -> Some(guilds.role_decoder(GuildRoleCreate))
    "GUILD_ROLE_UPDATE" -> Some(guilds.role_decoder(GuildRoleUpdate))
    "GUILD_ROLE_DELETE" -> Some(guilds.role_delete_decoder(GuildRoleDelete))

    "GUILD_BAN_ADD" -> Some(guilds.user_decoder(GuildBanAdd))
    "GUILD_BAN_REMOVE" -> Some(guilds.user_decoder(GuildBanRemove))
    "GUILD_EMOJIS_UPDATE" ->
      Some(guilds.emojis_update_decoder(GuildEmojisUpdate))

    "CHANNEL_CREATE" -> Some(decode.map(channel.decoder(), ChannelCreate))
    "CHANNEL_UPDATE" -> Some(decode.map(channel.decoder(), ChannelUpdate))
    "CHANNEL_DELETE" -> Some(decode.map(channel.decoder(), ChannelDelete))
    "CHANNEL_PINS_UPDATE" ->
      Some(channels.pins_update_decoder(ChannelPinsUpdate))

    "THREAD_CREATE" -> Some(decode.map(channel.decoder(), ThreadCreate))
    "THREAD_UPDATE" -> Some(decode.map(channel.decoder(), ThreadUpdate))
    "THREAD_DELETE" -> Some(channels.thread_delete_decoder(ThreadDelete))

    "THREAD_LIST_SYNC" ->
      Some(decode.map(channels.thread_list_sync_decoder(), ThreadListSync))
    "THREAD_MEMBERS_UPDATE" ->
      Some(decode.map(
        channels.thread_members_update_decoder(),
        ThreadMembersUpdate,
      ))

    "INVITE_CREATE" ->
      Some(decode.map(channels.invite_create_decoder(), InviteCreate))
    "INVITE_DELETE" -> Some(channels.invite_delete_decoder(InviteDelete))
    "WEBHOOKS_UPDATE" -> Some(channels.webhooks_update_decoder(WebhooksUpdate))

    "MESSAGE_CREATE" -> Some(decode.map(message.decoder(), MessageCreate))
    "MESSAGE_UPDATE" ->
      Some(decode.map(message.update_decoder(), MessageUpdate))
    "MESSAGE_DELETE" -> Some(messages.delete_decoder(MessageDelete))
    "MESSAGE_DELETE_BULK" ->
      Some(messages.delete_bulk_decoder(MessageDeleteBulk))

    "MESSAGE_REACTION_ADD" ->
      Some(decode.map(messages.reaction_add_decoder(), MessageReactionAdd))
    "MESSAGE_REACTION_REMOVE" ->
      Some(decode.map(messages.reaction_remove_decoder(), MessageReactionRemove))
    "MESSAGE_REACTION_REMOVE_ALL" ->
      Some(messages.reaction_remove_all_decoder(MessageReactionRemoveAll))
    "MESSAGE_REACTION_REMOVE_EMOJI" ->
      Some(messages.reaction_remove_emoji_decoder(MessageReactionRemoveEmoji))

    "MESSAGE_POLL_VOTE_ADD" ->
      Some(decode.map(messages.poll_vote_decoder(), MessagePollVoteAdd))
    "MESSAGE_POLL_VOTE_REMOVE" ->
      Some(decode.map(messages.poll_vote_decoder(), MessagePollVoteRemove))

    "INTERACTION_CREATE" ->
      Some(decode.map(interaction.decoder(), InteractionCreate))
    "TYPING_START" ->
      Some(decode.map(presence.typing_start_decoder(), TypingStartEvent))
    "USER_UPDATE" -> Some(decode.map(user.decoder(), UserUpdate))
    "VOICE_STATE_UPDATE" ->
      Some(decode.map(voice_state.decoder(), VoiceStateUpdate))
    "VOICE_SERVER_UPDATE" ->
      Some(voice.server_update_decoder(VoiceServerUpdate))
    "VOICE_CHANNEL_STATUS_UPDATE" ->
      Some(voice.channel_status_decoder(VoiceChannelStatusUpdate))
    "VOICE_CHANNEL_START_TIME_UPDATE" ->
      Some(voice.channel_start_time_decoder(VoiceChannelStartTimeUpdate))

    _ -> None
  }
}
