///| Returns offsets of field separators outside quotes, or None for
///| malformed input. A quote is legal only at the beginning of a field.
pub fn separators(input : Bytes, delimiter : Byte) -> Array[Int]? {
  if delimiter == b'"' || delimiter == b'\n' || delimiter == b'\r' {
    return None
  }
  let offsets = []
  let mut quoted = false
  let mut start = true
  let mut closed = false
  let mut i = 0
  while i < input.length() {
    let ch = input[i]
    if quoted {
      if ch == b'"' {
        if i + 1 < input.length() && input[i + 1] == b'"' {
          i = i + 1
        } else {
          quoted = false
          closed = true
        }
      }
    } else if ch == delimiter || ch == b'\r' || ch == b'\n' {
      if ch == delimiter {
        offsets.push(i)
      }
      start = true
      closed = false
    } else if closed {
      return None
    } else if ch == b'"' {
      if !start {
        return None
      }
      quoted = true
      start = false
    } else {
      start = false
    }
    i = i + 1
  }
  if quoted { None } else { Some(offsets) }
}

test "ignore delimiters and newlines inside escaped quoted fields" {
  let data = b"a;\"b;\"\"c\nx\";d"
  assert_eq(separators(data, b';'), Some([1, 11]))
  assert_eq(separators(b"\"abc", b';'), None)
  assert_eq(separators(b"\"abc\"z", b';'), None)
}
