import gleam/dynamic/decode.{type Decoder}
import gleam/int
import gleam/json.{type Json}
import gleam/list

pub opaque type Permissions {
  Permissions(bits: Int)
}

pub type Permission {
  CreateInstantInvite
  KickMembers
  BanMembers
  Administrator
  ManageChannels
  ManageGuild
  AddReactions
  ViewAuditLog
  PrioritySpeaker
  Stream
  ViewChannel
  SendMessages
  SendTtsMessages
  ManageMessages
  EmbedLinks
  AttachFiles
  ReadMessageHistory
  MentionEveryone
  UseExternalEmojis
  ViewGuildInsights
  Connect
  Speak
  MuteMembers
  DeafenMembers
  MoveMembers
  UseVad
  ChangeNickname
  ManageNicknames
  ManageRoles
  ManageWebhooks
  ManageGuildExpressions
  UseApplicationCommands
  RequestToSpeak
  ManageEvents
  ManageThreads
  CreatePublicThreads
  CreatePrivateThreads
  UseExternalStickers
  SendMessagesInThreads
  UseEmbeddedActivities
  ModerateMembers
  ViewCreatorMonetizationAnalytics
  UseSoundboard
  CreateGuildExpressions
  CreateEvents
  UseExternalSounds
  SendVoiceMessages
  SetVoiceChannelStatus
  SendPolls
  UseExternalApps
  PinMessages
  BypassSlowmode
}

pub fn all_permissions() -> List(Permission) {
  [
    CreateInstantInvite,
    KickMembers,
    BanMembers,
    Administrator,
    ManageChannels,
    ManageGuild,
    AddReactions,
    ViewAuditLog,
    PrioritySpeaker,
    Stream,
    ViewChannel,
    SendMessages,
    SendTtsMessages,
    ManageMessages,
    EmbedLinks,
    AttachFiles,
    ReadMessageHistory,
    MentionEveryone,
    UseExternalEmojis,
    ViewGuildInsights,
    Connect,
    Speak,
    MuteMembers,
    DeafenMembers,
    MoveMembers,
    UseVad,
    ChangeNickname,
    ManageNicknames,
    ManageRoles,
    ManageWebhooks,
    ManageGuildExpressions,
    UseApplicationCommands,
    RequestToSpeak,
    ManageEvents,
    ManageThreads,
    CreatePublicThreads,
    CreatePrivateThreads,
    UseExternalStickers,
    SendMessagesInThreads,
    UseEmbeddedActivities,
    ModerateMembers,
    ViewCreatorMonetizationAnalytics,
    UseSoundboard,
    CreateGuildExpressions,
    CreateEvents,
    UseExternalSounds,
    SendVoiceMessages,
    SetVoiceChannelStatus,
    SendPolls,
    UseExternalApps,
    PinMessages,
    BypassSlowmode,
  ]
}

pub fn bit_index(permission: Permission) -> Int {
  case permission {
    CreateInstantInvite -> 0
    KickMembers -> 1
    BanMembers -> 2
    Administrator -> 3
    ManageChannels -> 4
    ManageGuild -> 5
    AddReactions -> 6
    ViewAuditLog -> 7
    PrioritySpeaker -> 8
    Stream -> 9
    ViewChannel -> 10
    SendMessages -> 11
    SendTtsMessages -> 12
    ManageMessages -> 13
    EmbedLinks -> 14
    AttachFiles -> 15
    ReadMessageHistory -> 16
    MentionEveryone -> 17
    UseExternalEmojis -> 18
    ViewGuildInsights -> 19
    Connect -> 20
    Speak -> 21
    MuteMembers -> 22
    DeafenMembers -> 23
    MoveMembers -> 24
    UseVad -> 25
    ChangeNickname -> 26
    ManageNicknames -> 27
    ManageRoles -> 28
    ManageWebhooks -> 29
    ManageGuildExpressions -> 30
    UseApplicationCommands -> 31
    RequestToSpeak -> 32
    ManageEvents -> 33
    ManageThreads -> 34
    CreatePublicThreads -> 35
    CreatePrivateThreads -> 36
    UseExternalStickers -> 37
    SendMessagesInThreads -> 38
    UseEmbeddedActivities -> 39
    ModerateMembers -> 40
    ViewCreatorMonetizationAnalytics -> 41
    UseSoundboard -> 42
    CreateGuildExpressions -> 43
    CreateEvents -> 44
    UseExternalSounds -> 45
    SendVoiceMessages -> 46
    SetVoiceChannelStatus -> 48
    SendPolls -> 49
    UseExternalApps -> 50
    PinMessages -> 51
    BypassSlowmode -> 52
  }
}

pub type ParseError {
  NotDecimal(decimal: String)
  TooWide(decimal: String)
}

const max_field: Int = 18_446_744_073_709_551_615

pub fn parse(decimal: String) -> Result(Permissions, ParseError) {
  case decimal, int.parse(decimal) {
    "+" <> _, _ | "-" <> _, _ -> Error(NotDecimal(decimal))
    _, Ok(bits) if bits <= max_field -> Ok(Permissions(bits))
    _, Ok(_) -> Error(TooWide(decimal))
    _, Error(Nil) -> Error(NotDecimal(decimal))
  }
}

pub fn to_string(permissions: Permissions) -> String {
  int.to_string(permissions.bits)
}

pub fn none() -> Permissions {
  Permissions(0)
}

pub fn new(granted: List(Permission)) -> Permissions {
  list.fold(granted, none(), add)
}

pub fn all() -> Permissions {
  new(all_permissions())
}

pub fn contains(permissions: Permissions, permission: Permission) -> Bool {
  int.bitwise_and(permissions.bits, mask(permission)) != 0
}

pub opaque type Effective {
  Effective(bits: Permissions)
}

pub fn effective(set: Permissions) -> Effective {
  Effective(set)
}

pub fn raw(set: Effective) -> Permissions {
  set.bits
}

pub fn allows(set: Effective, permission: Permission) -> Bool {
  contains(set.bits, Administrator) || contains(set.bits, permission)
}

pub fn add(permissions: Permissions, permission: Permission) -> Permissions {
  Permissions(int.bitwise_or(permissions.bits, mask(permission)))
}

pub fn remove(permissions: Permissions, permission: Permission) -> Permissions {
  Permissions(int.bitwise_and(
    permissions.bits,
    int.bitwise_not(mask(permission)),
  ))
}

pub fn union(a: Permissions, b: Permissions) -> Permissions {
  Permissions(int.bitwise_or(a.bits, b.bits))
}

pub fn difference(a: Permissions, b: Permissions) -> Permissions {
  Permissions(int.bitwise_and(a.bits, int.bitwise_not(b.bits)))
}

pub fn to_list(permissions: Permissions) -> List(Permission) {
  list.filter(all_permissions(), contains(permissions, _))
}

pub fn decoder() -> Decoder(Permissions) {
  use decimal <- decode.then(decode.string)
  case parse(decimal) {
    Ok(permissions) -> decode.success(permissions)
    Error(NotDecimal(_)) -> decode.failure(none(), "Permissions")
    Error(TooWide(_)) -> decode.failure(none(), "Permissions of 64 bits")
  }
}

pub fn effective_decoder() -> Decoder(Effective) {
  decoder() |> decode.map(Effective)
}

pub fn computed_decoder() -> Decoder(Effective) {
  use computed <- decode.field("permissions", effective_decoder())
  decode.success(computed)
}

pub fn to_json(permissions: Permissions) -> Json {
  json.string(to_string(permissions))
}

fn mask(permission: Permission) -> Int {
  int.bitwise_shift_left(1, bit_index(permission))
}
