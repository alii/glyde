import gleam/list
import gleam/option.{type Option}
import glyde/api
import glyde/id
import glyde/message.{type Message}
import glyde/rest.{type Call}
import glyde/rest/body.{type Body}
import glyde/rest/query
import glyde/rest/seg

pub opaque type Credential {
  Credential(webhook: id.WebhookId, reveal: fn() -> String)
}

pub fn credential(webhook_id: id.WebhookId, token: String) -> Credential {
  Credential(webhook: webhook_id, reveal: fn() { token })
}

pub fn application_credential(
  application: id.ApplicationId,
  token: String,
) -> Credential {
  credential(id.retag(application, to: id.webhook), token)
}

pub fn execute(
  api: api.Api,
  credential: Credential,
  body: Body,
  thread thread: Option(id.ChannelId),
) -> Result(Nil, api.CallFailure) {
  api.execute(api, execute_call(credential, body, thread:))
}

pub fn execute_call(
  credential: Credential,
  body: Body,
  thread thread: Option(id.ChannelId),
) -> Call(Nil) {
  rest.post(webhook_at(credential), body, rest.NoContent(Nil))
  |> rest.query(list.append(thread_param(thread), components_param(body)))
}

pub fn execute_and_wait(
  api: api.Api,
  credential: Credential,
  body: Body,
  thread thread: Option(id.ChannelId),
) -> Result(Message, api.CallFailure) {
  api.execute(api, execute_and_wait_call(credential, body, thread:))
}

pub fn execute_and_wait_call(
  credential: Credential,
  body: Body,
  thread thread: Option(id.ChannelId),
) -> Call(Message) {
  rest.post(webhook_at(credential), body, rest.Decoded(message.decoder()))
  |> rest.query(
    list.flatten([
      query.one("wait", True, query.flag),
      thread_param(thread),
      components_param(body),
    ]),
  )
}

pub fn get_original_message(
  api: api.Api,
  credential: Credential,
  thread thread: Option(id.ChannelId),
) -> Result(Message, api.CallFailure) {
  api.execute(api, get_original_message_call(credential, thread:))
}

pub fn get_original_message_call(
  credential: Credential,
  thread thread: Option(id.ChannelId),
) -> Call(Message) {
  rest.get(original_at(credential), rest.Decoded(message.decoder()))
  |> rest.query(thread_param(thread))
}

pub fn edit_original_message(
  api: api.Api,
  credential: Credential,
  body: Body,
  thread thread: Option(id.ChannelId),
) -> Result(Message, api.CallFailure) {
  api.execute(api, edit_original_message_call(credential, body, thread:))
}

pub fn edit_original_message_call(
  credential: Credential,
  body: Body,
  thread thread: Option(id.ChannelId),
) -> Call(Message) {
  rest.patch(original_at(credential), body, rest.Decoded(message.decoder()))
  |> rest.query(list.append(thread_param(thread), components_param(body)))
}

pub fn delete_original_message(
  api: api.Api,
  credential: Credential,
  thread thread: Option(id.ChannelId),
) -> Result(Nil, api.CallFailure) {
  api.execute(api, delete_original_message_call(credential, thread:))
}

pub fn delete_original_message_call(
  credential: Credential,
  thread thread: Option(id.ChannelId),
) -> Call(Nil) {
  rest.delete(original_at(credential), rest.NoContent(Nil))
  |> rest.query(thread_param(thread))
}

pub fn get_message(
  api: api.Api,
  credential: Credential,
  message: id.MessageId,
  thread thread: Option(id.ChannelId),
) -> Result(Message, api.CallFailure) {
  api.execute(api, get_message_call(credential, message, thread:))
}

pub fn get_message_call(
  credential: Credential,
  message: id.MessageId,
  thread thread: Option(id.ChannelId),
) -> Call(Message) {
  rest.get(message_at(credential, message), rest.Decoded(message.decoder()))
  |> rest.query(thread_param(thread))
}

pub fn edit_message(
  api: api.Api,
  credential: Credential,
  message: id.MessageId,
  body: Body,
  thread thread: Option(id.ChannelId),
) -> Result(Message, api.CallFailure) {
  api.execute(api, edit_message_call(credential, message, body, thread:))
}

pub fn edit_message_call(
  credential: Credential,
  message: id.MessageId,
  body: Body,
  thread thread: Option(id.ChannelId),
) -> Call(Message) {
  rest.patch(
    message_at(credential, message),
    body,
    rest.Decoded(message.decoder()),
  )
  |> rest.query(list.append(thread_param(thread), components_param(body)))
}

pub fn delete_message(
  api: api.Api,
  credential: Credential,
  message: id.MessageId,
  thread thread: Option(id.ChannelId),
) -> Result(Nil, api.CallFailure) {
  api.execute(api, delete_message_call(credential, message, thread:))
}

pub fn delete_message_call(
  credential: Credential,
  message: id.MessageId,
  thread thread: Option(id.ChannelId),
) -> Call(Nil) {
  rest.delete(message_at(credential, message), rest.NoContent(Nil))
  |> rest.query(thread_param(thread))
}

fn components_param(body: Body) -> List(query.Param) {
  case body {
    body.Form(payload:, ..) ->
      case list.key_find(payload, "components") {
        Ok(_) -> query.one("with_components", True, query.flag)
        Error(Nil) -> []
      }
    body.NoBody | body.Finished(..) | body.JsonArray(..) -> []
  }
}

fn thread_param(thread: Option(id.ChannelId)) -> List(query.Param) {
  query.opt("thread_id", thread, query.snowflake)
}

fn webhook_at(credential: Credential) -> List(seg.Seg) {
  [seg.lit("webhooks"), seg.webhook(credential.webhook, credential.reveal())]
}

fn original_at(credential: Credential) -> List(seg.Seg) {
  list.append(webhook_at(credential), [
    seg.lit("messages"),
    seg.lit("@original"),
  ])
}

fn message_at(credential: Credential, message: id.MessageId) -> List(seg.Seg) {
  list.append(webhook_at(credential), [seg.lit("messages"), seg.id(message)])
}
