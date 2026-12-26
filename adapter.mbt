///|
/// JSON boundary. Only string cells are accepted, including numeric-looking IDs.
#derive(FromJson)
priv struct Request {
  fields : Array[Field]
  pages : Array[Page]
  markers : Array[Marker]?
  checks : Array[ValueCheck]?
  audit : Bool?
  duplicates : Bool?
}

///|
/// Return a JSON object with either records/review or a single error field.
#export_name("align_json")
pub fn align_json(input : String) -> String {
  let request : Request = @json.from_json(@json.parse(input)) catch {
    _ => return "{\"error\":\"invalid_input\"}"
  }
  let result = align(
    request.fields,
    request.pages,
    checks=request.checks.unwrap_or([]),
    markers=request.markers.unwrap_or([]),
  )
  let report = @json.to_json(result)
  if report is Object(fields) {
    if request.duplicates is Some(true) {
      fields["duplicates"] = @json.to_json(find_duplicates(result.records))
    }
    if request.audit is Some(true) {
      fields["audit"] = @json.to_json(audit_pages(request.pages, result))
    }
  }
  report.stringify()
}

///|
/// Don't let the default nested option encoding wrap present cells in arrays.
pub impl @json.ToJson for Record with fn to_json(self) {
  let cells : Array[Json] = []
  for slot in self.cells {
    match slot {
      Some(cell) => cells.push(@json.to_json(cell))
      None => cells.push(Json::null())
    }
  }
  Json::object({
    "page": @json.to_json(self.page),
    "row": @json.to_json(self.row),
    "cells": Json::array(cells),
  })
}
