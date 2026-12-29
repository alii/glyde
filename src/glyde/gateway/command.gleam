import gleam/json.{type Json}
import gleam/list
import gleam/option.{type Option}
import gleam/string
import glyde/field.{Present}
import glyde/gateway/frame
import glyde/gateway/presence.{type Presence}
import glyde/id.{type Id}
import glyde/wire

pub type Command {
  UpdatePresence(presence: Presence)

  UpdateVoiceState(
    guild: Id(id.Guild),
    channel: Option(Id(id.Channel)),
    self_mute: Bool,
    self_deaf: Bool,
  )

  RequestGuildMembers(
    guild: Id(id.Guild),
    nonce: Option(Nonce),
    select: MemberSelector,
  )
}

pub type MemberSelector {
  All

  ByPrefix(prefix: String, limit: Limit)

  ByIds(users: UserIds)
}

const max_user_ids: Int = 100

const max_nonce_bytes: Int = 32

const min_limit: Int = 1

const max_limit: Int = 100

pub type NonceError {
  NonceTooLong(bytes: Int)
}

pub type UserIdsError {
  TooManyUsers(count: Int)
}

pub type LimitError {
  LimitTooSmall(value: Int)
  LimitTooLarge(value: Int)
}

pub opaque type Nonce {
  Nonce(String)
}

pub opaque type UserIds {
  UserIds(List(Id(id.User)))
}

pub opaque type Limit {
  Limit(Int)
}

pub fn nonce(text: String) -> Result(Nonce, NonceError) {
  let bytes = string.code_unit_size(text)
  case bytes > max_nonce_bytes {
    True -> Error(NonceTooLong(bytes:))
    False -> Ok(Nonce(text))
  }
}

pub fn nonce_to_string(nonce: Nonce) -> String {
  let Nonce(text) = nonce
  text
}

pub fn user_ids(users: List(Id(id.User))) -> Result(UserIds, UserIdsError) {
  let count = list.length(users)
  case count > max_user_ids {
    True -> Error(TooManyUsers(count:))
    False -> Ok(UserIds(users))
  }
}

pub fn limit(value: Int) -> Result(Limit, LimitError) {
  case value < min_limit, value > max_limit {
    True, _ -> Error(LimitTooSmall(value:))
    False, True -> Error(LimitTooLarge(value:))
    False, False -> Ok(Limit(value))
  }
}

pub fn encode(command: Command) -> frame.Outbound {
  case command {
    UpdatePresence(presence: shown) ->
      frame.outbound(frame.SendPresenceUpdate, presence.to_json(shown))

    UpdateVoiceState(guild:, channel:, self_mute:, self_deaf:) ->
      frame.outbound(
        frame.SendVoiceStateUpdate,
        json.object([
          #("guild_id", id.to_json(guild)),
          #("channel_id", json.nullable(channel, id.to_json)),
          #("self_mute", json.bool(self_mute)),
          #("self_deaf", json.bool(self_deaf)),
        ]),
      )

    RequestGuildMembers(guild:, nonce:, select:) ->
      frame.outbound(
        frame.SendRequestGuildMembers,
        request_to_json(guild, nonce, select),
      )
  }
}

fn request_to_json(
  guild: Id(id.Guild),
  nonce: Option(Nonce),
  select: MemberSelector,
) -> Json {
  let by = case select {
    All -> [
      #("query", Present(json.string(""))),
      #("limit", Present(json.int(0))),
    ]

    ByPrefix(prefix:, limit: Limit(limit)) -> [
      #("query", Present(json.string(prefix))),
      #("limit", Present(json.int(limit))),
    ]

    ByIds(users: UserIds(users)) -> [
      #("user_ids", Present(json.array(users, id.to_json))),
      #("limit", Present(json.int(0))),
    ]
  }
  wire.object(
    list.flatten([
      [#("guild_id", Present(id.to_json(guild)))],
      by,
      [
        #(
          "nonce",
          wire.put(wire.opt(nonce), fn(n) { json.string(nonce_to_string(n)) }),
        ),
      ],
    ]),
  )
}
