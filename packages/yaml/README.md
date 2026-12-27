# yaml

Parse YAML 1.2 documents into plain values.

```tandem
import { parse } from "yaml";

const doc = parse("name: catalog\npackages:\n  - ansi\n  - semver\n");
println(doc["name"]);              // catalog
println(doc["packages"][1]);       // semver
```

## API

- `parse(text)` — parse one YAML document into plain values: mappings become
  objects, sequences become arrays, and scalars become strings, numbers,
  booleans or `null`. An empty document (or one holding only comments) is
  `null`.

## What is covered

- Block mappings and block sequences, nested by indentation, including a
  sequence at its key's own indentation and compact items (`- key: value`,
  `- - item`).
- Flow sequences and mappings (`[a, b]`, `{a: 1}`), nested and spanning lines.
- Plain scalars, single-quoted scalars (`''` for a quote) and double-quoted
  scalars with YAML escapes (`\n`, `\t`, `\"`, `\\`, `\xXX`, `\uXXXX`,
  `\UXXXXXXXX`, and the rest of the YAML escape set).
- Literal (`|`) and folded (`>`) block scalars, with strip (`-`) and keep (`+`)
  chomping and an explicit indentation indicator.
- Comments: a `#` at the start of a line or after whitespace, outside quotes.
- The YAML 1.2 core schema for plain scalars: `null`/`Null`/`NULL`/`~` are
  `null`; `true`/`True`/`TRUE` and `false`/`False`/`FALSE` are booleans;
  decimal, `0x` hex and `0o` octal integers and decimal/exponent floats are
  numbers; `.inf`, `-.inf` and `.nan` are the special floats; everything else
  is a string (`yes`, `no`, `on` and `off` stay strings, as in YAML 1.2).
- Optional `---` at the start and `...` at the end of the document, and CRLF
  line endings.

## What is refused

Anchors and aliases (`&name`, `*name`), tags (`!tag`), multiple documents,
multi-line plain scalars, tabs used for indentation, duplicate mapping keys,
and malformed flow collections or escapes throw an `Error` whose message starts
with `yaml: line N:`.

## Tests

```
tandem check tests/yaml.tdm
tandem run tests/yaml.tdm
```
