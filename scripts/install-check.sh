#!/bin/sh
# Check that a clean `loki install` works for published packages: serve this
# catalog's index, claims and tarballs over http on 127.0.0.1, then for each
# name build a throwaway project that requires it, run `loki install` and
# `loki build`, and report what each install did.
#
#   sh scripts/install-check.sh crush hel spoke
#
# With no names it checks the packages listed in scripts/install-check-names.txt.
#
# Environment:
#   LOKI  the loki binary (default: loki on the PATH)
#   TANDEM  the tandem compiler loki builds with (default: tandem on the PATH)

set -u
here=$(cd "$(dirname "$0")/.." && pwd)
loki=${LOKI:-loki}

if [ "$#" -eq 0 ] && [ -f "$here/scripts/install-check-names.txt" ]; then
  names=$(grep -v '^[[:space:]]*#' "$here/scripts/install-check-names.txt" | tr '\n' ' ')
  # shellcheck disable=SC2086
  set -- $names
fi
if [ "$#" -eq 0 ]; then
  echo "usage: sh scripts/install-check.sh <name> [<name>...]" >&2
  exit 2
fi
if ! command -v "$loki" >/dev/null 2>&1; then
  echo "install-check: no loki at '$loki'; set LOKI to the loki binary" >&2
  exit 2
fi

fails=0
count=0
ok() { count=$((count + 1)); printf 'ok   %s\n' "$1"; }
bad() { count=$((count + 1)); fails=$((fails + 1)); printf 'FAIL %s\n' "$1"; }

tmp=$(mktemp -d)
server=""
cleanup() {
  if [ -n "$server" ]; then kill "$server" 2>/dev/null; fi
  rm -rf "$tmp"
}
trap cleanup EXIT INT TERM

port=$(python3 -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1]); s.close()')

mkdir -p "$tmp/catalog"
cp "$here/index.tdm" "$here/claims.tdm" "$tmp/catalog/"
cp -R "$here/dist" "$tmp/catalog/dist"
sed -i -E \
  -e "s#https://raw.githubusercontent.com/[^/]+/[^/]+/main/dist/#http://127.0.0.1:$port/dist/#" \
  -e "s#https://github.com/[^/]+/[^/]+/releases/download/[^/]+/#http://127.0.0.1:$port/dist/#" \
  "$tmp/catalog/index.tdm"

( cd "$tmp/catalog" && exec python3 -m http.server "$port" --bind 127.0.0.1 >/dev/null 2>&1 ) &
server=$!

served=1
tries=0
while [ "$tries" -lt 50 ]; do
  if python3 -c "import urllib.request; urllib.request.urlopen('http://127.0.0.1:$port/index.tdm').read()" 2>/dev/null; then
    served=0
    break
  fi
  tries=$((tries + 1))
  sleep 0.1
done
if [ "$served" -ne 0 ]; then
  echo "install-check: could not serve the catalog on 127.0.0.1:$port" >&2
  exit 2
fi

for name in "$@"; do
  version=$(awk -v n="$name" '$1 == n { print $2 }' "$here/index.tdm" | sort -V | tail -1)
  if [ -z "$version" ]; then
    bad "$name: index.tdm publishes no version"
    continue
  fi
  proj="$tmp/proj-$name"
  mkdir -p "$proj/src"
  printf 'name     = "probe-%s"\nversion  = "0.1.0"\nloki     = "loki.toon"\n' "$name" > "$proj/package.tdm"
  {
    printf 'entry: src/main.tdm\n'
    printf 'catalog: http://127.0.0.1:%s/index.tdm\n' "$port"
    printf 'deps: []\n'
    printf 'require[1]{name,version}:\n'
    printf '  %s,%s\n' "$name" "$version"
  } > "$proj/loki.toon"
  printf 'export fn main(): number { return 0; }\n' > "$proj/src/main.tdm"
  if ! out=$(cd "$proj" && "$loki" install 2>&1); then
    bad "$name $version: loki install failed" 
    printf '%s\n' "$out" | tail -3 | sed 's/^/     /'
    continue
  fi
  if ! printf '%s' "$out" | grep -q "Wrote loki.lock"; then
    bad "$name $version: loki install wrote no lock"
    printf '%s\n' "$out" | tail -3 | sed 's/^/     /'
    continue
  fi
  if ! out=$(cd "$proj" && "$loki" build 2>&1); then
    bad "$name $version: loki build failed"
    printf '%s\n' "$out" | tail -3 | sed 's/^/     /'
    continue
  fi
  apps=$(ls "$proj/.loki/apps" 2>/dev/null | tr '\n' ' ')
  ok "$name $version installs and builds${apps:+ (apps: $apps)}"
done

printf '\n%d case(s), %d failure(s)\n' "$count" "$fails"
[ "$fails" -eq 0 ]
