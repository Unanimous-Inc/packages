# args

Parse command-line arguments against a declared option list.

```tandem
import { boolOpt, stringOpt, numberOpt, listOpt, parse, flag, value, numberValue, list, usage } from "args";

const options = [
  boolOpt("verbose", "v", "print more"),
  stringOpt("profile", "p", "dev", "build profile"),
  numberOpt("jobs", "j", "1", "parallel jobs"),
  listOpt("include", "I", "extra include path"),
];

const parsed = parse(argv, options);
if (flag(parsed, "verbose")) {
  println("profile", value(parsed, "profile"), "jobs", numberValue(parsed, "jobs"));
}
```

## Options

- `boolOpt(name, short, help)` — a flag, false unless given; `--no-<name>` turns it off.
- `stringOpt(name, short, default, help)` — a text value.
- `numberOpt(name, short, default, help)` — a value that must parse as a finite number.
- `listOpt(name, short, help)` — a value that may be repeated; each occurrence appends.

## Syntax

- `--name value` and `--name=value` for long options.
- `-n value`, `-n=value` and `-nvalue` for short options; boolean short options cluster as `-abc`.
- `--no-name` turns a boolean long option off.
- `--` ends option parsing; every later word is a positional.
- Unknown options, missing values and non-numeric values for a number option throw an `Error` whose message starts with `args:`.

## Reading the result

- `flag(parsed, name)` — boolean, false when unset.
- `value(parsed, name)` — string, the default when unset.
- `numberValue(parsed, name)` — number, 0 when unset.
- `list(parsed, name)` — string array, empty when unset.
- `given(parsed, name)` — whether the option appeared on the command line.
- `parsed.positionals` — the words that were not options.
- `usage(program, options)` — help text with one aligned line per option and the default named.

## Tests

```
tandem check tests/args.tdm
tandem run tests/args.tdm
```
