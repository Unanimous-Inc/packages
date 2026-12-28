# ip

IPv4 and IPv6 addresses and CIDR ranges.

```tandem
import { parseCidr, contains, formatIPv6, parseIPv6 } from "ip";

const net = parseCidr("10.1.2.3/8");
println(net.network);                       // 10.0.0.0
println(net.last);                          // 10.255.255.255
println(contains("10.0.0.0/8", "10.9.9.9")); // true
println(formatIPv6(parseIPv6("2001:0db8:0000:0000:0000:ff00:0042:8329")));
// 2001:db8::ff00:42:8329
```

## API

- `parseIPv4(text)` — the four octets as a number array; throws on malformed
  text (wrong octet count, a leading zero, a non-digit, an octet over 255).
- `formatIPv4(bytes)` — dotted-quad text for four bytes.
- `parseIPv6(text)` — the sixteen bytes as a number array; supports `::`
  compression (at most once, standing for at least one group) and an embedded
  IPv4 address in the last 32 bits.
- `formatIPv6(bytes)` — RFC 5952 canonical text: lowercase hex, no leading
  zeros in a group, the longest run of two or more zero groups compressed to
  `::` (the first run on a tie), and IPv4-mapped addresses written
  `::ffff:a.b.c.d`.
- `parse(text)` — either family: text with a `:` is IPv6, otherwise IPv4.
- `format(bytes)` — either family: four bytes as IPv4, sixteen as IPv6.
- `version(text)` — `4` or `6`; throws on malformed text.
- `isIPv4(text)` / `isIPv6(text)` — whether the text parses as that family.
- `parseCidr(text)` — `address/prefix` (or a bare address, whose prefix is the
  full length) as a `Cidr`: `{ version, address, prefix, network, first, last }`.
  Host bits in the address are kept in `address` and masked out of `network`,
  `first` and `last`.
- `contains(cidr, address)` — whether `address` is inside `cidr`; `false` when
  the two are different families.
- `compare(a, b)` — `-1`, `0` or `1` by address bytes; throws when one is IPv4
  and the other IPv6.
- Errors throw an `Error` whose message starts with `ip:`.

## Rules

- IPv4 octets are decimal without leading zeros, as RFC 3986 and Python's
  `ipaddress` require.
- IPv6 zone ids (`%eth0`) are refused.
- `Cidr.last` is the broadcast address for IPv4 and the last address of the
  range for IPv6.

## Tests

```
tandem check tests/ip.tdm
tandem run tests/ip.tdm
```
