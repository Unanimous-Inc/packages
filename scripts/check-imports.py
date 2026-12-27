#!/usr/bin/env python3
"""Check every package entry resolves.

Usage: python3 scripts/check-imports.py <repo-root> [<repo-root> ...]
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


def check_package(directory, package_names, entry_names):
    global checked_packages
    manifest = directory / "package.tdm"
    values = read_manifest(manifest)
    name = values.get("name", "")
    entry = values.get("entry", "")
    if not name:
        fail(f"{manifest}: no name key")
        return
    package_names.add(name)
    if not entry:
        fail(f"{manifest}: package '{name}' has no entry key")
        return
    entry_names.add(Path(entry).name)
    if not (directory / entry).is_file():
        fail(f"{manifest}: entry '{entry}' does not exist in {directory}")
        return
    checked_packages += 1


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
    if failures:
        for message in failures:
            print(f"FAIL {message}", file=sys.stderr)
        return 1
    print(f"ok {checked_packages} package entries resolve")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
