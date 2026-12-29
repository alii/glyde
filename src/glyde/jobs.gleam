import gleam/erlang/process
import glyde/api.{type Api}
import glyde/internal/job_supervisor

pub fn run(api: Api, job: fn() -> Nil) -> process.Pid {
  job_supervisor.run(api.jobs(api), job)
}
