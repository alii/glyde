import gleam/dynamic.{type Dynamic}
import gleam/dynamic/decode.{type Decoder}
import gleam/list
import gleam/option.{type Option}
import gleam/result
import glyde/id.{type Id}
import glyde/internal/decode_error
import glyde/internal/host
import glyde/wire

pub type ReadyPayload {
  ReadyPayload(
    session_id: String,
    resume_host: Option(host.Host),
    user: Id(id.User),
    guild_count: Int,
  )
}

pub type ReadyRejected {
  MissingReadyFields(errors: List(decode.DecodeError))
}

pub fn describe_rejected(why: ReadyRejected) -> String {
  case why {
    MissingReadyFields(errors:) ->
      "ready needs session_id and user.id: " <> decode_error.describe(errors)
  }
}

pub fn read(data: Dynamic) -> Result(ReadyPayload, ReadyRejected) {
  decode.run(data, decoder())
  |> result.map_error(MissingReadyFields)
}

fn decoder() -> Decoder(ReadyPayload) {
  use session_id <- decode.field("session_id", decode.string)
  use resume_url <- wire.soft_field("resume_gateway_url", decode.string)
  use user <- decode.subfield(["user", "id"], id.decoder())
  use guild_count <- decode.optional_field(
    "guilds",
    0,
    wire.lenient(guild_count_decoder(), 0),
  )
  decode.success(ReadyPayload(
    session_id:,
    resume_host: option.then(resume_url, fn(u) {
      option.from_result(host.host_of(u))
    }),
    user:,
    guild_count:,
  ))
}

fn guild_count_decoder() -> Decoder(Int) {
  decode.map(decode.list(decode.dynamic), list.length)
}
