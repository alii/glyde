import gleam/dynamic/decode.{type Decoder}
import gleam/json.{type Json}
import gleam/option.{type Option, None, Some}
import glyde/field.{Null, Present}
import glyde/id
import glyde/user
import glyde/wire

pub type Emoji {
  Unicode(name: String)

  Custom(id: id.EmojiId, name: Option(String), animated: Bool)
}

pub type GuildEmoji {
  GuildEmoji(
    id: id.EmojiId,
    name: String,
    animated: Bool,
    roles: List(id.RoleId),
    uploader: Option(user.User),
    require_colons: Bool,
    managed: Bool,
    available: Bool,
  )
}

pub fn unicode(name: String) -> Emoji {
  Unicode(name:)
}

pub fn custom(id: id.EmojiId, name: String) -> Emoji {
  Custom(id:, name: Some(name), animated: False)
}

pub fn animated_custom(id: id.EmojiId, name: String) -> Emoji {
  Custom(id:, name: Some(name), animated: True)
}

pub fn decoder() -> Decoder(Emoji) {
  use emoji_id <- wire.opt_field("id", id.decoder())
  use name <- wire.opt_field("name", decode.string)
  use animated <- wire.flag_field("animated", False)
  decode.success(case emoji_id, name {
    Some(emoji_id), name -> Custom(id: emoji_id, name:, animated:)
    None, Some(name) -> Unicode(name:)
    None, None -> Unicode(name: "")
  })
}

pub fn guild_emoji_decoder() -> Decoder(GuildEmoji) {
  use id <- decode.field("id", id.decoder())
  use name <- decode.field("name", decode.string)
  use animated <- wire.flag_field("animated", False)
  use roles <- wire.list_field("roles", id.decoder())
  use uploader <- wire.opt_field("user", user.decoder())
  use require_colons <- wire.flag_field("require_colons", False)
  use managed <- wire.flag_field("managed", False)
  use available <- wire.flag_field("available", True)
  decode.success(GuildEmoji(
    id:,
    name:,
    animated:,
    roles:,
    uploader:,
    require_colons:,
    managed:,
    available:,
  ))
}

pub fn as_partial(full: GuildEmoji) -> Emoji {
  Custom(id: full.id, name: Some(full.name), animated: full.animated)
}

pub fn to_json(emoji: Emoji) -> Json {
  let #(emoji_id, name, animated) = case emoji {
    Unicode(name:) -> #(Null, Present(json.string(name)), False)
    Custom(id: emoji_id, name:, animated:) -> #(
      Present(id.to_json(emoji_id)),
      wire.opt(name) |> wire.put(json.string),
      animated,
    )
  }
  wire.object([
    #("id", emoji_id),
    #("name", name),
    #("animated", wire.flag(animated)),
  ])
}
