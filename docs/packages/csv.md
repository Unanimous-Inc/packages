# csv

Parse and write RFC 4180 CSV text.

```tandem
import { parse, stringify } from "csv";

const rows = parse("name,note\nada,\"likes, commas\"\n");
println(rows[1][1]);              // likes, commas
println(stringify([["a", "b"], ["c", "d"]]));
```

Read a large document one record at a time with a reader; `nextRow` returns
`null` when the input is exhausted and `nextObject` maps the header row onto
each record.

```tandem
import { reader, nextRow, objectReader, nextObject } from "csv";

const stream = reader("name,note\nada,\"likes, commas\"\n");
let row = nextRow(stream);
while (row !== null) {
  println(row.join("|"));
  row = nextRow(stream);
}

const objects = objectReader("name,age\nada,36\ngrace\n");
const ada = nextObject(objects);
if (ada !== null) {
  println(ada["name"]);           // ada
  println(ada["age"]);            // 36
}
const grace = nextObject(objects);
if (grace !== null) {
  println(grace["age"]);          // "" for a short row
}
```

## API

- `parse(text)` — parse comma-separated CSV text into rows of strings.
- `parseWith(text, delimiter)` — the same with a one-character delimiter.
- `stringify(rows)` — write rows as comma-separated CSV text.
- `stringifyWith(rows, delimiter)` — the same with a one-character delimiter.
- `parseObjects(text)` — parse CSV with a header row into objects keyed by
  column name.
- `parseObjectsWith(text, delimiter)` — the same with a one-character
  delimiter.
- `stringifyObjects(rows, columns)` — write objects as CSV with a header row of
  `columns`.
- `stringifyObjectsWith(rows, columns, delimiter)` — the same with a
  one-character delimiter.
- `reader(text)` — start a streaming row reader over comma-separated CSV text.
- `readerWith(text, delimiter)` — the same with a one-character delimiter.
- `nextRow(reader)` — return the next row as `string[]`, or `null` when the
  input is exhausted.
- `eachRow(text, visit)` — call `visit` with each row.
- `eachRowWith(text, delimiter, visit)` — the same with a one-character
  delimiter.
- `objectReader(text)` — start a streaming reader that maps a header row onto
  each record as an object.
- `objectReaderWith(text, delimiter)` — the same with a one-character
  delimiter.
- `nextObject(reader)` — return the next row as a `Record<string, string>`,
  or `null` when the input is exhausted.
- `eachObject(text, visit)` — call `visit` with each header-mapped object.
- `eachObjectWith(text, delimiter, visit)` — the same with a one-character
  delimiter.

## Rules

- Fields are separated by the delimiter (`,` by default); records end with
  CRLF, LF or CR.
- A field may be quoted with `"`; inside a quoted field `""` is a literal
  quote and the delimiter and line breaks are kept as written.
- A trailing line ending does not add an empty row; a blank line in the middle
  is a row with one empty field. A leading UTF-8 byte-order mark is skipped.
- `stringify` writes CRLF after every row and quotes a field only when it
  holds the delimiter, a quote or a line break.
- `parseObjects` fills missing columns with `""` and throws on a row with more
  fields than the header, a duplicate column or an empty header.
- A reader parses lazily: `nextRow` and `nextObject` decode one record per call,
  return `null` at the end and keep returning `null` after that. A malformed
  record throws on the call that reaches it, naming the line; `objectReader`
  validates the header as soon as it is created.
- `nextObject` numbers its rows from 2 (the header is row 1) when it reports a
  row with too many fields, and matches `parseObjects` on short rows.
- `eachRow`, `eachRowWith`, `eachObject` and `eachObjectWith` stop at the end
  of the input and do not call `visit` for an empty document.
- Malformed input throws an `Error` whose message starts with `csv:`; parse
  errors name the line.

## Tests

```
tandem check tests/csv.tdm
tandem run tests/csv.tdm
```
