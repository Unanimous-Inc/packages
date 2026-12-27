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
