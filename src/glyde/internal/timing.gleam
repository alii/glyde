import gleam/erlang/process
import gleam/int

pub fn now() -> Int {
  monotonic_time(Millisecond)
  - convert_time_unit(system_info(StartTime), Native, Millisecond)
}

pub fn sleep(in_ms: Int) -> Nil {
  process.sleep(int.max(0, in_ms))
}

type TimeUnit {
  Millisecond

  Native
}

type SystemInfo {
  StartTime
}

@external(erlang, "erlang", "monotonic_time")
fn monotonic_time(unit: TimeUnit) -> Int

@external(erlang, "erlang", "system_info")
fn system_info(item: SystemInfo) -> Int

@external(erlang, "erlang", "convert_time_unit")
fn convert_time_unit(value: Int, from: TimeUnit, to: TimeUnit) -> Int
