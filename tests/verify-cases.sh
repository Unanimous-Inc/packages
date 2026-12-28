#!/bin/sh
# Offline cases for scripts/verify.sh: a throwaway catalog and a stub `gh`.
#
#   sh tests/verify-cases.sh
#
# The stub reads GH_PUBLIC (logins that are public members of Unanimous-Inc),
# GH_APPROVALS (logins that left /transfer approve or an approving review) and
# GH_COLLAB (login=permission pairs on Unanimous-Inc/packages).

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
cat > "$work/bin/gh" <<'GH'
#!/bin/sh
[ "$1" = "api" ] || exit 1
shift
path=""
for a in "$@"; do
  case "$a" in
    repos/* | orgs/*) path=$a ;;
  esac
done
case "$path" in
  orgs/Unanimous-Inc/members/*) exit 1 ;;
  orgs/Unanimous-Inc/public_members/*)
    who=${path##*/}
    case " ${GH_PUBLIC:-} " in
      *" $who "*) exit 0 ;;
    esac
    exit 1
    ;;
  repos/*/collaborators/*/permission)
    rest=${path#repos/}
    rest=${rest#*/collaborators/}
    who=${rest%%/*}
    for pair in ${GH_COLLAB:-}; do
      login=${pair%%=*}
      perm=${pair#*=}
      if [ "$login" = "$who" ]; then printf '%s\n' "$perm"; exit 0; fi
    done
    exit 1
    ;;
  repos/Unanimous-Inc/packages/issues/*/comments | repos/Unanimous-Inc/packages/pulls/*/reviews)
    for who in ${GH_APPROVALS:-}; do printf '%s\n' "$who"; done
    exit 0
    ;;
esac
exit 1
GH
chmod +x "$work/bin/gh"

base_state() {
  rm -rf "$work/cat" "$work/src" "$work/gh.env"
  mkdir -p "$work/cat/dist" "$work/cat/scripts" "$work/cat/packages/demo/src" "$work/src/src"
  cp "$here/scripts/verify.sh" "$work/cat/scripts/verify.sh"
  printf 'name = "demo"\nversion = "0.1.0"\nsource = "Unanimous-Inc/packages"\nloki = "loki.toon"\n' > "$work/src/package.tdm"
  printf 'entry: src/lib.tdm\ndeps: []\ntargets[1]:\n  - name: lib\n    kind: library\n    sources[1]: src/lib.tdm\n' > "$work/src/loki.toon"
  printf 'export fn x(): number { return 2; }\n' > "$work/src/src/lib.tdm"
  cp "$work/src/package.tdm" "$work/cat/packages/demo/package.tdm"
  cp "$work/src/loki.toon" "$work/cat/packages/demo/loki.toon"
  printf 'export fn x(): number { return 2; }\n' > "$work/cat/packages/demo/src/lib.tdm"
  ( cd "$work/src" && tar -czf "$work/cat/dist/demo-0.1.0.tar.gz" package.tdm loki.toon src )
  sha=$(sha256sum "$work/cat/dist/demo-0.1.0.tar.gz" | cut -d' ' -f1)
  printf 'demo 0.1.0 https://raw.githubusercontent.com/Unanimous-Inc/packages/main/dist/demo-0.1.0.tar.gz %s\n' "$sha" > "$work/cat/index.tdm"
  printf '# claims\ndemo Unanimous-Inc/packages\n' > "$work/cat/claims.tdm"
  ( cd "$work/cat" && git init -q && git add -A \
    && git -c user.name=cases -c user.email=cases@example.invalid commit -qm base )
  BASE=$(cd "$work/cat" && git rev-parse HEAD)
  HEAD=$BASE
}

publish_version() { # name version source
  rm -rf "$work/src"
  mkdir -p "$work/src/src" "$work/cat/packages/$1/src"
  printf 'name = "%s"\nversion = "%s"\nsource = "%s"\nloki = "loki.toon"\n' "$1" "$2" "$3" > "$work/src/package.tdm"
  printf 'entry: src/lib.tdm\ndeps: []\n' > "$work/src/loki.toon"
  printf 'export fn x(): number { return 2; }\n' > "$work/src/src/lib.tdm"
  cp "$work/src/package.tdm" "$work/cat/packages/$1/package.tdm"
  cp "$work/src/loki.toon" "$work/cat/packages/$1/loki.toon"
  printf 'export fn x(): number { return 2; }\n' > "$work/cat/packages/$1/src/lib.tdm"
  ( cd "$work/src" && tar -czf "$work/cat/dist/$1-$2.tar.gz" package.tdm loki.toon src )
  sha=$(sha256sum "$work/cat/dist/$1-$2.tar.gz" | cut -d' ' -f1)
  printf '%s %s https://raw.githubusercontent.com/Unanimous-Inc/packages/main/dist/%s-%s.tar.gz %s\n' "$1" "$2" "$1" "$2" "$sha" >> "$work/cat/index.tdm"
}

commit_head() {
  ( cd "$work/cat" && git add -A \
    && git -c user.name=cases -c user.email=cases@example.invalid commit -qm head )
  HEAD=$(cd "$work/cat" && git rev-parse HEAD)
}

# Rebuild the demo 0.1.0 tarball from $work/src with the given tar members and
# update its index line to the new sha256.
rebuild_demo_tar() {
  ( cd "$work/src" && tar -czf "$work/cat/dist/demo-0.1.0.tar.gz" "$@" )
  sha=$(sha256sum "$work/cat/dist/demo-0.1.0.tar.gz" | cut -d' ' -f1)
  sed -i "s|^demo 0.1.0 .*|demo 0.1.0 https://raw.githubusercontent.com/Unanimous-Inc/packages/main/dist/demo-0.1.0.tar.gz $sha|" "$work/cat/index.tdm"
}

# Make the in-repo package tree match $work/src, so a case about the tarball is
# not also a case about a tarball that drifted from its tree.
sync_tree() {
  rm -rf "$work/cat/packages/demo/src" "$work/cat/packages/demo/tests"
  mkdir -p "$work/cat/packages/demo"
  cp "$work/src/package.tdm" "$work/cat/packages/demo/package.tdm"
  cp "$work/src/loki.toon" "$work/cat/packages/demo/loki.toon"
  if [ -d "$work/src/src" ]; then cp -r "$work/src/src" "$work/cat/packages/demo/src"; fi
  if [ -d "$work/src/tests" ]; then cp -r "$work/src/tests" "$work/cat/packages/demo/tests"; fi
}

# Rebuild the demo tarball from the in-repo tree, for a case that edits the tree
# and leaves the tarball to match it.
rebuild_demo_tar_from_tree() {
  ( cd "$work/cat/packages/demo" && tar -czf "$work/cat/dist/demo-0.1.0.tar.gz" package.tdm loki.toon src )
  sha=$(sha256sum "$work/cat/dist/demo-0.1.0.tar.gz" | cut -d' ' -f1)
  sed -i "s|^demo 0.1.0 .*|demo 0.1.0 https://raw.githubusercontent.com/Unanimous-Inc/packages/main/dist/demo-0.1.0.tar.gz $sha|" "$work/cat/index.tdm"
}

run() { # author
  out=$(cd "$work/cat" && PATH="$work/bin:$PATH" BASE_SHA="$BASE" HEAD_SHA="$HEAD" AUTHOR="$1" PR_NUMBER=1 sh scripts/verify.sh 2>&1)
  status=$?
}

# 1. the seeded catalog passes unchanged
base_state
run octocat
if [ "$status" -eq 0 ]; then ok "an unchanged catalog passes"; else bad "unchanged catalog failed" "$out"; fi

# 2. the source owner publishes a new name
base_state
publish_version extra 0.1.0 octocat/extra
printf 'extra octocat/extra\n' >> "$work/cat/claims.tdm"
commit_head
run octocat
if [ "$status" -eq 0 ] && printf '%s' "$out" | grep -q 'author octocat is the source owner account octocat'; then
  ok "the owner of a new name publishes it"
else
  bad "owner publish gave status $status" "$out"
fi

# 3. a stranger claiming the same name fails
run stranger
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q 'author stranger does not own octocat/extra'; then
  ok "a stranger publishing a name they do not own fails"
else
  bad "stranger publish gave status $status" "$out"
fi

# 4. a hash that does not match the committed bytes fails
base_state
publish_version extra 0.1.0 octocat/extra
printf 'extra octocat/extra\n' >> "$work/cat/claims.tdm"
zeroes=0000000000000000000000000000000000000000000000000000000000000000
sed -i "s|^extra 0.1.0 .*|extra 0.1.0 https://raw.githubusercontent.com/Unanimous-Inc/packages/main/dist/extra-0.1.0.tar.gz $zeroes|" "$work/cat/index.tdm"
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q 'sha256 mismatch for extra 0.1.0'; then
  ok "a tarball whose sha256 differs from the index line fails"
else
  bad "hash mismatch gave status $status" "$out"
fi

# 5. an organisation member publishes for an organisation-owned repository
base_state
publish_version extra 0.1.0 Unanimous-Inc/spoke
printf 'extra Unanimous-Inc/spoke\n' >> "$work/cat/claims.tdm"
commit_head
GH_PUBLIC=theo
export GH_PUBLIC
run theo
if [ "$status" -eq 0 ] && printf '%s' "$out" | grep -q 'is a public member of Unanimous-Inc'; then
  ok "a public member of the owning organisation publishes"
else
  bad "org public member gave status $status" "$out"
fi
run stranger
if [ "$status" -eq 1 ]; then ok "a non-member of the owning organisation fails"; else bad "non-member gave status $status" "$out"; fi
unset GH_PUBLIC
GH_COLLAB="helper=write"
export GH_COLLAB
run helper
if [ "$status" -eq 0 ] && printf '%s' "$out" | grep -q 'has write permission on Unanimous-Inc/spoke'; then
  ok "a collaborator with write permission publishes"
else
  bad "collaborator gave status $status" "$out"
fi
unset GH_COLLAB

# 6. moving a claim needs the current owner's approval
base_state
publish_version demo 0.2.0 other/repo
sed -i 's|^demo Unanimous-Inc/packages$|demo other/repo|' "$work/cat/claims.tdm"
sed -i 's|^demo Unanimous-Inc/packages$|demo other/repo|' "$work/cat/packages/demo/package.tdm"
commit_head
run other
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q 'moves demo from Unanimous-Inc/packages to other/repo'; then
  ok "moving a claim without the current owner's approval fails"
else
  bad "unapproved transfer gave status $status" "$out"
fi
GH_APPROVALS=theo
GH_PUBLIC=theo
export GH_APPROVALS GH_PUBLIC
run other
if [ "$status" -eq 0 ] && printf '%s' "$out" | grep -q 'transfer of demo from Unanimous-Inc/packages to other/repo approved'; then
  ok "a transfer approved by the current owner passes"
else
  bad "approved transfer gave status $status" "$out"
fi
unset GH_APPROVALS GH_PUBLIC

# 7. a name with no claim fails
base_state
publish_version extra 0.1.0 octocat/extra
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q 'claims.tdm has no line for extra'; then
  ok "an index line with no claim fails"
else
  bad "missing claim gave status $status" "$out"
fi

# 8. a duplicate name and version fails
base_state
head_sha=$(head -1 "$work/cat/index.tdm")
printf '%s\n' "$head_sha" >> "$work/cat/index.tdm"
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q 'lists the same name and version twice'; then
  ok "a duplicate name/version fails"
else
  bad "duplicate version gave status $status" "$out"
fi

# 9. a package name that is not lowercase letters, digits, '.', '_' or '-' fails
base_state
sed -i 's|^demo 0.1.0 |Demo 0.1.0 |' "$work/cat/index.tdm"
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q "index.tdm: 'Demo' is not a package name"; then
  ok "a malformed package name in index.tdm fails"
else
  bad "malformed index name gave status $status" "$out"
fi

# 10. a version that is not X.Y.Z fails
base_state
sed -i 's|^demo 0.1.0 |demo 0.1 |' "$work/cat/index.tdm"
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q "index.tdm: demo version '0.1' is not X.Y.Z"; then
  ok "a malformed version in index.tdm fails"
else
  bad "malformed version gave status $status" "$out"
fi

# 11. a claim whose name is not a package name fails
base_state
printf 'Bad Unanimous-Inc/packages\n' >> "$work/cat/claims.tdm"
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q "claims.tdm: 'Bad' is not a package name"; then
  ok "a malformed package name in claims.tdm fails"
else
  bad "malformed claim name gave status $status" "$out"
fi

# 12. a claim whose source is not owner/repo fails
base_state
printf 'extra not-a-slug\n' >> "$work/cat/claims.tdm"
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q "claims.tdm: extra names 'not-a-slug', which is not owner/repo"; then
  ok "a claim source that is not owner/repo fails"
else
  bad "malformed claim source gave status $status" "$out"
fi

# 13. the same name claimed twice fails
base_state
printf 'demo Unanimous-Inc/packages\n' >> "$work/cat/claims.tdm"
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q 'claims.tdm claims the same name twice: demo'; then
  ok "a duplicate claim fails"
else
  bad "duplicate claim gave status $status" "$out"
fi

# 14. an index URL that is not https fails
base_state
sed -i 's|https://raw.githubusercontent.com|http://raw.githubusercontent.com|' "$work/cat/index.tdm"
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q "url 'http://raw.githubusercontent.com/Unanimous-Inc/packages/main/dist/demo-0.1.0.tar.gz' is not https://"; then
  ok "an index URL that is not https fails"
else
  bad "http index URL gave status $status" "$out"
fi

# 15. an index URL that names a different tarball fails
base_state
sed -i 's|dist/demo-0.1.0.tar.gz|dist/other-0.1.0.tar.gz|' "$work/cat/index.tdm"
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q "url 'https://raw.githubusercontent.com/Unanimous-Inc/packages/main/dist/other-0.1.0.tar.gz' is not https://"; then
  ok "an index URL naming a different tarball fails"
else
  bad "wrong tarball URL gave status $status" "$out"
fi

# 16. an index URL on a foreign host fails
base_state
sed -i 's|raw.githubusercontent.com/Unanimous-Inc/packages|example.com/Unanimous-Inc/packages|' "$work/cat/index.tdm"
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q "url 'https://example.com/Unanimous-Inc/packages/main/dist/demo-0.1.0.tar.gz' is not https://"; then
  ok "an index URL on a foreign host fails"
else
  bad "foreign host URL gave status $status" "$out"
fi

# 17. a release-asset URL for the catalog passes
base_state
sed -i 's|https://raw.githubusercontent.com/Unanimous-Inc/packages/main/dist/demo-0.1.0.tar.gz|https://github.com/Unanimous-Inc/packages/releases/download/demo-0.1.0/demo-0.1.0.tar.gz|' "$work/cat/index.tdm"
commit_head
run octocat
if [ "$status" -eq 0 ]; then
  ok "a release-asset URL for the catalog passes"
else
  bad "release-asset URL gave status $status" "$out"
fi

# 18. a tarball with a file outside package.tdm, loki.toon, src/ and tests/ fails
base_state
printf 'notes\n' > "$work/src/README.md"
rebuild_demo_tar package.tdm loki.toon src README.md
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q "names 'README.md'; a package tarball holds only package.tdm, loki.toon, src/ and tests/"; then
  ok "a tarball with an extra top-level file fails"
else
  bad "extra tarball file gave status $status" "$out"
fi

# 19. a tarball naming a path outside the package directory fails
base_state
rebuild_demo_tar package.tdm loki.toon src --transform='s|^src/|../src/|'
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q 'a path outside the package directory'; then
  ok "a tarball naming a path outside the package directory fails"
else
  bad "escaping tarball path gave status $status" "$out"
fi

# 20. a file that is not a gzip tarball fails
base_state
printf 'not a tarball\n' > "$work/cat/dist/demo-0.1.0.tar.gz"
sha=$(sha256sum "$work/cat/dist/demo-0.1.0.tar.gz" | cut -d' ' -f1)
sed -i "s|^demo 0.1.0 .*|demo 0.1.0 https://raw.githubusercontent.com/Unanimous-Inc/packages/main/dist/demo-0.1.0.tar.gz $sha|" "$work/cat/index.tdm"
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q 'is not a readable gzip tarball'; then
  ok "a file that is not a gzip tarball fails"
else
  bad "non-gzip tarball gave status $status" "$out"
fi

# 21. a tarball with no package.tdm fails
base_state
rebuild_demo_tar loki.toon src
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q 'has no package.tdm at its top level'; then
  ok "a tarball with no package.tdm fails"
else
  bad "tarball without package.tdm gave status $status" "$out"
fi

# 22. a tarball whose package.tdm names a different package fails
base_state
sed -i 's|name = "demo"|name = "other"|' "$work/src/package.tdm"
rebuild_demo_tar package.tdm loki.toon src
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q "package.tdm names 'other', not demo"; then
  ok "a tarball whose package.tdm names a different package fails"
else
  bad "tarball name mismatch gave status $status" "$out"
fi

# 23. a tarball naming an absolute path fails
base_state
( cd "$work/src" && tar -czPf "$work/cat/dist/demo-0.1.0.tar.gz" package.tdm loki.toon src --transform='s|^src/|/src/|' )
sha=$(sha256sum "$work/cat/dist/demo-0.1.0.tar.gz" | cut -d' ' -f1)
sed -i "s|^demo 0.1.0 .*|demo 0.1.0 https://raw.githubusercontent.com/Unanimous-Inc/packages/main/dist/demo-0.1.0.tar.gz $sha|" "$work/cat/index.tdm"
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q 'a path outside the package directory'; then
  ok "a tarball naming an absolute path fails"
else
  bad "absolute tarball path gave status $status" "$out"
fi

# 24. a tarball containing a symlink fails
base_state
ln -s /etc/passwd "$work/src/src/link.tdm"
rebuild_demo_tar package.tdm loki.toon src
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q 'contains a link or special file'; then
  ok "a tarball containing a symlink fails"
else
  bad "symlink tarball gave status $status" "$out"
fi

# 25. a tarball containing a hard link fails
base_state
ln "$work/src/src/lib.tdm" "$work/src/src/hard.tdm"
rebuild_demo_tar package.tdm loki.toon src
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q 'contains a link or special file'; then
  ok "a tarball containing a hard link fails"
else
  bad "hard link tarball gave status $status" "$out"
fi

# 26. a tarball whose package.tdm declares no entry fails
base_state
sed -i '/^entry:/d' "$work/src/loki.toon"
rebuild_demo_tar package.tdm loki.toon src
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q "declares no entry"; then
  ok "a tarball whose package.tdm declares no entry fails"
else
  bad "tarball without entry gave status $status" "$out"
fi

# 27. a tarball whose package.tdm entry is not in the tarball fails
base_state
sed -i 's|^entry: src/lib.tdm|entry: src/missing.tdm|' "$work/src/loki.toon"
rebuild_demo_tar package.tdm loki.toon src
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q "names entry 'src/missing.tdm', which is not a file in the tarball"; then
  ok "a tarball whose entry file is missing fails"
else
  bad "missing entry file gave status $status" "$out"
fi

# 28. a tarball whose package.tdm entry names a directory fails
base_state
sed -i 's|^entry: src/lib.tdm|entry: src/|' "$work/src/loki.toon"
rebuild_demo_tar package.tdm loki.toon src
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q "names entry 'src/', which is not a file in the tarball"; then
  ok "a tarball whose entry names a directory fails"
else
  bad "directory entry gave status $status" "$out"
fi

# 29. a tarball whose package.tdm source is not owner/repo fails
base_state
sed -i 's|^source = "Unanimous-Inc/packages"|source = "not-a-slug"|' "$work/src/package.tdm"
rebuild_demo_tar package.tdm loki.toon src
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q "names source 'not-a-slug', which is not owner/repo"; then
  ok "a tarball whose source is not owner/repo fails"
else
  bad "malformed tarball source gave status $status" "$out"
fi

# 30. a seeded tarball with no source passes the static check
base_state
sed -i '/^source /d' "$work/src/package.tdm"
rebuild_demo_tar package.tdm loki.toon src
rm -rf "$work/cat/packages/demo"
commit_head
run octocat
if [ "$status" -eq 0 ]; then
  ok "a seeded tarball with no source passes the static check"
else
  bad "sourceless seeded tarball gave status $status" "$out"
fi

# 31. a new publish whose tarball declares no source fails
base_state
publish_version extra 0.1.0 octocat/extra
printf 'extra octocat/extra\n' >> "$work/cat/claims.tdm"
sed -i '/^source /d' "$work/src/package.tdm"
( cd "$work/src" && tar -czf "$work/cat/dist/extra-0.1.0.tar.gz" package.tdm loki.toon src )
sha=$(sha256sum "$work/cat/dist/extra-0.1.0.tar.gz" | cut -d' ' -f1)
sed -i "s|^extra 0.1.0 .*|extra 0.1.0 https://raw.githubusercontent.com/Unanimous-Inc/packages/main/dist/extra-0.1.0.tar.gz $sha|" "$work/cat/index.tdm"
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q "publishes extra 0.1.0 but its tarball's package.tdm declares no source"; then
  ok "a new publish whose tarball declares no source fails"
else
  bad "new publish without source gave status $status" "$out"
fi

# 32. a new publish whose tarball source differs from the claim fails
base_state
publish_version extra 0.1.0 octocat/extra
printf 'extra octocat/extra\n' >> "$work/cat/claims.tdm"
sed -i 's|^source = "octocat/extra"|source = "other/repo"|' "$work/src/package.tdm"
( cd "$work/src" && tar -czf "$work/cat/dist/extra-0.1.0.tar.gz" package.tdm loki.toon src )
sha=$(sha256sum "$work/cat/dist/extra-0.1.0.tar.gz" | cut -d' ' -f1)
sed -i "s|^extra 0.1.0 .*|extra 0.1.0 https://raw.githubusercontent.com/Unanimous-Inc/packages/main/dist/extra-0.1.0.tar.gz $sha|" "$work/cat/index.tdm"
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q 'publishes extra 0.1.0 with source other/repo, but claims.tdm gives extra to octocat/extra'; then
  ok "a new publish whose tarball source differs from the claim fails"
else
  bad "new publish source mismatch gave status $status" "$out"
fi

# 33. an in-repo manifest with no source fails
base_state
sed -i '/^source /d' "$work/cat/packages/demo/package.tdm"
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q 'packages/demo/package.tdm declares no source'; then
  ok "an in-repo manifest with no source fails"
else
  bad "in-repo manifest without source gave status $status" "$out"
fi

# 34. an in-repo manifest whose name differs from its directory fails
base_state
sed -i 's|^name = "demo"|name = "other"|' "$work/cat/packages/demo/package.tdm"
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q 'names other, but it lives in packages/demo'; then
  ok "an in-repo manifest whose name differs from its directory fails"
else
  bad "in-repo manifest name mismatch gave status $status" "$out"
fi

# 35. an in-repo manifest whose entry file is missing fails
base_state
sed -i 's|^entry: src/lib.tdm|entry: src/missing.tdm|' "$work/cat/packages/demo/loki.toon"
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q 'names entry src/missing.tdm, which is not a file in packages/demo'; then
  ok "an in-repo manifest whose entry file is missing fails"
else
  bad "in-repo missing entry gave status $status" "$out"
fi

# 36. an in-repo manifest whose source differs from the claim fails
base_state
sed -i 's|^source = "Unanimous-Inc/packages"|source = "other/repo"|' "$work/cat/packages/demo/package.tdm"
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q 'names source other/repo, but claims.tdm gives demo to Unanimous-Inc/packages'; then
  ok "an in-repo manifest whose source differs from the claim fails"
else
  bad "in-repo source mismatch gave status $status" "$out"
fi

# 37. an in-repo manifest whose name has no claim fails
base_state
sed -i '/^demo /d' "$work/cat/claims.tdm"
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q 'claims.tdm has no line for demo'; then
  ok "an in-repo manifest whose name has no claim fails"
else
  bad "in-repo manifest without claim gave status $status" "$out"
fi

# 38. an in-repo manifest whose entry differs from the latest tarball fails
base_state
sed -i 's|^entry: src/lib.tdm|entry: src/other.tdm|' "$work/cat/packages/demo/loki.toon"
printf 'export fn y(): number { return 3; }\n' > "$work/cat/packages/demo/src/other.tdm"
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q "names entry src/other.tdm, but the latest tarball dist/demo-0.1.0.tar.gz names 'src/lib.tdm'"; then
  ok "an in-repo manifest whose entry differs from the latest tarball fails"
else
  bad "in-repo entry drift gave status $status" "$out"
fi

# 39. an in-repo manifest whose source differs from the latest tarball fails
base_state
sed -i 's|^source = "Unanimous-Inc/packages"|source = "other/repo"|' "$work/cat/packages/demo/package.tdm"
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q "names source other/repo, but the latest tarball dist/demo-0.1.0.tar.gz names 'Unanimous-Inc/packages'"; then
  ok "an in-repo manifest whose source differs from the latest tarball fails"
else
  bad "in-repo source drift gave status $status" "$out"
fi

# 40. a tarball with a top-level loki.toon passes the layout check
base_state
printf 'entry: src/lib.tdm\n' > "$work/src/loki.toon"
rebuild_demo_tar package.tdm loki.toon src
sync_tree
commit_head
run octocat
if [ "$status" -eq 0 ]; then
  ok "a tarball with a top-level loki.toon passes the layout check"
else
  bad "loki.toon tarball gave status $status" "$out"
fi

# 41. a tarball whose entry is declared in loki.toon passes
base_state
sed -i '/^entry:/d' "$work/src/loki.toon"
printf 'entry: src/lib.tdm\n' > "$work/src/loki.toon"
rebuild_demo_tar package.tdm loki.toon src
sync_tree
commit_head
run octocat
if [ "$status" -eq 0 ]; then
  ok "a tarball whose entry is declared in loki.toon passes"
else
  bad "loki.toon entry gave status $status" "$out"
fi

# 42. a tarball whose loki.toon entry is missing from the tarball fails
base_state
sed -i '/^entry:/d' "$work/src/loki.toon"
printf 'entry: src/missing.tdm\n' > "$work/src/loki.toon"
rebuild_demo_tar package.tdm loki.toon src
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q "names entry 'src/missing.tdm', which is not a file in the tarball"; then
  ok "a tarball whose loki.toon entry is missing fails"
else
  bad "loki.toon missing entry gave status $status" "$out"
fi

# 43. an in-repo package whose entry is declared in loki.toon passes
base_state
sed -i '/^entry /d' "$work/cat/packages/demo/package.tdm"
printf 'entry: src/lib.tdm\n' > "$work/cat/packages/demo/loki.toon"
rebuild_demo_tar_from_tree
commit_head
run octocat
if [ "$status" -eq 0 ]; then
  ok "an in-repo package whose entry is declared in loki.toon passes"
else
  bad "in-repo loki.toon entry gave status $status" "$out"
fi

# 44. an in-repo package whose loki.toon entry is missing fails
base_state
sed -i '/^entry /d' "$work/cat/packages/demo/package.tdm"
printf 'entry: src/missing.tdm\n' > "$work/cat/packages/demo/loki.toon"
rebuild_demo_tar_from_tree
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q 'names entry src/missing.tdm, which is not a file in packages/demo'; then
  ok "an in-repo package whose loki.toon entry is missing fails"
else
  bad "in-repo loki.toon missing entry gave status $status" "$out"
fi

# 45. a new publish whose tarball has no loki.toon fails
base_state
publish_version extra 0.1.0 octocat/extra
printf 'extra octocat/extra\n' >> "$work/cat/claims.tdm"
( cd "$work/src" && tar -czf "$work/cat/dist/extra-0.1.0.tar.gz" package.tdm src )
sha=$(sha256sum "$work/cat/dist/extra-0.1.0.tar.gz" | cut -d' ' -f1)
sed -i "s|^extra 0.1.0 .*|extra 0.1.0 https://raw.githubusercontent.com/Unanimous-Inc/packages/main/dist/extra-0.1.0.tar.gz $sha|" "$work/cat/index.tdm"
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q 'publishes extra 0.1.0 but its tarball has no loki.toon'; then
  ok "a new publish whose tarball has no loki.toon fails"
else
  bad "new publish without loki.toon gave status $status" "$out"
fi

# 46. a new publish whose package.tdm declares a legacy key fails
base_state
publish_version extra 0.1.0 octocat/extra
printf 'extra octocat/extra\n' >> "$work/cat/claims.tdm"
printf 'entry = "src/lib.tdm"\n' >> "$work/src/package.tdm"
( cd "$work/src" && tar -czf "$work/cat/dist/extra-0.1.0.tar.gz" package.tdm loki.toon src )
sha=$(sha256sum "$work/cat/dist/extra-0.1.0.tar.gz" | cut -d' ' -f1)
sed -i "s|^extra 0.1.0 .*|extra 0.1.0 https://raw.githubusercontent.com/Unanimous-Inc/packages/main/dist/extra-0.1.0.tar.gz $sha|" "$work/cat/index.tdm"
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q "publishes extra 0.1.0 with legacy key 'entry' in package.tdm"; then
  ok "a new publish whose package.tdm declares a legacy key fails"
else
  bad "new publish with legacy key gave status $status" "$out"
fi

# 47. an in-repo package without loki.toon fails
base_state
rm "$work/cat/packages/demo/loki.toon"
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q 'packages/demo/package.tdm has no loki.toon beside it'; then
  ok "an in-repo package without loki.toon fails"
else
  bad "in-repo package without loki.toon gave status $status" "$out"
fi

# 48. an in-repo package whose package.tdm declares a legacy key fails
base_state
printf 'entry = "src/lib.tdm"\n' >> "$work/cat/packages/demo/package.tdm"
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q "packages/demo/package.tdm declares legacy key 'entry'"; then
  ok "an in-repo package whose package.tdm declares a legacy key fails"
else
  bad "in-repo legacy key gave status $status" "$out"
fi

# 49. a tarball whose package.tdm version differs from the index line fails
base_state
sed -i 's|^version = "0.1.0"|version = "0.2.0"|' "$work/src/package.tdm"
rebuild_demo_tar package.tdm loki.toon src
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q "names version '0.2.0', not 0.1.0"; then
  ok "a tarball whose version differs from the index line fails"
else
  bad "tarball version mismatch gave status $status" "$out"
fi

# 50. a seeded tarball with no version passes the static check
base_state
sed -i '/^version /d' "$work/src/package.tdm"
rebuild_demo_tar package.tdm loki.toon src
rm -rf "$work/cat/packages/demo"
commit_head
run octocat
if [ "$status" -eq 0 ]; then
  ok "a seeded tarball with no version passes the static check"
else
  bad "versionless seeded tarball gave status $status" "$out"
fi

# 51. a new publish whose tarball declares no version fails
base_state
publish_version extra 0.1.0 octocat/extra
printf 'extra octocat/extra\n' >> "$work/cat/claims.tdm"
sed -i '/^version /d' "$work/src/package.tdm"
( cd "$work/src" && tar -czf "$work/cat/dist/extra-0.1.0.tar.gz" package.tdm loki.toon src )
sha=$(sha256sum "$work/cat/dist/extra-0.1.0.tar.gz" | cut -d' ' -f1)
sed -i "s|^extra 0.1.0 .*|extra 0.1.0 https://raw.githubusercontent.com/Unanimous-Inc/packages/main/dist/extra-0.1.0.tar.gz $sha|" "$work/cat/index.tdm"
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q "publishes extra 0.1.0 but its tarball's package.tdm declares no version"; then
  ok "a new publish whose tarball declares no version fails"
else
  bad "new publish without version gave status $status" "$out"
fi

# 52. a new publish whose tarball version differs from the index line fails
base_state
publish_version extra 0.1.0 octocat/extra
printf 'extra octocat/extra\n' >> "$work/cat/claims.tdm"
sed -i 's|^version = "0.1.0"|version = "0.2.0"|' "$work/src/package.tdm"
( cd "$work/src" && tar -czf "$work/cat/dist/extra-0.1.0.tar.gz" package.tdm loki.toon src )
sha=$(sha256sum "$work/cat/dist/extra-0.1.0.tar.gz" | cut -d' ' -f1)
sed -i "s|^extra 0.1.0 .*|extra 0.1.0 https://raw.githubusercontent.com/Unanimous-Inc/packages/main/dist/extra-0.1.0.tar.gz $sha|" "$work/cat/index.tdm"
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q "publishes extra 0.1.0 but its tarball's package.tdm names version '0.2.0'"; then
  ok "a new publish whose tarball version differs from the index line fails"
else
  bad "new publish version mismatch gave status $status" "$out"
fi

# 53. an in-repo manifest whose version differs from the latest published version fails
base_state
sed -i 's|^version = "0.1.0"|version = "0.2.0"|' "$work/cat/packages/demo/package.tdm"
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q 'names version 0.2.0, but the latest published version is 0.1.0'; then
  ok "an in-repo manifest whose version differs from the latest published version fails"
else
  bad "in-repo version drift gave status $status" "$out"
fi

# 54. an in-repo manifest with no version fails
base_state
sed -i '/^version /d' "$work/cat/packages/demo/package.tdm"
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q 'packages/demo/package.tdm declares no version'; then
  ok "an in-repo manifest with no version fails"
else
  bad "in-repo manifest without version gave status $status" "$out"
fi

# 55. an in-repo manifest whose version is not X.Y.Z fails
base_state
sed -i 's|^version = "0.1.0"|version = "v1"|' "$work/cat/packages/demo/package.tdm"
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q "names version 'v1', which is not X.Y.Z"; then
  ok "an in-repo manifest whose version is not X.Y.Z fails"
else
  bad "in-repo malformed version gave status $status" "$out"
fi

# 56. a tarball whose loki.toon target source is missing fails
base_state
sed -i 's|sources\[1\]: src/lib.tdm|sources[1]: src/missing.tdm|' "$work/src/loki.toon"
rebuild_demo_tar package.tdm loki.toon src
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q "names target source 'src/missing.tdm', which is not a file in the tarball"; then
  ok "a tarball whose target source is missing fails"
else
  bad "tarball missing target source gave status $status" "$out"
fi

# 57. a tarball whose loki.toon target root is missing fails
base_state
sed -i 's|sources\[1\]: src/lib.tdm|sources[1]: src/lib.tdm\n    roots[1]: missing|' "$work/src/loki.toon"
rebuild_demo_tar package.tdm loki.toon src
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q "names target root 'missing', which is not a directory in the tarball"; then
  ok "a tarball whose target root is missing fails"
else
  bad "tarball missing target root gave status $status" "$out"
fi

# 58. a tarball whose loki.toon target source escapes the package directory fails
base_state
sed -i 's|sources\[1\]: src/lib.tdm|sources[1]: ../outside.tdm|' "$work/src/loki.toon"
rebuild_demo_tar package.tdm loki.toon src
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q "names target source '../outside.tdm', which is outside the package directory"; then
  ok "a tarball whose target source escapes the package directory fails"
else
  bad "tarball escaping target source gave status $status" "$out"
fi

# 59. a tarball whose loki.toon lists two target sources passes when both exist
base_state
printf 'export fn y(): number { return 3; }\n' > "$work/src/src/extra.tdm"
sed -i 's|sources\[1\]: src/lib.tdm|sources[2]: src/lib.tdm,src/extra.tdm|' "$work/src/loki.toon"
rebuild_demo_tar package.tdm loki.toon src
sync_tree
commit_head
run octocat
if [ "$status" -eq 0 ]; then
  ok "a tarball whose loki.toon lists two existing target sources passes"
else
  bad "two-source target gave status $status" "$out"
fi

# 60. a block-form TOON list for target sources passes
base_state
printf 'entry: src/lib.tdm\ndeps: []\ntargets[1]:\n  - name: lib\n    kind: library\n    sources[1]:\n      - src/lib.tdm\n' > "$work/src/loki.toon"
rebuild_demo_tar package.tdm loki.toon src
sync_tree
commit_head
run octocat
if [ "$status" -eq 0 ]; then
  ok "a block-form TOON list for target sources passes"
else
  bad "block-form target sources gave status $status" "$out"
fi

# 61. an in-repo manifest whose loki.toon target source is missing fails
base_state
sed -i 's|sources\[1\]: src/lib.tdm|sources[1]: src/missing.tdm|' "$work/cat/packages/demo/loki.toon"
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q 'names target source src/missing.tdm, which is not a file in packages/demo'; then
  ok "an in-repo manifest whose target source is missing fails"
else
  bad "in-repo missing target source gave status $status" "$out"
fi

# 62. an in-repo manifest whose loki.toon target root is missing fails
base_state
sed -i 's|sources\[1\]: src/lib.tdm|sources[1]: src/lib.tdm\n    roots[1]: missing|' "$work/cat/packages/demo/loki.toon"
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q 'names target root missing, which is not a directory in packages/demo'; then
  ok "an in-repo manifest whose target root is missing fails"
else
  bad "in-repo missing target root gave status $status" "$out"
fi

# 63. an in-repo manifest whose loki.toon target source escapes the package directory fails
base_state
sed -i 's|sources\[1\]: src/lib.tdm|sources[1]: ../outside.tdm|' "$work/cat/packages/demo/loki.toon"
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q 'names target source ../outside.tdm, which is outside packages/demo'; then
  ok "an in-repo manifest whose target source escapes the package directory fails"
else
  bad "in-repo escaping target source gave status $status" "$out"
fi

# 64. a tarball whose loki.toon requires a published package passes
base_state
publish_version extra 0.1.0 octocat/extra
printf 'extra octocat/extra\n' >> "$work/cat/claims.tdm"
printf 'name = "demo"\nversion = "0.1.0"\nsource = "Unanimous-Inc/packages"\nloki = "loki.toon"\n' > "$work/src/package.tdm"
printf 'entry: src/lib.tdm\ndeps: []\nrequire[1]{name,version}:\n  extra,0.1.0\ntargets[1]:\n  - name: lib\n    kind: library\n    sources[1]: src/lib.tdm\n' > "$work/src/loki.toon"
rebuild_demo_tar package.tdm loki.toon src
sync_tree
commit_head
run octocat
if [ "$status" -eq 0 ]; then
  ok "a tarball whose loki.toon requires a published package passes"
else
  bad "published require gave status $status" "$out"
fi

# 65. a tarball whose loki.toon requires a name with no claim fails
base_state
printf 'require[1]{name,version}:\n  ghost,0.1.0\n' >> "$work/src/loki.toon"
rebuild_demo_tar package.tdm loki.toon src
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q 'requires ghost, which claims.tdm does not name'; then
  ok "a tarball whose require has no claim fails"
else
  bad "unclaimed require gave status $status" "$out"
fi

# 66. a tarball whose loki.toon requires a claimed name with no published version fails
base_state
printf 'ghost octocat/ghost\n' >> "$work/cat/claims.tdm"
printf 'require[1]{name,version}:\n  ghost,0.1.0\n' >> "$work/src/loki.toon"
rebuild_demo_tar package.tdm loki.toon src
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q 'requires ghost, which index.tdm does not publish'; then
  ok "a tarball whose require names an unpublished package fails"
else
  bad "unpublished require gave status $status" "$out"
fi

# 67. a tarball whose loki.toon requires an unpublished version fails
base_state
printf 'require[1]{name,version}:\n  demo,0.2.0\n' >> "$work/src/loki.toon"
rebuild_demo_tar package.tdm loki.toon src
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q 'requires demo 0.2.0, which index.tdm does not publish'; then
  ok "a tarball whose require names an unpublished version fails"
else
  bad "unpublished require version gave status $status" "$out"
fi

# 68. a tarball whose loki.toon requires a rolling version passes
base_state
printf 'require[1]{name,version}:\n  demo,rolling\n' >> "$work/src/loki.toon"
rebuild_demo_tar package.tdm loki.toon src
sync_tree
commit_head
run octocat
if [ "$status" -eq 0 ]; then
  ok "a tarball whose loki.toon requires a rolling version passes"
else
  bad "rolling require gave status $status" "$out"
fi

# 69. a tarball whose loki.toon requires a malformed version fails
base_state
printf 'require[1]{name,version}:\n  demo,latest\n' >> "$work/src/loki.toon"
rebuild_demo_tar package.tdm loki.toon src
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q "requires demo at 'latest', which is not X.Y.Z or rolling"; then
  ok "a tarball whose require has a malformed version fails"
else
  bad "malformed require version gave status $status" "$out"
fi

# 70. a tarball whose loki.toon requires a name that is not a package name fails
base_state
printf 'require[1]{name,version}:\n  Demo,0.1.0\n' >> "$work/src/loki.toon"
rebuild_demo_tar package.tdm loki.toon src
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q "names require 'Demo', which is not a package name"; then
  ok "a tarball whose require names a malformed package fails"
else
  bad "malformed require name gave status $status" "$out"
fi

# 71. a require from another catalog is not resolved against this index
base_state
printf 'catalog: https://example.invalid/index.tdm\nrequire[1]{name,version}:\n  ghost,0.1.0\n' >> "$work/src/loki.toon"
rebuild_demo_tar package.tdm loki.toon src
sync_tree
commit_head
run octocat
if [ "$status" -eq 0 ]; then
  ok "a require from another catalog is not resolved against this index"
else
  bad "foreign catalog require gave status $status" "$out"
fi

# 72. a block-form require list passes
base_state
printf 'entry: src/lib.tdm\ndeps: []\nrequire[1]:\n  - name: demo\n    version: rolling\ntargets[1]:\n  - name: lib\n    kind: library\n    sources[1]: src/lib.tdm\n' > "$work/src/loki.toon"
rebuild_demo_tar package.tdm loki.toon src
sync_tree
commit_head
run octocat
if [ "$status" -eq 0 ]; then
  ok "a block-form require list passes"
else
  bad "block-form require gave status $status" "$out"
fi

# 73. a tarball whose loki.toon names a link that is not a bare name fails
base_state
printf 'bin[1]: bin/tool\nlinks[1]: a/b\n' >> "$work/src/loki.toon"
rebuild_demo_tar package.tdm loki.toon src
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q "names link 'a/b', which is not a bare name"; then
  ok "a tarball whose link is not a bare name fails"
else
  bad "non-bare link gave status $status" "$out"
fi

# 74. a tarball whose loki.toon names links but no bin fails
base_state
printf 'links[1]: tool\n' >> "$work/src/loki.toon"
rebuild_demo_tar package.tdm loki.toon src
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q 'names links but declares no bin'; then
  ok "a tarball whose links have no bin fails"
else
  bad "links without bin gave status $status" "$out"
fi

# 75. a tarball whose loki.toon names a bin path outside the package fails
base_state
printf 'bin[1]: ../tool\n' >> "$work/src/loki.toon"
rebuild_demo_tar package.tdm loki.toon src
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q "names bin path '../tool', which is outside the package directory"; then
  ok "a tarball whose bin path escapes the package directory fails"
else
  bad "escaping bin path gave status $status" "$out"
fi

# 76. a tarball whose loki.toon declares bin and links passes
base_state
printf 'bin[1]: bin/tool\nlinks[1]: tool\n' >> "$work/src/loki.toon"
rebuild_demo_tar package.tdm loki.toon src
sync_tree
commit_head
run octocat
if [ "$status" -eq 0 ]; then
  ok "a tarball whose loki.toon declares bin and links passes"
else
  bad "bin and links gave status $status" "$out"
fi

# 77. a tarball whose package.tdm names a loki manifest other than loki.toon fails
base_state
sed -i 's|^loki = "loki.toon"|loki = "other.toon"|' "$work/src/package.tdm"
rebuild_demo_tar package.tdm loki.toon src
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q "names loki manifest 'other.toon', not loki.toon"; then
  ok "a tarball whose loki key names another manifest fails"
else
  bad "tarball loki key gave status $status" "$out"
fi

# 78. an in-repo package.tdm naming a loki manifest other than loki.toon fails
base_state
sed -i 's|^loki = "loki.toon"|loki = "other.toon"|' "$work/cat/packages/demo/package.tdm"
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q "packages/demo/package.tdm names loki manifest 'other.toon', not loki.toon"; then
  ok "an in-repo manifest whose loki key names another manifest fails"
else
  bad "in-repo loki key gave status $status" "$out"
fi

# 79. an in-repo manifest whose loki.toon requires an unpublished package fails
base_state
printf 'require[1]{name,version}:\n  ghost,0.1.0\n' >> "$work/cat/packages/demo/loki.toon"
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q 'packages/demo/package.tdm requires ghost, which claims.tdm does not name'; then
  ok "an in-repo manifest whose require has no claim fails"
else
  bad "in-repo unclaimed require gave status $status" "$out"
fi

# 80. an in-repo manifest whose loki.toon names links but no bin fails
base_state
printf 'links[1]: tool\n' >> "$work/cat/packages/demo/loki.toon"
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q 'packages/demo/package.tdm names links but declares no bin'; then
  ok "an in-repo manifest whose links have no bin fails"
else
  bad "in-repo links without bin gave status $status" "$out"
fi

# 81. an in-repo manifest whose loki.toon requires a published package passes
base_state
printf 'require[1]{name,version}:\n  demo,rolling\n' >> "$work/cat/packages/demo/loki.toon"
rebuild_demo_tar_from_tree
commit_head
run octocat
if [ "$status" -eq 0 ]; then
  ok "an in-repo manifest whose loki.toon requires a published package passes"
else
  bad "in-repo published require gave status $status" "$out"
fi

# 82. a tarball whose source differs from the claim fails
base_state
rm -rf "$work/cat/packages/demo"
sed -i 's|^source = "Unanimous-Inc/packages"|source = "other/repo"|' "$work/src/package.tdm"
rebuild_demo_tar package.tdm loki.toon src
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q "demo-0.1.0.tar.gz's package.tdm names source 'other/repo', but claims.tdm gives demo to Unanimous-Inc/packages"; then
  ok "a tarball whose source differs from the claim fails"
else
  bad "tarball source mismatch gave status $status" "$out"
fi

# 83. a new version of a name whose older version is a legacy tarball passes
base_state
rm -rf "$work/cat/packages/demo"
printf 'name = "demo"\nentry = "src/lib.tdm"\n' > "$work/src/package.tdm"
( cd "$work/src" && tar -czf "$work/cat/dist/demo-0.1.0.tar.gz" package.tdm src )
sha=$(sha256sum "$work/cat/dist/demo-0.1.0.tar.gz" | cut -d' ' -f1)
sed -i "s|^demo 0.1.0 .*|demo 0.1.0 https://github.com/Unanimous-Inc/packages/releases/download/demo-0.1.0/demo-0.1.0.tar.gz $sha|" "$work/cat/index.tdm"
( cd "$work/cat" && git add -A \
  && git -c user.name=cases -c user.email=cases@example.invalid commit -qm legacy )
BASE=$(cd "$work/cat" && git rev-parse HEAD)
publish_version demo 0.2.0 Unanimous-Inc/packages
rm -rf "$work/cat/packages/demo"
commit_head
GH_PUBLIC=theo
export GH_PUBLIC
run theo
if [ "$status" -eq 0 ]; then
  ok "a new version of a name whose older version is a legacy tarball passes"
else
  bad "legacy plus new version gave status $status" "$out"
fi
unset GH_PUBLIC

# 87. a tarball whose source differs from the package tree fails
base_state
printf 'export fn x(): number { return 3; }\n' > "$work/cat/packages/demo/src/lib.tdm"
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q 'dist/demo-0.1.0.tar.gz differs from packages/demo at src/lib.tdm; rebuild the tarball from the tree'; then
  ok "a tarball whose source differs from the package tree fails"
else
  bad "drifted tarball gave status $status" "$out"
fi

# 88. a tree file the tarball lacks fails
base_state
printf 'export fn y(): number { return 4; }\n' > "$work/cat/packages/demo/src/extra.tdm"
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q 'dist/demo-0.1.0.tar.gz is missing src/extra.tdm, which packages/demo has'; then
  ok "a tarball missing a file the package tree has fails"
else
  bad "tarball missing a tree file gave status $status" "$out"
fi

# 89. a tarball file the tree lacks fails
base_state
printf 'export fn y(): number { return 4; }\n' > "$work/src/src/other.tdm"
rebuild_demo_tar package.tdm loki.toon src
commit_head
run octocat
if [ "$status" -eq 1 ] && printf '%s' "$out" | grep -q 'dist/demo-0.1.0.tar.gz holds src/other.tdm, which packages/demo does not'; then
  ok "a tarball holding a file the package tree lacks fails"
else
  bad "tarball with an extra file gave status $status" "$out"
fi

# 90. a README.md in the package tree is not a tarball member
base_state
printf '# demo\n' > "$work/cat/packages/demo/README.md"
commit_head
run octocat
if [ "$status" -eq 0 ]; then
  ok "a README.md in the package tree is not required in the tarball"
else
  bad "README.md in the tree gave status $status" "$out"
fi

printf '\n%d case(s), %d failure(s)\n' "$count" "$fails"
[ "$fails" -eq 0 ]
