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
      let text = "pong! that's number " <> int.to_string(next)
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
