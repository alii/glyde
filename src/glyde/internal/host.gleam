import gleam/list
import gleam/string

pub opaque type Host {
  Host(text: String)
}

pub fn host_of(url: String) -> Result(Host, Nil) {
  let after_scheme = case string.split_once(url, "://") {
    Ok(#(_, rest)) -> rest
    Error(Nil) -> url
  }
  let host =
    after_scheme
    |> string.to_graphemes
    |> list.take_while(fn(char) { char != "/" && char != "?" && char != "#" })
    |> string.concat

  case dialable(host) {
    True -> Ok(Host(host))
    False -> Error(Nil)
  }
}

pub fn to_string(host: Host) -> String {
  host.text
}

pub const discord_gateway: Host = Host("gateway.discord.gg")

fn dialable(host: String) -> Bool {
  host != ""
  && !string.contains(host, " ")
  && !string.starts_with(host, ":")
  && !string.ends_with(host, ":")
}
