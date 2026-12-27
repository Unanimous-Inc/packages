# toml

Parse TOML documents into plain objects.

```tandem
import { parse } from "toml";

const config = parse(`
[server]
host = "localhost"
port = 8080

[[routes]]
path = "/health"
method = "GET"
`);

println(config["server"]["host"], config["server"]["port"]);
println(config["routes"][0]["path"]);
```

## API

- `parse(text: string): Record<string, any>` — parse a TOML document. Tables
  become nested objects, `[[name]]` arrays of tables become arrays of objects,
  and values become strings, numbers or booleans. Date and time literals are
  returned as their literal text. Malformed input throws an `Error` whose
  message starts with `toml: line N:`.
