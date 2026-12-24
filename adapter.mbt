///|
/// JSON boundary. Only string cells are accepted, including numeric-looking IDs.
#derive(FromJson)
priv struct Request {
  fields : Array[Field]
  pages : Array[Page]
  markers : Array[Marker]?
}

///|
/// Return a JSON object with either records/review or a single error field.
#export_name("align_json")
pub fn align_json(input : String) -> String {
  let request : Request = @json.from_json(@json.parse(input)) catch {
    _ => return "{\"error\":\"invalid_input\"}"
  }
  @json.to_json(
    align(request.fields, request.pages, markers=request.markers.unwrap_or([])),
  ).stringify()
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
