import gleam/int
import glyde/rng.{type Rng}

const max_exponent = 16

pub const attempt_cap: Int = 32

pub fn bump(attempts: Int) -> Int {
  int.min(attempts + 1, attempt_cap)
}

pub fn exhausted(attempts: Int, limit limit: Int) -> Bool {
  attempts >= int.clamp(limit, min: 1, max: attempt_cap)
}

pub fn delay(
  generator: Rng,
  attempts attempts: Int,
  base base: Int,
  max max: Int,
) -> #(Rng, Int) {
  let ceiling = int.max(0, int.min(base * rung(attempts - 1), max))
  let half = ceiling / 2
  let #(generator, jitter) = rng.below(generator, half)
  #(generator, half + jitter)
}

fn rung(steps: Int) -> Int {
  case int.clamp(steps, min: 0, max: max_exponent) {
    0 -> 1
    n -> 2 * rung(n - 1)
  }
}
