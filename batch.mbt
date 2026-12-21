///| Validate all edits first. Offsets are in the original byte stream.
///| Adjacent edits and same-offset insertions retain caller order.
pub fn apply_all(input : Bytes, edits : Array[Patch]) -> Bytes? {
  let mut end = 0
  let mut size = input.length()
  for p in edits {
    if p.offset < end || p.offset > input.length() {
      return None
    }
    if p.before.length() > input.length() - p.offset {
      return None
    }
    for j = 0; j < p.before.length(); j = j + 1 {
      if input[p.offset + j] != p.before[j] { return None }
    }
    end = p.offset + p.before.length()
    size = size - p.before.length()
    if p.after.length() > 2147483647 - size { return None }
    size = size + p.after.length()
  }
  if edits.length() == 0 { return Some(input) }
  let mut src = 0
  let mut dst = 0
  let mut k = 0
  let output = Bytes::makei(size, fn(i) {
    while k < edits.length() {
      let p = edits[k]
      let boundary = dst + (p.offset - src)
      if i < boundary { break }
      if i - boundary < p.after.length() {
        return p.after[i - boundary]
      }
      src = p.offset + p.before.length()
      dst = boundary + p.after.length()
      k = k + 1
    }
    input[src + (i - dst)]
  })
  Some(output)
}

///| Generate reverse edits in the coordinate system of the new file.
///| Use the same input and edits as apply_all.
pub fn undo_plan(input : Bytes, edits : Array[Patch]) -> Array[Patch]? {
  guard apply_all(input, edits) is Some(_) else { return None }
  let mut shift = 0
  let reverse = []
  for p in edits {
    reverse.push(Patch::{
      offset: p.offset + shift,
      before: p.after,
      after: p.before,
    })
    shift = shift + (p.after.length() - p.before.length())
  }
  Some(reverse)
}

test "batch uses original offsets, rejects overlap" {
  let a : Patch = { offset: 0, before: b"x", after: b"long" }
  let b : Patch = { offset: 2, before: b"y", after: b"z" }
  assert_eq(apply_all(b"x,y", [a, b]), Some(b"long,z"))
  assert_eq(apply_all(b"x,y", [a, a]), None)
}

test "undo insertions, deletion, replacement and appended bytes" {
  let edits : Array[Patch] = [
    { offset: 0, before: b"", after: b"!" },
    { offset: 0, before: b"a", after: b"" },
    { offset: 1, before: b"b", after: b"xyz" },
    { offset: 3, before: b"", after: b"." },
  ]
  let src = b"abc"
  guard undo_plan(src, edits) is Some(reverse) else { fail("invalid plan") }
  assert_eq(apply_all(src, edits), Some(b"!xyzc."))
  assert_eq(apply_all(b"!xyzc.", reverse), Some(src))
  assert_eq(apply_all(b"aqc", edits), None)
}

test "reject invalid offsets and preserve input for an empty plan" {
  assert_eq(apply_all(b"", []), Some(b""))
  assert_eq(apply_all(b"x", [{ offset: -1, before: b"", after: b"?" }]), None)
  assert_eq(apply_all(b"x", [{ offset: 1, before: b"x", after: b"?" }]), None)
}
