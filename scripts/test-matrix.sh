#!/bin/sh
# Package test matrix: unpack each package's latest published tarball and
# typecheck and run its own tests with the Tandem compiler. The catalog keeps
# only manifests under packages/, so the code and tests come from dist/.
#
#   sh scripts/test-matrix.sh [path/to/tandem]
#
# TANDEM names the compiler when no argument is given.

set -u
cd "$(dirname "$0")/.." || exit 1
tandem=${1:-${TANDEM:-tandem}}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM

passed=0
fails=0
for dir in packages/*/; do
  [ -d "$dir" ] || continue
  name=$(basename "$dir")
  version=$(awk -v n="$name" '$1 == n { print $2 }' index.tdm | sort -V | tail -1)
  if [ -z "$version" ]; then
    fails=$((fails + 1))
    printf 'FAIL %s is not published\n' "$name"
    continue
  fi
  tarfile="dist/$name-$version.tar.gz"
  if [ ! -f "$tarfile" ]; then
    fails=$((fails + 1))
    printf 'FAIL %s has no %s\n' "$name" "$tarfile"
    continue
  fi
  rm -rf "$work/$name"
  mkdir -p "$work/$name"
  if ! tar -xzf "$tarfile" -C "$work/$name"; then
    fails=$((fails + 1))
    printf 'FAIL %s cannot unpack %s\n' "$name" "$tarfile"
    continue
  fi
  found=0
  for file in "$work/$name"/tests/*.tdm; do
    [ -f "$file" ] || continue
    found=1
    if "$tandem" check "$file" >"$work/out" 2>&1 && "$tandem" run "$file" >"$work/out" 2>&1; then
      passed=$((passed + 1))
      printf 'ok   %s %s tests/%s\n' "$name" "$version" "$(basename "$file")"
    else
      fails=$((fails + 1))
      printf 'FAIL %s %s tests/%s\n' "$name" "$version" "$(basename "$file")"
      sed 's/^/     /' "$work/out"
    fi
  done
  if [ "$found" -eq 0 ]; then
    fails=$((fails + 1))
    printf 'FAIL %s %s has no tests\n' "$name" "$version"
  fi
done
printf '\n%d case(s), %d failure(s)\n' "$((passed + fails))" "$fails"
[ "$fails" -eq 0 ]
