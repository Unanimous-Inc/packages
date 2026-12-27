# tar

Read and write tar archives.

```tandem
import { create, extract, list, read } from "tar";

const archive = create([
  { path: "hello.txt", kind: "file", data: [104, 105], mode: 420, mtime: 1700000000, link: "" },
]);
println(list(archive)[0].path);            // hello.txt
println(list(archive)[0].size);            // 2
println(read(archive, "hello.txt").length); // 2
```

## API

- `list(archive)` — one `FileInfo` per entry: `{ path, kind, size, mode, mtime, link }`,
  without copying file data.
- `extract(archive)` — one `Entry` per entry: `{ path, kind, data, mode, mtime, link }`,
  with each file's bytes in `data`.
- `read(archive, path)` — the bytes of one file entry; throws when the entry is
  missing or is not a file.
- `create(entries)` — a tar archive holding the entries in order. Each entry is
  `{ path, kind, data, mode, mtime, link }`; `kind` is `file`, `dir`, `symlink`
  or `hardlink`, and `link` is the target for a link.

`archive` is a `number[]` of bytes (0..255). `kind` is `file`, `dir`, `symlink`
or `hardlink`. `mode` is the permission bits (`st_mode & 0o7777`); `mtime` is
seconds since the Unix epoch.

## Format

- Reading: ustar headers (including the ustar `prefix` field), pax extended
  headers (`x`, records `path`, `linkpath`, `size`, `mtime`), GNU long names
  (`L`) and long link targets (`K`), and v7 headers without a magic. Global pax
  headers (`g`) are skipped. Every header's checksum is verified.
- Writing: ustar headers with uid and gid 0 and empty user and group names;
  names longer than 100 bytes are split into the ustar `prefix` and `name`
  fields when a `/` boundary allows it, and otherwise written in a pax extended
  header (`path`, `linkpath`). The archive ends with two zero blocks and is
  padded to a 10240-byte record, like GNU tar and Python's `tarfile`.
- Paths are normalized on the way in and out: a leading `./` and trailing `/`
  are removed, the root entry (`.` or `./`) is skipped, and `create` refuses an
  empty path, an absolute path and any `..` component.
- Entry types other than regular files, directories, symlinks and hardlinks
  (devices, fifos, GNU sparse files) are refused with an error.
- gzip is not part of the format: wrap the bytes with the runtime's
  `gzip.decompress` / `gzip.compress` for a `.tar.gz`.
- Errors throw an `Error` whose message starts with `tar:`.

## Tests

```
tandem check tests/tar.tdm
tandem run tests/tar.tdm
```
