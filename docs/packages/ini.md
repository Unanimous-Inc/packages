# ini

Parse and write INI configuration files.

```tandem
import { parse, get, stringify } from "ini";

const config = parse(`
name = app

[server]
host = localhost
port = 8080
`);

println(get(config, "", "name"));       // app
println(get(config, "server", "host")); // localhost
println(stringify(config));
```

## API

- `parse(text)` — an `Ini`: `{ globals, sections }`. `globals` holds keys before
  the first `[section]`; `sections` maps each section name to its keys.
- `stringify(doc)` — the document as INI text: globals first, then each section
  separated by a blank line, multiline values written as indented continuation
  lines.
- `get(doc, section, key)` — the value; pass `""` as the section for a global
  key. Throws when the section or key is missing.
- `has(doc, section, key)` — whether the key is present.
- `section(doc, name)` — the section's keys as an object; throws when the
  section is missing.
- Errors throw an `Error` whose message starts with `ini:` (parse errors name
  the line).

## Syntax

- `[section]` headers; the name is trimmed and dots are part of the name.
- `key = value` and `key: value`; the first `=` or `:` splits the line, the key
  and value are trimmed, and an empty value is `""`.
- `#` and `;` start a comment when they are the first non-space character of a
  line, indented or not; inline comments are not stripped.
- A line indented with a space or tab after a key continues its value, joined
  with `\n`; a blank line inside a value is kept when a continuation follows.
- Values keep quotes, comment characters and brackets as written, except that
  a continuation line starting with `#` or `;` reads back as a comment (the
  format has no escape for it, as in Python's configparser).
- A UTF-8 BOM and CRLF or CR line endings are accepted.
- Duplicate keys, duplicate sections, an empty section name, an unterminated
  header, an empty key and a line with no delimiter throw.

## Differences from Python's configparser

- Keys before the first section are collected in `globals` instead of being
  refused.
- Key case is preserved (configparser lowercases option names by default).
- Section names are trimmed (`[ spaced ]` is `spaced`).
- `[DEFAULT]` is an ordinary section; defaults are not inherited by other
  sections.
- A blank line inside a value is kept only when a continuation line follows it.

## Tests

```
tandem check tests/ini.tdm
tandem run tests/ini.tdm
```
