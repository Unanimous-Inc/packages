# packages

The catalog `loki` resolves against: `index.tdm` names every published package
version, its tarball and that tarball's sha256; `claims.tdm` names the GitHub
repository that owns each package name. `scripts/verify.sh` (run by
`.github/workflows/catalog.yml` on every pull request and push to `main`)
recomputes every tarball's sha256 from `dist/`, checks each tarball's layout and
manifest, and checks the pull request author against the name's claim.

```
name version url sha256
```

Nineteen packages are published today. Eighteen live in `packages/`; crush and
redis-tandem keep their code in their own repositories, `Unanimous-Inc/crush`
and `Unanimous-Inc/redis-tandem`, and redis-tandem has no folder here. crush's
0.1.0 tarball is a legacy cut of that repository's package tree (`package.tdm`,
`src/`, `tests/`); its 0.2.0 tarball carries `package.tdm`, `loki.toon`, `src/`
and `tests/`, cut from `Unanimous-Inc/crush` at `4b2b4f7f`, and its 0.3.0
tarball the same four entries, cut at `52b96b2`. redis-tandem's 0.1.0 tarball
carries `package.tdm`, `loki.toon`, `src/` and `tests/`. spoke's 0.1.0 tarball
carries the same four entries, cut from `Unanimous-Inc/spoke` at `577eeeb`;
hel's 0.1.0 tarball does too, cut from `Unanimous-Inc/hel` on `hel-runtime` at
`6d0197f`, the merge of hel#25:

- **ansi** — SGR styling for a terminal: bold, dim, italic, underline, the usual
  eight colours, 256-colour foreground and background, and `strip` to take
  escape sequences back out.
- **semver** — parse and order `X.Y.Z` versions, with an optional `-prerelease`
  suffix, and resolve ranges (`^`, `~`, x-ranges, hyphen, comparators, `||`):
  `valid`, `parse`, `format`, `compare`, `validRange`, `satisfies`,
  `satisfying`, `maxSatisfying`, `minSatisfying`.
- **args** — parse command-line arguments against a declared option list:
  boolean flags, string and number values, repeated lists, short clusters,
  `--no-name`, `--`, and `usage` help text; `import { parse, boolOpt, stringOpt,
  numberOpt, listOpt, flag, value, numberValue, list, given, usage } from "args"`.
- **toml** — parse TOML documents into plain objects: tables, arrays of tables,
  inline tables, arrays, strings (basic, literal and multiline), integers,
  floats, booleans and date/time literals; `import { parse } from "toml"`.
- **datetime** — civil date and time arithmetic in UTC: `fromParts`,
  `fromEpochMs`, `toEpochMs`, `parseIso`, `formatIso`, `format`, `addDays`,
  `addMonths`, `addYears`, `diffDays`, `compare`, `dayOfWeek`, `isoWeek` and
  more; `import { parseIso, addDays, formatIso } from "datetime"`.
- **csv** — parse and write RFC 4180 CSV text: quoted fields with doubled
  quotes, CRLF/LF/CR line endings, custom delimiters, header-row objects and
  CRLF output; `import { parse, parseWith, parseObjects, stringify,
  stringifyWith, stringifyObjects } from "csv"`.
- **uuid** — generate and inspect RFC 9562 UUIDs: `v4`, `v7`, `v7At`, `v3`,
  `v5`, `validate`, `version`, `variant`, `parse`, `stringify`, `compare`, the
  `NIL` and `MAX` constants and the four `NAMESPACE_*` UUIDs; `import { v4,
  v5, validate } from "uuid"`.
- **yaml** — parse YAML 1.2 documents into plain objects and arrays: block
  mappings and sequences, flow collections, plain and quoted scalars, literal
  and folded block scalars, comments and the core schema; `import { parse } from
  "yaml"`.
- **diff** — unified diffs and patches: `diff` and `diffWith` write a unified
  diff that matches `diff -u` (labels, context count, `\ No newline at end of
  file`), and `patch` applies one back to its text; `import { diff, patch } from
  "diff"`.
- **ip** — IPv4 and IPv6 addresses and CIDR ranges: `parseIPv4`, `formatIPv4`,
  `parseIPv6`, `formatIPv6` (RFC 5952 canonical text), `parse`, `format`,
  `version`, `isIPv4`, `isIPv6`, `parseCidr`, `contains` and `compare`; `import
  { parseCidr, contains } from "ip"`.
- **markdown** — render a CommonMark subset to HTML: ATX headings, paragraphs,
  emphasis and strong, code spans, fenced and indented code blocks, links,
  images and autolinks, nested tight and loose lists, blockquotes, thematic
  breaks, escapes, entities and hard line breaks, with all text HTML-escaped
  and raw HTML escaped as text; `import { render } from "markdown"`.
- **tar** — read and write tar archives: `list`, `extract` and `read` for ustar
  archives with pax extended headers and GNU long names, and `create` for
  ustar/pax archives holding files, directories, symlinks and hardlinks;
  `import { list, extract, read, create } from "tar"`.
- **logging** — leveled, structured logging: `debug`/`info`/`warn`/`error`
  with numeric levels, structured `field(key, value)` pairs, context fields and
  a child logger, text and JSON formatters, and a pluggable sink
  (`{ name, emit }`) with text, JSON and null sinks built in; `import {
  logger, child, field, textSink, LEVEL_INFO } from "logging"`.
- **ini** — parse and write INI configuration files: sections, global keys,
  `=`/`:` delimiters, `#`/`;` comments, continuation lines, `parse`,
  `stringify`, `get`, `has` and `section`; `import { parse, get, stringify }
  from "ini"`.
- **xml** — parse and write XML documents: elements, attributes, text, CDATA,
  comments and processing instructions, the five predefined entities and
  numeric character references; `parse`, `stringify`, `elements`, `children`,
  `child`, `attr`, `text`, `find` and `findAll`; `import { parse, stringify,
  child, attr, text } from "xml"`.
- **crush** — a lossless compressor: its own `.cr` container with an LZ engine,
  a BWT engine and a per-block chooser, content-defined blocks deduplicated
  across files, multi-file archives with directories, symlinks, modes and
  times, deflate recompression for gzip and zip, and a command line (`a`, `x`,
  `l`, `t`, `z`); a project can `import { compress, compressFiles,
  compressTree, extract, list, dirs, links, verify, blocks, kindName } from
  "crush"`. The 0.3.0 manifest declares `bin[1]:
  build/dev/crush/crush/src-main.bin`, so an install links the `crush` command.
- **redis-tandem** — a Redis client speaking RESP over a socket: the RESP
  codec, a connection and a pool, the command surface (strings, keys, hashes,
  lists, sets, sorted sets, streams and consumer groups, SCAN, transactions
  with WATCH/MULTI, pub/sub, client-side caching, scripting), sentinel
  discovery and failover, cluster routing with MOVED and ASK redirects, and
  connection and pool stats; `import { connect } from "redis-tandem"`.
- **spoke** — `grep` and the core unix utilities rewritten in tandem: one
  binary that dispatches on the name it is invoked under, installed with
  symlinks for `grep`, `wc`, `head`, `tail`, `cut`, `tr`, `uniq`, `sort`,
  `find`, `xargs`, `tee`, `sed`, `od`, `awk`, `diff`, `tar`, `ls` and `cp`.
  `grep` holds a differential test against the GNU tool, and the manifest names
  `bin[1]: build/dev/spoke/spoke/src-main.bin` with `links[18]`.
- **hel** — a confined sandbox for JavaScript: lexer, parser, compiler, VM, heap
  and built-ins in tandem source, with no host files, network, process or clock
  unless the embedder registers a host function; a run can be suspended at a
  host call, saved as bytes and resumed elsewhere; `import { make, execute,
  host } from "hel"`. The manifest declares only a `binary` target for the CLI
  and no `bin` entry, so an install gives the module and not a `hel` command
  (`loki build` in the hel checkout writes the CLI).

Two more are named for the catalog and have **no release artefact yet**, so
`index.tdm` has no line for them and no sha256 is recorded:

- **bell** — `Unanimous-Inc/bell` has a `package.tdm` (`name = "bell"`,
  `loki = "loki.toon"`) with `loki.toon` carrying `entry: src/main.tdm`, but no
  tag and no release tarball.
- **discord-tdm** — `Unanimous-Inc/discord-tdm` has no package manifest yet, and
  no tag or release tarball.

A package joins the index once a release carries its
`<name>-<version>.tar.gz`; the index line takes that file's sha256 and nothing
is guessed before it exists.

Each package is a folder `packages/<name>/` holding `package.tdm` and
`loki.toon` and nothing else: this repository keeps the manifest and the lock,
never the implementation. The code belongs to the project that owns it and
ships in the package's tarball. A release named for the package
(`ansi-0.2.0`) carries `ansi-0.2.0.tar.gz`; the index line's sha256 is the hash
of that exact file. Each package's documentation is in
`docs/packages/<name>.md`.

## Manifests

A package is two files in its folder — here and in its own source project:

- `package.tdm` — metadata: `name`, `version`, `source` (the GitHub `owner/repo`
  that owns the name), `compiler` (the minimum Tandem version) and `loki` (the
  path to the loki manifest, normally `"loki.toon"`).
- `loki.toon` — TOON holding `entry`, `deps`, `require`, `catalog`, `targets`,
  `profiles`, `scripts`, `bin` and `links`.

In a package's source project the same two files sit beside `src/` and `tests/`,
typechecked with `tandem check tests/<name>.tdm`; `loki` reads both files. The
0.2.0 releases of ansi, semver, args, crush and uuid, semver 0.3.0, crush 0.3.0,
and the 0.1.0 releases of toml, datetime, csv, yaml, diff, ip, markdown, tar,
logging, xml, spoke, hel and redis-tandem carry `loki.toon`; the 0.1.0 tarballs
of ansi, semver and args predate the split and remain in the index for older
loki.

## Verification

`scripts/verify.sh` is the gate, run by `.github/workflows/catalog.yml` on every
pull request and push to `main`. It checks:

- every `index.tdm` line: a lowercase package name, an `X.Y.Z` version, an
  `https` URL naming `<name>-<version>.tar.gz`, a `dist/` tarball whose bytes
  hash to the recorded sha256, and a line in `claims.tdm`;
- every tarball: a readable gzip holding only `package.tdm`, `loki.toon`,
  `src/` and `tests/`, no escaping paths or links, and a `package.tdm` whose
  `name` is the package, whose `version` (when present) is the index line's
  version and whose `source` (when present) is `owner/repo` — and, for the
  latest published version of a name, the name's claim in `claims.tdm`; the
  `entry` comes from `loki.toon` when the tarball carries one and from
  `package.tdm` for a legacy tarball, and must be a file in the tarball; every
  target `sources` entry in `loki.toon` is a file in the tarball and every
  `roots` entry is a directory in it;
- every `loki.toon` (in a tarball or under `packages/<name>/`): each `require`
  row names a claimed package at an exact published version or `rolling` (not
  resolved against this index when the manifest names another `catalog`), each
  `bin` path stays inside the package, each `links` name is a bare name and
  needs a `bin`, and `package.tdm`'s `loki` key (when present) is `loki.toon`;
- every `packages/<name>/`: the folder holds `package.tdm` and `loki.toon` and
  nothing else — no source, tests, scripts or vendored files; `package.tdm`
  declares a name matching its directory, a valid `version` equal to the latest
  published version and a source matching the claim, with no legacy install
  keys; `loki.toon` declares an `entry` and target sources and roots that stay
  inside the package, and the manifest agrees with the latest published
  tarball;
- on a pull request: a new version's tarball carries `loki.toon`, its
  `package.tdm` declares `version` equal to the new index line, `source` equal
  to the claim and no legacy install keys, the author owns the claimed
  repository, and a moved claim carries the current owner's `/transfer approve`
  or approving review.

The seeded `ansi`, `semver` and `args` 0.1.0 tarballs and `crush` 0.1.0 predate
`loki.toon` (and `ansi`/`semver` predate `source` and `version` in
`package.tdm`); their `claims.tdm` lines are the owner of record, and every new
publish must carry `loki.toon`, `source` and `version`. crush 0.2.0 is the
first out-of-repo release to carry all three, and its `source` matches the
claim.

The offline cases run the same script against a throwaway catalog and a stub
`gh`:

```
sh tests/verify-cases.sh
```

## The package test matrix

`scripts/test-matrix.sh` typechecks and runs every `packages/<name>/tests/*.tdm`
with the Tandem compiler, so every published package's tests are proven together:

```
sh scripts/test-matrix.sh              # tandem from PATH, or
sh scripts/test-matrix.sh path/to/tandem
```

`docs/catalog.md` is a generated view of `index.tdm` and `claims.tdm`: every
package in claim order with its owner, latest version, and each published
version's tarball link and sha256. `sh scripts/catalog-page.sh` regenerates it,
`--check` fails when it is stale, and `--stdout` prints it without writing:

```
sh scripts/catalog-page.sh
sh scripts/catalog-page.sh --check
sh tests/catalog-page-cases.sh
```

CI runs `scripts/verify.sh`, `tests/verify-cases.sh`,
`scripts/catalog-page.sh --check` and `tests/catalog-page-cases.sh` on every
pull request and push to `main`.

## Publishing

A publish is a pull request: `loki publish <version>` opens one that adds the
tarball, the index line and the name's claim. Who may publish a name, how the
tarball's sha256 is checked and what happens when two people claim one name is
in [docs/publishing.md](docs/publishing.md). The same gate as an HTTP endpoint
(`POST /publish` under `registry/`) is described there too.

## Import checks

`scripts/check-imports.py` enforces the import contract on the catalog and on
the package repositories listed in `scripts/package-repos.txt`:

- every `package.tdm` names a package and an entry module that exists on disk
  (either its own `entry` key or the `entry:` in the `loki.toon` it points to);
  a manifest-only folder (`package.tdm` and `loki.toon`, as in this catalog)
  passes without the entry file, which ships in its tarball;
- no README, docs page or example imports a package by a path — a path into
  `src/`, a `<package>/…` specifier, or a relative path to a package entry
  module is refused. A bare name such as `import { bold } from "ansi"` passes.

The `bare imports` workflow runs the check on every pull request and push to
main, fetching the repositories in `scripts/package-repos.txt` and running the
offline fixtures in `tests/import-cases.sh`.

## Install check

`scripts/install-check.sh` proves that published packages are actually
installable: it serves this catalog's `index.tdm`, `claims.tdm` and `dist/`
over http on 127.0.0.1 with the tarball URLs pointed at the local server,
builds a throwaway project that requires each named package at its latest
published version, runs `loki install` and then `loki build`, and prints one
`ok` or `FAIL` per name. With no arguments it checks the names in
`scripts/install-check-names.txt`; `LOKI` names the loki binary and `tandem`
on the PATH is the compiler loki builds with.

The `install` workflow downloads the latest loki release and the newest tandem
Linux release and runs the check on every pull request and push to main. The
offline cases for the script's own plumbing run with:

```
sh tests/install-check-cases.sh
```
