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

new_repo
printf 'import { hi } from "demo/src/lib.tdm";\n' > "$work/repo/examples/bad.tdm"
if run_check "$work/repo"; then
  bad "package-prefixed path import was accepted"
elif grep -q "demo/src/lib.tdm" "$work/err"; then
  ok "a package-prefixed path import is refused and named"
else
  bad "package-prefixed path error" "$(cat "$work/out" "$work/err")"
fi

new_repo
printf 'import { hi } from "../src/lib.tdm";\n' > "$work/repo/examples/bad.tdm"
if run_check "$work/repo"; then
  bad "relative path into src was accepted"
elif grep -q "must be a bare package name" "$work/err"; then
  ok "a relative path into src/ in an example is refused"
else
  bad "relative src path error" "$(cat "$work/out" "$work/err")"
fi

new_repo
printf '```tandem\nimport { hi } from "../demo/src/lib.tdm";\n```\n' > "$work/repo/docs/guide.md"
if run_check "$work/repo"; then
  bad "docs path import was accepted"
elif grep -q "docs/guide.md" "$work/err"; then
  ok "a path import in docs is refused with its file"
else
  bad "docs path error" "$(cat "$work/out" "$work/err")"
fi

new_repo
printf 'name = "demo"\nentry = "src/gone.tdm"\ndeps = []\n' > "$work/repo/package.tdm"
if run_check "$work/repo"; then
  bad "missing entry was accepted"
elif grep -q "does not exist" "$work/err"; then
  ok "a package entry that does not exist is refused"
else
  bad "missing entry error" "$(cat "$work/out" "$work/err")"
fi

new_repo
printf 'name = "demo"\ndeps = []\n' > "$work/repo/package.tdm"
if run_check "$work/repo"; then
  bad "manifest without entry was accepted"
elif grep -q "no entry key" "$work/err"; then
  ok "a manifest without an entry key is refused"
else
  bad "no entry key error" "$(cat "$work/out" "$work/err")"
fi

