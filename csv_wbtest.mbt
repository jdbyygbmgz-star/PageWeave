///|
test "quoted fields survive round-trip, including Unicode and blank records" {
  let rows = [
    ["0012", "\"a,b\"", "🌱", ""],
    [""],
    ["\u{FEFF}", "x\r\ny", "a\tb", "\""],
  ]
  match read_csv(write_csv(rows)) {
    Ok(parsed) => assert_true(parsed == rows)
    _ => fail("round-trip rejected")
  }
  assert_eq(write_csv([]), "")
  assert_eq(write_csv([[""]]), "\"\"")
}

///|
test "BOM, trailing delimiter, mixed line endings and no extra final row" {
  match read_csv("\u{FEFF}id,name\r\n1,中文\n2,\r3,\"\"\"hi\"\"\"\r\n") {
    Ok(rows) =>
      assert_true(
        rows == [["id", "name"], ["1", "中文"], ["2", ""], ["3", "\"hi\""]],
      )
    _ => fail("valid CSV rejected")
  }
  assert_true(read_csv("") is Ok([]))
}

///|
test "invalid quoting reports logical coordinates after multiline fields" {
  for text in ["a,b\n\"a\nb\",c\"", "a,b\n\"a\nb\",\"c\"d", "a,b\n\"a\nb\",\"c"] {
    match read_csv(text) {
      Err(problem) => {
        assert_eq(problem.row, 2)
        assert_eq(problem.column, 2)
      }
      _ => fail("malformed CSV accepted")
    }
  }
}
