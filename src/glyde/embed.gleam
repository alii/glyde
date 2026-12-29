import gleam/dynamic/decode.{type Decoder}
import gleam/json.{type Json}
import gleam/list
import gleam/option.{type Option, None, Some}
import glyde/attachment.{type Dimensions, type Placeholder}
import glyde/field.{Present}
import glyde/flags.{type Flags}
import glyde/internal/utf16
import glyde/wire

pub type Embed {
  Embed(
    title: Option(String),
    type_: Option(Result(EmbedType, String)),
    description: Option(String),
    url: Option(String),
    timestamp: Option(String),
    color: Option(Int),
    footer: Option(EmbedFooter),
    image: Option(EmbedMedia),
    thumbnail: Option(EmbedMedia),
    video: Option(EmbedMedia),
    audio: Option(EmbedMedia),
    provider: Option(EmbedProvider),
    author: Option(EmbedAuthor),
    fields: List(EmbedField),
    flags: EmbedFlags,
  )
}

pub type EmbedType {
  Rich
  Image
  Video
  Audio
  Gifv
  Article
  Link
  PollResult
  AutoModerationMessage
  ComponentEmbed
}

pub fn embed_type_from_string(value: String) -> Result(EmbedType, String) {
  case value {
    "rich" -> Ok(Rich)
    "image" -> Ok(Image)
    "video" -> Ok(Video)
    "audio" -> Ok(Audio)
    "gifv" -> Ok(Gifv)
    "article" -> Ok(Article)
    "link" -> Ok(Link)
    "poll_result" -> Ok(PollResult)
    "auto_moderation_message" -> Ok(AutoModerationMessage)
    "components" -> Ok(ComponentEmbed)
    unknown -> Error(unknown)
  }
}

pub fn embed_type_to_string(value: EmbedType) -> String {
  case value {
    Rich -> "rich"
    Image -> "image"
    Video -> "video"
    Audio -> "audio"
    Gifv -> "gifv"
    Article -> "article"
    Link -> "link"
    PollResult -> "poll_result"
    AutoModerationMessage -> "auto_moderation_message"
    ComponentEmbed -> "components"
  }
}

pub fn embed_type_decoder() -> Decoder(Result(EmbedType, String)) {
  decode.string |> decode.map(embed_type_from_string)
}

pub type EmbedFlags =
  Flags(EmbedFlag)

pub type EmbedFlag {
  IsContentInventoryEntry
  ContainsExplicitContent
  ContainsGoreContent
  ContainsSelfHarmContent
}

fn embed_flag_bit(flag: EmbedFlag) -> Int {
  case flag {
    IsContentInventoryEntry -> 32
    ContainsExplicitContent -> 16
    ContainsGoreContent -> 64
    ContainsSelfHarmContent -> 128
  }
}

pub fn has_flag(bits: EmbedFlags, flag: EmbedFlag) -> Bool {
  flags.has_bit(bits, embed_flag_bit(flag))
}

pub type EmbedFooter {
  EmbedFooter(
    text: String,
    icon_url: Option(String),
    proxy_icon_url: Option(String),
  )
}

pub type EmbedMedia {
  EmbedMedia(
    url: Option(String),
    proxy_url: Option(String),
    dimensions: Option(Dimensions),
    content_type: Option(String),
    placeholder: Option(Placeholder),
    description: Option(String),
    flags: EmbedMediaFlags,
  )
}

pub type EmbedMediaFlags =
  Flags(EmbedMediaFlag)

pub type EmbedMediaFlag {
  IsAnimated
}

fn media_flag_bit(flag: EmbedMediaFlag) -> Int {
  case flag {
    IsAnimated -> 32
  }
}

pub fn has_media_flag(bits: EmbedMediaFlags, flag: EmbedMediaFlag) -> Bool {
  flags.has_bit(bits, media_flag_bit(flag))
}

pub type EmbedProvider {
  EmbedProvider(name: Option(String), url: Option(String))
}

pub type EmbedAuthor {
  EmbedAuthor(
    name: String,
    url: Option(String),
    icon_url: Option(String),
    proxy_icon_url: Option(String),
  )
}

pub type EmbedField {
  EmbedField(name: String, value: String, inline: Bool)
}

pub fn new() -> Embed {
  Embed(
    title: None,
    type_: None,
    description: None,
    url: None,
    timestamp: None,
    color: None,
    footer: None,
    image: None,
    thumbnail: None,
    video: None,
    audio: None,
    provider: None,
    author: None,
    fields: [],
    flags: flags.none,
  )
}

pub fn title(embed: Embed, title: String) -> Embed {
  Embed(..embed, title: Some(title))
}

pub fn description(embed: Embed, description: String) -> Embed {
  Embed(..embed, description: Some(description))
}

pub fn url(embed: Embed, url: String) -> Embed {
  Embed(..embed, url: Some(url))
}

pub fn timestamp(embed: Embed, iso8601: String) -> Embed {
  Embed(..embed, timestamp: Some(iso8601))
}

pub fn color(embed: Embed, rgb: Int) -> Embed {
  Embed(..embed, color: Some(rgb))
}

pub fn image(embed: Embed, url: String) -> Embed {
  Embed(..embed, image: Some(media_url(url)))
}

pub fn thumbnail(embed: Embed, url: String) -> Embed {
  Embed(..embed, thumbnail: Some(media_url(url)))
}

fn media_url(url: String) -> EmbedMedia {
  EmbedMedia(
    url: Some(url),
    proxy_url: None,
    dimensions: None,
    content_type: None,
    placeholder: None,
    description: None,
    flags: flags.none,
  )
}

pub fn author(embed: Embed, name: String) -> Embed {
  Embed(
    ..embed,
    author: Some(EmbedAuthor(
      name:,
      url: None,
      icon_url: None,
      proxy_icon_url: None,
    )),
  )
}

pub fn footer(embed: Embed, text: String) -> Embed {
  Embed(
    ..embed,
    footer: Some(EmbedFooter(text:, icon_url: None, proxy_icon_url: None)),
  )
}

pub fn field(
  embed: Embed,
  name: String,
  value: String,
  inline inline: Bool,
) -> Embed {
  Embed(
    ..embed,
    fields: list.append(embed.fields, [EmbedField(name:, value:, inline:)]),
  )
}

pub const total_character_limit: Int = 6000

pub fn character_count(embeds: List(Embed)) -> Int {
  list.fold(embeds, 0, fn(total, embed) { total + counted(embed) })
}

fn counted(embed: Embed) -> Int {
  let counted_option = fn(value: Option(String)) {
    case value {
      Some(v) -> utf16.length(v)
      None -> 0
    }
  }

  counted_option(embed.title)
  + counted_option(embed.description)
  + case embed.footer {
    Some(EmbedFooter(text:, ..)) -> utf16.length(text)
    None -> 0
  }
  + case embed.author {
    Some(EmbedAuthor(name:, ..)) -> utf16.length(name)
    None -> 0
  }
  + list.fold(embed.fields, 0, fn(total, f) {
    total + utf16.length(f.name) + utf16.length(f.value)
  })
}

pub fn to_json(embed: Embed) -> Json {
  wire.object([
    #("title", wire.put(wire.opt(embed.title), json.string)),
    #("description", wire.put(wire.opt(embed.description), json.string)),
    #("url", wire.put(wire.opt(embed.url), json.string)),
    #("timestamp", wire.put(wire.opt(embed.timestamp), json.string)),
    #("color", wire.put(wire.opt(embed.color), json.int)),
    #("footer", wire.put(wire.opt(embed.footer), footer_to_json)),
    #("image", wire.put(wire.opt(embed.image), media_to_json)),
    #("thumbnail", wire.put(wire.opt(embed.thumbnail), media_to_json)),
    #("author", wire.put(wire.opt(embed.author), author_to_json)),
    #("fields", wire.put_list(wire.opt_list(embed.fields), field_to_json)),
  ])
}

fn media_to_json(media: EmbedMedia) -> Json {
  wire.object([#("url", wire.put(wire.opt(media.url), json.string))])
}

fn footer_to_json(footer: EmbedFooter) -> Json {
  wire.object([
    #("text", Present(json.string(footer.text))),
    #("icon_url", wire.put(wire.opt(footer.icon_url), json.string)),
  ])
}

fn author_to_json(author: EmbedAuthor) -> Json {
  wire.object([
    #("name", Present(json.string(author.name))),
    #("url", wire.put(wire.opt(author.url), json.string)),
    #("icon_url", wire.put(wire.opt(author.icon_url), json.string)),
  ])
}

fn field_to_json(field: EmbedField) -> Json {
  json.object([
    #("name", json.string(field.name)),
    #("value", json.string(field.value)),
    #("inline", json.bool(field.inline)),
  ])
}

pub fn decoder() -> Decoder(Embed) {
  use title <- wire.opt_field("title", decode.string)
  use type_ <- wire.opt_field("type", embed_type_decoder())
  use description <- wire.opt_field("description", decode.string)
  use url <- wire.opt_field("url", decode.string)
  use timestamp <- wire.opt_field("timestamp", decode.string)
  use color <- wire.opt_field("color", wire.integer())
  use footer <- wire.opt_field("footer", footer_decoder())
  use image <- wire.opt_field("image", media_decoder())
  use thumbnail <- wire.opt_field("thumbnail", media_decoder())
  use video <- wire.opt_field("video", media_decoder())
  use audio <- wire.opt_field("audio", media_decoder())
  use provider <- wire.opt_field("provider", provider_decoder())
  use author <- wire.opt_field("author", author_decoder())
  use fields <- wire.list_field("fields", field_decoder())
  use flags <- wire.enum_field("flags", flags.from_int)
  decode.success(Embed(
    title:,
    type_:,
    description:,
    url:,
    timestamp:,
    color:,
    footer:,
    image:,
    thumbnail:,
    video:,
    audio:,
    provider:,
    author:,
    fields:,
    flags:,
  ))
}

pub fn footer_decoder() -> Decoder(EmbedFooter) {
  use text <- wire.string_field("text", "")
  use icon_url <- wire.opt_field("icon_url", decode.string)
  use proxy_icon_url <- wire.opt_field("proxy_icon_url", decode.string)
  decode.success(EmbedFooter(text:, icon_url:, proxy_icon_url:))
}

pub fn media_decoder() -> Decoder(EmbedMedia) {
  use url <- wire.opt_field("url", decode.string)
  use proxy_url <- wire.opt_field("proxy_url", decode.string)
  use dimensions <- attachment.dimensions_field
  use content_type <- wire.opt_field("content_type", decode.string)
  use placeholder <- attachment.placeholder_field
  use description <- wire.opt_field("description", decode.string)
  use flags <- wire.enum_field("flags", flags.from_int)
  decode.success(EmbedMedia(
    url:,
    proxy_url:,
    dimensions:,
    content_type:,
    placeholder:,
    description:,
    flags:,
  ))
}

pub fn provider_decoder() -> Decoder(EmbedProvider) {
  use name <- wire.opt_field("name", decode.string)
  use url <- wire.opt_field("url", decode.string)
  decode.success(EmbedProvider(name:, url:))
}

pub fn author_decoder() -> Decoder(EmbedAuthor) {
  use name <- wire.string_field("name", "")
  use url <- wire.opt_field("url", decode.string)
  use icon_url <- wire.opt_field("icon_url", decode.string)
  use proxy_icon_url <- wire.opt_field("proxy_icon_url", decode.string)
  decode.success(EmbedAuthor(name:, url:, icon_url:, proxy_icon_url:))
}

pub fn field_decoder() -> Decoder(EmbedField) {
  use name <- wire.string_field("name", "")
  use value <- wire.string_field("value", "")
  use inline <- wire.flag_field("inline", False)
  decode.success(EmbedField(name:, value:, inline:))
}
