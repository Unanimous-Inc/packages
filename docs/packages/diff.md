# diff

Unified diffs and patches for text.

```tandem
import { diff, patch } from "diff";

const before = "a\nb\nc\n";
const after = "a\nx\nc\n";
const d = diff(before, after);
println(d);
// --- a
// +++ b
// @@ -1,3 +1,3 @@
//  a
// -b
// +x
//  c
println(patch(before, d) === after);   // true
```

## API

- `diff(a, b)` — a unified diff from `a` to `b` with three lines of context
  and the labels `a` and `b`; `""` when the texts are equal.
- `diffWith(a, b, fromLabel, toLabel, context)` — the same with explicit
  labels and a context count (a whole number of lines, `0` or more).
- `patch(text, diffText)` — apply a unified diff to the text it was made from
  and return the result; throws when the text does not match the diff.

## Rules

- Lines are split on `\n`. A text that does not end with a newline has its
  last line marked `\ No newline at end of file`, and a last line without a
  newline is not equal to the same line with one, so `diff` matches
  `diff -u` for the same inputs.
- Hunk headers are `@@ -start,count +start,count @@`; a count of one is
  written as the bare start, and a count of zero uses the line before the
  change, as `diff -u` writes it.
- Changes within `2 * context` unchanged lines of each other share a hunk.
- `patch` accepts the `---`/`+++` header lines or a bare hunk, checks every
  context and removed line against the text, and refuses a diff for more than
  one file, a malformed hunk header or range, an unknown line in a hunk, a
  hunk that starts past the end of the text, and a hunk that overlaps the
  previous one.
- Errors throw an `Error` whose message starts with `diff:`.

## Tests

```
tandem check tests/diff.tdm
tandem run tests/diff.tdm
```
