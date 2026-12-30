#let folio-mode = "$if(folio-mode)$$folio-mode$$else$light$endif$"
#let folio = (
  light: (
    bg: rgb("#FFFFFF"), bg-2: rgb("#F0F0EE"), panel: rgb("#F7F7F5"),
    ink: rgb("#0E0E0C"), ink-2: rgb("#2A2A26"), muted: rgb("#6B6B66"),
    line: rgb("#E2E2E2"), accent: rgb("#0E0E0C"), accent-2: rgb("#A3A39E"),
    banner: rgb("#F2F2F0"), banner-ink: rgb("#0E0E0C"), banner-title: rgb("#0E0E0C"),
    code: rgb("#7D12BA"), tint: 7%,
  ),
  paper: (
    bg: rgb("#F3EFE7"), bg-2: rgb("#EBE6DB"), panel: rgb("#FAF7F0"),
    ink: rgb("#0E0E0C"), ink-2: rgb("#2A2A26"), muted: rgb("#6B675F"),
    line: rgb("#D8D4CD"), accent: rgb("#2A4A3A"), accent-2: rgb("#4A7A60"),
    banner: rgb("#2A4A3A"), banner-ink: rgb("#EEF3EC"), banner-title: rgb("#FAF7F0"),
    code: rgb("#7D12BA"), tint: 7%,
  ),
  dark: (
    bg: rgb("#121513"), bg-2: rgb("#1E2420"), panel: rgb("#181C1A"),
    ink: rgb("#ECE8DF"), ink-2: rgb("#D3CEC3"), muted: rgb("#9A958B"),
    line: rgb("#313330"), accent: rgb("#9CCBAE"), accent-2: rgb("#74A88A"),
    banner: rgb("#1A241E"), banner-ink: rgb("#D3CEC3"), banner-title: rgb("#9CCBAE"),
    code: rgb("#D2A8FF"), tint: 14%,
  ),
).at(folio-mode)
#let folio-text = "Folio Text"
#let folio-display = "Folio Display"
#let folio-mono = "DejaVu Sans Mono"
#let folio-old = sys.version < version(0, 12)
#let folio-serif = ("Folio Serif", if folio-old { "Linux Libertine" } else { "Libertinus Serif" })

#let folio-length(x) = if type(x) == length { x.to-absolute() } else if x == auto { 25mm } else { x.length.to-absolute() }
#let folio-string(it) = {
  if type(it) == str { it } else if type(it) != content { "" }
  else if it.func() == smartquote { if it.at("double", default: true) { "\"" } else { "’" } }
  else if it.func() in (linebreak, parbreak) or it == [ ] { " " }
  else if it.has("text") { folio-string(it.text) }
  else if it.has("children") { it.children.map(folio-string).join("") }
  else if it.has("body") { folio-string(it.body) }
  else if it.has("child") { folio-string(it.child) }
  else { "" }
}
#let folio-find(it, kind) = {
  if type(it) == array { it.map(x => folio-find(x, kind)).flatten() }
  else if type(it) != content { () }
  else if it.func() == kind { (it,) }
  else { ("children", "body", "child").filter(k => it.has(k)).map(k => folio-find(it.at(k), kind)).flatten() }
}
#let folio-rows(it) = {
  let told = folio-find(it, metadata).map(m => m.value).filter(v => type(v) == dictionary and "folio-rows" in v).map(v => v.folio-rows)
  let counted = folio-find(it, table).map(t => t.children.len() / if type(t.columns) == array { calc.max(1, t.columns.len()) } else { t.columns })
  calc.max(0, ..told, ..counted)
}
#let folio-empty(it) = folio-string(it).trim() == "" and (image, figure, table, math.equation, raw).all(k => folio-find(it, k) == ())
#let folio-first(words) = {
  let words = words.replace(regex("\s+"), " ").trim()
  for m in words.matches(regex("[.!?][\"'”’)\]]*\s+|[。！？]")) {
    let first = words.slice(0, m.end).trim()
    let next = words.slice(m.end).clusters().at(0, default: "")
    if next == "" { break }
    let small = next == lower(next) and next != upper(next)
    let abbr = first.contains(regex("(?i)(\.[a-z]|(^|[\s(])(vs|cf|ca|al|approx|dr|mr|mrs|ms|prof|st))\.$$"))
    let no = first.contains(regex("(?i)(^|[\s(])(no|nos|fig|figs|eq|eqs|vol|pp|p|ch|sec)\.$$")) and next.contains(regex("\d"))
    if m.text.contains(regex("[。！？]")) or not (small or abbr or no) { words = first; break }
  }
  words.trim(regex("[.。]"), at: end)
}
#let folio-area(cols: 1) = {
  let edge = if type(page.margin) == dictionary { page.margin } else if page.margin == auto { (:) } else {
    (left: page.margin, right: page.margin, top: page.margin, bottom: page.margin)
  }
  let side(k) = folio-length(edge.at(k, default: 25mm))
  let foot = page.height - side("bottom")
  (width: (page.width - side("left") - side("right")) / cols, height: foot - side("top"), foot: foot)
}
#let folio-loose(limit, body) = {
  show regex("[^\s\p{Han}\p{Hiragana}\p{Katakana}\p{Hangul}\p{Thai}\p{Arabic}]{10,}"): it => context {
    let most = if type(limit) == function { limit() } else { limit.to-absolute() }
    let wide(words) = measure(text(words)).width > most
    if not wide(it.text) { it } else {
      for part in it.text.matches(regex("[^/?&=.,;:_-]*[/?&=.,;:_-]*")).map(m => m.text).filter(t => t != "") {
        let letters = part.clusters()
        if wide(part) and letters.len() > 9 {
          letters.slice(0, 3).join()
          for x in letters.slice(3, -4) { h(.001pt); x }
          h(.001pt)
          letters.slice(-4).join()
        } else { part }
        h(.001pt)
      }
    }
  }
  body
}
#let folio-balance(body) = layout(room => {
  let body = folio-loose(room.width, body)
  let tall(w) = measure(block(width: w, body)).height
  let (goal, low, high) = (tall(room.width), room.width * .4, room.width)
  for _ in range(9) {
    let half = (low + high) / 2
    if tall(half) > goal { low = half } else { high = half }
  }
  block(width: high, body)
})

#let horizontalrule = block(above: 1.7em, below: 1.7em, line(length: 100%, stroke: .6pt + folio.line))
#let blockquote(body) = block(
  width: 100%, inset: (x: 13pt), text(font: folio-serif, style: "italic", size: 1.07em, body),
)
#let folio-fitted(sizes, most, make) = layout(room => {
  let most = measure(box(height: most)).height
  let fits = sizes.filter(s => measure(block(width: room.width, make(s))).height <= most)
  let size = if fits == () { sizes.last() } else { fits.first() }
  let long = measure(block(width: room.width, make(size))).height > most
  if long { make(size) } else { folio-balance(make(size)) }
})
#let folio-side(it) = {
  let found = folio-find(it, metadata).map(m => m.value).filter(v => type(v) == dictionary and "folio-side" in v)
  if found == () { left } else { found.first().folio-side }
}
#let folio-th(body) = text(weight: 700, fill: folio.accent, body)
#let folio-kept(rows, body) = if rows > 24 { body } else {
  layout(room => {
    let tall = measure(block(width: room.width, body)).height
    block(width: 100%, breakable: tall > folio-area().height * .75, body)
  })
}
#let folio-table(rows, need, most, split, body) = {
  [#metadata((folio-rows: rows))]
  set table.cell(breakable: false) if not split
  if need < 25 { folio-kept(rows, body) } else {
    layout(room => {
      let em = measure(h(.88em)).width
      show table: set text(size: calc.max(.4, calc.min(1, .97 * room.width / (need * em))) * 1em)
      show table: it => folio-loose(most * 1em, it)
      folio-kept(rows, body)
    })
  }
}
#let folio-bare(caption, body) = folio-kept(folio-rows(body), {
  [#metadata(caption)<folio-bare>]
  block(below: .95em, ..if folio-old { (:) } else { (sticky: true) }, text(size: .9em, fill: folio.muted, caption))
  body
})
#let folio-stick = if folio-old { (:) } else { (sticky: true) }
#let folio-tab(body) = block(above: 1.6em, below: 1em, width: 100%, stroke: (bottom: .6pt + folio.line), ..folio-stick, block(
  inset: (x: 8pt, y: 5pt), stroke: (top: .6pt + folio.line, x: .6pt + folio.line), radius: (top: 3pt), text(size: .92em, weight: 600, body),
))
#let folio-tick(done) = box(
  width: .82em, height: .82em, baseline: .08em, radius: .18em, stroke: .6pt + folio.muted,
  if done { align(center + horizon, text(size: .72em, weight: 700, fill: folio.accent)[✓]) },
) + h(.12em)
#let folio-task(done) = box(width: .5625em + 7pt, folio-tick(done))
#let folio-together(above, body) = block(above: above, breakable: false, body)
#let folio-code(words) = if words.len() > 30 {
  highlight(fill: folio.bg-2, top-edge: 1em, bottom-edge: -.3em, text(fill: folio.code, raw(words)))
} else {
  box(fill: folio.bg-2, inset: (x: .28em), outset: (y: .26em), radius: .22em, text(fill: folio.code, raw(words)))
}
#let folio-box = (width: 100%, fill: folio.panel, stroke: .6pt + folio.line, radius: 4pt, inset: (x: 9pt, y: 8pt))
#let Skylighting(fill: none, number: false, start: 1, rows) = block(..folio-box, {
  for (i, row) in rows.enumerate() {
    if number { text(fill: folio.muted, raw(str(start + i) + "  ")) }
    row
    if i + 1 < rows.len() { linebreak() }
  }
})
#let folio-output(words) = {
  show raw.where(block: true): set block(fill: none, stroke: none, inset: 0pt)
  raw(block: true, words)
}
$if(folio-dark)$
#let folio-tok(colour, words) = text(fill: colour, raw(words))
#let (KeywordTok, ControlFlowTok, BuiltInTok, AttributeTok, DataTypeTok, ExtensionTok, PreprocessorTok) = (folio-tok.with(rgb("#FF9B94")),) * 7
#let (StringTok, CharTok, SpecialStringTok, VerbatimStringTok, ImportTok) = (folio-tok.with(rgb("#A5D6FF")),) * 5
#let (DecValTok, BaseNTok, FloatTok, ConstantTok, SpecialCharTok) = (folio-tok.with(rgb("#79C0FF")),) * 5
#let (CommentTok, AnnotationTok, CommentVarTok, DocumentationTok, InformationTok, RegionMarkerTok) = (folio-tok.with(folio.muted),) * 6
#let (NormalTok, OperatorTok, OtherTok) = (folio-tok.with(folio.ink),) * 3
#let (AlertTok, ErrorTok, WarningTok) = (folio-tok.with(rgb("#FF8A8A")),) * 3
#let FunctionTok = folio-tok.with(rgb("#D2A8FF"))
#let VariableTok = folio-tok.with(rgb("#FFB27A"))
$endif$

#let folio-boxed(it) = type(it.kind) == str and it.kind.starts-with("quarto-callout-")
#let folio-still = state("folio-still", 0)
#let folio-nth = counter("folio-figure")
#let folio-float(cols, it) = {
  folio-nth.step()
  place([#metadata(none)<folio-spot>])
  context {
    let (n, spots) = (folio-nth.get().first(), query(<folio-spot>))
    let at = if n <= spots.len() { spots.at(n - 1).location().position() } else { (page: 0, y: 0pt) }
    let area = folio-area(cols: cols)
    let tall = measure(block(width: area.width, it)).height
    let room = at.page == 1 and at.y + tall + 30pt < area.foot
    if tall > area.height { set block(breakable: true); it }
    else if folio-still.get() > 0 or room and n == 1 { it }
    else { place(if room { bottom } else { auto }, float: true, it) }
  }
}

#let folio-icons = (
  "#0758e5": "<path d='M8 15A7 7 0 1 1 8 1a7 7 0 0 1 0 14zm0 1A8 8 0 1 0 8 0a8 8 0 0 0 0 16z'/><path d='m8.93 6.588-2.29.287-.082.38.45.083c.294.07.352.176.288.469l-.738 3.468c-.194.897.105 1.319.808 1.319.545 0 1.178-.252 1.465-.598l.088-.416c-.2.176-.492.246-.686.246-.275 0-.375-.193-.304-.533L8.93 6.588zM9 4.5a1 1 0 1 1-2 0 1 1 0 0 1 2 0z'/>",
  "#00a047": "<path d='M2 6a6 6 0 1 1 10.174 4.31c-.203.196-.359.4-.453.619l-.762 1.769A.5.5 0 0 1 10.5 13a.5.5 0 0 1 0 1 .5.5 0 0 1 0 1l-.224.447a1 1 0 0 1-.894.553H6.618a1 1 0 0 1-.894-.553L5.5 15a.5.5 0 0 1 0-1 .5.5 0 0 1 0-1 .5.5 0 0 1-.46-.302l-.761-1.77a1.964 1.964 0 0 0-.453-.618A5.984 5.984 0 0 1 2 6zm6-5a5 5 0 0 0-3.479 8.592c.263.254.514.564.676.941L5.83 12h4.342l.632-1.467c.162-.377.413-.687.676-.941A5 5 0 0 0 8 1z'/>",
  "#eb9113": "<path d='M7.938 2.016A.13.13 0 0 1 8.002 2a.13.13 0 0 1 .063.016.146.146 0 0 1 .054.057l6.857 11.667c.036.06.035.124.002.183a.163.163 0 0 1-.054.06.116.116 0 0 1-.066.017H1.146a.115.115 0 0 1-.066-.017.163.163 0 0 1-.054-.06.176.176 0 0 1 .002-.183L7.884 2.073a.147.147 0 0 1 .054-.057zm1.044-.45a1.13 1.13 0 0 0-1.96 0L.165 13.233c-.457.778.091 1.767.98 1.767h13.713c.889 0 1.438-.99.98-1.767L8.982 1.566z'/><path d='M7.002 12a1 1 0 1 1 2 0 1 1 0 0 1-2 0zM7.1 5.995a.905.905 0 1 1 1.8 0l-.35 3.507a.552.552 0 0 1-1.1 0L7.1 5.995z'/>",
  "#cc1914": "<path d='M8 15A7 7 0 1 1 8 1a7 7 0 0 1 0 14zm0 1A8 8 0 1 0 8 0a8 8 0 0 0 0 16z'/><path d='M7.002 11a1 1 0 1 1 2 0 1 1 0 0 1-2 0zM7.1 4.995a.905.905 0 1 1 1.8 0l-.35 3.507a.552.552 0 0 1-1.1 0L7.1 4.995z'/>",
  "#fc5300": "<path d='M9.97 4.88l.953 3.811C10.158 8.878 9.14 9 8 9c-1.14 0-2.159-.122-2.923-.309L6.03 4.88C6.635 4.957 7.3 5 8 5s1.365-.043 1.97-.12zm-.245-.978L8.97.88C8.718-.13 7.282-.13 7.03.88L6.274 3.9C6.8 3.965 7.382 4 8 4c.618 0 1.2-.036 1.725-.098zm4.396 8.613a.5.5 0 0 1 .037.96l-6 2a.5.5 0 0 1-.316 0l-6-2a.5.5 0 0 1 .037-.96l2.391-.598.565-2.257c.862.212 1.964.339 3.165.339s2.303-.127 3.165-.339l.565 2.257 2.391.598z'/>",
)
#let folio-icon(icon, colour) = {
  let own = folio-icons.at(colour.to-hex(), default: none)
  if own == none { return { text(fill: colour, icon); h(.55em) } }
  let art = "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 16 16' fill='" + colour.to-hex() + "'>" + own + "</svg>"
  box(width: .95em, height: .72em, align(center + horizon, box(height: .95em, if sys.version < version(0, 13) { image.decode(art, format: "svg", height: .95em) } else { image(bytes(art), format: "svg", height: .95em) })))
  h(.48em)
}
#let folio-callout(title, body, icon, colour) = layout(room => {
  let box-of(breakable, sticky) = block(
    width: 100%, radius: 7pt, breakable: breakable, stroke: .6pt + folio.line, inset: (x: 13pt, y: 11pt),
    fill: color.mix((colour, folio.tint), (folio.bg, 100% - folio.tint), space: rgb), {
      set text(size: .92em)
      folio-still.update(n => n + 1)
      block(width: 100%, below: 0pt, breakable: false, ..sticky, { if icon != none { folio-icon(icon, colour) }; text(weight: 600, title) })
      if not folio-empty(body) { block(width: 100%, above: 8pt, body) }
      folio-still.update(n => n - 1)
    },
  )
  let short = measure(block(width: room.width, box-of(true, (:)))).height < 260pt
  box-of(not short, if short { (:) } else { folio-stick })
})
#let callout(body: [], title: [], background_color: none, icon: none, icon_color: black, ..more) = [
  #metadata((title: title, body: body, icon: icon, colour: icon_color))
  #folio-callout(title, body, icon, icon_color)
]
#show figure: it => {
  if not folio-boxed(it) { return it }
  let parts = folio-find(it.body, metadata).map(m => m.value).find(v => type(v) == dictionary and "colour" in v)
  if parts == none { return it }
  let name = it.kind.slice("quarto-callout-".len())
  let head = [#upper(name.first())#name.slice(1)~#it.counter.display(it.numbering)]
  let title = if folio-empty(parts.title) { head } else [#head: #parts.title]
  align(left, folio-callout(title, parts.body, parts.icon, parts.colour))
}

#let folio-contents(depth) = {
  query(heading.where(outlined: true)).filter(it => it.level <= depth).map(it => {
    let top = it.level == 1
    let at = it.location()
    let no = if it.numbering != none { [#numbering(it.numbering, ..counter(heading).at(at))#h(.5em)] }
    link(at, block(
      width: 100%, above: .8em, below: .8em, breakable: false, inset: (left: 7pt * (it.level - 1)),
      text(size: if top { 1em } else { .94em }, fill: if top { folio.ink-2 } else { folio.muted }, grid(
        columns: (1fr, auto), column-gutter: 8pt, no + it.body,
        text(fill: folio.muted, number-width: "tabular", str(counter(page).at(at).first())),
      )),
    ))
  })
}
#let folio-listed(name, gap, items) = {
  let first = calc.min(3, items.len())
  block(breakable: false, below: gap, { block(below: 1em, name); items.slice(0, first).join() })
  items.slice(first).join()
}
#let folio-floats() = {
  let (fig, tbl) = ((), ())
  for f in query(figure.where(outlined: true)) {
    if f.caption == none { continue }
    let no = if f.numbering != none { numbering(f.numbering, ..f.counter.at(f.location())) }
    let item = (at: f.location(), word: f.supplement, no: no, words: folio-string(f.caption.body), picture: folio-find(f.body, image).at(0, default: none))
    if f.kind in ("quarto-float-fig", image) { fig.push(item) }
    if f.kind in ("quarto-float-tbl", table) { tbl.push(item) }
  }
  for t in query(<folio-bare>) { tbl.push((at: t.location(), word: [Table], no: none, words: folio-string(t.value), picture: none)) }
  (fig: fig, tbl: tbl.sorted(key: t => t.at.page() * 100000 + t.at.position().y.pt()))
}
#let folio-thumb(picture) = {
  let file = picture.at("source", default: picture.at("path", default: none))
  box(
    width: 30pt, height: 22pt, radius: 3pt, clip: true, fill: white, stroke: .5pt + folio.line,
    if file == none { picture } else { image(file, width: 100%, height: 100%, fit: "cover") },
  )
}
#let folio-rail(floats) = {
  floats.map(f => {
    let own = if f.no == none { f.words.trim().match(regex("^((?:Figure|Table|Fig\\.?)\\s*[\\w.]*\\d\\w*)\\s*[:.]\\s*")) }
    let words = {
      block(below: .5em, text(font: folio-mono, size: .76em, fill: folio.accent, if own != none { own.captures.first() } else [#f.word#if f.no != none [~#f.no]]))
      block(above: 0pt, text(size: .94em, weight: 600, fill: folio.ink, folio-first(if own != none { f.words.trim().slice(own.end) } else { f.words })))
    }
    link(f.at, block(above: 1.05em, below: 1.05em, breakable: false, if f.picture == none { words } else {
      grid(columns: (30pt, 1fr), column-gutter: 7pt, align: horizon, folio-thumb(f.picture), words)
    }))
  })
}

#let folio-page(
  title: none, subtitle: none, authors: (), date: none, modified: none, categories: (), keywords: (), abstract: none,
  labels: (:), lang: "en", region: none, paper: "a4", margin: (:), font: none, faces: (), fontsize: 10pt,
  letter: none, section-numbering: none, toc: false, toc-title: [Contents], toc-depth: 3, cols: 1, doc,
) = {
  let c = folio
  let body-font = if font == none { folio-text } else { font }
  let display = if font == none { folio-display } else { font }
  let given = if margin == none { (:) } else { margin }
  let edge = (x: 25mm, y: 25mm) + given
  let (lang, ..rest) = lang.split("-")
  let region = if region == none { rest.find(r => r.len() == 2) } else { region }

  set document(title: folio-string(title), author: authors.map(a => folio-string(a.name)), keywords: keywords.map(folio-string))
  set page(paper: paper, fill: c.bg, columns: 1, numbering: "1", header: [], footer: context align(center,
    text(size: 8pt, fill: c.muted, number-width: "tabular", counter(page).display("1"))))
  set page(margin: edge) if margin != none
  set page(footer: context if counter(page).final().first() > 1 {
    align(center, text(size: 8pt, fill: c.muted, number-width: "tabular", counter(page).display("1")))
  }) if letter != none

  set text(font: body-font, size: fontsize, fill: c.ink, lang: lang, region: region)
  set par(leading: .74em, justify: false)
  show: it => if folio-old { show par: set block(spacing: 1.32em); it } else { set par(spacing: 1.32em); it }
  set block(spacing: 1.32em)
  set footnote.entry(separator: line(length: 26%, stroke: .5pt + c.line), gap: .55em, indent: 0em)
  show footnote.entry: set text(size: .94em, fill: c.muted)
  show raw: set text(font: folio-mono, size: 1.02em)
  show: it => faces.fold(it, (body, face) => { 
    let more = if face.first() == "Han" { "\u{3000}-\u{303F}\u{30FB}\u{30FC}\u{FF00}-\u{FFEF}" }
    show regex("[\\p{" + face.first() + "}" + more + "]+"): set text(font: face.last())
    body
  })
  show raw.where(block: true): set text(size: .98em)
  show raw.where(block: true): set par(leading: .62em)

  if letter != none {
    set text(size: 11pt)
    let tag(it) = block(below: 6.5pt, text(size: 9pt, weight: 600, fill: c.muted, it))
    let name = text(font: display, size: 24pt, weight: 700, tracking: -.022em, folio-loose(() => folio-area().width * .5, authors.map(a => a.name).join[, ]))
    let from = { set par(leading: .5em); set text(size: 9.75pt); letter.from.join(linebreak()) }
    let top(fill, stroke, inset, colour, soft) = block(width: 100%, fill: fill, radius: 9.5pt, inset: inset, below: 24pt, stroke: stroke, breakable: false, grid(
      columns: (auto, 1fr), column-gutter: 24pt, align: (left + horizon, right + horizon),
      { set par(leading: .36em); layout(room => block(width: calc.min(measure(name).width, room.width, folio-area().width * .56), text(fill: colour, name))) }, text(fill: soft, folio-loose(() => folio-area().width * .4, from)),
    ))
    if authors != () or letter.from != () {
      if letter.plain {
        top(none, none, 0pt, c.accent, c.muted)
        v(-12pt)
        line(length: 100%, stroke: .6pt + c.line)
        v(12pt)
      } else { top(c.banner, none, (x: 22pt, y: 21pt), c.banner-title, c.banner-ink) }
    }
    block(below: 26pt, grid(
      columns: (1fr, auto), column-gutter: 24pt,
      if letter.to != () { tag[To]; block(above: 0pt, { set par(leading: .56em); folio-loose(() => folio-area().width * .6, letter.to.join(linebreak())) }) },
      if date != none { tag[Date]; block(above: 0pt, text(font: folio-serif, size: 1.04em, style: "italic", fill: c.muted, date)) },
    ))
    if title != none { block(below: 19pt, ..folio-stick, { set par(leading: .4em); text(font: display, size: 15.5pt, weight: 600, tracking: -.01em, folio-loose(() => folio-area().width, title)) }) }
  } else if title != none {
    block(width: 100%, fill: c.banner, radius: 9.5pt, inset: (x: 23pt, top: 25pt, bottom: 23pt), below: 17pt, {
      set text(fill: c.banner-ink)
      set par(leading: .36em)
      set block(spacing: 17pt)
      block(folio-fitted((2.85, 2.5, 2.2, 1.9, 1.65, 1.45), 12.6em, s => text(font: display, size: s * 1em, weight: 700, tracking: -.022em, fill: c.banner-title, title)))
      if subtitle != none { block(folio-fitted((1.24, 1.12, 1), 8em, s => text(size: s * 1em, { set par(leading: .55em); subtitle }))) }
      if categories != () {
        let soft = color.mix((c.banner-ink, 70%), (c.banner, 30%), space: rgb)
        block(above: 15pt, categories.map(t => box(
          stroke: .5pt + soft, radius: 3.5pt, inset: (x: 5pt, y: 3.2pt), text(size: .68em, fill: soft, upper(t)),
        )).join(h(4pt)))
      }
    })
  }
  let label(it) = text(size: .76em, weight: 600, fill: c.muted, it)
  let value(it) = text(font: folio-serif, size: .98em, style: "italic", fill: c.muted, it)
  let pair(..cells) = block(below: 13pt, folio-loose(() => folio-area().width * .47, grid(columns: (1fr, 1fr), column-gutter: 14pt, row-gutter: 6pt, ..cells)))
  let steady(body) = folio-loose(() => { let w = folio-area(cols: cols).width; calc.min(w * .95, calc.max(w * .45, measure(h(22em)).width)) }, body)
  let who = labels.at("authors", default: [Author])
  let when = labels.at("date", default: [Published])
  let then = if modified != none { label(labels.at("modified", default: [Modified])) }
  let later = if modified != none { value(modified) }
  let where = ()
  for p in authors.map(a => a.places).flatten() { if not where.any(q => folio-string(q) == folio-string(p)) { where.push(p) } }
  let crowd = if where == () { authors.len() > 6 } else { authors.len() > 3 and where.len() < authors.map(a => a.places.len()).sum() }
  let raised(it) = text(font: body-font, size: .64em, baseline: -.42em, style: "normal", it)
  let names = authors.map(a => {
    a.name
    if where.len() > 1 { h(.08em); raised(a.places.map(p => str(where.position(q => folio-string(q) == folio-string(p)) + 1)).join(",")) }
  }).join([, ])
  if letter != none { } else if crowd and where != () {
    let spots = where.enumerate().map(((i, p)) => if where.len() < 2 { value(p) } else { set par(hanging-indent: .8em); value({ box(width: .82em, raised(str(i + 1))); p }) })
    pair(label(who), label(labels.at("places", default: [Affiliations])), value(names), stack(spacing: 7pt, ..spots))
    if date != none { pair(label(when), then, value(date), later) }
  } else if crowd {
    if date != none { pair(label(who), label(when), value(names), value(date)) } else { block(below: 13pt, { block(below: 6pt, label(who)); block(above: 0pt, value(names)) }) }
    if modified != none { pair(then, [], later) }
  } else if authors.any(a => a.places != ()) {
    pair(label(who), label(labels.at("places", default: [Affiliations])), ..authors.map(a => (value(a.name), value(a.places.join[, ]))).flatten())
    if date != none { pair(label(when), then, value(date), later) }
  } else if authors != () {
    pair(label(who), if date != none { label(when) }, stack(spacing: 6pt, ..authors.map(a => value(a.name))), if date != none { value(date) })
    if modified != none { pair(then, [], later) }
  } else if date != none { pair(label(when), then, value(date), later) }
  let part(name, body) = {
    block(above: 15pt, below: 7.5pt, text(size: .8em, fill: c.ink-2, upper(name)))
    block(above: 0pt, below: 18pt, { set text(size: .92em); set par(leading: .68em); steady(body) })
  }
  if abstract != none and letter == none { part(labels.at("abstract", default: [Abstract]), abstract) }
  if keywords != () and letter == none { part(labels.at("keywords", default: [Keywords]), keywords.join[, ]) }
  if toc and letter == none {
    context {
      let found = folio-floats()
      let rail = found.fig.len() + found.tbl.len() > 0
      let name = if found.tbl == () [Figures] else if found.fig == () [Tables] else [Figures and tables]
      set text(size: .86em)
      set par(leading: .42em)
      show footnote: none
      block(above: 18pt, below: 24pt, grid(
        columns: if rail { (1fr, 1fr) } else { (1fr,) }, column-gutter: 26pt,
        folio-loose(() => folio-area().width * if rail { .32 } else { .8 }, folio-listed(label(toc-title), .8em, folio-contents(toc-depth))),
        ..if rail { (folio-loose(() => folio-area().width * .34, folio-listed(label(name), 1.05em, folio-rail(found.fig) + folio-rail(found.tbl))),) },
      ))
    }
  }

  set heading(numbering: if section-numbering == "1.1.a" { "1.1.1" } else { section-numbering })
  show heading: set text(font: display, weight: 600, fill: c.accent, hyphenate: false, tracking: -.008em)
  show heading: set par(leading: .4em)
  show heading: set block(above: 1.9em, below: .85em)
  show heading.where(level: 1): set text(size: 1.62em, fill: c.ink)
  show heading.where(level: 1): set block(width: 100%, inset: (bottom: .5em), stroke: (bottom: .6pt + c.line), below: .95em)
  show heading.where(level: 2): set text(size: 1.38em)
  show heading.where(level: 3): set text(size: 1.18em)
  let underlined(it) = underline(stroke: .8pt + c.accent-2, offset: .19em, it)
  show link: underlined
  show ref: underlined
  set list(marker: text(fill: c.accent)[•], indent: 9pt, body-indent: 7pt)
  set enum(indent: 9pt, body-indent: 7pt, numbering: (..n) => text(fill: c.accent, numbering("1.", ..n)))
  show quote.where(block: true): it => blockquote(it.body)
  show raw.where(block: true): set block(..folio-box)
  show raw.where(block: true): it => if folio-mode == "dark" and it.lang != none { raw(it.text, block: true) } else { it }
  show <refs>: set par(hanging-indent: 1.5em)

  show image: it => context {
    let plain = box(radius: 2.4%, clip: true, it)
    if not (it.width, it.height).all(x => x == auto or type(x) == length or type(x) == relative and x.ratio == 0%) { return plain }
    let (full, area) = (measure(it), folio-area(cols: cols))
    let w = if it.width == auto and it.height == auto { calc.min(full.width, area.width) } else { full.width }
    if full.width == 0pt { return plain }
    let h = full.height * (w / full.width)
    let share = calc.min(1, area.width / w, area.height * .8 / h)
    if share > .999 { return plain }
    let file = it.at("source", default: it.at("path", default: none))
    if file == none { return plain }
    image(file, width: w * share, height: h * share, alt: it.at("alt", default: none))
  }
  show math.equation.where(block: true): it => context {
    let (need, room) = (measure(it).width, folio-area(cols: cols).width)
    if need <= room { return it }
    set text(size: calc.max(.5, room / need) * 1em)
    it
  }
  set figure(gap: .95em)
  show figure: set block(above: 1.7em, below: 2em)
  set figure.caption(separator: [:#h(.28em, weak: true)])
  show figure.caption: set align(left)
  show figure.caption: set text(size: .9em, fill: c.muted)
  show figure.caption: set par(leading: .6em)
  show figure.caption: it => layout(room => folio-loose(room.width, it))
  set place(clearance: 2.5em)
  show figure: it => {
    let side = folio-side(it.body)
    show figure.caption: set align(side)
    show figure: set figure(outlined: false) if not folio-boxed(it)
    show figure: part => layout(room => folio-loose(room.width, part))
    let long = folio-rows(it.body) > 24 or it.kind == "quarto-float-lst"
    if folio-boxed(it) { it }
    else if it.kind in ("quarto-float-fig", image) and it.outlined and it.placement == none { folio-float(cols, it) }
    else {
      context {
        let area = folio-area(cols: cols)
        let long = long or measure(block(width: area.width, it.body)).height > area.height * .75
        if long and not folio-old { show figure.caption: set block(sticky: true); set block(breakable: true); it }
        else { set block(breakable: long); it }
      }
    }
  }
  set table(
    inset: (x: .8em, y: .68em),
    stroke: (x, y) => (top: if y == 0 { .6pt + c.line }, bottom: .6pt + c.line),
  )
  set table.hline(stroke: .9pt + c.accent)
  show table: set text(size: .88em, number-width: "tabular")
  show table: set align(left)
  show table: set par(leading: .5em)

  if letter != none { set text(size: 11pt); steady(doc) }
  else if cols == 1 { steady(doc) } else { columns(cols, steady(doc)) }
}
