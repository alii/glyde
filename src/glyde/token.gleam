pub opaque type Token {
  Token(reveal: fn() -> String)
}

pub fn new(secret: String) -> Token {
  Token(fn() { secret })
}

@internal
pub fn reveal(token: Token) -> String {
  token.reveal()
}
