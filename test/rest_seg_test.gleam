import gleam/http
import gleam/list
import gleam/option.{None, Some}
import glyde/id
import glyde/rest/route
import glyde/rest/seg

const channel: String = "41771983423143937"

const message: String = "308994132968210433"

const guild: String = "197038439483310086"

const user: String = "80351110224678912"

const hook: String = "1234567890123456789"

const now: Int = 1_700_000_000_000

fn channel_id() -> id.ChannelId {
  id.from_string(channel)
}

fn message_id() -> id.MessageId {
  id.from_string(message)
}

fn guild_id() -> id.GuildId {
  id.from_string(guild)
}

fn user_id() -> id.UserId {
  id.from_string(user)
}

fn webhook_id() -> id.WebhookId {
  id.from_string(hook)
}

fn resolve_table() -> List(#(List(seg.Seg), String, String, route.Major)) {
  [
    #(
      [seg.lit("channels"), seg.channel(channel_id()), seg.lit("messages")],
      "/channels/" <> channel <> "/messages",
      "/channels/{channel.id}/messages",
      route.ChannelMajor(channel),
    ),
    #(
      [
        seg.lit("channels"),
        seg.channel(channel_id()),
        seg.lit("messages"),
        seg.id(message_id()),
      ],
      "/channels/" <> channel <> "/messages/" <> message,
      "/channels/{channel.id}/messages/{id}",
      route.ChannelMajor(channel),
    ),
    #(
      [
        seg.lit("guilds"),
        seg.guild(guild_id()),
        seg.lit("members"),
        seg.id(user_id()),
      ],
      "/guilds/" <> guild <> "/members/" <> user,
      "/guilds/{guild.id}/members/{id}",
      route.GuildMajor(guild),
    ),
    #(
      [seg.lit("users"), seg.lit("@me"), seg.lit("guilds")],
      "/users/@me/guilds",
      "/users/@me/guilds",
      route.NoMajor,
    ),
    #(
      [seg.lit("webhooks"), seg.webhook(webhook_id(), "tok-AAA")],
      "/webhooks/" <> hook <> "/tok-AAA",
      "/webhooks/{webhook.id}/{webhook.token}",
      route.WebhookMajor(hook, route.webhook_token(Some("tok-AAA"))),
    ),
    #(
      [seg.lit("webhooks"), seg.webhook_id(webhook_id())],
      "/webhooks/" <> hook,
      "/webhooks/{webhook.id}",
      route.WebhookMajor(hook, route.webhook_token(None)),
    ),
    #(
      [
        seg.lit("applications"),
        seg.id(webhook_id()),
        seg.lit("guilds"),
        seg.guild(guild_id()),
        seg.lit("commands"),
      ],
      "/applications/" <> hook <> "/guilds/" <> guild <> "/commands",
      "/applications/{id}/guilds/{guild.id}/commands",
      route.GuildMajor(guild),
    ),
    #(
      [
        seg.lit("interactions"),
        seg.id(webhook_id()),
        seg.opaque_text("tok-BBB"),
        seg.lit("callback"),
      ],
      "/interactions/" <> hook <> "/tok-BBB/callback",
      "/interactions/{id}/{opaque}/callback",
      route.NoMajor,
    ),
    #(
      [seg.lit("gateway"), seg.lit("bot")],
      "/gateway/bot",
      "/gateway/bot",
      route.NoMajor,
    ),
  ]
}

pub fn resolve_table_test() {
  list.each(resolve_table(), fn(row) {
    let #(segments, path, template, major) = row
    let resolved = seg.resolve(http.Get, segments)
    assert #(resolved.path, route.template(resolved.route)) == #(path, template)
    assert #(path, route.same_major(route.major(resolved.route), major))
      == #(path, True)
  })
}

pub fn resolve_carries_the_method_and_no_sublimit_test() {
  let resolved =
    seg.resolve(http.Delete, [
      seg.lit("channels"),
      seg.channel(channel_id()),
      seg.lit("messages"),
      seg.id(message_id()),
    ])
  assert route.method(resolved.route) == http.Delete
  assert route.sublimit(resolved.route) == route.NoSublimit
}

pub fn an_empty_path_is_the_root_test() {
  let resolved = seg.resolve(http.Get, [])
  assert resolved.path == "/"
  assert route.template(resolved.route) == "/"
  assert route.same_major(route.major(resolved.route), route.NoMajor)
}

pub fn a_reaction_keeps_its_tail_in_the_url_only_test() {
  let head = [
    seg.lit("channels"),
    seg.channel(channel_id()),
    seg.lit("messages"),
    seg.id(message_id()),
    seg.lit("reactions"),
  ]
  let mine =
    seg.resolve(
      http.Put,
      list.append(head, [seg.reaction("👍"), seg.lit("@me")]),
    )
  let theirs =
    seg.resolve(
      http.Put,
      list.append(head, [seg.reaction("mymoji:" <> message), seg.id(user_id())]),
    )

  assert mine.path
    == "/channels/"
    <> channel
    <> "/messages/"
    <> message
    <> "/reactions/%F0%9F%91%8D/@me"
  assert theirs.path
    == "/channels/"
    <> channel
    <> "/messages/"
    <> message
    <> "/reactions/mymoji%3A"
    <> message
    <> "/"
    <> user

  assert route.template(mine.route)
    == "/channels/{channel.id}/messages/{id}/reactions/{reaction}"
  assert route.key(mine.route, now_ms: now)
    == route.key(theirs.route, now_ms: now)
}

pub fn removing_every_reaction_is_a_different_template_test() {
  let all =
    seg.resolve(http.Delete, [
      seg.lit("channels"),
      seg.channel(channel_id()),
      seg.lit("messages"),
      seg.id(message_id()),
      seg.lit("reactions"),
    ])
  assert route.template(all.route)
    == "/channels/{channel.id}/messages/{id}/reactions"
}

pub fn literals_are_not_encoded_test() {
  let resolved =
    seg.resolve(http.Get, [seg.lit("users"), seg.lit("@me"), seg.lit("~x.y_z")])
  assert resolved.path == "/users/@me/~x.y_z"
}

pub fn loose_text_is_encoded_and_a_literal_is_not_test() {
  let resolved =
    seg.resolve(http.Get, [seg.lit("users"), seg.lit("@me"), seg.loose("a/b")])
  assert resolved.path == "/users/@me/a%2Fb"
  assert route.template(resolved.route) == "/users/@me/a/b"
}

pub fn loose_recognises_a_snowflake_test() {
  let resolved = seg.resolve(http.Get, [seg.lit("users"), seg.loose(user)])
  assert resolved.path == "/users/" <> user
  assert route.template(resolved.route) == "/users/{id}"
}

pub fn an_id_cannot_climb_out_of_its_segment_test() {
  let hostile: id.MessageId = id.from_string("1/../../users/@me")
  let resolved =
    seg.resolve(http.Get, [
      seg.lit("channels"),
      seg.channel(channel_id()),
      seg.lit("messages"),
      seg.id(hostile),
    ])
  assert resolved.path
    == "/channels/" <> channel <> "/messages/1%2F..%2F..%2Fusers%2F%40me"
}

pub fn only_the_first_major_counts_test() {
  let resolved =
    seg.resolve(http.Get, [
      seg.lit("guilds"),
      seg.guild(guild_id()),
      seg.lit("channels"),
      seg.channel(channel_id()),
    ])
  assert route.same_major(route.major(resolved.route), route.GuildMajor(guild))
  assert route.template(resolved.route)
    == "/guilds/{guild.id}/channels/{channel.id}"
}

pub fn a_parsed_route_matches_the_built_one_test() {
  let cases = [
    #(http.Post, [
      seg.lit("channels"),
      seg.channel(channel_id()),
      seg.lit("messages"),
    ]),
    #(http.Delete, [
      seg.lit("channels"),
      seg.channel(channel_id()),
      seg.lit("messages"),
      seg.id(message_id()),
    ]),
    #(http.Put, [
      seg.lit("guilds"),
      seg.guild(guild_id()),
      seg.lit("members"),
      seg.id(user_id()),
      seg.lit("roles"),
      seg.id(message_id()),
    ]),
    #(http.Put, [
      seg.lit("channels"),
      seg.channel(channel_id()),
      seg.lit("messages"),
      seg.id(message_id()),
      seg.lit("reactions"),
      seg.reaction("👍"),
      seg.lit("@me"),
    ]),
    #(http.Delete, [
      seg.lit("channels"),
      seg.channel(channel_id()),
      seg.lit("messages"),
      seg.id(message_id()),
      seg.lit("reactions"),
    ]),
    #(http.Post, [seg.lit("webhooks"), seg.webhook(webhook_id(), "tok-AAA")]),
    #(http.Get, [seg.lit("webhooks"), seg.webhook_id(webhook_id())]),
    #(http.Patch, [
      seg.lit("webhooks"),
      seg.webhook(webhook_id(), "tok-AAA"),
      seg.lit("messages"),
      seg.lit("@original"),
    ]),
    #(http.Post, [
      seg.lit("applications"),
      seg.id(webhook_id()),
      seg.lit("guilds"),
      seg.guild(guild_id()),
      seg.lit("commands"),
    ]),
    #(http.Get, [
      seg.lit("users"),
      seg.lit("@me"),
      seg.lit("guilds"),
      seg.id(guild_id()),
      seg.lit("member"),
    ]),
    #(http.Post, [
      seg.lit("interactions"),
      seg.id(webhook_id()),
      seg.opaque_text("tok-BBB"),
      seg.lit("callback"),
    ]),
    #(http.Get, [seg.lit("gateway"), seg.lit("bot")]),
  ]

  list.each(cases, fn(row) {
    let #(method, segments) = row
    let built = seg.resolve(method, segments)
    let parsed = seg.from_path(method, built.path, route.NoSublimit)
    assert #(built.path, route.key(built.route, now_ms: now))
      == #(built.path, route.key(parsed, now_ms: now))
  })
}

pub fn typed_segments_beat_parsing_a_url_test() {
  let old: id.ChannelId = id.from_string("1234567890123456")
  let built =
    seg.resolve(http.Get, [
      seg.lit("channels"),
      seg.channel(old),
      seg.lit("messages"),
    ])
  let parsed = seg.from_path(http.Get, built.path, route.NoSublimit)

  assert route.same_major(
    route.major(built.route),
    route.ChannelMajor("1234567890123456"),
  )
  assert route.same_major(route.major(parsed), route.NoMajor)
}
