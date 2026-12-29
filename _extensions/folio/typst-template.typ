// folio's look for PDF, drawn by Typst. The colours are the ones in folio.scss.
#let folio-mode = "$if(folio-mode)$$folio-mode$$else$light$endif$"
#let folio = (
  light: (
    bg: rgb("#FFFFFF"), bg-2: rgb("#F0F0EE"), panel: rgb("#F7F7F5"),
    ink: rgb("#0E0E0C"), ink-2: rgb("#2A2A26"), muted: rgb("#6B6B66"),
    line: rgb("#E2E2E2"), accent: rgb("#0E0E0C"), accent-2: rgb("#A3A39E"),
    progress: rgb("#0E0E0C"),
    banner: rgb("#F2F2F0"), banner-ink: rgb("#0E0E0C"), banner-title: rgb("#0E0E0C"),
    code: rgb("#7D12BA"), tint: 10%,
  ),
  paper: (
    bg: rgb("#F3EFE7"), bg-2: rgb("#EBE6DB"), panel: rgb("#FAF7F0"),
    ink: rgb("#0E0E0C"), ink-2: rgb("#2A2A26"), muted: rgb("#6B675F"),
    line: rgb("#D8D4CD"), accent: rgb("#2A4A3A"), accent-2: rgb("#4A7A60"),
    progress: gradient.linear(rgb("#2A4A3A"), rgb("#7FD89F"), rgb("#4A7A60"), space: rgb),
    banner: rgb("#2A4A3A"), banner-ink: rgb("#EEF3EC"), banner-title: rgb("#FAF7F0"),
    code: rgb("#7D12BA"), tint: 10%,
  ),
  dark: (
    bg: rgb("#121513"), bg-2: rgb("#1E2420"), panel: rgb("#181C1A"),
    ink: rgb("#ECE8DF"), ink-2: rgb("#D3CEC3"), muted: rgb("#9A958B"),
    line: rgb("#313330"), accent: rgb("#9CCBAE"), accent-2: rgb("#74A88A"),
    progress: gradient.linear(rgb("#4A7A60"), rgb("#7FD89F"), rgb("#9CCBAE"), space: rgb),
    banner: rgb("#1A241E"), banner-ink: rgb("#D3CEC3"), banner-title: rgb("#9CCBAE"),
    code: rgb("#D2A8FF"), tint: 24%,
  ),
).at(folio-mode)
#let folio-text = "Folio Text"
#let folio-display = "Folio Display"
#let folio-mono = "DejaVu Sans Mono"
#let folio-old = sys.version < version(0, 12)
// The serif that ships inside Typst, under the name each version knows it by.
#let folio-serif = if folio-old { "Linux Libertine" } else { "Libertinus Serif" }

// ---- Small tools ----
// A margin as a plain length. Typst may keep it as a share of the page plus a length.
#let folio-length(x) = if type(x) == length { x.to-absolute() } else if x == auto { 24mm } else { x.length.to-absolute() }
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
// Every element of one kind inside some content, in order.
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
// First sentence of a caption, without stopping at "vs." or "U.S.".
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
// Breaks a title into lines of about the same length.
#let folio-balance(body) = layout(room => {
  let tall(w) = measure(block(width: w, body)).height
  let (goal, low, high) = (tall(room.width), room.width * .4, room.width)
  for _ in range(9) {
    let half = (low + high) / 2
    if tall(half) > goal { low = half } else { high = half }
  }
  block(width: high, body)
})

// ---- Pieces the filter and Quarto call ----
#let horizontalrule = block(above: 1.7em, below: 1.7em, line(length: 100%, stroke: .6pt + folio.line))
#let blockquote(body) = block(
  width: 100%, stroke: (left: 2pt + folio.line), inset: (left: 11pt, y: 2pt), text(fill: folio.muted, body),
)
#let folio-th(body) = text(weight: 700, fill: folio.accent, body)
// Every plain table, with how many rows it has and how wide it needs to be, in
// ems. One too wide for the page gets smaller text until its longest words fit.
#let folio-table(rows, need, body) = {
  [#metadata((folio-rows: rows))]
  if need < 25 { body } else {
    layout(room => {
      let em = measure(h(.88em)).width
      show table: set text(size: calc.max(.4, calc.min(1, room.width / (need * em))) * .88em)
      body
    })
  }
}
// A table with a caption but no label, which Quarto would print without it.
#let folio-bare(caption, body) = block(above: 1.7em, below: 2em, breakable: folio-rows(body) > 24, {
  block(below: .95em, text(size: .9em, fill: folio.muted, caption))
  body
})
#let folio-stick = if folio-old { (:) } else { (sticky: true) } // stays with what follows
#let folio-tab(body) = block(above: 1.6em, below: 1em, width: 100%, stroke: (bottom: .6pt + folio.line), ..folio-stick, block(
  inset: (x: 8pt, y: 5pt), stroke: (top: .6pt + folio.line, x: .6pt + folio.line), radius: (top: 3pt), text(size: .92em, weight: 600, body),
))
#let folio-tick(done) = box(
  width: .82em, height: .82em, baseline: .08em, radius: .18em, stroke: .6pt + folio.muted,
  if done { align(center + horizon, text(size: .72em, weight: 700, fill: folio.accent)[✓]) },
) + h(.12em)
// Holds a heading to the text after it. Only needed before Typst 0.12.
#let folio-together(above, body) = block(above: above, breakable: false, body)
#let folio-code(words) = box(
  fill: folio.bg-2, inset: (x: .28em), outset: (y: .26em), radius: .22em, text(fill: folio.code, raw(words)),
)
// Newer versions of Quarto colour code themselves and call Skylighting. Older
// ones leave it to Typst, which gets the same box further down.
#let folio-box = (width: 100%, fill: folio.panel, stroke: .6pt + folio.line, radius: 4pt, inset: (x: 9pt, y: 8pt))
#let Skylighting(fill: none, number: false, start: 1, rows) = block(..folio-box, {
  for (i, row) in rows.enumerate() {
    if number { text(fill: folio.muted, raw(str(start + i) + "  ")) }
    row
    if i + 1 < rows.len() { linebreak() }
  }
})
// What code prints. No box, as on the page.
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

// ---- Figures ----
// Quarto wraps a numbered callout in a figure too.
#let folio-boxed(it) = type(it.kind) == str and it.kind.starts-with("quarto-callout-")
// A figure moves to the nearest top or bottom of a page, so the text closes up
// instead of leaving a hole. Not inside a callout, and never above the title:
// while the first page has room, the first one stays where it is and any others
// go to the foot. One taller than a page has to break.
#let folio-still = state("folio-still", 0)
#let folio-nth = counter("folio-figure")
#let folio-float(cols, it) = {
  folio-nth.step()
  // Marks where the text has got to. The figure's own place would not do: it
  // changes with the answer, and Typst would go round in circles.
  place([#metadata(none)<folio-spot>])
  context {
    let (n, spots) = (folio-nth.get().first(), query(<folio-spot>))
    let at = if n <= spots.len() { spots.at(n - 1).location().position() } else { (page: 0, y: 0pt) }
    let edge = if type(page.margin) == dictionary { page.margin } else { (:) }
    let side(k) = folio-length(edge.at(k, default: 24mm))
    let wide = (page.width - side("left") - side("right")) / cols
    let tall = measure(block(width: wide, it)).height
    let foot = page.height - side("bottom")
    let room = at.page == 1 and at.y + tall + 30pt < foot
    if tall > foot - side("top") { set block(breakable: true); it }
    else if folio-still.get() > 0 or room and n == 1 { it }
    else { place(if room { bottom } else { auto }, float: true, it) }
  }
}

// ---- Callouts ----
#let folio-callout(title, body, icon, colour) = layout(room => {
  let box-of(breakable, sticky) = block(
    width: 100%, radius: 3pt, clip: true, breakable: breakable, stroke: (left: 3pt + colour, rest: .6pt + folio.line), {
      set text(size: .92em)
      folio-still.update(n => n + 1)
      block(
        width: 100%, inset: (x: 9pt, y: 6.5pt), below: 0pt, breakable: false, ..sticky,
        fill: color.mix((colour, folio.tint), (folio.bg, 100% - folio.tint), space: rgb),
        { if icon != none { text(fill: colour, icon); h(.55em) }; text(weight: 600, title) },
      )
      if not folio-empty(body) { block(width: 100%, inset: (x: 9pt, top: 8pt, bottom: 9pt), above: 0pt, body) }
      folio-still.update(n => n - 1)
    },
  )
  // A short one stays in one piece. A long one may run on to the next page.
  let short = measure(block(width: room.width, box-of(true, (:)))).height < 260pt
  box-of(not short, if short { (:) } else { folio-stick })
})
// The parts travel along with the callout, so that one with a number can be
// drawn again with the number in its title.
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

// ---- Contents, figures and tables: the page's two side panels ----
#let folio-contents(depth) = {
  for it in query(heading.where(outlined: true)).filter(it => it.level <= depth) {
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
  }
}
// Everything with a caption. The parts of a joined figure are not outlined.
#let folio-floats() = {
  let (fig, tbl) = ((), ())
  for f in query(figure.where(outlined: true)) {
    if f.caption == none { continue }
    if f.kind in ("quarto-float-fig", image) { fig.push(f) }
    if f.kind in ("quarto-float-tbl", table) { tbl.push(f) }
  }
  (fig: fig, tbl: tbl)
}
#let folio-thumb(picture) = {
  let file = picture.at("source", default: picture.at("path", default: none))
  box(
    width: 30pt, height: 22pt, radius: 3pt, clip: true, fill: white, stroke: .5pt + folio.line,
    if file == none { picture } else { image(file, width: 100%, height: 100%, fit: "cover") },
  )
}
#let folio-rail(floats) = {
  for f in floats {
    let pictures = folio-find(f.body, image)
    let words = {
      block(below: .5em, text(font: folio-mono, size: .76em, fill: folio.accent)[#f.supplement#if f.numbering != none [~#numbering(f.numbering, ..f.counter.at(f.location()))]])
      block(above: 0pt, text(size: .94em, weight: 600, fill: folio.ink, folio-first(folio-string(f.caption.body))))
    }
    link(f.location(), block(above: 1.05em, below: 1.05em, breakable: false, if pictures == () { words } else {
      grid(columns: (30pt, 1fr), column-gutter: 7pt, align: horizon, folio-thumb(pictures.first()), words)
    }))
  }
}

// ---- The page ----
#let folio-page(
  title: none, subtitle: none, authors: (), date: none, modified: none, categories: (), keywords: (), abstract: none,
  labels: (:), lang: "en", region: none, paper: "a4", margin: (:), font: none, fontsize: 10pt,
  section-numbering: none, toc: false, toc-title: [Contents], toc-depth: 3, cols: 1, doc,
) = {
  let c = folio
  let body-font = if font == none { folio-text } else { font }
  let display = if font == none { folio-display } else { font }
  // Margins the author gives win, whichever way they are written.
  let given = if margin == none { (:) } else { margin }
  let edge = (x: 24mm) + if "y" not in given { (top: 27mm, bottom: 21mm) } + given
  // en-GB is a language and a region.
  let (lang, ..rest) = lang.split("-")
  let region = if region == none { rest.find(r => r.len() == 2) } else { region }

  set document(title: folio-string(title), author: authors.map(a => folio-string(a.name)), keywords: keywords.map(folio-string))
  set page(paper: paper, fill: c.bg, columns: 1, numbering: "1", header: [], footer: [], background: context {
    // The bar across the top, which fills as you read.
    let sides = if type(page.margin) == dictionary { (left: page.margin.left, right: page.margin.right) } else { (x: 24mm) }
    let foot = if type(page.margin) == dictionary { calc.min(15.5mm, folio-length(page.margin.top) * .575) } else { 15.5mm }
    let now = counter(page).get().first()
    let all = counter(page).final().first()
    place(top + left, dy: foot, line(length: 100%, stroke: .5pt + c.line))
    place(top + left, dy: foot, rect(width: 100% * now / calc.max(all, 1), height: 1.7pt, fill: c.progress))
    place(top + left, dy: calc.max(0pt, foot - 9.5mm), block(width: 100%, height: calc.min(9.5mm, foot), inset: sides, align(horizon, grid(
      columns: (1fr, auto), column-gutter: 12pt,
      if now > 1 { block(height: 1.1em, clip: true, text(size: 8.6pt, weight: 700, title)) },
      text(size: 8pt, fill: c.muted, number-width: "tabular")[#now / #all],
    ))))
  })
  set page(margin: edge) if margin != none

  set text(font: body-font, size: fontsize, fill: c.ink, lang: lang, region: region)
  set par(leading: .74em, justify: false)
  show: it => if folio-old { show par: set block(spacing: 1.32em); it } else { set par(spacing: 1.32em); it }
  set block(spacing: 1.32em)
  set footnote.entry(separator: line(length: 26%, stroke: .5pt + c.line), gap: .55em)
  show footnote.entry: set text(size: .94em, fill: c.muted)
  show raw: set text(font: folio-mono, size: 1.02em)
  show raw.where(block: true): set text(size: .98em)
  show raw.where(block: true): set par(leading: .62em)

  // ---- Title ----
  if title != none {
    block(width: 100%, fill: c.banner, radius: 9.5pt, inset: (x: 23pt, top: 25pt, bottom: 23pt), below: 17pt, {
      set text(fill: c.banner-ink)
      set par(leading: .36em)
      set block(spacing: 17pt)
      block(text(font: display, size: 2.85em, weight: 700, tracking: -.022em, fill: c.banner-title, folio-balance(title)))
      if subtitle != none { block(text(size: 1.24em, { set par(leading: .55em); folio-balance(subtitle) })) }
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
  let pair(..cells) = block(below: 13pt, grid(columns: (1fr, 1fr), column-gutter: 14pt, row-gutter: 6pt, ..cells))
  let who = labels.at("authors", default: [Author])
  let when = labels.at("date", default: [Published])
  let then = if modified != none { label(labels.at("modified", default: [Modified])) }
  let later = if modified != none { value(modified) }
  if authors.any(a => a.places != ()) {
    pair(label(who), label(labels.at("places", default: [Affiliations])), ..authors.map(a => (value(a.name), value(a.places.join[, ]))).flatten())
    if date != none { pair(label(when), then, value(date), later) }
  } else if authors != () {
    pair(label(who), if date != none { label(when) }, stack(spacing: 6pt, ..authors.map(a => value(a.name))), if date != none { value(date) })
    if modified != none { pair(then, [], later) }
  } else if date != none { pair(label(when), then, value(date), later) }
  let part(name, body) = {
    block(above: 15pt, below: 7.5pt, text(size: .8em, fill: c.ink-2, upper(name)))
    block(above: 0pt, below: 18pt, { set text(size: .92em); set par(leading: .68em); body })
  }
  if abstract != none { part(labels.at("abstract", default: [Abstract]), abstract) }
  if keywords != () { part(labels.at("keywords", default: [Keywords]), keywords.join[, ]) }
  if toc {
    context {
      let found = folio-floats()
      let rail = found.fig.len() + found.tbl.len() > 0
      let name = if found.tbl == () [Figures] else if found.fig == () [Tables] else [Figures and tables]
      set text(size: .86em)
      set par(leading: .42em)
      show footnote: none
      block(above: 18pt, below: 24pt, grid(
        columns: if rail { (1fr, 1fr) } else { (1fr,) }, column-gutter: 26pt,
        { block(below: 1em, label(toc-title)); folio-contents(toc-depth) },
        ..if rail { ({ block(below: 1em, label(name)); folio-rail(found.fig); folio-rail(found.tbl) },) },
      ))
    }
  }

  // ---- Text ----
  // Quarto's own pattern ends in a letter. The page counts 1.1.1.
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
  // Typst only colours code for a light page, so on a dark one it stays plain.
  show raw.where(block: true): it => if folio-mode == "dark" and it.lang != none { raw(it.text, block: true) } else { it }
  show <refs>: set par(hanging-indent: 1.5em)

  show image: it => box(radius: 2.4%, clip: true, it)
  set figure(gap: .95em)
  show figure: set block(above: 1.7em, below: 2em)
  show figure.caption: set align(left)
  show figure.caption: set text(size: .9em, fill: c.muted)
  show figure.caption: set par(leading: .6em)
  set place(clearance: 2.5em)
  show figure: it => {
    // The parts of a joined figure stay inside it, and off the contents list.
    // Tables stay where they are, and only a long one may break. So may code.
    show figure: set figure(outlined: false) if not folio-boxed(it)
    let long = folio-rows(it.body) > 24 or it.kind == "quarto-float-lst"
    if folio-boxed(it) { it }
    else if it.kind in ("quarto-float-fig", image) and it.outlined and it.placement == none { folio-float(cols, it) }
    else if long and not folio-old { show figure.caption: set block(sticky: true); set block(breakable: true); it }
    else { set block(breakable: long); it }
  }
  set table(
    inset: (x: .8em, y: .68em),
    stroke: (x, y) => (top: if y == 0 { .6pt + c.line }, bottom: .6pt + c.line),
  )
  set table.hline(stroke: .9pt + c.accent)
  show table: set text(size: .88em, number-width: "tabular")
  show table: set align(left)
  show table: set par(leading: .5em)

  if cols == 1 { doc } else { columns(cols, doc) }
}
