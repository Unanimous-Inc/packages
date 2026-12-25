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
