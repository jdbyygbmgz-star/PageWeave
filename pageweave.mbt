///|
/// A canonical column name and the exact header spellings approved by the caller.
#derive(FromJson)
pub(all) struct Field {
  name : String
  aliases : Array[String]
  required : Bool
}

///|
/// Input is an extracted grid, with the header counted as source row 1.
#derive(FromJson)
pub(all) struct Page {
  number : Int32
  header : Array[String]
  rows : Array[Array[String]]
}

///|
/// Source positions are one-based. Empty strings remain present values.
#derive(ToJson)
pub(all) struct Cell {
  text : String
  column : Int32
}

///|
pub(all) struct Record {
  page : Int32
  row : Int32
  cells : Array[Cell?]
}

///|
/// Review entries keep the original cells. No guessed value enters the output.
#derive(ToJson)
pub(all) struct Review {
  page : Int32
  row : Int32
  reason : String
  original : Array[String]
}

///|
#derive(ToJson)
pub(all) struct ResultSet {
  records : Array[Record]
  review : Array[Review]
}

///|
/// An alias belonging to two different fields is marked as ambiguous.
/// Repeating a spelling within a single field is harmless.
fn build_lookup(fields : Array[Field]) -> Map[String, Int32] {
  let names : Map[String, Int32] = Map([])
  for i, field in fields {
    for spelling in [field.name] + field.aliases {
      match names.get(spelling) {
        Some(prev) => if prev != i { names[spelling] = -1 }
        None => names[spelling] = i
      }
    }
  }
  names
}

///|
fn header_plan(
  fields : Array[Field],
  names : Map[String, Int32],
  header : Array[String],
) -> (Array[Int32], String) {
  let plan = Array::make(fields.length(), -1)
  if header.is_empty() {
    return (plan, "missing_header")
  }
  for col, label in header {
    if label == "" {
      return (plan, "empty_label")
    }
    let target = match names.get(label) {
      None => return (plan, "unknown_label")
      Some(index) => index
    }
    if target < 0 {
      return (plan, "ambiguous_label")
    }
    if plan[target] >= 0 {
      return (plan, "duplicate_field")
    }
    plan[target] = col
  }
  for i, field in fields {
    if field.required && plan[i] < 0 {
      return (plan, "missing_required")
    }
  }
  (plan, "")
}

///|
/// Route matching values in one named field to human review.
#derive(FromJson)
pub(all) struct Marker {
  field : String
  value : String
}

///|
/// Align each page independently. Every data row lands in exactly one output.
pub fn align(
  fields : Array[Field],
  pages : Array[Page],
  markers~ : Array[Marker] = [],
  checks~ : Array[ValueCheck] = [],
) -> ResultSet {
  let records : Array[Record] = []
  let review : Array[Review] = []
  let names = build_lookup(fields)
  let seen : Map[String, Bool] = Map([])
  let mut schema_ok = !fields.is_empty()
  for f in fields {
    if f.name == "" || seen.contains(f.name) || f.aliases.contains("") {
      schema_ok = false
    }
    seen[f.name] = true
  }
  let flagged : Map[Int32, Map[String, Bool]] = Map([])
  for rule in markers {
    match names.get(rule.field) {
      Some(i) if i >= 0 && fields[i].name == rule.field && rule.value != "" => {
        let values = flagged.get(i).unwrap_or(Map([]))
        values[rule.value] = true
        flagged[i] = values
      }
      _ => schema_ok = false
    }
  }
  let rules : Array[(Int32, String)] = []
  for check in checks {
    match names.get(check.field) {
      Some(i) if i >= 0 &&
        fields[i].name == check.field &&
        (
          check.kind == "date" ||
          check.kind == "decimal" ||
          check.kind == "nonblank"
        ) => rules.push((i, check.kind))
      _ => schema_ok = false
    }
  }
  let counts : Map[Int32, Int32] = Map([])
  for sheet in pages {
    counts[sheet.number] = counts.get(sheet.number).unwrap_or(0) + 1
  }
  for sheet in pages {
    let (plan, problem) = if !schema_ok {
      ([], "invalid_schema")
    } else if sheet.number < 1 {
      ([], "invalid_page")
    } else if counts.get(sheet.number).unwrap_or(0) > 1 {
      ([], "duplicate_page")
    } else {
      header_plan(fields, names, sheet.header)
    }
    if problem != "" {
      review.push({
        page: sheet.number,
        row: 1,
        reason: problem,
        original: sheet.header.copy(),
      })
    }
    let markers_by_col : Array[(Int32, Map[String, Bool])] = []
    if problem == "" {
      for dest, reasons in flagged {
        if plan[dest] >= 0 {
          markers_by_col.push((plan[dest], reasons))
        }
      }
    }
    for idx, values in sheet.rows {
      let reason = if problem != "" {
        "blocked_by_header"
      } else if values.length() != sheet.header.length() {
        "wrong_width"
      } else if values == sheet.header {
        "possible_header"
      } else if markers_by_col.any(fn(pair) { pair.1.contains(values[pair.0]) }) {
        "review_marker"
      } else {
        check_values(rules, plan, values)
      }
      if reason != "" {
        review.push({
          page: sheet.number,
          row: idx + 2,
          reason,
          original: values.copy(),
        })
      } else {
        let cells : Array[Cell?] = []
        for col in plan {
          if col < 0 {
            cells.push(None)
          } else {
            cells.push(Some({ text: values[col], column: col + 1, }))
          }
        }
        records.push({ page: sheet.number, row: idx + 2, cells, })
      }
    }
  }
  { records, review, }
}
