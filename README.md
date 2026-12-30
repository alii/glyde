# glyde

A Discord library for Gleam.

Glyde is currently pre-1.0.0 release, so please try it out but be wary of papercuts.

```sh
gleam add glyde
```

```gleam
import envoy
import gleam/bool
import gleam/erlang/process
import gleam/int
import gleam/io
import gleam/otp/static_supervisor as supervisor
import glyde
import glyde/api.{describe_failure}
import glyde/intents
import glyde/message

pub fn main() -> Nil {
 let assert Ok(token) = envoy.get("DISCORD_TOKEN")

 let bot =
   glyde.new(
     state: 0,
     token:,
     intents: intents.new([
       intents.Guilds,
       intents.GuildMessages,
       intents.MessageContent,
     ]),
   )
   |> glyde.on_ready(fn(count, _api, ready) {
     io.println("logged in as " <> ready.me.user.username)
     count
   })
   |> glyde.on_message(fn(count, api, msg) {
     use <- bool.guard(msg.content != "!ping", count)
     let next = count + 1
     let text = "pong! #" <> int.to_string(next)
     case message.reply(api, msg, message.text(text)) {
       Ok(_) -> next
       Error(failure) -> {
         io.println_error("could not reply: " <> describe_failure(failure))
         count
       }
     }
   })

 let assert Ok(_) =
   supervisor.new(supervisor.OneForOne)
   |> supervisor.add(glyde.supervised(bot))
   |> supervisor.start

 process.sleep_forever()
}
```

Intents control which events Discord sends. `MessageContent` and the two
member intents have to be enabled on your app's settings page, or the gateway
closes the connection immediately.

Handlers:

| handler          | fires when                                      |
| ---------------- | ----------------------------------------------- |
| `on_message`     | someone posted a message                        |
| `on_interaction` | a slash command, a button, autocomplete         |
| `on_ready`       | connected, with the bot's own user and guilds   |
| `on_event`       | every dispatch, decoded, to match on yourself   |
| `on_status`      | glyde itself: connects, reconnects, rate limits |

## Keeping state

A handler is given the bot's state and returns the next one, like an actor.
`state` in `glyde.new` is the first one. In the bot above that is `0`, and each
`!ping` it answers returns the count plus one.

The state can be any type. A bot with nothing to remember passes `state: Nil`.

All the handlers share one process and one state:

- Events are handled one at a time, in the order Discord sent them.
- If several handlers match an event, they run in the order you added them. Each
  one gets the state the last one returned.
- A slow handler makes later events wait. An `api` call blocks until Discord
  answers, and that includes any wait for a rate limit.
- The Discord connection has its own process, so a slow or crashing handler does
  not drop it.
- If a handler crashes, its process restarts with the first state. Events that
  were already waiting are lost. Ones that arrive during the restart are kept.
- A reconnect to Discord does not reset the state.

`on_status` is different. It has no state and runs on glyde's own processes, so
keep it quick.

## Slow work

glyde never spawns a process for a handler on its own. When the work is slow,
ask for one with `jobs.run`:

```gleam
import glyde/jobs

|> glyde.on_message(fn(state, api, msg) {
  jobs.run(api, fn() {
    let report = build_report(msg.content)
    let assert Ok(_) = message.reply(api, msg, message.text(report))
    Nil
  })
  state
})
```

There is nothing to set up: jobs run under a supervisor that is part of the bot.
Outside a handler, `glyde.api(bot)` gives you the same `api`.

Each job gets its own process. A job that crashes is logged, is not run again,
and does not touch the bot or the other jobs. Jobs run at the same time, so they
can finish out of order, and they stop when the bot's supervisor stops.

Underneath, this is a `gleam/otp/factory_supervisor`. Add one of your own if you
need retries, or jobs that are actors.

A job cannot change the bot's state. If its result has to be remembered, keep
that part in an actor of your own and send the result there.

## Status

glyde writes connects, reconnects and fatal errors to stderr. Replace that
with your own logging:

```gleam
|> glyde.on_status(fn(it) { log(status.describe(it)) })
```

A status reports why a connection dropped, when the next attempt is due, and
when Discord is rate limiting you. `Halted` means the bot will not reconnect:
a bad token, or an intent that is not enabled.

## Values glyde doesn't know

Discord adds new kinds of channels, messages and so on all the time. A kind
glyde knows is `Ok`, and one it doesn't is `Error` with the number Discord sent:

```gleam
case message.type_ {
  Ok(message.ReplyMessage) -> "a reply"
  Ok(other) -> "type " <> int.to_string(message.message_type_to_int(other))
  Error(number) -> "a new type, " <> int.to_string(number)
}
```

A new kind of message still reaches `on_message`. A new kind of interaction
doesn't reach your interaction handlers, because glyde can't tell how to read
its data. It arrives in `on_event` as `Raw`, and `on_status` hears why.

Parts of a message layout, options of a command and answers to a form work the
same way. A new kind of part is an `Error` holding `Unreadable`, with its
type number and the JSON Discord sent. If you send the message or command back,
that part goes back unchanged.

`Error` is only for things that are new to glyde. If Discord sends something
broken, like a button with no `custom_id`, the whole event can't be read. It
arrives in `on_event` as `Raw`, and `on_status` hears why.

The functions that build layouts and options take plain values, so you only
write `Ok` yourself when you fill in a record by hand. To change the layout of
a message you're editing, use `message.replace_components`.

## Calling the API

Every handler is given an `api`. Pass it to any endpoint function:

```gleam
|> glyde.on_message(fn(_state, api, msg) {
  case message.reply(api, msg, message.text("hi")) {
    Ok(sent) -> io.println("sent as " <> id.to_string(sent.id))
    Error(failure) -> io.println_error(describe_failure(failure))
  }
})
```

Endpoints return a `Result`. A failure is either a refusal from Discord, no
answer at all, or the rate limiter declining to send, and
`describe_failure` in `glyde/api` renders all of them. A 429 is waited out and retried
before it reaches you.

There are about 80 endpoints, grouped by noun: `glyde/message`,
`glyde/channel`, `glyde/guild`, `glyde/member`, `glyde/role`, `glyde/user`,
`glyde/webhook`, `glyde/application_command`, `glyde/interaction`. Each module
holds its type, its builders and its endpoints.

IDs are typed, so a `ChannelId` does not fit where a `MessageId` goes.

## Slash commands

Register them on ready. Discord upserts by name, so this is safe on every boot.

```gleam
|> glyde.on_ready(fn(_state, api, ready) {
  let assert Some(app) = ready.application
  let hello = command.new_chat_input(name: "hello", description: "say hello")
  let assert Ok(_) =
    command.create_global_command(api, app.id, command.global(hello))
  Nil
})
|> glyde.on_interaction(fn(_state, api, it) {
  case it.data {
    interaction.CommandData(name: "hello", ..) -> {
      let assert Ok(_) = interaction.respond(api, it, message.text("hello!"))
      Nil
    }
    _ -> Nil
  }
})
```

The first response is due within three seconds, and time spent waiting behind
another handler counts. If the answer takes longer to
build, call `interaction.defer` first and `interaction.edit_response` when it
is ready.

A new global command can take an hour to appear. Guild commands appear
immediately, which is more useful during development.

The full version is in `examples/slash_command`.

## Layouts

Text, images, boxes and buttons can make up a whole message, with no `content`
or embeds. Discord calls this Components V2, and glyde sets the flag it needs.

```gleam
message.new()
|> message.component(
  component.container([
    component.text("## Deploy finished"),
    component.separator(),
    component.text("Everything is up."),
  ]),
)
```

## Forms

`interaction.open_modal` opens a form as the answer to a command or a button.
It has to be the first response, so do not `defer` first. The answers arrive
as another interaction.

```gleam
|> glyde.on_interaction(fn(_state, api, it) {
  case it.data {
    interaction.CommandData(name: "feedback", ..) -> {
      let form =
        modal.new(custom_id: "feedback", title: "Feedback", components: [
          modal.label("What went well?", modal.paragraph("good")),
        ])
      let assert Ok(_) = interaction.open_modal(api, it, form)
      Nil
    }
    interaction.ModalData(custom_id: "feedback", ..) -> {
      let good = interaction.modal_text(it.data, "good")
      ...
    }
    _ -> Nil
  }
})
```

## Testing

`glyde.with_transport` replaces the socket, the HTTP client and the clock, so
a whole session runs with no network. `glyde/testing` has the parts and
`test/glyde_test.gleam` puts them together.

The protocol underneath is a pure function from state and input to state and
outputs, in `glyde/gateway`. `glyde/client` drives it for a caller who wants
to own the processes, and `glyde/rest` turns endpoints into request values
that any HTTP client can send.

## Not included

No voice: no audio and no UDP.

No cache. Events arrive decoded, and where they go after that is up to you.

One connection per bot, which is enough for a few thousand guilds. The state
machines for a sharded fleet are in the library, but the wiring is not.
