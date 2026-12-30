import gleam/dynamic/decode.{type Decoder}
import gleam/json.{type Json}
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import glyde/attachment.{type Dimensions}
import glyde/channel
import glyde/emoji
import glyde/field.{type Field, Present}
import glyde/id
import glyde/unreadable.{type Readable}
import glyde/wire

pub type Component {
  ActionRow(id: Option(Int), components: List(Readable(RowChild)))

  Section(
    id: Option(Int),
    texts: List(Readable(SectionText)),
    accessory: Readable(Accessory),
  )

  TextDisplay(id: Option(Int), content: String)

  MediaGallery(id: Option(Int), items: List(GalleryItem))

  File(
    id: Option(Int),
    file: Media,
    spoiler: Bool,
    name: Option(String),
    size: Option(Int),
  )

  Separator(id: Option(Int), divider: Bool, spacing: Result(Spacing, Int))

  Container(
    id: Option(Int),
    components: List(Readable(Component)),
    accent_color: Option(Int),
    spoiler: Bool,
  )

  Collapsible(id: Option(Int), items: List(CollapsibleItem))
}

pub type SectionText {
  SectionText(id: Option(Int), content: String)
}

pub type Accessory {
  Thumbnail(
    id: Option(Int),
    media: Media,
    description: Option(String),
    spoiler: Bool,
    size: Result(ThumbnailSize, Int),
  )
  Control(RowChild)
}

pub type ThumbnailSize {
  LargeResponsive
  Large
  MediumResponsive
  Medium
  Small
}

pub type Media {
  Media(
    url: String,
    proxy_url: Option(String),
    dimensions: Option(Dimensions),
    content_type: Option(String),
    attachment_id: Option(id.AttachmentId),
  )
}

pub type GalleryItem {
  GalleryItem(media: Media, description: Option(String), spoiler: Bool)
}

pub type Spacing {
  SmallSpacing
  LargeSpacing
}

pub type CollapsibleItem {
  CollapsibleItem(
    label: String,
    description: Option(String),
    expanded: Bool,
    components: List(Readable(Component)),
  )
}

pub type RowChild {
  Button(id: Option(Int), kind: ButtonKind, disabled: Bool)

  SelectMenu(
    id: Option(Int),
    custom_id: String,
    kind: SelectKind,
    placeholder: Option(String),
    min_values: Option(Int),
    max_values: Option(Int),
    disabled: Bool,
  )

  OverflowMenu(id: Option(Int), groups: List(MenuGroup))
}

pub type MenuGroup {
  MenuGroup(label: Option(String), items: List(Readable(MenuItem)))
}

pub type MenuItem {
  MenuItem(
    id: Option(Int),
    kind: MenuItemKind,
    label: String,
    description: Option(String),
    emoji: Option(emoji.Emoji),
    disabled: Bool,
  )
}

pub type MenuItemKind {
  MenuAction(custom_id: String)
  MenuDanger(custom_id: String)
  MenuLink(url: String)
}

pub type ComponentType {
  ActionRowType
  ButtonType
  StringSelectType
  TextInputType
  UserSelectType
  RoleSelectType
  MentionableSelectType
  ChannelSelectType
  SectionType
  TextDisplayType
  ThumbnailType
  MediaGalleryType
  FileType
  SeparatorType
  ContainerType
  LabelType
  FileUploadType
  RadioGroupType
  CheckboxGroupType
  CheckboxType
  CollapsibleType
  OverflowMenuType
  MenuActionItemType
  ColorPickerType
}

pub type ButtonKind {
  ActionButton(custom_id: String, style: ButtonStyle, label: ButtonLabel)
  LinkButton(url: String, label: ButtonLabel)
  PremiumButton(sku_id: id.SkuId)
}

pub type ButtonLabel {
  Text(String)
  Icon(emoji.Emoji)
  TextAndIcon(String, emoji.Emoji)
}

pub type ButtonStyle {
  PrimaryButton
  SecondaryButton
  SuccessButton
  DangerButton
}

pub type SelectKind {
  StringSelect(options: List(SelectOption))
  UserSelect(default_users: List(id.UserId))
  RoleSelect(default_roles: List(id.RoleId))
  MentionableSelect(default_values: List(MentionableDefault))
  ChannelSelect(
    channel_types: List(Result(channel.ChannelType, Int)),
    default_channels: List(id.ChannelId),
  )
}

pub type MentionableDefault {
  MentionUser(id.UserId)
  MentionRole(id.RoleId)
}

pub type SelectOption {
  SelectOption(
    label: String,
    value: String,
    description: Option(String),
    emoji: Option(emoji.Emoji),
    default: Bool,
  )
}

type DefaultValue {
  DefaultUser(id: id.UserId)
  DefaultRole(id: id.RoleId)
  DefaultChannel(id: id.ChannelId)
}

pub fn button(custom_id custom_id: String, label label: String) -> RowChild {
  Button(
    id: None,
    kind: ActionButton(custom_id:, style: PrimaryButton, label: Text(label)),
    disabled: False,
  )
}

pub fn link_button(url url: String, label label: String) -> RowChild {
  Button(id: None, kind: LinkButton(url:, label: Text(label)), disabled: False)
}

pub fn premium_button(sku_id: id.SkuId) -> RowChild {
  Button(id: None, kind: PremiumButton(sku_id:), disabled: False)
}

pub fn select(custom_id custom_id: String, kind kind: SelectKind) -> RowChild {
  SelectMenu(
    id: None,
    custom_id:,
    kind:,
    placeholder: None,
    min_values: None,
    max_values: None,
    disabled: False,
  )
}

pub fn option(label label: String, value value: String) -> SelectOption {
  SelectOption(label:, value:, description: None, emoji: None, default: False)
}

pub fn text(content: String) -> Component {
  TextDisplay(id: None, content:)
}

pub fn section(
  texts: List(String),
  accessory accessory: Accessory,
) -> Component {
  Section(
    id: None,
    texts: list.map(texts, fn(content) { Ok(SectionText(id: None, content:)) }),
    accessory: Ok(accessory),
  )
}

pub fn thumbnail(url: String) -> Accessory {
  Thumbnail(
    id: None,
    media: media(url),
    description: None,
    spoiler: False,
    size: Ok(LargeResponsive),
  )
}

pub fn gallery(urls: List(String)) -> Component {
  MediaGallery(
    id: None,
    items: list.map(urls, fn(url) {
      GalleryItem(media: media(url), description: None, spoiler: False)
    }),
  )
}

pub fn file(filename: String) -> Component {
  File(
    id: None,
    file: media("attachment://" <> filename),
    spoiler: False,
    name: None,
    size: None,
  )
}

pub fn separator() -> Component {
  Separator(id: None, divider: True, spacing: Ok(SmallSpacing))
}

pub fn container(components: List(Component)) -> Component {
  Container(
    id: None,
    components: list.map(components, Ok),
    accent_color: None,
    spoiler: False,
  )
}

pub fn accent_color(component: Component, rgb: Int) -> Component {
  case component {
    Container(..) -> Container(..component, accent_color: Some(rgb))
    ActionRow(..)
    | Section(..)
    | TextDisplay(..)
    | MediaGallery(..)
    | File(..)
    | Separator(..)
    | Collapsible(..) -> component
  }
}

pub fn collapsible(items: List(CollapsibleItem)) -> Component {
  Collapsible(id: None, items:)
}

pub fn collapsible_item(
  label label: String,
  components components: List(Component),
) -> CollapsibleItem {
  CollapsibleItem(
    label:,
    description: None,
    expanded: False,
    components: list.map(components, Ok),
  )
}

pub fn media(url: String) -> Media {
  Media(
    url:,
    proxy_url: None,
    dimensions: None,
    content_type: None,
    attachment_id: None,
  )
}

pub fn overflow_menu(items: List(MenuItem)) -> RowChild {
  OverflowMenu(id: None, groups: [
    MenuGroup(label: None, items: list.map(items, Ok)),
  ])
}

pub fn menu_item(label label: String, kind kind: MenuItemKind) -> MenuItem {
  MenuItem(
    id: None,
    kind:,
    label:,
    description: None,
    emoji: None,
    disabled: False,
  )
}

pub fn rows(children: List(RowChild)) -> List(Component) {
  let #(packed, pending) = pack(children, [], [])
  list.reverse(flush(pending, packed))
}

fn pack(
  remaining: List(RowChild),
  pending_reversed: List(RowChild),
  done_reversed: List(Component),
) -> #(List(Component), List(RowChild)) {
  case remaining {
    [] -> #(done_reversed, pending_reversed)

    [child, ..rest] ->
      case child {
        Button(..) | OverflowMenu(..) -> {
          let pending_reversed = [child, ..pending_reversed]
          case list.length(pending_reversed) {
            5 -> pack(rest, [], [row(pending_reversed), ..done_reversed])
            _ -> pack(rest, pending_reversed, done_reversed)
          }
        }

        SelectMenu(..) ->
          pack(rest, [], [
            row([child]),
            ..flush(pending_reversed, done_reversed)
          ])
      }
  }
}

fn flush(
  pending_reversed: List(RowChild),
  done_reversed: List(Component),
) -> List(Component) {
  case pending_reversed {
    [] -> done_reversed
    _ -> [row(pending_reversed), ..done_reversed]
  }
}

fn row(reversed: List(RowChild)) -> Component {
  ActionRow(id: None, components: list.reverse(list.map(reversed, Ok)))
}

pub fn component_type_from_int(value: Int) -> Result(ComponentType, Int) {
  case value {
    1 -> Ok(ActionRowType)
    2 -> Ok(ButtonType)
    3 -> Ok(StringSelectType)
    4 -> Ok(TextInputType)
    5 -> Ok(UserSelectType)
    6 -> Ok(RoleSelectType)
    7 -> Ok(MentionableSelectType)
    8 -> Ok(ChannelSelectType)
    9 -> Ok(SectionType)
    10 -> Ok(TextDisplayType)
    11 -> Ok(ThumbnailType)
    12 -> Ok(MediaGalleryType)
    13 -> Ok(FileType)
    14 -> Ok(SeparatorType)
    17 -> Ok(ContainerType)
    18 -> Ok(LabelType)
    19 -> Ok(FileUploadType)
    21 -> Ok(RadioGroupType)
    22 -> Ok(CheckboxGroupType)
    23 -> Ok(CheckboxType)
    24 -> Ok(CollapsibleType)
    25 -> Ok(OverflowMenuType)
    26 -> Ok(MenuActionItemType)
    28 -> Ok(ColorPickerType)
    unknown -> Error(unknown)
  }
}

pub fn component_type_to_int(value: ComponentType) -> Int {
  case value {
    ActionRowType -> 1
    ButtonType -> 2
    StringSelectType -> 3
    TextInputType -> 4
    UserSelectType -> 5
    RoleSelectType -> 6
    MentionableSelectType -> 7
    ChannelSelectType -> 8
    SectionType -> 9
    TextDisplayType -> 10
    ThumbnailType -> 11
    MediaGalleryType -> 12
    FileType -> 13
    SeparatorType -> 14
    ContainerType -> 17
    LabelType -> 18
    FileUploadType -> 19
    RadioGroupType -> 21
    CheckboxGroupType -> 22
    CheckboxType -> 23
    CollapsibleType -> 24
    OverflowMenuType -> 25
    MenuActionItemType -> 26
    ColorPickerType -> 28
  }
}

pub fn component_type(component: Component) -> ComponentType {
  case component {
    ActionRow(..) -> ActionRowType
    Section(..) -> SectionType
    TextDisplay(..) -> TextDisplayType
    MediaGallery(..) -> MediaGalleryType
    File(..) -> FileType
    Separator(..) -> SeparatorType
    Container(..) -> ContainerType
    Collapsible(..) -> CollapsibleType
  }
}

pub fn needs_v2(components: List(Readable(Component))) -> Bool {
  list.any(components, fn(component) {
    case component {
      Ok(ActionRow(components:, ..)) -> list.any(components, is_overflow_menu)
      Ok(Section(..))
      | Ok(TextDisplay(..))
      | Ok(MediaGallery(..))
      | Ok(File(..))
      | Ok(Separator(..))
      | Ok(Container(..))
      | Ok(Collapsible(..))
      | Error(..) -> True
    }
  })
}

fn is_overflow_menu(child: Readable(RowChild)) -> Bool {
  case child {
    Ok(OverflowMenu(..)) -> True
    Ok(Button(..)) | Ok(SelectMenu(..)) | Error(..) -> False
  }
}

pub fn row_child_type(child: RowChild) -> ComponentType {
  case child {
    Button(..) -> ButtonType
    SelectMenu(kind:, ..) -> select_type(kind)
    OverflowMenu(..) -> OverflowMenuType
  }
}

pub fn select_type(kind: SelectKind) -> ComponentType {
  case kind {
    StringSelect(..) -> StringSelectType
    UserSelect(..) -> UserSelectType
    RoleSelect(..) -> RoleSelectType
    MentionableSelect(..) -> MentionableSelectType
    ChannelSelect(..) -> ChannelSelectType
  }
}

pub fn button_style_from_int(value: Int) -> Result(ButtonStyle, Int) {
  case value {
    1 -> Ok(PrimaryButton)
    2 -> Ok(SecondaryButton)
    3 -> Ok(SuccessButton)
    4 -> Ok(DangerButton)
    unknown -> Error(unknown)
  }
}

pub fn button_style_to_int(value: ButtonStyle) -> Int {
  case value {
    PrimaryButton -> 1
    SecondaryButton -> 2
    SuccessButton -> 3
    DangerButton -> 4
  }
}

pub fn button_style_decoder() -> Decoder(Result(ButtonStyle, Int)) {
  wire.integer() |> decode.map(button_style_from_int)
}

pub fn button_style_to_json(value: ButtonStyle) -> Json {
  json.int(button_style_to_int(value))
}

fn button_label(
  label: Option(String),
  icon: Option(emoji.Emoji),
) -> Result(ButtonLabel, Nil) {
  case label, icon {
    Some(text), Some(icon) -> Ok(TextAndIcon(text, icon))
    Some(text), None -> Ok(Text(text))
    None, Some(icon) -> Ok(Icon(icon))
    None, None -> Error(Nil)
  }
}

fn button_kind_style(kind: ButtonKind) -> Int {
  case kind {
    ActionButton(style:, ..) -> button_style_to_int(style)
    LinkButton(..) -> 5
    PremiumButton(..) -> 6
  }
}

pub fn decoder() -> Decoder(Readable(Component)) {
  unreadable.decoder(component_decoder())
}

fn component_decoder() -> Decoder(Result(Component, Int)) {
  use type_ <- decode.field("type", wire.integer())
  use id <- wire.opt_field("id", wire.integer())
  case component_type_from_int(type_) {
    Ok(ActionRowType) -> {
      use components <- wire.list_field("components", row_child_decoder())
      decode.success(Ok(ActionRow(id:, components:)))
    }

    Ok(SectionType) -> {
      use texts <- wire.list_field("components", section_text_decoder())
      use accessory <- decode.field("accessory", accessory_decoder())
      decode.success(Ok(Section(id:, texts:, accessory:)))
    }

    Ok(TextDisplayType) -> {
      use content <- wire.string_field("content", "")
      decode.success(Ok(TextDisplay(id:, content:)))
    }

    Ok(MediaGalleryType) -> {
      use items <- wire.list_field("items", gallery_item_decoder())
      decode.success(Ok(MediaGallery(id:, items:)))
    }

    Ok(FileType) -> {
      use file <- decode.field("file", media_decoder())
      use spoiler <- wire.flag_field("spoiler", False)
      use name <- wire.opt_field("name", decode.string)
      use size <- wire.opt_field("size", wire.integer())
      decode.success(Ok(File(id:, file:, spoiler:, name:, size:)))
    }

    Ok(SeparatorType) -> {
      use divider <- wire.flag_field("divider", True)
      use spacing <- wire.kind_or("spacing", spacing_from_int, SmallSpacing)
      decode.success(Ok(Separator(id:, divider:, spacing:)))
    }

    Ok(ContainerType) -> {
      use components <- wire.list_field("components", decoder())
      use accent_color <- wire.opt_field("accent_color", wire.integer())
      use spoiler <- wire.flag_field("spoiler", False)
      decode.success(Ok(Container(id:, components:, accent_color:, spoiler:)))
    }

    Ok(CollapsibleType) -> {
      use items <- wire.list_field("items", collapsible_item_decoder())
      decode.success(Ok(Collapsible(id:, items:)))
    }

    _ -> decode.success(Error(type_))
  }
}

fn section_text_decoder() -> Decoder(Readable(SectionText)) {
  use <- readable
  use type_ <- decode.field("type", wire.integer())
  use id <- wire.opt_field("id", wire.integer())
  use content <- wire.string_field("content", "")
  decode.success(case component_type_from_int(type_) {
    Ok(TextDisplayType) -> Ok(SectionText(id:, content:))
    _ -> Error(type_)
  })
}

fn accessory_decoder() -> Decoder(Readable(Accessory)) {
  use <- readable
  use type_ <- decode.field("type", wire.integer())
  case component_type_from_int(type_) {
    Ok(ThumbnailType) -> {
      use id <- wire.opt_field("id", wire.integer())
      use media <- decode.field("media", media_decoder())
      use description <- wire.opt_field("description", decode.string)
      use spoiler <- wire.flag_field("spoiler", False)
      use size <- wire.kind_or("size", thumbnail_size_from_int, LargeResponsive)
      decode.success(Ok(Thumbnail(id:, media:, description:, spoiler:, size:)))
    }
    _ -> child_decoder() |> decode.map(result.map(_, Control))
  }
}

fn readable(inner: fn() -> Decoder(Result(a, Int))) -> Decoder(Readable(a)) {
  unreadable.decoder(inner())
}

fn spacing_from_int(value: Int) -> Result(Spacing, Int) {
  case value {
    1 -> Ok(SmallSpacing)
    2 -> Ok(LargeSpacing)
    unknown -> Error(unknown)
  }
}

fn spacing_to_int(value: Spacing) -> Int {
  case value {
    SmallSpacing -> 1
    LargeSpacing -> 2
  }
}

fn thumbnail_size_from_int(value: Int) -> Result(ThumbnailSize, Int) {
  case value {
    0 -> Ok(LargeResponsive)
    1 -> Ok(Large)
    2 -> Ok(MediumResponsive)
    3 -> Ok(Medium)
    4 -> Ok(Small)
    unknown -> Error(unknown)
  }
}

fn thumbnail_size_to_int(value: ThumbnailSize) -> Int {
  case value {
    LargeResponsive -> 0
    Large -> 1
    MediumResponsive -> 2
    Medium -> 3
    Small -> 4
  }
}

fn media_decoder() -> Decoder(Media) {
  use url <- decode.field("url", decode.string)
  use proxy_url <- wire.opt_field("proxy_url", decode.string)
  use dimensions <- attachment.dimensions_field
  use content_type <- wire.opt_field("content_type", decode.string)
  use attachment_id <- wire.opt_field("attachment_id", id.decoder())
  decode.success(Media(
    url:,
    proxy_url:,
    dimensions:,
    content_type:,
    attachment_id:,
  ))
}

fn gallery_item_decoder() -> Decoder(GalleryItem) {
  use media <- decode.field("media", media_decoder())
  use description <- wire.opt_field("description", decode.string)
  use spoiler <- wire.flag_field("spoiler", False)
  decode.success(GalleryItem(media:, description:, spoiler:))
}

fn collapsible_item_decoder() -> Decoder(CollapsibleItem) {
  use label <- wire.string_field("label", "")
  use description <- wire.opt_field("description", decode.string)
  use expanded <- wire.flag_field("expanded", False)
  use components <- wire.list_field("components", decoder())
  decode.success(CollapsibleItem(label:, description:, expanded:, components:))
}

fn menu_group_decoder() -> Decoder(MenuGroup) {
  use label <- wire.opt_field("label", decode.string)
  use items <- wire.list_field("components", menu_item_decoder())
  decode.success(MenuGroup(label:, items:))
}

fn menu_item_decoder() -> Decoder(Readable(MenuItem)) {
  use <- readable
  use type_ <- wire.int_field("type", component_type_to_int(MenuActionItemType))
  use id <- wire.opt_field("id", wire.integer())
  use style <- wire.int_field("style", 1)
  use custom_id <- wire.opt_field("custom_id", decode.string)
  use url <- wire.opt_field("url", decode.string)
  use label <- wire.string_field("label", "")
  use description <- wire.opt_field("description", decode.string)
  use emoji <- wire.opt_field("emoji", emoji.decoder())
  use disabled <- wire.flag_field("disabled", False)
  let item = MenuItem(id:, kind: _, label:, description:, emoji:, disabled:)
  case style, custom_id, url {
    1, Some(custom_id), _ -> decode.success(Ok(item(MenuAction(custom_id:))))
    2, Some(custom_id), _ -> decode.success(Ok(item(MenuDanger(custom_id:))))
    3, _, Some(url) -> decode.success(Ok(item(MenuLink(url:))))
    1, None, _ | 2, None, _ ->
      decode.failure(Error(type_), "a menu item with a custom_id")
    3, _, None -> decode.failure(Error(type_), "a link menu item with a url")
    _, _, _ -> decode.success(Error(type_))
  }
}

pub fn row_child_decoder() -> Decoder(Readable(RowChild)) {
  unreadable.decoder(child_decoder())
}

fn child_decoder() -> Decoder(Result(RowChild, Int)) {
  use type_ <- decode.field("type", wire.integer())
  case component_type_from_int(type_) {
    Ok(ButtonType) -> {
      use id <- wire.opt_field("id", wire.integer())
      use style <- wire.int_field("style", 2)
      use label <- wire.opt_field("label", decode.string)
      use emoji <- wire.opt_field("emoji", emoji.decoder())
      use disabled <- wire.flag_field("disabled", False)
      use custom_id <- wire.opt_field("custom_id", decode.string)
      use url <- wire.opt_field("url", decode.string)
      use sku_id <- wire.opt_field("sku_id", id.decoder())
      let says = button_label(label, emoji)
      let button = Button(id:, kind: _, disabled:)
      case style, button_style_from_int(style) {
        5, _ ->
          case url, says {
            Some(url), Ok(label) ->
              decode.success(Ok(button(LinkButton(url:, label:))))
            _, _ ->
              decode.failure(
                Error(type_),
                "a link button with a url and a label or emoji",
              )
          }
        6, _ ->
          case sku_id {
            Some(sku_id) -> decode.success(Ok(button(PremiumButton(sku_id:))))
            None ->
              decode.failure(Error(type_), "a premium button with a sku_id")
          }
        _, Ok(style) ->
          case custom_id, says {
            Some(custom_id), Ok(label) ->
              decode.success(
                Ok(button(ActionButton(custom_id:, style:, label:))),
              )
            _, _ ->
              decode.failure(
                Error(type_),
                "a button with a custom_id and a label or emoji",
              )
          }
        _, Error(_unknown) -> decode.success(Error(type_))
      }
    }

    Ok(StringSelectType) as declared
    | Ok(UserSelectType) as declared
    | Ok(RoleSelectType) as declared
    | Ok(MentionableSelectType) as declared
    | Ok(ChannelSelectType) as declared -> select_menu_decoder(declared, type_)

    Ok(OverflowMenuType) -> {
      use id <- wire.opt_field("id", wire.integer())
      use groups <- wire.list_field("groups", menu_group_decoder())
      decode.success(Ok(OverflowMenu(id:, groups:)))
    }

    _ -> decode.success(Error(type_))
  }
}

fn select_menu_decoder(
  declared: Result(ComponentType, Int),
  type_: Int,
) -> Decoder(Result(RowChild, Int)) {
  use id <- wire.opt_field("id", wire.integer())
  use custom_id <- wire.string_field("custom_id", "")
  use options <- wire.list_field("options", select_option_decoder())
  use channel_types <- wire.list_field(
    "channel_types",
    channel.channel_type_decoder(),
  )
  use default_values <- wire.list_field(
    "default_values",
    default_value_decoder(),
  )
  use placeholder <- wire.opt_field("placeholder", decode.string)
  use min_values <- wire.opt_field("min_values", wire.integer())
  use max_values <- wire.opt_field("max_values", wire.integer())
  use disabled <- wire.flag_field("disabled", False)
  case result.all(default_values) {
    Error(_unknown) -> decode.success(Error(type_))
    Ok(defaults) ->
      case select_kind(declared, options, channel_types, defaults) {
        Ok(kind) ->
          decode.success(
            Ok(SelectMenu(
              id:,
              custom_id:,
              kind:,
              placeholder:,
              min_values:,
              max_values:,
              disabled:,
            )),
          )
        Error(Nil) ->
          decode.failure(
            Error(type_),
            "a select whose default_values match its type",
          )
      }
  }
}

fn select_kind(
  declared: Result(ComponentType, Int),
  options: List(SelectOption),
  channel_types: List(Result(channel.ChannelType, Int)),
  defaults: List(DefaultValue),
) -> Result(SelectKind, Nil) {
  case declared {
    Ok(StringSelectType) -> Ok(StringSelect(options:))
    Ok(UserSelectType) ->
      list.try_map(defaults, fn(default) {
        case default {
          DefaultUser(id) -> Ok(id)
          DefaultRole(_) | DefaultChannel(_) -> Error(Nil)
        }
      })
      |> result.map(UserSelect)
    Ok(RoleSelectType) ->
      list.try_map(defaults, fn(default) {
        case default {
          DefaultRole(id) -> Ok(id)
          DefaultUser(_) | DefaultChannel(_) -> Error(Nil)
        }
      })
      |> result.map(RoleSelect)
    Ok(MentionableSelectType) ->
      list.try_map(defaults, fn(default) {
        case default {
          DefaultUser(id) -> Ok(MentionUser(id))
          DefaultRole(id) -> Ok(MentionRole(id))
          DefaultChannel(_) -> Error(Nil)
        }
      })
      |> result.map(MentionableSelect)
    _ ->
      list.try_map(defaults, fn(default) {
        case default {
          DefaultChannel(id) -> Ok(id)
          DefaultUser(_) | DefaultRole(_) -> Error(Nil)
        }
      })
      |> result.map(ChannelSelect(channel_types:, default_channels: _))
  }
}

pub fn select_option_decoder() -> Decoder(SelectOption) {
  use label <- wire.string_field("label", "")
  use value <- wire.string_field("value", "")
  use description <- wire.opt_field("description", decode.string)
  use emoji <- wire.opt_field("emoji", emoji.decoder())
  use default <- wire.flag_field("default", False)
  decode.success(SelectOption(label:, value:, description:, emoji:, default:))
}

fn default_value_decoder() -> Decoder(Result(DefaultValue, String)) {
  use type_ <- decode.field("type", decode.string)
  case type_ {
    "user" -> {
      use id <- decode.field("id", id.decoder())
      decode.success(Ok(DefaultUser(id:)))
    }
    "role" -> {
      use id <- decode.field("id", id.decoder())
      decode.success(Ok(DefaultRole(id:)))
    }
    "channel" -> {
      use id <- decode.field("id", id.decoder())
      decode.success(Ok(DefaultChannel(id:)))
    }
    unknown -> decode.success(Error(unknown))
  }
}

pub fn to_json(component: Component) -> Json {
  let type_ = component_type_to_int(component_type(component))
  case component {
    ActionRow(id:, components:) ->
      wire.object([
        #("type", Present(json.int(type_))),
        #("id", wire.opt(id) |> wire.put(json.int)),
        #(
          "components",
          Present(
            json.array(components, unreadable.to_json(_, row_child_to_json)),
          ),
        ),
      ])

    Section(id:, texts:, accessory:) ->
      wire.object([
        #("type", Present(json.int(type_))),
        #("id", wire.opt(id) |> wire.put(json.int)),
        #(
          "components",
          Present(
            json.array(texts, unreadable.to_json(_, section_text_to_json)),
          ),
        ),
        #(
          "accessory",
          Present(unreadable.to_json(accessory, accessory_to_json)),
        ),
      ])

    TextDisplay(id:, content:) -> text_to_json(id, content)

    MediaGallery(id:, items:) ->
      wire.object([
        #("type", Present(json.int(type_))),
        #("id", wire.opt(id) |> wire.put(json.int)),
        #("items", Present(json.array(items, gallery_item_to_json))),
      ])

    File(id:, file:, spoiler:, name: _, size: _) ->
      wire.object([
        #("type", Present(json.int(type_))),
        #("id", wire.opt(id) |> wire.put(json.int)),
        #("file", Present(media_to_json(file))),
        #("spoiler", wire.flag(spoiler)),
      ])

    Separator(id:, divider:, spacing:) ->
      wire.object([
        #("type", Present(json.int(type_))),
        #("id", wire.opt(id) |> wire.put(json.int)),
        #("divider", Present(json.bool(divider))),
        #("spacing", Present(wire.kind_json(spacing, spacing_to_int))),
      ])

    Container(id:, components:, accent_color:, spoiler:) ->
      wire.object([
        #("type", Present(json.int(type_))),
        #("id", wire.opt(id) |> wire.put(json.int)),
        #(
          "components",
          Present(json.array(components, unreadable.to_json(_, to_json))),
        ),
        #("accent_color", wire.opt(accent_color) |> wire.put(json.int)),
        #("spoiler", wire.flag(spoiler)),
      ])

    Collapsible(id:, items:) ->
      wire.object([
        #("type", Present(json.int(type_))),
        #("id", wire.opt(id) |> wire.put(json.int)),
        #("items", Present(json.array(items, collapsible_item_to_json))),
      ])
  }
}

fn section_text_to_json(text: SectionText) -> Json {
  text_to_json(text.id, text.content)
}

@internal
pub fn text_to_json(id: Option(Int), content: String) -> Json {
  wire.object([
    #("type", Present(json.int(component_type_to_int(TextDisplayType)))),
    #("id", wire.opt(id) |> wire.put(json.int)),
    #("content", Present(json.string(content))),
  ])
}

fn accessory_to_json(accessory: Accessory) -> Json {
  case accessory {
    Control(child) -> row_child_to_json(child)
    Thumbnail(id:, media:, description:, spoiler:, size:) ->
      wire.object([
        #("type", Present(json.int(component_type_to_int(ThumbnailType)))),
        #("id", wire.opt(id) |> wire.put(json.int)),
        #("media", Present(media_to_json(media))),
        #("description", wire.opt(description) |> wire.put(json.string)),
        #("spoiler", wire.flag(spoiler)),
        #("size", Present(wire.kind_json(size, thumbnail_size_to_int))),
      ])
  }
}

fn media_to_json(media: Media) -> Json {
  json.object([#("url", json.string(media.url))])
}

fn gallery_item_to_json(item: GalleryItem) -> Json {
  wire.object([
    #("media", Present(media_to_json(item.media))),
    #("description", wire.opt(item.description) |> wire.put(json.string)),
    #("spoiler", wire.flag(item.spoiler)),
  ])
}

fn collapsible_item_to_json(item: CollapsibleItem) -> Json {
  wire.object([
    #("label", Present(json.string(item.label))),
    #("description", wire.opt(item.description) |> wire.put(json.string)),
    #("expanded", wire.flag(item.expanded)),
    #(
      "components",
      Present(json.array(item.components, unreadable.to_json(_, to_json))),
    ),
  ])
}

fn menu_group_to_json(group: MenuGroup) -> Json {
  wire.object([
    #("label", wire.opt(group.label) |> wire.put(json.string)),
    #(
      "components",
      Present(json.array(group.items, unreadable.to_json(_, menu_item_to_json))),
    ),
  ])
}

fn menu_item_to_json(item: MenuItem) -> Json {
  let #(style, custom_id, url) = case item.kind {
    MenuAction(custom_id:) -> #(1, Some(custom_id), None)
    MenuDanger(custom_id:) -> #(2, Some(custom_id), None)
    MenuLink(url:) -> #(3, None, Some(url))
  }
  wire.object([
    #("type", Present(json.int(component_type_to_int(MenuActionItemType)))),
    #("id", wire.opt(item.id) |> wire.put(json.int)),
    #("custom_id", wire.opt(custom_id) |> wire.put(json.string)),
    #("label", Present(json.string(item.label))),
    #("style", Present(json.int(style))),
    #("description", wire.opt(item.description) |> wire.put(json.string)),
    #("url", wire.opt(url) |> wire.put(json.string)),
    #("emoji", wire.opt(item.emoji) |> wire.put(emoji.to_json)),
    #("disabled", wire.flag(item.disabled)),
  ])
}

pub fn row_child_to_json(child: RowChild) -> Json {
  let type_ = component_type_to_int(row_child_type(child))
  case child {
    Button(id:, kind:, disabled:) -> {
      let #(label, custom_id, url, sku_id) = button_kind_parts(kind)
      let #(text, icon) = button_label_parts(label)
      wire.object([
        #("type", Present(json.int(type_))),
        #("id", wire.opt(id) |> wire.put(json.int)),
        #("style", Present(json.int(button_kind_style(kind)))),
        #("label", wire.opt(text) |> wire.put(json.string)),
        #("emoji", wire.opt(icon) |> wire.put(emoji.to_json)),
        #("custom_id", wire.opt(custom_id) |> wire.put(json.string)),
        #("url", wire.opt(url) |> wire.put(json.string)),
        #("sku_id", wire.opt(sku_id) |> wire.put(id.to_json)),
        #("disabled", wire.flag(disabled)),
      ])
    }

    SelectMenu(
      id:,
      custom_id:,
      kind:,
      placeholder:,
      min_values:,
      max_values:,
      disabled:,
    ) -> {
      [
        #("type", Present(json.int(type_))),
        #("custom_id", Present(json.string(custom_id))),
        #("id", wire.opt(id) |> wire.put(json.int)),
        ..list.append(
          select_entries(kind, placeholder, min_values, max_values),
          [#("disabled", wire.flag(disabled))],
        )
      ]
      |> wire.object
    }

    OverflowMenu(id:, groups:) ->
      wire.object([
        #("type", Present(json.int(type_))),
        #("id", wire.opt(id) |> wire.put(json.int)),
        #("groups", Present(json.array(groups, menu_group_to_json))),
      ])
  }
}

@internal
pub fn select_entries(
  kind: SelectKind,
  placeholder: Option(String),
  min_values: Option(Int),
  max_values: Option(Int),
) -> List(#(String, Field(Json))) {
  let #(options, channel_types, default_values) = select_kind_parts(kind)
  [
    #("options", wire.opt(options) |> wire.put_list(select_option_to_json)),
    #(
      "channel_types",
      wire.opt(channel_types)
        |> wire.put_list(wire.kind_json(_, channel.channel_type_to_int)),
    ),
    #(
      "default_values",
      wire.opt_list(default_values) |> wire.put_list(default_value_to_json),
    ),
    #("placeholder", wire.opt(placeholder) |> wire.put(json.string)),
    #("min_values", wire.opt(min_values) |> wire.put(json.int)),
    #("max_values", wire.opt(max_values) |> wire.put(json.int)),
  ]
}

fn button_kind_parts(
  kind: ButtonKind,
) -> #(Option(ButtonLabel), Option(String), Option(String), Option(id.SkuId)) {
  case kind {
    ActionButton(custom_id:, label:, ..) -> #(
      Some(label),
      Some(custom_id),
      None,
      None,
    )
    LinkButton(url:, label:) -> #(Some(label), None, Some(url), None)
    PremiumButton(sku_id:) -> #(None, None, None, Some(sku_id))
  }
}

fn button_label_parts(
  label: Option(ButtonLabel),
) -> #(Option(String), Option(emoji.Emoji)) {
  case label {
    Some(Text(text)) -> #(Some(text), None)
    Some(Icon(icon)) -> #(None, Some(icon))
    Some(TextAndIcon(text, icon)) -> #(Some(text), Some(icon))
    None -> #(None, None)
  }
}

fn select_kind_parts(
  kind: SelectKind,
) -> #(
  Option(List(SelectOption)),
  Option(List(Result(channel.ChannelType, Int))),
  List(DefaultValue),
) {
  case kind {
    StringSelect(options:) -> #(Some(options), None, [])
    UserSelect(default_users:) -> #(
      None,
      None,
      list.map(default_users, DefaultUser),
    )
    RoleSelect(default_roles:) -> #(
      None,
      None,
      list.map(default_roles, DefaultRole),
    )
    MentionableSelect(default_values:) -> #(
      None,
      None,
      list.map(default_values, fn(d) {
        case d {
          MentionUser(id) -> DefaultUser(id)
          MentionRole(id) -> DefaultRole(id)
        }
      }),
    )
    ChannelSelect(channel_types:, default_channels:) -> #(
      None,
      Some(channel_types),
      list.map(default_channels, DefaultChannel),
    )
  }
}

pub fn select_option_to_json(item: SelectOption) -> Json {
  wire.object([
    #("label", Present(json.string(item.label))),
    #("value", Present(json.string(item.value))),
    #("description", wire.opt(item.description) |> wire.put(json.string)),
    #("emoji", wire.opt(item.emoji) |> wire.put(emoji.to_json)),
    #("default", wire.flag(item.default)),
  ])
}

fn default_value_to_json(value: DefaultValue) -> Json {
  let #(raw, kind) = case value {
    DefaultUser(id:) -> #(id.to_json(id), "user")
    DefaultRole(id:) -> #(id.to_json(id), "role")
    DefaultChannel(id:) -> #(id.to_json(id), "channel")
  }
  json.object([#("id", raw), #("type", json.string(kind))])
}
