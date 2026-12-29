import booklet.{type Booklet}
import gleam/bit_array
import gleam/dynamic/decode
import gleam/erlang/process.{type Subject}
import gleam/http/request.{type Request}
import gleam/http/response.{type Response}
import gleam/int
import gleam/json
import gleam/list
import gleam/option.{None, Some}
import gleam/otp/static_supervisor as supervisor
import gleam/string
import gleeunit
import glyde
import glyde/embed
import glyde/event
import glyde/gateway/command
import glyde/id
import glyde/intents
import glyde/internal/timing
import glyde/jobs
import glyde/message
import glyde/status
import glyde/testing/frames
import glyde/transport

pub fn main() -> Nil {
  gleeunit.main()
}

type Step {
  Dialled(url: String)
  Wrote(op: Int)
  RefusedWrite(op: Int)
  Dropped
  Posted(path: String)
  Saw(what: String)
  Undecodable(name: String)
}

type Signal {
  Done
  Halted
}

fn await(inbox: Subject(Signal), handlers n: Int) -> Nil {
  let assert Ok(_) = process.receive(inbox, 5000)
  case n {
    0 -> Nil
    _ -> await(inbox, n - 1)
  }
}

fn signal_halt(inbox: Subject(Signal)) -> fn(glyde.Status) -> Nil {
  fn(it) {
    case it {
      status.Halted(_) -> process.send(inbox, Halted)
      _ -> Nil
    }
  }
}

pub fn a_scripted_session_test() {
  let log = booklet.new([])
  let inbox = process.new_subject()

  let assert Ok(_) =
    glyde.new(
      state: Nil,
      token: frames.token,
      intents: intents.new([intents.Guilds, intents.GuildMessages]),
    )
    |> glyde.with_transport(scripted(log, fn(_) { created() }))
    |> glyde.on_status(signal_halt(inbox))
    |> glyde.on_ready(fn(_state, _api, ready) {
      did(log, Saw("ready as " <> id.to_string(ready.me.user.id)))
      process.send(inbox, Done)
    })
    |> glyde.on_message(fn(_state, api, msg) {
      did(log, Saw("message " <> msg.content))
      let assert Ok(_) = message.reply(api, msg, message.text("pong!"))
      process.send(inbox, Done)
    })
    |> glyde.start

  await(inbox, handlers: 3)

  let steps = booklet.get(log)
  assert list.contains(
    steps,
    Dialled("wss://gateway.discord.gg/?v=10&encoding=json"),
  )
  assert list.contains(steps, Wrote(2))
  assert list.contains(steps, Saw("ready as 1000000000000000000"))
  assert list.contains(steps, Saw("message !ping"))
  assert list.count(steps, fn(s) { s == Posted(messages_path) }) == 2
}

const messages_path: String = "/api/v10/channels/1000000000000000002/messages"

pub fn a_reply_carries_its_embed_to_the_wire_test() {
  let log = booklet.new([])
  let bodies = booklet.new([])
  let inbox = process.new_subject()
  let card = embed.new() |> embed.title("pong") |> embed.color(0x5865F2)

  let assert Ok(_) =
    glyde.new(
      state: Nil,
      token: frames.token,
      intents: intents.new([intents.GuildMessages]),
    )
    |> glyde.with_transport(recording(log, bodies))
    |> glyde.on_status(signal_halt(inbox))
    |> glyde.on_message(fn(_state, api, msg) {
      let assert Ok(_) =
        message.reply(api, msg, message.text("hi") |> message.embed(card))
      process.send(inbox, Done)
    })
    |> glyde.start

  await(inbox, handlers: 2)

  let assert [first, ..] = list.reverse(booklet.get(bodies))
  assert first
    == "{\"content\":\"hi\",\"embeds\":[{\"title\":\"pong\",\"color\":5793266}],"
    <> "\"message_reference\":{\"type\":0,\"message_id\":\"1000000000000000001\","
    <> "\"fail_if_not_exists\":true}}"
}

pub fn api_calls_from_outside_a_handler_test() {
  let log = booklet.new([])
  let inbox = process.new_subject()
  let bot =
    glyde.new(
      state: Nil,
      token: frames.token,
      intents: intents.new([intents.Guilds]),
    )
    |> glyde.with_transport(scripted(log, fn(_) { created() }))
    |> glyde.on_status(signal_halt(inbox))

  let assert Ok(_) = glyde.start(bot)
  let assert Ok(posted) =
    message.send(glyde.api(bot), channel(), message.text("from outside"))

  assert posted.id == id.from_string("1000000000000000004")
  assert list.contains(booklet.get(log), Posted(messages_path))
}

pub fn commands_from_outside_a_handler_test() {
  let log = booklet.new([])
  let inbox = process.new_subject()
  let sent = booklet.new(False)
  let bot =
    glyde.new(
      state: Nil,
      token: frames.token,
      intents: intents.new([intents.Guilds]),
    )
    |> glyde.with_transport(
      transport.Transport(..scripted(log, fn(_) { created() }), open: fn(url) {
        did(log, Dialled(url))
        quiet(log, sent, inbox, [
          [transport.Opened],
          [transport.TextMessage(frames.hello(41_250))],
          [
            transport.TextMessage(frames.ready(1, "voice", "gateway.discord.gg")),
          ],
        ])
      }),
    )
    |> glyde.on_status(signal_halt(inbox))
    |> glyde.on_ready(fn(_state, _api, _ready) { process.send(inbox, Done) })
  let join =
    command.UpdateVoiceState(
      guild: id.from_string("1000000000000000005"),
      channel: Some(channel()),
      self_mute: False,
      self_deaf: False,
    )

  assert glyde.command(bot, join) == Error(glyde.NotRunning)

  let assert Ok(_) = glyde.start(bot)
  await(inbox, handlers: 0)
  assert glyde.command(bot, join) == Ok(Nil)
  await(inbox, handlers: 1)

  assert list.contains(booklet.get(log), Wrote(4))
}

fn quiet(
  log: Booklet(List(Step)),
  sent: Booklet(Bool),
  inbox: Subject(Signal),
  remaining: List(List(transport.Event)),
) -> transport.Socket {
  transport.Socket(
    send: fn(text) {
      let op = opcode(text)
      did(log, Wrote(op))
      case op {
        4 -> {
          booklet.set(sent, True)
          process.send(inbox, Done)
        }
        _ -> Nil
      }
      True
    },
    close: fn(_) { Nil },
    drop: fn() { Nil },
    turn: fn(_) {
      case remaining, booklet.get(sent) {
        [next, ..rest], _ -> #(quiet(log, sent, inbox, rest), next)
        [], False -> #(quiet(log, sent, inbox, []), [])
        [], True -> #(quiet(log, sent, inbox, []), [fatal()])
      }
    },
  )
}

fn channel() -> id.ChannelId {
  id.from_string("1000000000000000002")
}

pub fn typed_handlers_get_their_own_dispatch_test() {
  let log = booklet.new([])
  let inbox = process.new_subject()
  let channel_json = json.string("1000000000000000002")
  let deleted =
    json.object([
      #("id", json.string("1000000000000000009")),
      #("channel_id", channel_json),
    ])
  let reacted =
    json.object([
      #("user_id", json.string("1000000000000000003")),
      #("channel_id", channel_json),
      #("message_id", json.string("1000000000000000009")),
      #(
        "emoji",
        json.object([#("id", json.null()), #("name", json.string("👍"))]),
      ),
      #("burst", json.bool(False)),
      #("type", json.int(0)),
    ])
  let session = [
    [transport.Opened],
    [transport.TextMessage(frames.hello(41_250))],
    [transport.TextMessage(frames.ready(1, "typed", "gateway.discord.gg"))],
    [transport.TextMessage(frames.dispatch("MESSAGE_DELETE", 2, deleted))],
    [
      transport.TextMessage(frames.dispatch("MESSAGE_REACTION_ADD", 3, reacted)),
    ],
    [fatal()],
  ]

  let assert Ok(_) =
    glyde.new(
      state: Nil,
      token: frames.token,
      intents: intents.new([intents.Guilds]),
    )
    |> glyde.with_transport(
      transport.Transport(..scripted(log, fn(_) { created() }), open: fn(url) {
        did(log, Dialled(url))
        socket(log, session)
      }),
    )
    |> glyde.on_status(signal_halt(inbox))
    |> glyde.on_message(fn(_state, _api, msg) {
      did(log, Saw("message " <> msg.content))
    })
    |> glyde.on_message_delete(fn(_state, _api, message_id, _channel, _guild) {
      did(log, Saw("deleted " <> id.to_string(message_id)))
    })
    |> glyde.on_reaction_add(fn(_state, _api, added) {
      did(log, Saw("reacted " <> id.to_string(added.message_id)))
    })
    |> glyde.on_event(fn(_state, _api, _event) { process.send(inbox, Done) })
    |> glyde.start

  await(inbox, handlers: 3)

  let steps = booklet.get(log)
  assert list.contains(steps, Saw("deleted 1000000000000000009"))
  assert list.contains(steps, Saw("reacted 1000000000000000009"))
  assert !list.any(steps, fn(step) {
    case step {
      Saw("message " <> _) -> True
      _ -> False
    }
  })
}

pub fn voice_handlers_get_their_own_dispatch_test() {
  let log = booklet.new([])
  let inbox = process.new_subject()
  let guild_json = json.string("1000000000000000005")
  let state =
    json.object([
      #("guild_id", guild_json),
      #("channel_id", json.string("1000000000000000002")),
      #("user_id", json.string("1000000000000000003")),
      #("session_id", json.string("voice-session")),
      #("deaf", json.bool(False)),
      #("mute", json.bool(False)),
      #("self_deaf", json.bool(True)),
      #("self_mute", json.bool(False)),
      #("self_video", json.bool(False)),
      #("suppress", json.bool(False)),
      #("request_to_speak_timestamp", json.null()),
    ])
  let server =
    json.object([
      #("token", json.string("voice-token")),
      #("guild_id", guild_json),
      #("endpoint", json.string("c-lhr05-1.discord.media:443")),
    ])
  let session = [
    [transport.Opened],
    [transport.TextMessage(frames.hello(41_250))],
    [transport.TextMessage(frames.ready(1, "voice", "gateway.discord.gg"))],
    [transport.TextMessage(frames.dispatch("VOICE_STATE_UPDATE", 2, state))],
    [transport.TextMessage(frames.dispatch("VOICE_SERVER_UPDATE", 3, server))],
    [fatal()],
  ]

  let assert Ok(_) =
    glyde.new(
      state: Nil,
      token: frames.token,
      intents: intents.new([intents.Guilds, intents.GuildVoiceStates]),
    )
    |> glyde.with_transport(
      transport.Transport(..scripted(log, fn(_) { created() }), open: fn(url) {
        did(log, Dialled(url))
        socket(log, session)
      }),
    )
    |> glyde.on_status(signal_halt(inbox))
    |> glyde.on_voice_state_update(fn(_state, _api, voice) {
      did(log, Saw("state " <> voice.session_id))
    })
    |> glyde.on_voice_server_update(fn(_state, _api, token, guild, endpoint) {
      let endpoint = option.unwrap(endpoint, "gone")
      did(log, Saw(token <> " " <> id.to_string(guild) <> " " <> endpoint))
    })
    |> glyde.on_event(fn(_state, _api, _event) { process.send(inbox, Done) })
    |> glyde.start

  await(inbox, handlers: 3)

  let steps = booklet.get(log)
  assert list.contains(steps, Saw("state voice-session"))
  assert list.contains(
    steps,
    Saw("voice-token 1000000000000000005 c-lhr05-1.discord.media:443"),
  )
}

pub fn a_429_is_waited_out_and_retried_test() {
  let log = booklet.new([])
  let tries = booklet.new(0)
  let inbox = process.new_subject()

  let assert Ok(_) =
    glyde.new(
      state: Nil,
      token: frames.token,
      intents: intents.new([intents.GuildMessages]),
    )
    |> glyde.with_transport(
      scripted(log, fn(_) {
        case bump(tries) {
          1 -> too_fast(0)
          _ -> created()
        }
      }),
    )
    |> glyde.on_status(signal_halt(inbox))
    |> glyde.on_message(fn(_state, api, msg) {
      let assert Ok(posted) =
        message.send(api, msg.channel_id, message.text("pong!"))
      did(log, Saw("posted " <> id.to_string(posted.id)))
      process.send(inbox, Done)
    })
    |> glyde.start

  await(inbox, handlers: 2)

  let steps = booklet.get(log)
  assert list.count(steps, fn(s) { s == Posted(messages_path) }) >= 3
  assert list.contains(steps, Saw("posted 1000000000000000004"))
}

pub fn schema_drift_reaches_the_status_handler_test() {
  let log = booklet.new([])
  let inbox = process.new_subject()

  let assert Ok(_) =
    glyde.new(
      state: Nil,
      token: frames.token,
      intents: intents.new([intents.GuildMessages]),
    )
    |> glyde.with_transport(drifted(log))
    |> glyde.on_status(fn(it) {
      case it {
        status.Undecodable(name:, errors:) -> {
          assert errors != []
          did(log, Undecodable(name))
        }
        status.Halted(_) -> process.send(inbox, Halted)
        _ -> Nil
      }
    })
    |> glyde.on_event(fn(_state, _api, seen) {
      case seen {
        event.Raw(name:, data: _) -> did(log, Saw("raw " <> name))
        _ -> Nil
      }
      process.send(inbox, Done)
    })
    |> glyde.start

  await(inbox, handlers: 2)

  let steps = booklet.get(log)
  assert list.contains(steps, Undecodable("MESSAGE_CREATE"))
  assert list.contains(steps, Saw("raw MESSAGE_CREATE"))
}

pub fn a_refused_write_becomes_a_close_test() {
  let log = booklet.new([])
  let inbox = process.new_subject()

  let assert Ok(_) =
    glyde.new(
      state: Nil,
      token: frames.token,
      intents: intents.new([intents.Guilds]),
    )
    |> glyde.with_transport(refusing(log))
    |> glyde.on_status(signal_halt(inbox))
    |> glyde.start

  await(inbox, handlers: 0)

  let steps = list.reverse(booklet.get(log))
  assert steps
    == [
      Dialled("wss://gateway.discord.gg/?v=10&encoding=json"),
      RefusedWrite(2),
      Dropped,
      Dialled("wss://gateway.discord.gg/?v=10&encoding=json"),
    ]
}

pub fn handlers_share_state_and_run_in_order_test() {
  let log = booklet.new([])
  let inbox = process.new_subject()

  let assert Ok(_) =
    glyde.new(
      state: [],
      token: frames.token,
      intents: intents.new([intents.GuildMessages]),
    )
    |> glyde.with_transport(scripted(log, fn(_) { created() }))
    |> glyde.on_status(signal_halt(inbox))
    |> glyde.on_ready(fn(seen, _api, _ready) { ["ready", ..seen] })
    |> glyde.on_message(fn(seen, _api, msg) { [id.to_string(msg.id), ..seen] })
    |> glyde.on_message(fn(seen, _api, _msg) {
      did(log, Saw(string.join(list.reverse(seen), " ")))
      process.send(inbox, Done)
      ["second", ..seen]
    })
    |> glyde.start

  await(inbox, handlers: 2)
  assert list.contains(
    booklet.get(log),
    Saw("ready 1000000000000000001 second 1000000000000000005"),
  )
}

pub fn a_slow_handler_does_not_hold_up_the_shard_test() {
  let log = booklet.new([])
  let halted = booklet.new(False)
  let inbox = process.new_subject()

  let assert Ok(_) =
    glyde.new(
      state: Nil,
      token: frames.token,
      intents: intents.new([intents.GuildMessages]),
    )
    |> glyde.with_transport(scripted(log, fn(_) { created() }))
    |> glyde.on_status(fn(it) {
      case it {
        status.Halted(_) -> booklet.set(halted, True)
        _ -> Nil
      }
    })
    |> glyde.on_message(fn(_state, _api, _msg) {
      wait_until(fn() { booklet.get(halted) })
      process.send(inbox, Done)
    })
    |> glyde.start

  await(inbox, handlers: 1)
}

pub fn crashing_handlers_restart_with_the_first_state_test() {
  let log = booklet.new([])
  let handler = booklet.new(None)
  let inbox = process.new_subject()
  let message = fn(seq, id) {
    transport.TextMessage(frames.dispatch("MESSAGE_CREATE", seq, ping(id)))
  }
  let after_crash = fn(event) {
    fn() {
      case booklet.get(handler) {
        None -> Error(Nil)
        Some(#(pid, crash)) -> {
          booklet.set(handler, None)
          let monitor = process.monitor(pid)
          process.send(crash, Nil)
          let assert Ok(_) =
            process.new_selector()
            |> process.select_specific_monitor(monitor, fn(down) { down })
            |> process.selector_receive(1000)
          Ok([event])
        }
      }
    }
  }
  let turns = [
    fn() { Ok([transport.Opened]) },
    fn() { Ok([transport.TextMessage(frames.hello(41_250))]) },
    fn() {
      Ok([
        transport.TextMessage(frames.ready(1, "crashy", "gateway.discord.gg")),
      ])
    },
    fn() { Ok([message(2, "1")]) },
    after_crash(message(3, "1")),
    after_crash(message(4, "1")),
    after_crash(message(5, "1")),
    after_crash(message(6, "5")),
    fn() { Ok([fatal()]) },
  ]

  let assert Ok(_) =
    glyde.new(
      state: 0,
      token: frames.token,
      intents: intents.new([intents.GuildMessages]),
    )
    |> glyde.with_transport(
      transport.Transport(..scripted(log, fn(_) { created() }), open: fn(url) {
        did(log, Dialled(url))
        stepped(log, turns)
      }),
    )
    |> glyde.on_status(signal_halt(inbox))
    |> glyde.on_event(fn(count, _api, _event) { count + 1 })
    |> glyde.on_message(fn(count, _api, msg) {
      case msg.id == first_id() {
        True -> {
          let crash = process.new_subject()
          booklet.set(handler, Some(#(process.self(), crash)))
          let assert Ok(Nil) = process.receive(crash, 1000)
          panic as "handler crashes"
        }
        False -> {
          did(log, Saw("count " <> int.to_string(count)))
          process.send(inbox, Done)
          count
        }
      }
    })
    |> glyde.start

  await(inbox, handlers: 1)
  let steps = booklet.get(log)
  assert list.contains(steps, Saw("count 1"))
  assert list.count(steps, fn(step) {
      case step {
        Dialled(_) -> True
        _ -> False
      }
    })
    == 1
}

fn wait_until(ready: fn() -> Bool) -> Nil {
  case ready() {
    True -> Nil
    False -> {
      process.sleep(1)
      wait_until(ready)
    }
  }
}

fn stepped(
  log: Booklet(List(Step)),
  turns: List(fn() -> Result(List(transport.Event), Nil)),
) -> transport.Socket {
  transport.Socket(..socket(log, []), turn: fn(_) {
    case turns {
      [] -> #(stepped(log, []), [fatal()])
      [next, ..rest] ->
        case next() {
          Ok(events) -> #(stepped(log, rest), events)
          Error(Nil) -> {
            process.sleep(1)
            #(stepped(log, turns), [])
          }
        }
    }
  })
}

pub fn a_handler_can_reply_from_a_job_test() {
  let log = booklet.new([])
  let inbox = process.new_subject()

  let assert Ok(_) =
    glyde.new(
      state: Nil,
      token: frames.token,
      intents: intents.new([intents.GuildMessages]),
    )
    |> glyde.with_transport(scripted(log, fn(_) { created() }))
    |> glyde.on_message(fn(_state, api, msg) {
      let handler = process.self()
      jobs.run(api, fn() {
        assert process.self() != handler
        let assert Ok(_) = message.reply(api, msg, message.text("pong!"))
        process.send(inbox, Done)
      })
      Nil
    })
    |> glyde.start

  await(inbox, handlers: 1)
  assert list.count(booklet.get(log), fn(s) { s == Posted(messages_path) }) == 2
}

pub fn a_supervised_session_test() {
  let log = booklet.new([])
  let inbox = process.new_subject()

  let bot =
    glyde.new(
      state: Nil,
      token: frames.token,
      intents: intents.new([intents.Guilds, intents.GuildMessages]),
    )
    |> glyde.with_transport(scripted(log, fn(_) { created() }))
    |> glyde.on_status(signal_halt(inbox))
    |> glyde.on_ready(fn(_state, _api, _ready) { process.send(inbox, Done) })
    |> glyde.on_message(fn(_state, _api, msg) {
      did(log, Saw("supervised saw " <> msg.content))
      process.send(inbox, Done)
    })

  let assert Ok(_) =
    supervisor.new(supervisor.OneForOne)
    |> supervisor.add(glyde.supervised(bot))
    |> supervisor.start

  await(inbox, handlers: 3)
  assert list.contains(booklet.get(log), Saw("supervised saw !ping"))
}

fn first_id() -> id.MessageId {
  id.from_string("1000000000000000001")
}

fn bump(counter: Booklet(Int)) -> Int {
  booklet.update(counter, fn(count) { count + 1 })
  booklet.get(counter)
}

fn fatal() -> transport.Event {
  transport.Closed(4004, "Authentication failed", None)
}

fn created() -> Response(BitArray) {
  response.set_body(response.new(200), <<
    "{\"id\":\"1000000000000000004\",\"channel_id\":\"1000000000000000002\",\"author\":{\"id\":\"1000000000000000003\"},\"type\":0}":utf8,
  >>)
}

fn too_fast(seconds: Int) -> Response(BitArray) {
  let s = case seconds {
    0 -> "0"
    _ -> "1"
  }
  response.new(429)
  |> response.set_header("retry-after", s)
  |> response.set_header("x-ratelimit-scope", "user")
  |> response.set_body(<<
    "{\"message\":\"You are being rate limited.\",\"retry_after\":":utf8,
    s:utf8,
    ",\"global\":false}":utf8,
  >>)
}

fn scripted(
  log: Booklet(List(Step)),
  answer: fn(Request(BitArray)) -> Response(BitArray),
) -> transport.Transport {
  transport.Transport(
    open: fn(url) {
      did(log, Dialled(url))
      socket(log, script())
    },
    request: fn(built) {
      did(log, Posted(built.path))
      Ok(answer(built))
    },
    now: timing.now,
    idle: fn(_) { Nil },
  )
}

fn recording(
  log: Booklet(List(Step)),
  bodies: Booklet(List(String)),
) -> transport.Transport {
  let base = scripted(log, fn(_) { created() })
  transport.Transport(..base, request: fn(built: Request(BitArray)) {
    let assert Ok(text) = bit_array.to_string(built.body)
    booklet.update(bodies, fn(seen) { [text, ..seen] })
    base.request(built)
  })
}

fn script() -> List(List(transport.Event)) {
  [
    [transport.Opened],
    [transport.TextMessage(frames.hello(41_250))],
    [
      transport.TextMessage(frames.ready(
        1,
        "scripted-session",
        "gateway-us-east1-b.discord.gg",
      )),
    ],
    [transport.TextMessage(frames.dispatch("MESSAGE_CREATE", 2, ping("1")))],
    [transport.TextMessage(frames.dispatch("MESSAGE_CREATE", 3, ping("5")))],
    [fatal()],
  ]
}

fn ping(id: String) -> json.Json {
  json.object([
    #("id", json.string("100000000000000000" <> id)),
    #("channel_id", json.string("1000000000000000002")),
    #("author", json.object([#("id", json.string("1000000000000000003"))])),
    #("content", json.string("!ping")),
    #("type", json.int(0)),
  ])
}

fn socket(
  log: Booklet(List(Step)),
  remaining: List(List(transport.Event)),
) -> transport.Socket {
  transport.Socket(
    send: fn(text) {
      did(log, Wrote(opcode(text)))
      True
    },
    close: fn(_) { Nil },
    drop: fn() { Nil },
    turn: fn(_) {
      case remaining {
        [] -> #(socket(log, []), [fatal()])
        [next, ..rest] -> #(socket(log, rest), next)
      }
    },
  )
}

fn drifted(log: Booklet(List(Step))) -> transport.Transport {
  transport.Transport(
    open: fn(url) {
      did(log, Dialled(url))
      socket(log, [
        [transport.Opened],
        [transport.TextMessage(frames.hello(41_250))],
        [
          transport.TextMessage(frames.ready(
            1,
            "drifted-session",
            "gateway-us-east1-b.discord.gg",
          )),
        ],
        [
          transport.TextMessage(frames.dispatch(
            "MESSAGE_CREATE",
            2,
            json.object([#("channel_id", json.string("1000000000000000002"))]),
          )),
        ],
        [fatal()],
      ])
    },
    request: fn(_) { panic as "this bot never calls REST" },
    now: timing.now,
    idle: fn(_) { Nil },
  )
}

fn refusing(log: Booklet(List(Step))) -> transport.Transport {
  let clock = booklet.new(0)
  let dials = booklet.new(0)

  transport.Transport(
    open: fn(url) {
      did(log, Dialled(url))
      case bump(dials) {
        1 ->
          deaf(log, [
            [transport.Opened],
            [transport.TextMessage(frames.hello(41_250))],
          ])
        _ -> socket(log, [[transport.Opened], [fatal()]])
      }
    },
    request: fn(_) { panic as "this bot never calls REST" },
    now: fn() { booklet.get(clock) },
    idle: fn(in_ms) { booklet.set(clock, booklet.get(clock) + in_ms) },
  )
}

fn deaf(
  log: Booklet(List(Step)),
  remaining: List(List(transport.Event)),
) -> transport.Socket {
  transport.Socket(
    send: fn(text) {
      did(log, RefusedWrite(opcode(text)))
      False
    },
    close: fn(_) { Nil },
    drop: fn() { did(log, Dropped) },
    turn: fn(_) {
      case remaining {
        [] -> #(deaf(log, []), [transport.Closed(1006, "", None)])
        [next, ..rest] -> #(deaf(log, rest), next)
      }
    },
  )
}

fn opcode(text: String) -> Int {
  case json.parse(text, decode.at(["op"], decode.int)) {
    Ok(op) -> op
    Error(_) -> -1
  }
}

fn did(log: Booklet(List(Step)), step: Step) -> Nil {
  booklet.update(log, fn(seen) { [step, ..seen] })
  Nil
}
