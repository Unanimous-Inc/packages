#!/bin/sh
# End-to-end cases for the publish endpoint: start a stand-in GitHub API and
# the registry, publish a package (refusing an unsigned, unauthorised or
# mismatching upload), then install what was published with loki and run it.
#
#   TANDEM=<tandem compiler> sh tests/e2e.sh
#
# REGISTRY names a registry binary that was built already (the latch keeps the
# one lock for the compile step); without it the script builds one with TANDEM.
# LOKI names the loki binary for the install leg; when unset the script looks
# for `loki` on PATH. Without one the publish cases still run and the install
# leg says it was skipped.

set -u
here=$(cd "$(dirname "$0")" && pwd)
reg=$(cd "$here/.." && pwd)
TANDEM=${TANDEM:-tandem}
LOKI=${LOKI:-}
if [ -z "$LOKI" ]; then LOKI=$(command -v loki 2>/dev/null || true); fi

work=$(mktemp -d)
gh_pid=""
reg_pid=""
roll_pid=""
cleanup() {
  [ -n "$reg_pid" ] && kill "$reg_pid" 2>/dev/null
  [ -n "$gh_pid" ] && kill "$gh_pid" 2>/dev/null
  [ -n "$roll_pid" ] && kill "$roll_pid" 2>/dev/null
  rm -rf "$work"
}
trap cleanup EXIT INT TERM

fails=0
count=0
ok() { count=$((count + 1)); printf 'ok   %s\n' "$1"; }
bad() {
  count=$((count + 1))
  fails=$((fails + 1))
  printf 'FAIL %s\n' "$1"
  if [ -n "${2:-}" ]; then printf '     %s\n' "$2"; fi
}

free_port() {
  python3 -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1])'
}

wait_for() {
  i=0
  while [ "$i" -lt 100 ]; do
    if curl -sS -o /dev/null "$1" 2>/dev/null; then return 0; fi
    i=$((i + 1))
    sleep 0.1
  done
  return 1
}

# post token tarball name version source stated-sha -> prints the HTTP status,
# leaves the response body in $work/resp.json
post() {
  python3 - "$3" "$4" "$5" "$6" "$2" "$work/body.json" <<'PY'
import base64, json, sys
name, version, source, sha, tarfile, out = sys.argv[1:7]
data = base64.b64encode(open(tarfile, "rb").read()).decode()
json.dump({"name": name, "version": version, "source": source, "sha256": sha, "tarball": data}, open(out, "w"))
PY
  if [ -n "$1" ]; then
    curl -sS -o "$work/resp.json" -w '%{http_code}' -X POST "http://127.0.0.1:$port/publish" \
      -H "Authorization: Bearer $1" -H "Content-Type: application/json" --data-binary @"$work/body.json"
  else
    curl -sS -o "$work/resp.json" -w '%{http_code}' -X POST "http://127.0.0.1:$port/publish" \
      -H "Content-Type: application/json" --data-binary @"$work/body.json"
  fi
}

# mkpackage dir name version source : package.tdm, loki.toon, src/, tests/
mkpackage() {
  rm -rf "$1"
  mkdir -p "$1/src" "$1/tests"
  printf 'name     = "%s"\nversion  = "%s"\ncompiler = "4.13.0"\nsource   = "%s"\nloki     = "loki.toon"\n' \
    "$2" "$3" "$4" > "$1/package.tdm"
  printf 'entry: src/lib.tdm\ndeps: []\ntargets[2]:\n  - name: lib\n    kind: library\n    sources[1]: src/lib.tdm\n  - name: tests\n    kind: test\n    sources[1]: tests/package.tdm\n    roots[2]: src,tests\n' \
    > "$1/loki.toon"
  printf 'export fn greet(who: string): string { return "hello " + who; }\n' > "$1/src/lib.tdm"
  printf 'import { greet } from "../src/lib.tdm";\nassert(greet("registry") === "hello registry");\n' > "$1/tests/package.tdm"
}

# ---- build and start --------------------------------------------------------

REGISTRY=${REGISTRY:-}
if [ -z "$REGISTRY" ]; then
  "$TANDEM" build "$reg/src/main.tdm" -o "$work/registry" || { echo "registry did not build" >&2; exit 1; }
  REGISTRY="$work/registry"
fi

gh_port=$(free_port)
port=$(free_port)
mkdir -p "$work/catalog/dist"
: > "$work/catalog/index.tdm"
printf '# claims\n' > "$work/catalog/claims.tdm"

python3 "$here/fake-github.py" "$gh_port" > "$work/gh.log" 2>&1 &
gh_pid=$!
"$REGISTRY" serve --root "$work/catalog" --port "$port" \
  --github-api "http://127.0.0.1:$gh_port" --public-url "http://127.0.0.1:$port" \
  > "$work/registry.log" 2>&1 &
reg_pid=$!
if ! wait_for "http://127.0.0.1:$port/health"; then
  bad "the registry did not start" "$(cat "$work/registry.log")"
  exit 1
fi
if ! wait_for "http://127.0.0.1:$gh_port/user"; then
  bad "the stand-in GitHub API did not start" "$(cat "$work/gh.log")"
  exit 1
fi

mkpackage "$work/demo" demo 0.1.0 octocat/demo
( cd "$work/demo" && tar -czf "$work/demo-0.1.0.tar.gz" package.tdm loki.toon src tests )
sha=$(sha256sum "$work/demo-0.1.0.tar.gz" | cut -d' ' -f1)

# ---- refusals: every one changes nothing -----------------------------------

code=$(post "" "$work/demo-0.1.0.tar.gz" demo 0.1.0 octocat/demo "$sha")
if [ "$code" = "401" ] && grep -q 'unauthorised' "$work/resp.json"; then
  ok "an unsigned upload is refused with 401"
else
  bad "unsigned upload gave $code" "$(cat "$work/resp.json")"
fi

code=$(post "tok-nobody" "$work/demo-0.1.0.tar.gz" demo 0.1.0 octocat/demo "$sha")
if [ "$code" = "401" ] && grep -q 'did not recognise the token' "$work/resp.json"; then
  ok "a token GitHub does not recognise is refused with 401"
else
  bad "unknown token gave $code" "$(cat "$work/resp.json")"
fi

code=$(post "tok-mallory" "$work/demo-0.1.0.tar.gz" demo 0.1.0 octocat/demo "$sha")
if [ "$code" = "403" ] && grep -q 'does not own octocat/demo' "$work/resp.json"; then
  ok "an account that does not own the source repository is refused with 403"
else
  bad "non-owner upload gave $code" "$(cat "$work/resp.json")"
fi

wrong=0000000000000000000000000000000000000000000000000000000000000000
code=$(post "tok-octocat" "$work/demo-0.1.0.tar.gz" demo 0.1.0 octocat/demo "$wrong")
if [ "$code" = "422" ] && grep -q 'sha256' "$work/resp.json" && grep -q 'mismatch' "$work/resp.json"; then
  ok "an upload whose stated sha256 is not the received bytes is refused with 422"
else
  bad "sha mismatch gave $code" "$(cat "$work/resp.json")"
fi

mkpackage "$work/other" other 0.1.0 octocat/demo
( cd "$work/other" && tar -czf "$work/other-0.1.0.tar.gz" package.tdm loki.toon src tests )
osha=$(sha256sum "$work/other-0.1.0.tar.gz" | cut -d' ' -f1)
code=$(post "tok-octocat" "$work/other-0.1.0.tar.gz" demo 0.1.0 octocat/demo "$osha")
if [ "$code" = "422" ] && grep -q "names 'other'" "$work/resp.json"; then
  ok "a tarball whose package.tdm names a different package is refused with 422"
else
  bad "wrong package name gave $code" "$(cat "$work/resp.json")"
fi

if [ -z "$(ls "$work/catalog/dist" 2>/dev/null)" ] && [ "$(grep -cv '^#' "$work/catalog/index.tdm")" = "0" ]; then
  ok "no refused upload left a tarball or an index line behind"
else
  bad "a refused upload wrote something" "$(ls "$work/catalog/dist" 2>/dev/null); $(cat "$work/catalog/index.tdm")"
fi

# ---- an authorised publish: the registry computes and records the sha256 ---

code=$(post "tok-octocat" "$work/demo-0.1.0.tar.gz" demo 0.1.0 octocat/demo "$sha")
if [ "$code" = "201" ] && grep -q "\"sha256\":\"$sha\"" "$work/resp.json"; then
  ok "the owner publishes and the registry answers 201 with the computed sha256"
else
  bad "publish gave $code" "$(cat "$work/resp.json")"
fi

if grep -q "^demo 0.1.0 http://127.0.0.1:$port/dist/demo-0.1.0.tar.gz $sha\$" "$work/catalog/index.tdm"; then
  ok "the index line records the name, version, url and computed sha256"
else
  bad "index line wrong" "$(cat "$work/catalog/index.tdm")"
fi

if [ -f "$work/catalog/dist/demo-0.1.0.tar.gz" ] \
   && [ "$(sha256sum "$work/catalog/dist/demo-0.1.0.tar.gz" | cut -d' ' -f1)" = "$sha" ]; then
  ok "the recorded tarball is the bytes that were admitted"
else
  bad "dist tarball does not hash to the recorded sha256"
fi

if grep -q '^demo octocat/demo$' "$work/catalog/claims.tdm"; then
  ok "the first verified publish records the name's claim"
else
  bad "claims ledger was not updated" "$(cat "$work/catalog/claims.tdm")"
fi

code=$(post "tok-octocat" "$work/demo-0.1.0.tar.gz" demo 0.1.0 octocat/demo "$sha")
if [ "$code" = "409" ] && grep -q 'already published' "$work/resp.json"; then
  ok "publishing the same version again is refused with 409"
else
  bad "duplicate publish gave $code" "$(cat "$work/resp.json")"
fi

printf 'taken other/repo\n' >> "$work/catalog/claims.tdm"
mkpackage "$work/taken" taken 0.1.0 octocat/taken
( cd "$work/taken" && tar -czf "$work/taken-0.1.0.tar.gz" package.tdm loki.toon src tests )
tsha=$(sha256sum "$work/taken-0.1.0.tar.gz" | cut -d' ' -f1)
code=$(post "tok-octocat" "$work/taken-0.1.0.tar.gz" taken 0.1.0 octocat/taken "$tsha")
if [ "$code" = "409" ] && grep -q 'owned by other/repo' "$work/resp.json"; then
  ok "a name claimed by another repository is refused with 409"
else
  bad "claim conflict gave $code" "$(cat "$work/resp.json")"
fi

# ---- install what was published, and run it --------------------------------

if [ -z "$LOKI" ] || [ ! -x "$LOKI" ]; then
  printf 'skip install leg: no loki binary (set LOKI or put `loki` on PATH)\n'
else
  # loki is rolling: serve a build.txt that names this binary's build so the
  # rolling check lets the commands below run.
  mkdir -p "$work/rolling"
  build_id=$("$LOKI" --version | sed -n 's/.*(build \([^)]*\)).*/\1/p')
  printf '%s\n' "$build_id" > "$work/rolling/build.txt"
  roll_port=$(free_port)
  ( cd "$work/rolling" && exec python3 -c 'import os, sys; os.closerange(3, 1024); os.execvp(sys.executable, [sys.executable, "-m", "http.server", sys.argv[1], "--bind", "127.0.0.1"])' "$roll_port" >/dev/null 2>&1 ) &
  roll_pid=$!
  wait_for "http://127.0.0.1:$roll_port/build.txt" || bad "the rolling-release fixture did not start"
  export LOKI_UPDATE_SITE="http://127.0.0.1:$roll_port"

  mkdir -p "$work/app/src"
  printf 'name = "app"\nloki = "loki.toon"\n' > "$work/app/package.tdm"
  printf 'entry: src/main.tdm\ndeps: []\ncatalog: "http://127.0.0.1:%s/index.tdm"\nrequire[1]{name,version}:\n  demo,0.1.0\n' \
    "$port" > "$work/app/loki.toon"
  printf 'import { greet } from "demo";\nprintln(greet("published"));\n' > "$work/app/src/main.tdm"

  export TANDEM="$TANDEM"
  export LOKI_HOME="$work/loki-home"
  out=$(cd "$work/app" && "$LOKI" install 2>&1)
  status=$?
  if [ "$status" -eq 0 ] && [ -f "$LOKI_HOME/store/$sha/package.tdm" ]; then
    ok "loki installs the published package from the registry's index into the store"
  else
    bad "loki install gave status $status" "$out"
  fi

  out=$(cd "$work/app" && "$LOKI" run 2>&1)
  status=$?
  if [ "$status" -eq 0 ] && printf '%s' "$out" | grep -q 'hello published'; then
    ok "the installed package builds and runs its exported function"
  else
    bad "loki run gave status $status" "$out"
  fi

  out=$(cd "$work/app" && "$LOKI" verify 2>&1)
  status=$?
  if [ "$status" -eq 0 ]; then
    ok "loki verify accepts the tree that was installed"
  else
    bad "loki verify gave status $status" "$out"
  fi

  # The recorded sha256 is the trust anchor: bytes changed after publishing
  # are refused at install.
  printf 'tampered' >> "$work/catalog/dist/demo-0.1.0.tar.gz"
  mkdir -p "$work/app2/src"
  printf 'name = "app2"\nloki = "loki.toon"\n' > "$work/app2/package.tdm"
  printf 'entry: src/main.tdm\ndeps: []\ncatalog: "http://127.0.0.1:%s/index.tdm"\n' "$port" > "$work/app2/loki.toon"
  printf 'println("app2");\n' > "$work/app2/src/main.tdm"
  # A fresh store, so loki has to fetch the tarball again and sees the change.
  out=$(cd "$work/app2" && LOKI_HOME="$work/loki-home2" "$LOKI" add demo@0.1.0 2>&1)
  status=$?
  if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q 'checksum mismatch'; then
    ok "a tarball that stopped hashing to the recorded sha256 is refused at install"
  else
    bad "tampered tarball gave status $status" "$out"
  fi
  kill "$roll_pid" 2>/dev/null
  roll_pid=""
fi

printf '\n%d case(s), %d failure(s)\n' "$count" "$fails"
[ "$fails" -eq 0 ]
