# markdown

Render a CommonMark subset to HTML.

```tandem
import { render } from "markdown";

println(render("# Title\n\nSome *emphasised* text."));
// <h1>Title</h1>
// <p>Some <em>emphasised</em> text.</p>
```

## API

- `render(text)` — HTML for a Markdown document, with a newline after each
  block. CRLF and CR line endings are normalised to LF first.

## Supported syntax

- ATX headings `#` to `######`, with optional closing hashes.
- Paragraphs; soft line breaks stay as `\n`, hard breaks (two trailing spaces
  or a trailing backslash) become `<br />\n`.
- Emphasis and strong with `*` and `_` (CommonMark delimiter runs, including
  the rule of three; `_` does not open or close inside a word).
- Code spans with one or more backticks; a single leading and trailing space
  is stripped when both are present.
- Fenced code blocks (backticks or tildes, three or more) with an optional
  info string; the first word becomes `class="language-…"`. Indented code
  blocks (four spaces).
- Blockquotes, nested and with lazy continuation.
- Bullet lists (`-`, `*`, `+`) and ordered lists (`1.` or `1)`), nested, tight
  and loose; an ordered list starting at a number other than 1 gets
  `start="N"`.
- Thematic breaks (`---`, `***`, `___`, with optional spaces).
- Inline links and images with optional titles (`"…"`, `'…'`, `(…)`),
  angle-bracket destinations, and autolinks for URLs and email addresses.
- Backslash escapes of ASCII punctuation, and entities: the XML five
  (`&amp;`, `&lt;`, `&gt;`, `&quot;`, `&apos;`) plus numeric decimal and hex
  references.
- All text is HTML-escaped (`&`, `<`, `>`, `"`).

## Differences from CommonMark

- Raw HTML is escaped as text, not passed through: `<div>raw</div>` renders as
  `&lt;div&gt;raw&lt;/div&gt;` inside a paragraph. This is deliberate — the
  output is safe to place in a page without a sanitizer.
- Named entities beyond the XML five are not decoded; `&copy;` renders as
  `&amp;copy;`.
- Reference-style links (`[text][id]`), setext headings (underlined with
  `===`), HTML blocks and inline HTML are not supported.
- Tabs in indentation count as four spaces.

## Tests

```
tandem check tests/markdown.tdm
tandem run tests/markdown.tdm
```
