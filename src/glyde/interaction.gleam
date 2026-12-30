import gleam/dict.{type Dict}
import gleam/dynamic/decode.{type Decoder}
import gleam/int
import gleam/json.{type Json}
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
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
import glyde/unreadable.{type Readable, type Unreadable}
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
    context: Option(Result(application_command.InteractionContextType, Int)),
    attachment_size_limit: Option(Int),
  )
}

pub type InteractionGuild {
  InteractionGuild(id: id.GuildId, locale: String, features: List(String))
}

pub type IntegrationOwnerKey =
  Result(application_command.ApplicationIntegrationType, String)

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
    type_: Result(application_command.ApplicationCommandType, Int),
    resolved: ResolvedData,
    options: List(InteractionOption),
    guild_id: Option(id.GuildId),
    target_id: Option(String),
  )

  AutocompleteData(
    id: id.CommandId,
    name: String,
    type_: Result(application_command.ApplicationCommandType, Int),
    options: List(InteractionOption),
    guild_id: Option(id.GuildId),
  )

  ComponentData(
    custom_id: String,
    submission: Readable(ComponentSubmission),
    resolved: ResolvedData,
  )

  ModalData(
    custom_id: String,
    answers: Dict(String, Readable(ModalAnswer)),
    unreadable: List(Unreadable),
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
    type_: Result(application_command.ApplicationCommandOptionType, Int),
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
    type_: Result(channel.ChannelType, Int),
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
    type_: Result(InteractionType, Int),
    response_message_id: Option(id.MessageId),
    response_message_loading: Option(Bool),
    response_message_ephemeral: Option(Bool),
  )
}

pub type InteractionCallbackResource {
  InteractionCallbackResource(
    type_: Result(InteractionCallbackType, Int),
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

pub fn interaction_type_from_int(value: Int) -> Result(InteractionType, Int) {
  case value {
    1 -> Ok(PingInteraction)
    2 -> Ok(ApplicationCommandInteraction)
    3 -> Ok(MessageComponentInteraction)
    4 -> Ok(AutocompleteInteraction)
    5 -> Ok(ModalSubmitInteraction)
    unknown -> Error(unknown)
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

pub fn interaction_type_decoder() -> Decoder(Result(InteractionType, Int)) {
  wire.integer() |> decode.map(interaction_type_from_int)
}

pub fn interaction_type_to_json(value: InteractionType) -> Json {
  json.int(interaction_type_to_int(value))
}

pub fn callback_type_from_int(
  value: Int,
) -> Result(InteractionCallbackType, Int) {
  case value {
    1 -> Ok(PongCallback)
    4 -> Ok(ChannelMessageWithSourceCallback)
    5 -> Ok(DeferredChannelMessageWithSourceCallback)
    6 -> Ok(DeferredUpdateMessageCallback)
    7 -> Ok(UpdateMessageCallback)
    8 -> Ok(AutocompleteResultCallback)
    9 -> Ok(ModalCallback)
    10 -> Ok(PremiumRequiredCallback)
    12 -> Ok(LaunchActivityCallback)
    unknown -> Error(unknown)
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

pub fn callback_type_decoder() -> Decoder(Result(InteractionCallbackType, Int)) {
  wire.integer() |> decode.map(callback_type_from_int)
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
      type_: Ok(application_command.UserCommand),
      target_id: Some(target),
      ..,
    ) -> Some(id.from_string(target))
    _ -> None
  }
}

pub fn target_message_id(data: InteractionData) -> Option(id.MessageId) {
  case data {
    CommandData(
      type_: Ok(application_command.MessageCommand),
      target_id: Some(target),
      ..,
    ) -> Some(id.from_string(target))
    _ -> None
  }
}

pub fn modal_answer(
  data: InteractionData,
  custom_id: String,
) -> Option(Readable(ModalAnswer)) {
  case data {
    ModalData(answers:, ..) -> option.from_result(dict.get(answers, custom_id))
    _ -> None
  }
}

pub fn modal_text(data: InteractionData, custom_id: String) -> Option(String) {
  case modal_answer(data, custom_id) {
    Some(Ok(TextAnswer(text))) -> Some(text)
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
  case int.parse(key) {
    Ok(number) ->
      case application_command.integration_type_from_int(number) {
        Ok(known) -> Ok(known)
        Error(..) -> Error(key)
      }
    Error(Nil) -> Error(key)
  }
}

fn authorizing_owner(
  interaction: Interaction,
  install: application_command.ApplicationIntegrationType,
) -> Option(id.Id(k)) {
  case dict.get(interaction.authorizing_integration_owners, Ok(install)) {
    Ok(OwnedBy(owner)) -> Some(id.from_string(owner))
    Ok(NoOwner) | Error(Nil) -> None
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
  use type_ <- wire.kind_field("type", channel.channel_type_from_int)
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
  option_type: Result(application_command.ApplicationCommandOptionType, Int),
) -> Decoder(OptionValue) {
  case option_type {
    Ok(application_command.SubCommand)
    | Ok(application_command.SubCommandGroup) -> decode.success(NoValue)
    Ok(application_command.IntegerOption) ->
      decode.one_of(wire.integer() |> decode.map(IntValue), [
        wire.number() |> decode.map(FloatValue),
        decode.string |> decode.map(StringValue),
        decode.success(NoValue),
      ])
    Ok(application_command.BooleanOption) ->
      decode.one_of(decode.bool |> decode.map(BoolValue), [
        decode.string |> decode.map(StringValue),
        decode.success(NoValue),
      ])
    Ok(application_command.NumberOption) ->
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
  use type_ <- wire.kind_or(
    "type",
    application_command.command_type_from_int,
    application_command.ChatInput,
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
  use type_ <- wire.kind_or(
    "type",
    application_command.command_type_from_int,
    application_command.ChatInput,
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
  use submission <- decode.map(
    submission_decoder(component_type, values, resolved) |> unreadable.decoder,
  )
  ComponentData(custom_id:, submission:, resolved:)
}

type ModalEntry {
  Answered(custom_id: String, answer: Readable(ModalAnswer))
  Unanswerable
  UnreadableEntry(Unreadable)
}

fn modal_data_decoder() -> Decoder(InteractionData) {
  use custom_id <- wire.string_field("custom_id", "")
  use resolved <- wire.defaulted_field(
    "resolved",
    resolved_decoder(),
    empty_resolved(),
  )
  use entries <- wire.list_field("components", modal_entry_decoder(resolved))
  let #(answers, unreadable) =
    list.fold(list.flatten(entries), #(dict.new(), []), fn(found, entry) {
      let #(answers, unreadable) = found
      case entry {
        Answered(custom_id:, answer:) -> #(
          dict.insert(answers, custom_id, answer),
          unreadable,
        )
        Unanswerable -> found
        UnreadableEntry(entry) -> #(answers, [entry, ..unreadable])
      }
    })
  decode.success(ModalData(
    custom_id:,
    answers:,
    unreadable: list.reverse(unreadable),
    resolved:,
  ))
}

fn modal_entry_decoder(resolved: ResolvedData) -> Decoder(List(ModalEntry)) {
  use type_ <- decode.field("type", wire.integer())
  case component.component_type_from_int(type_) {
    Ok(component.LabelType) ->
      decode.at(["component"], modal_answer_decoder(resolved))
      |> decode.map(list.wrap)
    Ok(component.ActionRowType) ->
      wire.list_field(
        "components",
        modal_answer_decoder(resolved),
        decode.success,
      )
    Ok(component.TextDisplayType) -> decode.success([Unanswerable])
    _ -> {
      use entry <- decode.map(
        decode.success(Error(type_)) |> unreadable.decoder,
      )
      case entry {
        Ok(entry) -> [entry]
        Error(entry) -> [UnreadableEntry(entry)]
      }
    }
  }
}

fn modal_answer_decoder(resolved: ResolvedData) -> Decoder(ModalEntry) {
  use type_ <- decode.field("type", wire.integer())
  use custom_id <- wire.opt_field("custom_id", decode.string)
  use answer <- decode.map(
    unreadable.decoder(case custom_id {
      Some(custom_id) ->
        answer_decoder(type_, resolved)
        |> decode.map(fn(answer) { Ok(#(custom_id, answer)) })
      None -> decode.success(Error(type_))
    }),
  )
  case answer {
    Ok(#(custom_id, answer)) -> Answered(custom_id:, answer:)
    Error(entry) -> UnreadableEntry(entry)
  }
}

fn readable_answer(
  inner: fn() -> Decoder(Result(ModalAnswer, Int)),
) -> Decoder(Readable(ModalAnswer)) {
  unreadable.decoder(inner())
}

fn answer_decoder(
  type_: Int,
  resolved: ResolvedData,
) -> Decoder(Readable(ModalAnswer)) {
  use <- readable_answer
  case component.component_type_from_int(type_) {
    Ok(component.TextInputType) -> {
      use value <- wire.string_field("value", "")
      decode.success(Ok(TextAnswer(value)))
    }
    Ok(component.FileUploadType) -> {
      use files <- wire.list_field("values", id.decoder())
      decode.success(Ok(FilesAnswer(files)))
    }
    Ok(component.RadioGroupType) -> {
      use value <- wire.opt_field("value", decode.string)
      decode.success(Ok(RadioAnswer(value)))
    }
    Ok(component.CheckboxGroupType) -> {
      use values <- wire.list_field("values", decode.string)
      decode.success(Ok(CheckboxesAnswer(values)))
    }
    Ok(component.CheckboxType) -> {
      use value <- wire.flag_field("value", False)
      decode.success(Ok(CheckboxAnswer(value)))
    }
    Ok(component.ColorPickerType) -> {
      use value <- wire.opt_field("value", wire.integer())
      decode.success(Ok(ColorAnswer(value)))
    }
    Ok(component.StringSelectType)
    | Ok(component.UserSelectType)
    | Ok(component.RoleSelectType)
    | Ok(component.MentionableSelectType)
    | Ok(component.ChannelSelectType) -> {
      use values <- wire.list_field("values", decode.string)
      submission_decoder(type_, values, resolved)
      |> decode.map(result.map(_, SelectAnswer))
    }
    _ -> decode.success(Error(type_))
  }
}

fn submission_decoder(
  component_type: Int,
  values: List(String),
  resolved: ResolvedData,
) -> Decoder(Result(ComponentSubmission, Int)) {
  case component.component_type_from_int(component_type) {
    Ok(component.ButtonType) -> decode.success(Ok(ButtonPress))
    Ok(component.StringSelectType) -> decode.success(Ok(StringSelect(values:)))
    Ok(component.UserSelectType) ->
      decode.success(Ok(UserSelect(users: list.map(values, id.from_string))))
    Ok(component.RoleSelectType) ->
      decode.success(Ok(RoleSelect(roles: list.map(values, id.from_string))))
    Ok(component.MentionableSelectType) ->
      case list.try_map(values, mentionable(_, resolved)) {
        Ok(mentions) -> decode.success(Ok(MentionableSelect(mentions:)))
        Error(raw) ->
          decode.failure(
            Error(component_type),
            raw <> " to be a user or role in resolved",
          )
      }
    Ok(component.ChannelSelectType) ->
      decode.success(
        Ok(ChannelSelect(channels: list.map(values, id.from_string))),
      )
    Ok(component.MenuActionItemType) -> decode.success(Ok(MenuItemPress))
    _ -> decode.success(Error(component_type))
  }
}

fn mentionable(
  raw: String,
  resolved: ResolvedData,
) -> Result(Mentionable, String) {
  let is_role = dict.has_key(resolved.roles, id.from_string(raw))
  let is_user =
    dict.has_key(resolved.users, id.from_string(raw))
    || dict.has_key(resolved.members, id.from_string(raw))
  case is_role, is_user {
    True, True | True, False -> Ok(MentionedRole(id.from_string(raw)))
    False, True -> Ok(MentionedUser(id.from_string(raw)))
    False, False -> Error(raw)
  }
}

pub fn decoder() -> Decoder(Interaction) {
  use id <- decode.field("id", id.decoder())
  use application_id <- decode.field("application_id", id.decoder())
  use type_ <- decode.field(
    "type",
    wire.strict(interaction_type_from_int, PingInteraction, "InteractionType"),
  )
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
      case type_ == Ok(accepting) {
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
      type_: Ok(application_command.MentionableOption),
      value: StringValue(raw),
      ..,
    )) -> option.from_result(mentionable(raw, resolved))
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
    Ok(application_command.SubCommand)
    | Ok(application_command.SubCommandGroup) -> True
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
    components: List(Readable(component.Component)),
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
      wire.put_list(wire.opt_list(data.components), unreadable.to_json(
        _,
        component.to_json,
      )),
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
