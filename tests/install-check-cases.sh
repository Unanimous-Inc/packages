#!/bin/sh
# Offline cases for scripts/install-check.sh: a stub `loki` that answers
# install and build, so the harness is tested without a compiler.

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

mkdir -p "$work/bin"
cat > "$work/bin/loki" <<'STUB'
#!/bin/sh
cmd=$1
name=$(sed -n 's/^  \([a-z0-9_-]*\),.*/\1/p' loki.toon | head -1)
case "$cmd" in
  install)
    if [ "${STUB_FAIL_INSTALL:-}" = "$name" ]; then echo "loki: install bounced" >&2; exit 1; fi
    printf 'loki.lock\n' > loki.lock
    mkdir -p ".loki/apps/$name"
    echo "     Wrote loki.lock: 0 path dependency(ies), 1 locked package(s)"
    ;;
  build)
    if [ "${STUB_FAIL_BUILD:-}" = "$name" ]; then echo "loki: build broke" >&2; exit 1; fi
    echo "     Finished dev"
    ;;
  *) exit 1 ;;
esac
STUB
chmod +x "$work/bin/loki"

run() {
  out=$( cd "$here" && LOKI="$work/bin/loki" sh scripts/install-check.sh "$@" 2>&1 )
  status=$?
}

run crush
if [ "$status" -eq 0 ] && printf '%s' "$out" | grep -q 'ok   crush 0.2.0 installs and builds'; then
  ok "a published package with a working loki installs and builds"
else
  bad "published package gave status $status" "$out"
fi

run ghost
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q 'FAIL ghost: index.tdm publishes no version'; then
  ok "an unpublished name fails"
else
  bad "unpublished name gave status $status" "$out"
fi

STUB_FAIL_INSTALL=crush run crush
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q 'FAIL crush 0.2.0: loki install failed'; then
  ok "a failing loki install is reported"
else
  bad "failing install gave status $status" "$out"
fi

STUB_FAIL_BUILD=crush run crush
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q 'FAIL crush 0.2.0: loki build failed'; then
  ok "a failing loki build is reported"
else
  bad "failing build gave status $status" "$out"
fi

out=$( cd "$here" && LOKI="$work/bin/loki" sh scripts/install-check.sh 2>&1 )
status=$?
if [ "$status" -eq 0 ] && printf '%s' "$out" | grep -q 'ok   crush 0.2.0 installs and builds'; then
  ok "no names checks every name in scripts/install-check-names.txt"
else
  bad "no-argument run gave status $status" "$out"
fi

mkdir -p "$work/lonely/scripts"
cp "$here/scripts/install-check.sh" "$work/lonely/scripts/install-check.sh"
out=$( cd "$work/lonely" && LOKI="$work/bin/loki" sh scripts/install-check.sh 2>&1 )
status=$?
if [ "$status" -eq 2 ] && printf '%s' "$out" | grep -q 'usage:'; then
  ok "no names and no names file prints the usage and exits 2"
else
  bad "empty names gave status $status" "$out"
fi

out=$( cd "$here" && LOKI="$work/bin/missing-loki" sh scripts/install-check.sh crush 2>&1 )
status=$?
if [ "$status" -eq 2 ] && printf '%s' "$out" | grep -q 'no loki at'; then
  ok "a missing loki binary is reported"
else
  bad "missing loki gave status $status" "$out"
fi

printf '\n%d case(s), %d failure(s)\n' "$count" "$fails"
[ "$fails" -eq 0 ]
