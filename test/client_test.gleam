import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string
import glyde/client
import glyde/gateway
import glyde/gateway/command
import glyde/gateway/frame
import glyde/gateway/presence
import glyde/id
import glyde/intents
import glyde/rng
import glyde/token
import glyde/websocket/sendcode

type Call {
  Dialled(conn: gateway.Conn, host: String, path: String)
  Sent(op: frame.SendOp, text: String)
  Shut(code: Int)
  Dropped
  Armed(timer: gateway.Timer, in_ms: Int)
  Cancelled(timer: gateway.Timer)
  SlotWanted(conn: gateway.Conn)
  SlotFreed(conn: gateway.Conn)
  Inflating(bytes: BitArray)
  ContextReset(conn: gateway.Conn)
  Saw(event: gateway.Event)
  Noted(notice: gateway.Notice)
}

type Fake {
  Fake(
    log: List(Call),
    conn: Option(gateway.Conn),
    timers: List(#(gateway.Timer, gateway.Stamp)),
    inflate: Option(#(gateway.Conn, gateway.Stamp)),
  )
}

fn nothing() -> Fake {
  Fake(log: [], conn: None, timers: [], inflate: None)
}

fn did(fake: Fake, call: Call) -> Fake {
  Fake(..fake, log: [call, ..fake.log])
}

fn recording() -> client.Transport(Fake) {
  client.Transport(
    open: fn(fake, conn, host, path) {
      let host = gateway.host_to_string(host)
      Fake(..did(fake, Dialled(conn, host, path)), conn: Some(conn))
    },
    send: fn(fake, payload: frame.Outbound) {
      did(
        fake,
        Sent(op: frame.outbound_op(payload), text: frame.outbound_text(payload)),
      )
    },
    close: fn(fake, code) { did(fake, Shut(sendcode.to_int(code))) },
    drop: fn(fake) { did(fake, Dropped) },
    arm: fn(fake, timer, in_ms, stamp) {
      let fake = did(fake, Armed(timer, in_ms))
      Fake(..fake, timers: list.key_set(fake.timers, timer, stamp))
    },
    cancel: fn(fake, timer) {
      let fake = did(fake, Cancelled(timer))
      Fake(..fake, timers: drop_key(fake.timers, timer))
    },
  )
}

fn coordinator() -> client.Slots(Fake) {
  client.Fleet(
    request: fn(fake, conn) { did(fake, SlotWanted(conn)) },
    release: fn(fake, conn) { did(fake, SlotFreed(conn)) },
  )
}

fn zlib() -> client.Inflater(Fake) {
  client.Zlib(
    inflate: fn(fake, conn, stamp, bytes) {
      Fake(..did(fake, Inflating(bytes)), inflate: Some(#(conn, stamp)))
    },
    reset: fn(fake, conn) {
      Fake(..did(fake, ContextReset(conn)), inflate: None)
    },
  )
}

fn drop_key(pairs: List(#(k, v)), key: k) -> List(#(k, v)) {
  list.filter(pairs, fn(pair) { pair.0 != key })
}

const interval = 41_250

const handshake_ms = 30_000

const identify =
  "{\"op\":2,\"d\":{\"token\":\"tok\",\"properties\":{\"os\":\"test\",\"browser\":\"glyde\",\"device\":\"glyde\"},\"compress\":false,\"large_threshold\":50,\"shard\":[0,1],\"intents\":0}}"

fn conf() -> gateway.Config {
  gateway.Config(
    ..gateway.config(token: token.new("tok"), intents: intents.none()),
    properties: gateway.properties(
      os: "test",
      browser: "glyde",
      device: "glyde",
    ),
  )
}

fn around(shard: gateway.Shard) -> client.Bot(Fake) {
  client.from_shard(
    shard: gateway.with_rng(shard, rng.fixed(0)),
    state: nothing(),
    transport: recording(),
  )
  |> client.on_event(fn(fake, event) { client.keep(did(fake, Saw(event))) })
  |> client.on_notice(fn(fake, notice) { did(fake, Noted(notice)) })
}

fn bot() -> client.Bot(Fake) {
  around(gateway.new(config: conf(), seed: 1))
}

fn host(text: String) -> gateway.Host {
  let assert Ok(host) = gateway.host_of(text)
  host
}

fn stored() -> gateway.Session {
  gateway.Session(id: "sess", resume_host: host("resume.discord.gg"), seq: 1337)
}

fn hello() -> String {
  "{\"t\":null,\"s\":null,\"op\":10,\"d\":{\"heartbeat_interval\":41250}}"
}

fn ready() -> String {
  "{\"op\":0,\"s\":1,\"t\":\"READY\",\"d\":{\"session_id\":\"sess\",\"resume_gateway_url\":\"wss://resume.discord.gg\",\"user\":{\"id\":\"80351110224678912\"},\"guilds\":[{},{}]}}"
}

fn dispatch(seq: Int, name: String) -> String {
  "{\"op\":0,\"s\":"
  <> int.to_string(seq)
  <> ",\"t\":\""
  <> name
  <> "\",\"d\":{\"a\":1}}"
}

fn log(bot: client.Bot(Fake)) -> List(Call) {
  list.reverse(client.state(bot).log)
}

fn afresh(bot: client.Bot(Fake)) -> client.Bot(Fake) {
  client.update(bot, fn(fake) { Fake(..fake, log: []) })
}

fn socket(bot: client.Bot(Fake)) -> gateway.Conn {
  let assert Some(conn) = client.state(bot).conn
  conn
}

fn fire(bot: client.Bot(Fake), timer: gateway.Timer) -> client.Bot(Fake) {
  let assert Ok(stamp) = list.key_find(client.state(bot).timers, timer)
  client.timer_fired(bot, timer, stamp)
}

fn outstanding(bot: client.Bot(Fake)) -> List(String) {
  client.state(bot).timers
  |> list.map(fn(pair) { string.inspect(pair.0) })
  |> list.sort(string.compare)
}

fn plain(calls: List(Call)) -> List(Call) {
  list.filter(calls, fn(call) {
    case call {
      Saw(gateway.Dispatch(_, _, _)) -> False
      _ -> True
    }
  })
}

fn dispatched(calls: List(Call)) -> List(#(String, Int)) {
  list.filter_map(calls, fn(call) {
    case call {
      Saw(gateway.Dispatch(name:, seq:, data: _)) -> Ok(#(name, seq))
      _ -> Error(Nil)
    }
  })
}

fn sent(calls: List(Call)) -> List(String) {
  list.filter_map(calls, fn(call) {
    case call {
      Sent(text:, ..) -> Ok(text)
      _ -> Error(Nil)
    }
  })
}

fn greeting() -> client.Bot(Fake) {
  let bot = fire(client.start(bot()), gateway.Reconnect)
  client.opened(bot, socket(bot))
}

fn identifying() -> client.Bot(Fake) {
  let bot = greeting()
  client.received(bot, socket(bot), hello())
}

fn live() -> client.Bot(Fake) {
  let bot = identifying()
  client.received(bot, socket(bot), ready())
}

fn fleet_greeting() -> client.Bot(Fake) {
  let bot = client.with_slots(bot(), coordinator())
  let bot = fire(client.start(bot), gateway.Reconnect)
  client.opened(bot, socket(bot))
}

pub fn a_whole_connection_reaches_the_transport_test() {
  let bot = client.start(bot())
  let bot = fire(bot, gateway.Reconnect)
  let bot = client.opened(bot, socket(bot))
  let bot = client.received(bot, socket(bot), hello())
  let bot = client.received(bot, socket(bot), ready())

  assert plain(log(bot))
    == [
      Cancelled(gateway.Heartbeat),
      Cancelled(gateway.Handshake),
      Cancelled(gateway.Commands),
      Armed(gateway.Reconnect, 0),
      Dialled(gateway.Conn(5), "gateway.discord.gg", "/?v=10&encoding=json"),
      Armed(gateway.Handshake, handshake_ms),
      Cancelled(gateway.Handshake),
      Armed(gateway.Heartbeat, 0),
      Noted(gateway.AwaitingIdentifySlot),
      Sent(frame.SendIdentify, identify),
      Armed(gateway.Handshake, handshake_ms),
      Cancelled(gateway.Handshake),
      Cancelled(gateway.Reconnect),
      Cancelled(gateway.Commands),
      Saw(gateway.Ready(
        session_id: "sess",
        user: id.from_string("80351110224678912"),
        resume_host: host("resume.discord.gg"),
        guild_count: 2,
      )),
    ]
  assert dispatched(log(bot)) == [#("READY", 1)]
  assert outstanding(bot) == ["Heartbeat"]
  assert client.is_terminal(bot) == False
}

pub fn a_bot_with_no_transport_still_advances_test() {
  let bare =
    client.new(
      token: "tok",
      intents: intents.none(),
      transport: client.discarding(),
    )
  assert gateway.phase(client.shard(client.start(bare)))
    == gateway.Waiting(gateway.Identify)
}

pub fn new_is_the_default_config_test() {
  let bare =
    client.new(
      token: "tok",
      intents: intents.new([intents.Guilds]),
      transport: client.discarding(),
    )
  let config = gateway.shard_config(client.shard(bare))
  assert token.reveal(config.token) == "tok"
  assert config.intents == intents.new([intents.Guilds])
  assert config.host == gateway.default_host()
  assert config.api_version == 10
}

pub fn events_arrive_after_the_protocol_effects_test() {
  let bot = fleet_greeting()
  let bot = client.received(bot, socket(bot), hello())
  let bot = afresh(client.slot_granted(bot, socket(bot)))
  let bot = client.received(bot, socket(bot), ready())

  let before_the_event =
    list.take_while(log(bot), fn(call) {
      case call {
        Saw(_) -> False
        _ -> True
      }
    })
  assert list.contains(before_the_event, Cancelled(gateway.Handshake))
  assert list.contains(before_the_event, SlotFreed(gateway.Conn(5)))
}

pub fn a_handler_command_goes_out_in_the_same_turn_test() {
  let bot =
    afresh(identifying())
    |> client.on_event(fn(fake, event) {
      case event {
        gateway.Ready(_, _, _, _) ->
          client.keep(did(fake, Saw(event)))
          |> client.sending(
            command.UpdatePresence(presence.new(presence.Idle(None))),
          )
        _ -> client.keep(did(fake, Saw(event)))
      }
    })
  let bot = client.received(bot, socket(bot), ready())

  assert sent(log(bot))
    == [
      "{\"op\":3,\"d\":{\"since\":null,\"activities\":[],\"status\":\"idle\",\"afk\":false}}",
    ]
  let assert Ok(event_at) =
    index_of(log(bot), fn(call) {
      case call {
        Saw(gateway.Ready(_, _, _, _)) -> True
        _ -> False
      }
    })
  let assert Ok(send_at) =
    index_of(log(bot), fn(call) {
      case call {
        Sent(..) -> True
        _ -> False
      }
    })
  assert send_at > event_at
}

fn index_of(calls: List(Call), match: fn(Call) -> Bool) -> Result(Int, Nil) {
  calls
  |> list.index_map(fn(call, index) { #(call, index) })
  |> list.find_map(fn(pair) {
    case match(pair.0) {
      True -> Ok(pair.1)
      False -> Error(Nil)
    }
  })
}

pub fn handler_commands_keep_their_order_test() {
  let bot =
    afresh(identifying())
    |> client.on_event(fn(fake, event) {
      case event {
        gateway.Ready(_, _, _, _) ->
          client.keep(fake)
          |> client.sending(
            command.UpdatePresence(presence.new(presence.Online)),
          )
          |> client.sending(
            command.UpdatePresence(presence.new(presence.Invisible)),
          )
        _ -> client.keep(fake)
      }
    })
  let bot = client.received(bot, socket(bot), ready())

  assert list.map(sent(log(bot)), string.contains(_, "\"online\""))
    == [True, False]
}

pub fn collecting_keeps_every_event_test() {
  let bot =
    client.from_shard(
      shard: gateway.with_rng(
        gateway.new(config: conf(), seed: 1),
        rng.fixed(0),
      ),
      state: [],
      transport: client.discarding(),
    )
    |> client.on_event(client.collecting)
  let bot = fire_bare(client.start(bot), gateway.Reconnect)
  let bot = client.opened(bot, client.conn(bot))
  let bot = client.received(bot, client.conn(bot), hello())
  let bot = client.received(bot, client.conn(bot), ready())
  let bot =
    client.received(bot, client.conn(bot), dispatch(2, "MESSAGE_CREATE"))

  assert list.map(list.reverse(client.state(bot)), name_of)
    == ["Ready", "READY", "MESSAGE_CREATE"]
}

fn name_of(event: gateway.Event) -> String {
  case event {
    gateway.Ready(_, _, _, _) -> "Ready"
    gateway.Resumed -> "Resumed"
    gateway.Dispatch(name:, seq: _, data: _) -> name
    gateway.Reconnecting(_, _, _) -> "Reconnecting"
    gateway.Halted(_) -> "Halted"
  }
}

fn fire_bare(bot: client.Bot(s), timer: gateway.Timer) -> client.Bot(s) {
  let stamps = gateway.stamps(client.shard(bot))
  let stamp = case timer {
    gateway.Heartbeat -> stamps.heartbeat
    gateway.Handshake -> stamps.handshake
    gateway.Reconnect -> stamps.reconnect
    gateway.Commands -> stamps.commands
  }
  client.timer_fired(bot, timer, stamp)
}

pub fn a_frame_from_an_abandoned_socket_is_ignored_test() {
  let bot = afresh(live())
  let after = client.received(bot, gateway.Conn(99), hello())

  assert log(after)
    == [Noted(gateway.Ignored(gateway.StaleConn(gateway.Conn(99))))]
  assert gateway.phase(client.shard(after)) == gateway.phase(client.shard(bot))
}

pub fn a_timer_fire_that_lost_its_race_is_ignored_test() {
  let bot = afresh(live())
  let after = client.timer_fired(bot, gateway.Heartbeat, gateway.Stamp(0))

  assert log(after)
    == [Noted(gateway.Ignored(gateway.StaleTimer(gateway.Heartbeat)))]
  assert gateway.phase(client.shard(after)) == gateway.phase(client.shard(bot))
}

pub fn the_echo_of_our_own_close_does_not_reconnect_twice_test() {
  let bot = fire(live(), gateway.Heartbeat)
  let bot = afresh(fire(bot, gateway.Heartbeat))

  let after = client.closed(bot, socket(bot), Some(1006))
  assert log(after)
    == [Noted(gateway.Ignored(gateway.StaleConn(gateway.Conn(5))))]
}

pub fn solo_slots_identify_without_a_coordinator_test() {
  let bot = afresh(greeting())
  let bot = client.received(bot, socket(bot), hello())

  assert sent(log(bot)) == [identify]
  assert list.any(log(bot), fn(call) {
      case call {
        SlotWanted(_) -> True
        _ -> False
      }
    })
    == False
}

pub fn fleet_slots_wait_for_the_coordinator_test() {
  let bot = afresh(fleet_greeting())
  let bot = client.received(bot, socket(bot), hello())

  assert sent(log(bot)) == []
  assert list.contains(log(bot), SlotWanted(gateway.Conn(5)))

  let bot = client.slot_granted(afresh(bot), socket(bot))
  assert sent(log(bot)) == [identify]
}

pub fn a_fleet_slot_comes_back_on_ready_test() {
  let bot = fleet_greeting()
  let bot = client.received(bot, socket(bot), hello())
  let bot = afresh(client.slot_granted(bot, socket(bot)))
  let bot = client.received(bot, socket(bot), ready())

  assert list.contains(log(bot), SlotFreed(gateway.Conn(5)))
}

pub fn a_grant_for_a_dead_socket_is_returned_test() {
  let bot = afresh(fleet_greeting())
  let bot = client.slot_granted(bot, gateway.Conn(99))

  assert log(bot)
    == [
      SlotFreed(gateway.Conn(99)),
      Noted(gateway.Ignored(gateway.StaleConn(gateway.Conn(99)))),
    ]
}

fn compressed() -> gateway.Config {
  gateway.Config(..conf(), compression: gateway.ZlibStream)
}

fn one_payload() -> BitArray {
  <<"squashed":utf8, 0x00, 0x00, 0xFF, 0xFF>>
}

pub fn an_inflater_answers_the_core_test() {
  let bot =
    around(gateway.new(config: compressed(), seed: 1))
    |> client.with_inflater(zlib())
  let bot = fire(client.start(bot), gateway.Reconnect)
  assert list.contains(log(bot), ContextReset(gateway.Conn(5)))

  let bot = afresh(client.opened(bot, socket(bot)))
  let bot = client.received_bytes(bot, socket(bot), one_payload())
  assert list.contains(log(bot), Inflating(one_payload()))

  let assert Some(#(conn, stamp)) = client.state(bot).inflate
  let bot = client.inflated(bot, conn, stamp, Ok(hello()))
  assert sent(log(bot)) == [identify]
}

pub fn compression_shows_up_in_the_path_test() {
  let bot =
    around(gateway.new(config: compressed(), seed: 1))
    |> client.with_inflater(zlib())
  let bot = fire(client.start(bot), gateway.Reconnect)

  assert list.contains(
    log(bot),
    Dialled(
      gateway.Conn(5),
      "gateway.discord.gg",
      "/?v=10&encoding=json&compress=zlib-stream",
    ),
  )
}

pub fn compression_without_an_inflater_is_not_constructible_test() {
  let plain = around(gateway.new(config: compressed(), seed: 1))
  assert gateway.shard_config(client.shard(plain)).compression
    == gateway.NoCompression

  let inflating = client.with_inflater(plain, zlib())
  assert gateway.shard_config(client.shard(inflating)).compression
    == gateway.ZlibStream

  let plain_again = client.with_inflater(inflating, client.Plaintext)
  assert gateway.shard_config(client.shard(plain_again)).compression
    == gateway.NoCompression
}

pub fn a_bot_with_no_inflater_dials_uncompressed_test() {
  let bot = around(gateway.new(config: compressed(), seed: 1))
  let bot = fire(client.start(bot), gateway.Reconnect)

  assert list.contains(
    log(bot),
    Dialled(gateway.Conn(5), "gateway.discord.gg", "/?v=10&encoding=json"),
  )
}

pub fn a_command_sent_while_live_goes_straight_out_test() {
  let bot = afresh(live())
  let bot =
    client.command(bot, command.UpdatePresence(presence.new(presence.Online)))

  assert sent(log(bot))
    == [
      "{\"op\":3,\"d\":{\"since\":null,\"activities\":[],\"status\":\"online\",\"afk\":false}}",
    ]
}

pub fn a_command_sent_too_early_survives_the_handshake_test() {
  let bot = afresh(greeting())
  let bot =
    client.command(
      bot,
      command.UpdatePresence(presence.new(presence.Idle(None))),
    )
  assert sent(log(bot)) == []
  assert list.contains(log(bot), Noted(gateway.CommandQueued(1)))

  let bot = afresh(client.received(bot, socket(bot), hello()))
  let bot = client.received(bot, socket(bot), ready())
  assert list.map(sent(log(bot)), string.contains(_, "\"idle\"")) == [True]
}

pub fn a_guild_member_request_is_a_command_like_any_other_test() {
  let bot = afresh(live())
  let assert Ok(limit) = command.limit(5)
  let bot =
    client.command(
      bot,
      command.RequestGuildMembers(
        guild: id.from_string("41771983423143937"),
        nonce: None,
        select: command.ByPrefix(prefix: "a", limit:),
      ),
    )

  assert sent(log(bot))
    == [
      "{\"op\":8,\"d\":{\"guild_id\":\"41771983423143937\",\"query\":\"a\",\"limit\":5}}",
    ]
}

pub fn stop_closes_cleanly_and_leaves_nothing_behind_test() {
  let bot = afresh(live())
  let bot = client.stop(bot)

  assert plain(log(bot))
    == [
      Shut(1000),
      Cancelled(gateway.Heartbeat),
      Cancelled(gateway.Handshake),
      Cancelled(gateway.Reconnect),
      Cancelled(gateway.Commands),
      Saw(gateway.Halted(gateway.Requested)),
    ]
  assert outstanding(bot) == []
  assert client.is_terminal(bot)
  assert client.session(bot) == None
}

pub fn a_stopped_bot_ignores_what_comes_after_test() {
  let bot = afresh(client.stop(live()))
  let after =
    client.command(bot, command.UpdatePresence(presence.new(presence.Online)))

  assert log(after) == [Noted(gateway.Ignored(gateway.Terminal))]
}

pub fn a_bot_built_from_a_session_resumes_test() {
  let bot = around(gateway.resuming(config: conf(), seed: 1, session: stored()))
  let bot = fire(client.start(bot), gateway.Reconnect)
  assert list.contains(
    log(bot),
    Dialled(gateway.Conn(5), "resume.discord.gg", "/?v=10&encoding=json"),
  )

  let bot = afresh(client.opened(bot, socket(bot)))
  let bot = client.received(bot, socket(bot), hello())
  assert sent(log(bot))
    == [
      "{\"op\":6,\"d\":{\"token\":\"tok\",\"session_id\":\"sess\",\"seq\":1337}}",
    ]
  assert list.any(log(bot), fn(call) {
      case call {
        SlotWanted(_) -> True
        _ -> False
      }
    })
    == False
}

pub fn the_session_is_readable_for_a_restart_test() {
  assert client.session(live())
    == Some(gateway.Session(
      id: "sess",
      resume_host: host("resume.discord.gg"),
      seq: 1,
    ))
}

pub fn each_shard_can_have_its_own_jitter_test() {
  let backoff_after_a_failed_dial = fn(seed) {
    let bot =
      client.from_shard(
        shard: gateway.new(config: conf(), seed: 1),
        state: nothing(),
        transport: recording(),
      )
      |> client.with_seed(seed)
    let bot = afresh(fire(client.start(bot), gateway.Reconnect))
    let bot =
      client.open_failed(bot, socket(bot), gateway.Unreachable("refused"))
    list.filter_map(log(bot), fn(call) {
      case call {
        Armed(gateway.Reconnect, in_ms) -> Ok(in_ms)
        _ -> Error(Nil)
      }
    })
  }

  assert backoff_after_a_failed_dial(1) == [886]
  assert backoff_after_a_failed_dial(2) == [625]
  assert backoff_after_a_failed_dial(7) == [614]
}

pub fn the_pure_core_is_still_underneath_test() {
  let bot = greeting()
  let conn = socket(bot)

  let gateway.Step(shard:, outputs:) =
    gateway.step(client.shard(bot), gateway.Frame(conn, hello()))
  assert list.contains(outputs, gateway.RequestIdentifySlot(conn))
  assert gateway.phase(shard)
    == gateway.Queued(gateway.Beat(
      interval_ms: interval,
      unacked: 0,
      quiet: False,
    ))

  let driven = client.received(bot, conn, hello())
  assert gateway.phase(client.shard(driven))
    == gateway.Identifying(gateway.Beat(
      interval_ms: interval,
      unacked: 0,
      quiet: False,
    ))
}

pub fn update_edits_state_from_outside_a_handler_test() {
  let bot =
    client.update(bot(), fn(fake) { Fake(..fake, conn: Some(gateway.Conn(7))) })
  assert client.state(bot).conn == Some(gateway.Conn(7))
}

pub fn a_zombie_connection_is_torn_down_test() {
  let bot = fire(live(), gateway.Heartbeat)
  let bot = fire(afresh(bot), gateway.Heartbeat)

  assert list.contains(log(bot), Shut(4000))
  assert list.any(log(bot), fn(call) {
    case call {
      Saw(gateway.Reconnecting(
        in_ms: _,
        resuming: True,
        why: gateway.ZombieConnection,
      )) -> True
      _ -> False
    }
  })
  assert list.any(log(bot), fn(call) {
    case call {
      Armed(gateway.Reconnect, _) -> True
      _ -> False
    }
  })
}
