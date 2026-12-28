# uuid

Generate and inspect RFC 9562 UUIDs.

```tandem
import { v4, v5, validate, version, NAMESPACE_DNS } from "uuid";

const id = v4();
println(validate(id));            // true
println(version(id));             // 4
println(v5(NAMESPACE_DNS, "www.widgets.com"));
// 21f7f8de-8051-5b89-8680-0195ef798b6a
```

## API

- `v4()` — a random version 4 UUID.
- `v7()` — a version 7 UUID whose first 48 bits are the current Unix
  millisecond timestamp.
- `v7At(ms)` — a version 7 UUID for an explicit millisecond timestamp
  (`0` to `281474976710655`).
- `v3(namespace, name)` — a version 3 UUID derived from a namespace UUID and a
  name with MD5.
- `v5(namespace, name)` — a version 5 UUID derived from a namespace UUID and a
  name with SHA-1.
- `validate(text)` — whether `text` is a UUID: the 8-4-4-4-12 hex shape, a
  version from 1 to 8, a variant nibble of `8`, `9`, `a` or `b`, or the nil or
  max UUID. Either case is accepted.
- `version(text)` — the version nibble as a number (`0` for the nil UUID, `15`
  for the max UUID); throws on a string that is not a UUID.
- `variant(text)` — the variant name from the nibble at position 19: `"NCS"`,
  `"RFC4122"`, `"Microsoft"` or `"Future"`. A valid UUID answers `"RFC4122"`,
  the nil UUID `"NCS"` and the max UUID `"Future"`; throws on a string that is
  not a UUID.
- `parse(text)` — the sixteen bytes as a number array; throws on a string that
  is not a UUID.
- `stringify(bytes)` — the canonical lowercase text for sixteen bytes; throws
  unless every byte is an integer from 0 to 255.
- `compare(a, b)` — `-1`, `0` or `1` by the canonical text; throws on a string
  that is not a UUID.
- `NIL` — `"00000000-0000-0000-0000-000000000000"`.
- `MAX` — `"ffffffff-ffff-ffff-ffff-ffffffffffff"`.
- `NAMESPACE_DNS`, `NAMESPACE_URL`, `NAMESPACE_OID`, `NAMESPACE_X500` — the
  four RFC 9562 namespace UUIDs.

## Rules

- `v4` and `v7` read randomness from the runtime's secure source and set the
  version and variant bits themselves.
- `v3` and `v5` hash the namespace's sixteen bytes followed by the UTF-8 bytes
  of `name`, then set the version and variant bits, so they match the RFC 4122
  test vectors.
- `v7At` puts the timestamp in the first 48 bits, big-endian, so identifiers
  made at different milliseconds order by time under `compare`.
- Errors throw an `Error` whose message starts with `uuid:`.

## Example

```tandem
// Generate and inspect RFC 9562 UUIDs.
//
//   tandem run packages/uuid/examples/hello.tdm

import { v4, v7, v5, validate, version, NAMESPACE_DNS } from "uuid";

const id = v4();
println(id + " (version " + String(version(id)) + ", valid " + String(validate(id)) + ")");
println(v7());
println(v5(NAMESPACE_DNS, "www.widgets.com"));
```

## Tests

`tests/uuid.tdm` covers the API and the RFC 4122 v3/v5 vectors;
`tests/vectors.tdm` is the RFC 9562 v4/v7 vector set (version and variant
nibbles, lowercase canonical shape, and the 48-bit big-endian timestamp
prefixes a v7 carries). `scripts/test-matrix.sh` runs both from the package
tarball.
