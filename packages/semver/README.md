# semver

Parse and order `X.Y.Z` versions, with an optional `-prerelease` suffix. Import
it by its bare name:

```tandem
import { valid, parse, format, compare } from "semver";

assert(valid("1.2.3"));
assert(compare("1.2.3", "1.2.4") < 0);
println(format(parse("1.2.3-beta.1")));
```

The entry module exports `valid`, `parse`, `format`, and `compare`.
