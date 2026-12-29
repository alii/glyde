import gleam/int
import gleam/json.{type Json}
import gleam/list

pub opaque type Intents {
  Intents(bits: Int)
}

pub type Intent {
  Guilds
  GuildMembers
  GuildModeration
  GuildExpressions
  GuildIntegrations
  GuildWebhooks
  GuildInvites
  GuildVoiceStates
  GuildPresences
  GuildMessages
  GuildMessageReactions
  GuildMessageTyping
  DirectMessages
  DirectMessageReactions
  DirectMessageTyping
  MessageContent
  GuildScheduledEvents
  AutoModerationConfiguration
  AutoModerationExecution
  GuildMessagePolls
  DirectMessagePolls
}

pub fn all_intents() -> List(Intent) {
  [
    Guilds,
    GuildMembers,
    GuildModeration,
    GuildExpressions,
    GuildIntegrations,
    GuildWebhooks,
    GuildInvites,
    GuildVoiceStates,
    GuildPresences,
    GuildMessages,
    GuildMessageReactions,
    GuildMessageTyping,
    DirectMessages,
    DirectMessageReactions,
    DirectMessageTyping,
    MessageContent,
    GuildScheduledEvents,
    AutoModerationConfiguration,
    AutoModerationExecution,
    GuildMessagePolls,
    DirectMessagePolls,
  ]
}

pub fn bit_index(intent: Intent) -> Int {
  case intent {
    Guilds -> 0
    GuildMembers -> 1
    GuildModeration -> 2
    GuildExpressions -> 3
    GuildIntegrations -> 4
    GuildWebhooks -> 5
    GuildInvites -> 6
    GuildVoiceStates -> 7
    GuildPresences -> 8
    GuildMessages -> 9
    GuildMessageReactions -> 10
    GuildMessageTyping -> 11
    DirectMessages -> 12
    DirectMessageReactions -> 13
    DirectMessageTyping -> 14
    MessageContent -> 15
    GuildScheduledEvents -> 16
    AutoModerationConfiguration -> 20
    AutoModerationExecution -> 21
    GuildMessagePolls -> 24
    DirectMessagePolls -> 25
  }
}

fn mask(intent: Intent) -> Int {
  int.bitwise_shift_left(1, bit_index(intent))
}

pub fn privileged() -> List(Intent) {
  list.filter(all_intents(), is_privileged)
}

pub fn is_privileged(intent: Intent) -> Bool {
  case intent {
    GuildMembers | GuildPresences | MessageContent -> True
    Guilds
    | GuildModeration
    | GuildExpressions
    | GuildIntegrations
    | GuildWebhooks
    | GuildInvites
    | GuildVoiceStates
    | GuildMessages
    | GuildMessageReactions
    | GuildMessageTyping
    | DirectMessages
    | DirectMessageReactions
    | DirectMessageTyping
    | GuildScheduledEvents
    | AutoModerationConfiguration
    | AutoModerationExecution
    | GuildMessagePolls
    | DirectMessagePolls -> False
  }
}

pub fn new(intents intents: List(Intent)) -> Intents {
  list.fold(intents, Intents(0), add)
}

pub fn none() -> Intents {
  Intents(0)
}

pub fn all() -> Intents {
  new(all_intents())
}

pub fn all_unprivileged() -> Intents {
  new(list.filter(all_intents(), fn(i) { !is_privileged(i) }))
}

pub fn add(intents: Intents, intent: Intent) -> Intents {
  Intents(int.bitwise_or(intents.bits, mask(intent)))
}

pub fn remove(intents: Intents, intent: Intent) -> Intents {
  Intents(int.bitwise_and(intents.bits, int.bitwise_not(mask(intent))))
}

pub fn contains(intents: Intents, intent: Intent) -> Bool {
  int.bitwise_and(intents.bits, mask(intent)) != 0
}

pub fn union(a: Intents, b: Intents) -> Intents {
  Intents(int.bitwise_or(a.bits, b.bits))
}

pub fn to_list(intents: Intents) -> List(Intent) {
  list.filter(all_intents(), contains(intents, _))
}

pub fn privileged_in(intents: Intents) -> List(Intent) {
  list.filter(to_list(intents), is_privileged)
}

pub fn to_int(intents: Intents) -> Int {
  intents.bits
}

pub fn to_json(intents: Intents) -> Json {
  json.int(intents.bits)
}
