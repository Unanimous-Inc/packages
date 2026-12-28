# xml

Parse and write XML documents.

```tandem
import { parse, stringify, child, attr, text, find, findAll } from "xml";

const doc = parse(`
<catalog count="2">
  <book id="b1"><title>XML &amp; Friends</title></book>
  <book id="b2"><title>Second</title></book>
</catalog>
`);

println(attr(doc, "count"));                    // 2
println(attr(child(doc, "book"), "id"));        // b1
println(text(find(doc, "title")));              // XML & Friends
println(findAll(doc, "book").length);           // 2
println(stringify(doc));
```

## API

- `parse(text)` — the root element as an `XmlNode`. Throws an `Error` whose
  message starts with `xml:` and names the line when the document is not
  well-formed.
- `stringify(node)` — the node as XML text: elements with their attributes,
  text escaped (`&`, `<`, `>`), attributes escaped (`&`, `<`, `>`, `"`, tab,
  newline, carriage return), CDATA as `<![CDATA[...]]>` (a `]]>` inside is
  split across two sections), comments as `<!--...-->`, processing
  instructions as `<?target data?>`. An element with no children is written
  `<name/>`.
- `elements(node)` — the child elements, in order.
- `children(node, name)` — the child elements with that name.
- `child(node, name)` — the first child element with that name, or `null`.
- `attr(node, name)` — the attribute value, or `null`.
- `text(node)` — the concatenated text and CDATA of the node's direct
  children.
- `find(node, name)` — the first descendant element with that name in
  document order, or `null`.
- `findAll(node, name)` — every descendant element with that name, in
  document order.

## Nodes

Every node is an `XmlNode`: `{ kind, name, attrs, children, text }`.

- `kind` is `"element"`, `"text"`, `"cdata"`, `"comment"` or `"pi"`.
- An element has `name`, `attrs` (an object in document order) and
  `children`.
- A text, CDATA or comment node carries its content in `text`.
- A processing instruction carries its target in `name` and its data in
  `text`.

## Syntax

- Elements, attributes (double or single quoted), text, CDATA sections,
  comments and processing instructions.
- The five predefined entities (`&amp;`, `&lt;`, `&gt;`, `&quot;`, `&apos;`)
  and decimal or hexadecimal character references (`&#65;`, `&#x1F600;`).
  Unknown entities, unterminated references and references to characters XML
  does not allow throw.
- Attribute values normalize literal tabs and newlines to spaces, as XML
  requires; character references such as `&#10;` keep their character.
- A UTF-8 BOM and CRLF or CR line endings are accepted.
- The XML declaration is consumed and not kept in the tree; comments and
  processing instructions outside the root element are dropped.
- Adjacent text is merged into one text node; CDATA stays a separate node.

## Differences from Python's ElementTree

- Namespaces are kept as written: `ns:tag` is a literal name and `xmlns`
  declarations are ordinary attributes. ElementTree resolves them to
  `{uri}tag`.
- Comments, CDATA and processing instructions are nodes in the tree;
  ElementTree drops them unless its tree builder is configured to keep them,
  and it never keeps CDATA.
- `DOCTYPE` declarations are refused rather than parsed.
- `stringify` writes `<name/>` for an empty element; ElementTree writes
  `<name />`.

## Tests

```
tandem check tests/xml.tdm
tandem run tests/xml.tdm
```
