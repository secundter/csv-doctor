///| Logical rows and columns start at 1. Offsets start at byte zero.
#derive(Eq, Debug)
pub(all) enum Finding {
  WrongWidth(Int, Int, Int, Int) // row, offset, expected, actual
  EmptyField(Int, Int, Int) // row, column, offset
  DuplicateRow(Int, Int, Int) // row, offset, first row
}

///| None means invalid quoting or delimiter. Width is inferred from the
///| first logical record. Duplicate comparison ignores only line endings.
pub fn audit(input : Bytes, delimiter : Byte) -> Array[Finding]? {
  guard separators(input, delimiter) is Some(points) else { return None }
  let issues : Array[Finding] = []
  let seen : Map[Bytes, Int] = Map([])
  let mut expected = 0
  let mut row = 1
  let mut col = 1
  let mut record = 0
  let mut field = 0
  let mut point = 0
  let mut quoted = false
  let mut i = 0
  while i <= input.length() {
    let eof = i == input.length()
    if eof && record == i { break }
    if !eof && input[i] == b'"' { quoted = !quoted }
    let sep = point < points.length() && points[point] == i
    let eol = eof || (!quoted && (input[i] == b'\r' || input[i] == b'\n'))
    if sep || eol {
      if i == field || (i - field == 2 && input[field] == b'"' && input[field + 1] == b'"') {
        issues.push(EmptyField(row, col, field))
      }
      if sep {
        point = point + 1
        col = col + 1
      } else {
        if row == 1 { expected = col }
        if col != expected { issues.push(WrongWidth(row, record, expected, col)) }
        let raw = Bytes::makei(i - record, fn(j) { input[record + j] })
        match seen.get(raw) {
          Some(first) => issues.push(DuplicateRow(row, record, first))
          None => seen[raw] = row
        }
        if !eof && input[i] == b'\r' && i + 1 < input.length() && input[i + 1] == b'\n' {
          i = i + 1
        }
        row = row + 1
        col = 1
        record = i + 1
      }
      field = i + 1
    }
    i = i + 1
  }
  Some(issues)
}

test "logical rows include quoted newlines; CRLF is one boundary" {
  let data = b"a,b\r\n1,\"x\ny\"\n2,\r\n2,\n3"
  assert_eq(audit(data, b','), Some([
    EmptyField(3, 2, 15),
    EmptyField(4, 2, 19),
    DuplicateRow(4, 17, 3),
    WrongWidth(5, 20, 2, 1),
  ]))
}

test "empty file, quoted empty, bad quote, extra column" {
  assert_eq(audit(b"", b','), Some([]))
  assert_eq(audit(b"\"\"", b','), Some([EmptyField(1, 1, 0)]))
  assert_eq(audit(b"a\nb,c\n", b','), Some([WrongWidth(2, 2, 1, 2)]))
  assert_eq(audit(b"a,\"b", b','), None)
}
