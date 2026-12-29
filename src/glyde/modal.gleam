import gleam/json.{type Json}
import gleam/list
import gleam/option.{type Option, None, Some}
import glyde/component
import glyde/field.{type Field, Present}
import glyde/wire

pub type Modal {
  Modal(custom_id: String, title: String, components: List(ModalComponent))
}

pub type ModalComponent {
  Label(label: String, description: Option(String), input: Input)
  TextDisplay(content: String)
}

pub type Input {
  TextInput(
    custom_id: String,
    style: TextInputStyle,
    min_length: Option(Int),
    max_length: Option(Int),
    required: Bool,
    value: Option(String),
    placeholder: Option(String),
  )
  Select(
    custom_id: String,
    kind: component.SelectKind,
    placeholder: Option(String),
    min_values: Option(Int),
    max_values: Option(Int),
    required: Bool,
  )
  FileUpload(
    custom_id: String,
    min_values: Option(Int),
    max_values: Option(Int),
    required: Bool,
    file_types: List(String),
  )
  RadioGroup(custom_id: String, options: List(Choice), required: Bool)
  CheckboxGroup(
    custom_id: String,
    options: List(Choice),
    min_values: Option(Int),
    max_values: Option(Int),
    required: Bool,
  )
  Checkbox(custom_id: String, default: Bool)
  ColorPicker(custom_id: String, required: Bool, default: Option(Int))
}

pub type TextInputStyle {
  Short
  Paragraph
}

pub type Choice {
  Choice(
    value: String,
    label: String,
    description: Option(String),
    default: Bool,
  )
}

pub fn new(
  custom_id custom_id: String,
  title title: String,
  components components: List(ModalComponent),
) -> Modal {
  Modal(custom_id:, title:, components:)
}

pub fn label(label: String, input: Input) -> ModalComponent {
  Label(label:, description: None, input:)
}

pub fn text(content: String) -> ModalComponent {
  TextDisplay(content:)
}

pub fn short(custom_id: String) -> Input {
  text_input(custom_id, Short)
}

pub fn paragraph(custom_id: String) -> Input {
  text_input(custom_id, Paragraph)
}

fn text_input(custom_id: String, style: TextInputStyle) -> Input {
  TextInput(
    custom_id:,
    style:,
    min_length: None,
    max_length: None,
    required: True,
    value: None,
    placeholder: None,
  )
}

pub fn select(
  custom_id custom_id: String,
  kind kind: component.SelectKind,
) -> Input {
  Select(
    custom_id:,
    kind:,
    placeholder: None,
    min_values: None,
    max_values: None,
    required: True,
  )
}

pub fn file_upload(custom_id: String) -> Input {
  FileUpload(
    custom_id:,
    min_values: None,
    max_values: None,
    required: True,
    file_types: [],
  )
}

pub fn radio_group(
  custom_id custom_id: String,
  options options: List(Choice),
) -> Input {
  RadioGroup(custom_id:, options:, required: True)
}

pub fn checkbox_group(
  custom_id custom_id: String,
  options options: List(Choice),
) -> Input {
  CheckboxGroup(
    custom_id:,
    options:,
    min_values: None,
    max_values: None,
    required: True,
  )
}

pub fn checkbox(custom_id: String) -> Input {
  Checkbox(custom_id:, default: False)
}

pub fn color_picker(custom_id: String) -> Input {
  ColorPicker(custom_id:, required: True, default: None)
}

pub fn optional(input: Input) -> Input {
  case input {
    TextInput(..) -> TextInput(..input, required: False)
    Select(..) -> Select(..input, required: False)
    FileUpload(..) -> FileUpload(..input, required: False)
    RadioGroup(..) -> RadioGroup(..input, required: False)
    CheckboxGroup(..) -> CheckboxGroup(..input, required: False)
    ColorPicker(..) -> ColorPicker(..input, required: False)
    Checkbox(..) -> input
  }
}

pub fn placeholder(input: Input, text: String) -> Input {
  case input {
    TextInput(..) -> TextInput(..input, placeholder: Some(text))
    Select(..) -> Select(..input, placeholder: Some(text))
    FileUpload(..)
    | RadioGroup(..)
    | CheckboxGroup(..)
    | Checkbox(..)
    | ColorPicker(..) -> input
  }
}

pub fn description(component: ModalComponent, text: String) -> ModalComponent {
  case component {
    Label(..) -> Label(..component, description: Some(text))
    TextDisplay(..) -> component
  }
}

pub fn choice(value value: String, label label: String) -> Choice {
  Choice(value:, label:, description: None, default: False)
}

pub fn to_json(modal: Modal) -> Json {
  json.object([
    #("custom_id", json.string(modal.custom_id)),
    #("title", json.string(modal.title)),
    #("components", json.array(modal.components, component_to_json)),
  ])
}

fn component_to_json(value: ModalComponent) -> Json {
  case value {
    TextDisplay(content:) -> component.text_to_json(None, content)
    Label(label:, description:, input:) ->
      wire.object([
        type_entry(component.LabelType),
        #("label", Present(json.string(label))),
        #("description", wire.opt(description) |> wire.put(json.string)),
        #("component", Present(input_to_json(input))),
      ])
  }
}

fn type_entry(value: component.ComponentType) -> #(String, Field(Json)) {
  #("type", Present(json.int(component.component_type_to_int(value))))
}

fn required_entry(required: Bool) -> #(String, Field(Json)) {
  #("required", Present(json.bool(required)))
}

fn input_to_json(input: Input) -> Json {
  let #(type_, entries) = case input {
    TextInput(
      style:,
      min_length:,
      max_length:,
      required:,
      value:,
      placeholder:,
      ..,
    ) -> #(component.TextInputType, [
      #(
        "style",
        Present(
          json.int(case style {
            Short -> 1
            Paragraph -> 2
          }),
        ),
      ),
      #("min_length", wire.opt(min_length) |> wire.put(json.int)),
      #("max_length", wire.opt(max_length) |> wire.put(json.int)),
      required_entry(required),
      #("value", wire.opt(value) |> wire.put(json.string)),
      #("placeholder", wire.opt(placeholder) |> wire.put(json.string)),
    ])

    Select(kind:, placeholder:, min_values:, max_values:, required:, ..) -> #(
      component.select_type(kind),
      [
        required_entry(required),
        ..component.select_entries(kind, placeholder, min_values, max_values)
      ],
    )

    FileUpload(min_values:, max_values:, required:, file_types:, ..) -> #(
      component.FileUploadType,
      list.append(bounds(min_values, max_values), [
        required_entry(required),
        #("file_types", wire.opt_list(file_types) |> wire.put_list(json.string)),
      ]),
    )

    RadioGroup(options:, required:, ..) -> #(component.RadioGroupType, [
      #("options", Present(json.array(options, choice_to_json))),
      required_entry(required),
    ])

    CheckboxGroup(options:, min_values:, max_values:, required:, ..) -> #(
      component.CheckboxGroupType,
      [
        #("options", Present(json.array(options, choice_to_json))),
        required_entry(required),
        ..bounds(min_values, max_values)
      ],
    )

    Checkbox(default:, ..) -> #(component.CheckboxType, [
      #("default", wire.flag(default)),
    ])

    ColorPicker(required:, default:, ..) -> #(component.ColorPickerType, [
      required_entry(required),
      #("default", wire.opt(default) |> wire.put(json.int)),
    ])
  }
  wire.object([
    type_entry(type_),
    #("custom_id", Present(json.string(input.custom_id))),
    ..entries
  ])
}

fn bounds(
  min_values: Option(Int),
  max_values: Option(Int),
) -> List(#(String, Field(Json))) {
  [
    #("min_values", wire.opt(min_values) |> wire.put(json.int)),
    #("max_values", wire.opt(max_values) |> wire.put(json.int)),
  ]
}

fn choice_to_json(choice: Choice) -> Json {
  wire.object([
    #("value", Present(json.string(choice.value))),
    #("label", Present(json.string(choice.label))),
    #("description", wire.opt(choice.description) |> wire.put(json.string)),
    #("default", wire.flag(choice.default)),
  ])
}
