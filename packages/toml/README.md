# toml

Parse TOML documents into plain objects.

```tandem
import { parse } from "toml";

const config = parse(`
[server]
host = "localhost"
port = 8080

[[routes]]
path = "/health"
method = "GET"
`);

println(config["server"]["host"], config["server"]["port"]);
println(config["routes"][0]["path"]);
```

## API

- `parse(text: string): Record<string, any>` — parse a TOML document. Tables
  become nested objects, `[[name]]` arrays of tables become arrays of objects,
  and values become strings, numbers or booleans. Date and time literals are
  returned as their literal text. Malformed input throws an `Error` whose
  message starts with `toml: line N:`.

## Supported TOML

- keys: bare, quoted (`"..."`, `'...'`) and dotted (`a.b.c`)
- strings: basic with escapes (`\b`, `\t`, `\n`, `\f`, `\r`, `\"`, `\\`,
  `\uXXXX`, `\UXXXXXXXX`), literal, multiline basic (first newline trimmed,
  line-ending backslash), multiline literal
- integers: decimal with underscores, `+`/`-`, `0x`, `0o`, `0b`
- floats: fraction, exponent, underscores, `inf`, `-inf`, `nan`
- booleans: `true`, `false`
- arrays: inline and multiline, trailing comma, nested, mixed types
- inline tables: `{ a = 1, b = "x" }`, nested
- tables: `[a]`, `[a.b]`, arrays of tables `[[a]]`, nested `[[a.b]]`
- comments: `#` to end of line
- date and time literals: returned as their literal text

## Tests

```
tandem check tests/toml.tdm
tandem run tests/toml.tdm
```
