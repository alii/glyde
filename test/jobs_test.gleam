import gleam/erlang/process.{type Pid}
import gleam/int
import gleam/list
import gleam/otp/actor
import gleam/otp/supervision
import glyde
import glyde/intents
import glyde/internal/job_supervisor
import glyde/internal/timing
import glyde/jobs
import glyde/testing/frames
import glyde/transport

fn started() -> #(glyde.Api, Pid) {
  let bot =
    glyde.new(state: Nil, token: frames.token, intents: intents.none())
    |> glyde.with_transport(transport.Transport(
      open: fn(_) { quiet() },
      request: fn(_) { panic as "this bot never calls REST" },
      now: timing.now,
      idle: process.sleep,
    ))
  let assert Ok(actor.Started(pid: tree, data: _)) = glyde.start(bot)
  #(glyde.api(bot), tree)
}

fn quiet() -> transport.Socket {
  transport.Socket(
    send: fn(_) { True },
    close: fn(_) { Nil },
    drop: fn() { Nil },
    turn: fn(in_ms) {
      process.sleep(int.min(in_ms, 20))
      #(quiet(), [])
    },
  )
}

fn down(pid: Pid) -> Nil {
  let monitor = process.monitor(pid)
  let assert Ok(_) =
    process.new_selector()
    |> process.select_specific_monitor(monitor, fn(down) { down })
    |> process.selector_receive(1000)
  Nil
}

pub fn the_child_specification_is_a_permanent_supervisor_test() {
  let spec = job_supervisor.supervised(process.new_name("jobs"))
  assert spec.restart == supervision.Permanent
  assert spec.child_type == supervision.Supervisor
  assert spec.significant == False
}

pub fn a_job_runs_in_its_own_process_test() {
  let #(api, _tree) = started()
  let inbox = process.new_subject()

  jobs.run(api, fn() { process.send(inbox, process.self()) })

  let assert Ok(pid) = process.receive(inbox, 1000)
  assert pid != process.self()
}

pub fn jobs_run_at_the_same_time_test() {
  let #(api, _tree) = started()
  let inbox = process.new_subject()

  jobs.run(api, fn() {
    let gate = process.new_subject()
    process.send(inbox, Ok(gate))
    let assert Ok(Nil) = process.receive(gate, 1000)
    process.send(inbox, Error("first"))
  })
  let assert Ok(Ok(gate)) = process.receive(inbox, 1000)

  jobs.run(api, fn() { process.send(inbox, Error("second")) })
  assert process.receive(inbox, 1000) == Ok(Error("second"))

  process.send(gate, Nil)
  assert process.receive(inbox, 1000) == Ok(Error("first"))
}

pub fn a_crashed_job_is_not_run_again_and_harms_no_other_test() {
  let #(api, _tree) = started()
  let inbox = process.new_subject()

  jobs.run(api, fn() {
    process.send(inbox, process.self())
    process.sleep_forever()
  })
  let assert Ok(bystander) = process.receive(inbox, 1000)

  list.repeat(Nil, 5)
  |> list.each(fn(_) {
    jobs.run(api, fn() {
      process.send(inbox, process.self())
      panic as "job crashes"
    })
    let assert Ok(pid) = process.receive(inbox, 1000)
    down(pid)
  })

  assert process.receive(inbox, 50) == Error(Nil)
  assert process.is_alive(bystander)
}

pub fn jobs_stop_with_the_tree_test() {
  let #(api, tree) = started()
  let inbox = process.new_subject()

  jobs.run(api, fn() {
    process.send(inbox, process.self())
    process.sleep_forever()
  })
  let assert Ok(job) = process.receive(inbox, 1000)

  process.unlink(tree)
  process.send_exit(tree)
  down(tree)
  assert !process.is_alive(job)
}
