///|
/// A one-based logical record and field, independent of embedded newlines.
#derive(ToJson)
pub(all) struct CsvProblem {
  row : Int32
  column : Int32
  error : String
}

///|
/// Accept comma-separated text, optional leading BOM and CR, LF or CRLF
/// records. Keep embedded newlines and ragged rows for subsequent review.
pub fn read_csv(text : String) -> Result[Array[Array[String]], CsvProblem] {
  let rows : Array[Array[String]] = []
  let mut row : Array[String] = []
  let cell = StringBuilder()
  let mut quoted = false
  let mut closed = false
  let mut after_cr = false
  for i, c in text.iter2() {
    if i == 0 && c == '\u{FEFF}' {
      continue
    }
    if after_cr {
      after_cr = false
      if c == '\n' {
        continue
      }
    }
    if quoted {
      if c == '"' {
        quoted = false
        closed = true
      } else {
        cell.write_char(c)
      }
    } else if c == ',' || c == '\n' || c == '\r' {
      row.push(cell.to_string())
      cell.reset()
      closed = false
      if c != ',' {
        rows.push(row)
        row = []
        after_cr = c == '\r'
      }
    } else if c == '"' && (closed || cell.is_empty()) {
      if closed {
        cell.write_char('"')
      }
      quoted = true
      closed = false
    } else if closed || c == '"' {
      return Err({
        row: rows.length() + 1,
        column: row.length() + 1,
        error: "invalid_quote",
      })
    } else {
      cell.write_char(c)
    }
  }
  if quoted {
    return Err({
      row: rows.length() + 1,
      column: row.length() + 1,
      error: "unclosed_quote",
    })
  }
  if !row.is_empty() || !cell.is_empty() || closed {
    row.push(cell.to_string())
    rows.push(row)
  }
  Ok(rows)
}

///|
/// Lossless text encoding for non-empty records. Quote every field, even
/// singleton empty strings. A zero-column row becomes one empty field.
/// This codec does not change formula-like text for spreadsheet consumers.
pub fn write_csv(rows : Array[Array[String]]) -> String {
  let out = StringBuilder()
  for i, row in rows {
    if i > 0 {
      out.write_string("\r\n")
    }
    if row.is_empty() {
      out.write_string("\"\"")
    }
    for col, value in row {
      if col > 0 {
        out.write_char(',')
      }
      out.write_char('"')
      for c in value.iter() {
        if c == '"' {
          out.write_char('"')
        }
        out.write_char(c)
      }
      out.write_char('"')
    }
  }
  out.to_string()
}

///|
/// JSON wrappers for clients using the compiled JavaScript build.
#export_name("decode_csv")
pub fn decode_csv(text : String) -> String {
  match read_csv(text) {
    Ok(rows) => Json::object({ "rows": @json.to_json(rows) }).stringify()
    Err(problem) => @json.to_json(problem).stringify()
  }
}

///|
#export_name("encode_csv")
pub fn encode_csv(input : String) -> String {
  let rows : Array[Array[String]] = @json.from_json(@json.parse(input)) catch {
    _ => return "{\"error\":\"invalid_input\"}"
  }
  Json::object({ "text": Json::string(write_csv(rows)) }).stringify()
}
