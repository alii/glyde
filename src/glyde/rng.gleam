import gleam/int
import gleam/option.{type Option, None, Some}

pub opaque type Rng {
  Minstd(state: Int)
  Fixed(value: Int)
}

const modulus = 2_147_483_647

const multiplier = 48_271

const fixed_span = 1_000_000_000

pub fn seed(n: Int) -> Rng {
  Minstd(scramble(fold(n)))
}

fn fold(n: Int) -> Int {
  let folded = { n - 1 } % { modulus - 1 }
  case folded < 0 {
    True -> folded + modulus
    False -> folded + 1
  }
}

pub fn at(state: Int) -> Rng {
  Minstd(fold(state))
}

pub fn state(rng: Rng) -> Option(Int) {
  case rng {
    Minstd(state) -> Some(state)
    Fixed(_) -> None
  }
}

fn scramble(state: Int) -> Int {
  advance(advance(state))
}

pub fn fixed(value: Int) -> Rng {
  Fixed(int.clamp(value, 0, fixed_span - 1))
}

pub fn below(rng: Rng, bound: Int) -> #(Rng, Int) {
  draw(rng, 0, bound)
}

pub fn between(rng: Rng, low low: Int, high high: Int) -> #(Rng, Int) {
  draw(rng, low, high)
}

pub fn unit(rng: Rng) -> #(Rng, Float) {
  case rng {
    Fixed(value) -> #(rng, fraction(value))
    Minstd(state) -> {
      let state = advance(state)
      #(Minstd(state), int.to_float(state) /. int.to_float(modulus))
    }
  }
}

fn fraction(value: Int) -> Float {
  int.to_float(value) /. int.to_float(fixed_span)
}

fn draw(rng: Rng, low: Int, high: Int) -> #(Rng, Int) {
  let span = high - low
  case rng {
    Fixed(value) if span > 0 -> #(rng, low + span * value / fixed_span)
    Fixed(_) -> #(rng, low)

    Minstd(state) -> {
      let state = advance(state)
      case span > 0 {
        True -> #(Minstd(state), low + state % span)
        False -> #(Minstd(state), low)
      }
    }
  }
}

fn advance(state: Int) -> Int {
  state * multiplier % modulus
}
