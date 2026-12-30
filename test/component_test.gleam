import gleam/dynamic/decode
import gleam/int
import gleam/json
import gleam/list
import gleam/option.{None, Some}
import glyde/attachment
import glyde/channel
import glyde/component.{
  ActionButton, ActionRow, Button, ChannelSelect, DangerButton, Icon, LinkButton,
  MentionUser, MentionableSelect, PremiumButton, PrimaryButton, RoleSelect,
  SecondaryButton, SelectMenu, StringSelect, SuccessButton, Text, TextAndIcon,
  UserSelect,
}
import glyde/emoji
import glyde/id
import glyde/unreadable.{Unreadable}

fn modelled(
  inner: decode.Decoder(unreadable.Readable(a)),
  zero: a,
) -> decode.Decoder(a) {
  decode.then(inner, fn(found) {
    case found {
      Ok(value) -> decode.success(value)
      Error(..) -> decode.failure(zero, "modelled")
    }
  })
}

fn parse(text: String) -> Result(component.Component, json.DecodeError) {
  json.parse(
    text,
    modelled(component.decoder(), ActionRow(id: None, components: [])),
  )
}

fn encode(value: component.Component) -> String {
  json.to_string(component.to_json(value))
}

fn parse_child(text: String) -> Result(component.RowChild, json.DecodeError) {
  json.parse(
    text,
    modelled(component.row_child_decoder(), component.button("", "")),
  )
}

fn encode_child(value: component.RowChild) -> String {
  json.to_string(component.row_child_to_json(value))
}

pub fn action_button_decodes_test() {
  let assert Ok(value) =
    parse_child(
      "{\"type\":2,\"style\":4,\"custom_id\":\"delete\",\"label\":\"Delete\",\"id\":3}",
    )
  assert value
    == Button(
      id: Some(3),
      kind: ActionButton(
        custom_id: "delete",
        style: DangerButton,
        label: Text("Delete"),
      ),
      disabled: False,
    )
}

pub fn link_button_decodes_test() {
  let assert Ok(value) =
    parse_child(
      "{\"type\":2,\"style\":5,\"url\":\"https://example.com\",\"label\":\"Go\"}",
    )
  assert value
    == Button(
      id: None,
      kind: LinkButton(url: "https://example.com", label: Text("Go")),
      disabled: False,
    )
}

pub fn premium_button_decodes_test() {
  let assert Ok(value) =
    parse_child("{\"type\":2,\"style\":6,\"sku_id\":\"1234567890\"}")
  assert value
    == Button(
      id: None,
      kind: PremiumButton(sku_id: id.from_string("1234567890")),
      disabled: False,
    )
}

fn child_errors(text: String) -> Bool {
  case json.parse(text, component.row_child_decoder()) {
    Error(json.UnableToDecode([_, ..])) -> True
    _ -> False
  }
}

pub fn a_malformed_button_is_an_error_test() {
  assert child_errors("{\"type\":2,\"style\":5,\"custom_id\":\"x\"}")
  assert child_errors("{\"type\":2,\"style\":6}")
  assert child_errors("{\"type\":2,\"style\":1,\"label\":\"A\"}")
  assert child_errors("{\"type\":2,\"style\":1,\"custom_id\":\"x\"}")
}

pub fn a_new_button_style_is_kept_test() {
  let text = "{\"type\":2,\"style\":9,\"custom_id\":\"x\",\"label\":\"A\"}"
  let assert Ok(Error(Unreadable(type_: 2, data:))) =
    json.parse(text, component.row_child_decoder())
  assert json.parse(json.to_string(data), decode.dynamic)
    == json.parse(text, decode.dynamic)
}

pub fn a_malformed_menu_item_is_an_error_test() {
  let menu = fn(item) {
    "{\"type\":25,\"groups\":[{\"components\":[" <> item <> "]}]}"
  }
  assert child_errors(menu("{\"type\":26,\"style\":1,\"label\":\"A\"}"))
  assert child_errors(menu("{\"type\":26,\"style\":3,\"label\":\"A\"}"))
}

pub fn a_role_picked_in_a_user_select_is_an_error_test() {
  assert child_errors(
    "{\"type\":5,\"custom_id\":\"c\",\"default_values\":[{\"id\":\"1\",\"type\":\"role\"}]}",
  )
}

pub fn absent_button_style_defaults_to_secondary_test() {
  let assert Ok(Button(kind:, ..)) =
    parse_child("{\"type\":2,\"custom_id\":\"x\",\"label\":\"A\"}")
  assert kind
    == ActionButton(custom_id: "x", style: SecondaryButton, label: Text("A"))
}

pub fn button_emoji_decodes_test() {
  let assert Ok(Button(kind: ActionButton(label:, ..), ..)) =
    parse_child(
      "{\"type\":2,\"style\":1,\"custom_id\":\"x\",\"emoji\":{\"id\":null,\"name\":\"🔥\"}}",
    )
  assert label == Icon(emoji.unicode("🔥"))

  let assert Ok(Button(kind: ActionButton(label: both, ..), ..)) =
    parse_child(
      "{\"type\":2,\"style\":1,\"custom_id\":\"x\",\"label\":\"Burn\",\"emoji\":{\"id\":null,\"name\":\"🔥\"}}",
    )
  assert both == TextAndIcon("Burn", emoji.unicode("🔥"))
}

pub fn button_style_round_trips_test() {
  let styles = [
    #(1, PrimaryButton),
    #(2, SecondaryButton),
    #(3, SuccessButton),
    #(4, DangerButton),
  ]
  list.each(styles, fn(row) {
    let #(wire, style) = row
    assert component.button_style_from_int(wire) == Ok(style)
    assert component.button_style_to_int(style) == wire
  })
  assert component.button_style_from_int(0) == Error(0)
  assert component.button_style_from_int(99) == Error(99)
}

pub fn action_row_nests_test() {
  let assert Ok(value) =
    parse(
      "{\"type\":1,\"components\":[{\"type\":2,\"style\":1,\"custom_id\":\"a\",\"label\":\"A\"},"
      <> "{\"type\":2,\"style\":2,\"custom_id\":\"b\",\"label\":\"B\"}]}",
    )
  let assert ActionRow(
    id: None,
    components: [Ok(Button(kind: first, ..)), Ok(Button(kind: second, ..))],
  ) = value
  assert first
    == ActionButton(custom_id: "a", style: PrimaryButton, label: Text("A"))
  assert second
    == ActionButton(custom_id: "b", style: SecondaryButton, label: Text("B"))
}

pub fn a_nested_row_is_kept_as_unreadable_test() {
  let assert Ok(ActionRow(components: [Error(Unreadable(type_: 1, ..))], ..)) =
    parse(
      "{\"type\":1,\"components\":[{\"type\":1,\"id\":2,\"components\":[]}]}",
    )
}

pub fn a_row_keeps_unmodelled_children_test() {
  let text =
    "{\"type\":1,\"components\":[{\"custom_id\":\"name\",\"label\":\"Name\","
    <> "\"style\":1,\"type\":4},"
    <> "{\"type\":2,\"style\":1,\"custom_id\":\"go\",\"label\":\"Go\"}]}"
  let assert Ok(ActionRow(
    components: [Error(Unreadable(type_: 4, ..)), Ok(button)],
    ..,
  )) = parse(text)
  let assert Button(kind: ActionButton(custom_id: "go", ..), ..) = button
}

pub fn string_select_decodes_test() {
  let assert Ok(value) =
    parse_child(
      "{\"type\":3,\"custom_id\":\"pick\",\"placeholder\":\"Choose\","
      <> "\"min_values\":1,\"max_values\":2,\"options\":["
      <> "{\"label\":\"A\",\"value\":\"a\",\"default\":true},"
      <> "{\"label\":\"B\",\"value\":\"b\",\"description\":\"bee\"}]}",
    )
  assert value
    == SelectMenu(
      id: None,
      custom_id: "pick",
      kind: StringSelect(options: [
        component.SelectOption(
          label: "A",
          value: "a",
          description: None,
          emoji: None,
          default: True,
        ),
        component.SelectOption(
          label: "B",
          value: "b",
          description: Some("bee"),
          emoji: None,
          default: False,
        ),
      ]),
      placeholder: Some("Choose"),
      min_values: Some(1),
      max_values: Some(2),
      disabled: False,
    )
}

pub fn entity_selects_decode_test() {
  let cases = [
    #(5, UserSelect(default_users: [id.from_string("1")])),
    #(6, RoleSelect(default_roles: [id.from_string("1")])),
    #(7, MentionableSelect(default_values: [MentionUser(id.from_string("1"))])),
  ]
  list.each(cases, fn(row) {
    let #(wire, expected) = row
    let assert Ok(SelectMenu(kind:, ..)) =
      parse_child(
        "{\"type\":"
        <> int.to_string(wire)
        <> ",\"custom_id\":\"c\",\"default_values\":[{\"id\":\"1\",\"type\":\""
        <> case wire {
          6 -> "role"
          _ -> "user"
        }
        <> "\"}]}",
      )
    assert kind == expected
  })
}

pub fn channel_select_carries_its_channel_types_test() {
  let assert Ok(SelectMenu(kind:, ..)) =
    parse_child(
      "{\"type\":8,\"custom_id\":\"c\",\"channel_types\":[0,2],"
      <> "\"default_values\":[{\"id\":\"9\",\"type\":\"channel\"}]}",
    )
  assert kind
    == ChannelSelect(
      channel_types: [Ok(channel.GuildText), Ok(channel.GuildVoice)],
      default_channels: [id.from_string("9")],
    )
}

pub fn unknown_channel_type_in_a_select_is_kept_test() {
  let assert Ok(SelectMenu(kind:, ..)) =
    parse_child("{\"type\":8,\"custom_id\":\"c\",\"channel_types\":[99,0]}")
  assert kind
    == ChannelSelect(
      channel_types: [Error(99), Ok(channel.GuildText)],
      default_channels: [],
    )
}

pub fn unknown_default_value_type_makes_the_select_unreadable_test() {
  let assert Ok(Error(Unreadable(type_: 5, ..))) =
    json.parse(
      "{\"type\":5,\"custom_id\":\"c\",\"default_values\":[{\"id\":\"1\",\"type\":\"guild\"}]}",
      component.row_child_decoder(),
    )
}

pub fn unmodelled_component_types_keep_their_data_test() {
  let types = [2, 4, 11, 18, 23, 26, 28, 99]
  list.each(types, fn(wire) {
    let text = "{\"type\":" <> int.to_string(wire) <> ",\"content\":\"hi\"}"
    let assert Ok(Error(Unreadable(type_:, data:))) =
      json.parse(text, component.decoder())
    assert type_ == wire
    assert json.parse(json.to_string(data), decode.dynamic)
      == json.parse(text, decode.dynamic)
  })
}

pub fn the_component_type_table_round_trips_test() {
  let table = [
    #(1, component.ActionRowType),
    #(2, component.ButtonType),
    #(3, component.StringSelectType),
    #(4, component.TextInputType),
    #(5, component.UserSelectType),
    #(6, component.RoleSelectType),
    #(7, component.MentionableSelectType),
    #(8, component.ChannelSelectType),
    #(9, component.SectionType),
    #(10, component.TextDisplayType),
    #(11, component.ThumbnailType),
    #(12, component.MediaGalleryType),
    #(13, component.FileType),
    #(14, component.SeparatorType),
    #(17, component.ContainerType),
    #(18, component.LabelType),
    #(19, component.FileUploadType),
    #(21, component.RadioGroupType),
    #(22, component.CheckboxGroupType),
    #(23, component.CheckboxType),
    #(24, component.CollapsibleType),
    #(25, component.OverflowMenuType),
    #(26, component.MenuActionItemType),
    #(28, component.ColorPickerType),
  ]
  list.each(table, fn(row) {
    let #(wire, kind) = row
    assert component.component_type_from_int(wire) == Ok(kind)
    assert component.component_type_to_int(kind) == wire
  })
  assert component.component_type_from_int(27) == Error(27)
}

pub fn component_type_matches_the_wire_test() {
  assert component.component_type(ActionRow(id: None, components: []))
    == component.ActionRowType

  let children = [
    #(component.button("a", "A"), component.ButtonType),
    #(
      component.select("c", StringSelect(options: [])),
      component.StringSelectType,
    ),
    #(
      component.select("c", UserSelect(default_users: [])),
      component.UserSelectType,
    ),
    #(
      component.select("c", RoleSelect(default_roles: [])),
      component.RoleSelectType,
    ),
    #(
      component.select("c", MentionableSelect(default_values: [])),
      component.MentionableSelectType,
    ),
    #(
      component.select(
        "c",
        ChannelSelect(channel_types: [], default_channels: []),
      ),
      component.ChannelSelectType,
    ),
  ]
  list.each(children, fn(row) {
    let #(value, expected) = row
    assert component.row_child_type(value) == expected
  })
}

fn buttons(count: Int) -> List(component.RowChild) {
  int.range(from: count, to: 0, with: [], run: fn(acc, n) {
    let name = int.to_string(n)
    [component.button(name, name), ..acc]
  })
}

fn row_widths(rows: List(component.Component)) -> List(Int) {
  list.map(rows, fn(row) {
    let assert ActionRow(components:, ..) = row
    list.length(components)
  })
}

pub fn rows_packs_seven_buttons_into_two_rows_test() {
  assert row_widths(component.rows(buttons(7))) == [5, 2]
}

pub fn rows_packing_table_test() {
  let table = [
    #(0, []),
    #(1, [1]),
    #(5, [5]),
    #(6, [5, 1]),
    #(10, [5, 5]),
    #(11, [5, 5, 1]),
  ]
  list.each(table, fn(row) {
    let #(count, widths) = row
    assert row_widths(component.rows(buttons(count))) == widths
  })
}

pub fn rows_gives_a_select_its_own_row_test() {
  let mixed =
    list.flatten([
      buttons(2),
      [component.select("s", StringSelect(options: []))],
      buttons(3),
    ])
  assert row_widths(component.rows(mixed)) == [2, 1, 3]
}

pub fn rows_preserves_order_test() {
  let assert [
    ActionRow(components: first, ..),
    ActionRow(components: second, ..),
  ] = component.rows(buttons(7))
  let ids =
    list.map(list.flatten([first, second]), fn(value) {
      let assert Ok(Button(kind: ActionButton(custom_id:, ..), ..)) = value
      custom_id
    })
  assert ids == ["1", "2", "3", "4", "5", "6", "7"]
}

pub fn rows_returns_rows_a_caller_can_append_to_test() {
  let existing = ActionRow(id: Some(1), components: list.map(buttons(3), Ok))
  let mixed =
    list.flatten([
      component.rows(buttons(1)),
      [existing],
      component.rows(buttons(1)),
    ])
  assert mixed
    == [
      ActionRow(id: None, components: list.map(buttons(1), Ok)),
      existing,
      ActionRow(id: None, components: list.map(buttons(1), Ok)),
    ]
}

pub fn button_encodes_without_its_defaults_test() {
  assert encode_child(component.button("go", "Go"))
    == "{\"type\":2,\"style\":1,\"label\":\"Go\",\"custom_id\":\"go\"}"
}

pub fn link_and_premium_buttons_encode_their_own_style_test() {
  assert encode_child(component.link_button("https://example.com", "Go"))
    == "{\"type\":2,\"style\":5,\"label\":\"Go\",\"url\":\"https://example.com\"}"
  assert encode_child(component.premium_button(id.from_string("42")))
    == "{\"type\":2,\"style\":6,\"sku_id\":\"42\"}"
}

pub fn disabled_button_encodes_the_flag_test() {
  let assert Button(..) as base = component.button("go", "Go")
  let value = Button(..base, disabled: True)
  assert encode_child(value)
    == "{\"type\":2,\"style\":1,\"label\":\"Go\",\"custom_id\":\"go\",\"disabled\":true}"
}

pub fn select_encodes_test() {
  let value =
    component.select(
      "pick",
      StringSelect(options: [
        component.SelectOption(
          ..component.option("A", "a"),
          description: Some("first"),
        ),
      ]),
    )
  assert encode_child(value)
    == "{\"type\":3,\"custom_id\":\"pick\",\"options\":"
    <> "[{\"label\":\"A\",\"value\":\"a\",\"description\":\"first\"}]}"
}

pub fn channel_select_encodes_its_types_test() {
  let value =
    component.select(
      "pick",
      ChannelSelect(channel_types: [Ok(channel.GuildText)], default_channels: [
        id.from_string("9"),
      ]),
    )
  assert encode_child(value)
    == "{\"type\":8,\"custom_id\":\"pick\",\"channel_types\":[0],"
    <> "\"default_values\":[{\"id\":\"9\",\"type\":\"channel\"}]}"
}

pub fn action_row_encodes_its_children_test() {
  assert encode(
      ActionRow(id: None, components: [Ok(component.button("a", "A"))]),
    )
    == "{\"type\":1,\"components\":"
    <> "[{\"type\":2,\"style\":1,\"label\":\"A\",\"custom_id\":\"a\"}]}"
}

pub fn decode_encode_round_trip_test() {
  let children = [
    "{\"type\":2,\"style\":4,\"label\":\"Delete\",\"custom_id\":\"delete\"}",
    "{\"type\":2,\"style\":5,\"label\":\"Go\",\"url\":\"https://example.com\"}",
  ]
  list.each(children, fn(text) {
    let assert Ok(value) = parse_child(text)
    assert encode_child(value) == text
  })

  let text =
    "{\"type\":1,\"components\":[{\"type\":2,\"style\":1,\"label\":\"A\",\"custom_id\":\"a\"}]}"
  let assert Ok(value) = parse(text)
  assert encode(value) == text
}

pub fn the_standalone_button_style_codecs_are_wired_together_test() {
  let assert Ok(Ok(style)) = json.parse("4", component.button_style_decoder())
  assert style == DangerButton
  assert json.to_string(component.button_style_to_json(style)) == "4"

  assert json.parse("4.0", component.button_style_decoder())
    == Ok(Ok(DangerButton))

  assert json.parse("9", component.button_style_decoder()) == Ok(Error(9))
}

pub fn a_text_display_round_trips_test() {
  let wire = "{\"type\":10,\"id\":4,\"content\":\"# Hi\"}"
  let assert Ok(value) = parse(wire)
  assert encode(value) == wire
}

pub fn a_section_with_a_thumbnail_round_trips_test() {
  let wire =
    "{\"type\":9,\"components\":[{\"type\":10,\"content\":\"a\"}],\"accessory\":{\"type\":11,\"media\":{\"url\":\"https://x.y/z.png\"},\"description\":\"alt\",\"spoiler\":true,\"size\":3}}"
  let assert Ok(value) = parse(wire)
  assert encode(value) == wire
}

pub fn a_section_with_a_button_round_trips_test() {
  let wire =
    "{\"type\":9,\"components\":[{\"type\":10,\"content\":\"a\"}],\"accessory\":{\"type\":2,\"style\":1,\"label\":\"Go\",\"custom_id\":\"go\"}}"
  let assert Ok(value) = parse(wire)
  assert encode(value) == wire
}

pub fn a_container_round_trips_test() {
  let wire =
    "{\"type\":17,\"components\":[{\"type\":14,\"divider\":false,\"spacing\":2},{\"type\":12,\"items\":[{\"media\":{\"url\":\"https://x.y/z.png\"}}]},{\"type\":13,\"file\":{\"url\":\"attachment://a.pdf\"}}],\"accent_color\":703487,\"spoiler\":true}"
  let assert Ok(value) = parse(wire)
  assert encode(value) == wire
}

pub fn a_collapsible_round_trips_test() {
  let wire =
    "{\"type\":24,\"items\":[{\"label\":\"Fixes\",\"description\":\"small\",\"expanded\":true,\"components\":[{\"type\":10,\"content\":\"a\"}]}]}"
  let assert Ok(value) = parse(wire)
  assert encode(value) == wire
}

pub fn an_overflow_menu_round_trips_test() {
  let wire =
    "{\"type\":1,\"components\":[{\"type\":25,\"groups\":[{\"label\":\"More\",\"components\":[{\"type\":26,\"custom_id\":\"kick\",\"label\":\"Kick\",\"style\":1},{\"type\":26,\"custom_id\":\"ban\",\"label\":\"Ban\",\"style\":2,\"description\":\"for good\"},{\"type\":26,\"label\":\"Docs\",\"style\":3,\"url\":\"https://x.y\"}]}]}]}"
  let assert Ok(value) = parse(wire)
  assert encode(value) == wire
}

pub fn received_media_keeps_its_size_and_sends_its_url_test() {
  let assert Ok(component.MediaGallery(items: [item], ..) as value) =
    parse(
      "{\"type\":12,\"id\":1,\"items\":[{\"media\":{\"url\":\"u\",\"proxy_url\":\"p\",\"width\":4,\"height\":3,\"content_type\":\"image/png\",\"attachment_id\":\"9\"}}]}",
    )
  assert item.media.dimensions
    == Some(attachment.Dimensions(width: 4, height: 3))
  assert item.media.attachment_id == Some(id.from_string("9"))
  assert encode(value)
    == "{\"type\":12,\"id\":1,\"items\":[{\"media\":{\"url\":\"u\"}}]}"
}

pub fn a_container_keeps_what_it_cannot_name_test() {
  let assert Ok(component.Container(
    components: [Error(Unreadable(type_: 99, ..)), Ok(text)],
    ..,
  )) =
    parse(
      "{\"type\":17,\"components\":[{\"type\":99},{\"type\":10,\"content\":\"a\"}]}",
    )
  assert text == component.text("a")
}

pub fn unknown_parts_are_sent_back_unchanged_test() {
  list.each(
    [
      "{\"type\":17,\"components\":[{\"a\":[1,2.5,null,true],\"type\":99}]}",
      "{\"type\":9,\"components\":[{\"type\":99}],\"accessory\":{\"type\":98}}",
      "{\"type\":14,\"divider\":true,\"spacing\":3}",
      "{\"type\":9,\"components\":[],\"accessory\":{\"type\":11,\"media\":{\"url\":\"u\"},\"size\":9}}",
      "{\"type\":1,\"components\":[{\"type\":25,\"groups\":[{\"components\":[{\"style\":7,\"type\":26}]}]}]}",
    ],
    fn(wire) {
      let assert Ok(value) = parse(wire)
      assert json.parse(encode(value), decode.dynamic)
        == json.parse(wire, decode.dynamic)
    },
  )
}

pub fn only_rows_of_buttons_and_selects_stay_off_v2_test() {
  let legacy =
    component.rows([
      component.button("a", "A"),
      component.select("b", UserSelect(default_users: [])),
    ])
  assert !component.needs_v2([])
  assert !component.needs_v2(list.map(legacy, Ok))
  assert component.needs_v2(list.map(
    list.append(legacy, [component.separator()]),
    Ok,
  ))
  assert component.needs_v2(list.map(
    component.rows([
      component.overflow_menu([
        component.menu_item("Kick", component.MenuAction("kick")),
      ]),
    ]),
    Ok,
  ))
}
