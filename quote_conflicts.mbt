///| Opt-in conversion for unquoted decimal commas and similar conflicts.

///|
/// Preserve existing quoting and record endings. Apply to the same input.
pub fn plan_quoted_delimiter(
  input : Bytes,
  old : Byte,
  target : Byte,
) -> Array[Patch]? {
  guard old != target && old < b'\x80' && target < b'\x80' else { return None }
  guard separators(input, old) is Some(points) else { return None }
  let edits : Array[Patch] = []
  let expected : Array[Int32] = []
  let mut start = 0
  let mut quoted = false
  let mut conflict = false
  let mut i = 0
  let mut shift = 0
  while i <= input.length() {
    let end = i == input.length()
    if !end && input[i] == b'"' {
      quoted = !quoted
    }
    let sep = expected.length() < points.length() &&
      points[expected.length()] == i
    if end || sep || (!quoted && (input[i] == b'\r' || input[i] == b'\n')) {
      if conflict {
        let raw = Bytes::makei(i - start, fn(j) { input[start + j] })
        let wrapped = Bytes::makei(raw.length() + 2, fn(j) {
          if j == 0 || j == raw.length() + 1 {
            b'"'
          } else {
            raw[j - 1]
          }
        })
        edits.push({ offset: start, before: raw, after: wrapped, })
        shift = shift + 2
        conflict = false
      }
      if sep {
        expected.push(i + shift)
        edits.push({
          offset: i,
          before: Bytes::makei(1, fn(_) { old }),
          after: Bytes::makei(1, fn(_) { target }),
        })
      }
      start = i + 1
    } else if !quoted && input[i] == target {
      conflict = true
    }
    i = i + 1
  }
  guard apply_all(input, edits) is Some(result) else { return None }
  guard separators(result, target) is Some(actual) else { return None }
  if actual == expected {
    Some(edits)
  } else {
    None
  }
}

///|
test "quote only conflicts and undo mixed endings" {
  let src = b"id;amount;note\r\n1;12,50;\"x,\"\"y\nz\"\n,;;a,b"
  guard plan_quoted_delimiter(src, b';', b',') is Some(plan) else {
    fail("plan")
  }
  guard apply_all(src, plan) is Some(out) else { fail("apply") }
  assert_eq(
    out, b"id,amount,note\r\n1,\"12,50\",\"x,\"\"y\nz\"\n\",\",,\"a,b\"",
  )
  guard undo_plan(src, plan) is Some(back) else { fail("undo") }
  assert_eq(apply_all(out, back), Some(src))
}

///|
test "reject invalid data and delimiters" {
  assert_eq(plan_quoted_delimiter(b"\"open", b';', b',') is None, true)
  for bad in [b';', b'"', b'\n', b'\r', b'\xff'] {
    assert_eq(plan_quoted_delimiter(b"a;b", b';', bad) is None, true)
  }
}

///|
test "10000 orders with decimal commas restore exactly" {
  let row = b"1;12,50\r\n"
  let converted = b"1,\"12,50\"\r\n"
  let src = Bytes::makei(10000 * row.length(), fn(i) { row[i % row.length()] })
  guard plan_quoted_delimiter(src, b';', b',') is Some(plan) else {
    fail("plan")
  }
  assert_eq(plan.length(), 20000)
  guard apply_all(src, plan) is Some(out) else { fail("apply") }
  assert_eq(
    out,
    Bytes::makei(10000 * converted.length(), fn(i) {
      converted[i % converted.length()]
    }),
  )
  guard undo_plan(src, plan) is Some(back) else { fail("undo") }
  assert_eq(apply_all(out, back), Some(src))
}
