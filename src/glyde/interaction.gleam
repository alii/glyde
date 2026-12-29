import gleam/dict.{type Dict}
import gleam/dynamic/decode.{type Decoder}
import gleam/int
import gleam/json.{type Json}
import gleam/list
import gleam/option.{type Option, None, Some}
import glyde/api
import glyde/application_command
import glyde/attachment
import glyde/channel
import glyde/component
import glyde/embed.{type Embed}
import glyde/field.{type Field, Absent, Present}
import glyde/flags
import glyde/id
import glyde/member
import glyde/mentions.{type AllowedMentions}
import glyde/message
import glyde/modal.{type Modal}
import glyde/permissions
import glyde/rest.{type Call}
import glyde/rest/body.{type Body}
import glyde/rest/query
import glyde/rest/seg
import glyde/role
import glyde/user
import glyde/webhook
import glyde/wire

pub opaque type InteractionToken {
  InteractionToken(reveal: fn() -> String)
}

pub fn interaction_token(raw: String) -> InteractionToken {
  InteractionToken(fn() { raw })
}

fn reveal_token(token: InteractionToken) -> String {
  token.reveal()
}

pub type Interaction {
  Interaction(
    id: id.InteractionId,
    application_id: id.ApplicationId,
    type_: InteractionType,
    data: InteractionData,
    guild: Option(InteractionGuild),
    guild_id: Option(id.GuildId),
    channel: Option(channel.Channel),
    channel_id: Option(id.ChannelId),
    member: Option(member.GuildMember),
    user: Option(user.User),
    token: InteractionToken,
    version: Int,
    message: Option(message.Message),
    app_permissions: Option(permissions.Effective),
    locale: Option(String),
    guild_locale: Option(String),
    authorizing_integration_owners: Dict(IntegrationOwnerKey, AuthorizingOwner),
    context: Option(application_command.InteractionContextType),
    attachment_size_limit: Option(Int),
  )
}

pub type InteractionGuild {
  InteractionGuild(id: id.GuildId, locale: String, features: List(String))
}

pub type IntegrationOwnerKey {
  KnownIntegration(application_command.ApplicationIntegrationType)
  UnparsedIntegrationKey(String)
}

pub type AuthorizingOwner {
  OwnedBy(String)
  NoOwner
}

pub type InteractionType {
  PingInteraction
  ApplicationCommandInteraction
  MessageComponentInteraction
  AutocompleteInteraction
  ModalSubmitInteraction
}

pub type InteractionData {
  CommandData(
    id: id.CommandId,
    name: String,
    type_: application_command.ApplicationCommandType,
    resolved: ResolvedData,
    options: List(InteractionOption),
    guild_id: Option(id.GuildId),
    target_id: Option(String),
  )

  AutocompleteData(
    id: id.CommandId,
    name: String,
    type_: application_command.ApplicationCommandType,
    options: List(InteractionOption),
    guild_id: Option(id.GuildId),
  )

  ComponentData(
    custom_id: String,
    submission: Option(ComponentSubmission),
    resolved: ResolvedData,
  )

  ModalData(
    custom_id: String,
    answers: Dict(String, ModalAnswer),
    resolved: ResolvedData,
  )

  NoData
}

pub type ModalAnswer {
  TextAnswer(String)
  SelectAnswer(ComponentSubmission)
  FilesAnswer(List(id.AttachmentId))
  RadioAnswer(Option(String))
  CheckboxesAnswer(List(String))
  CheckboxAnswer(Bool)
  ColorAnswer(Option(Int))
}

pub type ComponentSubmission {
  ButtonPress
  StringSelect(values: List(String))
  UserSelect(users: List(id.UserId))
  RoleSelect(roles: List(id.RoleId))
  MentionableSelect(mentions: List(Mentionable))
  ChannelSelect(channels: List(id.ChannelId))
  MenuItemPress
}

pub type Mentionable {
  MentionedUser(id: id.UserId)
  MentionedRole(id: id.RoleId)
}

pub type InteractionOption {
  InteractionOption(
    name: String,
    type_: Option(application_command.ApplicationCommandOptionType),
    value: OptionValue,
    options: List(InteractionOption),
    focused: Bool,
  )
}

pub type OptionValue {
  StringValue(String)
  IntValue(Int)
  FloatValue(Float)
  BoolValue(Bool)
  NoValue
}

pub type ResolvedData {
  ResolvedData(
    users: Dict(id.UserId, user.User),
    members: Dict(id.UserId, member.GuildMember),
    roles: Dict(id.RoleId, role.Role),
    channels: Dict(id.ChannelId, ResolvedChannel),
    messages: Dict(id.MessageId, message.Message),
    attachments: Dict(id.AttachmentId, attachment.Attachment),
  )
}

pub type ResolvedChannel {
  ResolvedChannel(
    id: id.ChannelId,
    type_: channel.ChannelType,
    name: Option(String),
    permissions: Option(permissions.Effective),
    app_permissions: Option(permissions.Effective),
    parent_id: Option(id.ChannelId),
    thread_metadata: Option(channel.ThreadMetadata),
  )
}

pub type InteractionCallbackResponse {
  InteractionCallbackResponse(
    interaction: InteractionCallback,
    resource: Option(InteractionCallbackResource),
  )
}

pub type InteractionCallback {
  InteractionCallback(
    id: id.InteractionId,
    type_: InteractionType,
    response_message_id: Option(id.MessageId),
    response_message_loading: Option(Bool),
    response_message_ephemeral: Option(Bool),
  )
}

pub type InteractionCallbackResource {
  InteractionCallbackResource(
    type_: InteractionCallbackType,
    message: Option(message.Message),
  )
}

pub type InteractionCallbackType {
  PongCallback
  ChannelMessageWithSourceCallback
  DeferredChannelMessageWithSourceCallback
  DeferredUpdateMessageCallback
  UpdateMessageCallback
  AutocompleteResultCallback
  ModalCallback
  PremiumRequiredCallback
  LaunchActivityCallback
}

pub fn interaction_type_from_int(value: Int) -> Option(InteractionType) {
  case value {
    1 -> Some(PingInteraction)
    2 -> Some(ApplicationCommandInteraction)
    3 -> Some(MessageComponentInteraction)
    4 -> Some(AutocompleteInteraction)
    5 -> Some(ModalSubmitInteraction)
    _ -> None
  }
}

pub fn interaction_type_to_int(value: InteractionType) -> Int {
  case value {
    PingInteraction -> 1
    ApplicationCommandInteraction -> 2
    MessageComponentInteraction -> 3
    AutocompleteInteraction -> 4
    ModalSubmitInteraction -> 5
  }
}

pub fn interaction_type_decoder() -> Decoder(InteractionType) {
  wire.strict(interaction_type_from_int, PingInteraction, "InteractionType")
}

pub fn interaction_type_to_json(value: InteractionType) -> Json {
  json.int(interaction_type_to_int(value))
}

pub fn callback_type_from_int(value: Int) -> Option(InteractionCallbackType) {
  case value {
    1 -> Some(PongCallback)
    4 -> Some(ChannelMessageWithSourceCallback)
    5 -> Some(DeferredChannelMessageWithSourceCallback)
    6 -> Some(DeferredUpdateMessageCallback)
    7 -> Some(UpdateMessageCallback)
    8 -> Some(AutocompleteResultCallback)
    9 -> Some(ModalCallback)
    10 -> Some(PremiumRequiredCallback)
    12 -> Some(LaunchActivityCallback)
    _ -> None
  }
}

pub fn callback_type_to_int(value: InteractionCallbackType) -> Int {
  case value {
    PongCallback -> 1
    ChannelMessageWithSourceCallback -> 4
    DeferredChannelMessageWithSourceCallback -> 5
    DeferredUpdateMessageCallback -> 6
    UpdateMessageCallback -> 7
    AutocompleteResultCallback -> 8
    ModalCallback -> 9
    PremiumRequiredCallback -> 10
    LaunchActivityCallback -> 12
  }
}

pub fn callback_type_decoder() -> Decoder(InteractionCallbackType) {
  wire.strict(callback_type_from_int, PongCallback, "InteractionCallbackType")
}

pub fn callback_type_to_json(value: InteractionCallbackType) -> Json {
  json.int(callback_type_to_int(value))
}

pub fn invoking_user(interaction: Interaction) -> Option(user.User) {
  case interaction.member {
    Some(who) -> who.user
    None -> interaction.user
  }
}

pub fn target_user_id(data: InteractionData) -> Option(id.UserId) {
  case data {
    CommandData(
      type_: application_command.UserCommand,
      target_id: Some(target),
      ..,
    ) -> Some(id.from_string(target))
    _ -> None
  }
}

pub fn target_message_id(data: InteractionData) -> Option(id.MessageId) {
  case data {
    CommandData(
      type_: application_command.MessageCommand,
      target_id: Some(target),
      ..,
    ) -> Some(id.from_string(target))
    _ -> None
  }
}

pub fn modal_answer(
  data: InteractionData,
  custom_id: String,
) -> Option(ModalAnswer) {
  case data {
    ModalData(answers:, ..) -> option.from_result(dict.get(answers, custom_id))
    _ -> None
  }
}

pub fn modal_text(data: InteractionData, custom_id: String) -> Option(String) {
  case modal_answer(data, custom_id) {
    Some(TextAnswer(text)) -> Some(text)
    _ -> None
  }
}

const no_authorizing_owner: String = "0"

fn authorizing_owner_decoder() -> Decoder(AuthorizingOwner) {
  use raw <- decode.map(decode.string)
  case raw == no_authorizing_owner {
    True -> NoOwner
    False -> OwnedBy(raw)
  }
}

fn integration_owner_key_decoder() -> Decoder(IntegrationOwnerKey) {
  use key <- decode.map(decode.string)
  case
    option.then(
      option.from_result(int.parse(key)),
      application_command.integration_type_from_int,
    )
  {
    Some(value) -> KnownIntegration(value)
    None -> UnparsedIntegrationKey(key)
  }
}

fn authorizing_owner(
  interaction: Interaction,
  install: application_command.ApplicationIntegrationType,
) -> Option(id.Id(k)) {
  case
    dict.get(
      interaction.authorizing_integration_owners,
      KnownIntegration(install),
    )
  {
    Ok(OwnedBy(owner)) -> Some(id.from_string(owner))
    _ -> None
  }
}

pub fn authorizing_guild_id(interaction: Interaction) -> Option(id.GuildId) {
  authorizing_owner(interaction, application_command.GuildInstall)
}

pub fn authorizing_user_id(interaction: Interaction) -> Option(id.UserId) {
  authorizing_owner(interaction, application_command.UserInstall)
}

pub fn empty_resolved() -> ResolvedData {
  ResolvedData(
    users: dict.new(),
    members: dict.new(),
    roles: dict.new(),
    channels: dict.new(),
    messages: dict.new(),
    attachments: dict.new(),
  )
}

pub fn interaction_guild_decoder() -> Decoder(InteractionGuild) {
  use id <- decode.field("id", id.decoder())
  use locale <- wire.string_field("locale", "")
  use features <- wire.list_field("features", decode.string)
  decode.success(InteractionGuild(id:, locale:, features:))
}

pub fn resolved_channel_decoder() -> Decoder(ResolvedChannel) {
  use id <- decode.field("id", id.decoder())
  use type_ <- wire.type_field(
    "type",
    channel.channel_type_from_int,
    channel.GuildText,
    "ChannelType",
  )
  use name <- wire.opt_field("name", decode.string)
  use perms <- wire.opt_field("permissions", permissions.effective_decoder())
  use app_permissions <- wire.opt_field(
    "app_permissions",
    permissions.effective_decoder(),
  )
  use parent_id <- wire.opt_field("parent_id", id.decoder())
  use thread_metadata <- wire.opt_field(
    "thread_metadata",
    channel.thread_metadata_decoder(),
  )
  decode.success(ResolvedChannel(
    id:,
    type_:,
    name:,
    permissions: perms,
    app_permissions:,
    parent_id:,
    thread_metadata:,
  ))
}

pub fn resolved_decoder() -> Decoder(ResolvedData) {
  use users <- wire.dict_field("users", id.decoder(), user.decoder())
  use members <- wire.dict_field("members", id.decoder(), member.decoder())
  use roles <- wire.dict_field("roles", id.decoder(), role.decoder())
  use channels <- wire.dict_field(
    "channels",
    id.decoder(),
    resolved_channel_decoder(),
  )
  use messages <- wire.dict_field("messages", id.decoder(), message.decoder())
  use attachments <- wire.dict_field(
    "attachments",
    id.decoder(),
    attachment.decoder(),
  )
  decode.success(ResolvedData(
    users:,
    members:,
    roles:,
    channels:,
    messages:,
    attachments:,
  ))
}

fn option_value_decoder(
  option_type: Option(application_command.ApplicationCommandOptionType),
) -> Decoder(OptionValue) {
  case option_type {
    Some(application_command.SubCommand)
    | Some(application_command.SubCommandGroup) -> decode.success(NoValue)
    Some(application_command.IntegerOption) ->
      decode.one_of(wire.integer() |> decode.map(IntValue), [
        wire.number() |> decode.map(FloatValue),
        decode.string |> decode.map(StringValue),
        decode.success(NoValue),
      ])
    Some(application_command.BooleanOption) ->
      decode.one_of(decode.bool |> decode.map(BoolValue), [
        decode.string |> decode.map(StringValue),
        decode.success(NoValue),
      ])
    Some(application_command.NumberOption) ->
      decode.one_of(wire.number() |> decode.map(FloatValue), [
        decode.string |> decode.map(StringValue),
        decode.success(NoValue),
      ])
    _ ->
      decode.one_of(decode.string |> decode.map(StringValue), [
        decode.bool |> decode.map(BoolValue),
        wire.integer() |> decode.map(IntValue),
        wire.number() |> decode.map(FloatValue),
        decode.success(NoValue),
      ])
  }
}

pub fn option_decoder() -> Decoder(InteractionOption) {
  use <- decode.recursive
  use name <- decode.field("name", decode.string)
  use declared <- decode.field("type", wire.integer())
  let type_ = application_command.option_type_from_int(declared)
  use value <- decode.optional_field(
    "value",
    NoValue,
    option_value_decoder(type_),
  )
  use options <- wire.list_field("options", option_decoder())
  use focused <- wire.flag_field("focused", False)
  decode.success(InteractionOption(name:, type_:, value:, options:, focused:))
}

pub fn data_decoder(
  interaction_type: InteractionType,
) -> Decoder(InteractionData) {
  case interaction_type {
    ApplicationCommandInteraction -> command_data_decoder()
    MessageComponentInteraction -> component_data_decoder()
    AutocompleteInteraction -> autocomplete_data_decoder()
    ModalSubmitInteraction -> modal_data_decoder()
    PingInteraction -> decode.success(NoData)
  }
}

fn command_data_decoder() -> Decoder(InteractionData) {
  use id <- decode.field("id", id.decoder())
  use name <- wire.string_field("name", "")
  use type_ <- wire.type_or(
    "type",
    application_command.command_type_from_int,
    application_command.ChatInput,
    "ApplicationCommandType",
  )
  use resolved <- wire.defaulted_field(
    "resolved",
    resolved_decoder(),
    empty_resolved(),
  )
  use options <- wire.list_field("options", option_decoder())
  use guild_id <- wire.opt_field("guild_id", id.decoder())
  use target_id <- wire.opt_field("target_id", decode.string)
  decode.success(CommandData(
    id:,
    name:,
    type_:,
    resolved:,
    options:,
    guild_id:,
    target_id:,
  ))
}

fn autocomplete_data_decoder() -> Decoder(InteractionData) {
  use id <- decode.field("id", id.decoder())
  use name <- wire.string_field("name", "")
  use type_ <- wire.type_or(
    "type",
    application_command.command_type_from_int,
    application_command.ChatInput,
    "ApplicationCommandType",
  )
  use options <- wire.list_field("options", option_decoder())
  use guild_id <- wire.opt_field("guild_id", id.decoder())
  decode.success(AutocompleteData(id:, name:, type_:, options:, guild_id:))
}

fn component_data_decoder() -> Decoder(InteractionData) {
  use custom_id <- wire.string_field("custom_id", "")
  use component_type <- wire.int_field("component_type", 0)
  use values <- wire.list_field("values", decode.string)
  use resolved <- wire.defaulted_field(
    "resolved",
    resolved_decoder(),
    empty_resolved(),
  )
  decode.success(ComponentData(
    custom_id:,
    submission: submission(
      component.component_type_from_int(component_type),
      values,
      resolved,
    ),
    resolved:,
  ))
}

fn modal_data_decoder() -> Decoder(InteractionData) {
  use custom_id <- wire.string_field("custom_id", "")
  use resolved <- wire.defaulted_field(
    "resolved",
    resolved_decoder(),
    empty_resolved(),
  )
  use answers <- wire.list_field("components", modal_entry_decoder(resolved))
  decode.success(ModalData(
    custom_id:,
    answers: dict.from_list(list.flatten(answers)),
    resolved:,
  ))
}

fn modal_entry_decoder(
  resolved: ResolvedData,
) -> Decoder(List(#(String, ModalAnswer))) {
  use type_ <- decode.field("type", wire.integer())
  case component.component_type_from_int(type_) {
    Some(component.LabelType) -> {
      use answer <- decode.field("component", modal_answer_decoder(resolved))
      decode.success(option.values([answer]))
    }
    Some(component.ActionRowType) -> {
      use answers <- wire.known_list_field(
        "components",
        modal_answer_decoder(resolved),
      )
      decode.success(answers)
    }
    _ -> decode.success([])
  }
}

fn modal_answer_decoder(
  resolved: ResolvedData,
) -> Decoder(Option(#(String, ModalAnswer))) {
  use type_ <- decode.field("type", wire.integer())
  use custom_id <- wire.string_field("custom_id", "")
  let type_ = component.component_type_from_int(type_)
  use answer <- decode.map(case type_ {
    Some(component.TextInputType) -> {
      use value <- wire.string_field("value", "")
      decode.success(Some(TextAnswer(value)))
    }
    Some(component.FileUploadType) -> {
      use files <- wire.list_field("values", id.decoder())
      decode.success(Some(FilesAnswer(files)))
    }
    Some(component.RadioGroupType) -> {
      use value <- wire.opt_field("value", decode.string)
      decode.success(Some(RadioAnswer(value)))
    }
    Some(component.CheckboxGroupType) -> {
      use values <- wire.list_field("values", decode.string)
      decode.success(Some(CheckboxesAnswer(values)))
    }
    Some(component.CheckboxType) -> {
      use value <- wire.flag_field("value", False)
      decode.success(Some(CheckboxAnswer(value)))
    }
    Some(component.ColorPickerType) -> {
      use value <- wire.opt_field("value", wire.integer())
      decode.success(Some(ColorAnswer(value)))
    }
    Some(component.StringSelectType)
    | Some(component.UserSelectType)
    | Some(component.RoleSelectType)
    | Some(component.MentionableSelectType)
    | Some(component.ChannelSelectType) -> {
      use values <- wire.list_field("values", decode.string)
      decode.success(option.map(
        submission(type_, values, resolved),
        SelectAnswer,
      ))
    }
    _ -> decode.success(None)
  })
  option.map(answer, fn(answer) { #(custom_id, answer) })
}

fn submission(
  component_type: Option(component.ComponentType),
  values: List(String),
  resolved: ResolvedData,
) -> Option(ComponentSubmission) {
  case component_type {
    Some(component.ButtonType) -> Some(ButtonPress)
    Some(component.StringSelectType) -> Some(StringSelect(values:))
    Some(component.UserSelectType) ->
      Some(UserSelect(users: list.map(values, id.from_string)))
    Some(component.RoleSelectType) ->
      Some(RoleSelect(roles: list.map(values, id.from_string)))
    Some(component.MentionableSelectType) ->
      Some(
        MentionableSelect(
          mentions: list.filter_map(values, fn(raw) {
            option.to_result(mentionable(raw, resolved), Nil)
          }),
        ),
      )
    Some(component.ChannelSelectType) ->
      Some(ChannelSelect(channels: list.map(values, id.from_string)))
    Some(component.MenuActionItemType) -> Some(MenuItemPress)
    _ -> None
  }
}

fn mentionable(raw: String, resolved: ResolvedData) -> Option(Mentionable) {
  case
    dict.has_key(resolved.roles, id.from_string(raw)),
    dict.has_key(resolved.users, id.from_string(raw))
    || dict.has_key(resolved.members, id.from_string(raw))
  {
    True, _ -> Some(MentionedRole(id.from_string(raw)))
    False, True -> Some(MentionedUser(id.from_string(raw)))
    False, False -> None
  }
}

pub fn decoder() -> Decoder(Interaction) {
  use id <- decode.field("id", id.decoder())
  use application_id <- decode.field("application_id", id.decoder())
  use type_ <- decode.field("type", interaction_type_decoder())
  use data <- wire.defaulted_field("data", data_decoder(type_), NoData)
  use guild <- wire.opt_field("guild", interaction_guild_decoder())
  use guild_id <- wire.opt_field("guild_id", id.decoder())
  use channel <- wire.opt_field("channel", channel.decoder())
  use channel_id <- wire.opt_field("channel_id", id.decoder())
  use member <- wire.opt_field("member", member.decoder())
  use user <- wire.opt_field("user", user.decoder())
  use token <- decode.field(
    "token",
    decode.string |> decode.map(interaction_token),
  )
  use version <- wire.int_field("version", 1)
  use message <- wire.opt_field("message", message.decoder())
  use app_permissions <- wire.opt_field(
    "app_permissions",
    permissions.effective_decoder(),
  )
  use locale <- wire.opt_field("locale", decode.string)
  use guild_locale <- wire.opt_field("guild_locale", decode.string)
  use owners <- wire.dict_field(
    "authorizing_integration_owners",
    integration_owner_key_decoder(),
    authorizing_owner_decoder(),
  )
  use context <- wire.known_field(
    "context",
    application_command.context_type_from_int,
  )
  use attachment_size_limit <- wire.opt_field(
    "attachment_size_limit",
    wire.integer(),
  )
  decode.success(Interaction(
    id:,
    application_id:,
    type_:,
    data:,
    guild:,
    guild_id:,
    channel:,
    channel_id:,
    member:,
    user:,
    token:,
    version:,
    message:,
    app_permissions:,
    locale:,
    guild_locale:,
    authorizing_integration_owners: owners,
    context:,
    attachment_size_limit:,
  ))
}

pub fn callback_decoder() -> Decoder(InteractionCallback) {
  use id <- decode.field("id", id.decoder())
  use type_ <- decode.field("type", interaction_type_decoder())
  use response_message_id <- wire.opt_field("response_message_id", id.decoder())
  use response_message_loading <- wire.opt_field(
    "response_message_loading",
    decode.bool,
  )
  use response_message_ephemeral <- wire.opt_field(
    "response_message_ephemeral",
    decode.bool,
  )
  decode.success(InteractionCallback(
    id:,
    type_:,
    response_message_id:,
    response_message_loading:,
    response_message_ephemeral:,
  ))
}

pub fn callback_resource_decoder() -> Decoder(InteractionCallbackResource) {
  use type_ <- decode.field("type", callback_type_decoder())
  use message <- wire.opt_field("message", message.decoder())
  decode.success(InteractionCallbackResource(type_:, message:))
}

pub fn callback_response_decoder() -> Decoder(InteractionCallbackResponse) {
  use interaction <- decode.field("interaction", callback_decoder())
  use resource <- wire.opt_field("resource", callback_resource_decoder())
  decode.success(InteractionCallbackResponse(interaction:, resource:))
}

pub fn find_option(
  options: List(InteractionOption),
  name: String,
) -> Option(InteractionOption) {
  let #(_path, leaves) = subcommand_path(options)
  list.find(leaves, fn(option) { option.name == name })
  |> option.from_result
}

fn value_of(
  options: List(InteractionOption),
  name: String,
) -> Option(OptionValue) {
  option.map(find_option(options, name), fn(found) { found.value })
}

pub fn string_option(
  options: List(InteractionOption),
  name: String,
) -> Option(String) {
  case value_of(options, name) {
    Some(StringValue(value)) -> Some(value)
    _ -> None
  }
}

pub fn int_option(
  options: List(InteractionOption),
  name: String,
) -> Option(Int) {
  case value_of(options, name) {
    Some(IntValue(value)) -> Some(value)
    _ -> None
  }
}

pub fn float_option(
  options: List(InteractionOption),
  name: String,
) -> Option(Float) {
  case value_of(options, name) {
    Some(FloatValue(value)) -> Some(value)
    _ -> None
  }
}

pub fn bool_option(
  options: List(InteractionOption),
  name: String,
) -> Option(Bool) {
  case value_of(options, name) {
    Some(BoolValue(value)) -> Some(value)
    _ -> None
  }
}

fn id_option(
  options: List(InteractionOption),
  name: String,
  accepting accepting: application_command.ApplicationCommandOptionType,
) -> Option(id.Id(k)) {
  case find_option(options, name) {
    Some(InteractionOption(type_:, value: StringValue(raw), ..)) ->
      case type_ == Some(accepting) {
        True -> Some(id.from_string(raw))
        False -> None
      }
    _ -> None
  }
}

pub fn user_option(
  options: List(InteractionOption),
  name: String,
) -> Option(id.UserId) {
  id_option(options, name, accepting: application_command.UserOption)
}

pub fn channel_option(
  options: List(InteractionOption),
  name: String,
) -> Option(id.ChannelId) {
  id_option(options, name, accepting: application_command.ChannelOption)
}

pub fn role_option(
  options: List(InteractionOption),
  name: String,
) -> Option(id.RoleId) {
  id_option(options, name, accepting: application_command.RoleOption)
}

pub fn attachment_option(
  options: List(InteractionOption),
  name: String,
) -> Option(id.AttachmentId) {
  id_option(options, name, accepting: application_command.AttachmentOption)
}

pub fn mentionable_option(
  options: List(InteractionOption),
  name: String,
  resolved: ResolvedData,
) -> Option(Mentionable) {
  case find_option(options, name) {
    Some(InteractionOption(
      type_: Some(application_command.MentionableOption),
      value: StringValue(raw),
      ..,
    )) -> mentionable(raw, resolved)
    _ -> None
  }
}

pub fn focused_option(
  options: List(InteractionOption),
) -> Option(InteractionOption) {
  case options {
    [] -> None
    [first, ..rest] ->
      case first.focused {
        True -> Some(first)
        False ->
          focused_option(first.options)
          |> option.lazy_or(fn() { focused_option(rest) })
      }
  }
}

pub fn subcommand_path(
  options: List(InteractionOption),
) -> #(List(String), List(InteractionOption)) {
  case list.find(options, is_subcommand_like) {
    Ok(sub) -> {
      let #(deeper, leaves) = subcommand_path(sub.options)
      #([sub.name, ..deeper], leaves)
    }
    Error(Nil) -> #([], options)
  }
}

fn is_subcommand_like(option: InteractionOption) -> Bool {
  case option.type_ {
    Some(application_command.SubCommand)
    | Some(application_command.SubCommandGroup) -> True
    _ -> False
  }
}

pub const initial_response_ms: Int = 3000

pub fn remaining_response_budget_ms(
  interaction: Interaction,
  now_ms now_ms: Int,
) -> Int {
  case id.created_at_ms(interaction.id) {
    Ok(created) -> int.max(0, created + initial_response_ms - now_ms)
    Error(Nil) -> 0
  }
}

pub type InteractionResponse {
  Pong

  ChannelMessageWithSource(MessageCallbackData)

  DeferredChannelMessageWithSource(ephemeral: Bool)

  DeferredUpdateMessage

  UpdateMessage(message.Edit)

  AutocompleteResult(
    choices: List(
      application_command.ApplicationCommandOptionChoice(
        application_command.ChoiceValue,
      ),
    ),
  )

  ShowModal(Modal)
}

pub type MessageCallbackData {
  MessageCallbackData(
    content: Option(String),
    tts: Bool,
    embeds: List(Embed),
    components: List(component.Component),
    files: List(attachment.File),
    allowed_mentions: Option(AllowedMentions),
    flags: message.MessageFlags,
  )
}

pub fn message_data() -> MessageCallbackData {
  MessageCallbackData(
    content: None,
    tts: False,
    embeds: [],
    components: [],
    files: [],
    allowed_mentions: None,
    flags: message.no_flags,
  )
}

pub fn text(content: String) -> MessageCallbackData {
  MessageCallbackData(..message_data(), content: Some(content))
}

pub fn ephemeral(data: MessageCallbackData) -> MessageCallbackData {
  MessageCallbackData(
    ..data,
    flags: message.with_flag(data.flags, message.Ephemeral),
  )
}

pub fn update_data(mentions: AllowedMentions) -> message.Edit {
  message.new_edit(mentions)
}

pub fn from_draft(draft: message.Draft) -> MessageCallbackData {
  MessageCallbackData(
    content: draft.content,
    tts: draft.tts,
    embeds: draft.embeds,
    components: draft.components,
    files: draft.files,
    allowed_mentions: draft.allowed_mentions,
    flags: draft.flags,
  )
}

pub fn response_to_json(response: InteractionResponse) -> Json {
  json.object(response_fields(response))
}

pub fn response_body(response: InteractionResponse) -> Body {
  case response_files(response) {
    [] -> body.json(response_fields(response))
    files ->
      body.Finished(
        payload: response_to_json(response),
        files: attachment.parts(files),
      )
  }
}

fn response_fields(response: InteractionResponse) -> List(#(String, Json)) {
  wire.entries([
    #("type", Present(callback_type_to_json(callback_type(response)))),
    #("data", data(response)),
  ])
}

pub fn callback_type(response: InteractionResponse) -> InteractionCallbackType {
  case response {
    Pong -> PongCallback
    ChannelMessageWithSource(_) -> ChannelMessageWithSourceCallback
    DeferredChannelMessageWithSource(_) ->
      DeferredChannelMessageWithSourceCallback
    DeferredUpdateMessage -> DeferredUpdateMessageCallback
    UpdateMessage(_) -> UpdateMessageCallback
    AutocompleteResult(_) -> AutocompleteResultCallback
    ShowModal(_) -> ModalCallback
  }
}

pub fn response_files(response: InteractionResponse) -> List(attachment.File) {
  case response {
    ChannelMessageWithSource(data) -> data.files
    UpdateMessage(data) -> message.edit_files(data)
    Pong
    | DeferredChannelMessageWithSource(_)
    | DeferredUpdateMessage
    | AutocompleteResult(_)
    | ShowModal(_) -> []
  }
}

pub fn message_data_to_json(data: MessageCallbackData) -> Json {
  wire.object(message_data_entries(data))
}

pub fn update_data_to_json(data: message.Edit) -> Json {
  wire.object(message.edit_entries(data))
}

fn data(response: InteractionResponse) -> Field(Json) {
  case response {
    Pong | DeferredUpdateMessage -> Absent

    ChannelMessageWithSource(data) -> Present(message_data_to_json(data))

    DeferredChannelMessageWithSource(True) ->
      Present(
        json.object([
          #(
            "flags",
            flags.to_json(message.message_flags(of: [message.Ephemeral])),
          ),
        ]),
      )
    DeferredChannelMessageWithSource(False) -> Absent

    UpdateMessage(data) -> Present(update_data_to_json(data))

    ShowModal(form) -> Present(modal.to_json(form))

    AutocompleteResult(choices:) ->
      Present(
        json.object([
          #(
            "choices",
            json.array(choices, application_command.choice_to_json(
              _,
              application_command.choice_value_to_json,
            )),
          ),
        ]),
      )
  }
}

fn message_data_entries(
  data: MessageCallbackData,
) -> List(#(String, Field(Json))) {
  [
    #("tts", wire.flag(data.tts)),
    #("content", wire.put(wire.opt(data.content), json.string)),
    #("embeds", wire.put_list(wire.opt_list(data.embeds), embed.to_json)),
    #(
      "allowed_mentions",
      wire.put(wire.opt(data.allowed_mentions), mentions.to_json),
    ),
    #(
      "flags",
      message.flags_field(message.flags_for(data.flags, data.components)),
    ),
    #(
      "components",
      wire.put_list(wire.opt_list(data.components), component.to_json),
    ),
    #("attachments", attachment.new_attachments_field(data.files)),
  ]
}

pub opaque type Responder {
  Responder(
    interaction: id.InteractionId,
    application: id.ApplicationId,
    token: InteractionToken,
  )
}

pub fn responding_to(interaction: Interaction) -> Responder {
  Responder(
    interaction: interaction.id,
    application: interaction.application_id,
    token: interaction.token,
  )
}

pub fn responder(
  interaction interaction: id.InteractionId,
  application application: id.ApplicationId,
  token token: InteractionToken,
) -> Responder {
  Responder(interaction:, application:, token:)
}

pub fn callback(
  api: api.Api,
  responder: Responder,
  response: InteractionResponse,
) -> Result(Nil, api.CallFailure) {
  api.execute(api, callback_call(responder, response))
}

pub fn callback_call(
  responder: Responder,
  response: InteractionResponse,
) -> Call(Nil) {
  rest.post(
    callback_at(responder),
    response_body(response),
    rest.NoContent(Nil),
  )
}

pub fn callback_with_response(
  api: api.Api,
  responder: Responder,
  response: InteractionResponse,
) -> Result(InteractionCallbackResponse, api.CallFailure) {
  api.execute(api, callback_with_response_call(responder, response))
}

pub fn callback_with_response_call(
  responder: Responder,
  response: InteractionResponse,
) -> Call(InteractionCallbackResponse) {
  rest.post(
    callback_at(responder),
    response_body(response),
    rest.Decoded(callback_response_decoder()),
  )
  |> rest.query(query.one("with_response", True, query.flag))
}

pub fn get_original_response(
  api: api.Api,
  responder: Responder,
) -> Result(message.Message, api.CallFailure) {
  api.execute(api, get_original_response_call(responder))
}

pub fn get_original_response_call(
  responder: Responder,
) -> Call(message.Message) {
  webhook.get_original_message_call(as_webhook(responder), thread: None)
}

pub fn edit_original_response(
  api: api.Api,
  responder: Responder,
  body: Body,
) -> Result(message.Message, api.CallFailure) {
  api.execute(api, edit_original_response_call(responder, body))
}

pub fn edit_original_response_call(
  responder: Responder,
  body: Body,
) -> Call(message.Message) {
  webhook.edit_original_message_call(as_webhook(responder), body, thread: None)
}

pub fn delete_original_response(
  api: api.Api,
  responder: Responder,
) -> Result(Nil, api.CallFailure) {
  api.execute(api, delete_original_response_call(responder))
}

pub fn delete_original_response_call(responder: Responder) -> Call(Nil) {
  webhook.delete_original_message_call(as_webhook(responder), thread: None)
}

pub fn create_followup(
  api: api.Api,
  responder: Responder,
  body: Body,
) -> Result(message.Message, api.CallFailure) {
  api.execute(api, create_followup_call(responder, body))
}

pub fn create_followup_call(
  responder: Responder,
  body: Body,
) -> Call(message.Message) {
  webhook.execute_and_wait_call(as_webhook(responder), body, thread: None)
}

pub fn get_followup(
  api: api.Api,
  responder: Responder,
  message: id.MessageId,
) -> Result(message.Message, api.CallFailure) {
  api.execute(api, get_followup_call(responder, message))
}

pub fn get_followup_call(
  responder: Responder,
  message: id.MessageId,
) -> Call(message.Message) {
  webhook.get_message_call(as_webhook(responder), message, thread: None)
}

pub fn edit_followup(
  api: api.Api,
  responder: Responder,
  message: id.MessageId,
  body: Body,
) -> Result(message.Message, api.CallFailure) {
  api.execute(api, edit_followup_call(responder, message, body))
}

pub fn edit_followup_call(
  responder: Responder,
  message: id.MessageId,
  body: Body,
) -> Call(message.Message) {
  webhook.edit_message_call(as_webhook(responder), message, body, thread: None)
}

pub fn delete_followup(
  api: api.Api,
  responder: Responder,
  message: id.MessageId,
) -> Result(Nil, api.CallFailure) {
  api.execute(api, delete_followup_call(responder, message))
}

pub fn delete_followup_call(
  responder: Responder,
  message: id.MessageId,
) -> Call(Nil) {
  webhook.delete_message_call(as_webhook(responder), message, thread: None)
}

pub fn respond(
  api: api.Api,
  interaction: Interaction,
  draft: message.Draft,
) -> Result(Nil, api.CallFailure) {
  api.execute(api, respond_call(interaction, draft))
}

pub fn respond_call(
  interaction: Interaction,
  draft: message.Draft,
) -> Call(Nil) {
  callback_call(
    responding_to(interaction),
    ChannelMessageWithSource(from_draft(draft)),
  )
}

pub fn defer(
  api: api.Api,
  interaction: Interaction,
) -> Result(Nil, api.CallFailure) {
  api.execute(api, defer_call(interaction))
}

pub fn defer_call(interaction: Interaction) -> Call(Nil) {
  callback_call(
    responding_to(interaction),
    DeferredChannelMessageWithSource(ephemeral: False),
  )
}

pub fn defer_ephemeral(
  api: api.Api,
  interaction: Interaction,
) -> Result(Nil, api.CallFailure) {
  api.execute(api, defer_ephemeral_call(interaction))
}

pub fn defer_ephemeral_call(interaction: Interaction) -> Call(Nil) {
  callback_call(
    responding_to(interaction),
    DeferredChannelMessageWithSource(ephemeral: True),
  )
}

pub fn open_modal(
  api: api.Api,
  interaction: Interaction,
  modal: Modal,
) -> Result(Nil, api.CallFailure) {
  api.execute(api, open_modal_call(interaction, modal))
}

pub fn open_modal_call(interaction: Interaction, modal: Modal) -> Call(Nil) {
  callback_call(responding_to(interaction), ShowModal(modal))
}

pub fn edit_response(
  api: api.Api,
  interaction: Interaction,
  edit: message.Edit,
) -> Result(message.Message, api.CallFailure) {
  api.execute(api, edit_response_call(interaction, edit))
}

pub fn edit_response_call(
  interaction: Interaction,
  edit: message.Edit,
) -> Call(message.Message) {
  edit_original_response_call(
    responding_to(interaction),
    message.edit_body(edit),
  )
}

pub fn followup(
  api: api.Api,
  interaction: Interaction,
  draft: message.Draft,
) -> Result(message.Message, api.CallFailure) {
  api.execute(api, followup_call(interaction, draft))
}

pub fn followup_call(
  interaction: Interaction,
  draft: message.Draft,
) -> Call(message.Message) {
  create_followup_call(responding_to(interaction), message.to_body(draft))
}

fn callback_at(responder: Responder) -> List(seg.Seg) {
  [
    seg.lit("interactions"),
    seg.id(responder.interaction),
    seg.credential(reveal_token(responder.token)),
    seg.lit("callback"),
  ]
}

fn as_webhook(responder: Responder) -> webhook.Credential {
  webhook.application_credential(
    responder.application,
    reveal_token(responder.token),
  )
}
