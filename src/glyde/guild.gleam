import gleam/dynamic/decode.{type Decoder}
import gleam/json
import gleam/list
import gleam/option.{type Option, None, Some}
import glyde/api
import glyde/channel
import glyde/emoji
import glyde/flags.{type Flags}
import glyde/id
import glyde/member
import glyde/permissions
import glyde/rest.{type Call}
import glyde/rest/body
import glyde/rest/query
import glyde/rest/seg
import glyde/role
import glyde/user
import glyde/voice_state
import glyde/wire

pub type Guild {
  Guild(
    id: id.GuildId,
    name: String,
    icon: Option(String),
    icon_hash: Option(String),
    splash: Option(String),
    discovery_splash: Option(String),
    owner_id: id.UserId,
    afk_channel_id: Option(id.ChannelId),
    afk_timeout: Int,
    widget_enabled: Option(Bool),
    widget_channel_id: Option(id.ChannelId),
    verification_level: Option(VerificationLevel),
    default_message_notifications: Option(MessageNotificationLevel),
    explicit_content_filter: Option(ExplicitContentFilterLevel),
    roles: List(role.Role),
    emojis: List(emoji.GuildEmoji),
    features: List(String),
    mfa_level: Option(MfaLevel),
    application_id: Option(id.ApplicationId),
    system_channel_id: Option(id.ChannelId),
    system_channel_flags: SystemChannelFlags,
    rules_channel_id: Option(id.ChannelId),
    max_presences: Option(Int),
    max_members: Option(Int),
    vanity_url_code: Option(String),
    description: Option(String),
    banner: Option(String),
    premium_tier: Option(PremiumTier),
    premium_subscription_count: Option(Int),
    preferred_locale: String,
    public_updates_channel_id: Option(id.ChannelId),
    max_video_channel_users: Option(Int),
    max_stage_video_channel_users: Option(Int),
    counts: Option(ApproximateCounts),
    nsfw_level: Option(GuildNsfwLevel),
    premium_progress_bar_enabled: Bool,
    safety_alerts_channel_id: Option(id.ChannelId),
    gateway_create: Option(GatewayCreate),
  )
}

pub type ApproximateCounts {
  ApproximateCounts(members: Int, presences: Int)
}

pub type GatewayCreate {
  GatewayCreate(
    joined_at: String,
    large: Bool,
    member_count: Int,
    voice_states: List(voice_state.VoiceState),
    members: List(member.GuildMember),
    channels: List(channel.Channel),
    threads: List(channel.Channel),
  )
}

pub type MaybeAvailableGuild {
  AvailableGuild(Guild)
  OfflineGuild(id.GuildId)
}

pub type UserGuild {
  UserGuild(
    id: id.GuildId,
    name: String,
    icon: Option(String),
    banner: Option(String),
    owner: Bool,
    permissions: Option(permissions.Effective),
    features: List(String),
    counts: Option(ApproximateCounts),
  )
}

pub type Ban {
  Ban(reason: Option(String), user: user.User)
}

pub type VerificationLevel {
  NoVerification
  LowVerification
  MediumVerification
  HighVerification
  VeryHighVerification
}

pub type MessageNotificationLevel {
  AllMessages
  OnlyMentions
}

pub type ExplicitContentFilterLevel {
  FilterDisabled
  FilterMembersWithoutRoles
  FilterAllMembers
}

pub type MfaLevel {
  NoMfa
  ElevatedMfa
}

pub type GuildNsfwLevel {
  DefaultNsfwLevel
  ExplicitNsfwLevel
  SafeNsfwLevel
  AgeRestrictedNsfwLevel
}

pub type PremiumTier {
  NoTier
  Tier1
  Tier2
  Tier3
}

pub type SystemChannelFlags =
  Flags(SystemChannelFlag)

pub type SystemChannelFlag {
  SuppressJoinNotifications
  SuppressPremiumSubscriptions
  SuppressGuildReminderNotifications
  SuppressJoinNotificationReplies
  SuppressRoleSubscriptionPurchaseNotifications
  SuppressRoleSubscriptionPurchaseNotificationReplies
}

fn system_channel_flag_bit(flag: SystemChannelFlag) -> Int {
  case flag {
    SuppressJoinNotifications -> 1
    SuppressPremiumSubscriptions -> 2
    SuppressGuildReminderNotifications -> 4
    SuppressJoinNotificationReplies -> 8
    SuppressRoleSubscriptionPurchaseNotifications -> 16
    SuppressRoleSubscriptionPurchaseNotificationReplies -> 32
  }
}

pub fn has_flag(bits: SystemChannelFlags, flag: SystemChannelFlag) -> Bool {
  flags.has_bit(bits, system_channel_flag_bit(flag))
}

pub const feature_community: String = "COMMUNITY"

pub const feature_discoverable: String = "DISCOVERABLE"

pub const feature_partnered: String = "PARTNERED"

pub const feature_verified: String = "VERIFIED"

pub const feature_vanity_url: String = "VANITY_URL"

pub const feature_role_icons: String = "ROLE_ICONS"

pub const feature_enhanced_role_colors: String = "ENHANCED_ROLE_COLORS"

pub const feature_invites_disabled: String = "INVITES_DISABLED"

pub fn has_feature(features: List(String), feature: String) -> Bool {
  list.contains(features, feature)
}

pub fn verification_level_from_int(value: Int) -> Option(VerificationLevel) {
  case value {
    0 -> Some(NoVerification)
    1 -> Some(LowVerification)
    2 -> Some(MediumVerification)
    3 -> Some(HighVerification)
    4 -> Some(VeryHighVerification)
    _ -> None
  }
}

pub fn verification_level_to_int(value: VerificationLevel) -> Int {
  case value {
    NoVerification -> 0
    LowVerification -> 1
    MediumVerification -> 2
    HighVerification -> 3
    VeryHighVerification -> 4
  }
}

pub fn message_notification_level_from_int(
  value: Int,
) -> Option(MessageNotificationLevel) {
  case value {
    0 -> Some(AllMessages)
    1 -> Some(OnlyMentions)
    _ -> None
  }
}

pub fn message_notification_level_to_int(
  value: MessageNotificationLevel,
) -> Int {
  case value {
    AllMessages -> 0
    OnlyMentions -> 1
  }
}

pub fn explicit_content_filter_from_int(
  value: Int,
) -> Option(ExplicitContentFilterLevel) {
  case value {
    0 -> Some(FilterDisabled)
    1 -> Some(FilterMembersWithoutRoles)
    2 -> Some(FilterAllMembers)
    _ -> None
  }
}

pub fn explicit_content_filter_to_int(
  value: ExplicitContentFilterLevel,
) -> Int {
  case value {
    FilterDisabled -> 0
    FilterMembersWithoutRoles -> 1
    FilterAllMembers -> 2
  }
}

pub fn mfa_level_from_int(value: Int) -> Option(MfaLevel) {
  case value {
    0 -> Some(NoMfa)
    1 -> Some(ElevatedMfa)
    _ -> None
  }
}

pub fn mfa_level_to_int(value: MfaLevel) -> Int {
  case value {
    NoMfa -> 0
    ElevatedMfa -> 1
  }
}

pub fn nsfw_level_from_int(value: Int) -> Option(GuildNsfwLevel) {
  case value {
    0 -> Some(DefaultNsfwLevel)
    1 -> Some(ExplicitNsfwLevel)
    2 -> Some(SafeNsfwLevel)
    3 -> Some(AgeRestrictedNsfwLevel)
    _ -> None
  }
}

pub fn nsfw_level_to_int(value: GuildNsfwLevel) -> Int {
  case value {
    DefaultNsfwLevel -> 0
    ExplicitNsfwLevel -> 1
    SafeNsfwLevel -> 2
    AgeRestrictedNsfwLevel -> 3
  }
}

pub fn premium_tier_from_int(value: Int) -> Option(PremiumTier) {
  case value {
    0 -> Some(NoTier)
    1 -> Some(Tier1)
    2 -> Some(Tier2)
    3 -> Some(Tier3)
    _ -> None
  }
}

pub fn premium_tier_to_int(value: PremiumTier) -> Int {
  case value {
    NoTier -> 0
    Tier1 -> 1
    Tier2 -> 2
    Tier3 -> 3
  }
}

pub fn decoder() -> Decoder(Guild) {
  use id <- decode.field("id", id.decoder())
  use name <- wire.string_field("name", "")
  use icon <- wire.opt_field("icon", decode.string)
  use icon_hash <- wire.opt_field("icon_hash", decode.string)
  use splash <- wire.opt_field("splash", decode.string)
  use discovery_splash <- wire.opt_field("discovery_splash", decode.string)
  use owner_id <- decode.field("owner_id", id.decoder())
  use afk_channel_id <- wire.opt_field("afk_channel_id", id.decoder())
  use afk_timeout <- wire.int_field("afk_timeout", 300)
  use widget_enabled <- wire.opt_field("widget_enabled", decode.bool)
  use widget_channel_id <- wire.opt_field("widget_channel_id", id.decoder())
  use verification_level <- wire.known_field(
    "verification_level",
    verification_level_from_int,
  )
  use default_message_notifications <- wire.known_field(
    "default_message_notifications",
    message_notification_level_from_int,
  )
  use explicit_content_filter <- wire.known_field(
    "explicit_content_filter",
    explicit_content_filter_from_int,
  )
  use roles <- wire.list_field("roles", role.decoder())
  use emojis <- wire.list_field("emojis", emoji.guild_emoji_decoder())
  use features <- wire.list_field("features", decode.string)
  use mfa_level <- wire.known_field("mfa_level", mfa_level_from_int)
  use application_id <- wire.opt_field("application_id", id.decoder())
  use system_channel_id <- wire.opt_field("system_channel_id", id.decoder())
  use system_channel_flags <- wire.enum_field(
    "system_channel_flags",
    flags.from_int,
  )
  use rules_channel_id <- wire.opt_field("rules_channel_id", id.decoder())
  use max_presences <- wire.opt_field("max_presences", wire.integer())
  use max_members <- wire.opt_field("max_members", wire.integer())
  use vanity_url_code <- wire.opt_field("vanity_url_code", decode.string)
  use description <- wire.opt_field("description", decode.string)
  use banner <- wire.opt_field("banner", decode.string)
  use premium_tier <- wire.known_field("premium_tier", premium_tier_from_int)
  use premium_subscription_count <- wire.opt_field(
    "premium_subscription_count",
    wire.integer(),
  )
  use preferred_locale <- wire.string_field("preferred_locale", "en-US")
  use public_updates_channel_id <- wire.opt_field(
    "public_updates_channel_id",
    id.decoder(),
  )
  use max_video_channel_users <- wire.opt_field(
    "max_video_channel_users",
    wire.integer(),
  )
  use max_stage_video_channel_users <- wire.opt_field(
    "max_stage_video_channel_users",
    wire.integer(),
  )
  use approximate_member_count <- wire.opt_field(
    "approximate_member_count",
    wire.integer(),
  )
  use approximate_presence_count <- wire.opt_field(
    "approximate_presence_count",
    wire.integer(),
  )
  use nsfw_level <- wire.known_field("nsfw_level", nsfw_level_from_int)
  use premium_progress_bar_enabled <- wire.flag_field(
    "premium_progress_bar_enabled",
    False,
  )
  use safety_alerts_channel_id <- wire.opt_field(
    "safety_alerts_channel_id",
    id.decoder(),
  )
  use joined_at <- wire.opt_field("joined_at", decode.string)
  use large <- wire.opt_field("large", decode.bool)
  use member_count <- wire.opt_field("member_count", wire.integer())
  use voice_states <- wire.opt_field(
    "voice_states",
    decode.list(voice_state.decoder()),
  )
  use members <- wire.opt_field("members", decode.list(member.decoder()))
  use channels <- wire.opt_field("channels", decode.list(channel.decoder()))
  use threads <- wire.opt_field("threads", decode.list(channel.decoder()))
  decode.success(Guild(
    id:,
    name:,
    icon:,
    icon_hash:,
    splash:,
    discovery_splash:,
    owner_id:,
    afk_channel_id:,
    afk_timeout:,
    widget_enabled:,
    widget_channel_id:,
    verification_level:,
    default_message_notifications:,
    explicit_content_filter:,
    roles:,
    emojis:,
    features:,
    mfa_level:,
    application_id:,
    system_channel_id:,
    system_channel_flags:,
    rules_channel_id:,
    max_presences:,
    max_members:,
    vanity_url_code:,
    description:,
    banner:,
    premium_tier:,
    premium_subscription_count:,
    preferred_locale:,
    public_updates_channel_id:,
    max_video_channel_users:,
    max_stage_video_channel_users:,
    counts: approximate_counts(
      members: approximate_member_count,
      presences: approximate_presence_count,
    ),
    nsfw_level:,
    premium_progress_bar_enabled:,
    safety_alerts_channel_id:,
    gateway_create: gateway_create(
      joined_at:,
      large:,
      member_count:,
      voice_states:,
      members:,
      channels:,
      threads:,
    ),
  ))
}

fn approximate_counts(
  members members: Option(Int),
  presences presences: Option(Int),
) -> Option(ApproximateCounts) {
  case members, presences {
    Some(members), Some(presences) ->
      Some(ApproximateCounts(members:, presences:))
    _, _ -> None
  }
}

fn gateway_create(
  joined_at joined_at: Option(String),
  large large: Option(Bool),
  member_count member_count: Option(Int),
  voice_states voice_states: Option(List(voice_state.VoiceState)),
  members members: Option(List(member.GuildMember)),
  channels channels: Option(List(channel.Channel)),
  threads threads: Option(List(channel.Channel)),
) -> Option(GatewayCreate) {
  use joined_at <- option.map(joined_at)
  GatewayCreate(
    joined_at:,
    large: option.unwrap(large, False),
    member_count: option.unwrap(member_count, 0),
    voice_states: option.unwrap(voice_states, []),
    members: option.unwrap(members, []),
    channels: option.unwrap(channels, []),
    threads: option.unwrap(threads, []),
  )
}

pub fn maybe_available_decoder() -> Decoder(MaybeAvailableGuild) {
  use unavailable <- wire.flag_field("unavailable", False)
  case unavailable {
    True ->
      decode.field("id", id.decoder(), fn(id) {
        decode.success(OfflineGuild(id))
      })
    False -> decode.map(decoder(), AvailableGuild)
  }
}

pub fn user_guild_decoder() -> Decoder(UserGuild) {
  use id <- decode.field("id", id.decoder())
  use name <- wire.string_field("name", "")
  use icon <- wire.opt_field("icon", decode.string)
  use banner <- wire.opt_field("banner", decode.string)
  use owner <- wire.flag_field("owner", False)
  use perms <- wire.opt_field("permissions", permissions.effective_decoder())
  use features <- wire.list_field("features", decode.string)
  use approximate_member_count <- wire.opt_field(
    "approximate_member_count",
    wire.integer(),
  )
  use approximate_presence_count <- wire.opt_field(
    "approximate_presence_count",
    wire.integer(),
  )
  decode.success(UserGuild(
    id:,
    name:,
    icon:,
    banner:,
    owner:,
    permissions: perms,
    features:,
    counts: approximate_counts(
      members: approximate_member_count,
      presences: approximate_presence_count,
    ),
  ))
}

pub type GuildDeparture {
  GuildOutage(id.GuildId)
  GuildGone(id.GuildId)
}

pub fn departure_decoder() -> Decoder(GuildDeparture) {
  use guild_id <- decode.field("id", id.decoder())
  use unavailable <- wire.present_field("unavailable")
  decode.success(case unavailable {
    True -> GuildOutage(guild_id)
    False -> GuildGone(guild_id)
  })
}

pub fn ban_decoder() -> Decoder(Ban) {
  use reason <- wire.opt_field("reason", decode.string)
  use user <- decode.field("user", user.decoder())
  decode.success(Ban(reason:, user:))
}

pub type CreateBan {
  CreateBan(delete_message_seconds: Option(Int))
}

pub fn create_ban() -> CreateBan {
  CreateBan(delete_message_seconds: None)
}

pub fn create_ban_body(payload: CreateBan) -> body.Body {
  body.json(
    wire.entries([
      #(
        "delete_message_seconds",
        wire.put(wire.opt(payload.delete_message_seconds), json.int),
      ),
    ]),
  )
}

pub fn get(
  api: api.Api,
  guild: id.GuildId,
  with_counts with_counts: Bool,
) -> Result(Guild, api.CallFailure) {
  api.execute(api, get_call(guild, with_counts:))
}

pub fn get_call(
  guild: id.GuildId,
  with_counts with_counts: Bool,
) -> Call(Guild) {
  rest.get([seg.lit("guilds"), seg.guild(guild)], rest.Decoded(decoder()))
  |> rest.query(query.one("with_counts", with_counts, query.flag))
}

pub fn member_permissions(
  api: api.Api,
  guild: id.GuildId,
  user: id.UserId,
) -> Result(permissions.Effective, api.CallFailure) {
  api.execute(api, member_permissions_call(guild, user))
}

pub fn member_permissions_call(
  guild: id.GuildId,
  user: id.UserId,
) -> Call(permissions.Effective) {
  permissions_call(guild, [seg.lit("member"), seg.id(user)])
}

pub fn role_permissions(
  api: api.Api,
  guild: id.GuildId,
  role: id.RoleId,
) -> Result(permissions.Effective, api.CallFailure) {
  api.execute(api, role_permissions_call(guild, role))
}

pub fn role_permissions_call(
  guild: id.GuildId,
  role: id.RoleId,
) -> Call(permissions.Effective) {
  permissions_call(guild, [seg.lit("role"), seg.id(role)])
}

fn permissions_call(
  guild: id.GuildId,
  whose: List(seg.Seg),
) -> Call(permissions.Effective) {
  rest.get(
    [seg.lit("guilds"), seg.guild(guild), seg.lit("permissions"), ..whose],
    rest.Decoded(permissions.computed_decoder()),
  )
}

pub fn channels(
  api: api.Api,
  guild: id.GuildId,
) -> Result(List(channel.Channel), api.CallFailure) {
  api.execute(api, channels_call(guild))
}

pub fn channels_call(guild: id.GuildId) -> Call(List(channel.Channel)) {
  rest.get(
    [seg.lit("guilds"), seg.guild(guild), seg.lit("channels")],
    rest.Decoded(decode.list(channel.decoder())),
  )
}

pub fn create_channel(
  api: api.Api,
  guild: id.GuildId,
  create: channel.CreateChannel,
) -> Result(channel.Channel, api.CallFailure) {
  api.execute(api, create_channel_call(guild, create))
}

pub fn create_channel_call(
  guild: id.GuildId,
  create: channel.CreateChannel,
) -> Call(channel.Channel) {
  rest.post(
    [seg.lit("guilds"), seg.guild(guild), seg.lit("channels")],
    channel.create_channel_body(create),
    rest.Decoded(channel.decoder()),
  )
}

pub fn active_threads(
  api: api.Api,
  guild: id.GuildId,
) -> Result(channel.ActiveThreads, api.CallFailure) {
  api.execute(api, active_threads_call(guild))
}

pub fn active_threads_call(guild: id.GuildId) -> Call(channel.ActiveThreads) {
  rest.get(
    [seg.lit("guilds"), seg.guild(guild), seg.lit("threads"), seg.lit("active")],
    rest.Decoded(channel.active_threads_decoder()),
  )
}

pub fn bans(
  api: api.Api,
  guild: id.GuildId,
  cursor cursor: Option(query.Page(id.User)),
  limit limit: Option(Int),
) -> Result(List(Ban), api.CallFailure) {
  api.execute(api, bans_call(guild, cursor:, limit:))
}

pub fn bans_call(
  guild: id.GuildId,
  cursor cursor: Option(query.Page(id.User)),
  limit limit: Option(Int),
) -> Call(List(Ban)) {
  rest.get(bans_at(guild), rest.Decoded(decode.list(ban_decoder())))
  |> rest.query(
    list.flatten([query.page(cursor), query.opt("limit", limit, query.number)]),
  )
}

pub fn ban_for(
  api: api.Api,
  guild: id.GuildId,
  user: id.UserId,
) -> Result(Ban, api.CallFailure) {
  api.execute(api, ban_for_call(guild, user))
}

pub fn ban_for_call(guild: id.GuildId, user: id.UserId) -> Call(Ban) {
  rest.get(ban_at(guild, user), rest.Decoded(ban_decoder()))
}

pub fn ban(
  api: api.Api,
  guild: id.GuildId,
  user: id.UserId,
  ban: CreateBan,
) -> Result(Nil, api.CallFailure) {
  api.execute(api, ban_call(guild, user, ban))
}

pub fn ban_call(
  guild: id.GuildId,
  user: id.UserId,
  ban: CreateBan,
) -> Call(Nil) {
  rest.put(ban_at(guild, user), create_ban_body(ban), rest.NoContent(Nil))
}

pub fn unban(
  api: api.Api,
  guild: id.GuildId,
  user: id.UserId,
) -> Result(Nil, api.CallFailure) {
  api.execute(api, unban_call(guild, user))
}

pub fn unban_call(guild: id.GuildId, user: id.UserId) -> Call(Nil) {
  rest.delete(ban_at(guild, user), rest.NoContent(Nil))
}

pub fn members(
  api: api.Api,
  guild: id.GuildId,
  after after: Option(id.UserId),
  limit limit: Option(Int),
) -> Result(List(member.GuildMember), api.CallFailure) {
  api.execute(api, members_call(guild, after:, limit:))
}

pub fn members_call(
  guild: id.GuildId,
  after after: Option(id.UserId),
  limit limit: Option(Int),
) -> Call(List(member.GuildMember)) {
  rest.get(members_at(guild), rest.Decoded(decode.list(member.decoder())))
  |> rest.query(
    list.flatten([
      query.opt("after", after, query.snowflake),
      query.opt("limit", limit, query.number),
    ]),
  )
}

pub fn member(
  api: api.Api,
  guild: id.GuildId,
  user: id.UserId,
) -> Result(member.GuildMember, api.CallFailure) {
  api.execute(api, member_call(guild, user))
}

pub fn member_call(
  guild: id.GuildId,
  user: id.UserId,
) -> Call(member.GuildMember) {
  rest.get(member_at(guild, user), rest.Decoded(member.decoder()))
}

pub fn search_members(
  api: api.Api,
  guild: id.GuildId,
  query search: String,
  limit limit: Option(Int),
) -> Result(List(member.GuildMember), api.CallFailure) {
  api.execute(api, search_members_call(guild, query: search, limit:))
}

pub fn search_members_call(
  guild: id.GuildId,
  query search: String,
  limit limit: Option(Int),
) -> Call(List(member.GuildMember)) {
  rest.get(
    list.append(members_at(guild), [seg.lit("search")]),
    rest.Decoded(decode.list(member.decoder())),
  )
  |> rest.query(
    list.flatten([
      query.one("query", search, query.text),
      query.opt("limit", limit, query.number),
    ]),
  )
}

pub fn edit_member(
  api: api.Api,
  guild: id.GuildId,
  user: id.UserId,
  edit: member.EditGuildMember,
) -> Result(member.GuildMember, api.CallFailure) {
  api.execute(api, edit_member_call(guild, user, edit))
}

pub fn edit_member_call(
  guild: id.GuildId,
  user: id.UserId,
  edit: member.EditGuildMember,
) -> Call(member.GuildMember) {
  rest.patch(
    member_at(guild, user),
    member.edit_guild_member_body(edit),
    rest.Decoded(member.decoder()),
  )
}

pub fn edit_me(
  api: api.Api,
  guild: id.GuildId,
  edit: member.EditCurrentMember,
) -> Result(member.GuildMember, api.CallFailure) {
  api.execute(api, edit_me_call(guild, edit))
}

pub fn edit_me_call(
  guild: id.GuildId,
  edit: member.EditCurrentMember,
) -> Call(member.GuildMember) {
  rest.patch(
    list.append(members_at(guild), [seg.lit("@me")]),
    member.edit_current_member_body(edit),
    rest.Decoded(member.decoder()),
  )
}

pub fn kick(
  api: api.Api,
  guild: id.GuildId,
  user: id.UserId,
) -> Result(Nil, api.CallFailure) {
  api.execute(api, kick_call(guild, user))
}

pub fn kick_call(guild: id.GuildId, user: id.UserId) -> Call(Nil) {
  rest.delete(member_at(guild, user), rest.NoContent(Nil))
}

pub fn add_role(
  api: api.Api,
  guild: id.GuildId,
  user: id.UserId,
  role: id.RoleId,
) -> Result(Nil, api.CallFailure) {
  api.execute(api, add_role_call(guild, user, role))
}

pub fn add_role_call(
  guild: id.GuildId,
  user: id.UserId,
  role: id.RoleId,
) -> Call(Nil) {
  rest.put(member_role_at(guild, user, role), body.NoBody, rest.NoContent(Nil))
}

pub fn remove_role(
  api: api.Api,
  guild: id.GuildId,
  user: id.UserId,
  role: id.RoleId,
) -> Result(Nil, api.CallFailure) {
  api.execute(api, remove_role_call(guild, user, role))
}

pub fn remove_role_call(
  guild: id.GuildId,
  user: id.UserId,
  role: id.RoleId,
) -> Call(Nil) {
  rest.delete(member_role_at(guild, user, role), rest.NoContent(Nil))
}

pub fn roles(
  api: api.Api,
  guild: id.GuildId,
) -> Result(List(role.Role), api.CallFailure) {
  api.execute(api, roles_call(guild))
}

pub fn roles_call(guild: id.GuildId) -> Call(List(role.Role)) {
  rest.get(roles_at(guild), rest.Decoded(decode.list(role.decoder())))
}

pub fn role(
  api: api.Api,
  guild: id.GuildId,
  role_id: id.RoleId,
) -> Result(role.Role, api.CallFailure) {
  api.execute(api, role_call(guild, role_id))
}

pub fn role_call(guild: id.GuildId, role_id: id.RoleId) -> Call(role.Role) {
  rest.get(role_at(guild, role_id), rest.Decoded(role.decoder()))
}

pub fn create_role(
  api: api.Api,
  guild: id.GuildId,
  create: role.CreateRole,
) -> Result(role.Role, api.CallFailure) {
  api.execute(api, create_role_call(guild, create))
}

pub fn create_role_call(
  guild: id.GuildId,
  create: role.CreateRole,
) -> Call(role.Role) {
  rest.post(
    roles_at(guild),
    role.create_role_body(create),
    rest.Decoded(role.decoder()),
  )
}

pub fn edit_role(
  api: api.Api,
  guild: id.GuildId,
  role_id: id.RoleId,
  edit: role.EditRole,
) -> Result(role.Role, api.CallFailure) {
  api.execute(api, edit_role_call(guild, role_id, edit))
}

pub fn edit_role_call(
  guild: id.GuildId,
  role_id: id.RoleId,
  edit: role.EditRole,
) -> Call(role.Role) {
  rest.patch(
    role_at(guild, role_id),
    role.edit_role_body(edit),
    rest.Decoded(role.decoder()),
  )
}

pub fn delete_role(
  api: api.Api,
  guild: id.GuildId,
  role_id: id.RoleId,
) -> Result(Nil, api.CallFailure) {
  api.execute(api, delete_role_call(guild, role_id))
}

pub fn delete_role_call(guild: id.GuildId, role_id: id.RoleId) -> Call(Nil) {
  rest.delete(role_at(guild, role_id), rest.NoContent(Nil))
}

pub fn mine(
  api: api.Api,
  cursor cursor: Option(query.Page(id.Guild)),
  limit limit: Option(Int),
  with_counts with_counts: Bool,
) -> Result(List(UserGuild), api.CallFailure) {
  api.execute(api, mine_call(cursor:, limit:, with_counts:))
}

pub fn mine_call(
  cursor cursor: Option(query.Page(id.Guild)),
  limit limit: Option(Int),
  with_counts with_counts: Bool,
) -> Call(List(UserGuild)) {
  rest.get(
    [seg.lit("users"), seg.lit("@me"), seg.lit("guilds")],
    rest.Decoded(decode.list(user_guild_decoder())),
  )
  |> rest.query(
    list.flatten([
      query.page(cursor),
      query.opt("limit", limit, query.number),
      query.one("with_counts", with_counts, query.flag),
    ]),
  )
}

pub fn my_member(
  api: api.Api,
  guild: id.GuildId,
) -> Result(member.GuildMember, api.CallFailure) {
  api.execute(api, my_member_call(guild))
}

pub fn my_member_call(guild: id.GuildId) -> Call(member.GuildMember) {
  rest.get(
    list.append(user_guild_at(guild), [seg.lit("member")]),
    rest.Decoded(member.decoder()),
  )
}

pub fn leave(api: api.Api, guild: id.GuildId) -> Result(Nil, api.CallFailure) {
  api.execute(api, leave_call(guild))
}

pub fn leave_call(guild: id.GuildId) -> Call(Nil) {
  rest.delete(user_guild_at(guild), rest.NoContent(Nil))
}

fn user_guild_at(guild: id.GuildId) -> List(seg.Seg) {
  [seg.lit("users"), seg.lit("@me"), seg.lit("guilds"), seg.id(guild)]
}

fn bans_at(guild: id.GuildId) -> List(seg.Seg) {
  [seg.lit("guilds"), seg.guild(guild), seg.lit("bans")]
}

fn ban_at(guild: id.GuildId, user: id.UserId) -> List(seg.Seg) {
  list.append(bans_at(guild), [seg.id(user)])
}

fn members_at(guild: id.GuildId) -> List(seg.Seg) {
  [seg.lit("guilds"), seg.guild(guild), seg.lit("members")]
}

fn member_at(guild: id.GuildId, user: id.UserId) -> List(seg.Seg) {
  list.append(members_at(guild), [seg.id(user)])
}

fn member_role_at(
  guild: id.GuildId,
  user: id.UserId,
  role_id: id.RoleId,
) -> List(seg.Seg) {
  list.append(member_at(guild, user), [seg.lit("roles"), seg.id(role_id)])
}

fn roles_at(guild: id.GuildId) -> List(seg.Seg) {
  [seg.lit("guilds"), seg.guild(guild), seg.lit("roles")]
}

fn role_at(guild: id.GuildId, role_id: id.RoleId) -> List(seg.Seg) {
  list.append(roles_at(guild), [seg.id(role_id)])
}
