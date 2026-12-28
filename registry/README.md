# registry — the catalog's publish endpoint

A small HTTP server, written in tandem with only the standard library, that
owns a catalog directory (`index.tdm`, `claims.tdm`, `dist/`) and accepts a
publish:

- **authorise** — the upload must carry `Authorization: Bearer <GitHub token>`.
  The endpoint asks GitHub who that token belongs to (`GET /user`) and accepts
  the publish only when the account owns the `source` repository it names:
  the owner account itself, a member of the owner organisation, or a
  collaborator with write, maintain or admin permission. The same rules the
  catalog CI (`scripts/verify.sh`) applies to a pull request.
- **compute and record the sha256** — the endpoint hashes the tarball bytes it
  received (`crypto.sha256`) and records *that* digest in `index.tdm`. The
  publisher's stated `sha256` is only a claim: the upload is refused unless it
  equals the computed value.
- **refuse** — an upload with no credential or one GitHub does not recognise
  (`401`), an account that does not own the source (`403`), a malformed name,
  version, source or digest (`400`), a digest that does not match the bytes, a
  tarball whose `package.tdm` names a different package, version or source, or
  a tarball outside the package layout (`422`), a name claimed by another
  repository or a version already published (`409`). Nothing on disk changes
  when an upload is refused.

## Routes

| method | path | answer |
| --- | --- | --- |
| `GET` | `/index.tdm`, `/claims.tdm` | the catalog files as text |
| `GET` | `/dist/<name>-<version>.tar.gz` | the recorded tarball |
| `POST` | `/publish` | JSON upload, below |
| `GET` | `/health` | `{"ok":true}` |

`POST /publish`, `Content-Type: application/json`:

```json
{
  "name": "demo",
  "version": "0.1.0",
  "source": "octocat/demo",
  "sha256": "<the publisher's stated sha256>",
  "tarball": "<base64 of demo-0.1.0.tar.gz>"
}
```

`201` answers with the digest and URL that were recorded:

```json
{"ok":true,"name":"demo","version":"0.1.0","sha256":"2e27…","url":"https://…/dist/demo-0.1.0.tar.gz"}
```

anything else answers `{"ok":false,"error":"<code>: <sentence>"}`:

| status | code | when |
| --- | --- | --- |
| 401 | `unauthorised` | no `Bearer` token, or GitHub does not recognise it |
| 403 | `forbidden` | the account does not own `source` |
| 400 | `bad-request` | malformed JSON, name, version, source, digest or base64; not gzip; a path outside `package.tdm`, `loki.toon`, `src/`, `tests/`; no `loki.toon` |
| 422 | `mismatch` | stated sha256 ≠ bytes received; the tarball's `package.tdm` names, versions or sources a different package |
| 409 | `conflict` | the name is claimed by another repository, or the version is already published |

## Running it

```
$ tandem build src/main.tdm -o bin/registry
$ bin/registry serve --root /srv/packages --port 8420 \
    --public-url https://registry.example
registry 0.1.0 listening on https://registry.example (root /srv/packages)
```

Options: `--root <dir>` (directory holding the three catalog paths, default the
current directory), `--port <n>` (default 8420; `0` picks a free port),
`--host <host>` (default `127.0.0.1`), `--github-api <url>` (default
`https://api.github.com`; the end-to-end test points this at a stand-in), and
`--public-url <url>` (the base the recorded index lines point at; default
`http://<host>:<port>`).

A recorded line is `name version <public-url>/dist/<name>-<version>.tar.gz
<sha256>`, so a resolver pointed at `http://<host>:<port>/index.tdm` installs
straight from the endpoint:

```sh
loki install demo@0.1.0
```

The catalog CI still re-verifies every index line's digest against `dist/` on
each pull request, so a catalog file changed outside the endpoint does not pass
unnoticed.

## Tests

```
TANDEM=<tandem> sh tests/e2e.sh                  # publish, refusals, loki install
TANDEM=<tandem> LOKI=<loki binary> sh tests/e2e.sh
tandem run tests/unit.tdm                        # pure rules
```

`tests/e2e.sh` starts a stand-in GitHub API (`tests/fake-github.py`) and the
endpoint on localhost, publishes a package, checks each refusal changed
nothing, and — when a loki binary is given — installs the published package
into a project, runs its exported function, verifies the tree, and shows that a
tarball that stopped hashing to the recorded sha256 is refused at install time.
`tests/unit.tdm` covers the shapes, the claims ledger, index lines and the
upload body without a socket.
