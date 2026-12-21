///| Apply patches in ascending original offsets. No partial result on failure.
pub fn apply_all(input : Bytes, edits : Array[Patch]) -> Bytes? {
  let mut end = 0
  for p in edits {
    if p.offset < end || p.offset > input.length() {
      return None
    }
    if p.before.length() > input.length() - p.offset {
      return None
    }
    end = p.offset + p.before.length()
  }
  let mut result = input
  for i = edits.length() - 1; i >= 0; i = i - 1 {
    match edits[i].apply(result) {
      Some(next) => result = next
      None => return None
    }
  }
  Some(result)
}

test "batch uses original offsets, rejects overlap" {
  let a : Patch = { offset: 0, before: b"x", after: b"long" }
  let b : Patch = { offset: 2, before: b"y", after: b"z" }
  assert_eq(apply_all(b"x,y", [a, b]), Some(b"long,z"))
  assert_eq(apply_all(b"x,y", [a, a]), None)
}
