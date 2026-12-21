# CSV Doctor

A small MoonBit library for offline CSV repair. Work on bytes, review a patch plan, then apply it to a copy. No file I/O or network access. Development in progress, not yet published on Mooncakes.

## Run locally

Install the [MoonBit toolchain](https://www.moonbitlang.com/download/), clone this repository and run from its root:

```sh
moon check
moon build
moon test
```

## Example

The test in `delimiter.mbt` exercises a semicolon-delimited record containing a quoted decimal comma. To try a different input, change the fixture in a local copy and run `moon test`.

```moonbit
let src = b"1;\"2,3\"\r\n"
match plan_delimiter(src, b';', b',') {
  None => println("Manual review required")
  Some(edits) => println(apply_all(src, edits))
}
```

Only byte 1 changes. The result is `1,"2,3"` with the original CRLF. By contrast, `1;2,3` is refused because changing the separator would introduce a third field.

## API and limits

- `separators` locates structural separators, including across quoted newlines and doubled quotes. Unclosed quotes and trailing characters after closing quotes fail closed.
- `plan_delimiter` checks the new boundaries against the original ones. Use single-byte ASCII delimiters on ASCII-compatible input. It does not infer the dialect or verify row widths.
- `apply_all` expects ascending, non-overlapping byte offsets in the original input. A mismatch at any target returns None. Untouched bytes are not authenticated. Keep the original and never apply a plan to a different file.
- `Patch::inverse` undoes one edit on its result. For equal-width delimiter changes, inverse patches retain their offsets. Variable-width batches require offset adjustment.

AI assistance was used for implementation, tests and documentation. See the repository history for changes.
