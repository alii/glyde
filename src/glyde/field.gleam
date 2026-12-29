import gleam/option.{type Option, None, Some}

pub type Field(a) {
  Absent
  Null
  Present(a)
}

pub fn map(field: Field(a), with fun: fn(a) -> b) -> Field(b) {
  case field {
    Absent -> Absent
    Null -> Null
    Present(value) -> Present(fun(value))
  }
}

pub fn from_option(option: Option(a)) -> Field(a) {
  case option {
    Some(value) -> Present(value)
    None -> Absent
  }
}

pub fn or_null(option: Option(a)) -> Field(a) {
  case option {
    Some(value) -> Present(value)
    None -> Null
  }
}

pub fn is_absent(field: Field(a)) -> Bool {
  case field {
    Absent -> True
    Null | Present(_) -> False
  }
}
