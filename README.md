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

Four packages are published today. The first three live in `packages/`; crush is
published from its own repository, `Unanimous-Inc/crush`, and its tarball is a
cut of that repository's package tree (`package.tdm`, `src/`, `tests/`):

- **ansi** — SGR styling for a terminal: bold, dim, italic, underline, the usual
  eight colours, 256-colour foreground and background, and `strip` to take
  escape sequences back out.
- **semver** — parse and order `X.Y.Z` versions, with an optional `-prerelease`
  suffix: `valid`, `parse`, `format`, `compare`.
- **args** — parse command-line arguments against a declared option list:
  boolean flags, string and number values, repeated lists, short clusters,
  `--no-name`, `--`, and `usage` help text; `import { parse, boolOpt, stringOpt,
  numberOpt, listOpt, flag, value, numberValue, list, given, usage } from "args"`.
- **crush** — a lossless compressor: its own `.cr` container with an LZ engine
  and a command line; a project can `import { compress, extract, list, verify }
  from "crush"`.

Three more are named for the catalog and have **no release artefact yet**, so
`index.tdm` has no line for them and no sha256 is recorded:

- **bell** — `Unanimous-Inc/bell` has a `package.tdm` (`entry = "src/main.tdm"`),
  but no tag and no release tarball.
- **hel** — `Unanimous-Inc/hel` has a `package.tdm` (`entry = "src/index.tdm"`),
  but no tag and no release tarball.
- **discord-tdm** — `Unanimous-Inc/discord-tdm` has a `package.tdm`
  (`entry = "src/index.tdm"`), but no tag and no release tarball.

A package joins the index once a release carries its
`<name>-<version>.tar.gz`; the index line takes that file's sha256 and nothing
is guessed before it exists.

Each package lives under `packages/<name>/` as `package.tdm`, `src/`, `tests/`,
typechecked with `tandem check tests/<name>.tdm`. A release named for the
package (`ansi-0.1.0`) carries `ansi-0.1.0.tar.gz`; the index line's sha256 is
the hash of that exact file.

## Verification

`scripts/verify.sh` is the gate, run by `.github/workflows/catalog.yml` on every
pull request and push to `main`. It checks:

- every `index.tdm` line: a lowercase package name, an `X.Y.Z` version, an
  `https` URL naming `<name>-<version>.tar.gz`, a `dist/` tarball whose bytes
  hash to the recorded sha256, and a line in `claims.tdm`;
- every tarball: a readable gzip holding only `package.tdm`, `src/` and
  `tests/`, no escaping paths or links, and a `package.tdm` whose `name` is the
  package, whose `entry` is a file in the tarball, and whose `source` (when
  present) is `owner/repo`;
- every `packages/<name>/package.tdm`: its name matches its directory, its
  entry exists, its source matches the claim, and it agrees with the latest
  published tarball;
- on a pull request: a new version's tarball declares `source` equal to the
  claim, the author owns the claimed repository, and a moved claim carries the
  current owner's `/transfer approve` or approving review.

The seeded `ansi` and `semver` 0.1.0 tarballs predate `source` in `package.tdm`;
their `claims.tdm` lines are the owner of record, and every new publish must
carry `source`.

The offline cases run the same script against a throwaway catalog and a stub
`gh`:

```
sh tests/verify-cases.sh
```

CI runs both `scripts/verify.sh` and `tests/verify-cases.sh` on every pull
request and push to `main`.

## Publishing

A publish is a pull request: `loki publish <version>` opens one that adds the
tarball, the index line and the name's claim. Who may publish a name, how the
tarball's sha256 is checked and what happens when two people claim one name is
in [docs/publishing.md](docs/publishing.md).
