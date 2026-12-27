# ansi

SGR styling for a terminal, with no dependencies. Import it by its bare name:

```tandem
import { bold, red, bg256, strip } from "ansi";

const line = bold(red("ready"));
assert(strip(line) == "ready");
println(bg256("selected", 24));
```

The entry module exports `sgr`, the style helpers `bold`, `dim`, `italic`,
`underline`, `red`, `green`, `yellow`, `blue`, `magenta`, `cyan`, `white`,
`fg256`, `bg256`, and `strip` to take escape sequences back out.
