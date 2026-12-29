import envoy
import gleam/erlang/process
import gleam/io
import gleam/option.{Some}
import gleam/otp/static_supervisor as supervisor
import glyde
import glyde/api.{describe_failure}
import glyde/application_command as command
import glyde/intents
import glyde/interaction
import glyde/message

pub fn main() -> Nil {
  let assert Ok(token) = envoy.get("DISCORD_TOKEN")

  let bot =
    glyde.new(state: Nil, token:, intents: intents.none())
    |> glyde.on_ready(fn(_state, api, ready) {
      io.println("logged in as " <> ready.me.user.username)
      case ready.application {
        Some(app) -> {
          let hello =
            command.new_chat_input(name: "hello", description: "say hello")
          command.create_global_command(api, app.id, command.global(hello))
          |> print_failure("could not register /hello")
        }
        _ -> Nil
      }
    })
    |> glyde.on_interaction(fn(_state, api, it) {
      case it.data {
        interaction.CommandData(name: "hello", ..) -> {
          let who = case interaction.invoking_user(it) {
            Some(user) -> user.username
            _ -> "there"
          }
          interaction.respond(api, it, message.text("hello " <> who <> "!"))
          |> print_failure("could not respond")
        }
        _ -> Nil
      }
    })

  let assert Ok(_) =
    supervisor.new(supervisor.OneForOne)
    |> supervisor.add(glyde.supervised(bot))
    |> supervisor.start

  process.sleep_forever()
}

fn print_failure(result: Result(a, api.CallFailure), what: String) -> Nil {
  case result {
    Ok(_) -> Nil
    Error(failure) ->
      io.println_error(what <> ": " <> describe_failure(failure))
  }
}
