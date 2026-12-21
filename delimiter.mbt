///| Only offer a delimiter change when parsing the proposed result
///| yields exactly the same field boundaries. Never guess escaping.
pub fn plan_delimiter(input : Bytes, old : Byte, target : Byte) -> Array[Patch]? {
  guard old < b'\x80' && target < b'\x80' else { return None }
  guard old != target else { return None }
  guard separators(input, old) is Some(points) else { return None }
  let marks : Map[Int, Bool] = Map([])
  let edits : Array[Patch] = []
  for pos in points {
    marks[pos] = true
    edits.push({
      offset: pos,
      before: Bytes::makei(1, fn(_) { old }),
      after: Bytes::makei(1, fn(_) { target }),
    })
  }
  let candidate = Bytes::makei(input.length(), fn(i) {
    if marks.contains(i) { target } else { input[i] }
  })
  guard separators(candidate, target) is Some(actual) else { return None }
  if actual != points { None } else { Some(edits) }
}

test "refuse unquoted collisions, allow quoted commas" {
  assert_eq(plan_delimiter(b"1;2,3", b';', b',') is None, true)
  let src = b"1;\"2,3\"\r\n"
  guard plan_delimiter(src, b';', b',') is Some(edits) else { fail("expected a safe plan") }
  assert_eq(apply_all(src, edits), Some(b"1,\"2,3\"\r\n"))
  assert_eq(apply_all(b"1,\"2,3\"\r\n", edits.map(fn(p) { p.inverse() })), Some(src))
}

test "never rewrite part of a multibyte character as a separator" {
  assert_eq(plan_delimiter(b"a;\xc3\xa9", b'\xc3', b',') is None, true)
  assert_eq(plan_delimiter(b"a;b", b';', b'\x80') is None, true)
  let src = b"a;\xc3\xa9"
  guard plan_delimiter(src, b';', b',') is Some(edits) else { fail("ASCII delimiter") }
  assert_eq(apply_all(src, edits), Some(b"a,\xc3\xa9"))
}
