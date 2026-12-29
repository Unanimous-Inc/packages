# datetime

Civil date and time arithmetic for Tandem programs.

```tandem
import { fromParts, addDays, formatIso, parseIso } from "datetime";

const start = parseIso("2024-02-28T12:00:00Z");
println(formatIso(addDays(start, 1)));   // 2024-02-29T12:00:00.000Z
println(formatIso(fromParts(2024, 3, 5, 7, 8, 9, 42)));
```

## API

A `DateTime` is a UTC calendar value: `year`, `month` (1..12), `day` (1..31),
`hour` (0..23), `minute`, `second` and `millisecond`. The package does no clock
reads and no timezone database lookups; `fromEpochMs` and `toEpochMs` convert
to and from Unix milliseconds, and `parseIso` reads ISO 8601 text with an
optional offset.

- `fromParts(year, month, day, hour, minute, second, millisecond)` — build a
  `DateTime`, refusing out-of-range or non-integer fields with an `Error` whose
  message starts with `datetime:`.
- `fromEpochMs(ms)` / `toEpochMs(dt)` — convert between Unix milliseconds and
  UTC calendar fields.
- `parseIso(text)` — parse `YYYY-MM-DD`, `YYYY-MM-DDTHH:MM`, optional `:SS` and
  `.fraction`, and an optional `Z` or `±HH:MM` / `±HHMM` offset; a space may
  replace `T`. A value without an offset is read as UTC.
- `formatIso(dt)` — `YYYY-MM-DDTHH:MM:SS.sssZ`.
- `formatDate(dt)` — `YYYY-MM-DD`.
- `formatTime(dt)` — `HH:MM:SS`.
- `format(dt, pattern)` — replace `YYYY`, `MM`, `DD`, `HH`, `mm`, `ss` and
  `SSS` in `pattern`; other characters are copied.
- `isLeapYear(year)` / `daysInMonth(year, month)` — calendar facts.
- `addMilliseconds`, `addSeconds`, `addMinutes`, `addHours`, `addDays`,
  `addMonths`, `addYears` — return a new `DateTime`; month and year arithmetic
  clamps the day to the target month's last day.
- `diffMs(a, b)` — milliseconds from `b` to `a`.
- `diffDays(a, b)` — whole calendar days from `b` to `a`.
- `compare(a, b)` — `-1`, `0` or `1`.
- `isBefore(a, b)`, `isAfter(a, b)`, `isSameDay(a, b)`.
- `startOfDay(dt)`, `startOfMonth(dt)`.
- `dayOfWeek(dt)` — ISO weekday, 1 (Monday) to 7 (Sunday).
- `dayOfYear(dt)` — 1 to 366.
- `isoWeek(dt)` — `{ year, week }` in ISO 8601 week numbering.

## Notes

- All arithmetic is UTC; there is no local timezone or DST handling. Shift a
  value for a fixed offset with `addMinutes`.
- `parseIso` requires at least a date; a time needs `HH:MM`, seconds and
  milliseconds are optional, and a fraction is padded to milliseconds.
- Malformed input throws an `Error` whose message starts with `datetime:`.

## Example

```tandem
// Civil date arithmetic in UTC.
//
//   tandem run packages/datetime/examples/hello.tdm

import { parseIso, addDays, fromParts, formatIso, dayOfWeek, isoWeek } from "datetime";

const start = parseIso("2024-02-28T12:00:00Z");
println(formatIso(addDays(start, 1)));
println(formatIso(fromParts(2024, 3, 5, 7, 8, 9, 42)));
const week = isoWeek(start);
println("ISO week " + String(week.week) + " of " + String(week.year));
println("ISO weekday " + String(dayOfWeek(start)));
```

## Tests

`scripts/test-matrix.sh` runs the package tests from the package tarball.
