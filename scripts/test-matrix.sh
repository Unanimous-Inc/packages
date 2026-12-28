#!/bin/sh
# Package test matrix: typecheck and run every package's own tests and
# examples with the Tandem compiler.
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
  for kind in tests examples; do
    for file in "$dir$kind"/*.tdm; do
      [ -f "$file" ] || continue
      run_file=$file
      if [ "$kind" = "examples" ]; then
        rm -rf "$work/stage"
        mkdir -p "$work/stage"
        cp -R "$dir" "$work/stage/$name"
        run_file="$work/stage/$name-$(basename "$file")"
        cp "$file" "$run_file"
      fi
      if "$tandem" check "$run_file" >"$work/out" 2>&1 && "$tandem" run "$run_file" >"$work/out" 2>&1; then
        passed=$((passed + 1))
        printf 'ok   %s %s/%s\n' "$name" "$kind" "$(basename "$file")"
      else
        fails=$((fails + 1))
        printf 'FAIL %s %s/%s\n' "$name" "$kind" "$(basename "$file")"
        sed 's/^/     /' "$work/out"
      fi
    done
  done
done
printf '\n%d case(s), %d failure(s)\n' "$((passed + fails))" "$fails"
[ "$fails" -eq 0 ]
