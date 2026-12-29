import glyde/internal/timing

pub fn now_counts_up_from_the_vm_starting_test() {
  assert timing.now() >= 0

  assert timing.now() < 3_600_000
}

pub fn now_only_goes_forwards_test() {
  let first = timing.now()
  timing.sleep(20)
  let second = timing.now()

  assert second >= first
  assert second - first >= 20
}

pub fn sleep_treats_a_wait_already_over_as_no_wait_test() {
  let before = timing.now()
  timing.sleep(0)
  timing.sleep(-1)
  timing.sleep(-576_460_752_000)

  assert timing.now() - before < 1000
}
