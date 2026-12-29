import gleam/http
import gleam/option.{type Option, None, Some}
import gleam/string

pub opaque type Route {
  Route(
    method: http.Method,
    template: String,
    major: Major,
    class: Class,
    sublimit: Sublimit,
  )
}

@internal
pub type Major {
  NoMajor
  ChannelMajor(String)
  GuildMajor(String)
  WebhookMajor(id: String, token: WebhookToken)
}

pub opaque type WebhookToken {
  WebhookToken(reveal: fn() -> Option(String))
}

@internal
pub fn webhook_token(token: Option(String)) -> WebhookToken {
  WebhookToken(fn() { token })
}

type Class {
  Standard
  Unbound
}

pub type Sublimit {
  NoSublimit
  Named(String)
  Aged(created_at_ms: Int)
}

pub const channel_placeholder: String = "{channel.id}"

pub const guild_placeholder: String = "{guild.id}"

pub const webhook_placeholder: String = "{webhook.id}"

pub const webhook_token_placeholder: String = "{webhook.token}"

pub const id_placeholder: String = "{id}"

pub const reaction_placeholder: String = "{reaction}"

pub const opaque_placeholder: String = "{opaque}"

const fresh_ms: Int = 10_000

const ancient_ms: Int = 1_209_600_000

@internal
pub fn new(
  method: http.Method,
  template: String,
  major: Major,
  sublimit: Sublimit,
) -> Route {
  Route(method:, template:, major:, class: classify(template), sublimit:)
}

pub fn with_sublimit(route: Route, sublimit: Sublimit) -> Route {
  Route(..route, sublimit:)
}

pub fn method(route: Route) -> http.Method {
  route.method
}

pub fn template(route: Route) -> String {
  route.template
}

@internal
pub fn major(route: Route) -> Major {
  route.major
}

pub fn sublimit(route: Route) -> Sublimit {
  route.sublimit
}

pub fn unbound(route: Route) -> Bool {
  route.class == Unbound
}

pub fn key(route: Route, now_ms now_ms: Int) -> String {
  compose_key(route_key(route, now_ms:), major_key(route))
}

pub fn compose_key(left: String, major: String) -> String {
  left <> " " <> major
}

pub fn route_key(route: Route, now_ms now_ms: Int) -> String {
  http.method_to_string(route.method)
  <> " "
  <> route.template
  <> sublimit_key(route.sublimit, now_ms)
}

fn classify(template: String) -> Class {
  case
    string.starts_with(template, "/interactions/")
    && string.ends_with(template, "/callback")
  {
    True -> Unbound
    False -> Standard
  }
}

pub fn major_key(route: Route) -> String {
  case route.class {
    Unbound -> "unbound"
    Standard -> major_to_key(route.major)
  }
}

@internal
pub fn same_major(one: Major, other: Major) -> Bool {
  major_to_key(one) == major_to_key(other)
}

fn major_to_key(major: Major) -> String {
  case major {
    NoMajor -> "global"
    ChannelMajor(id) -> "channel:" <> id
    GuildMajor(id) -> "guild:" <> id
    WebhookMajor(id, token) ->
      case token.reveal() {
        None -> "webhook:" <> id
        Some(text) -> "webhook:" <> id <> "/" <> text
      }
  }
}

fn sublimit_key(sublimit: Sublimit, now_ms: Int) -> String {
  case sublimit {
    NoSublimit -> ""
    Named(name) -> " sub:" <> name
    Aged(created_at_ms) -> " age:" <> age_band(now_ms - created_at_ms)
  }
}

fn age_band(age_ms: Int) -> String {
  case age_ms {
    ms if ms <= fresh_ms -> "under-10s"
    ms if ms >= ancient_ms -> "over-14d"
    _ -> "normal"
  }
}
