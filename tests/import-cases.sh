#!/bin/sh
# Offline cases for scripts/check-imports.py: throwaway package trees for the
# entry check, the docs/examples import scan, and the failures each must catch.

set -u
here=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM

fails=0
count=0
ok() { count=$((count + 1)); printf 'ok   %s\n' "$1"; }
bad() {
  count=$((count + 1))
  fails=$((fails + 1))
  printf 'FAIL %s\n' "$1"
  if [ -n "${2:-}" ]; then printf '     %s\n' "$2"; fi
}

new_repo() {
  rm -rf "$work/repo"
  mkdir -p "$work/repo/src" "$work/repo/docs" "$work/repo/examples"
  printf 'name = "demo"\nentry = "src/lib.tdm"\ndeps = []\n' > "$work/repo/package.tdm"
  printf 'export fn hi(): string { return "hi"; }\n' > "$work/repo/src/lib.tdm"
  printf '# demo\n\n```tandem\nimport { hi } from "demo";\n```\n' > "$work/repo/README.md"
}

run_check() {
  python3 "$here/scripts/check-imports.py" "$1" >"$work/out" 2>"$work/err"
}

new_repo
if run_check "$work/repo"; then
  ok "a bare package import and a resolving entry pass"
else
  bad "good fixture" "$(cat "$work/out" "$work/err")"
fi

printf 'import { all } from "./commands/all.tdm";\n' > "$work/repo/examples/app.tdm"
if run_check "$work/repo"; then
  ok "a user-module relative import in an example is not a package path"
else
  bad "user module fixture" "$(cat "$work/out" "$work/err")"
fi

