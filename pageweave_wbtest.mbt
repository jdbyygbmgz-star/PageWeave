///|
fn demo_fields() -> Array[Field] {
  [
    { name: "编号", aliases: ["货号"], required: true, },
    { name: "数量", aliases: ["件数"], required: true, },
    { name: "备注", aliases: [], required: false, },
  ]
}

///|
test "reordered columns, explicit aliases, leading zeros and provenance" {
  let r = align(demo_fields(), [
    { number: 2, header: ["件数", "货号"], rows: [["3", "0012"]], },
  ])
  assert_true(r.review.is_empty())
  assert_true(r.records.length() == 1)
  let entry = r.records[0]
  assert_true(entry.page == 2 && entry.row == 2)
  match entry.cells[0] {
    Some(c) => assert_true(c.text == "0012" && c.column == 2)
    None => fail("ID was dropped")
  }
  assert_true(entry.cells[2] is None)
}

///|
test "blank cell is distinct from absent column" {
  let r = align(demo_fields(), [
    {
      number: 1,
      header: ["编号", "数量", "备注"],
      rows: [["0012", "3", ""]],
    },
  ])
  match r.records[0].cells[2] {
    Some(c) => assert_true(c.text == "" && c.column == 3)
    None => fail("blank value was collapsed")
  }
}

///|
test "same target twice blocks a page and preserves the input" {
  let r = align(demo_fields(), [
    {
      number: 3,
      header: ["编号", "货号", "数量"],
      rows: [["A", "B", "4"]],
    },
  ])
  assert_true(r.records.is_empty())
  assert_true(r.review.length() == 2)
  assert_true(r.review[0].reason == "duplicate_field")
  assert_true(r.review[1].original == ["A", "B", "4"])
}

///|
test "bad row width and repeated header do not shift later coordinates" {
  let r = align(demo_fields(), [
    {
      number: 4,
      header: ["编号", "数量"],
      rows: [["X"], ["编号", "数量"], ["Y", "0"]],
    },
  ])
  assert_true(r.review.length() == 2)
  assert_true(r.review[0].reason == "wrong_width")
  assert_true(r.review[1].reason == "possible_header")
  assert_true(r.records[0].row == 4)
}

///|
test "unknown, ambiguous and missing headers are kept for review" {
  let fields = demo_fields()
  fields.push({ name: "箱号", aliases: ["货号"], required: false, })
  let r = align(fields, [
    { number: 5, header: ["编号", "???", "数量"], rows: [], },
    { number: 6, header: ["货号", "数量"], rows: [], },
    { number: 7, header: ["数量"], rows: [], },
  ])
  assert_true(r.review.length() == 3)
  assert_true(r.review[0].reason == "unknown_label")
  assert_true(r.review[1].reason == "ambiguous_label")
  assert_true(r.review[2].reason == "missing_required")
}

///|
test "two pages with one number cannot share a source address" {
  let p : Page = {
    number: 1,
    header: ["编号", "数量"],
    rows: [["012", "3"]],
  }
  let r = align(demo_fields(), [p, p])
  assert_true(r.records.is_empty())
  assert_true(r.review.length() == 4)
  assert_true(r.review[0].reason == "duplicate_page")
  assert_true(r.review[2].reason == "duplicate_page")
}

///|
test "review is a snapshot even if the input is later edited" {
  let p : Page = { number: 1, header: ["编号", ""], rows: [["002", "7"]], }
  let r = align(demo_fields(), [p])
  p.header[1] = "数量"
  p.rows[0][0] = "003"
  assert_true(r.review[0].original[1] == "")
  assert_true(r.review[1].original[0] == "002")
}

///|
test "empty, invalid and absent sources" {
  let empty = align(demo_fields(), [])
  assert_true(empty.records.is_empty() && empty.review.is_empty())
  let r = align(demo_fields(), [
    { number: 0, header: ["编号", "数量"], rows: [], },
    { number: 1, header: [], rows: [], },
  ])
  assert_true(r.review[0].reason == "invalid_page")
  assert_true(r.review[1].reason == "missing_header")
}

///|
test "duplicate canonical fields do not coalesce" {
  let f : Field = { name: "金额", aliases: [], required: false, }
  let p : Page = { number: 1, header: ["金额"], rows: [["5.00"]], }
  let r = align([f, f], [p])
  assert_true(r.records.is_empty())
  assert_true(r.review[0].reason == "invalid_schema")
}

///|
test "JSON adapter rejects numbers in an identifier column" {
  let source =
    #|{"fields":[{"name":"id","aliases":[],"required":true}],"pages":[{"number":1,"header":["id"],"rows":[[42]]}]}
  assert_true(align_json(source) == "{\"error\":\"invalid_input\"}")
}

///|
test "only an approved column triggers a subtotal marker after a reorder" {
  let p : Page = {
    number: 12,
    header: ["件数", "备注", "货号"],
    rows: [["2", "合计", "001"], ["2", "", "合计"], ["1", "", "合计价"]],
  }
  let r = align(demo_fields(), [p], markers=[
    { field: "编号", value: "合计", },
  ])
  assert_true(r.records.length() == 2)
  assert_true(r.review.length() == 1)
  assert_true(r.review[0].reason == "review_marker")
  assert_true(r.review[0].row == 3)
}

///|
test "an invalid marker target cannot silently disable the check" {
  let p : Page = {
    number: 1,
    header: ["编号", "数量"],
    rows: [["合计", "0"]],
  }
  let r = align(demo_fields(), [p], markers=[
    { field: "missing", value: "合计", },
  ])
  assert_true(r.review[0].reason == "invalid_schema")
  assert_true(r.records.is_empty())
}
