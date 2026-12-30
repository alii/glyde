import gleam/dynamic/decode.{type Decoder}
import gleam/option.{type Option}
import glyde/flags.{type Flags}
import glyde/gateway/identify.{type Sharding}
import glyde/id
import glyde/user.{type CurrentUser}
import glyde/wire

pub type PartialApplication {
  PartialApplication(id: id.ApplicationId, flags: ApplicationFlags)
}

pub type ApplicationFlags =
  Flags(ApplicationFlag)

pub type ApplicationFlag {
  AutoModerationRuleCreateBadge
  GatewayPresence
  GatewayPresenceLimited
  GatewayGuildMembers
  GatewayGuildMembersLimited
  VerificationPendingGuildLimit
  Embedded
  GatewayMessageContent
  GatewayMessageContentLimited
  ApplicationCommandBadge
}

fn application_flag_bit(flag: ApplicationFlag) -> Int {
  case flag {
    AutoModerationRuleCreateBadge -> 64
    GatewayPresence -> 4096
    GatewayPresenceLimited -> 8192
    GatewayGuildMembers -> 16_384
    GatewayGuildMembersLimited -> 32_768
    VerificationPendingGuildLimit -> 65_536
    Embedded -> 131_072
    GatewayMessageContent -> 262_144
    GatewayMessageContentLimited -> 524_288
    ApplicationCommandBadge -> 8_388_608
  }
}

pub fn has_flag(bits: ApplicationFlags, flag: ApplicationFlag) -> Bool {
  flags.has_bit(bits, application_flag_bit(flag))
}

pub type Ready {
  Ready(
    version: Int,
    me: CurrentUser,
    guilds: List(id.GuildId),
    session_id: String,
    resume_gateway_url: String,
    shard: Option(Sharding),
    application: Option(PartialApplication),
  )
}

pub fn decoder() -> Decoder(Ready) {
  use version <- wire.int_field("v", 0)
  use account <- decode.field("user", user.current_user_decoder())
  use guilds <- wire.list_field("guilds", guild_stub_decoder())
  use session_id <- decode.field("session_id", decode.string)
  use resume_gateway_url <- decode.field("resume_gateway_url", decode.string)
  use shard <- wire.opt_field("shard", shard_decoder())
  use application <- wire.opt_field(
    "application",
    partial_application_decoder(),
  )
  decode.success(Ready(
    version:,
    me: account,
    guilds:,
    session_id:,
    resume_gateway_url:,
    shard:,
    application:,
  ))
}

fn guild_stub_decoder() -> Decoder(id.GuildId) {
  decode.field("id", id.decoder(), decode.success)
}

pub fn partial_application_decoder() -> Decoder(PartialApplication) {
  use application_id <- decode.field("id", id.decoder())
  use flags <- decode.field("flags", flags.decoder())
  decode.success(PartialApplication(id: application_id, flags:))
}

fn shard_decoder() -> Decoder(Sharding) {
  use values <- decode.then(decode.list(wire.integer()))
  let wrong = decode.failure(identify.unsharded(), "[index, count]")
  case values {
    [index, count] ->
      case identify.sharding(index:, count:) {
        Ok(sharding) -> decode.success(sharding)
        Error(identify.EmptyFleet(..)) | Error(identify.IndexOutOfRange(..)) ->
          wrong
      }
    _ -> wrong
  }
}
