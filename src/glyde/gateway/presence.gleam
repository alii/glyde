import gleam/json.{type Json}
import gleam/option.{type Option, None}
import glyde/field.{Absent, Present}
import glyde/wire

pub type Presence {
  Presence(status: Status, activities: List(Activity), afk: Bool)
}

pub type Status {
  Online
  Idle(since: Option(Int))
  DoNotDisturb
  Invisible
  Offline
}

pub type Activity {
  Playing(name: String)
  Streaming(name: String, url: String)
  Listening(name: String)
  Watching(name: String)
  Competing(name: String)
  CustomStatus(text: String)
}

pub fn new(status: Status) -> Presence {
  Presence(status:, activities: [], afk: False)
}

pub fn to_json(presence: Presence) -> Json {
  json.object([
    #("since", json.nullable(idle_since(presence.status), json.int)),
    #("activities", json.array(presence.activities, activity_to_json)),
    #("status", json.string(status_to_string(presence.status))),
    #("afk", json.bool(presence.afk)),
  ])
}

fn idle_since(status: Status) -> Option(Int) {
  case status {
    Idle(since:) -> since
    Online | DoNotDisturb | Invisible | Offline -> None
  }
}

fn activity_to_json(activity: Activity) -> Json {
  let #(kind, name, url, state) = case activity {
    Playing(name:) -> #(0, name, Absent, Absent)
    Streaming(name:, url:) -> #(1, name, Present(url), Absent)
    Listening(name:) -> #(2, name, Absent, Absent)
    Watching(name:) -> #(3, name, Absent, Absent)
    Competing(name:) -> #(5, name, Absent, Absent)
    CustomStatus(text:) -> #(4, "Custom Status", Absent, Present(text))
  }
  wire.object([
    #("name", Present(json.string(name))),
    #("type", Present(json.int(kind))),
    #("url", wire.put(url, json.string)),
    #("state", wire.put(state, json.string)),
  ])
}

fn status_to_string(status: Status) -> String {
  case status {
    Online -> "online"
    Idle(_) -> "idle"
    DoNotDisturb -> "dnd"
    Invisible -> "invisible"
    Offline -> "offline"
  }
}
