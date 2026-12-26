///|
test "strict calendar days include the century leap rule" {
  for good in ["2000-02-29", "2024-02-29", "2023-12-31", "0001-01-01"] {
    assert_true(iso_day(good))
  }
  for
    bad in [
      "1900-02-29", "2023-02-29", "0000-01-01", "2024-00-01", "2024-11-31", "24-11-20",
      "2025-10-00", "2025-01-0a",
    ] {
    assert_false(iso_day(bad))
  }
}

///|
test "decimals are validated as text without binary rounding" {
  for good in ["0", "-0.25", "+1", "0002.10", "12345678901234567890.123456789"] {
    assert_true(decimal_text(good))
  }
  for
    bad in [
      "", "NaN", "1,000", "2e3", "+", "-.", ".5", "5.", "1.0.0", "1-2", " 2",
    ] {
    assert_false(decimal_text(bad))
  }
}

///|
test "validate mapped fields after separating totals and malformed rows" {
  let p : Page = {
    number: 1,
    header: ["件数", "货号"],
    rows: [
      ["0", "001"],
      ["x", "合计"],
      ["2", "", ""],
      ["3", " "],
      ["x", "012"],
      ["", "021"],
    ],
  }
  let r = align(
    demo_fields(),
    [p],
    markers=[{ field: "编号", value: "合计", }],
    checks=[
      { field: "编号", kind: "nonblank", },
      { field: "数量", kind: "decimal", },
    ],
  )
  assert_eq(r.records.length(), 2)
  assert_eq(r.review[0].reason, "review_marker")
  assert_eq(r.review[1].reason, "wrong_width")
  assert_eq(r.review[2].reason, "empty_value")
  assert_eq(r.review[3].reason, "invalid_decimal")
  let unknown = align(demo_fields(), [p], checks=[
    { field: "数量", kind: "unsupported", },
  ])
  assert_eq(unknown.review[0].reason, "invalid_schema")
}
