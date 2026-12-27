# packages

The catalog `loki` resolves against: `index.tdm` names every published package
version, its tarball and that tarball's sha256; `claims.tdm` names the GitHub
repository that owns each package name. `scripts/verify.sh` (run by
`.github/workflows/catalog.yml` on every pull request) recomputes every
tarball's sha256 from `dist/` and checks the pull request author against the
name's claim.

```
name version url sha256
```

Three packages are published today. The first two live in `packages/`; crush is
published from its own repository, `Unanimous-Inc/crush`, and its tarball is a
cut of that repository's package tree (`package.tdm`, `src/`, `tests/`):

- **ansi** — SGR styling for a terminal: bold, dim, italic, underline, the usual
  eight colours, 256-colour foreground and background, and `strip` to take
  escape sequences back out.
- **semver** — parse and order `X.Y.Z` versions, with an optional `-prerelease`
  suffix: `valid`, `parse`, `format`, `compare`.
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

## Publishing

A publish is a pull request: `loki publish <version>` opens one that adds the
tarball, the index line and the name's claim. Who may publish a name, how the
tarball's sha256 is checked and what happens when two people claim one name is
in [docs/publishing.md](docs/publishing.md).
