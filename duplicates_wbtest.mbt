///|
test "reordered copies refer to the first input without dropping related items" {
  let result = align(demo_fields(), [
    {
      number: 7,
      header: ["编号", "数量"],
      rows: [["001", "3"], ["001", "4"]],
    },
    {
      number: 3,
      header: ["件数", "货号"],
      rows: [["3", "001"], ["3", "001"], ["3", "1"]],
    },
  ])
  let copies = find_duplicates(result.records)
  assert_eq(result.records.length(), 5)
  assert_eq(copies.length(), 2)
  assert_eq(copies[0].page, 3)
  assert_eq(copies[1].row, 3)
  assert_eq(copies[1].first_page, 7)
  assert_eq(copies[1].first_row, 2)
}

///|
test "keys preserve blank vs absent columns and embedded delimiters" {
  let result = align(demo_fields(), [
    {
      number: 1,
      header: ["编号", "数量"],
      rows: [["a|b", "c"], ["a", "b|c"], ["x", "0"]],
    },
    {
      number: 2,
      header: ["编号", "数量", "备注"],
      rows: [["x", "0", ""]],
    },
  ])
  assert_true(find_duplicates(result.records).is_empty())
  assert_true(find_duplicates([]).is_empty())
}
