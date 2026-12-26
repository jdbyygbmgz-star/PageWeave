///|
/// Counts for one source number. Header errors never count as data rows.
#derive(ToJson)
pub(all) struct PageAudit {
  accepted : Int32
  held : Int32
  headers : Int32
  reasons : Map[String, Int32]
}

///|
/// Aggregate by source number, including empty pages. Repeated numbers share
/// a bucket because such pages are blocked and have no unique address.
pub fn audit_pages(
  pages : Array[Page],
  result : ResultSet,
) -> Map[String, PageAudit] {
  let counts : Map[String, PageAudit] = Map([])
  for p in pages {
    counts[p.number.to_string()] = {
      accepted: 0,
      held: 0,
      headers: 0,
      reasons: Map([]),
    }
  }
  for r in result.records {
    let k = r.page.to_string()
    if counts.get(k) is Some(c) {
      counts[k] = { ..c, accepted: c.accepted + 1, }
    }
  }
  for r in result.review {
    let k = r.page.to_string()
    if counts.get(k) is Some(c) {
      c.reasons[r.reason] = c.reasons.get(r.reason).unwrap_or(0) + 1
      counts[k] = if r.row == 1 {
        { ..c, headers: c.headers + 1, }
      } else {
        { ..c, held: c.held + 1, }
      }
    }
  }
  counts
}
