# Publishing

How a package enters this catalog, who may put it there, and what the registry
verifies before it is trusted.

## v1: the pull request is the registry

There is no server. A publish is a pull request against `Unanimous-Inc/packages`
that adds:

- `dist/<name>-<version>.tar.gz` — the package tarball (`package.tdm`,
  `loki.toon`, `src/` and `tests/` at the top level),
- one line to `index.tdm`: `<name> <version> <url> <sha256>`,
- for a name that has no owner yet, one line to `claims.tdm`:
  `<name> <owner>/<repo>`.

Merging the pull request is the act of publishing. The catalog's CI
(`.github/workflows/catalog.yml`, `scripts/verify.sh`) is the gate: a pull
request that fails it is not mergeable.

## Who may publish a name

A package name belongs to the GitHub repository that holds its source. The
publisher names that repository in their own `package.tdm`:

```toml
source = "owner/repo"
```

— a single GitHub `owner/repo` slug, the same field `loki publish` reads.

The publisher's identity is the GitHub account that opens the pull request,
authenticated by GitHub itself: `loki publish` uses the token from
`gh auth login` (GitHub's OAuth device flow) or `GITHUB_TOKEN`. There is no
separate registry account or password.

The registry accepts a publish of a name when the pull request author is,
checked through the GitHub API against the claimed source repository
`owner/repo`:

1. the account `owner` itself (a personal repository), or
2. a member of the organization `owner` (an organization member or public
   organization member), or
3. a collaborator with write, maintain or admin permission on `owner/repo`.

An organization's private membership is visible only to a token that may read
it: the workflow uses the repository secret `CATALOG_TOKEN` when set and the
workflow's own `GITHUB_TOKEN` otherwise. Without that secret a publisher from an
organization-owned repository must be a public member of the organization, or
open the pull request from a branch of this repository (which requires push
access here, and so passes as the catalog's own maintainer).

Anyone else — an unknown account, an account in no relation to `owner/repo` —
fails the check and the pull request names the author, the name and the source.

## How the tarball is checked

`loki publish <version>` builds the tarball, hashes it and states the SHA-256
in the `index.tdm` line it proposes. The catalog CI on receipt:

- recomputes `sha256sum dist/<name>-<version>.tar.gz` from the bytes committed
  in the pull request and fails unless it equals the `sha256` on the index line
  for that `<name> <version>`;
- fails unless the tarball is a readable gzip archive with a top-level
  `package.tdm`, holds only `package.tdm`, `loki.toon`, `src/` and `tests/`,
  names no path that escapes the package directory, and contains no links or
  special files;
- fails unless the tarball's `package.tdm` names `<name>`, its `version` (when
  present) is the index line's version, its `source` (when present) is the
  name's line in `claims.tdm` for the latest published version, its `entry`
  (from `loki.toon`, or from `package.tdm` for a legacy tarball) is a file in
  the tarball, every target `sources` entry in `loki.toon` is a file in the
  tarball and every `roots` entry is a directory in it, and (for a version this
  pull request adds) its
  `package.tdm` declares a `version` equal to the new index line and a `source`
  equal to the name's line in `claims.tdm`, carries `loki.toon`, and declares no
  legacy install keys (`entry`, `deps`, `require`, `catalog`, `targets`,
  `scripts`, `profiles`, `bin`, `links`);
- fails unless every `packages/<name>/` holds `package.tdm` and `loki.toon`
  and nothing else: this repository keeps the manifest and the lock, never the
  implementation, so a source file, a tests directory, a README, a script or
  any vendored file in a package folder is refused;
- fails unless every `loki.toon` (in a tarball or under `packages/<name>/`)
  passes its own checks: each `require` row names a claimed package at an exact
  published version or `rolling` (not resolved against this index when the
  manifest names another `catalog`), each `bin` path stays inside the package,
  each `links` name is a bare name and needs a `bin`, and `package.tdm`'s `loki`
  key (when present) is `loki.toon`;
- checks **every** entry in `index.tdm`, not only the new one: each must have a
  `dist/` tarball whose bytes hash to the sha256 the line states, a name that
  is lowercase letters, digits, `.`, `_` or `-`, a version that is `X.Y.Z`, and
  an `https` URL that is either
  `https://raw.githubusercontent.com/Unanimous-Inc/packages/main/dist/<name>-<version>.tar.gz`
  or
  `https://github.com/Unanimous-Inc/packages/releases/download/<name>-<version>/<name>-<version>.tar.gz`;
- fails on a duplicate `<name> <version>`, and unless every entry has a line in
  `claims.tdm`;
- checks every `packages/<name>/` in this repository: `package.tdm` must
  declare a valid `name` equal to its directory, a valid `version` equal to the
  latest published version, a `source` equal to the name's claim, and no legacy
  install keys; `loki.toon` must sit beside it with an `entry` and target
  sources and roots that stay inside the package; its `name`, `entry` and (when
  the tarball declares one) `source` must agree with the latest published
  tarball for that name. The code the manifest describes lives in the project
  that owns the package and ships in that tarball, never in the folder.

The seeded `ansi`, `semver` and `args` 0.1.0 tarballs and `crush` 0.1.0 predate
`loki.toon` (and `ansi`/`semver` predate `source` and `version` in
`package.tdm`); their `claims.tdm` lines are the owner of record, and every new
publish must carry `loki.toon`, `source` and `version`. crush 0.2.0 is the
first out-of-repo release to carry all three. The latest published version's
tarball must declare the name's claim in `claims.tdm` as its `source`; a
mismatch means the pull request is refused. Older versions keep the source they
were published with, so a transfer does not invalidate them.
Consumers repeat the hash check at install time (`loki install` refuses a
tarball whose bytes do not hash to the index's sha256 before unpacking it).

The same gate runs offline against a throwaway catalog and a stub `gh`:

```
sh tests/verify-cases.sh
```

`docs/catalog.md` is generated from `index.tdm` and `claims.tdm` by
`scripts/catalog-page.sh`: a publish that adds an index line also regenerates
it, and CI fails when the committed page is stale. Its offline cases run with:

```
sh tests/catalog-page-cases.sh
```

CI runs `scripts/verify.sh`, `tests/verify-cases.sh`,
`scripts/catalog-page.sh --check` and `tests/catalog-page-cases.sh` on every
pull request and on every push to `main`.

A published entry is also installed for real: `scripts/install-check.sh`
serves this catalog locally, requires each package in
`scripts/install-check-names.txt` from a throwaway project, and runs
`loki install` and `loki build`. The `install` workflow runs it with the latest
loki and tandem releases, so an entry that resolves but does not install reds
the pull request.

## What makes publishing easy

One command, run in the package's repository:

```
loki publish 0.2.0             # build the tarball, hash it, open the catalog PR
loki publish 0.2.0 --dry-run   # print the tarball, sha256 and lines; send nothing
```

It needs `source` in `package.tdm`, `gh` signed in (`gh auth login` — GitHub's
device flow), and nothing else. It tars `package.tdm`, `loki.toon`, `src/` and `tests/`,
computes the sha256, forks `Unanimous-Inc/packages` when you have no fork yet,
adds the tarball, the `index.tdm` line and (for a new name) the `claims.tdm`
line on a branch of the fork, and opens the pull request with the hash already
filled in. It refuses a version that is already published, a manifest with no
`source` or a malformed one, and a name whose claim belongs to a different
repository (that is a transfer, below).

New index lines point at the committed tarball:
`https://raw.githubusercontent.com/Unanimous-Inc/packages/main/dist/<name>-<version>.tar.gz`,
so no release asset has to be uploaded by someone without write access here.
(The seeded entries — `ansi` 0.1.0, `semver` 0.1.0 and `crush` 0.1.0 — keep the
release-asset URLs they were published with; their files under `dist/` hash to
the same sha256. Later releases of those names, such as `crush` 0.2.0, point at
their committed tarball under `dist/`.)

## When two people claim one name

`claims.tdm` is the ledger: one line per package name, `<name> <owner>/<repo>`.

- **First verified owner wins.** The first pull request that adds a verified
  claim for a name creates its line. Every later publish of that name must come
  from the same source repository and from a verified owner of it; a pull
  request from a different repository fails CI. If two pull requests race for an
  unclaimed name, the first one merged wins — the other is refused as soon as
  it is rebased onto the new `main`.
- **A transfer is explicit.** Moving a name is a pull request that changes its
  `claims.tdm` line to the new source repository. CI refuses that change unless
  the current owner has approved it on the pull request — a comment
  `/transfer approve` or an approving review from an account verified for the
  old source — and the new owner verifies for the new source. Nothing is
  silently reassigned.

## What v1 does and does not promise

- The trust anchor is GitHub's authenticated pull request author plus the
  ownership check. There is no registry server, database or signing key to be
  compromised.
- A stolen GitHub token of a verified owner can publish as that owner — the
  same power as any write to their repositories; revoke the token to stop it.
- The sha256 binds the index line to the tarball bytes and the claim binds the
  name to the source repository. A registry-signed attestation (OIDC, signed
  provenance) is not built yet.

## The publish endpoint

`registry/` is the same gate as an HTTP service, written in tandem with the
standard library. It is for a host that holds the catalog directory
(`index.tdm`, `claims.tdm`, `dist/`), so a publisher can upload directly
instead of opening a pull request:

```
$ registry serve --root /srv/packages --port 8420 --public-url https://… 
```

`POST /publish` takes JSON — `name`, `version`, `source`, the publisher's
stated `sha256`, and the tarball base64 — with `Authorization: Bearer <GitHub
token>`:

- **authorise** — the endpoint asks GitHub who the token belongs to and applies
  the three ownership rules above (owner account, organisation member,
  collaborator with write permission). No token, or a token GitHub does not
  recognise, is refused `401`; an account that does not own `source` is
  refused `403`.
- **compute and record the sha256** — the endpoint hashes the tarball bytes it
  received and records *that* digest in `index.tdm`; the stated one is only a
  claim. A stated digest that is not the computed digest is refused `422`.
- **refuse a mismatched upload** — besides the digest, the tarball must unpack
  to `package.tdm`, `loki.toon`, `src/` and `tests/` only, and its
  `package.tdm` must name the upload's package, version and source; a
  difference is refused `422`. A name claimed by another repository, or a
  version already published, is refused `409`.
- Nothing on disk changes when a publish is refused.

`GET /index.tdm`, `/claims.tdm` and `/dist/<file>` serve the catalog the
endpoint recorded, so a resolver pointed at `http://<host>:<port>/index.tdm`
installs what was published straight away; the catalog CI still recomputes
every digest on each pull request. `registry/README.md` has the routes, status
codes and how to run the end-to-end test (`registry/tests/e2e.sh`: publish,
refusals, then `loki install` and `loki run` the published package).
