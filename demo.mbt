///| End-to-end example. Run with: moon test -f demo.mbt
test "inspect, convert, verify, restore" {
  let original = b"id;note\r\n1;\"a,b\"\r\n2;\"x\ny\"\r\n"
  assert_eq(audit(original, b';'), Some([]))
  guard plan_delimiter(original, b';', b',') is Some(edits) else {
    fail("ambiguous input")
  }
  guard apply_all(original, edits) is Some(converted) else {
    fail("stale patch plan")
  }
  assert_eq(converted, b"id,note\r\n1,\"a,b\"\r\n2,\"x\ny\"\r\n")
  assert_eq(audit(converted, b','), Some([]))
  guard undo_plan(original, edits) is Some(reverse) else {
    fail("invalid reverse plan")
  }
  assert_eq(apply_all(converted, reverse), Some(original))
}

test "do not split unquoted amounts and do not silently remove duplicate rows" {
  let original = b"id;amount\n1;12,50\n1;12,50\n"
  assert_eq(audit(original, b';'), Some([DuplicateRow(3, 18, 2)]))
  assert_eq(plan_delimiter(original, b';', b',') is None, true)
}

test "round trip all 27 combinations of empty, unquoted and quoted cells" {
  let cells = [b"", b"A", b"\"x,y;z\""]
  for a in cells {
    for b in cells {
      for c in cells {
        let fields : Array[Patch] = [
          { offset: 0, before: b"", after: a },
          { offset: 1, before: b"", after: b },
          { offset: 2, before: b"", after: c },
        ]
        guard apply_all(b";;", fields) is Some(src) else { fail("fixture") }
        guard plan_delimiter(src, b';', b',') is Some(edits) else { fail("plan") }
        guard apply_all(src, edits) is Some(dst) else { fail("convert") }
        assert_eq(Some(dst), apply_all(b",,", fields))
        guard undo_plan(src, edits) is Some(reverse) else { fail("undo") }
        assert_eq(apply_all(dst, reverse), Some(src))
      }
    }
  }
}
