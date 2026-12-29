import gleam/erlang/process
import gleam/list
import gleam/option.{type Option}
import gleam/otp/actor
import gleam/otp/static_supervisor as supervisor
import gleam/otp/supervision
import glyde/api
import glyde/channel
import glyde/event
import glyde/event/messages
import glyde/gateway
import glyde/gateway/command
import glyde/id
import glyde/intents.{type Intents}
import glyde/interaction
import glyde/internal/job_supervisor
import glyde/internal/limiter_actor
import glyde/internal/runtime
import glyde/internal/version
import glyde/member
import glyde/message
import glyde/ready
import glyde/rest
import glyde/status
import glyde/token
import glyde/transport
import glyde/transport/erlang as erlang_transport
import glyde/user
import glyde/voice_state

pub const api_version: Int = version.number

pub type Api =
  api.Api

pub type Message =
  message.Message

pub type Ready =
  ready.Ready

pub type Event =
  event.Event

pub type Interaction =
  interaction.Interaction

pub type ChannelId =
  id.ChannelId

pub type Status =
  status.Status

pub type Call(a) =
  rest.Call(a)

pub type CallFailure =
  api.CallFailure

pub type Failure =
  rest.Failure

pub type Transport =
  transport.Transport

pub opaque type Bot(state) {
  Bot(
    gateway: gateway.Config,
    rest: rest.Config,
    state: state,
    listeners: List(fn(state, Api, Event) -> state),
    status: fn(Status) -> Nil,
    transport: Transport,
    names: Names,
  )
}

type Names {
  Names(
    limiter: process.Name(limiter_actor.Message),
    jobs: process.Name(job_supervisor.Message),
    handlers: process.Name(Event),
    shard: process.Name(runtime.Message),
  )
}

pub fn new(
  state state: state,
  token secret: String,
  intents intents: Intents,
) -> Bot(state) {
  Bot(
    gateway: gateway.config(token: token.new(secret), intents:),
    rest: rest.config(rest.bot(secret)),
    state:,
    listeners: [],
    status: status.printing,
    transport: erlang_transport.default(),
    names: Names(
      limiter: process.new_name("glyde_limiter"),
      jobs: process.new_name("glyde_jobs"),
      handlers: process.new_name("glyde_handlers"),
      shard: process.new_name("glyde_shard"),
    ),
  )
}

pub fn on_message(
  bot: Bot(state),
  handler: fn(state, Api, Message) -> state,
) -> Bot(state) {
  use state, api, event <- on_event(bot)
  case event {
    event.MessageCreate(message:) -> handler(state, api, message)
    _ -> state
  }
}

pub fn on_message_edit(
  bot: Bot(state),
  handler: fn(state, Api, message.MessageUpdate) -> state,
) -> Bot(state) {
  use state, api, event <- on_event(bot)
  case event {
    event.MessageUpdate(message: update) -> handler(state, api, update)
    _ -> state
  }
}

pub fn on_message_delete(
  bot: Bot(state),
  handler: fn(state, Api, id.MessageId, id.ChannelId, Option(id.GuildId)) ->
    state,
) -> Bot(state) {
  use state, api, event <- on_event(bot)
  case event {
    event.MessageDelete(id: message_id, channel_id:, guild_id:) ->
      handler(state, api, message_id, channel_id, guild_id)
    _ -> state
  }
}

pub fn on_reaction_add(
  bot: Bot(state),
  handler: fn(state, Api, messages.ReactionAdd) -> state,
) -> Bot(state) {
  use state, api, event <- on_event(bot)
  case event {
    event.MessageReactionAdd(added) -> handler(state, api, added)
    _ -> state
  }
}

pub fn on_reaction_remove(
  bot: Bot(state),
  handler: fn(state, Api, messages.ReactionRemove) -> state,
) -> Bot(state) {
  use state, api, event <- on_event(bot)
  case event {
    event.MessageReactionRemove(removed) -> handler(state, api, removed)
    _ -> state
  }
}

pub fn on_member_join(
  bot: Bot(state),
  handler: fn(state, Api, id.GuildId, member.GuildMember) -> state,
) -> Bot(state) {
  use state, api, event <- on_event(bot)
  case event {
    event.GuildMemberAdd(guild_id:, member:) ->
      handler(state, api, guild_id, member)
    _ -> state
  }
}

pub fn on_member_leave(
  bot: Bot(state),
  handler: fn(state, Api, id.GuildId, user.User) -> state,
) -> Bot(state) {
  use state, api, event <- on_event(bot)
  case event {
    event.GuildMemberRemove(guild_id:, user:) ->
      handler(state, api, guild_id, user)
    _ -> state
  }
}

pub fn on_thread_create(
  bot: Bot(state),
  handler: fn(state, Api, channel.Channel) -> state,
) -> Bot(state) {
  use state, api, event <- on_event(bot)
  case event {
    event.ThreadCreate(channel: thread) -> handler(state, api, thread)
    _ -> state
  }
}

pub fn on_voice_state_update(
  bot: Bot(state),
  handler: fn(state, Api, voice_state.VoiceState) -> state,
) -> Bot(state) {
  use state, api, event <- on_event(bot)
  case event {
    event.VoiceStateUpdate(voice) -> handler(state, api, voice)
    _ -> state
  }
}

pub fn on_voice_server_update(
  bot: Bot(state),
  handler: fn(state, Api, String, id.GuildId, Option(String)) -> state,
) -> Bot(state) {
  use state, api, event <- on_event(bot)
  case event {
    event.VoiceServerUpdate(token:, guild_id:, endpoint:) ->
      handler(state, api, token, guild_id, endpoint)
    _ -> state
  }
}

pub fn on_ready(
  bot: Bot(state),
  handler: fn(state, Api, Ready) -> state,
) -> Bot(state) {
  use state, api, event <- on_event(bot)
  case event {
    event.ReadyEvent(ready) -> handler(state, api, ready)
    _ -> state
  }
}

pub fn on_interaction(
  bot: Bot(state),
  handler: fn(state, Api, Interaction) -> state,
) -> Bot(state) {
  use state, api, event <- on_event(bot)
  case event {
    event.InteractionCreate(interaction:) -> handler(state, api, interaction)
    _ -> state
  }
}

pub fn on_event(
  bot: Bot(state),
  handler: fn(state, Api, Event) -> state,
) -> Bot(state) {
  Bot(..bot, listeners: list.append(bot.listeners, [handler]))
}

pub fn on_status(bot: Bot(state), handler: fn(Status) -> a) -> Bot(state) {
  Bot(..bot, status: fn(it) {
    handler(it)
    Nil
  })
}

pub fn with_transport(bot: Bot(state), transport: Transport) -> Bot(state) {
  Bot(..bot, transport:)
}

pub fn supervised(
  bot: Bot(state),
) -> supervision.ChildSpecification(supervisor.Supervisor) {
  supervision.supervisor(fn() { supervisor.start(tree(bot)) })
}

pub fn start(
  bot: Bot(state),
) -> Result(actor.Started(supervisor.Supervisor), actor.StartError) {
  supervisor.start(tree(bot))
}

pub fn api(bot: Bot(state)) -> Api {
  api.new(
    process.named_subject(bot.names.limiter),
    bot.names.jobs,
    bot.rest,
    bot.transport.request,
  )
}

pub type CommandFailure {
  NotRunning
}

pub fn command(
  bot: Bot(state),
  command: command.Command,
) -> Result(Nil, CommandFailure) {
  case runtime.command(bot.names.shard, command) {
    Ok(Nil) -> Ok(Nil)
    Error(Nil) -> Error(NotRunning)
  }
}

fn tree(bot: Bot(state)) -> supervisor.Builder {
  let handle = api(bot)
  let listeners = bot.listeners
  let step = fn(state, event) {
    use state, listen <- list.fold(listeners, state)
    listen(state, handle, event)
  }
  let report = bot.status

  let limiter =
    supervision.worker(fn() {
      limiter_actor.start(bot.names.limiter, bot.transport.now, fn(notice) {
        report(status.Paced(notice))
      })
    })

  let handlers =
    supervision.supervisor(fn() {
      supervisor.new(supervisor.OneForOne)
      |> supervisor.restart_tolerance(intensity: 1000, period: 1)
      |> supervisor.add(
        supervision.worker(fn() {
          runtime.start_handlers(bot.names.handlers, bot.state, step)
        }),
      )
      |> supervisor.start
    })

  let shard =
    supervision.worker(fn() {
      runtime.start(
        bot.names.shard,
        bot.gateway,
        bot.transport,
        bot.names.handlers,
        report,
      )
    })
    |> supervision.restart(supervision.Transient)

  supervisor.new(supervisor.OneForOne)
  |> supervisor.add(limiter)
  |> supervisor.add(job_supervisor.supervised(bot.names.jobs))
  |> supervisor.add(handlers)
  |> supervisor.add(shard)
}
