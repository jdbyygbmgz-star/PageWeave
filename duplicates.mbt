///|
/// An advisory match. Neither the first record nor its copy is removed.
#derive(ToJson)
pub(all) struct DuplicateMatch {
  page : Int32
  row : Int32
  first_page : Int32
  first_row : Int32
}

///|
/// Encode field boundaries, absent columns and present blanks separately.
/// The key ignores provenance so reordered input columns can still match.
fn value_key(record : Record) -> String {
  let key = StringBuilder()
  for slot in record.cells {
    match slot {
      None => key.write_char('-')
      Some(cell) => {
        key.write_string(cell.text.length().to_string())
        key.write_char(':')
        key.write_string(cell.text)
      }
    }
  }
  key.to_string()
}

///|
/// Find later copies of complete aligned rows, never by a partial business key.
pub fn find_duplicates(records : Array[Record]) -> Array[DuplicateMatch] {
  let seen : Map[String, Record] = Map([])
  let duplicates : Array[DuplicateMatch] = []
  for r in records {
    let key = value_key(r)
    match seen.get(key) {
      Some(first) =>
        duplicates.push({
          page: r.page,
          row: r.row,
          first_page: first.page,
          first_row: first.row,
        })
      None => seen[key] = r
    }
  }
  duplicates
}
