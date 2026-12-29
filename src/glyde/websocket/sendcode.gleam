pub opaque type SendCode {
  SendCode(number: Int)
}

pub const shutdown: SendCode = SendCode(1000)

pub const resume: SendCode = SendCode(4000)

pub fn new(number: Int) -> Result(SendCode, Int) {
  case number == 1000 || { number >= 3000 && number <= 4999 } {
    True -> Ok(SendCode(number))
    False -> Error(number)
  }
}

pub fn to_int(code: SendCode) -> Int {
  code.number
}
