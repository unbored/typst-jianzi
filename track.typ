// This module has no dependency on a score renderer. Its items are opaque
// data until render-item produces a complete box and a local horizontal anchor.
#let split-track(source, separator: none, periods: false) = {
  let parts = ()
  let buffer = ""
  let brackets = ()
  let quoted = false
  let characters = source.clusters()
  for (index, character) in characters.enumerate() {
    // Quotes delimit opaque natural input; brackets and separators inside
    // them are not track syntax. Single quotes do not nest or escape.
    if character == "'" { quoted = not quoted; buffer += character; continue }
    if quoted { buffer += character; continue }
    if character in ("[", "{", "(") { brackets.push(character) }
    if character in ("]", "}", ")") {
      assert(brackets.len() > 0, message: "jianzi track: unmatched closing bracket")
      let opening = brackets.pop()
      assert((opening, character) in (("[", "]"), ("{", "}"), ("(", ")")),
        message: "jianzi track: mismatched brackets")
    }
    let period-break = (periods and character == "。" and
      not characters.slice(0, index).fold("", (text, character) => text + character).trim().ends-with(",") and
      not characters.slice(index + 1).fold("", (text, character) => text + character).trim().starts-with(","))
    if brackets.len() == 0 and character == separator {
      parts.push(buffer)
      buffer = ""
    } else if (brackets.len() == 0 and separator == none and
        (character.contains(regex("\\s")) or period-break)) {
      if buffer != "" { parts.push(buffer); buffer = "" }
      if character == "。" { parts.push(character) }
    } else { buffer += character }
  }
  assert(not quoted, message: "jianzi track: unclosed single quote")
  assert(brackets.len() == 0, message: "jianzi track: unclosed group")
  if buffer != "" or separator != none { parts.push(buffer) }
  parts
}

#let horizontal(members, reference: 0) = {
  assert(reference < members.len(), message: "jianzi track: reference index out of range")
  (kind: "horizontal", members: members, reference: reference)
}

// Only annotation text is segmented into library names. Ordinary natural
// input remains one jianzi, even when it combines several known components.
#let annotation-members(source, names, parse) = {
  let members = ()
  let remaining = source
  assert(not source.contains(regex("\\s")), message: "jianzi track: spaces are not allowed inside a[]")
  while remaining != "" {
    assert(not remaining.starts-with("a[") and not remaining.starts-with("a{"),
      message: "jianzi track: nested annotation boxes are not allowed")
    let end = none
    let quoted-token = if remaining.starts-with("'") { remaining.match(regex("^'[^']*'")) } else { none }
    if remaining.starts-with("(") or remaining.match(regex("^g[0-9]*\\[")) != none {
      let depth = 0
      let opening = if remaining.starts-with("(") { "(" } else { "[" }
      let closing = if opening == "(" { ")" } else { "]" }
      let quoted = false
      for (offset, character) in remaining.clusters().enumerate() {
        if character == "'" { quoted = not quoted; continue }
        if quoted { continue }
        if character == opening { depth += 1 }
        if character == closing {
          depth -= 1
          if depth == 0 { end = offset + 1; break }
        }
      }
      assert(end != none, message: "jianzi track: unclosed group")
    }
    let token = if quoted-token != none {
      quoted-token.text
    } else if end != none {
      remaining.clusters().slice(0, end).join()
    } else {
      names.find(name => remaining.starts-with(name))
    }
    if token == none { token = remaining.clusters().first() }
    let member = parse(token, names)
    remaining = remaining.slice(token.len())
    members.push(member)
  }
  assert(members.len() > 0, message: "jianzi track: empty group member")
  assert(members.len() <= 4, message: "jianzi track: annotations allow at most four members")
  members
}

#let parse-member(source, names) = {
  let source = source.trim()
  assert(source != "", message: "jianzi track: empty group member")
  assert(not source.contains("，"), message: "jianzi track: use ASCII commas")
  let joined = split-track(source, separator: ",")
  if joined.len() > 1 {
    horizontal(joined.map(part => parse-member(part, names)))
  } else if source.starts-with("'") {
    assert(source.match(regex("^'[^']+'$")) != none,
      message: "jianzi track: expected one non-empty quoted natural input")
    // Keep the renderer and semantic representation unchanged: the core
    // already supports natural input quoted inside a parenthesized formula.
    (kind: "normal", text: "(" + source + ")")
  } else if source.starts-with("a[") or source.match(regex("^g[0-9]*\\[")) != none {
    assert(source.ends-with("]"), message: "jianzi track: unclosed group")
    let opening = source.position("[")
    let prefix = source.slice(0, opening)
    let inner = source.slice(opening + 1, source.len() - 1)
    if prefix == "a" {
      // Split columns before segmenting names: each column keeps its own
      // vertical stack, size and bottom alignment.
      let columns = split-track(inner, separator: ",").map(column => (
        kind: "annotation", members: annotation-members(column, names, parse-member),
      ))
      if columns.len() == 1 { columns.first() } else { horizontal(columns) }
    } else {
      let members = split-track(inner, separator: ",").map(part => parse-member(part, names))
      let reference = if prefix == "g" { 0 } else { int(prefix.slice(1)) }
      horizontal(members, reference: reference)
    }
  } else {
    assert(not source.contains(regex("[\\[\\]{},\\s]")), message: "jianzi track: invalid member syntax")
    assert(source != "_" and source != "|", message: "jianzi track: placeholders are only allowed at top level")
    (kind: "normal", text: source)
  }
}

// Scopes annotate ordinary members without shrinking explicit a[] twice;
// explicit gN[] groups retain their reference indices.
#let annotate-member(data, names) = {
  if data.kind == "normal" {
    parse-member("a[" + data.text + "]", names)
  } else if data.kind == "horizontal" {
    data + (members: data.members.map(member => annotate-member(member, names)))
  } else { data }
}

#let parse-track(source, names: (), annotation: false) = {
  assert(type(source) == str, message: "jianzi track: source must be a string")
  let tokens = ()
  for token in split-track(source, periods: true) {
    if (tokens.len() > 0 and
        (token.starts-with(",") or tokens.last().ends-with(","))) {
      tokens.push(tokens.pop() + token)
    } else { tokens.push(token) }
  }
  let items = ()
  for token in tokens {
    if token == "|" { continue }
    if token == "。" {
      assert(items.len() > 0 and items.last() != none,
        message: "jianzi track: a period must follow a visible item")
      let preceding = items.pop()
      let period = (kind: "normal", text: "。")
      // Keep the preceding reference unchanged. An annotation column remains
      // one member rather than receiving punctuation inside its vertical stack.
      items.push(if preceding.kind == "horizontal" {
        preceding + (members: preceding.members + (period,))
      } else {
        (kind: "horizontal", members: (preceding, period), reference: 0)
      })
    } else if token.starts-with("a{") and token.ends-with("}") {
      items += parse-track(token.slice(2, token.len() - 1), names: names, annotation: true)
    } else {
      items.push(if token == "_" { none } else {
        if annotation {
          let members = split-track(token, separator: ",").map(part => {
            if part.starts-with("a[") or part.match(regex("^g[0-9]*\\[")) != none {
              annotate-member(parse-member(part, names), names)
            } else { parse-member("a[" + part + "]", names) }
          })
          if members.len() == 1 { members.first() } else { horizontal(members) }
        } else { parse-member(token, names) }
      })
    }
  }
  items
}

#let make-track(render, descent, names: ()) = {
  // All outputs have this fixed height, even a half-height annotation. The
  // score renderer scales the whole box; it must not trim its empty upper half.
  let unit = 20pt
  let vertical-gap = unit * 0.04

  let render-member(data) = {
    if data.kind == "normal" {
      // Use the renderer's em cell, not each fallback glyph's ink bounds.
      // Otherwise shorter glyphs are enlarged and no longer match the SVG size.
      let content = text(size: unit, weight: "regular", baseline: 0pt,
        top-edge: unit * (1 - descent), bottom-edge: -unit * descent)[#render(data.text)]
      let bounds = measure(content)
      assert(bounds.width > 0pt and bounds.height > 0pt,
        message: "jianzi track: a member must render non-empty content")
      let factor = unit / bounds.height
      let width = bounds.width * factor
      (
        body: box(width: width, height: unit, baseline: 0pt,
          scale(factor * 100%, origin: top + left, reflow: true, content)),
        anchor-x: width / 2,
      )
    } else if data.kind == "annotation" {
      let members = data.members.map(render-member)
      let count = members.len()
      let member-height = if count == 1 { unit / 2 } else {
        (unit - vertical-gap * (count - 1)) / count
      }
      let factor = member-height / unit
      let widths = members.map(member => measure(member.body).width * factor)
      let width = calc.max(..widths)
      let body = box(width: width, height: unit, baseline: 0pt)[
        #for (index, member) in members.enumerate() {
          let offset-y = if count == 1 { unit / 2 } else {
            index * (member-height + vertical-gap)
          }
          place(top + left, dx: (width - widths.at(index)) / 2, dy: offset-y,
            scale(factor * 100%, origin: top + left, reflow: true, member.body))
        }
      ]
      // A single horizontal row retains its selected member's anchor after
      // shrinking, just like a full-size horizontal group.
      (body: body, anchor-x: if count == 1 { members.first().anchor-x * factor } else { width / 2 })
    } else {
      assert(data.kind == "horizontal", message: "jianzi track: invalid item kind")
      let members = data.members.map(render-member)
      let widths = members.map(member => measure(member.body).width)
      let width = widths.fold(0pt, (total, value) => total + value)
      let anchor = 0pt
      let body = box(width: width, height: unit, baseline: 0pt)[
        #let offset-x = 0pt
        #for (index, member) in members.enumerate() {
          place(top + left, dx: offset-x, member.body)
          offset-x += widths.at(index)
        }
      ]
      for index in range(data.reference) { anchor += widths.at(index) }
      anchor += members.at(data.reference).anchor-x
      (body: body, anchor-x: anchor)
    }
  }

  (parse: parse-track.with(names: names), render-item: render-member)
}
