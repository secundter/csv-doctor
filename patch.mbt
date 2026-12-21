///| Byte offsets preserve the surrounding encoding and line endings.
pub(all) struct Patch {
  offset : Int
  before : Bytes
  after : Bytes
}

///| Reject out-of-range edits and stale target bytes.
pub fn Patch::apply(self : Patch, input : Bytes) -> Bytes? {
  let start = self.offset
  if start < 0 || start > input.length() {
    return None
  }
  let old = self.before.length()
  if old > input.length() - start {
    return None
  }
  for i = 0; i < old; i = i + 1 {
    if input[start + i] != self.before[i] {
      return None
    }
  }
  let size = self.after.length()
  let result = Bytes::makei(input.length() - old + size, fn(i) {
    if i < start {
      input[i]
    } else if i - start < size {
      self.after[i - start]
    } else {
      input[i - size + old]
    }
  })
  Some(result)
}

///| Apply to the result of this patch.
pub fn Patch::inverse(self : Patch) -> Patch {
  { offset: self.offset, before: self.after, after: self.before }
}

test "replace separator, preserve CRLF, undo, reject stale edit" {
  let p : Patch = { offset: 1, before: b";", after: b"," }
  assert_eq(p.apply(b"a;b\r\n"), Some(b"a,b\r\n"))
  assert_eq(p.inverse().apply(b"a,b\r\n"), Some(b"a;b\r\n"))
  assert_eq(p.apply(b"a|b"), None)
}
