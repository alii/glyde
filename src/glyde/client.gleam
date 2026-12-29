import gleam/list
import gleam/option.{type Option}
import glyde/gateway.{
  type Conn, type Event, type Host, type Input, type Notice, type Output,
  type Session, type Shard, type Stamp, type Timer,
}
import glyde/gateway/command.{type Command}
import glyde/gateway/frame.{type Outbound}
import glyde/intents.{type Intents}
import glyde/token
import glyde/websocket/sendcode

pub type Transport(state) {
  Transport(
    open: fn(state, Conn, Host, String) -> state,
    send: fn(state, Outbound) -> state,
    close: fn(state, sendcode.SendCode) -> state,
    drop: fn(state) -> state,
    arm: fn(state, Timer, Int, Stamp) -> state,
    cancel: fn(state, Timer) -> state,
  )
}

pub fn discarding() -> Transport(state) {
  Transport(
    open: fn(state, _, _, _) { state },
    send: fn(state, _) { state },
    close: fn(state, _) { state },
    drop: fn(state) { state },
    arm: fn(state, _, _, _) { state },
    cancel: fn(state, _) { state },
  )
}

pub type Slots(state) {
  Solo
  Fleet(request: fn(state, Conn) -> state, release: fn(state, Conn) -> state)
}

pub type Inflater(state) {
  Plaintext
  Zlib(
    inflate: fn(state, Conn, Stamp, BitArray) -> state,
    reset: fn(state, Conn) -> state,
  )
}

pub type Next(state) {
  Next(state: state, commands: List(Command))
}

pub fn keep(state: state) -> Next(state) {
  Next(state:, commands: [])
}

pub fn sending(next: Next(state), command: Command) -> Next(state) {
  Next(..next, commands: list.append(next.commands, [command]))
}

pub fn collecting(events: List(Event), event: Event) -> Next(List(Event)) {
  keep([event, ..events])
}

pub opaque type Bot(state) {
  Bot(
    shard: Shard,
    state: state,
    transport: Transport(state),
    slots: Slots(state),
    inflater: Inflater(state),
    handle: fn(state, Event) -> Next(state),
    notice: fn(state, Notice) -> state,
    queue: List(Input),
  )
}

const default_seed: Int = 1

pub fn new(
  token secret: String,
  intents intents: Intents,
  transport transport: Transport(Nil),
) -> Bot(Nil) {
  stateful(
    config: gateway.config(token: token.new(secret), intents:),
    state: Nil,
    transport:,
  )
}

pub fn stateful(
  config config: gateway.Config,
  state state: state,
  transport transport: Transport(state),
) -> Bot(state) {
  from_shard(
    shard: gateway.new(config:, seed: default_seed),
    state:,
    transport:,
  )
}

pub fn from_shard(
  shard shard: Shard,
  state state: state,
  transport transport: Transport(state),
) -> Bot(state) {
  Bot(
    shard: compressing(shard, gateway.NoCompression),
    state:,
    transport:,
    slots: Solo,
    inflater: Plaintext,
    handle: fn(state, _) { keep(state) },
    notice: fn(state, _) { state },
    queue: [],
  )
}

pub fn on_event(
  bot: Bot(state),
  handle: fn(state, Event) -> Next(state),
) -> Bot(state) {
  Bot(..bot, handle:)
}

pub fn on_notice(
  bot: Bot(state),
  notice: fn(state, Notice) -> state,
) -> Bot(state) {
  Bot(..bot, notice:)
}

pub fn with_slots(bot: Bot(state), slots: Slots(state)) -> Bot(state) {
  Bot(..bot, slots:)
}

pub fn with_inflater(bot: Bot(state), inflater: Inflater(state)) -> Bot(state) {
  let compression = case inflater {
    Plaintext -> gateway.NoCompression
    Zlib(..) -> gateway.ZlibStream
  }
  Bot(..bot, shard: compressing(bot.shard, compression), inflater:)
}

fn compressing(shard: Shard, compression: gateway.Compression) -> Shard {
  gateway.with_compression(shard, compression)
}

pub fn with_seed(bot: Bot(state), seed: Int) -> Bot(state) {
  Bot(..bot, shard: gateway.reseed(shard: bot.shard, seed:))
}

pub fn state(bot: Bot(state)) -> state {
  bot.state
}

pub fn update(bot: Bot(state), with: fn(state) -> state) -> Bot(state) {
  Bot(..bot, state: with(bot.state))
}

pub fn shard(bot: Bot(state)) -> Shard {
  bot.shard
}

pub fn session(bot: Bot(state)) -> Option(Session) {
  gateway.session(bot.shard)
}

pub fn conn(bot: Bot(state)) -> Conn {
  gateway.conn(bot.shard)
}

pub fn is_terminal(bot: Bot(state)) -> Bool {
  gateway.is_terminal(bot.shard)
}

pub fn start(bot: Bot(state)) -> Bot(state) {
  feed(bot, gateway.Start)
}

pub fn opened(bot: Bot(state), conn: Conn) -> Bot(state) {
  feed(bot, gateway.Opened(conn))
}

pub fn open_failed(
  bot: Bot(state),
  conn: Conn,
  failure: gateway.DialFailure,
) -> Bot(state) {
  feed(bot, gateway.OpenFailed(conn, failure))
}

pub fn received(bot: Bot(state), conn: Conn, text: String) -> Bot(state) {
  feed(bot, gateway.Frame(conn, text))
}

pub fn received_bytes(
  bot: Bot(state),
  conn: Conn,
  data: BitArray,
) -> Bot(state) {
  feed(bot, gateway.Bytes(conn, data))
}

pub fn inflated(
  bot: Bot(state),
  conn: Conn,
  stamp: Stamp,
  result: Result(String, gateway.InflateFailure),
) -> Bot(state) {
  feed(bot, gateway.Inflated(conn, stamp, result))
}

pub fn closed(bot: Bot(state), conn: Conn, code: Option(Int)) -> Bot(state) {
  feed(bot, gateway.Closed(conn, code))
}

pub fn timer_fired(bot: Bot(state), timer: Timer, stamp: Stamp) -> Bot(state) {
  feed(bot, gateway.Fired(timer, stamp))
}

pub fn slot_granted(bot: Bot(state), conn: Conn) -> Bot(state) {
  feed(bot, gateway.IdentifySlotGranted(conn))
}

pub fn command(bot: Bot(state), command: Command) -> Bot(state) {
  feed(bot, gateway.Command(command))
}

pub fn stop(bot: Bot(state)) -> Bot(state) {
  feed(bot, gateway.Stop)
}

pub fn feed(bot: Bot(state), input: Input) -> Bot(state) {
  drain(advance(bot, input))
}

fn drain(bot: Bot(state)) -> Bot(state) {
  case bot.queue {
    [] -> bot
    [next, ..rest] -> drain(advance(Bot(..bot, queue: rest), next))
  }
}

fn advance(bot: Bot(state), input: Input) -> Bot(state) {
  let gateway.Step(shard:, outputs:) = gateway.step(bot.shard, input)
  list.fold(outputs, Bot(..bot, shard:), perform)
}

fn perform(bot: Bot(state), output: Output) -> Bot(state) {
  case output {
    gateway.Open(conn, host, path) ->
      set(bot, bot.transport.open(bot.state, conn, host, path))

    gateway.Send(payload) -> set(bot, bot.transport.send(bot.state, payload))

    gateway.Close(code) -> set(bot, bot.transport.close(bot.state, code))

    gateway.Drop -> set(bot, bot.transport.drop(bot.state))

    gateway.ArmTimer(timer, in_ms, stamp) ->
      set(bot, bot.transport.arm(bot.state, timer, in_ms, stamp))

    gateway.CancelTimer(timer) ->
      set(bot, bot.transport.cancel(bot.state, timer))

    gateway.RequestIdentifySlot(conn) ->
      case bot.slots {
        Solo -> queue(bot, gateway.IdentifySlotGranted(conn))
        Fleet(request:, release: _) -> set(bot, request(bot.state, conn))
      }

    gateway.ReleaseIdentifySlot(conn) ->
      case bot.slots {
        Solo -> bot
        Fleet(request: _, release:) -> set(bot, release(bot.state, conn))
      }

    gateway.Inflate(conn, stamp, bytes) ->
      case bot.inflater {
        Zlib(inflate:, reset: _) ->
          set(bot, inflate(bot.state, conn, stamp, bytes))
        Plaintext ->
          queue(
            bot,
            gateway.Inflated(conn, stamp, Error(gateway.NoInflateContext)),
          )
      }

    gateway.ResetInflater(conn) ->
      case bot.inflater {
        Plaintext -> bot
        Zlib(inflate: _, reset:) -> set(bot, reset(bot.state, conn))
      }

    gateway.Emit(event) -> {
      let Next(state:, commands:) = bot.handle(bot.state, event)
      list.fold(commands, Bot(..bot, state:), fn(bot, wanted) {
        queue(bot, gateway.Command(wanted))
      })
    }

    gateway.Note(notice) -> set(bot, bot.notice(bot.state, notice))
  }
}

fn set(bot: Bot(state), state: state) -> Bot(state) {
  Bot(..bot, state:)
}

fn queue(bot: Bot(state), input: Input) -> Bot(state) {
  Bot(..bot, queue: list.append(bot.queue, [input]))
}
