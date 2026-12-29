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

pub fn parse(code: Int) -> Result(CloseCode, Int) {
  case code {
    1000 -> Ok(NormalClosure)
    1001 -> Ok(GoingAway)
    1005 -> Ok(NoStatusReceived)
    1006 -> Ok(AbnormalClosure)
    1012 -> Ok(ServiceRestart)
    4000 -> Ok(UnknownError)
    4001 -> Ok(UnknownOpcode)
    4002 -> Ok(DecodeError)
    4003 -> Ok(NotAuthenticated)
    4004 -> Ok(Unfixable(BadToken))
    4005 -> Ok(AlreadyAuthenticated)
    4007 -> Ok(InvalidSeq)
    4008 -> Ok(RateLimited)
    4009 -> Ok(SessionTimedOut)
    4010 -> Ok(Unfixable(InvalidShard))
    4011 -> Ok(Unfixable(ShardingRequired))
    4012 -> Ok(Unfixable(InvalidApiVersion))
    4013 -> Ok(Unfixable(InvalidIntents))
    4014 -> Ok(Unfixable(DisallowedIntents))
    unknown -> Error(unknown)
  }
}

pub fn from_gateway(code: Option(Int)) -> Disposition {
  case code {
    None -> ReconnectResume
    Some(code) -> disposition(parse(code))
  }
}

fn disposition(code: Result(CloseCode, Int)) -> Disposition {
  case code {
    Ok(Unfixable(reason)) -> Fatal(reason)

    Ok(NotAuthenticated)
    | Ok(AlreadyAuthenticated)
    | Ok(InvalidSeq)
    | Ok(SessionTimedOut) -> ReconnectFresh

    Ok(RateLimited) -> ReconnectThrottled

    Ok(NormalClosure)
    | Ok(GoingAway)
    | Ok(NoStatusReceived)
    | Ok(AbnormalClosure)
    | Ok(ServiceRestart)
    | Ok(UnknownError)
    | Ok(UnknownOpcode)
    | Ok(DecodeError)
    | Error(_unknown) -> ReconnectResume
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

pub fn describe(code: Result(CloseCode, Int)) -> String {
  case code {
    Ok(NormalClosure) -> "normal closure"
    Ok(GoingAway) -> "going away"
    Ok(NoStatusReceived) -> "no status received"
    Ok(AbnormalClosure) -> "abnormal closure"
    Ok(ServiceRestart) -> "service restart"
    Ok(UnknownError) -> "unknown error"
    Ok(UnknownOpcode) -> "unknown opcode"
    Ok(DecodeError) -> "decode error"
    Ok(NotAuthenticated) -> "not authenticated"
    Ok(AlreadyAuthenticated) -> "already authenticated"
    Ok(InvalidSeq) -> "invalid seq"
    Ok(RateLimited) -> "rate limited"
    Ok(SessionTimedOut) -> "session timed out"
    Ok(Unfixable(BadToken)) -> "authentication failed"
    Ok(Unfixable(InvalidShard)) -> "invalid shard"
    Ok(Unfixable(ShardingRequired)) -> "sharding required"
    Ok(Unfixable(InvalidApiVersion)) -> "invalid API version"
    Ok(Unfixable(InvalidIntents)) -> "invalid intents"
    Ok(Unfixable(DisallowedIntents)) -> "disallowed intents"
    Error(_unknown) -> "unrecognised close code"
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
