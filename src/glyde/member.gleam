import gleam/dynamic/decode.{type Decoder}
import gleam/json.{type Json}
import gleam/list
import gleam/option.{type Option, None, Some}
import glyde/field.{type Field, Absent}
import glyde/flags.{type Flags}
import glyde/id
import glyde/permissions
import glyde/rest/body.{type Body}
import glyde/rest/image.{type ImageData}
import glyde/user
import glyde/wire

pub type GuildMember {
  GuildMember(
    user: Option(user.User),
    nick: Option(String),
    avatar: Option(String),
    banner: Option(String),
    roles: List(id.RoleId),
    joined_at: Field(String),
    premium_since: Option(String),
    deaf: Option(Bool),
    mute: Option(Bool),
    flags: Option(GuildMemberFlags),
    pending: Option(Bool),
    permissions: Option(permissions.Effective),
    communication_disabled_until: Option(String),
  )
}

pub type GuildMemberFlags =
  Flags(GuildMemberFlag)

pub type GuildMemberFlag {
  DidRejoin
  CompletedOnboarding
  BypassesVerification
  StartedOnboarding
  IsGuest
  StartedHomeActions
  CompletedHomeActions
  AutomodQuarantinedUsername
  DmSettingsUpsellAcknowledged
  AutomodQuarantinedGuildTag
}

fn member_flag_bit(flag: GuildMemberFlag) -> Int {
  case flag {
    DidRejoin -> 1
    CompletedOnboarding -> 2
    BypassesVerification -> 4
    StartedOnboarding -> 8
    IsGuest -> 16
    StartedHomeActions -> 32
    CompletedHomeActions -> 64
    AutomodQuarantinedUsername -> 128
    DmSettingsUpsellAcknowledged -> 512
    AutomodQuarantinedGuildTag -> 1024
  }
}

pub const no_member_flags: GuildMemberFlags = flags.none

pub fn member_flags(of chosen: List(GuildMemberFlag)) -> GuildMemberFlags {
  list.fold(chosen, no_member_flags, with_flag)
}

pub fn has_flag(bits: GuildMemberFlags, flag: GuildMemberFlag) -> Bool {
  flags.has_bit(bits, member_flag_bit(flag))
}

pub fn with_flag(
  bits: GuildMemberFlags,
  flag: GuildMemberFlag,
) -> GuildMemberFlags {
  flags.set_bit(bits, member_flag_bit(flag))
}

pub fn without_flag(
  bits: GuildMemberFlags,
  flag: GuildMemberFlag,
) -> GuildMemberFlags {
  flags.clear_bit(bits, member_flag_bit(flag))
}

pub fn display_name(member: GuildMember) -> Option(String) {
  case member.nick {
    Some(nick) -> Some(nick)
    None -> option.then(member.user, user.display_name)
  }
}

pub fn decoder() -> Decoder(GuildMember) {
  use account <- wire.opt_field("user", user.decoder())
  use nick <- wire.opt_field("nick", decode.string)
  use avatar <- wire.opt_field("avatar", decode.string)
  use banner <- wire.opt_field("banner", decode.string)
  use roles <- wire.list_field("roles", id.decoder())
  use joined_at <- wire.tri_field("joined_at", decode.string)
  use premium_since <- wire.opt_field("premium_since", decode.string)
  use deaf <- wire.opt_field("deaf", decode.bool)
  use mute <- wire.opt_field("mute", decode.bool)
  use decoded_flags <- wire.opt_field("flags", flags.decoder())
  use pending <- wire.opt_field("pending", decode.bool)
  use perms <- wire.opt_field("permissions", permissions.effective_decoder())
  use communication_disabled_until <- wire.opt_field(
    "communication_disabled_until",
    decode.string,
  )
  decode.success(GuildMember(
    user: account,
    nick:,
    avatar:,
    banner:,
    roles:,
    joined_at:,
    premium_since:,
    deaf:,
    mute:,
    flags: decoded_flags,
    pending:,
    permissions: perms,
    communication_disabled_until:,
  ))
}

pub type EditGuildMember {
  EditGuildMember(
    nick: Field(String),
    roles: Option(List(id.RoleId)),
    mute: Option(Bool),
    deaf: Option(Bool),
    channel_id: Field(id.ChannelId),
    communication_disabled_until: Field(String),
    bypasses_verification: Option(Bool),
  )
}

pub fn edit_guild_member() -> EditGuildMember {
  EditGuildMember(
    nick: Absent,
    roles: None,
    mute: None,
    deaf: None,
    channel_id: Absent,
    communication_disabled_until: Absent,
    bypasses_verification: None,
  )
}

pub fn edit_guild_member_body(payload: EditGuildMember) -> Body {
  body.json(
    wire.entries([
      #("nick", wire.put(payload.nick, json.string)),
      #("roles", wire.put_list(wire.opt(payload.roles), id.to_json)),
      #("mute", wire.put(wire.opt(payload.mute), json.bool)),
      #("deaf", wire.put(wire.opt(payload.deaf), json.bool)),
      #("channel_id", wire.put(payload.channel_id, id.to_json)),
      #(
        "communication_disabled_until",
        wire.put(payload.communication_disabled_until, json.string),
      ),
      #(
        "flags",
        wire.put(wire.opt(payload.bypasses_verification), verification_bypass),
      ),
    ]),
  )
}

pub type EditCurrentMember {
  EditCurrentMember(
    nick: Field(String),
    avatar: Field(ImageData),
    banner: Field(ImageData),
    bio: Field(String),
  )
}

pub fn edit_current_member() -> EditCurrentMember {
  EditCurrentMember(nick: Absent, avatar: Absent, banner: Absent, bio: Absent)
}

pub fn edit_current_member_body(payload: EditCurrentMember) -> Body {
  body.json(
    wire.entries([
      #("nick", wire.put(payload.nick, json.string)),
      #("avatar", wire.put(payload.avatar, image.to_json)),
      #("banner", wire.put(payload.banner, image.to_json)),
      #("bio", wire.put(payload.bio, json.string)),
    ]),
  )
}

fn verification_bypass(enabled: Bool) -> Json {
  flags.to_json(case enabled {
    True -> member_flags(of: [BypassesVerification])
    False -> no_member_flags
  })
}
