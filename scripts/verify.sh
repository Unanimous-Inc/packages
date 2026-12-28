#!/bin/sh
# Verify the catalog: every index line hashes, unpacks and has an owner, and a
# pull request that publishes a name comes from a verified owner of the source
# repository that claims it. No server: this script is the gate.
#
#   sh scripts/verify.sh
#
# Environment:
#   BASE_SHA, HEAD_SHA  the pull request range; without them only the static
#                       catalog checks run (the push-to-main case)
#   AUTHOR              the pull request author's GitHub login
#   PR_NUMBER           the pull request number, for transfer approvals
#   CATALOG_REPO        owner/name of this catalog (default Unanimous-Inc/packages)
#   CATALOG_TOKEN       API token; falls back to GH_TOKEN, then GITHUB_TOKEN

set -u
cd "$(dirname "$0")/.." || exit 1

repo=${CATALOG_REPO:-Unanimous-Inc/packages}
base=${BASE_SHA:-}
head=${HEAD_SHA:-}
author=${AUTHOR:-}
pr=${PR_NUMBER:-}

if [ -n "${CATALOG_TOKEN:-}" ]; then
  GH_TOKEN=$CATALOG_TOKEN
elif [ -z "${GH_TOKEN:-}" ]; then
  GH_TOKEN=${GITHUB_TOKEN:-}
fi
export GH_TOKEN

fails=0
ok() { printf 'ok   %s\n' "$1"; }
bad() { printf 'FAIL %s\n' "$1" >&2; fails=$((fails + 1)); }

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT INT TERM

valid_sha() { printf '%s' "$1" | grep -Eq '^[0-9a-fA-F]{64}$'; }
valid_slug() { printf '%s' "$1" | grep -Eq '^[A-Za-z0-9._-]+/[A-Za-z0-9._-]+$'; }
valid_name() { printf '%s' "$1" | grep -Eq '^[a-z0-9][a-z0-9._-]*$'; }
valid_version() { printf '%s' "$1" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$'; }

# The two URL forms an index line may use: the committed tarball under dist/,
# or a release asset named for the package and version.
valid_url() {
  vu_name=$1
  vu_version=$2
  vu_url=$3
  vu_file="$vu_name-$vu_version.tar.gz"
  case "$vu_url" in
    "https://raw.githubusercontent.com/$repo/main/dist/$vu_file") return 0 ;;
    "https://github.com/$repo/releases/download/$vu_name-$vu_version/$vu_file") return 0 ;;
  esac
  return 1
}

# ---- the index and the claims ledger ----------------------------------------

if [ ! -f index.tdm ]; then
  bad "index.tdm is missing"
  : > "$tmp/index"
else
  awk '
    /^[[:space:]]*#/ || NF == 0 { next }
    NF != 4 { print "malformed index.tdm:" NR ": expected `name version url sha256`"; bad = 1; next }
    { print $1, $2, $3, $4 }
    END { exit bad }
  ' index.tdm > "$tmp/index" || bad "index.tdm has a malformed line"
fi

if [ ! -f claims.tdm ]; then
  bad "claims.tdm is missing"
  : > "$tmp/claims"
else
  awk '
    /^[[:space:]]*#/ || NF == 0 { next }
    NF != 2 { print "malformed claims.tdm:" NR ": expected `name owner/repo`"; bad = 1; next }
    { print $1, $2 }
    END { exit bad }
  ' claims.tdm > "$tmp/claims" || bad "claims.tdm has a malformed line"
fi

while read -r cname csource; do
  if ! valid_name "$cname"; then
    bad "claims.tdm: '$cname' is not a package name (lowercase letters, digits, '.', '_' or '-')"
  fi
  if ! valid_slug "$csource"; then
    bad "claims.tdm: $cname names '$csource', which is not owner/repo"
  fi
done < "$tmp/claims"

dup_claims=$(cut -d' ' -f1 "$tmp/claims" | sort | uniq -d | tr '\n' ' ')
if [ -n "$dup_claims" ]; then
  bad "claims.tdm claims the same name twice: $dup_claims"
fi

dup_entries=$(cut -d' ' -f1,2 "$tmp/index" | sort | uniq -d | tr '\n' ' ')
if [ -n "$dup_entries" ]; then
  bad "index.tdm lists the same name and version twice: $dup_entries"
else
  ok "no duplicate name/version in index.tdm"
fi

claim_of() {
  awk -v n="$1" '$1 == n { print $2 }' "$tmp/claims"
}

# The entry a tarball declares: loki.toon's `entry:` when the tarball carries
# one, otherwise the legacy `entry = "..."` in package.tdm.
tarball_entry() {
  te_tar=$1
  if tar -tzf "$te_tar" --absolute-names 2>/dev/null | grep -Fxq 'loki.toon'; then
    tar -xzOf "$te_tar" loki.toon 2>/dev/null \
      | sed -n 's/^entry:[[:space:]]*//p' | head -1 | sed 's/^"//; s/"$//'
  else
    tar -xzOf "$te_tar" package.tdm 2>/dev/null \
      | sed -n 's/^[[:space:]]*entry[[:space:]]*=[[:space:]]*"\([^"]*\)".*/\1/p' | head -1
  fi
}

# A quoted string field from package.tdm on stdin.
tdm_field() {
  sed -n "s/^[[:space:]]*$1[[:space:]]*=[[:space:]]*\"\([^\"]*\)\".*/\1/p" | head -1
}

# A quoted string field from a package.tdm file.
tdm_value() {
  tdm_field "$2" < "$1"
}

# The items of a TOON string array (`key[N]: a,b` or a block list under
# `key[N]:`), one per line, from loki.toon on stdin.
toon_list() {
  awk -v key="$1" '
    function trim(s) { sub(/^[[:space:]]+/, "", s); sub(/[[:space:]]+$/, "", s); return s }
    function unquote(s) {
      s = trim(s)
      if (s ~ /^".*"$/) { s = substr(s, 2, length(s) - 2) }
      return s
    }
    BEGIN { inblock = 0 }
    {
      line = $0
      sub(/^[[:space:]]+/, "", line)
      if (line ~ ("^" key "\\[[0-9]+\\]:")) {
        rest = line
        sub(("^" key "\\[[0-9]+\\]:[[:space:]]*"), "", rest)
        if (rest != "") {
          n = split(rest, parts, ",")
          for (i = 1; i <= n; i++) { print unquote(parts[i]) }
        } else {
          inblock = 1
        }
        next
      }
      if (inblock) {
        if (line ~ /^-[[:space:]]*/) {
          item = line
          sub(/^-[[:space:]]*/, "", item)
          print unquote(item)
          next
        }
        if (line == "") { next }
        inblock = 0
      }
    }
  '
}

# The rows of a TOON `require` table (`require[N]{name,version}:` with
# `name,version` rows, or a block list of `{ name, version }` maps), one
# `name<TAB>version` pair per line, from loki.toon on stdin.
toon_require() {
  awk '
    function trim(s) { sub(/^[[:space:]]+/, "", s); sub(/[[:space:]]+$/, "", s); return s }
    function unquote(s) {
      s = trim(s)
      if (s ~ /^".*"$/) { s = substr(s, 2, length(s) - 2) }
      return s
    }
    BEGIN { mode = 0; ni = 0; vi = 0; rname = ""; rver = "" }
    {
      line = $0
      sub(/^[[:space:]]+/, "", line)
      if (line ~ /^require\[[0-9]+\]\{/) {
        header = line
        sub(/^require\[[0-9]+\]\{/, "", header)
        sub(/\}.*$/, "", header)
        ncols = split(header, cols, ",")
        ni = 0; vi = 0
        for (i = 1; i <= ncols; i++) {
          c = unquote(cols[i])
          if (c == "name") { ni = i }
          if (c == "version") { vi = i }
        }
        rest = line
        sub(/^require\[[0-9]+\]\{[^}]*\}:[[:space:]]*/, "", rest)
        if (rest != "" && ni > 0 && vi > 0) {
          n = split(rest, parts, ",")
          rn = (n >= ni) ? unquote(parts[ni]) : ""
          rv = (n >= vi) ? unquote(parts[vi]) : ""
          print rn "\t" rv
        }
        mode = 1
        next
      }
      if (line ~ /^require\[[0-9]+\]:/) {
        mode = 2; rname = ""; rver = ""; next
      }
      if (mode == 1) {
        if (line == "") { next }
        if (line ~ /^[a-zA-Z_][a-zA-Z0-9_-]*(\[[0-9]+\])?(\{[^}]*\})?:/) { mode = 0; next }
        n = split(line, parts, ",")
        rn = (ni > 0 && n >= ni) ? unquote(parts[ni]) : ""
        rv = (vi > 0 && n >= vi) ? unquote(parts[vi]) : ""
        print rn "\t" rv
        next
      }
      if (mode == 2) {
        if (line == "") { next }
        if (line ~ /^[a-zA-Z_][a-zA-Z0-9_-]*(\[[0-9]+\])?(\{[^}]*\})?:/ && line !~ /^(name|version):/) { mode = 0; next }
        item = line
        sub(/^-[[:space:]]*/, "", item)
        if (item ~ /^name:[[:space:]]*/) {
          sub(/^name:[[:space:]]*/, "", item)
          rname = unquote(item)
        } else if (item ~ /^version:[[:space:]]*/) {
          sub(/^version:[[:space:]]*/, "", item)
          rver = unquote(item)
        } else {
          next
        }
        if (rname != "" && rver != "") {
          print rname "\t" rver
          rname = ""; rver = ""
        }
        next
      }
    }
  '
}

# Check the registry requirements in a loki.toon: each row names a package and
# an exact X.Y.Z version or `rolling`. $1 is the label for messages, $2 the
# loki.toon file.
check_requires() {
  cr_where=$1
  cr_file=$2
  cr_catalog=$(sed -n 's/^[[:space:]]*catalog:[[:space:]]*//p' "$cr_file" | head -1 | sed 's/^"//; s/"$//')
  toon_require < "$cr_file" > "$tmp/requires"
  while IFS="$(printf '\t')" read -r rname rver; do
    if [ -z "$rname" ]; then
      bad "$cr_where has a require entry with no name"
      continue
    fi
    if ! valid_name "$rname"; then
      bad "$cr_where names require '$rname', which is not a package name"
      continue
    fi
    if [ -z "$rver" ]; then
      bad "$cr_where requires $rname with no version"
      continue
    fi
    if [ "$rver" != "rolling" ] && ! valid_version "$rver"; then
      bad "$cr_where requires $rname at '$rver', which is not X.Y.Z or rolling"
      continue
    fi
    if [ -n "$cr_catalog" ]; then
      continue
    fi
    if [ -z "$(claim_of "$rname")" ]; then
      bad "$cr_where requires $rname, which claims.tdm does not name"
      continue
    fi
    if ! awk -v n="$rname" '$1 == n { found = 1 } END { exit !found }' "$tmp/index"; then
      bad "$cr_where requires $rname, which index.tdm does not publish"
      continue
    fi
    if [ "$rver" != "rolling" ] && ! awk -v n="$rname" -v v="$rver" '$1 == n && $2 == v { found = 1 } END { exit !found }' "$tmp/index"; then
      bad "$cr_where requires $rname $rver, which index.tdm does not publish"
    fi
  done < "$tmp/requires"
}

# Check the `bin` and `links` lists in a loki.toon: a bin path stays inside the
# package directory, a link is a bare name, and links need a bin to point at.
# $1 is the label for messages, $2 the loki.toon file.
check_bin_links() {
  cb_where=$1
  cb_file=$2
  toon_list bin < "$cb_file" > "$tmp/bins"
  toon_list links < "$cb_file" > "$tmp/links"
  while IFS= read -r bpath; do
    [ -n "$bpath" ] || continue
    case "$bpath" in
      /*|../*|*/../*|*/..)
        bad "$cb_where names bin path '$bpath', which is outside the package directory"
        ;;
    esac
  done < "$tmp/bins"
  while IFS= read -r lname; do
    [ -n "$lname" ] || continue
    case "$lname" in
      */*)
        bad "$cb_where names link '$lname', which is not a bare name"
        ;;
    esac
  done < "$tmp/links"
  if [ -s "$tmp/links" ] && [ ! -s "$tmp/bins" ]; then
    bad "$cb_where names links but declares no bin"
  fi
}

# Check that the latest tarball of an in-repo package is the package tree
# beside it: the tree is what a pull request reviews, so a tarball that drifted
# from it would publish code nobody approved. The members are package.tdm,
# loki.toon, src/ and tests/; a README.md in the tree is not a tarball member.
# $1 the directory under packages/, $2 the version, $3 the tarball.
check_tree_matches() {
  ctm_dir=$1
  ctm_version=$2
  ctm_tar=$3
  ctm_work="$tmp/tree-$ctm_dir"
  rm -rf "$ctm_work"
  mkdir -p "$ctm_work"
  if ! tar -xzf "$ctm_tar" -C "$ctm_work" 2>/dev/null; then
    bad "$ctm_tar does not unpack for comparison with packages/$ctm_dir"
    return
  fi
  ( cd "$ctm_work" && find . -type f ) | sort > "$tmp/tar-members"
  ( cd "packages/$ctm_dir" && find . -maxdepth 1 -type f \( -name package.tdm -o -name loki.toon \) ) > "$tmp/tree-members"
  ( cd "packages/$ctm_dir" && find ./src ./tests -type f 2>/dev/null ) >> "$tmp/tree-members"
  sort -o "$tmp/tree-members" "$tmp/tree-members"
  ctm_missing=$(comm -13 "$tmp/tar-members" "$tmp/tree-members" | head -1)
  if [ -n "$ctm_missing" ]; then
    bad "$ctm_tar is missing ${ctm_missing#./}, which packages/$ctm_dir has"
    return
  fi
  ctm_extra=$(comm -23 "$tmp/tar-members" "$tmp/tree-members" | head -1)
  if [ -n "$ctm_extra" ]; then
    bad "$ctm_tar holds ${ctm_extra#./}, which packages/$ctm_dir does not"
    return
  fi
  while IFS= read -r ctm_member; do
    [ -n "$ctm_member" ] || continue
    if ! cmp -s "$ctm_work/$ctm_member" "packages/$ctm_dir/$ctm_member"; then
      bad "$ctm_tar differs from packages/$ctm_dir at ${ctm_member#./}; rebuild the tarball from the tree"
      return
    fi
  done < "$tmp/tar-members"
  ok "tarball $ctm_dir $ctm_version matches packages/$ctm_dir"
}

# ---- every entry: hash, layout, name, claim ---------------------------------

while read -r name version url sha; do
  if ! valid_name "$name"; then
    bad "index.tdm: '$name' is not a package name (lowercase letters, digits, '.', '_' or '-')"
    continue
  fi
  if ! valid_version "$version"; then
    bad "index.tdm: $name version '$version' is not X.Y.Z"
    continue
  fi
  if ! valid_url "$name" "$version" "$url"; then
    bad "index.tdm: $name $version url '$url' is not https://raw.githubusercontent.com/$repo/main/dist/$name-$version.tar.gz or https://github.com/$repo/releases/download/$name-$version/$name-$version.tar.gz"
    continue
  fi
  tarfile="dist/$name-$version.tar.gz"
  if ! valid_sha "$sha"; then
    bad "$name $version: '$sha' is not a sha256"
    continue
  fi
  want=$(printf '%s' "$sha" | tr 'A-Z' 'a-z')
  if [ ! -f "$tarfile" ]; then
    bad "$name $version: $tarfile is missing"
    continue
  fi
  got=$(sha256sum "$tarfile" | cut -d' ' -f1)
  if [ "$got" != "$want" ]; then
    bad "sha256 mismatch for $name $version: index says $want, $tarfile hashes to $got"
    continue
  fi
  ok "sha256 $name $version matches $tarfile"

  listing=$(tar -tzf "$tarfile" --absolute-names 2>/dev/null)
  if [ -z "$listing" ]; then
    bad "$tarfile is not a readable gzip tarball"
    continue
  fi
  unsafe=$(printf '%s\n' "$listing" | grep -E '(^/|(^|/)\.\.(/|$))' | head -1)
  if [ -n "$unsafe" ]; then
    bad "$tarfile names '$unsafe', a path outside the package directory"
    continue
  fi
  stray=$(printf '%s\n' "$listing" | grep -Ev '^(package\.tdm|loki\.toon|src(/.*)?|tests(/.*)?)$' | head -1)
  if [ -n "$stray" ]; then
    bad "$tarfile names '$stray'; a package tarball holds only package.tdm, loki.toon, src/ and tests/"
    continue
  fi
  special=$(tar -tvzf "$tarfile" --absolute-names 2>/dev/null | grep -Ev '^[-d]' | head -1)
  if [ -n "$special" ]; then
    bad "$tarfile contains a link or special file: $special"
    continue
  fi
  if ! printf '%s\n' "$listing" | grep -Fxq 'package.tdm'; then
    bad "$tarfile has no package.tdm at its top level"
    continue
  fi
  tname=$(tar -xzOf "$tarfile" package.tdm 2>/dev/null \
    | sed -n 's/^[[:space:]]*name[[:space:]]*=[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)
  if [ "$tname" != "$name" ]; then
    bad "$tarfile's package.tdm names '$tname', not $name"
    continue
  fi
  tloki=$(tar -xzOf "$tarfile" package.tdm 2>/dev/null | tdm_field loki)
  if [ -n "$tloki" ] && [ "$tloki" != "loki.toon" ]; then
    bad "$tarfile's package.tdm names loki manifest '$tloki', not loki.toon"
    continue
  fi
  tver=$(tar -xzOf "$tarfile" package.tdm 2>/dev/null | tdm_field version)
  if [ -n "$tver" ] && [ "$tver" != "$version" ]; then
    bad "$tarfile's package.tdm names version '$tver', not $version"
    continue
  fi
  tentry=$(tarball_entry "$tarfile")
  if [ -z "$tentry" ]; then
    bad "$tarfile declares no entry (loki.toon entry: or package.tdm entry =)"
    continue
  fi
  case "$tentry" in
    */)
      bad "$tarfile names entry '$tentry', which is not a file in the tarball"
      continue
      ;;
  esac
  if ! printf '%s\n' "$listing" | grep -Fxq "$tentry"; then
    bad "$tarfile names entry '$tentry', which is not a file in the tarball"
    continue
  fi
  if printf '%s\n' "$listing" | grep -Fxq 'loki.toon'; then
    tar -xzOf "$tarfile" loki.toon 2>/dev/null > "$tmp/ttoon"
    check_requires "$tarfile" "$tmp/ttoon"
    check_bin_links "$tarfile" "$tmp/ttoon"
    toon_list sources < "$tmp/ttoon" > "$tmp/tsources"
    while IFS= read -r tsrc; do
      [ -n "$tsrc" ] || continue
      case "$tsrc" in
        /*|../*|*/../*|*/..)
          bad "$tarfile names target source '$tsrc', which is outside the package directory"
          continue
          ;;
      esac
      if ! printf '%s\n' "$listing" | grep -Fxq "$tsrc"; then
        bad "$tarfile names target source '$tsrc', which is not a file in the tarball"
      fi
    done < "$tmp/tsources"
    toon_list roots < "$tmp/ttoon" > "$tmp/troots"
    while IFS= read -r troot; do
      [ -n "$troot" ] || continue
      case "$troot" in
        /*|../*|*/../*|*/..)
          bad "$tarfile names target root '$troot', which is outside the package directory"
          continue
          ;;
      esac
      if ! printf '%s\n' "$listing" | awk -v r="$troot/" 'index($0, r) == 1 { found = 1 } END { exit !found }'; then
        bad "$tarfile names target root '$troot', which is not a directory in the tarball"
      fi
    done < "$tmp/troots"
  fi
  tsource=$(tar -xzOf "$tarfile" package.tdm 2>/dev/null \
    | sed -n 's/^[[:space:]]*source[[:space:]]*=[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)
  if [ -n "$tsource" ] && ! valid_slug "$tsource"; then
    bad "$tarfile's package.tdm names source '$tsource', which is not owner/repo"
    continue
  fi
  if [ -n "$tsource" ]; then
    tclaim=$(claim_of "$name")
    tlatest=$(awk -v n="$name" '$1 == n { print $2 }' "$tmp/index" | sort -V | tail -1)
    if [ -n "$tclaim" ] && [ "$version" = "$tlatest" ] && [ "$tsource" != "$tclaim" ]; then
      bad "$tarfile's package.tdm names source '$tsource', but claims.tdm gives $name to $tclaim"
      continue
    fi
  fi
  ok "tarball $name $version has package.tdm naming $name and entry $tentry"
done < "$tmp/index"

while read -r name version url sha; do
  csource=$(claim_of "$name")
  if [ -z "$csource" ]; then
    bad "index.tdm publishes $name $version but claims.tdm has no line for $name"
  fi
done < "$tmp/index"

for manifest in packages/*/package.tdm; do
  [ -f "$manifest" ] || continue
  pdir=${manifest#packages/}
  pdir=${pdir%/package.tdm}
  pname=$(sed -n 's/^[[:space:]]*name[[:space:]]*=[[:space:]]*"\([^"]*\)".*/\1/p' "$manifest" | head -1)
  psrc=$(sed -n 's/^[[:space:]]*source[[:space:]]*=[[:space:]]*"\([^"]*\)".*/\1/p' "$manifest" | head -1)
  if [ ! -f "packages/$pdir/loki.toon" ]; then
    bad "$manifest has no loki.toon beside it"
    continue
  fi
  legacy=$(awk '/^[[:space:]]*(entry|deps|require|catalog|targets|scripts|profiles|bin|links)[[:space:]]*=/ { sub(/^[[:space:]]*/, ""); sub(/[[:space:]]*=.*/, ""); print; exit }' "$manifest")
  if [ -n "$legacy" ]; then
    bad "$manifest declares legacy key '$legacy'; install information belongs in loki.toon"
    continue
  fi
  pentry=$(sed -n 's/^entry:[[:space:]]*//p' "packages/$pdir/loki.toon" | head -1 | sed 's/^"//; s/"$//')
  if [ -z "$pname" ]; then
    bad "$manifest declares no name"
    continue
  fi
  if ! valid_name "$pname"; then
    bad "$manifest names '$pname', which is not a package name"
    continue
  fi
  if [ "$pname" != "$pdir" ]; then
    bad "$manifest names $pname, but it lives in packages/$pdir"
    continue
  fi
  ploki=$(tdm_value "$manifest" loki)
  if [ -n "$ploki" ] && [ "$ploki" != "loki.toon" ]; then
    bad "$manifest names loki manifest '$ploki', not loki.toon"
    continue
  fi
  pver_decl=$(tdm_value "$manifest" version)
  if [ -z "$pver_decl" ]; then
    bad "$manifest declares no version"
    continue
  fi
  if ! valid_version "$pver_decl"; then
    bad "$manifest names version '$pver_decl', which is not X.Y.Z"
    continue
  fi
  if [ -z "$pentry" ]; then
    bad "$manifest declares no entry"
    continue
  fi
  case "$pentry" in
    /*|../*|*/../*|*/..)
      bad "$manifest names entry $pentry, which is outside packages/$pdir"
      continue
      ;;
  esac
  if [ ! -f "packages/$pdir/$pentry" ]; then
    bad "$manifest names entry $pentry, which is not a file in packages/$pdir"
    continue
  fi
  toon_list sources < "packages/$pdir/loki.toon" > "$tmp/psources"
  while IFS= read -r psource; do
    [ -n "$psource" ] || continue
    case "$psource" in
      /*|../*|*/../*|*/..)
        bad "$manifest names target source $psource, which is outside packages/$pdir"
        continue
        ;;
    esac
    if [ ! -f "packages/$pdir/$psource" ]; then
      bad "$manifest names target source $psource, which is not a file in packages/$pdir"
    fi
  done < "$tmp/psources"
  toon_list roots < "packages/$pdir/loki.toon" > "$tmp/proots"
  while IFS= read -r proot; do
    [ -n "$proot" ] || continue
    case "$proot" in
      /*|../*|*/../*|*/..)
        bad "$manifest names target root $proot, which is outside packages/$pdir"
        continue
        ;;
    esac
    if [ ! -d "packages/$pdir/$proot" ]; then
      bad "$manifest names target root $proot, which is not a directory in packages/$pdir"
    fi
  done < "$tmp/proots"
  check_requires "$manifest" "packages/$pdir/loki.toon"
  check_bin_links "$manifest" "packages/$pdir/loki.toon"
  if [ -z "$psrc" ]; then
    bad "$manifest declares no source"
    continue
  fi
  if ! valid_slug "$psrc"; then
    bad "$manifest names source '$psrc', which is not owner/repo"
    continue
  fi
  csource=$(claim_of "$pname")
  if [ -z "$csource" ]; then
    bad "$manifest names source $psrc but claims.tdm gives $pname no owner"
  elif [ "$csource" != "$psrc" ]; then
    bad "$manifest names source $psrc, but claims.tdm gives $pname to $csource"
  fi
  pver=$(awk -v n="$pname" '$1 == n { print $2 }' "$tmp/index" | sort -V | tail -1)
  if [ -n "$pver" ] && [ "$pver_decl" != "$pver" ]; then
    bad "$manifest names version $pver_decl, but the latest published version is $pver"
  fi
  if [ -n "$pver" ]; then
    ptar="dist/$pname-$pver.tar.gz"
    if [ -f "$ptar" ]; then
      tname=$(tar -xzOf "$ptar" package.tdm 2>/dev/null \
        | sed -n 's/^[[:space:]]*name[[:space:]]*=[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)
      tentry=$(tarball_entry "$ptar")
      tsource=$(tar -xzOf "$ptar" package.tdm 2>/dev/null \
        | sed -n 's/^[[:space:]]*source[[:space:]]*=[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)
      if [ "$tname" != "$pname" ]; then
        bad "$manifest names $pname, but the latest tarball $ptar names '$tname'"
      fi
      if [ "$tentry" != "$pentry" ]; then
        bad "$manifest names entry $pentry, but the latest tarball $ptar names '$tentry'"
      fi
      if [ -n "$tsource" ] && [ "$tsource" != "$psrc" ]; then
        bad "$manifest names source $psrc, but the latest tarball $ptar names '$tsource'"
      fi
      check_tree_matches "$pdir" "$pver" "$ptar"
    fi
  fi
done

# ---- who is the author? ------------------------------------------------------

# True when `login` owns `owner/repo`: the account itself, a member of the
# owner organisation, or a collaborator with write access. Sets `va_why`.
verify_author() {
  va_login=$1
  va_slug=$2
  va_owner=${va_slug%%/*}
  va_repo=${va_slug#*/}
  va_l=$(printf '%s' "$va_login" | tr 'A-Z' 'a-z')
  va_o=$(printf '%s' "$va_owner" | tr 'A-Z' 'a-z')
  if [ -n "$va_l" ] && [ "$va_l" = "$va_o" ]; then
    va_why="is the source owner account $va_owner"
    return 0
  fi
  if gh api "orgs/$va_owner/members/$va_login" >/dev/null 2>&1; then
    va_why="is a member of $va_owner"
    return 0
  fi
  if gh api "orgs/$va_owner/public_members/$va_login" >/dev/null 2>&1; then
    va_why="is a public member of $va_owner"
    return 0
  fi
  va_perm=$(gh api "repos/$va_owner/$va_repo/collaborators/$va_login/permission" --jq .permission 2>/dev/null || true)
  case "$va_perm" in
    admin|maintain|write|push)
      va_why="has $va_perm permission on $va_slug"
      return 0
      ;;
  esac
  va_why=""
  return 1
}

# True when the current owner of a name has approved moving it on the PR: a
# `/transfer approve` comment from, or an approving review by, an account
# verified for the old source.
transfer_approved() {
  ta_old=$1
  [ -n "$pr" ] || return 1
  ta_logins=$(
    {
      gh api --paginate "repos/$repo/issues/$pr/comments" \
        --jq '.[] | select(.body | test("/transfer approve")) | .user.login' 2>/dev/null
      gh api --paginate "repos/$repo/pulls/$pr/reviews" \
        --jq '.[] | select(.state == "APPROVED") | .user.login' 2>/dev/null
    } | sort -u
  )
  for ta_login in $ta_logins; do
    if verify_author "$ta_login" "$ta_old"; then
      return 0
    fi
  done
  return 1
}

# ---- what the pull request changes -------------------------------------------

if [ -z "$base" ] || [ -z "$head" ] || [ -z "$author" ]; then
  printf '%s\n' "pull request identity check skipped (static catalog check only)"
else
  git show "$base:index.tdm" > "$tmp/base.index" 2>/dev/null || : > "$tmp/base.index"
  git show "$base:claims.tdm" > "$tmp/base.claims" 2>/dev/null || : > "$tmp/base.claims"

  awk '!/^[[:space:]]*#/ && NF >= 2 { print $1, $2 }' "$tmp/base.index" | sort -u > "$tmp/base.keys"
  awk '!/^[[:space:]]*#/ && NF >= 2 { print $1, $2 }' "$tmp/index" | sort -u > "$tmp/head.keys"
  awk '!/^[[:space:]]*#/ && NF >= 2 { print $1, $2 }' "$tmp/base.claims" | sort -u > "$tmp/base.claims.keys"
  sort -u "$tmp/claims" > "$tmp/head.claims.keys"

  # a new published version: the author must own the name's claimed source
  comm -13 "$tmp/base.keys" "$tmp/head.keys" > "$tmp/new.keys"
  while read -r ename eversion; do
    csource=$(claim_of "$ename")
    if [ -z "$csource" ]; then
      bad "pull request publishes $ename $eversion but claims.tdm gives $ename no owner"
      continue
    fi
    tarfile="dist/$ename-$eversion.tar.gz"
    if [ -f "$tarfile" ]; then
      tsource=$(tar -xzOf "$tarfile" package.tdm 2>/dev/null \
        | sed -n 's/^[[:space:]]*source[[:space:]]*=[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)
      if [ -z "$tsource" ]; then
        bad "pull request publishes $ename $eversion but its tarball's package.tdm declares no source"
        continue
      fi
      if [ "$tsource" != "$csource" ]; then
        bad "pull request publishes $ename $eversion with source $tsource, but claims.tdm gives $ename to $csource"
        continue
      fi
      tver=$(tar -xzOf "$tarfile" package.tdm 2>/dev/null | tdm_field version)
      if [ -z "$tver" ]; then
        bad "pull request publishes $ename $eversion but its tarball's package.tdm declares no version"
        continue
      fi
      if [ "$tver" != "$eversion" ]; then
        bad "pull request publishes $ename $eversion but its tarball's package.tdm names version '$tver'"
        continue
      fi
      if ! tar -tzf "$tarfile" --absolute-names 2>/dev/null | grep -Fxq 'loki.toon'; then
        bad "pull request publishes $ename $eversion but its tarball has no loki.toon"
        continue
      fi
      legacy=$(tar -xzOf "$tarfile" package.tdm 2>/dev/null \
        | awk '/^[[:space:]]*(entry|deps|require|catalog|targets|scripts|profiles|bin|links)[[:space:]]*=/ { sub(/^[[:space:]]*/, ""); sub(/[[:space:]]*=.*/, ""); print; exit }')
      if [ -n "$legacy" ]; then
        bad "pull request publishes $ename $eversion with legacy key '$legacy' in package.tdm; install information belongs in loki.toon"
        continue
      fi
    fi
    if verify_author "$author" "$csource"; then
      ok "author $author $va_why: publishes $ename $eversion"
    else
      bad "author $author does not own $csource, the repository that owns $ename ($ename $eversion refused)"
    fi
  done < "$tmp/new.keys"

  # a new or moved claim
  comm -13 "$tmp/base.claims.keys" "$tmp/head.claims.keys" > "$tmp/new.claims"
  while read -r cname csource; do
    old=$(awk -v n="$cname" '$1 == n { print $2 }' "$tmp/base.claims.keys")
    if verify_author "$author" "$csource"; then
      ok "author $author $va_why: claims $cname"
    else
      bad "author $author does not own $csource, the repository claiming $cname"
    fi
    if [ -n "$old" ] && [ "$old" != "$csource" ]; then
      if transfer_approved "$old"; then
        ok "transfer of $cname from $old to $csource approved by the current owner"
      else
        bad "claims.tdm moves $cname from $old to $csource: the current owner must approve with a /transfer approve comment or an approving review"
      fi
    fi
  done < "$tmp/new.claims"

  # a claim removed outright
  comm -23 "$tmp/base.claims.keys" "$tmp/head.claims.keys" > "$tmp/gone.claims"
  while read -r cname csource; do
    if ! awk -v n="$cname" '$1 == n { found = 1 } END { exit !found }' "$tmp/claims"; then
      bad "claims.tdm removes the claim for $cname; a name's owner is moved, never deleted silently"
    fi
  done < "$tmp/gone.claims"
fi

printf '\n%d failure(s)\n' "$fails"
[ "$fails" -eq 0 ]
