import gleam/dynamic/decode.{type Decoder}
import gleam/json.{type Json}
import gleam/list
import gleam/option.{type Option, None, Some}
import glyde/field.{type Field, Absent, Null, Present}
import glyde/flags.{type Flags}
import glyde/id
import glyde/permissions.{type Permissions}

import glyde/rest/body.{type Body}
import glyde/rest/image.{type ImageData}
import glyde/wire

pub type Role {
  Role(
    id: id.RoleId,
    name: String,
    colors: RoleColors,
    hoist: Bool,
    icon: Option(String),
    unicode_emoji: Option(String),
    position: Int,
    permissions: permissions.Permissions,
    managed: Bool,
    mentionable: Bool,
    tags: Option(RoleTags),
    flags: RoleFlags,
  )
}

pub type RoleColors {
  Solid(primary: Int)
  Gradient(primary: Int, secondary: Int)
  Holographic
}

const holographic_primary: Int = 11_127_295

const holographic_secondary: Int = 16_759_788

const holographic_tertiary: Int = 16_761_760

pub type RoleTags {
  RoleTags(
    bot_id: Option(id.UserId),
    integration_id: Option(id.IntegrationId),
    subscription_listing_id: Option(id.SubscriptionListingId),
    premium_subscriber: Bool,
    available_for_purchase: Bool,
    guild_connections: Bool,
  )
}

pub type RoleFlags =
  Flags(RoleFlag)

pub type RoleFlag {
  InPrompt
}

fn role_flag_bit(flag: RoleFlag) -> Int {
  case flag {
    InPrompt -> 1
  }
}

pub fn has_flag(bits: RoleFlags, flag: RoleFlag) -> Bool {
  flags.has_bit(bits, role_flag_bit(flag))
}

pub fn is_gradient(colors: RoleColors) -> Bool {
  case colors {
    Solid(..) -> False
    Gradient(..) | Holographic -> True
  }
}

pub fn decoder() -> Decoder(Role) {
  use id <- decode.field("id", id.decoder())
  use name <- wire.string_field("name", "")
  use deprecated_color <- wire.int_field("color", 0)
  use colors <- wire.opt_field("colors", role_colors_decoder())
  use hoist <- wire.flag_field("hoist", False)
  use icon <- wire.opt_field("icon", decode.string)
  use unicode_emoji <- wire.opt_field("unicode_emoji", decode.string)
  use position <- wire.int_field("position", 0)
  use permissions <- decode.field("permissions", permissions.decoder())
  use managed <- wire.flag_field("managed", False)
  use mentionable <- wire.flag_field("mentionable", False)
  use tags <- wire.opt_field("tags", role_tags_decoder())
  use flags <- wire.enum_field("flags", flags.from_int)
  let colors = case colors {
    Some(colors) -> colors
    None -> Solid(primary: deprecated_color)
  }
  decode.success(Role(
    id:,
    name:,
    colors:,
    hoist:,
    icon:,
    unicode_emoji:,
    position:,
    permissions:,
    managed:,
    mentionable:,
    tags:,
    flags:,
  ))
}

pub fn role_colors_decoder() -> Decoder(RoleColors) {
  use primary <- wire.int_field("primary_color", 0)
  use secondary <- wire.opt_field("secondary_color", wire.integer())
  use tertiary <- wire.opt_field("tertiary_color", wire.integer())
  decode.success(case secondary, tertiary {
    Some(secondary), Some(tertiary)
      if primary == holographic_primary
      && secondary == holographic_secondary
      && tertiary == holographic_tertiary
    -> Holographic
    Some(secondary), _ -> Gradient(primary:, secondary:)
    None, _ -> Solid(primary:)
  })
}

pub fn role_tags_decoder() -> Decoder(RoleTags) {
  use bot_id <- wire.opt_field("bot_id", id.decoder())
  use integration_id <- wire.opt_field("integration_id", id.decoder())
  use subscription_listing_id <- wire.opt_field(
    "subscription_listing_id",
    id.decoder(),
  )
  use premium_subscriber <- wire.present_field("premium_subscriber")
  use available_for_purchase <- wire.present_field("available_for_purchase")
  use guild_connections <- wire.present_field("guild_connections")
  decode.success(RoleTags(
    bot_id:,
    integration_id:,
    subscription_listing_id:,
    premium_subscriber:,
    available_for_purchase:,
    guild_connections:,
  ))
}

pub fn role_colors_to_json(colors: RoleColors) -> Json {
  let #(primary, secondary, tertiary) = case colors {
    Solid(primary:) -> #(primary, None, None)
    Gradient(primary:, secondary:) -> #(primary, Some(secondary), None)
    Holographic -> #(
      holographic_primary,
      Some(holographic_secondary),
      Some(holographic_tertiary),
    )
  }
  json.object([
    #("primary_color", json.int(primary)),
    #("secondary_color", json.nullable(secondary, json.int)),
    #("tertiary_color", json.nullable(tertiary, json.int)),
  ])
}

pub fn role_tags_to_json(tags: RoleTags) -> Json {
  wire.object([
    #("bot_id", wire.opt(tags.bot_id) |> wire.put(id.to_json)),
    #("integration_id", wire.opt(tags.integration_id) |> wire.put(id.to_json)),
    #(
      "subscription_listing_id",
      wire.opt(tags.subscription_listing_id) |> wire.put(id.to_json),
    ),
    #("premium_subscriber", wire.null_flag(tags.premium_subscriber)),
    #("available_for_purchase", wire.null_flag(tags.available_for_purchase)),
    #("guild_connections", wire.null_flag(tags.guild_connections)),
  ])
}

pub type RoleColorField {
  LegacyColor(Int)

  Colors(RoleColors)
}

pub type RoleBadge {
  RoleIcon(ImageData)

  RoleEmoji(String)
}

pub type CreateRole {
  CreateRole(
    name: Option(String),
    permissions: Option(Permissions),
    color: Option(RoleColorField),
    hoist: Option(Bool),
    badge: Option(RoleBadge),
    mentionable: Option(Bool),
  )
}

pub fn create_role() -> CreateRole {
  CreateRole(
    name: None,
    permissions: None,
    color: None,
    hoist: None,
    badge: None,
    mentionable: None,
  )
}

pub fn create_role_body(payload: CreateRole) -> Body {
  body.json(role_fields(
    name: payload.name,
    perms: payload.permissions,
    color: payload.color,
    hoist: payload.hoist,
    badge: create_badge_keys(payload.badge),
    mentionable: payload.mentionable,
  ))
}

pub type EditRole {
  EditRole(
    name: Option(String),
    permissions: Option(Permissions),
    color: Option(RoleColorField),
    hoist: Option(Bool),
    badge: Field(RoleBadge),
    mentionable: Option(Bool),
  )
}

pub fn edit_role() -> EditRole {
  EditRole(
    name: None,
    permissions: None,
    color: None,
    hoist: None,
    badge: Absent,
    mentionable: None,
  )
}

pub fn edit_role_body(payload: EditRole) -> Body {
  body.json(role_fields(
    name: payload.name,
    perms: payload.permissions,
    color: payload.color,
    hoist: payload.hoist,
    badge: edit_badge_keys(payload.badge),
    mentionable: payload.mentionable,
  ))
}

fn role_fields(
  name name: Option(String),
  perms perms: Option(Permissions),
  color color: Option(RoleColorField),
  hoist hoist: Option(Bool),
  badge badge: List(#(String, Field(Json))),
  mentionable mentionable: Option(Bool),
) -> List(#(String, Json)) {
  wire.entries(
    list.flatten([
      [
        #("name", wire.put(wire.opt(name), json.string)),
        #("permissions", wire.put(wire.opt(perms), permissions.to_json)),
      ],
      color_keys(color),
      [#("hoist", wire.put(wire.opt(hoist), json.bool))],
      badge,
      [#("mentionable", wire.put(wire.opt(mentionable), json.bool))],
    ]),
  )
}

fn color_keys(value: Option(RoleColorField)) -> List(#(String, Field(Json))) {
  case value {
    None -> []
    Some(LegacyColor(rgb)) -> [#("color", Present(json.int(rgb)))]
    Some(Colors(colors)) -> [#("colors", Present(role_colors_to_json(colors)))]
  }
}

fn create_badge_keys(value: Option(RoleBadge)) -> List(#(String, Field(Json))) {
  case value {
    None -> []
    Some(RoleIcon(icon)) -> [#("icon", Present(image.to_json(icon)))]
    Some(RoleEmoji(emoji)) -> [#("unicode_emoji", Present(json.string(emoji)))]
  }
}

fn edit_badge_keys(value: Field(RoleBadge)) -> List(#(String, Field(Json))) {
  case value {
    Absent -> []
    Null -> [#("icon", Null), #("unicode_emoji", Null)]
    Present(RoleIcon(icon)) -> [
      #("icon", Present(image.to_json(icon))),
      #("unicode_emoji", Null),
    ]
    Present(RoleEmoji(emoji)) -> [
      #("icon", Null),
      #("unicode_emoji", Present(json.string(emoji))),
    ]
  }
}
