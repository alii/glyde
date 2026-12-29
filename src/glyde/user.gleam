import gleam/dynamic/decode.{type Decoder}
import gleam/json.{type Json}
import gleam/option.{type Option, None, Some}
import glyde/api
import glyde/flags.{type Flags}
import glyde/id
import glyde/rest.{type Call}
import glyde/rest/seg
import glyde/wire

pub type User {
  User(
    id: id.UserId,
    username: String,
    discriminator: String,
    global_name: Option(String),
    avatar: Option(String),
    bot: Bool,
    system: Bool,
    banner: Option(String),
    accent_color: Option(Int),
    public_flags: Option(UserFlags),
    avatar_decoration: Option(AvatarDecoration),
  )
}

pub type AvatarDecoration {
  AvatarDecoration(asset: String, sku_id: id.SkuId)
}

pub type CurrentUser {
  CurrentUser(
    user: User,
    locale: Option(String),
    flags: Option(UserFlags),
    premium_type: Option(Result(PremiumType, Int)),
    mfa_enabled: Bool,
    verified: Option(Bool),
    email: Option(String),
  )
}

pub type UserFlags =
  Flags(UserFlag)

pub type UserFlag {
  Staff
  Partner
  Hypesquad
  BugHunterLevel1
  HypesquadOnlineHouse1
  HypesquadOnlineHouse2
  HypesquadOnlineHouse3
  PremiumEarlySupporter
  TeamPseudoUser
  BugHunterLevel2
  VerifiedBot
  VerifiedDeveloper
  CertifiedModerator
  BotHttpInteractions
  ActiveDeveloper
}

fn user_flag_bit(flag: UserFlag) -> Int {
  case flag {
    Staff -> 1
    Partner -> 2
    Hypesquad -> 4
    BugHunterLevel1 -> 8
    HypesquadOnlineHouse1 -> 64
    HypesquadOnlineHouse2 -> 128
    HypesquadOnlineHouse3 -> 256
    PremiumEarlySupporter -> 512
    TeamPseudoUser -> 1024
    BugHunterLevel2 -> 16_384
    VerifiedBot -> 65_536
    VerifiedDeveloper -> 131_072
    CertifiedModerator -> 262_144
    BotHttpInteractions -> 524_288
    ActiveDeveloper -> 4_194_304
  }
}

pub fn has_flag(bits: UserFlags, flag: UserFlag) -> Bool {
  flags.has_bit(bits, user_flag_bit(flag))
}

pub type PremiumType {
  NoPremium
  NitroClassic
  Nitro
  NitroBasic
}

pub fn premium_type_from_int(value: Int) -> Result(PremiumType, Int) {
  case value {
    0 -> Ok(NoPremium)
    1 -> Ok(NitroClassic)
    2 -> Ok(Nitro)
    3 -> Ok(NitroBasic)
    unknown -> Error(unknown)
  }
}

pub fn premium_type_to_int(value: PremiumType) -> Int {
  case value {
    NoPremium -> 0
    NitroClassic -> 1
    Nitro -> 2
    NitroBasic -> 3
  }
}

pub fn premium_type_to_json(value: PremiumType) -> Json {
  json.int(premium_type_to_int(value))
}

pub fn display_name(account: User) -> Option(String) {
  case account.global_name {
    Some(name) -> Some(name)
    None ->
      case account.username {
        "" -> None
        name -> Some(name)
      }
  }
}

pub fn decoder() -> Decoder(User) {
  use id <- decode.field("id", id.decoder())
  use username <- wire.string_field("username", "")
  use discriminator <- wire.string_field("discriminator", "0")
  use global_name <- wire.opt_field("global_name", decode.string)
  use avatar <- wire.opt_field("avatar", decode.string)
  use bot <- wire.flag_field("bot", False)
  use system <- wire.flag_field("system", False)
  use banner <- wire.opt_field("banner", decode.string)
  use accent_color <- wire.opt_field("accent_color", wire.integer())
  use public_flags <- wire.opt_field("public_flags", flags.decoder())
  use avatar_decoration <- wire.soft_field(
    "avatar_decoration_data",
    avatar_decoration_decoder(),
  )
  decode.success(User(
    id:,
    username:,
    discriminator:,
    global_name:,
    avatar:,
    bot:,
    system:,
    banner:,
    accent_color:,
    public_flags:,
    avatar_decoration:,
  ))
}

pub fn avatar_decoration_decoder() -> Decoder(AvatarDecoration) {
  use asset <- decode.field("asset", decode.string)
  use sku_id <- decode.field("sku_id", id.decoder())
  decode.success(AvatarDecoration(asset:, sku_id:))
}

pub fn current_user_decoder() -> Decoder(CurrentUser) {
  use user <- decode.then(decoder())
  use locale <- wire.opt_field("locale", decode.string)
  use user_flags <- wire.opt_field("flags", flags.decoder())
  use premium_type <- wire.known_field("premium_type", premium_type_from_int)
  use mfa_enabled <- wire.flag_field("mfa_enabled", False)
  use verified <- wire.opt_field("verified", decode.bool)
  use email <- wire.opt_field("email", decode.string)
  decode.success(CurrentUser(
    user:,
    locale:,
    flags: user_flags,
    premium_type:,
    mfa_enabled:,
    verified:,
    email:,
  ))
}

pub fn me(api: api.Api) -> Result(CurrentUser, api.CallFailure) {
  api.execute(api, me_call())
}

pub fn me_call() -> Call(CurrentUser) {
  rest.get(
    [seg.lit("users"), seg.lit("@me")],
    rest.Decoded(current_user_decoder()),
  )
}

pub fn get(api: api.Api, user: id.UserId) -> Result(User, api.CallFailure) {
  api.execute(api, get_call(user))
}

pub fn get_call(user: id.UserId) -> Call(User) {
  rest.get([seg.lit("users"), seg.id(user)], rest.Decoded(decoder()))
}
