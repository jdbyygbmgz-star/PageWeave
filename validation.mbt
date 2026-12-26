///|
/// A named column must contain a nonblank value, decimal or ISO calendar date.
/// Type checks allow the exact empty string for optional cells.
#derive(FromJson)
pub(all) struct ValueCheck {
  field : String
  kind : String
}

///|
fn decimal_text(text : String) -> Bool {
  let mut dot = false
  let mut digits = 0
  for i, c in text.iter2() {
    if i == 0 && (c == '-' || c == '+') {
      continue
    }
    if c == '.' && !dot && digits > 0 {
      dot = true
      digits = 0
    } else if c >= '0' && c <= '9' {
      digits += 1
    } else {
      return false
    }
  }
  digits > 0
}

///|
fn iso_day(text : String) -> Bool {
  if text.length() != 10 {
    return false
  }
  let mut year = 0
  let mut month = 0
  let mut day = 0
  for i, c in text.iter2() {
    if i == 4 || i == 7 {
      if c != '-' {
        return false
      }
    } else {
      if c < '0' || c > '9' {
        return false
      }
      let n = c.to_int() - '0'.to_int()
      if i < 4 {
        year = year * 10 + n
      } else if i < 7 {
        month = month * 10 + n
      } else {
        day = day * 10 + n
      }
    }
  }
  if year == 0 || month < 1 || month > 12 || day < 1 {
    return false
  }
  let last_day = match month {
    2 =>
      if year % 4 == 0 && (year % 100 != 0 || year % 400 == 0) {
        29
      } else {
        28
      }
    4 | 6 | 9 | 11 => 30
    _ => 31
  }
  day <= last_day
}

///|
/// Check the first failing rule in caller order without coercing the value.
fn check_values(
  rules : Array[(Int32, String)],
  plan : Array[Int32],
  row : Array[String],
) -> String {
  for pair in rules {
    let col = plan[pair.0]
    let text = if col < 0 { "" } else { row[col] }
    if pair.1 == "nonblank" && text.trim().is_empty() {
      return "empty_value"
    }
    if text == "" {
      continue
    }
    if pair.1 == "decimal" && !decimal_text(text) {
      return "invalid_decimal"
    }
    if pair.1 == "date" && !iso_day(text) {
      return "invalid_date"
    }
  }
  ""
}
