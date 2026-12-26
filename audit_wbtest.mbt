///|
test "page audit keeps empty pages and separates blocked headers" {
  let pages : Array[Page] = [
    {
      number: 3,
      header: ["编号", "件数"],
      rows: [["01", "2"], ["02"], ["编号", "件数"]],
    },
    { number: 8, header: ["编号", "件数"], rows: [], },
    { number: 9, header: ["?", "件数"], rows: [["03", "2"]], },
  ]
  let stats = audit_pages(pages, align(demo_fields(), pages))
  assert_eq(stats["3"].accepted, 1)
  assert_eq(stats["3"].held, 2)
  assert_eq(stats["3"].reasons["wrong_width"], 1)
  assert_eq(stats["8"].accepted, 0)
  assert_eq(stats["8"].held, 0)
  assert_eq(stats["9"].headers, 1)
  assert_eq(stats["9"].held, 1)
  assert_eq(stats["9"].reasons["blocked_by_header"], 1)
}

///|
test "duplicate page buckets retain all rejected rows" {
  let p : Page = {
    number: 2,
    header: ["编号", "件数"],
    rows: [["03", "2"]],
  }
  let stats = audit_pages([p, p], align(demo_fields(), [p, p]))
  assert_eq(stats["2"].headers, 2)
  assert_eq(stats["2"].held, 2)
  assert_eq(stats["2"].reasons["duplicate_page"], 2)
}
