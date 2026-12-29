import gleam/dict.{type Dict}
import gleam/dynamic/decode.{type Decoder, type Dynamic}
import gleam/float
import gleam/int
import gleam/json
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/order.{type Order}
import gleam/string
import glyde/internal/decode_error
import glyde/rest/headers
import glyde/rest/limiter.{type Scope, GlobalScope, SharedScope, UserScope}
import glyde/wire

pub opaque type ErrorCode {
  ErrorCode(value: Int)
}

pub fn code_from_int(value: Int) -> ErrorCode {
  ErrorCode(value)
}

pub fn code_to_int(code: ErrorCode) -> Int {
  code.value
}

pub const general_error = ErrorCode(0)

pub const unknown_token = ErrorCode(10_012)

pub const unauthorized = ErrorCode(40_001)

pub const verification_required = ErrorCode(40_002)

pub const invalid_authentication_token = ErrorCode(50_014)

pub const invalid_oauth2_token = ErrorCode(50_025)

pub const missing_oauth2_scope = ErrorCode(50_026)

pub const invalid_webhook_token = ErrorCode(50_027)

pub const two_factor_required = ErrorCode(60_003)

pub const invalid_client_secret = ErrorCode(530_007)

pub const explicit_content_blocked = ErrorCode(20_009)

pub const not_authorized_for_application = ErrorCode(20_012)

pub const owner_only = ErrorCode(20_018)

pub const missing_access = ErrorCode(50_001)

pub const cannot_act_on_dm = ErrorCode(50_003)

pub const cannot_message_user = ErrorCode(50_007)

pub const missing_permissions = ErrorCode(50_013)

pub const no_mutual_guilds = ErrorCode(50_278)

pub const cannot_send_sticker = ErrorCode(50_600)

pub const unknown_channel = ErrorCode(10_003)

pub const unknown_guild = ErrorCode(10_004)

pub const unknown_member = ErrorCode(10_007)

pub const unknown_message = ErrorCode(10_008)

pub const unknown_role = ErrorCode(10_011)

pub const unknown_user = ErrorCode(10_013)

pub const unknown_emoji = ErrorCode(10_014)

pub const unknown_webhook = ErrorCode(10_015)

pub const unknown_ban = ErrorCode(10_026)

pub const unknown_interaction = ErrorCode(10_062)

pub const interaction_send_failed = ErrorCode(40_043)

pub const interaction_already_acknowledged = ErrorCode(40_060)

pub const too_many_followups = ErrorCode(40_094)

pub const slowmode_rate_limit = ErrorCode(20_016)

pub const announcement_rate_limit = ErrorCode(20_022)

pub const channel_write_rate_limit = ErrorCode(20_028)

pub const guild_write_rate_limit = ErrorCode(20_029)

pub const max_old_message_edits = ErrorCode(30_046)

pub const resource_rate_limited = ErrorCode(40_062)

pub const messages_temporarily_disabled = ErrorCode(40_004)

pub const feature_temporarily_disabled = ErrorCode(40_006)

pub const index_not_available = ErrorCode(110_000)

pub const api_resource_overloaded = ErrorCode(130_000)

pub const unique_username_failed = ErrorCode(530_006)

pub const empty_message = ErrorCode(50_006)

pub const too_few_or_many_to_delete = ErrorCode(50_016)

pub const too_old_to_bulk_delete = ErrorCode(50_034)

pub const invalid_form_body = ErrorCode(50_035)

pub const invalid_api_version = ErrorCode(50_041)

pub const file_too_large = ErrorCode(50_045)

pub const invalid_file = ErrorCode(50_046)

pub const invalid_json = ErrorCode(50_109)

pub const entity_too_large = ErrorCode(40_005)

pub const reaction_blocked = ErrorCode(90_001)

pub const automod_blocked = ErrorCode(200_000)

pub const automod_title_blocked = ErrorCode(200_001)

pub const harmful_link_blocked = ErrorCode(240_000)

pub const cloudflare_blocked = ErrorCode(40_333)

pub type CodeClass {
  TokenFatal
  PathTokenDead
  Forbidden
  Gone
  ResourceRateLimited
  Transient
  BadRequest
  Moderation
}

pub fn classify(code: ErrorCode) -> Result(CodeClass, ErrorCode) {
  case code.value {
    10_012 | 40_001 | 50_014 | 50_025 | 530_007 -> Ok(TokenFatal)

    10_015 | 10_062 | 50_027 -> Ok(PathTokenDead)

    20_009
    | 20_012
    | 20_018
    | 40_002
    | 40_333
    | 50_001
    | 50_003
    | 50_007
    | 50_013
    | 50_026
    | 50_278
    | 50_600
    | 60_003 -> Ok(Forbidden)

    10_003
    | 10_004
    | 10_007
    | 10_008
    | 10_011
    | 10_013
    | 10_014
    | 10_026
    | 40_043
    | 40_060
    | 40_094 -> Ok(Gone)

    20_016 | 20_022 | 20_028 | 20_029 | 30_046 | 40_062 ->
      Ok(ResourceRateLimited)

    40_004 | 40_006 | 110_000 | 130_000 | 530_006 -> Ok(Transient)

    40_005
    | 50_006
    | 50_016
    | 50_034
    | 50_035
    | 50_041
    | 50_045
    | 50_046
    | 50_109 -> Ok(BadRequest)

    90_001 | 200_000 | 200_001 | 240_000 -> Ok(Moderation)

    _ -> Error(code)
  }
}

pub type PathSegment {
  Key(String)
  Index(Int)
}

pub type FieldError {
  FieldError(path: List(PathSegment), code: String, message: String)
}

pub type RateLimit {
  RateLimit(
    retry_after: Float,
    scope: Scope,
    code: Option(ErrorCode),
    bucket: Option(String),
  )
}

pub fn is_global(limit: RateLimit) -> Bool {
  limit.scope == GlobalScope
}

pub type DecodeFailure {
  DecodeFailure(error: json.DecodeError, raw: String)
}

pub type OAuthError {
  InvalidRequest
  InvalidClient
  InvalidGrant
  UnauthorizedClient
  UnsupportedGrantType
  InvalidScope
}

fn oauth_error_from_string(value: String) -> Result(OAuthError, String) {
  case value {
    "invalid_request" -> Ok(InvalidRequest)
    "invalid_client" -> Ok(InvalidClient)
    "invalid_grant" -> Ok(InvalidGrant)
    "unauthorized_client" -> Ok(UnauthorizedClient)
    "unsupported_grant_type" -> Ok(UnsupportedGrantType)
    "invalid_scope" -> Ok(InvalidScope)
    _ -> Error(value)
  }
}

fn oauth_error_name(error: Result(OAuthError, String)) -> String {
  case error {
    Ok(known) -> oauth_error_to_string(known)
    Error(unknown) -> unknown
  }
}

pub fn oauth_error_to_string(error: OAuthError) -> String {
  case error {
    InvalidRequest -> "invalid_request"
    InvalidClient -> "invalid_client"
    InvalidGrant -> "invalid_grant"
    UnauthorizedClient -> "unauthorized_client"
    UnsupportedGrantType -> "unsupported_grant_type"
    InvalidScope -> "invalid_scope"
  }
}

pub type ApiError {
  Discord(
    status: Int,
    code: ErrorCode,
    message: String,
    fields: List(FieldError),
    raw: String,
  )

  RateLimited(status: Int, limit: RateLimit)

  OAuth(
    status: Int,
    error: Result(OAuthError, String),
    description: Option(String),
  )

  Opaque(
    status: Int,
    content_type: Option(String),
    body: String,
    error: json.DecodeError,
  )

  NotText(status: Int, content_type: Option(String), bytes: Int)

  Malformed(DecodeFailure)
}

pub fn describe(error: ApiError) -> String {
  case error {
    Discord(status:, code:, message:, fields: _, raw: _) ->
      "Discord said no ("
      <> int.to_string(status)
      <> ", code "
      <> int.to_string(code_to_int(code))
      <> "): "
      <> message
    RateLimited(status: _, limit:) ->
      "rate limited, retry in "
      <> int.to_string(float.round(limit.retry_after *. 1000.0))
      <> "ms"
      <> case is_global(limit) {
        True -> " (global)"
        False -> ""
      }
    OAuth(status: _, error: name, description:) ->
      "OAuth refused: "
      <> oauth_error_name(name)
      <> case description {
        Some(said) -> ", " <> said
        None -> ""
      }
    Opaque(status:, error: why, ..) ->
      "unreadable "
      <> int.to_string(status)
      <> " from Discord: "
      <> decode_error.describe_json(why)
    NotText(status:, content_type: _, bytes:) ->
      "a "
      <> int.to_string(status)
      <> " from Discord of "
      <> int.to_string(bytes)
      <> " bytes that were not text"
    Malformed(DecodeFailure(error: why, raw: _)) ->
      "could not read Discord's answer: " <> decode_error.describe_json(why)
  }
}

pub fn not_text(
  status status: Int,
  headers sent: List(#(String, String)),
  bytes bytes: Int,
) -> ApiError {
  NotText(status:, content_type: headers.header(sent, "content-type"), bytes:)
}

pub fn malformed(error: json.DecodeError, raw: String) -> ApiError {
  Malformed(DecodeFailure(error:, raw:))
}

pub fn from_response(
  status status: Int,
  headers sent: List(#(String, String)),
  body body: String,
) -> ApiError {
  case json.parse(body, shape_decoder()) {
    Error(error) ->
      Opaque(
        status:,
        content_type: headers.header(sent, "content-type"),
        body:,
        error:,
      )

    Ok(RateLimitShape(retry_after:, global:, code:)) ->
      RateLimited(
        status:,
        limit: RateLimit(
          retry_after:,
          scope: headers.resolve_scope(sent, headers.RateLimitBody(global:)),
          code:,
          bucket: headers.header(sent, "x-ratelimit-bucket"),
        ),
      )

    Ok(DiscordShape(code:, message:, fields:)) ->
      Discord(status:, code: ErrorCode(code), message:, fields:, raw: body)

    Ok(OAuthShape(error:, description:)) -> OAuth(status:, error:, description:)
  }
}

pub fn path_to_string(path: List(PathSegment)) -> String {
  list.fold(path, "", fn(rendered, segment) {
    case segment, rendered {
      Index(index), _ -> rendered <> "[" <> int.to_string(index) <> "]"
      Key(key), "" -> key
      Key(key), _ -> rendered <> "." <> key
    }
  })
}

pub type Retry {
  DoNotRetry
  RetryAfter(seconds: Float)
  RetryWithBackoff
}

pub fn retry_advice(error: ApiError) -> Retry {
  case error {
    RateLimited(_, limit) -> RetryAfter(limit.retry_after)

    Discord(status:, code:, ..) ->
      case is_transient(code) || status >= 500 || status == 429 {
        True -> RetryWithBackoff
        False -> DoNotRetry
      }

    Opaque(status:, ..) | NotText(status:, ..) ->
      case status >= 500 {
        True -> RetryWithBackoff
        False -> DoNotRetry
      }

    OAuth(..) -> DoNotRetry
    Malformed(_) -> DoNotRetry
  }
}

pub fn counts_as_invalid_request(error: ApiError) -> Bool {
  case error {
    RateLimited(_, limit) ->
      case limit.scope {
        SharedScope -> False
        GlobalScope | UserScope -> True
      }
    Discord(status:, ..)
    | OAuth(status:, ..)
    | Opaque(status:, ..)
    | NotText(status:, ..) -> status == 401 || status == 403 || status == 429
    Malformed(_) -> False
  }
}

pub fn is_token_fatal(error: ApiError) -> Bool {
  case error {
    Discord(status:, code:, ..) ->
      case classify(code) {
        Ok(TokenFatal) -> True
        Ok(PathTokenDead) -> False
        Ok(Forbidden)
        | Ok(Gone)
        | Ok(ResourceRateLimited)
        | Ok(Transient)
        | Ok(BadRequest)
        | Ok(Moderation) -> status == 401
        Error(unclassified) -> status == 401 && unclassified != general_error
      }

    OAuth(error: Ok(InvalidClient), ..) | OAuth(error: Ok(InvalidGrant), ..) ->
      True
    OAuth(..) -> False

    RateLimited(..) | Opaque(..) | NotText(..) | Malformed(_) -> False
  }
}

pub fn is_path_token_dead(error: ApiError) -> Bool {
  case error {
    Discord(code:, ..) -> classify(code) == Ok(PathTokenDead)
    RateLimited(..) | OAuth(..) | Opaque(..) | NotText(..) | Malformed(_) ->
      False
  }
}

fn is_transient(code: ErrorCode) -> Bool {
  classify(code) == Ok(Transient)
}

type Shape {
  RateLimitShape(retry_after: Float, global: Bool, code: Option(ErrorCode))
  DiscordShape(code: Int, message: String, fields: List(FieldError))
  OAuthShape(error: Result(OAuthError, String), description: Option(String))
}

fn shape_decoder() -> Decoder(Shape) {
  decode.one_of(rate_limit_shape(), or: [discord_shape(), oauth_shape()])
}

fn rate_limit_shape() -> Decoder(Shape) {
  use retry_after <- decode.field("retry_after", wire.number())
  use global <- wire.flag_field("global", False)
  use code <- wire.opt_field("code", wire.integer())
  decode.success(RateLimitShape(
    retry_after:,
    global:,
    code: option.map(code, ErrorCode),
  ))
}

fn discord_shape() -> Decoder(Shape) {
  use message <- decode.field("message", decode.string)
  use code <- wire.int_field("code", 0)
  use errors <- wire.opt_field("errors", decode.dynamic)
  let fields = case errors {
    Some(errors) -> walk(errors, [])
    None -> []
  }
  decode.success(DiscordShape(code:, message:, fields:))
}

fn oauth_shape() -> Decoder(Shape) {
  use error <- decode.field(
    "error",
    decode.string |> decode.map(oauth_error_from_string),
  )
  use description <- wire.opt_field("error_description", decode.string)
  decode.success(OAuthShape(error:, description:))
}

type Node {
  Leaf(code: String, message: String)
  Message(String)
  Object(Dict(String, Dynamic))
  Items(List(Dynamic))
  Ignored
}

fn walk(node: Dynamic, path: List(PathSegment)) -> List(FieldError) {
  case decode.run(node, node_decoder()) {
    Ok(node) -> expand(node, path)
    Error(errors) -> unreadable(errors, path)
  }
}

fn unreadable(
  errors: List(decode.DecodeError),
  path: List(PathSegment),
) -> List(FieldError) {
  [FieldError(path:, code: "", message: decode_error.describe(errors))]
}

fn expand(node: Node, path: List(PathSegment)) -> List(FieldError) {
  case node {
    Leaf(code:, message:) -> [FieldError(path:, code:, message:)]
    Message(message) -> [FieldError(path:, code: "", message:)]
    Object(entries) -> walk_object(entries, path)
    Items(items) ->
      list.index_map(items, fn(item, index) {
        walk(item, list.append(path, [Index(index)]))
      })
      |> list.flatten
    Ignored -> []
  }
}

fn node_decoder() -> Decoder(Node) {
  decode.one_of(leaf_decoder(), or: [
    decode.map(decode.string, Message),
    decode.map(decode.dict(decode.string, decode.dynamic), Object),
    decode.map(decode.list(decode.dynamic), Items),
    decode.success(Ignored),
  ])
}

fn leaf_decoder() -> Decoder(Node) {
  use code <- decode.field("code", decode.string)
  use message <- decode.field("message", decode.string)
  decode.success(Leaf(code:, message:))
}

fn walk_object(
  entries: Dict(String, Dynamic),
  path: List(PathSegment),
) -> List(FieldError) {
  dict.to_list(entries)
  |> list.sort(fn(one, other) { compare(segment(one.0), segment(other.0)) })
  |> list.flat_map(fn(entry) {
    let #(key, value) = entry
    case key {
      "_errors" -> walk_group(value, path)
      _ -> walk(value, list.append(path, [segment(key)]))
    }
  })
}

fn walk_group(group: Dynamic, path: List(PathSegment)) -> List(FieldError) {
  case decode.run(group, node_decoder()) {
    Ok(Items(items)) -> list.flat_map(items, walk(_, path))
    Ok(node) -> expand(node, path)
    Error(errors) -> unreadable(errors, path)
  }
}

fn segment(key: String) -> PathSegment {
  case int.parse(key) {
    Ok(index) if index >= 0 ->
      case int.to_string(index) == key {
        True -> Index(index)
        False -> Key(key)
      }
    Ok(..) | Error(Nil) -> Key(key)
  }
}

fn compare(one: PathSegment, other: PathSegment) -> Order {
  case one, other {
    Index(one), Index(other) -> int.compare(one, other)
    Key(one), Key(other) -> string.compare(one, other)
    Index(_), Key(_) -> order.Lt
    Key(_), Index(_) -> order.Gt
  }
}
