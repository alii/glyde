import gleam/json
import gleam/option.{None, Some}
import glyde/component
import glyde/modal

fn encoded(input: modal.Input) -> String {
  modal.new(custom_id: "f", title: "F", components: [modal.label("L", input)])
  |> modal.to_json
  |> json.to_string
}

fn labelled(input: String) -> String {
  "{\"custom_id\":\"f\",\"title\":\"F\",\"components\":[{\"type\":18,\"label\":\"L\",\"component\":"
  <> input
  <> "}]}"
}

pub fn text_between_inputs_is_a_text_display_test() {
  let form =
    modal.new(custom_id: "f", title: "F", components: [modal.text("Hello")])
  assert json.to_string(modal.to_json(form))
    == "{\"custom_id\":\"f\",\"title\":\"F\",\"components\":[{\"type\":10,\"content\":\"Hello\"}]}"
}

pub fn a_paragraph_is_style_two_test() {
  assert encoded(modal.TextInput(
      custom_id: "t",
      style: modal.Paragraph,
      required: True,
      min_length: Some(1),
      max_length: Some(9),
      value: Some("v"),
      placeholder: Some("p"),
    ))
    == labelled(
      "{\"type\":4,\"custom_id\":\"t\",\"style\":2,\"min_length\":1,\"max_length\":9,\"required\":true,\"value\":\"v\",\"placeholder\":\"p\"}",
    )
}

pub fn an_optional_select_writes_required_false_test() {
  assert encoded(
      modal.select("s", component.RoleSelect(default_roles: []))
      |> modal.optional
      |> modal.placeholder("Pick"),
    )
    == labelled(
      "{\"type\":6,\"custom_id\":\"s\",\"required\":false,\"placeholder\":\"Pick\"}",
    )
}

pub fn a_file_upload_can_filter_file_types_test() {
  assert encoded(
      modal.FileUpload(
        custom_id: "u",
        min_values: None,
        required: True,
        max_values: Some(3),
        file_types: ["image", ".pdf"],
      ),
    )
    == labelled(
      "{\"type\":19,\"custom_id\":\"u\",\"max_values\":3,\"required\":true,\"file_types\":[\"image\",\".pdf\"]}",
    )
}

pub fn the_choice_inputs_encode_test() {
  let options = [modal.choice(value: "a", label: "A")]
  let wire =
    "\"options\":[{\"value\":\"a\",\"label\":\"A\"}],\"required\":true}"
  assert encoded(modal.radio_group("r", options))
    == labelled("{\"type\":21,\"custom_id\":\"r\"," <> wire)
  assert encoded(modal.checkbox_group("c", options))
    == labelled("{\"type\":22,\"custom_id\":\"c\"," <> wire)
  assert encoded(modal.checkbox("b"))
    == labelled("{\"type\":23,\"custom_id\":\"b\"}")
}

pub fn a_color_picker_encodes_test() {
  assert encoded(modal.ColorPicker(
      custom_id: "c",
      required: True,
      default: Some(255),
    ))
    == labelled(
      "{\"type\":28,\"custom_id\":\"c\",\"required\":true,\"default\":255}",
    )
}
