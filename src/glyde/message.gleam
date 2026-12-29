import gleam/dynamic.{type Dynamic}
import gleam/dynamic/decode.{type Decoder}
import gleam/int
import gleam/json.{type Json}
import gleam/list
import gleam/option.{type Option, None, Some}
import glyde/api
import glyde/attachment.{type EditAttachments, type File, KeepAttachments}
import glyde/channel
import glyde/component
import glyde/embed.{type Embed}
import glyde/emoji.{type Emoji, Custom, Unicode}
import glyde/field.{type Field, Absent, Null, Present}
import glyde/flags.{type Flags}
import glyde/id
import glyde/member
import glyde/mentions.{type AllowedMentions}
import glyde/rest.{type Call}
import glyde/rest/body.{type Body}
import glyde/rest/query
import glyde/rest/seg
import glyde/unreadable.{type Readable}
import glyde/user
import glyde/wire

pub type Message {
  Message(
    id: id.MessageId,
    channel_id: id.ChannelId,
    guild_id: Option(id.GuildId),
    author: user.User,
    member: Option(member.GuildMember),
    content: String,
    timestamp: String,
    edited_timestamp: Option(String),
    tts: Bool,
    mention_everyone: Bool,
    mentions: List(Mention),
    mention_roles: List(id.RoleId),
    mention_channels: List(ChannelMention),
    attachments: List(attachment.Attachment),
    embeds: List(embed.Embed),
    reactions: List(Reaction),
    nonce: Option(Nonce),
    pinned: Bool,
    webhook_id: Option(id.WebhookId),
    type_: Result(MessageType, Int),
    application_id: Option(id.ApplicationId),
    flags: MessageFlags,
    message_reference: Option(MessageReference),
    referenced_message: Field(Message),
    thread: Option(channel.Channel),
    components: List(Readable(component.Component)),
    sticker_items: List(StickerItem),
    position: Option(Int),
    actor: Option(user.User),
  )
}

pub type Mention {
  Mention(user: user.User, member: Option(member.GuildMember))
}

pub type Nonce {
  StringNonce(String)
  IntNonce(Int)
}

pub type ChannelMention {
  ChannelMention(
    id: id.ChannelId,
    guild_id: id.GuildId,
    type_: Result(channel.ChannelType, Int),
    name: String,
  )
}

pub type StickerItem {
  StickerItem(
    id: id.StickerId,
    name: String,
    format_type: Result(StickerFormat, Int),
  )
}

pub type StickerFormat {
  PngSticker
  ApngSticker
  LottieSticker
  GifSticker
}

pub type Reaction {
  Reaction(
    count: Int,
    count_details: ReactionCountDetails,
    me: Bool,
    me_burst: Bool,
    emoji: emoji.Emoji,
    burst_colors: List(String),
  )
}

pub type ReactionCountDetails {
  ReactionCountDetails(burst: Int, normal: Int)
}

pub type ReactionType {
  NormalReaction
  BurstReaction
}

pub type MessageReference {
  MessageReference(
    type_: Result(MessageReferenceType, Int),
    message_id: Option(id.MessageId),
    channel_id: Option(id.ChannelId),
    guild_id: Option(id.GuildId),
  )
}

pub type MessageReferenceType {
  DefaultReference
  ForwardReference
}

pub type MessageType {
  DefaultMessage
  RecipientAdd
  RecipientRemove
  Call
  ChannelNameChange
  ChannelIconChange
  ChannelPinnedMessage
  UserJoin
  GuildBoost
  GuildBoostTier1
  GuildBoostTier2
  GuildBoostTier3
  ChannelFollowAdd
  GuildDiscoveryDisqualified
  GuildDiscoveryRequalified
  GuildDiscoveryGracePeriodInitialWarning
  GuildDiscoveryGracePeriodFinalWarning
  ThreadCreated
  ReplyMessage
  ChatInputCommand
  ThreadStarterMessage
  GuildInviteReminder
  ContextMenuCommand
  AutoModerationAction
  RoleSubscriptionPurchase
  InteractionPremiumUpsell
  StageStart
  StageEnd
  StageSpeaker
  StageTopic
  GuildApplicationPremiumSubscription
  GuildIncidentAlertModeEnabled
  GuildIncidentAlertModeDisabled
  GuildIncidentReportRaid
  GuildIncidentReportFalseAlarm
  PurchaseNotification
  PollResult
}

pub fn message_type_from_int(value: Int) -> Result(MessageType, Int) {
  case value {
    0 -> Ok(DefaultMessage)
    1 -> Ok(RecipientAdd)
    2 -> Ok(RecipientRemove)
    3 -> Ok(Call)
    4 -> Ok(ChannelNameChange)
    5 -> Ok(ChannelIconChange)
    6 -> Ok(ChannelPinnedMessage)
    7 -> Ok(UserJoin)
    8 -> Ok(GuildBoost)
    9 -> Ok(GuildBoostTier1)
    10 -> Ok(GuildBoostTier2)
    11 -> Ok(GuildBoostTier3)
    12 -> Ok(ChannelFollowAdd)
    14 -> Ok(GuildDiscoveryDisqualified)
    15 -> Ok(GuildDiscoveryRequalified)
    16 -> Ok(GuildDiscoveryGracePeriodInitialWarning)
    17 -> Ok(GuildDiscoveryGracePeriodFinalWarning)
    18 -> Ok(ThreadCreated)
    19 -> Ok(ReplyMessage)
    20 -> Ok(ChatInputCommand)
    21 -> Ok(ThreadStarterMessage)
    22 -> Ok(GuildInviteReminder)
    23 -> Ok(ContextMenuCommand)
    24 -> Ok(AutoModerationAction)
    25 -> Ok(RoleSubscriptionPurchase)
    26 -> Ok(InteractionPremiumUpsell)
    27 -> Ok(StageStart)
    28 -> Ok(StageEnd)
    29 -> Ok(StageSpeaker)
    31 -> Ok(StageTopic)
    32 -> Ok(GuildApplicationPremiumSubscription)
    36 -> Ok(GuildIncidentAlertModeEnabled)
    37 -> Ok(GuildIncidentAlertModeDisabled)
    38 -> Ok(GuildIncidentReportRaid)
    39 -> Ok(GuildIncidentReportFalseAlarm)
    44 -> Ok(PurchaseNotification)
    46 -> Ok(PollResult)
    unknown -> Error(unknown)
  }
}

pub fn message_type_to_int(value: MessageType) -> Int {
  case value {
    DefaultMessage -> 0
    RecipientAdd -> 1
    RecipientRemove -> 2
    Call -> 3
    ChannelNameChange -> 4
    ChannelIconChange -> 5
    ChannelPinnedMessage -> 6
    UserJoin -> 7
    GuildBoost -> 8
    GuildBoostTier1 -> 9
    GuildBoostTier2 -> 10
    GuildBoostTier3 -> 11
    ChannelFollowAdd -> 12
    GuildDiscoveryDisqualified -> 14
    GuildDiscoveryRequalified -> 15
    GuildDiscoveryGracePeriodInitialWarning -> 16
    GuildDiscoveryGracePeriodFinalWarning -> 17
    ThreadCreated -> 18
    ReplyMessage -> 19
    ChatInputCommand -> 20
    ThreadStarterMessage -> 21
    GuildInviteReminder -> 22
    ContextMenuCommand -> 23
    AutoModerationAction -> 24
    RoleSubscriptionPurchase -> 25
    InteractionPremiumUpsell -> 26
    StageStart -> 27
    StageEnd -> 28
    StageSpeaker -> 29
    StageTopic -> 31
    GuildApplicationPremiumSubscription -> 32
    GuildIncidentAlertModeEnabled -> 36
    GuildIncidentAlertModeDisabled -> 37
    GuildIncidentReportRaid -> 38
    GuildIncidentReportFalseAlarm -> 39
    PurchaseNotification -> 44
    PollResult -> 46
  }
}

pub fn message_type_decoder() -> Decoder(Result(MessageType, Int)) {
  wire.integer() |> decode.map(message_type_from_int)
}

pub fn message_type_to_json(value: MessageType) -> Json {
  json.int(message_type_to_int(value))
}

pub fn is_deletable(value: MessageType) -> Bool {
  case value {
    RecipientAdd
    | RecipientRemove
    | Call
    | ChannelNameChange
    | ChannelIconChange
    | ThreadStarterMessage -> False
    DefaultMessage
    | ChannelPinnedMessage
    | UserJoin
    | GuildBoost
    | GuildBoostTier1
    | GuildBoostTier2
    | GuildBoostTier3
    | ChannelFollowAdd
    | GuildDiscoveryDisqualified
    | GuildDiscoveryRequalified
    | GuildDiscoveryGracePeriodInitialWarning
    | GuildDiscoveryGracePeriodFinalWarning
    | ThreadCreated
    | ReplyMessage
    | ChatInputCommand
    | GuildInviteReminder
    | ContextMenuCommand
    | AutoModerationAction
    | RoleSubscriptionPurchase
    | InteractionPremiumUpsell
    | StageStart
    | StageEnd
    | StageSpeaker
    | StageTopic
    | GuildApplicationPremiumSubscription
    | GuildIncidentAlertModeEnabled
    | GuildIncidentAlertModeDisabled
    | GuildIncidentReportRaid
    | GuildIncidentReportFalseAlarm
    | PurchaseNotification
    | PollResult -> True
  }
}

pub fn message_reference_type_from_int(
  value: Int,
) -> Result(MessageReferenceType, Int) {
  case value {
    0 -> Ok(DefaultReference)
    1 -> Ok(ForwardReference)
    unknown -> Error(unknown)
  }
}

pub fn message_reference_type_to_int(value: MessageReferenceType) -> Int {
  case value {
    DefaultReference -> 0
    ForwardReference -> 1
  }
}

pub fn message_reference_type_decoder() -> Decoder(
  Result(MessageReferenceType, Int),
) {
  wire.integer() |> decode.map(message_reference_type_from_int)
}

pub fn message_reference_type_to_json(value: MessageReferenceType) -> Json {
  json.int(message_reference_type_to_int(value))
}

pub fn sticker_format_from_int(value: Int) -> Result(StickerFormat, Int) {
  case value {
    1 -> Ok(PngSticker)
    2 -> Ok(ApngSticker)
    3 -> Ok(LottieSticker)
    4 -> Ok(GifSticker)
    unknown -> Error(unknown)
  }
}

pub fn sticker_format_to_int(value: StickerFormat) -> Int {
  case value {
    PngSticker -> 1
    ApngSticker -> 2
    LottieSticker -> 3
    GifSticker -> 4
  }
}

pub fn reaction_type_from_int(value: Int) -> Result(ReactionType, Int) {
  case value {
    0 -> Ok(NormalReaction)
    1 -> Ok(BurstReaction)
    unknown -> Error(unknown)
  }
}

pub fn reaction_type_to_int(value: ReactionType) -> Int {
  case value {
    NormalReaction -> 0
    BurstReaction -> 1
  }
}

pub fn reaction_type_decoder() -> Decoder(Result(ReactionType, Int)) {
  wire.integer() |> decode.map(reaction_type_from_int)
}

pub type MessageFlags =
  Flags(MessageFlag)

pub type MessageFlag {
  Crossposted
  IsCrosspost
  SuppressEmbeds
  SourceMessageDeleted
  Urgent
  HasThread
  Ephemeral
  Loading
  FailedToMentionSomeRolesInThread
  SuppressNotifications
  IsVoiceMessage
  HasSnapshot
  IsComponentsV2
}

fn message_flag_bit(flag: MessageFlag) -> Int {
  case flag {
    Crossposted -> 1
    IsCrosspost -> 2
    SuppressEmbeds -> 4
    SourceMessageDeleted -> 8
    Urgent -> 16
    HasThread -> 32
    Ephemeral -> 64
    Loading -> 128
    FailedToMentionSomeRolesInThread -> 256
    SuppressNotifications -> 4096
    IsVoiceMessage -> 8192
    HasSnapshot -> 16_384
    IsComponentsV2 -> 32_768
  }
}

pub const no_flags: MessageFlags = flags.none

pub fn message_flags(of chosen: List(MessageFlag)) -> MessageFlags {
  list.fold(chosen, no_flags, with_flag)
}

pub fn has_flag(bits: MessageFlags, flag: MessageFlag) -> Bool {
  flags.has_bit(bits, message_flag_bit(flag))
}

pub fn with_flag(bits: MessageFlags, flag: MessageFlag) -> MessageFlags {
  flags.set_bit(bits, message_flag_bit(flag))
}

pub fn without_flag(bits: MessageFlags, flag: MessageFlag) -> MessageFlags {
  flags.clear_bit(bits, message_flag_bit(flag))
}

pub fn decoder() -> Decoder(Message) {
  use id <- decode.field("id", id.decoder())
  use channel_id <- decode.field("channel_id", id.decoder())
  use guild_id <- wire.opt_field("guild_id", id.decoder())
  use author <- decode.field("author", user.decoder())
  use member <- wire.opt_field("member", member.decoder())
  use content <- wire.string_field("content", "")
  use timestamp <- wire.string_field("timestamp", "")
  use edited_timestamp <- wire.opt_field("edited_timestamp", decode.string)
  use tts <- wire.flag_field("tts", False)
  use mention_everyone <- wire.flag_field("mention_everyone", False)
  use mentions <- wire.list_field("mentions", mention_decoder())
  use mention_roles <- wire.list_field("mention_roles", id.decoder())
  use mention_channels <- wire.list_field(
    "mention_channels",
    channel_mention_decoder(),
  )
  use attachments <- wire.list_field("attachments", attachment.decoder())
  use embeds <- wire.list_field("embeds", embed.decoder())
  use reactions <- wire.list_field("reactions", reaction_decoder())
  use nonce <- wire.opt_field("nonce", nonce_decoder())
  use pinned <- wire.flag_field("pinned", False)
  use webhook_id <- wire.opt_field("webhook_id", id.decoder())
  use type_ <- wire.kind_field("type", message_type_from_int)
  use application_id <- wire.opt_field("application_id", id.decoder())
  use flags <- wire.enum_field("flags", flags.from_int)
  use message_reference <- wire.opt_field(
    "message_reference",
    message_reference_decoder(),
  )
  use referenced_message <- wire.tri_field(
    "referenced_message",
    decode.recursive(decoder),
  )
  use thread <- wire.opt_field("thread", channel.decoder())
  use components <- wire.list_field("components", component.decoder())
  use sticker_items <- wire.list_field("sticker_items", sticker_item_decoder())
  use position <- wire.opt_field("position", wire.integer())
  use actor <- wire.opt_field("actor", user.decoder())
  decode.success(Message(
    id:,
    channel_id:,
    guild_id:,
    author:,
    member:,
    content:,
    timestamp:,
    edited_timestamp:,
    tts:,
    mention_everyone:,
    mentions:,
    mention_roles:,
    mention_channels:,
    attachments:,
    embeds:,
    reactions:,
    nonce: option.flatten(nonce),
    pinned:,
    webhook_id:,
    type_:,
    application_id:,
    flags:,
    message_reference:,
    referenced_message:,
    thread:,
    components:,
    sticker_items:,
    position:,
    actor:,
  ))
}

pub fn mention_decoder() -> Decoder(Mention) {
  use user <- decode.then(user.decoder())
  use member <- wire.opt_field("member", member.decoder())
  decode.success(Mention(user:, member:))
}

pub fn nonce_decoder() -> Decoder(Option(Nonce)) {
  decode.one_of(
    decode.string |> decode.map(fn(text) { Some(StringNonce(text)) }),
    [
      wire.integer() |> decode.map(fn(value) { Some(IntNonce(value)) }),
      decode.success(None),
    ],
  )
}

pub fn nonce_to_json(value: Nonce) -> Json {
  case value {
    StringNonce(text) -> json.string(text)
    IntNonce(value) -> json.int(value)
  }
}

pub fn channel_mention_decoder() -> Decoder(ChannelMention) {
  use id <- decode.field("id", id.decoder())
  use guild_id <- decode.field("guild_id", id.decoder())
  use type_ <- wire.kind_field("type", channel.channel_type_from_int)
  use name <- wire.string_field("name", "")
  decode.success(ChannelMention(id:, guild_id:, type_:, name:))
}

pub fn sticker_item_decoder() -> Decoder(StickerItem) {
  use id <- decode.field("id", id.decoder())
  use name <- wire.string_field("name", "")
  use format_type <- wire.kind_field("format_type", sticker_format_from_int)
  decode.success(StickerItem(id:, name:, format_type:))
}

pub fn reaction_decoder() -> Decoder(Reaction) {
  use count <- wire.int_field("count", 0)
  use count_details <- wire.defaulted_field(
    "count_details",
    reaction_count_details_decoder(),
    ReactionCountDetails(burst: 0, normal: 0),
  )
  use me <- wire.flag_field("me", False)
  use me_burst <- wire.flag_field("me_burst", False)
  use emoji <- decode.field("emoji", emoji.decoder())
  use burst_colors <- wire.list_field("burst_colors", decode.string)
  decode.success(Reaction(
    count:,
    count_details:,
    me:,
    me_burst:,
    emoji:,
    burst_colors:,
  ))
}

pub fn reaction_count_details_decoder() -> Decoder(ReactionCountDetails) {
  use burst <- wire.int_field("burst", 0)
  use normal <- wire.int_field("normal", 0)
  decode.success(ReactionCountDetails(burst:, normal:))
}

pub fn message_reference_decoder() -> Decoder(MessageReference) {
  use type_ <- wire.kind_or(
    "type",
    message_reference_type_from_int,
    DefaultReference,
  )
  use message_id <- wire.opt_field("message_id", id.decoder())
  use channel_id <- wire.opt_field("channel_id", id.decoder())
  use guild_id <- wire.opt_field("guild_id", id.decoder())
  decode.success(MessageReference(type_:, message_id:, channel_id:, guild_id:))
}

pub fn referenced(message: Message) -> Option(Message) {
  case message.referenced_message {
    Present(value) -> Some(value)
    Absent | Null -> None
  }
}

pub fn mentioned_users(message: Message) -> List(user.User) {
  list.map(message.mentions, fn(mention) { mention.user })
}

pub fn is_from_webhook(message: Message) -> Bool {
  message.webhook_id != None
}

pub type MessageUpdate {
  MessageUpdate(
    id: id.MessageId,
    channel_id: id.ChannelId,
    guild_id: Option(id.GuildId),
    message: Option(Message),
    raw: Dynamic,
  )
}

pub fn update_decoder() -> Decoder(MessageUpdate) {
  use id <- decode.field("id", id.decoder())
  use channel_id <- decode.field("channel_id", id.decoder())
  use guild_id <- wire.opt_field("guild_id", id.decoder())
  use full <- wire.present_field("author")
  use message <- decode.then(case full {
    True -> decoder() |> decode.map(Some)
    False -> decode.success(None)
  })
  use raw <- decode.then(decode.dynamic)
  decode.success(MessageUpdate(id:, channel_id:, guild_id:, message:, raw:))
}

pub type PinnedMessage {
  PinnedMessage(pinned_at: String, message: Message)
}

pub type PinList {
  PinList(items: List(PinnedMessage), has_more: Bool)
}

pub fn pinned_message_decoder() -> Decoder(PinnedMessage) {
  use pinned_at <- wire.string_field("pinned_at", "")
  use message <- decode.field("message", decoder())
  decode.success(PinnedMessage(pinned_at:, message:))
}

pub fn pin_list_decoder() -> Decoder(PinList) {
  use items <- wire.list_field("items", pinned_message_decoder())
  use has_more <- wire.flag_field("has_more", False)
  decode.success(PinList(items:, has_more:))
}

pub type Reference {
  Reply(
    message_id: id.MessageId,
    channel_id: Option(id.ChannelId),
    guild_id: Option(id.GuildId),
    fail_if_not_exists: Bool,
  )

  Forward(
    message_id: id.MessageId,
    channel_id: id.ChannelId,
    guild_id: Option(id.GuildId),
  )
}

pub fn reference_to_json(value: Reference) -> Json {
  case value {
    Reply(message_id:, channel_id:, guild_id:, fail_if_not_exists:) ->
      wire.object([
        #("type", Present(reference_type(value))),
        #("message_id", Present(id.to_json(message_id))),
        #("channel_id", wire.put(wire.opt(channel_id), id.to_json)),
        #("guild_id", wire.put(wire.opt(guild_id), id.to_json)),
        #("fail_if_not_exists", Present(json.bool(fail_if_not_exists))),
      ])

    Forward(message_id:, channel_id:, guild_id:) ->
      wire.object([
        #("type", Present(reference_type(value))),
        #("message_id", Present(id.to_json(message_id))),
        #("channel_id", Present(id.to_json(channel_id))),
        #("guild_id", wire.put(wire.opt(guild_id), id.to_json)),
      ])
  }
}

fn reference_type(value: Reference) -> Json {
  message_reference_type_to_json(case value {
    Reply(..) -> DefaultReference
    Forward(..) -> ForwardReference
  })
}

pub type Draft {
  Draft(
    content: Option(String),
    embeds: List(Embed),
    components: List(Readable(component.Component)),
    sticker_ids: List(id.StickerId),
    files: List(File),
    allowed_mentions: Option(AllowedMentions),
    reference: Option(Reference),
    tts: Bool,
    nonce: NoncePolicy,
    flags: MessageFlags,
  )
}

pub type NoncePolicy {
  NoNonce

  UseNonce(value: Nonce, enforce: Bool)
}

const empty =
  Draft(
    content: None,
    embeds: [],
    components: [],
    sticker_ids: [],
    files: [],
    allowed_mentions: None,
    reference: None,
    tts: False,
    nonce: NoNonce,
    flags: no_flags,
  )

pub fn new() -> Draft {
  empty
}

pub fn text(content: String) -> Draft {
  Draft(..new(), content: Some(content))
}

pub fn redraft(message: Message) -> Draft {
  Draft(
    ..new(),
    content: case message.content {
      "" -> None
      content -> Some(content)
    },
    embeds: message.embeds,
    components: message.components,
    sticker_ids: list.map(message.sticker_items, fn(item) { item.id }),
    flags: settable_on_create(message.flags),
  )
}

fn settable_on_create(received: MessageFlags) -> MessageFlags {
  [SuppressEmbeds, SuppressNotifications, IsComponentsV2]
  |> list.filter(fn(flag) { has_flag(received, flag) })
  |> message_flags
}

pub fn content(draft: Draft, content: String) -> Draft {
  Draft(..draft, content: Some(content))
}

pub fn embed(draft: Draft, embed: Embed) -> Draft {
  Draft(..draft, embeds: list.append(draft.embeds, [embed]))
}

pub fn attach(draft: Draft, file: File) -> Draft {
  Draft(..draft, files: list.append(draft.files, [file]))
}

pub fn component(draft: Draft, component: component.Component) -> Draft {
  Draft(..draft, components: list.append(draft.components, [Ok(component)]))
}

pub fn sticker(draft: Draft, sticker: id.StickerId) -> Draft {
  Draft(..draft, sticker_ids: list.append(draft.sticker_ids, [sticker]))
}

pub fn allowed_mentions(draft: Draft, policy: AllowedMentions) -> Draft {
  Draft(..draft, allowed_mentions: Some(policy))
}

pub fn reply_to(draft: Draft, message_id: id.MessageId) -> Draft {
  Draft(
    ..draft,
    reference: Some(Reply(
      message_id: message_id,
      channel_id: None,
      guild_id: None,
      fail_if_not_exists: True,
    )),
  )
}

pub fn forward_of(
  draft: Draft,
  message_id: id.MessageId,
  from channel_id: id.ChannelId,
) -> Draft {
  Draft(
    ..draft,
    reference: Some(Forward(
      message_id: message_id,
      channel_id: channel_id,
      guild_id: None,
    )),
  )
}

pub fn tts(draft: Draft) -> Draft {
  Draft(..draft, tts: True)
}

pub fn suppress_embeds(draft: Draft) -> Draft {
  with(draft, SuppressEmbeds)
}

pub fn silent(draft: Draft) -> Draft {
  with(draft, SuppressNotifications)
}

fn with(draft: Draft, flag: MessageFlag) -> Draft {
  Draft(..draft, flags: with_flag(draft.flags, flag))
}

pub fn with_nonce(draft: Draft, value: Nonce) -> Draft {
  Draft(..draft, nonce: UseNonce(value:, enforce: True))
}

pub fn with_correlation_nonce(draft: Draft, value: Nonce) -> Draft {
  Draft(..draft, nonce: UseNonce(value:, enforce: False))
}

pub fn to_body(draft: Draft) -> Body {
  case draft.files {
    [] -> body.json(create_fields(draft))
    files ->
      body.Form(payload: create_fields(draft), files: attachment.parts(files))
  }
}

fn create_fields(draft: Draft) -> List(#(String, Json)) {
  wire.entries([
    #("content", wire.put(wire.opt(draft.content), json.string)),
    #("nonce", nonce(draft.nonce)),
    #("tts", wire.flag(draft.tts)),
    #("embeds", wire.put_list(wire.opt_list(draft.embeds), embed.to_json)),
    #(
      "allowed_mentions",
      wire.put(wire.opt(draft.allowed_mentions), mentions.to_json),
    ),
    #(
      "message_reference",
      wire.put(wire.opt(draft.reference), reference_to_json),
    ),
    #(
      "components",
      wire.put_list(wire.opt_list(draft.components), unreadable.to_json(
        _,
        component.to_json,
      )),
    ),
    #(
      "sticker_ids",
      wire.put_list(wire.opt_list(draft.sticker_ids), id.to_json),
    ),
    #("attachments", attachment.new_attachments_field(draft.files)),
    #("flags", flags_field(flags_for(draft.flags, draft.components))),
    #("enforce_nonce", enforcement(draft.nonce)),
  ])
}

pub type Edit {
  Edit(
    content: Field(String),
    embeds: Field(List(Embed)),
    components: Field(List(Readable(component.Component))),
    flags: Field(MessageFlags),
    allowed_mentions: AllowedMentions,
    attachments: EditAttachments,
  )
}

pub fn new_edit(mentions: AllowedMentions) -> Edit {
  Edit(
    content: Absent,
    embeds: Absent,
    components: Absent,
    flags: Absent,
    allowed_mentions: mentions,
    attachments: KeepAttachments,
  )
}

pub fn replace_components(
  edit: Edit,
  components: List(component.Component),
) -> Edit {
  Edit(..edit, components: Present(list.map(components, Ok)))
}

pub fn edit_body(edit: Edit) -> Body {
  case edit_files(edit) {
    [] -> body.json(edit_fields(edit))
    files ->
      body.Form(payload: edit_fields(edit), files: attachment.parts(files))
  }
}

fn edit_fields(edit: Edit) -> List(#(String, Json)) {
  wire.entries(edit_entries(edit))
}

pub fn edit_entries(edit: Edit) -> List(#(String, Field(Json))) {
  [
    #("content", wire.put(edit.content, json.string)),
    #("embeds", wire.put_list(edit.embeds, embed.to_json)),
    #("flags", wire.put(edit_flags(edit), flags.to_json)),
    #("allowed_mentions", mention_policy(edit)),
    #(
      "components",
      wire.put_list(edit.components, unreadable.to_json(_, component.to_json)),
    ),
    #("attachments", attachment.attachments_field(edit.attachments)),
  ]
}

fn edit_flags(edit: Edit) -> Field(MessageFlags) {
  case edit.components {
    Present(components) ->
      case component.needs_v2(components), edit.flags {
        True, Present(chosen) -> Present(with_flag(chosen, IsComponentsV2))
        True, _ -> Present(message_flags(of: [IsComponentsV2]))
        False, chosen -> chosen
      }
    _ -> edit.flags
  }
}

fn mention_policy(edit: Edit) -> Field(Json) {
  case field.is_absent(edit.content) && field.is_absent(edit.components) {
    True -> Absent
    False -> Present(mentions.to_json(edit.allowed_mentions))
  }
}

pub fn edit_files(edit: Edit) -> List(File) {
  attachment.added_files(edit.attachments)
}

pub fn bulk_delete_body(messages: List(id.MessageId)) -> Body {
  body.json([#("messages", json.array(messages, id.to_json))])
}

@internal
pub fn flags_for(
  chosen: MessageFlags,
  components: List(Readable(component.Component)),
) -> MessageFlags {
  case component.needs_v2(components) {
    True -> with_flag(chosen, IsComponentsV2)
    False -> chosen
  }
}

pub fn flags_field(value: MessageFlags) -> Field(Json) {
  case flags.to_int(value) {
    0 -> Absent
    _ -> Present(flags.to_json(value))
  }
}

fn nonce(policy: NoncePolicy) -> Field(Json) {
  case policy {
    NoNonce -> Absent
    UseNonce(value:, ..) -> Present(nonce_to_json(value))
  }
}

fn enforcement(policy: NoncePolicy) -> Field(Json) {
  case policy {
    NoNonce | UseNonce(enforce: False, ..) -> Absent
    UseNonce(enforce: True, ..) -> Present(json.bool(True))
  }
}

pub type MessageCursor {
  Around(id.MessageId)
  Before(id.MessageId)
  After(id.MessageId)
}

pub fn list(
  api: api.Api,
  channel: id.ChannelId,
  cursor cursor: Option(MessageCursor),
  limit limit: Option(Int),
) -> Result(List(Message), api.CallFailure) {
  api.execute(api, list_call(channel, cursor:, limit:))
}

pub fn list_call(
  channel: id.ChannelId,
  cursor cursor: Option(MessageCursor),
  limit limit: Option(Int),
) -> Call(List(Message)) {
  rest.get(messages_at(channel), rest.Decoded(decode.list(decoder())))
  |> rest.query(
    list.flatten([cursor_param(cursor), query.opt("limit", limit, query.number)]),
  )
}

fn cursor_param(cursor: Option(MessageCursor)) -> List(query.Param) {
  case cursor {
    None -> []
    Some(Around(message)) -> query.one("around", message, query.snowflake)
    Some(Before(message)) -> query.one("before", message, query.snowflake)
    Some(After(message)) -> query.one("after", message, query.snowflake)
  }
}

pub fn get(
  api: api.Api,
  channel: id.ChannelId,
  message: id.MessageId,
) -> Result(Message, api.CallFailure) {
  api.execute(api, get_call(channel, message))
}

pub fn get_call(channel: id.ChannelId, message: id.MessageId) -> Call(Message) {
  rest.get(message_at(channel, message), rest.Decoded(decoder()))
}

pub fn send(
  api: api.Api,
  channel: id.ChannelId,
  draft: Draft,
) -> Result(Message, api.CallFailure) {
  api.execute(api, send_call(channel, draft))
}

pub fn send_call(channel: id.ChannelId, draft: Draft) -> Call(Message) {
  rest.post(messages_at(channel), to_body(draft), rest.Decoded(decoder()))
}

pub fn reply(
  api: api.Api,
  to: Message,
  draft: Draft,
) -> Result(Message, api.CallFailure) {
  api.execute(api, reply_call(to, draft))
}

pub fn reply_call(to: Message, draft: Draft) -> Call(Message) {
  send_call(to.channel_id, reply_to(draft, to.id))
}

pub fn edit(
  api: api.Api,
  msg: Message,
  edit: Edit,
) -> Result(Message, api.CallFailure) {
  api.execute(api, edit_call(msg, edit))
}

pub fn edit_call(msg: Message, edit: Edit) -> Call(Message) {
  edit_id_call(msg.channel_id, msg.id, edit)
}

pub fn edit_id(
  api: api.Api,
  channel: id.ChannelId,
  message: id.MessageId,
  edit: Edit,
) -> Result(Message, api.CallFailure) {
  api.execute(api, edit_id_call(channel, message, edit))
}

pub fn edit_id_call(
  channel: id.ChannelId,
  message: id.MessageId,
  edit: Edit,
) -> Call(Message) {
  rest.patch(
    message_at(channel, message),
    edit_body(edit),
    rest.Decoded(decoder()),
  )
}

pub fn delete(api: api.Api, msg: Message) -> Result(Nil, api.CallFailure) {
  api.execute(api, delete_call(msg))
}

pub fn delete_call(msg: Message) -> Call(Nil) {
  delete_id_call(msg.channel_id, msg.id)
}

pub fn delete_id(
  api: api.Api,
  channel: id.ChannelId,
  message: id.MessageId,
) -> Result(Nil, api.CallFailure) {
  api.execute(api, delete_id_call(channel, message))
}

pub fn delete_id_call(
  channel: id.ChannelId,
  message: id.MessageId,
) -> Call(Nil) {
  let call = rest.delete(message_at(channel, message), rest.NoContent(Nil))
  case id.created_at_ms(message) {
    Ok(created_at_ms) -> rest.age_bucket(call, created_at_ms)
    Error(Nil) -> rest.age_bucket(call, id.discord_epoch_ms)
  }
}

pub fn bulk_delete(
  api: api.Api,
  channel: id.ChannelId,
  messages: List(id.MessageId),
) -> Result(Nil, api.CallFailure) {
  api.execute(api, bulk_delete_call(channel, messages))
}

pub fn bulk_delete_call(
  channel: id.ChannelId,
  messages: List(id.MessageId),
) -> Call(Nil) {
  rest.post(
    list.append(messages_at(channel), [seg.lit("bulk-delete")]),
    bulk_delete_body(messages),
    rest.NoContent(Nil),
  )
}

pub opaque type ReactionEmoji {
  ReactionEmoji(param: String)
}

pub fn unicode_emoji(text: String) -> ReactionEmoji {
  ReactionEmoji(text)
}

pub fn custom_emoji(emoji: id.EmojiId, name: String) -> ReactionEmoji {
  ReactionEmoji(name <> ":" <> id.to_string(emoji))
}

pub fn custom_emoji_by_id(emoji: id.EmojiId) -> ReactionEmoji {
  ReactionEmoji("e:" <> id.to_string(emoji))
}

pub fn reaction_emoji(emoji: Emoji) -> ReactionEmoji {
  case emoji {
    Unicode(name:) -> unicode_emoji(name)
    Custom(id: emoji_id, name: Some(name), ..) -> custom_emoji(emoji_id, name)
    Custom(id: emoji_id, name: None, ..) -> custom_emoji_by_id(emoji_id)
  }
}

fn reaction_type(kind: ReactionType) -> String {
  int.to_string(reaction_type_to_int(kind))
}

pub fn react(
  api: api.Api,
  msg: Message,
  emoji: ReactionEmoji,
) -> Result(Nil, api.CallFailure) {
  api.execute(api, react_call(msg, emoji))
}

pub fn react_call(msg: Message, emoji: ReactionEmoji) -> Call(Nil) {
  react_id_call(msg.channel_id, msg.id, emoji)
}

pub fn react_id(
  api: api.Api,
  channel: id.ChannelId,
  message: id.MessageId,
  emoji: ReactionEmoji,
) -> Result(Nil, api.CallFailure) {
  api.execute(api, react_id_call(channel, message, emoji))
}

pub fn react_id_call(
  channel: id.ChannelId,
  message: id.MessageId,
  emoji: ReactionEmoji,
) -> Call(Nil) {
  rest.put(
    list.append(reactions_at(channel, message, emoji), [seg.lit("@me")]),
    body.NoBody,
    rest.NoContent(Nil),
  )
}

pub fn unreact(
  api: api.Api,
  msg: Message,
  emoji: ReactionEmoji,
) -> Result(Nil, api.CallFailure) {
  api.execute(api, unreact_call(msg, emoji))
}

pub fn unreact_call(msg: Message, emoji: ReactionEmoji) -> Call(Nil) {
  unreact_id_call(msg.channel_id, msg.id, emoji)
}

pub fn unreact_id(
  api: api.Api,
  channel: id.ChannelId,
  message: id.MessageId,
  emoji: ReactionEmoji,
) -> Result(Nil, api.CallFailure) {
  api.execute(api, unreact_id_call(channel, message, emoji))
}

pub fn unreact_id_call(
  channel: id.ChannelId,
  message: id.MessageId,
  emoji: ReactionEmoji,
) -> Call(Nil) {
  rest.delete(
    list.append(reactions_at(channel, message, emoji), [seg.lit("@me")]),
    rest.NoContent(Nil),
  )
}

pub fn remove_reaction(
  api: api.Api,
  msg: Message,
  emoji: ReactionEmoji,
  user: id.UserId,
) -> Result(Nil, api.CallFailure) {
  api.execute(api, remove_reaction_call(msg, emoji, user))
}

pub fn remove_reaction_call(
  msg: Message,
  emoji: ReactionEmoji,
  user: id.UserId,
) -> Call(Nil) {
  remove_reaction_id_call(msg.channel_id, msg.id, emoji, user)
}

pub fn remove_reaction_id(
  api: api.Api,
  channel: id.ChannelId,
  message: id.MessageId,
  emoji: ReactionEmoji,
  user: id.UserId,
) -> Result(Nil, api.CallFailure) {
  api.execute(api, remove_reaction_id_call(channel, message, emoji, user))
}

pub fn remove_reaction_id_call(
  channel: id.ChannelId,
  message: id.MessageId,
  emoji: ReactionEmoji,
  user: id.UserId,
) -> Call(Nil) {
  rest.delete(
    list.append(reactions_at(channel, message, emoji), [seg.id(user)]),
    rest.NoContent(Nil),
  )
}

pub fn reactions(
  api: api.Api,
  msg: Message,
  emoji: ReactionEmoji,
  type_ type_: Option(ReactionType),
  after after: Option(id.UserId),
  limit limit: Option(Int),
) -> Result(List(user.User), api.CallFailure) {
  api.execute(api, reactions_call(msg, emoji, type_:, after:, limit:))
}

pub fn reactions_call(
  msg: Message,
  emoji: ReactionEmoji,
  type_ type_: Option(ReactionType),
  after after: Option(id.UserId),
  limit limit: Option(Int),
) -> Call(List(user.User)) {
  reactions_id_call(msg.channel_id, msg.id, emoji, type_:, after:, limit:)
}

pub fn reactions_id(
  api: api.Api,
  channel: id.ChannelId,
  message: id.MessageId,
  emoji: ReactionEmoji,
  type_ type_: Option(ReactionType),
  after after: Option(id.UserId),
  limit limit: Option(Int),
) -> Result(List(user.User), api.CallFailure) {
  api.execute(
    api,
    reactions_id_call(channel, message, emoji, type_:, after:, limit:),
  )
}

pub fn reactions_id_call(
  channel: id.ChannelId,
  message: id.MessageId,
  emoji: ReactionEmoji,
  type_ type_: Option(ReactionType),
  after after: Option(id.UserId),
  limit limit: Option(Int),
) -> Call(List(user.User)) {
  rest.get(
    reactions_at(channel, message, emoji),
    rest.Decoded(decode.list(user.decoder())),
  )
  |> rest.query(
    list.flatten([
      query.opt("type", type_, reaction_type),
      query.opt("after", after, query.snowflake),
      query.opt("limit", limit, query.number),
    ]),
  )
}

pub fn clear_emoji_reactions(
  api: api.Api,
  msg: Message,
  emoji: ReactionEmoji,
) -> Result(Nil, api.CallFailure) {
  api.execute(api, clear_emoji_reactions_call(msg, emoji))
}

pub fn clear_emoji_reactions_call(
  msg: Message,
  emoji: ReactionEmoji,
) -> Call(Nil) {
  clear_emoji_reactions_id_call(msg.channel_id, msg.id, emoji)
}

pub fn clear_emoji_reactions_id(
  api: api.Api,
  channel: id.ChannelId,
  message: id.MessageId,
  emoji: ReactionEmoji,
) -> Result(Nil, api.CallFailure) {
  api.execute(api, clear_emoji_reactions_id_call(channel, message, emoji))
}

pub fn clear_emoji_reactions_id_call(
  channel: id.ChannelId,
  message: id.MessageId,
  emoji: ReactionEmoji,
) -> Call(Nil) {
  rest.delete(reactions_at(channel, message, emoji), rest.NoContent(Nil))
}

pub fn clear_reactions(
  api: api.Api,
  msg: Message,
) -> Result(Nil, api.CallFailure) {
  api.execute(api, clear_reactions_call(msg))
}

pub fn clear_reactions_call(msg: Message) -> Call(Nil) {
  clear_reactions_id_call(msg.channel_id, msg.id)
}

pub fn clear_reactions_id(
  api: api.Api,
  channel: id.ChannelId,
  message: id.MessageId,
) -> Result(Nil, api.CallFailure) {
  api.execute(api, clear_reactions_id_call(channel, message))
}

pub fn clear_reactions_id_call(
  channel: id.ChannelId,
  message: id.MessageId,
) -> Call(Nil) {
  rest.delete(
    list.append(message_at(channel, message), [seg.lit("reactions")]),
    rest.NoContent(Nil),
  )
}

pub fn pinned_at(pin: PinnedMessage) -> channel.TimeCursor {
  channel.at_time(pin.pinned_at)
}

pub fn pins(
  api: api.Api,
  channel: id.ChannelId,
  before before: Option(channel.TimeCursor),
  limit limit: Option(Int),
) -> Result(PinList, api.CallFailure) {
  api.execute(api, pins_call(channel, before:, limit:))
}

pub fn pins_call(
  channel: id.ChannelId,
  before before: Option(channel.TimeCursor),
  limit limit: Option(Int),
) -> Call(PinList) {
  rest.get(pins_at(channel), rest.Decoded(pin_list_decoder()))
  |> rest.query(
    list.flatten([
      query.opt("before", before, channel.time_cursor_value),
      query.opt("limit", limit, query.number),
    ]),
  )
}

pub fn pin(api: api.Api, msg: Message) -> Result(Nil, api.CallFailure) {
  api.execute(api, pin_call(msg))
}

pub fn pin_call(msg: Message) -> Call(Nil) {
  pin_id_call(msg.channel_id, msg.id)
}

pub fn pin_id(
  api: api.Api,
  channel: id.ChannelId,
  message: id.MessageId,
) -> Result(Nil, api.CallFailure) {
  api.execute(api, pin_id_call(channel, message))
}

pub fn pin_id_call(channel: id.ChannelId, message: id.MessageId) -> Call(Nil) {
  rest.put(pin_at(channel, message), body.NoBody, rest.NoContent(Nil))
}

pub fn unpin(api: api.Api, msg: Message) -> Result(Nil, api.CallFailure) {
  api.execute(api, unpin_call(msg))
}

pub fn unpin_call(msg: Message) -> Call(Nil) {
  unpin_id_call(msg.channel_id, msg.id)
}

pub fn unpin_id(
  api: api.Api,
  channel: id.ChannelId,
  message: id.MessageId,
) -> Result(Nil, api.CallFailure) {
  api.execute(api, unpin_id_call(channel, message))
}

pub fn unpin_id_call(
  channel: id.ChannelId,
  message: id.MessageId,
) -> Call(Nil) {
  rest.delete(pin_at(channel, message), rest.NoContent(Nil))
}

fn messages_at(channel: id.ChannelId) -> List(seg.Seg) {
  [seg.lit("channels"), seg.channel(channel), seg.lit("messages")]
}

fn message_at(channel: id.ChannelId, message: id.MessageId) -> List(seg.Seg) {
  list.append(messages_at(channel), [seg.id(message)])
}

fn reactions_at(
  channel: id.ChannelId,
  message: id.MessageId,
  emoji: ReactionEmoji,
) -> List(seg.Seg) {
  list.append(message_at(channel, message), [
    seg.lit("reactions"),
    seg.reaction(emoji.param),
  ])
}

fn pins_at(channel: id.ChannelId) -> List(seg.Seg) {
  list.append(messages_at(channel), [seg.lit("pins")])
}

fn pin_at(channel: id.ChannelId, message: id.MessageId) -> List(seg.Seg) {
  list.append(pins_at(channel), [seg.id(message)])
}
