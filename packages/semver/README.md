# semver

Parse and order `X.Y.Z` versions, with an optional `-prerelease` suffix, and
resolve version ranges. Import it by its bare name:

```tandem
import { valid, parse, format, compare, satisfies, maxSatisfying } from "semver";

assert(valid("1.2.3"));
assert(compare("1.2.3", "1.2.4") < 0);
println(format(parse("1.2.3-beta.1")));
assert(satisfies("1.4.0", "^1.2.3"));
assert(maxSatisfying(["1.2.3", "1.4.0", "2.0.0"], "^1.2.3") === "1.4.0");
```

## API

- `valid(v)` — whether `v` is an `X.Y.Z` version with an optional `-prerelease`
  suffix.
- `parse(v)` — the `Version` (`major`, `minor`, `patch`, `pre`); throws on a
  malformed version.
- `format(v)` — the version as text.
- `compare(a, b)` — `-1`, `0` or `1`.
- `validRange(range)` — whether `range` parses.
- `satisfies(version, range)` — whether `version` satisfies `range`; throws on
  a malformed version or range.
- `satisfying(versions, range)` — every version in `versions` that satisfies
  `range`, sorted ascending.
- `maxSatisfying(versions, range)` — the highest matching version, or `null`.
- `minSatisfying(versions, range)` — the lowest matching version, or `null`.

## Range syntax

- Exact: `1.2.3` or `=1.2.3`.
- Comparators: `>`, `>=`, `<`, `<=` with a full or partial version
  (`>=1.2.3`, `>1.2`, `<=1`).
- Caret: `^1.2.3` allows changes that do not change the left-most non-zero
  number (`^1.2.3` is `>=1.2.3 <2.0.0`, `^0.2.3` is `>=0.2.3 <0.3.0`,
  `^0.0.3` is `>=0.0.3 <0.0.4`).
- Tilde: `~1.2.3` allows patch changes (`>=1.2.3 <1.3.0`); `~1.2` is
  `>=1.2.0 <1.3.0` and `~1` is `>=1.0.0 <2.0.0`.
- X-ranges: `1.2.x`, `1.2.*`, `1.2`, `1.x`, `1`, `*` and `x`.
- Hyphen: `1.2.3 - 2.3.4` is `>=1.2.3 <=2.3.4`; a partial right side widens the
  upper bound (`1.2.3 - 2.3` is `<2.4.0`, `1.2.3 - 2` is `<3.0.0`).
- AND: space-separated comparators (`>=1.2.3 <2.0.0`).
- OR: `||`-separated sets (`^1.2.3 || ^2.0.0`).
- A prerelease version matches only when a comparator in the set names a
  prerelease on the same `major.minor.patch` (`1.2.3-beta` does not satisfy
  `>=1.0.0` or `*`, but satisfies `>=1.2.3-beta <2.0.0`).

## Tests

```
tandem check tests/semver.tdm
tandem run tests/semver.tdm
```
