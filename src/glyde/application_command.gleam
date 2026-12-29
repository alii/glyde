import gleam/dict.{type Dict}
import gleam/dynamic/decode.{type Decoder}
import gleam/json.{type Json}
import gleam/list
import gleam/option.{type Option, None}
import gleam/result
import gleam/string
import glyde/api
import glyde/channel
import glyde/field.{type Field, Absent, Present}
import glyde/id
import glyde/permissions.{type Permissions}
import glyde/rest.{type Call}
import glyde/rest/body.{type Body}
import glyde/rest/query
import glyde/rest/seg
import glyde/unreadable.{type Readable}
import glyde/wire

pub type ApplicationCommand {
  ApplicationCommand(
    id: id.CommandId,
    type_: Result(ApplicationCommandType, Int),
    application_id: id.ApplicationId,
    guild_id: Option(id.GuildId),
    name: String,
    name_localizations: Option(Dict(String, String)),
    description: String,
    description_localizations: Option(Dict(String, String)),
    options: List(Readable(ApplicationCommandOption)),
    default_member_permissions: Option(permissions.Permissions),
    dm_permission: Option(Bool),
    nsfw: Bool,
    integration_types: List(Result(ApplicationIntegrationType, Int)),
    contexts: Option(List(Result(InteractionContextType, Int))),
    version: String,
    name_localized: Option(String),
    description_localized: Option(String),
  )
}

pub type ApplicationCommandType {
  ChatInput
  UserCommand
  MessageCommand
  PrimaryEntryPoint
}

pub type InteractionContextType {
  GuildContext
  BotDmContext
  PrivateChannelContext
}

pub type ApplicationIntegrationType {
  GuildInstall
  UserInstall
}

pub type ApplicationCommandOptionType {
  SubCommand
  SubCommandGroup
  StringOption
  IntegerOption
  BooleanOption
  UserOption
  ChannelOption
  RoleOption
  MentionableOption
  NumberOption
  AttachmentOption
}

pub type ApplicationCommandOption {
  ApplicationCommandOption(
    name: String,
    name_localizations: Option(Dict(String, String)),
    description: String,
    description_localizations: Option(Dict(String, String)),
    required: Bool,
    kind: OptionKind,
    name_localized: Option(String),
    description_localized: Option(String),
  )
}

pub type OptionKind {
  SubCommandKind(options: List(Readable(ApplicationCommandOption)))
  SubCommandGroupKind(options: List(Readable(ApplicationCommandOption)))
  StringKind(
    suggestions: Suggestions(String),
    min_length: Option(Int),
    max_length: Option(Int),
  )
  IntegerKind(suggestions: Suggestions(Int), min: Option(Int), max: Option(Int))
  NumberKind(
    suggestions: Suggestions(Float),
    min: Option(Float),
    max: Option(Float),
  )
  ChannelKind(channel_types: List(Result(channel.ChannelType, Int)))
  BooleanKind
  UserKind
  RoleKind
  MentionableKind
  AttachmentKind(file_types: List(String))
}

pub type Suggestions(v) {
  Choices(List(ApplicationCommandOptionChoice(v)))
  Autocomplete
  NoSuggestions
}

pub type ApplicationCommandOptionChoice(v) {
  ApplicationCommandOptionChoice(
    name: String,
    name_localizations: Option(Dict(String, String)),
    value: v,
  )
}

pub type ChoiceValue {
  StringChoice(String)
  IntChoice(Int)
  FloatChoice(Float)
}

pub fn option(
  name name: String,
  description description: String,
  kind kind: OptionKind,
) -> ApplicationCommandOption {
  ApplicationCommandOption(
    name:,
    name_localizations: None,
    description:,
    description_localizations: None,
    required: False,
    kind:,
    name_localized: None,
    description_localized: None,
  )
}

pub fn string_option(
  name name: String,
  description description: String,
) -> ApplicationCommandOption {
  option(
    name,
    description,
    StringKind(suggestions: NoSuggestions, min_length: None, max_length: None),
  )
}

pub fn integer_option(
  name name: String,
  description description: String,
) -> ApplicationCommandOption {
  option(
    name,
    description,
    IntegerKind(suggestions: NoSuggestions, min: None, max: None),
  )
}

pub fn number_option(
  name name: String,
  description description: String,
) -> ApplicationCommandOption {
  option(
    name,
    description,
    NumberKind(suggestions: NoSuggestions, min: None, max: None),
  )
}

pub fn boolean_option(
  name name: String,
  description description: String,
) -> ApplicationCommandOption {
  option(name, description, BooleanKind)
}

pub fn user_option(
  name name: String,
  description description: String,
) -> ApplicationCommandOption {
  option(name, description, UserKind)
}

pub fn channel_option(
  name name: String,
  description description: String,
) -> ApplicationCommandOption {
  option(name, description, ChannelKind(channel_types: []))
}

pub fn role_option(
  name name: String,
  description description: String,
) -> ApplicationCommandOption {
  option(name, description, RoleKind)
}

pub fn mentionable_option(
  name name: String,
  description description: String,
) -> ApplicationCommandOption {
  option(name, description, MentionableKind)
}

pub fn attachment_option(
  name name: String,
  description description: String,
) -> ApplicationCommandOption {
  option(name, description, AttachmentKind(file_types: []))
}

pub fn sub_command(
  name name: String,
  description description: String,
  options options: List(ApplicationCommandOption),
) -> ApplicationCommandOption {
  option(name, description, SubCommandKind(options: list.map(options, Ok)))
}

pub fn sub_command_group(
  name name: String,
  description description: String,
  options options: List(ApplicationCommandOption),
) -> ApplicationCommandOption {
  option(name, description, SubCommandGroupKind(options: list.map(options, Ok)))
}

pub fn command_type_from_int(
  value: Int,
) -> Result(ApplicationCommandType, Int) {
  case value {
    1 -> Ok(ChatInput)
    2 -> Ok(UserCommand)
    3 -> Ok(MessageCommand)
    4 -> Ok(PrimaryEntryPoint)
    unknown -> Error(unknown)
  }
}

pub fn command_type_to_int(value: ApplicationCommandType) -> Int {
  case value {
    ChatInput -> 1
    UserCommand -> 2
    MessageCommand -> 3
    PrimaryEntryPoint -> 4
  }
}

pub fn command_type_to_json(value: ApplicationCommandType) -> Json {
  json.int(command_type_to_int(value))
}

pub fn context_type_from_int(
  value: Int,
) -> Result(InteractionContextType, Int) {
  case value {
    0 -> Ok(GuildContext)
    1 -> Ok(BotDmContext)
    2 -> Ok(PrivateChannelContext)
    unknown -> Error(unknown)
  }
}

pub fn context_type_to_int(value: InteractionContextType) -> Int {
  case value {
    GuildContext -> 0
    BotDmContext -> 1
    PrivateChannelContext -> 2
  }
}

pub fn context_type_decoder() -> Decoder(Result(InteractionContextType, Int)) {
  wire.integer() |> decode.map(context_type_from_int)
}

pub fn context_type_to_json(value: InteractionContextType) -> Json {
  json.int(context_type_to_int(value))
}

pub fn integration_type_from_int(
  value: Int,
) -> Result(ApplicationIntegrationType, Int) {
  case value {
    0 -> Ok(GuildInstall)
    1 -> Ok(UserInstall)
    unknown -> Error(unknown)
  }
}

pub fn integration_type_to_int(value: ApplicationIntegrationType) -> Int {
  case value {
    GuildInstall -> 0
    UserInstall -> 1
  }
}

pub fn integration_type_decoder() -> Decoder(
  Result(ApplicationIntegrationType, Int),
) {
  wire.integer() |> decode.map(integration_type_from_int)
}

pub fn integration_type_to_json(value: ApplicationIntegrationType) -> Json {
  json.int(integration_type_to_int(value))
}

pub fn option_type_from_int(
  value: Int,
) -> Result(ApplicationCommandOptionType, Int) {
  case value {
    1 -> Ok(SubCommand)
    2 -> Ok(SubCommandGroup)
    3 -> Ok(StringOption)
    4 -> Ok(IntegerOption)
    5 -> Ok(BooleanOption)
    6 -> Ok(UserOption)
    7 -> Ok(ChannelOption)
    8 -> Ok(RoleOption)
    9 -> Ok(MentionableOption)
    10 -> Ok(NumberOption)
    11 -> Ok(AttachmentOption)
    unknown -> Error(unknown)
  }
}

pub fn option_type_to_int(value: ApplicationCommandOptionType) -> Int {
  case value {
    SubCommand -> 1
    SubCommandGroup -> 2
    StringOption -> 3
    IntegerOption -> 4
    BooleanOption -> 5
    UserOption -> 6
    ChannelOption -> 7
    RoleOption -> 8
    MentionableOption -> 9
    NumberOption -> 10
    AttachmentOption -> 11
  }
}

pub fn option_type_to_json(value: ApplicationCommandOptionType) -> Json {
  json.int(option_type_to_int(value))
}

pub fn choice_value_to_json(value: ChoiceValue) -> Json {
  case value {
    StringChoice(text) -> json.string(text)
    IntChoice(number) -> json.int(number)
    FloatChoice(number) -> json.float(number)
  }
}

fn localizations_decoder() -> Decoder(Dict(String, String)) {
  decode.dict(decode.string, decode.string)
}

pub fn choice_decoder(
  value: Decoder(v),
) -> Decoder(ApplicationCommandOptionChoice(v)) {
  use name <- decode.field("name", decode.string)
  use name_localizations <- wire.opt_field(
    "name_localizations",
    localizations_decoder(),
  )
  use value <- decode.field("value", value)
  decode.success(ApplicationCommandOptionChoice(
    name:,
    name_localizations:,
    value:,
  ))
}

pub fn option_decoder() -> Decoder(Readable(ApplicationCommandOption)) {
  use <- decode.recursive
  unreadable.decoder(known_option_decoder())
}

fn known_option_decoder() -> Decoder(Result(ApplicationCommandOption, Int)) {
  use declared <- decode.field("type", wire.integer())
  case option_type_from_int(declared) {
    Error(unknown) -> decode.success(Error(unknown))
    Ok(type_) -> {
      use name <- decode.field("name", decode.string)
      use name_localizations <- wire.opt_field(
        "name_localizations",
        localizations_decoder(),
      )
      use description <- wire.string_field("description", "")
      use description_localizations <- wire.opt_field(
        "description_localizations",
        localizations_decoder(),
      )
      use required <- wire.flag_field("required", False)
      use options <- wire.list_field("options", option_decoder())
      use channel_types <- wire.list_field(
        "channel_types",
        channel.channel_type_decoder(),
      )
      use file_types <- wire.list_field("file_types", decode.string)
      use min_length <- wire.opt_field("min_length", wire.integer())
      use max_length <- wire.opt_field("max_length", wire.integer())
      use autocomplete <- wire.flag_field("autocomplete", False)
      use name_localized <- wire.opt_field("name_localized", decode.string)
      use description_localized <- wire.opt_field(
        "description_localized",
        decode.string,
      )
      use kind <- decode.then(case type_ {
        SubCommand -> decode.success(SubCommandKind(options:))
        SubCommandGroup -> decode.success(SubCommandGroupKind(options:))
        StringOption -> {
          use suggestions <- suggestions_field(decode.string, autocomplete)
          decode.success(StringKind(suggestions:, min_length:, max_length:))
        }
        IntegerOption -> {
          use suggestions <- suggestions_field(wire.integer(), autocomplete)
          use min <- wire.opt_field("min_value", wire.integer())
          use max <- wire.opt_field("max_value", wire.integer())
          decode.success(IntegerKind(suggestions:, min:, max:))
        }
        NumberOption -> {
          use suggestions <- suggestions_field(wire.number(), autocomplete)
          use min <- wire.opt_field("min_value", wire.number())
          use max <- wire.opt_field("max_value", wire.number())
          decode.success(NumberKind(suggestions:, min:, max:))
        }
        ChannelOption -> decode.success(ChannelKind(channel_types:))
        BooleanOption -> decode.success(BooleanKind)
        UserOption -> decode.success(UserKind)
        RoleOption -> decode.success(RoleKind)
        MentionableOption -> decode.success(MentionableKind)
        AttachmentOption -> decode.success(AttachmentKind(file_types:))
      })
      decode.success(
        Ok(ApplicationCommandOption(
          name:,
          name_localizations:,
          description:,
          description_localizations:,
          required:,
          kind:,
          name_localized:,
          description_localized:,
        )),
      )
    }
  }
}

fn suggestions_field(
  value: Decoder(v),
  autocomplete: Bool,
  next: fn(Suggestions(v)) -> Decoder(a),
) -> Decoder(a) {
  use choices <- wire.list_field("choices", choice_decoder(value))
  next(case choices, autocomplete {
    [], False -> NoSuggestions
    [], True -> Autocomplete
    _, _ -> Choices(choices)
  })
}

pub fn decoder() -> Decoder(ApplicationCommand) {
  use id <- decode.field("id", id.decoder())
  use type_ <- wire.kind_or("type", command_type_from_int, ChatInput)
  use application_id <- decode.field("application_id", id.decoder())
  use guild_id <- wire.opt_field("guild_id", id.decoder())
  use name <- decode.field("name", decode.string)
  use name_localizations <- wire.opt_field(
    "name_localizations",
    localizations_decoder(),
  )
  use description <- wire.string_field("description", "")
  use description_localizations <- wire.opt_field(
    "description_localizations",
    localizations_decoder(),
  )
  use options <- wire.list_field("options", option_decoder())
  use default_member_permissions <- wire.opt_field(
    "default_member_permissions",
    permissions.decoder(),
  )
  use dm_permission <- wire.opt_field("dm_permission", decode.bool)
  use nsfw <- wire.flag_field("nsfw", False)
  use integration_types <- wire.list_field(
    "integration_types",
    integration_type_decoder(),
  )
  use contexts <- wire.opt_field(
    "contexts",
    decode.list(context_type_decoder()),
  )
  use version <- wire.string_field("version", "")
  use name_localized <- wire.opt_field("name_localized", decode.string)
  use description_localized <- wire.opt_field(
    "description_localized",
    decode.string,
  )
  decode.success(ApplicationCommand(
    id:,
    type_:,
    application_id:,
    guild_id:,
    name:,
    name_localizations:,
    description:,
    description_localizations:,
    options:,
    default_member_permissions:,
    dm_permission:,
    nsfw:,
    integration_types:,
    contexts:,
    version:,
    name_localized:,
    description_localized:,
  ))
}

pub fn choice_to_json(
  choice: ApplicationCommandOptionChoice(v),
  encode: fn(v) -> Json,
) -> Json {
  wire.object([
    #("name", wire.put(Present(choice.name), json.string)),
    #(
      "name_localizations",
      wire.put(wire.opt(choice.name_localizations), localizations_to_json),
    ),
    #("value", wire.put(Present(choice.value), encode)),
  ])
}

pub fn option_to_json(option: ApplicationCommandOption) -> Json {
  wire.object(
    list.flatten([
      [
        #(
          "type",
          wire.put(Present(option_kind_type(option.kind)), option_type_to_json),
        ),
        #("name", wire.put(Present(option.name), json.string)),
        #(
          "name_localizations",
          wire.put(wire.opt(option.name_localizations), localizations_to_json),
        ),
        #("description", wire.put(Present(option.description), json.string)),
        #(
          "description_localizations",
          wire.put(
            wire.opt(option.description_localizations),
            localizations_to_json,
          ),
        ),
        #("required", wire.put(Present(option.required), json.bool)),
      ],
      kind_entries(option.kind),
    ]),
  )
}

pub fn options_to_json(
  options: List(Readable(ApplicationCommandOption)),
) -> Json {
  json.array(required_first(options), unreadable.to_json(_, option_to_json))
}

fn required_first(
  options: List(Readable(ApplicationCommandOption)),
) -> List(Readable(ApplicationCommandOption)) {
  case result.all(options) {
    Error(..) -> options
    Ok(known) -> {
      let #(required, rest) =
        list.partition(known, fn(option) { option.required })
      list.map(list.append(required, rest), Ok)
    }
  }
}

pub fn option_kind_type(kind: OptionKind) -> ApplicationCommandOptionType {
  case kind {
    SubCommandKind(..) -> SubCommand
    SubCommandGroupKind(..) -> SubCommandGroup
    StringKind(..) -> StringOption
    IntegerKind(..) -> IntegerOption
    NumberKind(..) -> NumberOption
    ChannelKind(..) -> ChannelOption
    BooleanKind -> BooleanOption
    UserKind -> UserOption
    RoleKind -> RoleOption
    MentionableKind -> MentionableOption
    AttachmentKind(..) -> AttachmentOption
  }
}

fn kind_entries(kind: OptionKind) -> List(#(String, Field(Json))) {
  case kind {
    SubCommandKind(options:) | SubCommandGroupKind(options:) -> [
      #("options", wire.put(wire.opt_list(options), options_to_json)),
    ]

    StringKind(suggestions:, min_length:, max_length:) ->
      list.flatten([
        suggestion_entries(suggestions, json.string),
        [
          #("min_length", wire.put(wire.opt(min_length), json.int)),
          #("max_length", wire.put(wire.opt(max_length), json.int)),
        ],
      ])

    IntegerKind(suggestions:, min:, max:) ->
      list.flatten([
        suggestion_entries(suggestions, json.int),
        [
          #("min_value", wire.put(wire.opt(min), json.int)),
          #("max_value", wire.put(wire.opt(max), json.int)),
        ],
      ])

    NumberKind(suggestions:, min:, max:) ->
      list.flatten([
        suggestion_entries(suggestions, json.float),
        [
          #("min_value", wire.put(wire.opt(min), json.float)),
          #("max_value", wire.put(wire.opt(max), json.float)),
        ],
      ])

    ChannelKind(channel_types:) -> [
      #(
        "channel_types",
        wire.put_list(wire.opt_list(channel_types), wire.kind_json(
          _,
          channel.channel_type_to_int,
        )),
      ),
    ]

    AttachmentKind(file_types:) -> [
      #("file_types", wire.put_list(wire.opt_list(file_types), json.string)),
    ]

    BooleanKind | UserKind | RoleKind | MentionableKind -> []
  }
}

fn suggestion_entries(
  value: Suggestions(v),
  encode: fn(v) -> Json,
) -> List(#(String, Field(Json))) {
  case value {
    Choices(choices) -> [
      #(
        "choices",
        wire.put_list(wire.opt_list(choices), choice_to_json(_, encode)),
      ),
    ]
    Autocomplete -> [#("autocomplete", autocomplete_entry(True))]
    NoSuggestions -> []
  }
}

fn autocomplete_entry(value: Bool) -> Field(Json) {
  case value {
    True -> wire.put(Present(True), json.bool)
    False -> Absent
  }
}

pub fn localizations_to_json(entries: Dict(String, String)) -> Json {
  entries
  |> dict.to_list
  |> list.sort(fn(a, b) { string.compare(a.0, b.0) })
  |> list.map(fn(entry) { #(entry.0, json.string(entry.1)) })
  |> json.object
}

pub type CreateApplicationCommand {
  CreateApplicationCommand(
    kind: CreateKind,
    name: String,
    name_localizations: Dict(String, String),
    default_member_permissions: Option(Permissions),
    nsfw: Bool,
  )
}

pub type GlobalCommand {
  GlobalCommand(
    command: CreateApplicationCommand,
    integration_types: List(ApplicationIntegrationType),
    contexts: List(InteractionContextType),
  )
}

pub fn global(command: CreateApplicationCommand) -> GlobalCommand {
  GlobalCommand(command:, integration_types: [], contexts: [])
}

pub type CreateKind {
  AsChatInput(
    description: String,
    description_localizations: Dict(String, String),
    options: List(Readable(ApplicationCommandOption)),
  )
  AsUserCommand
  AsMessageCommand
}

pub fn new_chat_input(
  name name: String,
  description description: String,
) -> CreateApplicationCommand {
  chat_input(name:, description:, options: [])
}

pub fn chat_input(
  name name: String,
  description description: String,
  options options: List(ApplicationCommandOption),
) -> CreateApplicationCommand {
  new_command(
    name,
    AsChatInput(
      description:,
      description_localizations: dict.new(),
      options: list.map(options, Ok),
    ),
  )
}

pub fn new_user_command(name name: String) -> CreateApplicationCommand {
  new_command(name, AsUserCommand)
}

pub fn new_message_command(name name: String) -> CreateApplicationCommand {
  new_command(name, AsMessageCommand)
}

fn new_command(name: String, kind: CreateKind) -> CreateApplicationCommand {
  CreateApplicationCommand(
    kind:,
    name:,
    name_localizations: dict.new(),
    default_member_permissions: None,
    nsfw: False,
  )
}

pub fn global_to_json(command: GlobalCommand) -> Json {
  json.object(global_fields(command))
}

pub fn global_body(command: GlobalCommand) -> Body {
  body.json(global_fields(command))
}

pub fn guild_to_json(command: CreateApplicationCommand) -> Json {
  json.object(guild_fields(command))
}

pub fn guild_body(command: CreateApplicationCommand) -> Body {
  body.json(guild_fields(command))
}

pub fn bulk_global_body(commands: List(GlobalCommand)) -> Body {
  body.json_array(list.map(commands, global_to_json))
}

pub fn bulk_guild_body(commands: List(CreateApplicationCommand)) -> Body {
  body.json_array(list.map(commands, guild_to_json))
}

fn guild_fields(command: CreateApplicationCommand) -> List(#(String, Json)) {
  wire.entries(shared_fields(command))
}

fn global_fields(command: GlobalCommand) -> List(#(String, Json)) {
  wire.entries(
    list.flatten([
      shared_fields(command.command),
      [
        #(
          "integration_types",
          integrations(wire.opt_list(command.integration_types)),
        ),
        #("contexts", context_list(wire.opt_list(command.contexts))),
      ],
    ]),
  )
}

fn shared_fields(
  command: CreateApplicationCommand,
) -> List(#(String, Field(Json))) {
  list.flatten([
    [
      #("name", Present(json.string(command.name))),
      #("name_localizations", created_localizations(command.name_localizations)),
    ],
    kind_fields(command.kind),
    [
      #(
        "default_member_permissions",
        wire.put(
          wire.opt(command.default_member_permissions),
          permissions.to_json,
        ),
      ),
      #("type", Present(command_type(command.kind))),
      #("nsfw", wire.flag(command.nsfw)),
    ],
  ])
}

fn kind_fields(kind: CreateKind) -> List(#(String, Field(Json))) {
  case kind {
    AsChatInput(description:, description_localizations:, options:) -> [
      #("description", Present(json.string(description))),
      #(
        "description_localizations",
        created_localizations(description_localizations),
      ),
      #("options", wire.put(wire.opt_list(options), options_to_json)),
    ]
    AsUserCommand | AsMessageCommand -> []
  }
}

fn command_type(kind: CreateKind) -> Json {
  command_type_to_json(case kind {
    AsChatInput(..) -> ChatInput
    AsUserCommand -> UserCommand
    AsMessageCommand -> MessageCommand
  })
}

pub type EditApplicationCommand {
  EditApplicationCommand(
    name: Option(String),
    description: Option(String),
    options: Option(List(Readable(ApplicationCommandOption))),
    nsfw: Option(Bool),
    name_localizations: Field(Dict(String, String)),
    description_localizations: Field(Dict(String, String)),
    default_member_permissions: Field(Permissions),
  )
}

pub type EditGlobalCommand {
  EditGlobalCommand(
    command: EditApplicationCommand,
    integration_types: Option(List(ApplicationIntegrationType)),
    contexts: Field(List(InteractionContextType)),
  )
}

pub fn edit() -> EditApplicationCommand {
  EditApplicationCommand(
    name: None,
    description: None,
    options: None,
    nsfw: None,
    name_localizations: Absent,
    description_localizations: Absent,
    default_member_permissions: Absent,
  )
}

pub fn edit_global() -> EditGlobalCommand {
  EditGlobalCommand(command: edit(), integration_types: None, contexts: Absent)
}

pub fn edit_global_body(command: EditGlobalCommand) -> Body {
  body.json(
    wire.entries(
      list.flatten([
        shared_edit_fields(command.command),
        [
          #(
            "integration_types",
            integrations(wire.opt(command.integration_types)),
          ),
          #("contexts", context_list(command.contexts)),
        ],
      ]),
    ),
  )
}

pub fn edit_guild_body(command: EditApplicationCommand) -> Body {
  body.json(wire.entries(shared_edit_fields(command)))
}

fn shared_edit_fields(
  command: EditApplicationCommand,
) -> List(#(String, Field(Json))) {
  [
    #("name", wire.put(wire.opt(command.name), json.string)),
    #("name_localizations", localizations(command.name_localizations)),
    #("description", wire.put(wire.opt(command.description), json.string)),
    #(
      "description_localizations",
      localizations(command.description_localizations),
    ),
    #("options", wire.put(wire.opt(command.options), options_to_json)),
    #(
      "default_member_permissions",
      wire.put(command.default_member_permissions, permissions.to_json),
    ),
    #("nsfw", wire.put(wire.opt(command.nsfw), json.bool)),
  ]
}

fn localizations(value: Field(Dict(String, String))) -> Field(Json) {
  wire.put(value, localizations_to_json)
}

fn created_localizations(entries: Dict(String, String)) -> Field(Json) {
  localizations(case dict.is_empty(entries) {
    True -> Absent
    False -> Present(entries)
  })
}

fn integrations(value: Field(List(ApplicationIntegrationType))) -> Field(Json) {
  wire.put_list(value, integration_type_to_json)
}

fn context_list(value: Field(List(InteractionContextType))) -> Field(Json) {
  wire.put_list(value, context_type_to_json)
}

pub fn get_global_commands(
  api: api.Api,
  application: id.ApplicationId,
  with_localizations with_localizations: Bool,
) -> Result(List(ApplicationCommand), api.CallFailure) {
  api.execute(api, get_global_commands_call(application, with_localizations:))
}

pub fn get_global_commands_call(
  application: id.ApplicationId,
  with_localizations with_localizations: Bool,
) -> Call(List(ApplicationCommand)) {
  rest.get(global_at(application), rest.Decoded(decode.list(decoder())))
  |> rest.query(localizations_param(with_localizations))
}

pub fn create_global_command(
  api: api.Api,
  application: id.ApplicationId,
  create: GlobalCommand,
) -> Result(ApplicationCommand, api.CallFailure) {
  api.execute(api, create_global_command_call(application, create))
}

pub fn create_global_command_call(
  application: id.ApplicationId,
  create: GlobalCommand,
) -> Call(ApplicationCommand) {
  rest.post(
    global_at(application),
    global_body(create),
    rest.Decoded(decoder()),
  )
}

pub fn get_global_command(
  api: api.Api,
  application: id.ApplicationId,
  command_id: id.CommandId,
) -> Result(ApplicationCommand, api.CallFailure) {
  api.execute(api, get_global_command_call(application, command_id))
}

pub fn get_global_command_call(
  application: id.ApplicationId,
  command_id: id.CommandId,
) -> Call(ApplicationCommand) {
  rest.get(global_one_at(application, command_id), rest.Decoded(decoder()))
}

pub fn edit_global_command(
  api: api.Api,
  application: id.ApplicationId,
  command_id: id.CommandId,
  edit: EditGlobalCommand,
) -> Result(ApplicationCommand, api.CallFailure) {
  api.execute(api, edit_global_command_call(application, command_id, edit))
}

pub fn edit_global_command_call(
  application: id.ApplicationId,
  command_id: id.CommandId,
  edit: EditGlobalCommand,
) -> Call(ApplicationCommand) {
  rest.patch(
    global_one_at(application, command_id),
    edit_global_body(edit),
    rest.Decoded(decoder()),
  )
}

pub fn delete_global_command(
  api: api.Api,
  application: id.ApplicationId,
  command_id: id.CommandId,
) -> Result(Nil, api.CallFailure) {
  api.execute(api, delete_global_command_call(application, command_id))
}

pub fn delete_global_command_call(
  application: id.ApplicationId,
  command_id: id.CommandId,
) -> Call(Nil) {
  rest.delete(global_one_at(application, command_id), rest.NoContent(Nil))
}

pub fn set_global_commands(
  api: api.Api,
  application: id.ApplicationId,
  commands: List(GlobalCommand),
) -> Result(List(ApplicationCommand), api.CallFailure) {
  api.execute(api, set_global_commands_call(application, commands))
}

pub fn set_global_commands_call(
  application: id.ApplicationId,
  commands: List(GlobalCommand),
) -> Call(List(ApplicationCommand)) {
  rest.put(
    global_at(application),
    bulk_global_body(commands),
    rest.Decoded(decode.list(decoder())),
  )
}

pub fn get_guild_commands(
  api: api.Api,
  application: id.ApplicationId,
  guild: id.GuildId,
  with_localizations with_localizations: Bool,
) -> Result(List(ApplicationCommand), api.CallFailure) {
  api.execute(
    api,
    get_guild_commands_call(application, guild, with_localizations:),
  )
}

pub fn get_guild_commands_call(
  application: id.ApplicationId,
  guild: id.GuildId,
  with_localizations with_localizations: Bool,
) -> Call(List(ApplicationCommand)) {
  rest.get(guild_at(application, guild), rest.Decoded(decode.list(decoder())))
  |> rest.query(localizations_param(with_localizations))
}

pub fn create_guild_command(
  api: api.Api,
  application: id.ApplicationId,
  guild: id.GuildId,
  create: CreateApplicationCommand,
) -> Result(ApplicationCommand, api.CallFailure) {
  api.execute(api, create_guild_command_call(application, guild, create))
}

pub fn create_guild_command_call(
  application: id.ApplicationId,
  guild: id.GuildId,
  create: CreateApplicationCommand,
) -> Call(ApplicationCommand) {
  rest.post(
    guild_at(application, guild),
    guild_body(create),
    rest.Decoded(decoder()),
  )
}

pub fn get_guild_command(
  api: api.Api,
  application: id.ApplicationId,
  guild: id.GuildId,
  command_id: id.CommandId,
) -> Result(ApplicationCommand, api.CallFailure) {
  api.execute(api, get_guild_command_call(application, guild, command_id))
}

pub fn get_guild_command_call(
  application: id.ApplicationId,
  guild: id.GuildId,
  command_id: id.CommandId,
) -> Call(ApplicationCommand) {
  rest.get(
    guild_one_at(application, guild, command_id),
    rest.Decoded(decoder()),
  )
}

pub fn edit_guild_command(
  api: api.Api,
  application: id.ApplicationId,
  guild: id.GuildId,
  command_id: id.CommandId,
  edit: EditApplicationCommand,
) -> Result(ApplicationCommand, api.CallFailure) {
  api.execute(
    api,
    edit_guild_command_call(application, guild, command_id, edit),
  )
}

pub fn edit_guild_command_call(
  application: id.ApplicationId,
  guild: id.GuildId,
  command_id: id.CommandId,
  edit: EditApplicationCommand,
) -> Call(ApplicationCommand) {
  rest.patch(
    guild_one_at(application, guild, command_id),
    edit_guild_body(edit),
    rest.Decoded(decoder()),
  )
}

pub fn delete_guild_command(
  api: api.Api,
  application: id.ApplicationId,
  guild: id.GuildId,
  command_id: id.CommandId,
) -> Result(Nil, api.CallFailure) {
  api.execute(api, delete_guild_command_call(application, guild, command_id))
}

pub fn delete_guild_command_call(
  application: id.ApplicationId,
  guild: id.GuildId,
  command_id: id.CommandId,
) -> Call(Nil) {
  rest.delete(guild_one_at(application, guild, command_id), rest.NoContent(Nil))
}

pub fn set_guild_commands(
  api: api.Api,
  application: id.ApplicationId,
  guild: id.GuildId,
  commands: List(CreateApplicationCommand),
) -> Result(List(ApplicationCommand), api.CallFailure) {
  api.execute(api, set_guild_commands_call(application, guild, commands))
}

pub fn set_guild_commands_call(
  application: id.ApplicationId,
  guild: id.GuildId,
  commands: List(CreateApplicationCommand),
) -> Call(List(ApplicationCommand)) {
  rest.put(
    guild_at(application, guild),
    bulk_guild_body(commands),
    rest.Decoded(decode.list(decoder())),
  )
}

fn localizations_param(wanted: Bool) -> List(query.Param) {
  query.one("with_localizations", wanted, query.flag)
}

fn global_at(application: id.ApplicationId) -> List(seg.Seg) {
  [seg.lit("applications"), seg.id(application), seg.lit("commands")]
}

fn global_one_at(
  application: id.ApplicationId,
  command_id: id.CommandId,
) -> List(seg.Seg) {
  list.append(global_at(application), [seg.id(command_id)])
}

fn guild_at(application: id.ApplicationId, guild: id.GuildId) -> List(seg.Seg) {
  [
    seg.lit("applications"),
    seg.id(application),
    seg.lit("guilds"),
    seg.guild(guild),
    seg.lit("commands"),
  ]
}

fn guild_one_at(
  application: id.ApplicationId,
  guild: id.GuildId,
  command_id: id.CommandId,
) -> List(seg.Seg) {
  list.append(guild_at(application, guild), [seg.id(command_id)])
}
