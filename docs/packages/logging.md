# logging

Leveled, structured logging with one pluggable sink per logger.

```tandem
import { logger, child, field, textSink, LEVEL_INFO, debug, info, error } from "logging";

const lines: string[] = [];
const app = child(logger(textSink(lines), LEVEL_INFO), [field("service", "api")]);

debug(app, "cache lookup", [field("key", "cart:42")]);   // dropped at info
info(app, "order placed", [field("order", "A-42")]);
error(app, "payment declined", [field("reason", "insufficient funds")]);

println(lines[0]);
// 2026-12-28T00:00:00.000Z info order placed service=api order=A-42
```

## API

- `LEVEL_DEBUG` (0), `LEVEL_INFO` (1), `LEVEL_WARN` (2), `LEVEL_ERROR` (3) —
  numeric levels in ascending severity.
- `levelName(level)` — `"debug"`, `"info"`, `"warn"` or `"error"`; throws on
  anything else.
- `levelOf(name)` — the number for a level name, case-insensitively; throws on
  an unknown name.
- `field(key, value)` — one structured field. A key cannot be empty or contain
  spaces, `=`, quotes or a newline; a value is any string.
- `logger(sink, minLevel)` — a logger whose clock is `Date.now()`.
- `loggerAt(sink, minLevel, clock)` — a logger with an injected `() => number`
  clock, for deterministic tests.
- `setLevel(log, minLevel)` — move the minimum level of one logger.
- `child(log, fields)` — a logger sharing the sink and clock with extra context
  fields; a call field with the same key replaces the context value.
- `debug`, `info`, `warn`, `error` — `(log, message, fields) => boolean`. Each
  builds the entry, drops it below `log.level`, and otherwise hands it to the
  sink, returning whether it was emitted.
- `emit(log, level, message, fields)` — the same with an explicit numeric level.
- `textFormat(entry)` — `ISO-time level message key=value key2="two words"`;
  values with spaces or `=` are quoted and escapes are backslash-escaped.
- `jsonFormat(entry)` — one JSON object with `level`, `time`, `message` and a
  `fields` object.
- `textSink(lines)`, `jsonSink(lines)` — sinks that push a formatted line per
  entry into the given array.
- `nullSink()` — a sink that drops every entry.
- **Pluggable sink** — any object `{ name: string, emit: (entry: LogEntry) => void }`
  is accepted by `logger`/`loggerAt`; `LogEntry` carries `level`, `levelName`,
  `message`, `timeMs` and `fields`.

## Notes

- A logger filters by level only; the sink decides what to do with an entry.
  A sink can be a file writer, a terminal printer, a ring buffer or a network
  client built by the caller.
- `child` and `logger` take copies of the context field list, so later changes
  to one logger never reach another. A child starts at the parent's current
  minimum level.
- Malformed levels, field keys or a bad minimum level throw an `Error` whose
  message starts with `logging:`.

## Example

A complete program (it imports the package by its bare name, as a consumer
does):

```tandem
// A logger with a text sink, a child for request context, and level filtering.
//
//   tandem run packages/logging/examples/hello.tdm

import { logger, child, field, textSink, LEVEL_INFO, debug, info, error } from "logging";

const lines: string[] = [];
const app = logger(textSink(lines), LEVEL_INFO);
const request = child(app, [field("service", "checkout"), field("request", "r-42")]);

debug(request, "cache lookup", [field("key", "cart:42")]);
info(request, "order placed", [field("order", "A-42"), field("total", "19.90")]);
error(request, "payment declined", [field("reason", "insufficient funds")]);

for (const line of lines) {
  println(line);
}
```

## Tests

`scripts/test-matrix.sh` runs the package tests from the package tarball.
