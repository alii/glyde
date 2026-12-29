import gleam/option.{type Option, None, Some}
import glyde/websocket/sendcode

pub type SendCode =
  sendcode.SendCode

pub type CloseCode {
  NormalClosure
  GoingAway
  NoStatusReceived
  AbnormalClosure
  ServiceRestart
  UnknownError
  UnknownOpcode
  DecodeError
  NotAuthenticated
  AlreadyAuthenticated
  InvalidSeq
  RateLimited
  SessionTimedOut
  Unfixable(reason: Reason)
  UnknownCode(code: Int)
}

pub type Reason {
  BadToken
  InvalidShard
  ShardingRequired
  InvalidApiVersion
  InvalidIntents
  DisallowedIntents
}

pub type Intent {
  Reconnect
  FreshIdentify
  Terminal
}

pub type Disposition {
  ReconnectResume

  ReconnectThrottled

  ReconnectFresh

  Fatal(Reason)
}

pub fn parse(code: Int) -> CloseCode {
  case code {
    1000 -> NormalClosure
    1001 -> GoingAway
    1005 -> NoStatusReceived
    1006 -> AbnormalClosure
    1012 -> ServiceRestart
    4000 -> UnknownError
    4001 -> UnknownOpcode
    4002 -> DecodeError
    4003 -> NotAuthenticated
    4004 -> Unfixable(BadToken)
    4005 -> AlreadyAuthenticated
    4007 -> InvalidSeq
    4008 -> RateLimited
    4009 -> SessionTimedOut
    4010 -> Unfixable(InvalidShard)
    4011 -> Unfixable(ShardingRequired)
    4012 -> Unfixable(InvalidApiVersion)
    4013 -> Unfixable(InvalidIntents)
    4014 -> Unfixable(DisallowedIntents)
    other -> UnknownCode(other)
  }
}

pub fn from_gateway(code: Option(Int)) -> Disposition {
  case code {
    None -> ReconnectResume
    Some(code) -> disposition(parse(code))
  }
}

fn disposition(code: CloseCode) -> Disposition {
  case code {
    Unfixable(reason) -> Fatal(reason)

    NotAuthenticated | AlreadyAuthenticated | InvalidSeq | SessionTimedOut ->
      ReconnectFresh

    RateLimited -> ReconnectThrottled

    NormalClosure
    | GoingAway
    | NoStatusReceived
    | AbnormalClosure
    | ServiceRestart
    | UnknownError
    | UnknownOpcode
    | DecodeError
    | UnknownCode(_) -> ReconnectResume
  }
}

pub fn code(intent: Intent) -> SendCode {
  case intent {
    Terminal -> sendcode.shutdown
    Reconnect | FreshIdentify -> sendcode.resume
  }
}

pub fn intent_keeps_session(intent: Intent) -> Bool {
  case intent {
    Reconnect -> True
    FreshIdentify | Terminal -> False
  }
}

pub fn describe(code: CloseCode) -> String {
  case code {
    NormalClosure -> "normal closure"
    GoingAway -> "going away"
    NoStatusReceived -> "no status received"
    AbnormalClosure -> "abnormal closure"
    ServiceRestart -> "service restart"
    UnknownError -> "unknown error"
    UnknownOpcode -> "unknown opcode"
    DecodeError -> "decode error"
    NotAuthenticated -> "not authenticated"
    AlreadyAuthenticated -> "already authenticated"
    InvalidSeq -> "invalid seq"
    RateLimited -> "rate limited"
    SessionTimedOut -> "session timed out"
    Unfixable(BadToken) -> "authentication failed"
    Unfixable(InvalidShard) -> "invalid shard"
    Unfixable(ShardingRequired) -> "sharding required"
    Unfixable(InvalidApiVersion) -> "invalid API version"
    Unfixable(InvalidIntents) -> "invalid intents"
    Unfixable(DisallowedIntents) -> "disallowed intents"
    UnknownCode(_) -> "unrecognised close code"
  }
}

pub fn remedy(reason: Reason) -> String {
  case reason {
    BadToken -> "check the bot token"
    InvalidShard -> "check the shard id and shard count"
    ShardingRequired ->
      "the bot is in too many guilds for one connection, shard it"
    InvalidApiVersion ->
      "the gateway version glyde requested is no longer supported"
    InvalidIntents ->
      "the intents bitfield contains a bit Discord does not know"
    DisallowedIntents -> "enable the privileged intents in the developer portal"
  }
}

pub fn session_survives(disposition: Disposition) -> Bool {
  case disposition {
    ReconnectResume | ReconnectThrottled -> True
    ReconnectFresh -> False
    Fatal(_) -> False
  }
}
