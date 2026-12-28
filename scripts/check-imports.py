#!/usr/bin/env python3
"""Check every package entry resolves and docs/examples import packages bare.

Usage: python3 scripts/check-imports.py <repo-root> [<repo-root> ...]

A repository root either holds a package.tdm itself or packages/<name>/package.tdm
manifests. Every manifest must name a package and an entry module; the entry
must exist in the repository unless the package folder is a manifest only
(`package.tdm` and `loki.toon`), as in the catalog, whose code ships in its
published tarball.
Then every README, docs file and example in the repository is scanned for import
specifiers: a path into a package's src/ directory, a path beginning with a
package name, or a path to a package entry module is refused.
"""

import os
import re
import sys
from pathlib import Path

SKIP_DIRS = {".git", "tests", "test", "bench", "benchmarks", "node_modules", "build", "vendor", ".loki"}
IMPORT_RE = re.compile(r"""(?:\bfrom|\bimport)\s*\(?\s*["']([^"']+)["']""")
MANIFEST_RE = re.compile(r'^\s*([A-Za-z_][A-Za-z0-9_]*)\s*=\s*"([^"]*)"')

failures = []
checked_packages = 0
scanned_files = 0


def fail(message):
    failures.append(message)


def manifest_dirs(root):
    root = Path(root)
    dirs = []
    if (root / "package.tdm").is_file():
        dirs.append(root)
    packages = root / "packages"
    if packages.is_dir():
        for child in sorted(packages.iterdir()):
            if (child / "package.tdm").is_file():
                dirs.append(child)
    return dirs


def read_manifest(path):
    values = {}
    for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        if line.lstrip().startswith("#"):
            continue
        match = MANIFEST_RE.match(line)
        if match:
            values[match.group(1)] = match.group(2)
    return values


def read_toon_entry(directory, values):
    """The entry a loki.toon manifest names, when package.tdm points at one."""
    name = values.get("loki", "loki.toon")
    path = directory / name
    if not path.is_file():
        return ""
    for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        if line.lstrip().startswith("#"):
            continue
        match = re.match(r'^\s*entry\s*:\s*([^\s#]+)', line)
        if match:
            return match.group(1).strip().strip('"')
    return ""


def docs_files(root):
    root = Path(root)
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = [d for d in dirnames if d not in SKIP_DIRS]
        for filename in filenames:
            path = Path(dirpath) / filename
            rel = path.relative_to(root).parts
            in_examples = "examples" in rel[:-1]
            if filename.endswith((".md", ".mdx")) or in_examples:
                yield path


def manifest_only(directory):
    """True when the folder holds nothing but package.tdm and loki.toon."""
    return all(child.name in ("package.tdm", "loki.toon") for child in directory.iterdir())


def check_package(directory, package_names, entry_names):
    global checked_packages
    manifest = directory / "package.tdm"
    values = read_manifest(manifest)
    name = values.get("name", "")
    entry = values.get("entry", "") or read_toon_entry(directory, values)
    if not name:
        fail(f"{manifest}: no name key")
        return
    package_names.add(name)
    if not entry:
        fail(f"{manifest}: package '{name}' has no entry key")
        return
    entry_names.add(Path(entry).name)
    if not (directory / entry).is_file() and not manifest_only(directory):
        fail(f"{manifest}: entry '{entry}' does not exist in {directory}")
        return
    checked_packages += 1


def check_imports(path, known_names, entry_names):
    global scanned_files
    try:
        text = path.read_text(encoding="utf-8", errors="replace")
    except OSError as exc:
        fail(f"{path}: cannot read ({exc})")
        return
    scanned_files += 1
    for lineno, line in enumerate(text.splitlines(), 1):
        for spec in IMPORT_RE.findall(line):
            if not spec:
                continue
            bare = "/" not in spec and not spec.startswith(".")
            if bare:
                continue
            bad = False
            if any(spec.startswith(name + "/") for name in known_names):
                bad = True
            if "/src/" in spec or spec.startswith("src/"):
                bad = True
            if spec.startswith("..") and Path(spec).name in entry_names:
                bad = True
            if bad:
                fail(f"{path}:{lineno}: path import '{spec}' must be a bare package name")


def main(argv):
    if len(argv) < 2:
        print("usage: check-imports.py <repo-root> [<repo-root> ...]", file=sys.stderr)
        return 2
    roots = [Path(arg) for arg in argv[1:]]
    known_names = set()
    entry_names = set()
    package_dirs = []
    for root in roots:
        if not root.is_dir():
            fail(f"{root}: not a repository directory")
            continue
        found = manifest_dirs(root)
        if not found:
            fail(f"{root}: no package.tdm or packages/*/package.tdm found")
            continue
        package_dirs.extend(found)
    for directory in package_dirs:
        check_package(directory, known_names, entry_names)
    for root in roots:
        if not root.is_dir():
            continue
        for path in docs_files(root):
            check_imports(path, known_names, entry_names)
    if failures:
        for message in failures:
            print(f"FAIL {message}", file=sys.stderr)
        return 1
    print(f"ok {checked_packages} package entries resolve; {scanned_files} docs/examples scanned")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
