import gleam/http
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string
import glyde/id.{type Id}
import glyde/internal/percent
import glyde/rest/route.{type Major, type Route, type Sublimit}

pub opaque type Seg {
  Literal(String)
  MajorChannel(String)
  MajorGuild(String)
  MajorWebhook(id: String, token: Option(String))
  PlainId(String)
  ReactionEmoji(String)
  OpaqueText(String)
  Credential(String)
  Unknown(String)
}

pub type Resolved {
  Resolved(path: String, route: Route, in_path_auth: Bool)
}

pub fn lit(text: String) -> Seg {
  Literal(text)
}

pub fn loose(text: String) -> Seg {
  case id.plausible(text) {
    True -> PlainId(text)
    False -> Unknown(text)
  }
}

pub fn channel(channel_id: Id(id.Channel)) -> Seg {
  MajorChannel(id.to_string(channel_id))
}

pub fn guild(guild_id: Id(id.Guild)) -> Seg {
  MajorGuild(id.to_string(guild_id))
}

pub fn webhook(hook: Id(id.Webhook), token: String) -> Seg {
  MajorWebhook(id.to_string(hook), Some(token))
}

pub fn webhook_id(hook: Id(id.Webhook)) -> Seg {
  MajorWebhook(id.to_string(hook), None)
}

pub fn id(snowflake: Id(kind)) -> Seg {
  PlainId(id.to_string(snowflake))
}

pub fn reaction(emoji: String) -> Seg {
  ReactionEmoji(emoji)
}

pub fn opaque_text(text: String) -> Seg {
  OpaqueText(text)
}

pub fn credential(text: String) -> Seg {
  Credential(text)
}

pub fn resolve(method: http.Method, segments: List(Seg)) -> Resolved {
  let walked =
    list.fold(segments, Walk([], [], False, route.NoMajor, False), step)
  Resolved(
    path: join(walked.path),
    route: route.new(
      method,
      join(walked.template),
      walked.major,
      route.NoSublimit,
    ),
    in_path_auth: walked.credential,
  )
}

pub fn from_path(
  method: http.Method,
  path: String,
  sublimit: Sublimit,
) -> Route {
  let segments =
    path
    |> before_query
    |> string.split("/")
    |> list.filter(fn(segment) { segment != "" })

  let Resolved(route: read, ..) = resolve(method, classify(segments))
  route.with_sublimit(read, sublimit)
}

type Walk {
  Walk(
    path: List(String),
    template: List(String),
    collapsed: Bool,
    major: Major,
    credential: Bool,
  )
}

fn step(walk: Walk, segment: Seg) -> Walk {
  let template = case walk.collapsed {
    True -> walk.template
    False -> [template_of(segment), ..walk.template]
  }
  let major = case walk.major {
    route.NoMajor -> major_of(segment)
    found -> found
  }
  Walk(
    path: [path_of(segment), ..walk.path],
    template:,
    collapsed: walk.collapsed || is_reaction(segment),
    major:,
    credential: walk.credential || carries_credential(segment),
  )
}

fn join(reversed: List(String)) -> String {
  "/" <> string.join(list.reverse(reversed), "/")
}

fn path_of(segment: Seg) -> String {
  case segment {
    Literal(text) -> text
    MajorWebhook(value, Some(token)) ->
      percent.encode(value) <> "/" <> percent.encode(token)
    MajorChannel(value)
    | MajorGuild(value)
    | MajorWebhook(value, None)
    | PlainId(value)
    | ReactionEmoji(value)
    | OpaqueText(value)
    | Credential(value)
    | Unknown(value) -> percent.encode(value)
  }
}

fn template_of(segment: Seg) -> String {
  case segment {
    Literal(text) -> text
    MajorChannel(_) -> route.channel_placeholder
    MajorGuild(_) -> route.guild_placeholder
    MajorWebhook(_, None) -> route.webhook_placeholder
    MajorWebhook(_, Some(_)) ->
      route.webhook_placeholder <> "/" <> route.webhook_token_placeholder
    PlainId(_) -> route.id_placeholder
    ReactionEmoji(_) -> route.reaction_placeholder
    OpaqueText(_) | Credential(_) -> route.opaque_placeholder
    Unknown(text) -> text
  }
}

fn major_of(segment: Seg) -> Major {
  case segment {
    MajorChannel(value) -> route.ChannelMajor(value)
    MajorGuild(value) -> route.GuildMajor(value)
    MajorWebhook(value, token) ->
      route.WebhookMajor(value, route.webhook_token(token))
    Literal(_)
    | PlainId(_)
    | ReactionEmoji(_)
    | OpaqueText(_)
    | Credential(_)
    | Unknown(_) -> route.NoMajor
  }
}

fn is_reaction(segment: Seg) -> Bool {
  case segment {
    ReactionEmoji(_) -> True
    _ -> False
  }
}

fn carries_credential(segment: Seg) -> Bool {
  case segment {
    Credential(_) | MajorWebhook(_, Some(_)) -> True
    _ -> False
  }
}

fn classify(segments: List(String)) -> List(Seg) {
  case segments {
    [] -> []

    ["channels", value, ..rest] ->
      major_pair("channels", MajorChannel, value, rest)

    ["guilds", value, ..rest] -> major_pair("guilds", MajorGuild, value, rest)

    ["users", ..rest] -> [Literal("users"), ..list.map(rest, loose)]

    ["webhooks", value, token, ..rest] ->
      case id.plausible(value) {
        True -> [
          Literal("webhooks"),
          MajorWebhook(value, Some(token)),
          ..classify(rest)
        ]
        False -> [Literal("webhooks"), ..classify([value, token, ..rest])]
      }

    ["webhooks", value] ->
      major_pair("webhooks", fn(hook) { MajorWebhook(hook, None) }, value, [])

    ["interactions", value, token, ..rest] -> [
      Literal("interactions"),
      loose(value),
      Credential(token),
      ..classify(rest)
    ]

    ["reactions", emoji, ..rest] -> [
      Literal("reactions"),
      ReactionEmoji(emoji),
      ..classify(rest)
    ]

    [segment, ..rest] -> [loose(segment), ..classify(rest)]
  }
}

fn major_pair(
  literal: String,
  major: fn(String) -> Seg,
  value: String,
  rest: List(String),
) -> List(Seg) {
  case id.plausible(value) {
    True -> [Literal(literal), major(value), ..classify(rest)]
    False -> [Literal(literal), ..classify([value, ..rest])]
  }
}

fn before_query(path: String) -> String {
  case string.split_once(path, "?") {
    Ok(#(before, _)) -> before
    Error(Nil) -> path
  }
}
