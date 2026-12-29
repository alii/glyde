import gleam/erlang/process.{type Name}
import gleam/otp/actor
import gleam/otp/factory_supervisor as factory
import gleam/otp/supervision

pub type Message =
  factory.Message(fn() -> Nil, Nil)

pub fn supervised(
  name: Name(Message),
) -> supervision.ChildSpecification(factory.Supervisor(fn() -> Nil, Nil)) {
  factory.worker_child(start_job)
  |> factory.named(name)
  |> factory.restart_strategy(supervision.Temporary)
  |> factory.supervised
}

pub fn run(name: Name(Message), job: fn() -> Nil) -> process.Pid {
  let assert Ok(actor.Started(pid:, data: Nil)) =
    factory.start_child(factory.get_by_name(name), job)
  pid
}

fn start_job(job: fn() -> Nil) -> actor.StartResult(Nil) {
  Ok(actor.Started(pid: process.spawn(job), data: Nil))
}
