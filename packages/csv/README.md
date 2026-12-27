# csv

Parse and write RFC 4180 CSV text.

```tandem
import { parse, stringify } from "csv";

const rows = parse("name,note\nada,\"likes, commas\"\n");
println(rows[1][1]);              // likes, commas
println(stringify([["a", "b"], ["c", "d"]]));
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
