import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string
import glyde/client
import glyde/gateway.{
  type Conn, type Deadline, type Event, type Input, type Shard, type Stamp,
  type Timer,
}
import glyde/gateway/command.{type Command}
import glyde/gateway/frame
import glyde/gateway/presence
import glyde/intents
import glyde/testing/frames
import glyde/token
import glyde/websocket/sendcode

pub const seed: Int = 7

const max_firings: Int = 1000

pub fn config() -> gateway.Config {
  gateway.config(
    token: token.new(frames.token),
    intents: intents.new([intents.Guilds, intents.GuildMessages]),
  )
}

pub type Act {
  Dialled(host: String, path: String)
  Wrote(op: Sent)
  Shut(code: Int)
  Dropped
  Armed(timer: Timer, in_ms: Int)
  Disarmed(timer: Timer)
  EmittedReady
  EmittedResumed
  Emitted(name: String)
  Reconnecting(in_ms: Int, resuming: Bool)
  Halted(reason: gateway.Halt)
}

pub type Sent {
  SentHeartbeat
  SentIdentify
  SentPresence
  SentResume
  SentOther(op: Int)
}

fn sent(op: frame.SendOp) -> Sent {
  case op {
    frame.SendHeartbeat -> SentHeartbeat
    frame.SendIdentify -> SentIdentify
    frame.SendPresenceUpdate -> SentPresence
    frame.SendResume -> SentResume
    frame.SendVoiceStateUpdate | frame.SendRequestGuildMembers ->
      SentOther(op: frame.send_op_to_int(op))
  }
}

pub type World {
  World(
    log: List(Act),
    socket: Option(Conn),
    closing: Option(#(Conn, Int)),
    pending: List(Arming),
  )
}

pub type Arming {
  Arming(timer: Timer, in_ms: Int, stamp: Stamp)
}

pub fn blank() -> World {
  World(log: [], socket: None, closing: None, pending: [])
}

pub fn acts(world: World) -> List(Act) {
  list.reverse(world.log)
}

pub fn saw(world: World, event: Event) -> World {
  let act = case event {
    gateway.Ready(..) -> EmittedReady
    gateway.Resumed -> EmittedResumed
    gateway.Dispatch(name:, seq: _, data: _) -> Emitted(name)
    gateway.Reconnecting(in_ms:, resuming:, why: _) ->
      Reconnecting(in_ms:, resuming:)
    gateway.Halted(reason:) -> Halted(reason:)
  }
  did(world, act)
}

pub fn recorder() -> client.Transport(World) {
  client.Transport(
    open: fn(world, conn, host, path) {
      let host = gateway.host_to_string(host)
      World(..did(world, Dialled(host:, path:)), socket: Some(conn))
    },
    send: fn(world, payload: frame.Outbound) {
      did(world, Wrote(sent(frame.outbound_op(payload))))
    },
    close: fn(world, code) {
      let number = sendcode.to_int(code)
      let closing = option.map(world.socket, fn(conn) { #(conn, number) })
      World(..did(world, Shut(number)), closing:)
    },
    drop: fn(world) {
      World(..did(world, Dropped), socket: None, closing: None)
    },
    arm: fn(world, timer, in_ms, stamp) {
      World(..did(world, Armed(timer:, in_ms:)), pending: [
        Arming(timer:, in_ms:, stamp:),
        ..drop_timer(world.pending, timer)
      ])
    },
    cancel: fn(world, timer) {
      World(
        ..did(world, Disarmed(timer)),
        pending: drop_timer(world.pending, timer),
      )
    },
  )
}

pub fn recorder_in(
  read read: fn(carrier) -> World,
  write write: fn(carrier, World) -> carrier,
) -> client.Transport(carrier) {
  let inner = recorder()
  let over = fn(carrier, step) { write(carrier, step(read(carrier))) }
  client.Transport(
    open: fn(carrier, conn, host, path) {
      over(carrier, inner.open(_, conn, host, path))
    },
    send: fn(carrier, text) { over(carrier, inner.send(_, text)) },
    close: fn(carrier, code) { over(carrier, inner.close(_, code)) },
    drop: fn(carrier) { over(carrier, inner.drop) },
    arm: fn(carrier, timer, in_ms, stamp) {
      over(carrier, inner.arm(_, timer, in_ms, stamp))
    },
    cancel: fn(carrier, timer) { over(carrier, inner.cancel(_, timer)) },
  )
}

fn did(world: World, act: Act) -> World {
  World(..world, log: [act, ..world.log])
}

fn drop_timer(pending: List(Arming), timer: Timer) -> List(Arming) {
  list.filter(pending, fn(arming) { arming.timer != timer })
}

pub type Beat {
  Connects
  Refuses(failure: gateway.DialFailure)
  Delivers(payload: String)
  PeerShuts(code: Option(Int))
  ShutConfirmed
  Waits(ms: Int)
  StaleFire(timer: Timer)
  HostSends(command: Command)
  HostStops
}

pub type Reentry {
  Reentry(on: Trigger, send: Command)
}

pub type Trigger {
  OnReady
  OnResumed
  OnDispatch(name: String)
  OnReconnecting
  OnHalted
}

pub fn triggered(trigger: Trigger, event: Event) -> Bool {
  case trigger, event {
    OnReady, gateway.Ready(..) -> True
    OnResumed, gateway.Resumed -> True
    OnDispatch(name:), gateway.Dispatch(name: arrived, ..) -> name == arrived
    OnReconnecting, gateway.Reconnecting(..) -> True
    OnHalted, gateway.Halted(..) -> True
    _, _ -> False
  }
}

pub type Scenario {
  Scenario(
    name: String,
    why: String,
    beats: List(Beat),
    expect: List(Act),
    reentrant: Option(Reentry),
  )
}

pub type Setup {
  Setup(
    shard: Shard,
    world: World,
    transport: client.Transport(World),
    reentrant: Option(Reentry),
  )
}

pub type Adapter(bot) {
  Adapter(
    start: fn(Setup) -> bot,
    feed: fn(bot, Input) -> bot,
    world: fn(bot) -> World,
  )
}

pub fn over_client() -> Adapter(client.Bot(World)) {
  Adapter(
    start: fn(setup: Setup) {
      client.from_shard(
        shard: setup.shard,
        state: setup.world,
        transport: setup.transport,
      )
      |> client.on_event(fn(world, event) {
        let next = client.keep(saw(world, event))
        case setup.reentrant {
          Some(Reentry(on:, send:)) ->
            case triggered(on, event) {
              True -> client.sending(next, send)
              False -> next
            }
          None -> next
        }
      })
    },
    feed: client.feed,
    world: client.state,
  )
}

const session_id: String = "sc3n4r10"

const resume_host: String = "gateway-us-east1-b.discord.gg"

const interval_ms: Int = 45_000

const gateway_host: String = "gateway.discord.gg"

const gateway_path: String = "/?v=10&encoding=json"

pub fn scenarios() -> List(Scenario) {
  [
    self_close_echo(),
    reentrant_handler(),
    lost_arm_timer(),
    stale_fire(),
    peer_close_resumes(),
  ]
}

fn through_dial() -> List(Act) {
  [
    Disarmed(gateway.Heartbeat),
    Disarmed(gateway.Handshake),
    Disarmed(gateway.Commands),
    Armed(gateway.Reconnect, 0),
    Dialled(host: gateway_host, path: gateway_path),
    Armed(gateway.Handshake, 30_000),
  ]
}

fn through_ready() -> List(Act) {
  list.append(through_dial(), [
    Disarmed(gateway.Handshake),
    Armed(gateway.Heartbeat, 9614),
    Wrote(SentIdentify),
    Armed(gateway.Handshake, 30_000),
    Disarmed(gateway.Handshake),
    Disarmed(gateway.Reconnect),
    Disarmed(gateway.Commands),
    EmittedReady,
    Emitted("READY"),
  ])
}

fn opening_beats() -> List(Beat) {
  [
    Waits(0),
    Connects,
    Delivers(frames.hello(interval_ms)),
    Delivers(frames.ready(1, session_id, resume_host)),
  ]
}

fn self_close_echo() -> Scenario {
  Scenario(
    name: "self-close echo",
    why: "an adapter that answers its own close with the connection the shard "
      <> "has moved on to, rather than the one the socket was opened with, "
      <> "kills the reconnect it just started and every flap then costs two",
    beats: list.append(opening_beats(), [
      Waits(10_000),
      Waits(45_000),
      Waits(1000),
      ShutConfirmed,
      Waits(1000),
    ]),
    expect: list.append(through_ready(), [
      Wrote(SentHeartbeat),
      Armed(gateway.Heartbeat, 45_000),
      Shut(4000),
      Disarmed(gateway.Heartbeat),
      Disarmed(gateway.Handshake),
      Disarmed(gateway.Commands),
      Armed(gateway.Reconnect, 577),
      Reconnecting(in_ms: 577, resuming: True),
      Dialled(host: resume_host, path: gateway_path),
      Armed(gateway.Handshake, 30_000),
    ]),
    reentrant: None,
  )
}

fn reentrant_handler() -> Scenario {
  Scenario(
    name: "handler re-enters",
    why: "a command sent from inside a handler must go out after the batch "
      <> "that carried the event, not halfway through it against a shard "
      <> "that has already moved on",
    beats: opening_beats(),
    expect: list.append(through_ready(), [
      Wrote(SentPresence),
      Armed(gateway.Commands, 60_000),
    ]),
    reentrant: Some(Reentry(
      on: OnReady,
      send: command.UpdatePresence(presence.new(presence.Online)),
    )),
  )
}

fn lost_arm_timer() -> Scenario {
  Scenario(
    name: "lost ArmTimer",
    why: "the first dial is armed at 0ms, so an adapter whose timer wrapper "
      <> "treats a zero delay as nothing to do never connects at all",
    beats: [Waits(0)],
    expect: through_dial(),
    reentrant: None,
  )
}

fn stale_fire() -> Scenario {
  Scenario(
    name: "stale fire",
    why: "an adapter that invents a stamp instead of echoing the one it was "
      <> "armed with turns every late firing into a real one",
    beats: list.append(opening_beats(), [
      StaleFire(gateway.Heartbeat),
      StaleFire(gateway.Handshake),
    ]),
    expect: through_ready(),
    reentrant: None,
  )
}

fn peer_close_resumes() -> Scenario {
  Scenario(
    name: "peer close resumes",
    why: "a session that survives the socket must come back as op 6, because "
      <> "Discord allows 1000 identifies a day and resumes are unmetered",
    beats: list.append(opening_beats(), [
      PeerShuts(Some(4000)),
      Waits(2000),
      Connects,
      Delivers(frames.hello(interval_ms)),
      Delivers(frames.resumed(2)),
    ]),
    expect: list.append(through_ready(), [
      Dropped,
      Disarmed(gateway.Heartbeat),
      Disarmed(gateway.Handshake),
      Disarmed(gateway.Commands),
      Armed(gateway.Reconnect, 577),
      Reconnecting(in_ms: 577, resuming: True),
      Dialled(host: resume_host, path: gateway_path),
      Armed(gateway.Handshake, 30_000),
      Wrote(SentResume),
      Armed(gateway.Heartbeat, 16_405),
      Armed(gateway.Handshake, 30_000),
      Disarmed(gateway.Handshake),
      Disarmed(gateway.Reconnect),
      Disarmed(gateway.Commands),
      EmittedResumed,
      Emitted("RESUMED"),
    ]),
    reentrant: None,
  )
}

pub type Report {
  Report(scenario: Scenario, verdict: Verdict)
}

pub type Verdict {
  Passed
  Diverged(at: Int, wanted: Option(Act), got: Option(Act), trace: List(Act))
  Stalled(trace: List(Act))
  Unplayable(at: Int, beat: Beat, trace: List(Act))
}

pub fn passed(report: Report) -> Bool {
  report.verdict == Passed
}

pub fn failed(report: Report) -> Bool {
  report.verdict != Passed
}

pub fn run_all(adapter: Adapter(bot)) -> List(Report) {
  list.map(scenarios(), run(_, adapter))
}

pub fn run(scenario: Scenario, adapter: Adapter(bot)) -> Report {
  let setup =
    Setup(
      shard: gateway.new(config: config(), seed: seed),
      world: blank(),
      transport: recorder(),
      reentrant: scenario.reentrant,
    )

  let started =
    Trial(bot: adapter.start(setup), now_ms: 0, deadlines: [], dated_to: 0)
    |> deliver(adapter, _, gateway.Start)

  let played =
    list.index_fold(scenario.beats, Ok(started), fn(so_far, beat, at) {
      use trial <- result.try(so_far)
      play(adapter, trial, beat, at, scenario.expect)
    })

  let verdict = case played {
    Error(failure) -> failure
    Ok(trial) -> compare(acts(adapter.world(trial.bot)), scenario.expect)
  }
  Report(scenario:, verdict:)
}

pub fn describe(report: Report) -> String {
  let scenario = report.scenario
  case report.verdict {
    Passed -> "ok   " <> scenario.name
    Stalled(trace:) ->
      "STALL "
      <> scenario.name
      <> "\n  "
      <> scenario.why
      <> "\n  the clock kept firing timers and never reached the end.\n"
      <> render("wanted", scenario.expect)
      <> render("got", trace)
    Unplayable(at:, beat:, trace:) ->
      "BLOCKED "
      <> scenario.name
      <> "\n  "
      <> scenario.why
      <> "\n  beat "
      <> int.to_string(at)
      <> ": "
      <> string.inspect(beat)
      <> " had nothing to act on and never ran.\n  The trace is still the "
      <> "start of what was expected, so either the beat is out of order or "
      <> "the adapter never produced the act it needed.\n"
      <> render("wanted", scenario.expect)
      <> render("got", trace)
    Diverged(at:, wanted:, got:, trace:) ->
      "FAIL "
      <> scenario.name
      <> "\n  "
      <> scenario.why
      <> "\n  act "
      <> int.to_string(at)
      <> ": wanted "
      <> render_one(wanted)
      <> ", got "
      <> render_one(got)
      <> "\n"
      <> render("wanted", scenario.expect)
      <> render("got", trace)
  }
}

fn render(label: String, acts: List(Act)) -> String {
  list.index_map(acts, fn(act, index) {
    "  " <> label <> " " <> int.to_string(index) <> ": " <> string.inspect(act)
  })
  |> list.append([""])
  |> string.join("\n")
}

fn render_one(act: Option(Act)) -> String {
  case act {
    Some(act) -> string.inspect(act)
    None -> "nothing"
  }
}

fn compare(trace: List(Act), wanted: List(Act)) -> Verdict {
  case first_difference(trace, wanted, 0) {
    None -> Passed
    Some(Divergence(at:, wanted:, got:)) -> Diverged(at:, wanted:, got:, trace:)
  }
}

type Divergence {
  Divergence(at: Int, wanted: Option(Act), got: Option(Act))
}

fn first_difference(
  got: List(Act),
  wanted: List(Act),
  at: Int,
) -> Option(Divergence) {
  case got, wanted {
    [], [] -> None
    [g, ..gs], [w, ..ws] if g == w -> first_difference(gs, ws, at + 1)
    _, _ ->
      Some(Divergence(
        at:,
        wanted: list.first(wanted) |> option.from_result,
        got: list.first(got) |> option.from_result,
      ))
  }
}

type Trial(bot) {
  Trial(bot: bot, now_ms: Int, deadlines: List(Deadline), dated_to: Int)
}

fn play(
  adapter: Adapter(bot),
  trial: Trial(bot),
  beat: Beat,
  at: Int,
  wanted: List(Act),
) -> Result(Trial(bot), Verdict) {
  let world = adapter.world(trial.bot)
  case beat {
    Connects ->
      with_socket(adapter, trial, world, at:, beat:, wanted:, input: fn(conn) {
        gateway.Opened(conn)
      })

    Refuses(failure:) ->
      with_socket(adapter, trial, world, at:, beat:, wanted:, input: fn(conn) {
        gateway.OpenFailed(conn, failure)
      })

    Delivers(payload:) ->
      with_socket(adapter, trial, world, at:, beat:, wanted:, input: fn(conn) {
        gateway.Frame(conn, payload)
      })

    PeerShuts(code:) ->
      with_socket(adapter, trial, world, at:, beat:, wanted:, input: fn(conn) {
        gateway.Closed(conn, code)
      })

    ShutConfirmed ->
      case world.closing {
        None -> Error(unplayable(world, at, beat, wanted))
        Some(#(conn, code)) ->
          Ok(deliver(adapter, trial, gateway.Closed(conn, Some(code))))
      }

    Waits(ms:) ->
      wait(adapter, trial, trial.now_ms + int.max(0, ms), max_firings)

    StaleFire(timer:) ->
      Ok(deliver(adapter, trial, gateway.Fired(timer, gateway.Stamp(-1))))

    HostSends(command:) -> Ok(deliver(adapter, trial, gateway.Command(command)))

    HostStops -> Ok(deliver(adapter, trial, gateway.Stop))
  }
}

fn unplayable(world: World, at: Int, beat: Beat, wanted: List(Act)) -> Verdict {
  let trace = acts(world)
  case on_script(trace, wanted) {
    True -> Unplayable(at:, beat:, trace:)
    False -> compare(trace, wanted)
  }
}

fn on_script(trace: List(Act), wanted: List(Act)) -> Bool {
  case first_difference(trace, wanted, 0) {
    None -> True
    Some(Divergence(got:, ..)) -> got == None
  }
}

fn with_socket(
  adapter: Adapter(bot),
  trial: Trial(bot),
  world: World,
  at at: Int,
  beat beat: Beat,
  wanted wanted: List(Act),
  input input: fn(Conn) -> Input,
) -> Result(Trial(bot), Verdict) {
  case world.socket {
    None -> Error(unplayable(world, at, beat, wanted))
    Some(conn) -> Ok(deliver(adapter, trial, input(conn)))
  }
}

fn deliver(
  adapter: Adapter(bot),
  trial: Trial(bot),
  input: Input,
) -> Trial(bot) {
  let bot = adapter.feed(trial.bot, input)
  let pending = adapter.world(bot).pending

  let fresh =
    pending
    |> list.filter(fn(arming) { stamp_of(arming) > trial.dated_to })
    |> list.map(fn(arming) {
      gateway.Deadline(
        timer: arming.timer,
        at: trial.now_ms + arming.in_ms,
        stamp: arming.stamp,
      )
    })
    |> list.reverse

  let kept =
    list.filter(trial.deadlines, fn(deadline) {
      list.any(pending, fn(arming) { arming.stamp == deadline.stamp })
    })

  Trial(
    ..trial,
    bot:,
    deadlines: list.sort(list.append(kept, fresh), fn(one, other) {
      int.compare(one.at, other.at)
    }),
    dated_to: list.fold(pending, trial.dated_to, fn(high, arming) {
      int.max(high, stamp_of(arming))
    }),
  )
}

fn stamp_of(arming: Arming) -> Int {
  let gateway.Stamp(value) = arming.stamp
  value
}

fn wait(
  adapter: Adapter(bot),
  trial: Trial(bot),
  until_ms: Int,
  fuel: Int,
) -> Result(Trial(bot), Verdict) {
  case trial.deadlines {
    [] -> Ok(Trial(..trial, now_ms: until_ms))
    [gateway.Deadline(timer:, at:, stamp:), ..rest] ->
      case at <= until_ms, fuel > 0 {
        False, _ -> Ok(Trial(..trial, now_ms: until_ms))
        True, False -> Error(Stalled(trace: acts(adapter.world(trial.bot))))
        True, True ->
          Trial(..trial, now_ms: at, deadlines: rest)
          |> deliver(adapter, _, gateway.Fired(timer, stamp))
          |> wait(adapter, _, until_ms, fuel - 1)
      }
  }
}
