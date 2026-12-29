import gleam/bool
import gleam/dynamic.{type Dynamic}
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string
import glyde/gateway/backoff
import glyde/gateway/close
import glyde/gateway/command.{type Command}
import glyde/gateway/frame.{type Outbound}
import glyde/gateway/identify
import glyde/gateway/presence.{type Presence}
import glyde/gateway/ready
import glyde/gateway/reassembly
import glyde/id.{type Id}
import glyde/intents.{type Intents}
import glyde/token

import glyde/internal/host
import glyde/internal/version
import glyde/rng.{type Rng}

pub type Conn {
  Conn(Int)
}

pub type Stamp {
  Stamp(Int)
}

pub type Stamps {
  Stamps(
    next: Int,
    conn: Conn,
    heartbeat: Stamp,
    handshake: Stamp,
    reconnect: Stamp,
    commands: Stamp,
  )
}

pub type Host =
  host.Host

pub fn host_of(url from: String) -> Result(Host, Nil) {
  host.host_of(from)
}

pub fn host_to_string(host: Host) -> String {
  host.to_string(host)
}

pub fn default_host() -> Host {
  host.discord_gateway
}

pub type Config {
  Config(
    token: token.Token,
    intents: Intents,
    sharding: Sharding,
    properties: Properties,
    host: Host,
    api_version: Int,
    compression: Compression,
    presence: Option(Presence),
    large_threshold: LargeThreshold,
    tuning: Tuning,
  )
}

pub type Sharding =
  identify.Sharding

pub type ShardingError =
  identify.ShardingError

pub type Properties =
  identify.Properties

pub type LargeThreshold =
  identify.LargeThreshold

pub fn sharding(
  index index: Int,
  count count: Int,
) -> Result(Sharding, ShardingError) {
  identify.sharding(index:, count:)
}

pub fn shard_index(sharding: Sharding) -> Int {
  identify.shard_index(sharding)
}

pub fn shard_count(sharding: Sharding) -> Int {
  identify.shard_count(sharding)
}

pub fn properties(
  os os: String,
  browser browser: String,
  device device: String,
) -> Properties {
  identify.Properties(os:, browser:, device:)
}

pub fn large_threshold(value: Int) -> LargeThreshold {
  identify.large_threshold(value)
}

pub fn large_threshold_value(threshold: LargeThreshold) -> Int {
  identify.large_threshold_value(threshold)
}

pub type Compression {
  NoCompression
  ZlibStream
}

pub type Tuning {
  Tuning(
    handshake_timeout_ms: Int,
    backoff_base_ms: Int,
    backoff_max_ms: Int,
    identify_backoff_max_ms: Int,
    no_progress_limit: Int,
    missed_ack_limit: Int,
    command_limit: Int,
    command_queue_max: Int,
    max_payload_bytes: Int,
  )
}

pub fn config(token token: token.Token, intents intents: Intents) -> Config {
  Config(
    token:,
    intents:,
    sharding: identify.unsharded(),
    properties: properties(os: "glyde", browser: "glyde", device: "glyde"),
    host: default_host(),
    api_version: version.number,
    compression: NoCompression,
    presence: None,
    large_threshold: large_threshold(50),
    tuning: Tuning(
      handshake_timeout_ms: 30_000,
      backoff_base_ms: 1000,
      backoff_max_ms: 64_000,
      identify_backoff_max_ms: 1_024_000,
      no_progress_limit: 20,
      missed_ack_limit: 1,
      command_limit: 110,
      command_queue_max: 64,
      max_payload_bytes: 33_554_432,
    ),
  )
}

pub opaque type Shard {
  Shard(
    config: Config,
    phase: Phase,
    attempts: Int,
    stamps: Stamps,
    pending: List(Command),
    inbound: Inbound,
    rng: Rng,
  )
}

pub type Phase {
  Idle(intent: Intent)

  Waiting(intent: Intent)

  Dialing(intent: Intent)

  Greeting(intent: Intent)

  Queued(beat: Beat)

  Identifying(beat: Beat)

  Resuming(beat: Beat, session: Session)

  Live(beat: Beat, session: Session, budget: Budget)

  Dead(reason: close.Reason)

  Stopped

  Unusable(bytes: Int)

  Exhausted(attempts: Int)
}

pub type Intent {
  Identify
  Resume(session: Session)
}

pub type Session {
  Session(id: String, resume_host: Host, seq: Int)
}

pub type Beat {
  Beat(interval_ms: Int, unacked: Int, quiet: Bool)
}

pub type Budget {
  Budget(spent: Int, capacity: Int)
}

pub type InflateFailure {
  ContextDesynchronised(detail: String)
  NoInflateContext
}

pub type Inbound {
  Inbound(buffer: BitArray, inflating: Option(Stamp), pending: List(BitArray))
}

pub type Timer {
  Heartbeat
  Handshake
  Reconnect
  Commands
}

pub type Deadline {
  Deadline(timer: Timer, at: Int, stamp: Stamp)
}

pub fn disarm(deadlines: List(Deadline), timer: Timer) -> List(Deadline) {
  list.filter(deadlines, fn(deadline) { deadline.timer != timer })
}

pub fn soonest(deadlines: List(Deadline)) -> Option(Int) {
  list.fold(deadlines, None, fn(best, deadline) {
    case best {
      Some(at) if at <= deadline.at -> best
      _ -> Some(deadline.at)
    }
  })
}

pub type DialFailure {
  Refused(status: Int, detail: String)

  Unreachable(detail: String)
}

pub type Input {
  Start

  Opened(conn: Conn)

  OpenFailed(conn: Conn, failure: DialFailure)

  Frame(conn: Conn, text: String)

  Bytes(conn: Conn, data: BitArray)

  Inflated(conn: Conn, stamp: Stamp, result: Result(String, InflateFailure))

  Closed(conn: Conn, code: Option(Int))

  Fired(timer: Timer, stamp: Stamp)

  IdentifySlotGranted(conn: Conn)

  Command(command: Command)

  Stop
}

pub type Output {
  Open(conn: Conn, host: Host, path: String)

  Send(frame: Outbound)

  Close(code: close.SendCode)

  Drop

  ArmTimer(timer: Timer, in_ms: Int, stamp: Stamp)

  CancelTimer(timer: Timer)

  RequestIdentifySlot(conn: Conn)

  ReleaseIdentifySlot(conn: Conn)

  Inflate(conn: Conn, stamp: Stamp, bytes: BitArray)

  ResetInflater(conn: Conn)

  Emit(event: Event)

  Note(notice: Notice)
}

pub type Event {
  Ready(
    session_id: String,
    user: Id(id.User),
    resume_host: Host,
    guild_count: Int,
  )
  Resumed
  Dispatch(name: String, seq: Int, data: Dynamic)
  Reconnecting(in_ms: Int, resuming: Bool, why: Why)
  Halted(reason: Halt)
}

pub type Why {
  DialFailed(failure: DialFailure)
  PeerClosed(code: Option(Int))
  ZombieConnection
  HandshakeStalled
  HandshakeUnreadable
  ServerRequested
  SessionInvalidated
  TransportCorrupt
}

pub type Halt {
  Fatal(reason: close.Reason, shard: Sharding)
  Requested
  IdentifyTooLarge(bytes: Int)
  NoProgress(attempts: Int)
}

pub type Notice {
  Ignored(what: Ignored)
  Zombie(unacked: Int, quiet: Bool)
  AwaitingIdentifySlot
  InvalidSession(resumable: Bool)
  SpuriousAck
  UndecodableFrame(reason: Undecodable)
  ResumeHostRejected(host: Host)
  CommandQueued(depth: Int)
  CommandDropped(depth: Int)
  PayloadTooLarge(bytes: Int)
  BufferOverflow(bytes: Int)
  InflateFailed(why: InflateFailure)
}

type Corruption {
  BufferFull(bytes: Int)
  InflateBroke(why: InflateFailure)
}

pub type Undecodable {
  FrameUnreadable(why: frame.Unreadable)
  ReadyIncomplete(why: ready.ReadyRejected)
  ReadyWithoutResumeHost
  BinaryFrameWithoutCompression
}

pub type Ignored {
  StaleConn(Conn)
  StaleTimer(Timer)
  StaleInflate(Stamp)
  OutOfPhase
  Terminal
}

pub fn describe(notice: Notice) -> String {
  case notice {
    Ignored(what:) -> "ignored an input, " <> describe_ignored(what)
    Zombie(unacked:, quiet:) ->
      "zombie connection, "
      <> int.to_string(unacked)
      <> " unacknowledged heartbeat(s)"
      <> case quiet {
        True -> " and nothing arriving"
        False -> ""
      }
    AwaitingIdentifySlot -> "waiting for an identify slot"
    InvalidSession(resumable:) ->
      "invalid session, "
      <> case resumable {
        True -> "resumable"
        False -> "not resumable"
      }
    SpuriousAck -> "acknowledged a heartbeat we did not send"
    UndecodableFrame(reason:) ->
      "undecodable frame: " <> describe_undecodable(reason)
    ResumeHostRejected(host:) ->
      "resume host " <> host_to_string(host) <> " keeps refusing, falling back"
    CommandQueued(depth:) -> "command queued, depth " <> int.to_string(depth)
    CommandDropped(depth:) -> "command dropped, depth " <> int.to_string(depth)
    PayloadTooLarge(bytes:) ->
      "payload of " <> int.to_string(bytes) <> " bytes is over the limit"
    BufferOverflow(bytes:) ->
      "reassembly buffer full at " <> int.to_string(bytes) <> " bytes"
    InflateFailed(why:) ->
      "inflate failed: "
      <> case why {
        ContextDesynchronised(detail:) -> detail
        NoInflateContext -> "no inflate context"
      }
  }
}

pub fn describe_halt(reason: Halt) -> String {
  case reason {
    Requested -> "asked to stop"
    IdentifyTooLarge(bytes:) ->
      "the identify this config builds is "
      <> int.to_string(bytes)
      <> " bytes, over Discord's 4096"
    NoProgress(attempts:) ->
      "gave up after "
      <> int.to_string(attempts)
      <> " connection attempts that never reached READY"
    Fatal(reason:, shard:) ->
      close.remedy(reason)
      <> " (shard "
      <> int.to_string(shard_index(shard))
      <> " of "
      <> int.to_string(shard_count(shard))
      <> ")"
  }
}

pub fn describe_why(why: Why) -> String {
  case why {
    DialFailed(failure: Refused(status:, detail:)) ->
      "the upgrade was refused with " <> int.to_string(status) <> ": " <> detail
    DialFailed(failure: Unreachable(detail:)) -> "the dial failed: " <> detail
    PeerClosed(code: Some(code)) ->
      "the peer closed with "
      <> int.to_string(code)
      <> ", "
      <> close.describe(close.parse(code))
    PeerClosed(code: None) -> "the connection went with no close code"
    ZombieConnection -> "the connection stopped acknowledging heartbeats"
    HandshakeStalled -> "the handshake did not finish in time"
    HandshakeUnreadable -> "the handshake answer could not be read"
    ServerRequested -> "Discord asked for a reconnect"
    SessionInvalidated -> "the session was invalidated"
    TransportCorrupt -> "the connection's bytes stopped making sense"
  }
}

pub fn describe_timer(timer: Timer) -> String {
  case timer {
    Heartbeat -> "heartbeat timer"
    Handshake -> "handshake timer"
    Reconnect -> "reconnect timer"
    Commands -> "command window timer"
  }
}

fn describe_ignored(what: Ignored) -> String {
  case what {
    StaleConn(Conn(n)) -> "from abandoned connection " <> int.to_string(n)
    StaleTimer(timer) -> "from a superseded " <> describe_timer(timer)
    StaleInflate(Stamp(n)) ->
      "inflate answer " <> int.to_string(n) <> " is not the outstanding request"
    OutOfPhase -> "wrong phase for it"
    Terminal -> "the shard is finished"
  }
}

fn describe_undecodable(reason: Undecodable) -> String {
  case reason {
    FrameUnreadable(why:) -> frame.describe_unreadable(why)
    ReadyIncomplete(why:) -> ready.describe_rejected(why)
    ReadyWithoutResumeHost ->
      "ready's resume_gateway_url has no host, resuming on the configured one"
    BinaryFrameWithoutCompression -> "binary frame with no compression"
  }
}

const gateway_command_limit: Int = 120

const command_window_ms: Int = 60_000

const max_command_bytes: Int = 4096

const max_timer_ms: Int = 600_000

const invalid_session_floor_ms: Int = 5000

const invalid_session_jitter_ms: Int = 1500

const resume_host_failures: Int = 3

pub type Step {
  Step(shard: Shard, outputs: List(Output))
}

pub fn new(config config: Config, seed seed: Int) -> Shard {
  Shard(
    config: normalise(config),
    phase: Idle(Identify),
    attempts: 0,
    stamps: Stamps(
      next: 1,
      conn: Conn(0),
      heartbeat: Stamp(0),
      handshake: Stamp(0),
      reconnect: Stamp(0),
      commands: Stamp(0),
    ),
    pending: [],
    inbound: Inbound(buffer: <<>>, inflating: None, pending: []),
    rng: rng.seed(seed),
  )
}

pub fn resuming(
  config config: Config,
  seed seed: Int,
  session session: Session,
) -> Shard {
  let shard = new(config:, seed:)
  Shard(..shard, phase: Idle(Resume(session)))
}

pub fn reseed(shard shard: Shard, seed seed: Int) -> Shard {
  Shard(..shard, rng: rng.seed(seed))
}

fn normalise(config: Config) -> Config {
  let tuning = config.tuning
  Config(
    ..config,
    tuning: Tuning(
      ..tuning,
      missed_ack_limit: int.max(1, tuning.missed_ack_limit),
      command_queue_max: int.max(0, tuning.command_queue_max),
    ),
  )
}

pub fn session(shard: Shard) -> Option(Session) {
  case shard.phase {
    Idle(Resume(session))
    | Waiting(Resume(session))
    | Dialing(Resume(session))
    | Greeting(Resume(session))
    | Resuming(_, session)
    | Live(_, session, _) -> Some(session)
    Idle(_)
    | Waiting(_)
    | Dialing(_)
    | Greeting(_)
    | Queued(_)
    | Identifying(_)
    | Dead(_)
    | Stopped
    | Unusable(_)
    | Exhausted(_) -> None
  }
}

pub fn conn(shard: Shard) -> Conn {
  shard.stamps.conn
}

pub fn is_terminal(shard: Shard) -> Bool {
  case shard.phase {
    Dead(_) | Stopped | Unusable(_) | Exhausted(_) -> True
    Idle(_)
    | Waiting(_)
    | Dialing(_)
    | Greeting(_)
    | Queued(_)
    | Identifying(_)
    | Resuming(_, _)
    | Live(_, _, _) -> False
  }
}

pub fn phase(shard: Shard) -> Phase {
  shard.phase
}

pub fn shard_config(shard: Shard) -> Config {
  shard.config
}

@internal
pub fn attempts(shard: Shard) -> Int {
  shard.attempts
}

@internal
pub fn stamps(shard: Shard) -> Stamps {
  shard.stamps
}

@internal
pub fn pending(shard: Shard) -> List(Command) {
  shard.pending
}

@internal
pub fn inbound(shard: Shard) -> Inbound {
  shard.inbound
}

@internal
pub fn shard_rng(shard: Shard) -> Rng {
  shard.rng
}

pub fn with_compression(shard: Shard, compression: Compression) -> Shard {
  Shard(..shard, config: Config(..shard.config, compression:))
}

@internal
pub fn with_rng(shard: Shard, rng: Rng) -> Shard {
  Shard(..shard, rng:)
}

@internal
pub fn with_phase(shard: Shard, phase: Phase) -> Shard {
  Shard(..shard, phase:)
}

@internal
pub fn with_attempts(shard: Shard, attempts: Int) -> Shard {
  Shard(..shard, attempts:)
}

@internal
pub fn with_pending(shard: Shard, pending: List(Command)) -> Shard {
  Shard(..shard, pending:)
}

@internal
pub fn with_inbound(shard: Shard, inbound: Inbound) -> Shard {
  Shard(..shard, inbound:)
}

pub fn step(shard: Shard, input: Input) -> Step {
  use <- bool.guard(
    when: is_terminal(shard),
    return: Step(shard, [Note(Ignored(Terminal))]),
  )

  let current = shard.stamps.conn
  case input {
    IdentifySlotGranted(c) if c != current ->
      Step(shard, [ReleaseIdentifySlot(c), Note(Ignored(StaleConn(c)))])

    Opened(c)
      | OpenFailed(c, _)
      | Frame(c, _)
      | Bytes(c, _)
      | Inflated(c, _, _)
      | Closed(c, _)
      if c != current
    -> ignore(shard, StaleConn(c))

    Fired(timer, stamp) ->
      case stamp == current_stamp(shard, timer) {
        True -> on_fired(shard, timer)
        False -> ignore(shard, StaleTimer(timer))
      }

    Start -> on_start(shard)
    Opened(_) -> on_opened(shard)
    OpenFailed(_, failure) -> on_open_failed(shard, failure)
    Frame(_, text) -> on_payload(shard, text)
    Bytes(_, data) -> on_bytes(shard, data)
    Inflated(_, stamp, result) -> on_inflated(shard, stamp, result)
    Closed(_, code) -> on_closed(shard, code)
    IdentifySlotGranted(_) -> on_slot(shard)
    Command(wanted) -> on_command(shard, wanted)
    Stop -> on_stop(shard)
  }
}

fn current_stamp(shard: Shard, timer: Timer) -> Stamp {
  case timer {
    Heartbeat -> shard.stamps.heartbeat
    Handshake -> shard.stamps.handshake
    Reconnect -> shard.stamps.reconnect
    Commands -> shard.stamps.commands
  }
}

type Move {
  Move(
    phase: Phase,
    transport: Transport,
    plan: Plan,
    emit: List(Event),
    note: List(Notice),
  )
}

type Transport {
  Hold(send: List(Outbound))
  Dial(host: Host)
  Shut(intent: close.Intent)
  Abandon
}

type Plan {
  Plan(
    heartbeat: Timing,
    handshake: Timing,
    reconnect: Timing,
    commands: Timing,
    slot: SlotPlan,
    inflater: InflaterPlan,
  )
}

type Timing {
  Arm(in_ms: Int)
  Cancel
  Keep
}

type SlotPlan {
  Request
  Release
  Untouched
}

type InflaterPlan {
  Reset
  Preserve
  Feed(payload: BitArray)
}

fn enter(shard: Shard, move: Move) -> Step {
  let Move(phase:, transport:, plan:, emit:, note:) = move
  let previous = shard.stamps.conn

  let #(stamps, conn) = case transport {
    Hold(_) -> #(shard.stamps, previous)
    Dial(_) | Shut(_) | Abandon -> {
      let #(stamps, n) = tick(shard.stamps)
      #(Stamps(..stamps, conn: Conn(n)), Conn(n))
    }
  }

  let closing = case transport {
    Hold(_) | Dial(_) -> []
    Shut(intent) -> [Close(close.code(intent))]
    Abandon -> [Drop]
  }

  let #(stamps, cancels, arms) = schedule(stamps, plan)

  let releasing = case plan.slot {
    Release -> [ReleaseIdentifySlot(previous)]
    Request | Untouched -> []
  }

  let reset_target = case transport {
    Dial(_) -> conn
    Hold(_) | Shut(_) | Abandon -> previous
  }
  let #(stamps, inbound, codec) = case plan.inflater {
    Preserve -> #(stamps, shard.inbound, [])
    Reset -> #(stamps, Inbound(buffer: <<>>, inflating: None, pending: []), [
      ResetInflater(reset_target),
    ])
    Feed(payload) -> {
      let #(stamps, n) = tick(stamps)
      #(stamps, Inbound(..shard.inbound, inflating: Some(Stamp(n))), [
        Inflate(conn, Stamp(n), payload),
      ])
    }
  }

  let opening = case transport {
    Dial(host) -> [Open(conn, host, path(shard.config))]
    Hold(_) | Shut(_) | Abandon -> []
  }

  let sends = case transport {
    Hold(send) -> list.map(send, Send)
    Dial(_) | Shut(_) | Abandon -> []
  }

  let requesting = case plan.slot {
    Request -> [RequestIdentifySlot(conn)]
    Release | Untouched -> []
  }

  Step(
    Shard(..shard, phase:, stamps:, inbound:),
    list.flatten([
      closing,
      cancels,
      releasing,
      codec,
      opening,
      sends,
      arms,
      requesting,
      list.map(note, Note),
      list.map(emit, Emit),
    ]),
  )
}

fn tick(stamps: Stamps) -> #(Stamps, Int) {
  #(Stamps(..stamps, next: stamps.next + 1), stamps.next)
}

fn schedule(
  stamps: Stamps,
  plan: Plan,
) -> #(Stamps, List(Output), List(Output)) {
  let #(stamps, heartbeat_off, heartbeat_on) =
    reschedule(stamps, Heartbeat, plan.heartbeat)
  let #(stamps, handshake_off, handshake_on) =
    reschedule(stamps, Handshake, plan.handshake)
  let #(stamps, reconnect_off, reconnect_on) =
    reschedule(stamps, Reconnect, plan.reconnect)
  let #(stamps, commands_off, commands_on) =
    reschedule(stamps, Commands, plan.commands)
  #(
    stamps,
    list.flatten([heartbeat_off, handshake_off, reconnect_off, commands_off]),
    list.flatten([heartbeat_on, handshake_on, reconnect_on, commands_on]),
  )
}

fn reschedule(
  stamps: Stamps,
  timer: Timer,
  timing: Timing,
) -> #(Stamps, List(Output), List(Output)) {
  case timing {
    Keep -> #(stamps, [], [])
    Cancel -> {
      let #(stamps, n) = tick(stamps)
      #(restamp(stamps, timer, Stamp(n)), [CancelTimer(timer)], [])
    }
    Arm(in_ms) -> {
      let #(stamps, n) = tick(stamps)
      #(restamp(stamps, timer, Stamp(n)), [], [
        ArmTimer(timer, int.clamp(in_ms, min: 0, max: max_timer_ms), Stamp(n)),
      ])
    }
  }
}

fn restamp(stamps: Stamps, timer: Timer, stamp: Stamp) -> Stamps {
  case timer {
    Heartbeat -> Stamps(..stamps, heartbeat: stamp)
    Handshake -> Stamps(..stamps, handshake: stamp)
    Reconnect -> Stamps(..stamps, reconnect: stamp)
    Commands -> Stamps(..stamps, commands: stamp)
  }
}

fn measured(payload: Outbound) -> Result(Outbound, Int) {
  let size = string.code_unit_size(frame.outbound_text(payload))
  case size > max_command_bytes {
    True -> Error(size)
    False -> Ok(payload)
  }
}

fn path(config: Config) -> String {
  let base = "/?v=" <> int.to_string(config.api_version) <> "&encoding=json"
  case config.compression {
    NoCompression -> base
    ZlibStream -> base <> "&compress=zlib-stream"
  }
}

fn ignore(shard: Shard, what: Ignored) -> Step {
  Step(shard, [Note(Ignored(what))])
}

fn note(shard: Shard, notices: List(Notice)) -> Step {
  Step(shard, list.map(notices, Note))
}

fn hold() -> Plan {
  Plan(
    heartbeat: Keep,
    handshake: Keep,
    reconnect: Keep,
    commands: Keep,
    slot: Untouched,
    inflater: Preserve,
  )
}

fn quiet(shard: Shard, phase: Phase, plan: Plan) -> Step {
  enter(shard, Move(phase:, transport: Hold([]), plan:, emit: [], note: []))
}

fn retreat(
  shard: Shard,
  intent intent: Intent,
  transport transport: Transport,
  why why: Why,
  floor floor: Int,
  inflater inflater: InflaterPlan,
  note notices: List(Notice),
) -> Step {
  let tuning = shard.config.tuning
  let attempts = backoff.bump(shard.attempts)
  let shard = Shard(..shard, attempts:)

  let resuming = case intent {
    Resume(_) -> True
    Identify -> False
  }

  use <- bool.lazy_guard(
    when: !resuming
      && backoff.exhausted(attempts, limit: tuning.no_progress_limit),
    return: fn() { no_progress(shard, transport: transport, note: notices) },
  )

  let ceiling = case resuming {
    True -> tuning.backoff_max_ms
    False -> tuning.identify_backoff_max_ms
  }
  let max = int.min(ceiling, max_timer_ms)
  let #(generator, drawn) =
    backoff.delay(shard.rng, attempts:, base: tuning.backoff_base_ms, max:)
  let in_ms = int.min(int.max(drawn, floor), max_timer_ms)
  enter(
    Shard(..shard, rng: generator),
    Move(
      phase: Waiting(intent),
      transport:,
      plan: Plan(
        heartbeat: Cancel,
        handshake: Cancel,
        reconnect: Arm(in_ms),
        commands: Cancel,
        slot: Release,
        inflater:,
      ),
      emit: [Reconnecting(in_ms:, resuming:, why:)],
      note: notices,
    ),
  )
}

fn halt(
  shard: Shard,
  transport transport: Transport,
  reason reason: Halt,
  note notices: List(Notice),
) -> Step {
  let phase = case reason {
    Fatal(reason:, ..) -> Dead(reason)
    Requested -> Stopped
    IdentifyTooLarge(bytes:) -> Unusable(bytes)
    NoProgress(attempts:) -> Exhausted(attempts)
  }
  enter(
    shard,
    Move(
      phase:,
      transport:,
      plan: Plan(
        heartbeat: Cancel,
        handshake: Cancel,
        reconnect: Cancel,
        commands: Cancel,
        slot: Release,
        inflater: Reset,
      ),
      emit: [Halted(reason)],
      note: notices,
    ),
  )
}

fn no_progress(
  shard: Shard,
  transport transport: Transport,
  note notices: List(Notice),
) -> Step {
  let transport = case transport {
    Shut(_) -> Shut(close.Terminal)
    Hold(_) | Dial(_) | Abandon -> transport
  }
  halt(shard, transport:, reason: NoProgress(shard.attempts), note: notices)
}

fn resume_or_fresh(phase: Phase) -> Intent {
  case phase {
    Idle(intent) | Waiting(intent) | Dialing(intent) | Greeting(intent) ->
      intent
    Resuming(_, session) | Live(_, session, _) -> Resume(session)
    Queued(_)
    | Identifying(_)
    | Dead(_)
    | Stopped
    | Unusable(_)
    | Exhausted(_) -> Identify
  }
}

fn closing_intent(intent: Intent) -> close.Intent {
  case intent {
    Identify -> close.FreshIdentify
    Resume(_) -> close.Reconnect
  }
}

fn connected(phase: Phase) -> Bool {
  case phase {
    Greeting(_) | Queued(_) | Identifying(_) | Resuming(_, _) | Live(_, _, _) ->
      True
    Idle(_)
    | Waiting(_)
    | Dialing(_)
    | Dead(_)
    | Stopped
    | Unusable(_)
    | Exhausted(_) -> False
  }
}

fn has_socket(phase: Phase) -> Bool {
  case phase {
    Dialing(_) -> True
    other -> connected(other)
  }
}

fn tear_down(phase: Phase, intent: close.Intent) -> Transport {
  case connected(phase), has_socket(phase) {
    True, _ -> Shut(intent)
    False, True -> Abandon
    False, False -> Hold([])
  }
}

fn with_beat(
  phase: Phase,
) -> Result(#(Beat, Option(Int), fn(Beat) -> Phase), Nil) {
  case phase {
    Queued(beat) -> Ok(#(beat, None, fn(beat) { Queued(beat) }))
    Identifying(beat) -> Ok(#(beat, None, fn(beat) { Identifying(beat) }))
    Resuming(beat, session) ->
      Ok(#(beat, Some(session.seq), fn(beat) { Resuming(beat, session) }))
    Live(beat, session, budget) ->
      Ok(#(beat, Some(session.seq), fn(beat) { Live(beat, session, budget) }))
    Idle(_)
    | Waiting(_)
    | Dialing(_)
    | Greeting(_)
    | Dead(_)
    | Stopped
    | Unusable(_)
    | Exhausted(_) -> Error(Nil)
  }
}

fn awake(shard: Shard) -> Shard {
  case with_beat(shard.phase) {
    Error(Nil) -> shard
    Ok(#(beat, _, rebuild)) ->
      Shard(..shard, phase: rebuild(Beat(..beat, quiet: False)))
  }
}

fn on_start(shard: Shard) -> Step {
  case shard.phase {
    Idle(intent) ->
      quiet(
        shard,
        Waiting(intent),
        Plan(
          heartbeat: Cancel,
          handshake: Cancel,
          reconnect: Arm(0),
          commands: Cancel,
          slot: Untouched,
          inflater: Preserve,
        ),
      )
    _ -> ignore(shard, OutOfPhase)
  }
}

fn dial(shard: Shard, intent: Intent) -> Step {
  let #(intent, notices) = resolve_host(shard, intent)
  enter(
    shard,
    Move(
      phase: Dialing(intent),
      transport: Dial(host_for(shard.config, intent)),
      plan: Plan(
        heartbeat: Keep,
        handshake: Arm(shard.config.tuning.handshake_timeout_ms),
        reconnect: Keep,
        commands: Keep,
        slot: Untouched,
        inflater: Reset,
      ),
      emit: [],
      note: notices,
    ),
  )
}

fn host_for(config: Config, intent: Intent) -> Host {
  case intent {
    Identify -> config.host
    Resume(session) -> session.resume_host
  }
}

fn resolve_host(shard: Shard, intent: Intent) -> #(Intent, List(Notice)) {
  case intent {
    Identify -> #(intent, [])
    Resume(session) -> {
      let exhausted =
        shard.attempts >= resume_host_failures
        && session.resume_host != shard.config.host
      case exhausted {
        False -> #(intent, [])
        True -> #(Resume(Session(..session, resume_host: shard.config.host)), [
          ResumeHostRejected(session.resume_host),
        ])
      }
    }
  }
}

fn on_opened(shard: Shard) -> Step {
  case shard.phase {
    Dialing(intent) -> quiet(shard, Greeting(intent), hold())
    _ -> ignore(shard, OutOfPhase)
  }
}

fn on_open_failed(shard: Shard, failure: DialFailure) -> Step {
  case shard.phase, failure {
    Dialing(intent), _ ->
      retreat(
        shard,
        intent:,
        transport: Abandon,
        why: DialFailed(failure),
        floor: redial_floor(shard.config.tuning, failure),
        inflater: Preserve,
        note: [],
      )

    _, _ -> ignore(shard, OutOfPhase)
  }
}

fn redial_floor(tuning: Tuning, failure: DialFailure) -> Int {
  case failure {
    Refused(status: 429, ..) -> tuning.backoff_max_ms / 2
    Refused(..) | Unreachable(..) -> 0
  }
}

fn on_closed(shard: Shard, code: Option(Int)) -> Step {
  use <- bool.guard(
    when: !has_socket(shard.phase),
    return: ignore(shard, OutOfPhase),
  )

  let peer_retreat = fn(shard, intent, floor, notices) {
    retreat(
      shard,
      intent:,
      transport: Abandon,
      why: PeerClosed(code),
      floor:,
      inflater: Preserve,
      note: notices,
    )
  }

  case close.from_gateway(code) {
    close.Fatal(reason) -> die(shard, reason)

    close.ReconnectFresh -> peer_retreat(shard, Identify, 0, [])

    close.ReconnectResume ->
      peer_retreat(shard, resume_or_fresh(shard.phase), 0, [])

    close.ReconnectThrottled -> {
      let floor = shard.config.tuning.backoff_max_ms / 2
      let #(shard, notices) = case shard.pending {
        [_, ..] -> #(Shard(..shard, pending: []), [CommandDropped(0)])
        [] -> #(shard, [])
      }
      peer_retreat(shard, resume_or_fresh(shard.phase), floor, notices)
    }
  }
}

fn die(shard: Shard, reason: close.Reason) -> Step {
  halt(
    shard,
    transport: Abandon,
    reason: Fatal(reason, shard.config.sharding),
    note: [],
  )
}

fn on_stop(shard: Shard) -> Step {
  halt(
    shard,
    transport: tear_down(shard.phase, close.Terminal),
    reason: Requested,
    note: [],
  )
}

fn on_fired(shard: Shard, timer: Timer) -> Step {
  case timer, shard.phase {
    Reconnect, Waiting(intent) -> dial(shard, intent)

    Handshake, Dialing(intent) -> stalled(shard, intent)
    Handshake, Greeting(intent) -> stalled(shard, intent)
    Handshake, Identifying(_) -> stalled(shard, Identify)
    Handshake, Resuming(_, session) -> stalled(shard, Resume(session))

    Heartbeat, phase ->
      case with_beat(phase) {
        Error(Nil) -> ignore(shard, OutOfPhase)
        Ok(#(beat, seq, rebuild)) ->
          beat_now(shard, beat, seq, resume_or_fresh(phase), rebuild)
      }

    Commands, Live(beat, session, budget) ->
      roll_window(shard, beat, session, budget)

    _, _ -> ignore(shard, OutOfPhase)
  }
}

fn stalled(shard: Shard, intent: Intent) -> Step {
  retreat(
    shard,
    intent:,
    transport: tear_down(shard.phase, closing_intent(intent)),
    why: HandshakeStalled,
    floor: 0,
    inflater: Preserve,
    note: [],
  )
}

fn beat_now(
  shard: Shard,
  beat: Beat,
  seq: Option(Int),
  intent: Intent,
  rebuild: fn(Beat) -> Phase,
) -> Step {
  case beat.unacked >= shard.config.tuning.missed_ack_limit {
    True ->
      retreat(
        shard,
        intent:,
        transport: Shut(closing_intent(intent)),
        why: ZombieConnection,
        floor: 0,
        inflater: Preserve,
        note: [Zombie(unacked: beat.unacked, quiet: beat.quiet)],
      )
    False ->
      enter(
        shard,
        Move(
          phase: rebuild(Beat(..beat, unacked: beat.unacked + 1, quiet: True)),
          transport: Hold([frame.heartbeat(seq)]),
          plan: Plan(..hold(), heartbeat: Arm(beat.interval_ms)),
          emit: [],
          note: [],
        ),
      )
  }
}

fn roll_window(
  shard: Shard,
  beat: Beat,
  session: Session,
  budget: Budget,
) -> Step {
  let #(sends, pending, budget) =
    drain(shard.pending, Budget(..budget, spent: 0))
  enter(
    Shard(..shard, pending:),
    Move(
      phase: Live(beat, session, budget),
      transport: Hold(sends),
      plan: Plan(..hold(), commands: window(budget)),
      emit: [],
      note: [],
    ),
  )
}

fn window(budget: Budget) -> Timing {
  case budget.spent > 0 {
    True -> Arm(command_window_ms)
    False -> Cancel
  }
}

fn opened(budget: Budget) -> Timing {
  case budget.spent == 0 {
    True -> Arm(command_window_ms)
    False -> Keep
  }
}

fn on_payload(shard: Shard, text: String) -> Step {
  let shard = awake(shard)
  case frame.parse(text) {
    Ok(frame.Hello(interval)) -> on_hello(shard, interval)
    Ok(frame.HeartbeatAck) -> on_ack(shard)
    Ok(frame.HeartbeatRequest) -> on_beat_request(shard)
    Ok(frame.Reconnect) -> on_server_reconnect(shard)
    Ok(frame.InvalidSession(resumable)) -> on_invalid_session(shard, resumable)
    Ok(frame.Dispatch(seq:, name:, data:)) ->
      on_dispatch(shard, seq, name, data)

    Error(reason) -> note(shard, [UndecodableFrame(FrameUnreadable(reason))])
  }
}

fn on_hello(shard: Shard, interval: frame.HeartbeatInterval) -> Step {
  case shard.phase {
    Greeting(intent) -> {
      let #(shard, beat, first) = greeted(shard, interval)
      let #(phase, send, handshake, slot, notices) = case intent {
        Identify -> #(Queued(beat), [], Cancel, Request, [AwaitingIdentifySlot])

        Resume(session) -> #(
          Resuming(beat, session),
          [
            frame.resume(
              token: shard.config.token,
              session_id: session.id,
              seq: session.seq,
            ),
          ],
          Arm(shard.config.tuning.handshake_timeout_ms),
          Untouched,
          [],
        )
      }
      enter(
        shard,
        Move(
          phase:,
          transport: Hold(send),
          plan: Plan(
            heartbeat: Arm(first),
            handshake:,
            reconnect: Keep,
            commands: Keep,
            slot:,
            inflater: Preserve,
          ),
          emit: [],
          note: notices,
        ),
      )
    }

    _ -> ignore(shard, OutOfPhase)
  }
}

fn greeted(
  shard: Shard,
  interval: frame.HeartbeatInterval,
) -> #(Shard, Beat, Int) {
  let interval_ms = frame.heartbeat_interval_ms(interval)
  let #(generator, first) = rng.below(shard.rng, interval_ms)
  #(
    Shard(..shard, rng: generator),
    Beat(interval_ms:, unacked: 0, quiet: False),
    first,
  )
}

fn on_ack(shard: Shard) -> Step {
  case with_beat(shard.phase) {
    Error(Nil) -> ignore(shard, OutOfPhase)
    Ok(#(beat, _, rebuild)) ->
      enter(
        shard,
        Move(
          phase: rebuild(Beat(..beat, unacked: 0)),
          transport: Hold([]),
          plan: hold(),
          emit: [],
          note: case beat.unacked > 0 {
            True -> []
            False -> [SpuriousAck]
          },
        ),
      )
  }
}

fn on_beat_request(shard: Shard) -> Step {
  case beating(shard.phase) {
    Error(Nil) -> ignore(shard, OutOfPhase)
    Ok(seq) ->
      enter(
        shard,
        Move(
          phase: shard.phase,
          transport: Hold([frame.heartbeat(seq)]),
          plan: hold(),
          emit: [],
          note: [],
        ),
      )
  }
}

fn beating(phase: Phase) -> Result(Option(Int), Nil) {
  case with_beat(phase) {
    Ok(#(_, seq, _)) -> Ok(seq)
    Error(Nil) -> Error(Nil)
  }
}

fn on_server_reconnect(shard: Shard) -> Step {
  case connected(shard.phase) {
    False -> ignore(shard, OutOfPhase)
    True -> {
      let intent = resume_or_fresh(shard.phase)
      retreat(
        shard,
        intent:,
        transport: Shut(closing_intent(intent)),
        why: ServerRequested,
        floor: 0,
        inflater: Preserve,
        note: [],
      )
    }
  }
}

fn on_invalid_session(shard: Shard, resumable: Bool) -> Step {
  case connected(shard.phase) {
    False -> ignore(shard, OutOfPhase)
    True -> {
      let intent = case resumable, session_of(shard.phase) {
        True, Some(session) -> Resume(session)
        _, _ -> Identify
      }
      let #(generator, jitter) = rng.below(shard.rng, invalid_session_jitter_ms)
      retreat(
        Shard(..shard, rng: generator),
        intent:,
        transport: Shut(closing_intent(intent)),
        why: SessionInvalidated,
        floor: invalid_session_floor_ms + jitter,
        inflater: Preserve,
        note: [InvalidSession(resumable)],
      )
    }
  }
}

fn session_of(phase: Phase) -> Option(Session) {
  case phase {
    Resuming(_, session) | Live(_, session, _) -> Some(session)
    Idle(_)
    | Waiting(_)
    | Dialing(_)
    | Greeting(_)
    | Queued(_)
    | Identifying(_)
    | Dead(_)
    | Stopped
    | Unusable(_)
    | Exhausted(_) -> None
  }
}

fn on_dispatch(shard: Shard, seq: Int, name: String, data: Dynamic) -> Step {
  case shard.phase, name {
    Identifying(beat), "READY" -> on_ready(shard, beat, seq, data)
    Resuming(beat, _), "READY" -> on_ready(shard, beat, seq, data)
    Resuming(beat, session), "RESUMED" ->
      on_resumed(shard, beat, session, seq, data)

    Resuming(beat, session), _ ->
      enter(
        shard,
        Move(
          phase: Resuming(beat, advance(session, seq)),
          transport: Hold([]),
          plan: Plan(
            ..hold(),
            handshake: Arm(shard.config.tuning.handshake_timeout_ms),
          ),
          emit: [Dispatch(name:, seq:, data:)],
          note: [],
        ),
      )

    Live(beat, session, budget), _ ->
      enter(
        shard,
        Move(
          phase: Live(beat, advance(session, seq), budget),
          transport: Hold([]),
          plan: hold(),
          emit: [Dispatch(name:, seq:, data:)],
          note: [],
        ),
      )

    Greeting(_), _ | Queued(_), _ | Identifying(_), _ ->
      Step(shard, [Emit(Dispatch(name:, seq:, data:))])

    _, _ -> ignore(shard, OutOfPhase)
  }
}

fn advance(session: Session, seq: Int) -> Session {
  Session(..session, seq: int.max(session.seq, seq))
}

fn on_ready(shard: Shard, beat: Beat, seq: Int, data: Dynamic) -> Step {
  case ready.read(data) {
    Error(why) ->
      retreat(
        shard,
        intent: Identify,
        transport: Shut(closing_intent(Identify)),
        why: HandshakeUnreadable,
        floor: 0,
        inflater: Preserve,
        note: [UndecodableFrame(ReadyIncomplete(why))],
      )

    Ok(payload) -> {
      let #(resume_host, notices) = case payload.resume_host {
        Some(host) -> #(host, [])
        None -> #(shard.config.host, [
          UndecodableFrame(ReadyWithoutResumeHost),
        ])
      }
      go_live(
        shard,
        beat,
        Session(id: payload.session_id, resume_host:, seq:),
        Release,
        [
          Ready(
            session_id: payload.session_id,
            user: payload.user,
            resume_host:,
            guild_count: payload.guild_count,
          ),
          Dispatch(name: "READY", seq:, data:),
        ],
        notices,
      )
    }
  }
}

fn on_resumed(
  shard: Shard,
  beat: Beat,
  session: Session,
  seq: Int,
  data: Dynamic,
) -> Step {
  go_live(
    shard,
    beat,
    advance(session, seq),
    Untouched,
    [Resumed, Dispatch(name: "RESUMED", seq:, data:)],
    [],
  )
}

fn go_live(
  shard: Shard,
  beat: Beat,
  session: Session,
  slot: SlotPlan,
  emit: List(Event),
  note: List(Notice),
) -> Step {
  let budget = Budget(spent: 0, capacity: capacity(shard.config, beat))
  let #(sends, pending, budget) = drain(shard.pending, budget)
  enter(
    Shard(..shard, attempts: 0, pending:),
    Move(
      phase: Live(beat, session, budget),
      transport: Hold(sends),
      plan: Plan(
        heartbeat: Keep,
        handshake: Cancel,
        reconnect: Cancel,
        commands: window(budget),
        slot:,
        inflater: Preserve,
      ),
      emit:,
      note:,
    ),
  )
}

fn capacity(config: Config, beat: Beat) -> Int {
  let per_window = case beat.interval_ms > 0 {
    True -> { command_window_ms + beat.interval_ms - 1 } / beat.interval_ms
    False -> gateway_command_limit
  }
  let reserve = int.clamp(per_window + 1, min: 2, max: 20)
  int.min(config.tuning.command_limit, gateway_command_limit - reserve)
}

fn on_command(shard: Shard, wanted: Command) -> Step {
  use payload <- unwrap_or_else(measured(command.encode(wanted)), fn(size) {
    Step(shard, [Note(PayloadTooLarge(size))])
  })

  case shard.phase {
    Live(beat, session, budget) ->
      case budget.spent < budget.capacity {
        True ->
          enter(
            shard,
            Move(
              phase: Live(
                beat,
                session,
                Budget(..budget, spent: budget.spent + 1),
              ),
              transport: Hold([payload]),
              plan: Plan(..hold(), commands: opened(budget)),
              emit: [],
              note: [],
            ),
          )
        False -> queue(shard, wanted)
      }
    _ -> queue(shard, wanted)
  }
}

fn queue(shard: Shard, wanted: Command) -> Step {
  let limit = shard.config.tuning.command_queue_max
  let depth = list.length(shard.pending)
  case limit {
    0 -> Step(shard, [Note(CommandDropped(0))])
    _ ->
      case depth >= limit {
        True -> {
          let pending = list.append(list.drop(shard.pending, 1), [wanted])
          Step(Shard(..shard, pending:), [
            Note(CommandDropped(list.length(pending))),
          ])
        }
        False -> {
          let pending = list.append(shard.pending, [wanted])
          Step(Shard(..shard, pending:), [
            Note(CommandQueued(list.length(pending))),
          ])
        }
      }
  }
}

fn drain(
  pending: List(Command),
  budget: Budget,
) -> #(List(Outbound), List(Command), Budget) {
  case pending {
    [] -> #([], [], budget)
    [next, ..rest] ->
      case budget.spent < budget.capacity {
        False -> #([], pending, budget)
        True -> {
          let #(sends, left, budget) =
            drain(rest, Budget(..budget, spent: budget.spent + 1))
          #([command.encode(next), ..sends], left, budget)
        }
      }
  }
}

fn on_slot(shard: Shard) -> Step {
  case shard.phase {
    Queued(beat) -> {
      use payload <- unwrap_or_else(identify(shard.config), fn(bytes) {
        unusable(shard, bytes)
      })
      enter(
        shard,
        Move(
          phase: Identifying(beat),
          transport: Hold([payload]),
          plan: Plan(
            ..hold(),
            handshake: Arm(shard.config.tuning.handshake_timeout_ms),
          ),
          emit: [],
          note: [],
        ),
      )
    }
    _ ->
      enter(
        shard,
        Move(
          phase: shard.phase,
          transport: Hold([]),
          plan: Plan(..hold(), slot: Release),
          emit: [],
          note: [Ignored(OutOfPhase)],
        ),
      )
  }
}

fn identify(config: Config) -> Result(Outbound, Int) {
  measured(
    identify.identify(identify.Identity(
      token: config.token,
      intents: config.intents,
      properties: config.properties,
      large_threshold: config.large_threshold,
      shard: config.sharding,
      presence: config.presence,
    )),
  )
}

fn unusable(shard: Shard, bytes: Int) -> Step {
  halt(
    shard,
    transport: tear_down(shard.phase, close.Terminal),
    reason: IdentifyTooLarge(bytes),
    note: [],
  )
}

fn on_bytes(shard: Shard, data: BitArray) -> Step {
  let shard = awake(shard)
  case connected(shard.phase) {
    False -> ignore(shard, OutOfPhase)
    True -> intake(shard, data)
  }
}

fn intake(shard: Shard, message: BitArray) -> Step {
  case shard.config.compression {
    NoCompression ->
      note(shard, [UndecodableFrame(BinaryFrameWithoutCompression)])

    ZlibStream ->
      case
        reassembly.feed(
          shard.inbound.buffer,
          message:,
          max_bytes: shard.config.tuning.max_payload_bytes,
        )
      {
        reassembly.Overflow(bytes) -> corrupt(shard, BufferFull(bytes))

        reassembly.Partial(buffer) ->
          Step(Shard(..shard, inbound: Inbound(..shard.inbound, buffer:)), [])

        reassembly.Payload(bytes) -> {
          let shard =
            Shard(
              ..shard,
              inbound: Inbound(..shard.inbound, buffer: reassembly.empty),
            )
          case shard.inbound.inflating {
            Some(_) ->
              Step(
                Shard(
                  ..shard,
                  inbound: Inbound(
                    ..shard.inbound,
                    pending: list.append(shard.inbound.pending, [bytes]),
                  ),
                ),
                [],
              )
            None -> feed(shard, bytes)
          }
        }
      }
  }
}

fn feed(shard: Shard, payload: BitArray) -> Step {
  quiet(shard, shard.phase, Plan(..hold(), inflater: Feed(payload)))
}

fn on_inflated(
  shard: Shard,
  stamp: Stamp,
  result: Result(String, InflateFailure),
) {
  case shard.inbound.inflating {
    None -> ignore(shard, OutOfPhase)
    Some(outstanding) if outstanding != stamp ->
      ignore(shard, StaleInflate(stamp))
    Some(_) -> {
      let shard =
        Shard(..shard, inbound: Inbound(..shard.inbound, inflating: None))
      case result {
        Error(why) -> corrupt(shard, InflateBroke(why))
        Ok(text) -> chain(on_payload(shard, text))
      }
    }
  }
}

fn chain(step: Step) -> Step {
  let Step(shard:, outputs:) = step
  let idle = shard.inbound.inflating == None && connected(shard.phase)

  let next = case idle, shard.inbound.pending {
    True, [head, ..rest] -> Ok(#(head, rest))
    _, _ -> Error(Nil)
  }
  use #(payload, rest) <- unwrap_or_else(next, fn(_) { step })

  let shard = Shard(..shard, inbound: Inbound(..shard.inbound, pending: rest))
  let Step(shard:, outputs: more) = feed(shard, payload)
  let #(events, effects) =
    list.partition(outputs, fn(output) {
      case output {
        Emit(_) -> True
        _ -> False
      }
    })
  Step(shard, list.flatten([effects, more, events]))
}

fn unwrap_or_else(
  result: Result(a, e),
  otherwise: fn(e) -> b,
  next: fn(a) -> b,
) -> b {
  case result {
    Ok(value) -> next(value)
    Error(reason) -> otherwise(reason)
  }
}

fn corrupt(shard: Shard, why: Corruption) -> Step {
  let intent = resume_or_fresh(shard.phase)
  let note = case why {
    BufferFull(bytes:) -> BufferOverflow(bytes:)
    InflateBroke(why:) -> InflateFailed(why:)
  }
  retreat(
    shard,
    intent:,
    transport: tear_down(shard.phase, closing_intent(intent)),
    why: TransportCorrupt,
    floor: 0,
    inflater: Reset,
    note: [note],
  )
}
