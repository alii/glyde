import gleam/erlang/process.{type Name, type Subject}
import gleam/http/request.{type Request}
import gleam/result
import glyde/internal/job_supervisor
import glyde/internal/limiter_actor
import glyde/rest.{type Call}
import glyde/rest/error
import glyde/rest/headers
import glyde/rest/limiter
import glyde/rest/route.{type Route}
import glyde/transport

pub opaque type Api {
  Api(
    limiter: Subject(limiter_actor.Message),
    jobs: Name(job_supervisor.Message),
    rest: rest.Config,
    request: fn(Request(BitArray)) -> transport.Answer,
  )
}

@internal
pub fn new(
  limiter: Subject(limiter_actor.Message),
  jobs: Name(job_supervisor.Message),
  rest: rest.Config,
  request: fn(Request(BitArray)) -> transport.Answer,
) -> Api {
  Api(limiter:, jobs:, rest:, request:)
}

@internal
pub fn jobs(api: Api) -> Name(job_supervisor.Message) {
  api.jobs
}

pub type CallFailure {
  Refused(rest.Failure)
  Unreachable(transport.Unreachable)
  Withheld(limiter.Refusal)
}

pub fn describe_failure(failure: CallFailure) -> String {
  case failure {
    Refused(refusal) -> error.describe(refusal)
    Unreachable(reason) -> transport.describe(reason)
    Withheld(limiter.InvalidBudgetSpent) ->
      "not sent, the invalid-request budget is spent"
    Withheld(limiter.Backlogged) -> "not sent, too many calls waiting"
    Withheld(limiter.DuplicateTicket) -> "not sent, duplicate ticket"
  }
}

const max_attempts: Int = 3

pub fn execute(api: Api, call: Call(a)) -> Result(a, CallFailure) {
  let built = rest.request_bytes(api.rest, call)
  use response <- result.try(attempt(api, built, rest.route(call), 1))
  rest.response(
    call,
    status: response.status,
    headers: response.headers,
    body: response.body,
  )
  |> result.map_error(Refused)
}

fn attempt(api: Api, built: Request(BitArray), route: Route, tries: Int) {
  case limiter_actor.acquire(api.limiter, route, tries > 1) {
    limiter_actor.Refused(why) -> Error(Withheld(why))
    limiter_actor.Granted(ticket) ->
      case api.request(built) {
        Error(reason) -> {
          limiter_actor.settle(api.limiter, ticket, limiter.Opaque)
          Error(Unreachable(reason))
        }
        Ok(got) -> {
          let outcome =
            headers.outcome(
              status: got.status,
              headers: got.headers,
              body: got.body,
            )
          limiter_actor.settle(api.limiter, ticket, outcome)
          case got.status == 429 && tries < max_attempts {
            True -> attempt(api, built, route, tries + 1)
            False -> Ok(got)
          }
        }
      }
  }
}
