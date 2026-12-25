# packages

The catalog `loki` resolves against: `index.tdm` names every published package
version, its tarball and that tarball's sha256.

```
name version url sha256
```

Two packages today, both written in tandem and both with tests:

- **ansi** — SGR styling for a terminal: bold, dim, italic, underline, the usual
  eight colours, 256-colour foreground and background, and `strip` to take
  escape sequences back out.
- **semver** — parse and order `X.Y.Z` versions, with an optional `-prerelease`
  suffix: `valid`, `parse`, `format`, `compare`.

Each package lives under `packages/<name>/` as `package.tdm`, `src/`, `tests/`,
typechecked with `tandem check tests/<name>.tdm`. A release named for the
package (`ansi-0.1.0`) carries `ansi-0.1.0.tar.gz`; the index line's sha256 is
the hash of that exact file.

## Publishing

A publish is a pull request: `loki publish <version>` opens one that adds the
tarball, the index line and the name's claim. Who may publish a name, how the
tarball's sha256 is checked and what happens when two people claim one name is
in [docs/publishing.md](docs/publishing.md).
