import gleam/json.{type Json}
import gleam/list
import glyde/field.{type Field, Absent, Present}
import glyde/id
import glyde/wire

pub opaque type AllowedMentions {
  AllowedMentions(
    everyone: Bool,
    users: Targets(id.User),
    roles: Targets(id.Role),
    replied_user: Bool,
  )
}

type Targets(kind) {
  NoTargets
  AllMentioned
  These(List(id.Id(kind)))
}

type MentionKind {
  EveryoneMentions
  RoleMentions
  UserMentions
}

pub const none =
  AllowedMentions(
    everyone: False,
    users: NoTargets,
    roles: NoTargets,
    replied_user: False,
  )

pub const all =
  AllowedMentions(
    everyone: True,
    users: AllMentioned,
    roles: AllMentioned,
    replied_user: True,
  )

pub fn only(
  users users: List(id.UserId),
  roles roles: List(id.RoleId),
) -> AllowedMentions {
  AllowedMentions(
    everyone: False,
    users: These(users),
    roles: These(roles),
    replied_user: False,
  )
}

pub fn everyone_plus(
  users users: List(id.UserId),
  roles roles: List(id.RoleId),
) -> AllowedMentions {
  AllowedMentions(
    everyone: True,
    users: These(users),
    roles: These(roles),
    replied_user: False,
  )
}

pub fn ping_reply(mentions: AllowedMentions, enabled: Bool) -> AllowedMentions {
  AllowedMentions(..mentions, replied_user: enabled)
}

pub fn to_json(mentions: AllowedMentions) -> Json {
  wire.object([
    #("parse", Present(json.array(parse(mentions), mention_kind_to_json))),
    #("roles", ids(mentions.roles)),
    #("users", ids(mentions.users)),
    #("replied_user", Present(json.bool(mentions.replied_user))),
  ])
}

fn parse(mentions: AllowedMentions) -> List(MentionKind) {
  list.flatten([
    parsed(mentions.users, UserMentions),
    parsed(mentions.roles, RoleMentions),
    case mentions.everyone {
      True -> [EveryoneMentions]
      False -> []
    },
  ])
}

fn parsed(targets: Targets(kind), name: MentionKind) -> List(MentionKind) {
  case targets {
    AllMentioned -> [name]
    NoTargets | These(_) -> []
  }
}

fn mention_kind_to_string(kind: MentionKind) -> String {
  case kind {
    EveryoneMentions -> "everyone"
    RoleMentions -> "roles"
    UserMentions -> "users"
  }
}

fn mention_kind_to_json(kind: MentionKind) -> Json {
  json.string(mention_kind_to_string(kind))
}

fn ids(targets: Targets(kind)) -> Field(Json) {
  case targets {
    NoTargets | AllMentioned | These([]) -> Absent
    These(values) -> Present(json.array(values, id.to_json))
  }
}
