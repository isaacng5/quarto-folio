# folio

**One file in, a web page, a PDF, a Word document and a talk out, all in the same look. For Quarto, and for R Markdown's Knit button.**

Write your `.qmd` or `.Rmd` exactly as before. folio turns it into a web page with the contents on one side, every figure and table on the other, and light, dark and paper colours to read it in. It also makes a PDF and a Word document that look the same, and slides to present it with.

[![folio in use: scrolling, jumping to a figure, switching colours and hiding the side panels](screenshots/folio-demo.gif)](https://isaacng5.github.io/quarto-folio/)

**[Open the live demo](https://isaacng5.github.io/quarto-folio/)**, or the same document as [a PDF](https://isaacng5.github.io/quarto-folio/template_files/folio.pdf), [slides](https://isaacng5.github.io/quarto-folio/template_files/slides.html) or [a Word file](https://isaacng5.github.io/quarto-folio/template_files/folio.docx)

Which one do you use?

- **Quarto** (`.qmd` files, the Render button): read on.
- **R Markdown** (`.Rmd` files, the Knit button): go to [With the Knit button](#with-the-knit-button).

## With Quarto

You need [Quarto](https://quarto.org/docs/get-started/) 1.4 or later, and 1.5 or later for the PDF.

To start a new document from the template:

```bash
quarto use template isaacng5/quarto-folio
```

To add folio to a project you already have:

```bash
quarto add isaacng5/quarto-folio
```

Then set the formats in your YAML header. They are the web page, the PDF, the slides and the Word document, in that order. Keep whichever you want.

```yaml
format:
  folio-html: default
  folio-typst: default
  folio-revealjs: default
  folio-docx: default
```

`quarto render paper.qmd` makes all of them: `paper.html`, `paper.pdf`, `paper.slides.html` and `paper.docx`. The Render button in RStudio or Positron makes one at a time, starting with the first.

Both commands put the extension in an `_extensions` folder inside your project. If you use version control, commit that folder too.

## With the Knit button

folio also comes as an R package, so it works with R Markdown and Knit. In R:

```r
install.packages("foliodown", repos = c("https://isaacng5.r-universe.dev", "https://cloud.r-project.org"))
```

Then, at the top of your `.Rmd`:

```yaml
output:
  foliodown::folio_html: default
  foliodown::folio_pdf: default
  foliodown::folio_slides: default
  foliodown::folio_docx: default
```

Knit makes the web page, and the arrow beside it makes the others. References like `\@ref(fig:name)`, tabs and code folding work as they always have. [More about the R package](r/README.md).

## What it adds

- The title stays pinned to the top, with a thin bar that fills as you read.
- Contents sit on the left. Every figure and table is listed on the right with a small thumbnail, and clicking one takes you straight to it.
- Each side has a button to hide it, and the text widens into the space. On a smaller window the panels tuck themselves away, and on a phone they open over the page.
- The page keeps your place when you resize the window or hide a panel.
- Links to a figure inside a closed tab or a folded callout open it for you.
- One button cycles between light, dark and paper colours. The page remembers the reader's choice, and always prints in the light colours.
- Data frames print as clean tables on their own, so there is no need to call `kable()`.
- When four or more authors share affiliations, each one is listed once, with small numbers after the names.
- Long tables, code and captions fold behind a small button that says what's there, such as **Show all 153 rows**. Wide tables slide sideways and keep their first column in view. Searching, links and printing still reach all of it. `folio-fold: false` switches this off.
- Long words, web addresses and big equations stay inside the page, on a phone too.
- Quarto's own title banner and lightbox are switched on, so figures open full size when clicked.
- Someone using a screen reader hears each figure's caption. Write your own description with `fig-alt` and they hear that instead.
- The page brings its own font rather than asking Google for it.

## The PDF

[![Three pages of the PDF: the first page in light colours, a page with a chart and a table, and the first page in paper colours](screenshots/folio-pdf.png)](https://isaacng5.github.io/quarto-folio/template_files/folio.pdf)

This is a real PDF rather than a printed web page. It has page numbers, footnotes at the foot of the page, tables that carry their headings over, and text you can search and copy.

- The first page lists the contents beside every figure and table. All of them are links.
- It uses the same colours as the page, so `folio-mode: paper` gives you both on paper.
- Figures and tables have the same numbers in both.
- When you make both, the web page offers readers the PDF.
- There is no LaTeX to install.

Interactive charts cannot go in a PDF. Tables from gt can, and so can kableExtra's if you add `always_allow_html: true` at the top of the document.

## Slides

[![Six slides: the title, a section, a chart with its caption, a table, and two in dark and paper colours](screenshots/folio-slides.png)](https://isaacng5.github.io/quarto-folio/template_files/slides.html)

**A talk from your report.** Add `folio-revealjs` to a document that already makes a page or a PDF, and the slides are a short version of it. You don't write them.

- Each section gets a title slide that shows where you are.
- A paragraph becomes its main sentence. The whole paragraph goes into your speaker notes. Long captions are shortened the same way.
- Every chart and table gets a slide, and the headline is the sentence in your text that mentions it.
- `folio-slides: full` keeps every word instead.

**A talk on its own.** Make `folio-revealjs` the only format and nothing is shortened. One `#` starts a section, two start a slide, and a heading with nothing under it fills the slide.

**Everything fits.** Charts and text shrink a little if they have to. If that isn't enough, the slide rolls up when you press Next, with table headings held in place. Very long titles and author lists carry on to a second slide.

While presenting, press **S** for your notes, **F** for full screen, **O** for an overview and **D** for other colours. Each slide has your name, the title and its number at the foot. Set `footer:` to write your own, or `slide-number: false` for none. To save a PDF, add `?print-pdf` to the address in Chrome and print.

## Letters

A `letter` block turns the PDF into a letter in the same look. It can take the title, your name and your address from a report, so a covering letter needs almost nothing typed twice.

```yaml
format: folio-typst
letter:
  about: paper.qmd
  to: |
    The Editor
    The Journal
  closing: "Yours sincerely,"
```

Without a report, use `title`, `author` and `from` instead of `about`. `card: false` drops the shaded box around your name, and `signature` takes a picture of yours.

## Word

[![Three pages in Word: the first page, a page with a chart and a table, and a page with a quote and coloured boxes](screenshots/folio-word.png)](https://isaacng5.github.io/quarto-folio/template_files/folio.docx)

`folio-docx` makes a Word document that looks like the PDF, down to the title card, the coloured boxes and the tables. It's an ordinary Word file: everything in it can be edited, and every part has a named style you can change.

- The contents list has links. Click it and choose **Update Table** to add page numbers, because only Word knows where its pages end.
- The text is set in Inter if your computer has it, and in Arial if not.
- Charts come out at Quarto's usual size for Word. To fill the width of the page, as the PDF does, add `fig-width: 7.5`, `fig-height: 4` and `fig-dpi: 300` under `folio-docx`.

## Journals

If a journal gives you a Word template, set `reference-doc` under `folio-docx`. All of folio's own styling then switches off, and the journal's takes over. For LaTeX, `folio-pdf` is plain Quarto output that you can set up as you like.

## Three ways to read

| Light | Dark | Paper |
|:---:|:---:|:---:|
| [![A folio document in light mode](screenshots/folio-light.png)](screenshots/folio-light.png) | [![A folio document in dark mode](screenshots/folio-dark.png)](screenshots/folio-dark.png) | [![A folio document in paper mode](screenshots/folio-paper.png)](screenshots/folio-paper.png) |

## Options

- `folio-mode`: the colours a reader sees first. `light` (the default), `dark`, `paper`, or `auto` to follow the reader's own system setting. Readers can still switch, and their choice wins. A PDF cannot switch, so it keeps the colours it was made in, and `auto` means light.
- `folio-slides`: `short` turns a report into a talk and `full` keeps every word. folio chooses for you unless you say.
- `folio-fold`: `false` shows long tables, code and captions in full on the page. To leave just one alone, give it the class `folio-no-fold`.
- `fig-align`: small pictures sit on the left. `center` or `right` moves them, and the caption goes with them. It works for one picture or for the whole document.
- `papersize`: for the PDF. A4 unless you say otherwise, for example `papersize: us-letter`.
- **Captions**: the first sentence of a figure or table caption becomes its title in the side panel, and the rest shows as the caption.

  ```r
  #| label: fig-ozone
  #| fig-cap: "Ozone against temperature. Each point is one day."
  ```

Everything else from Quarto's HTML, Typst and Reveal formats still works. folio only changes a few defaults (contents on the left, the title banner, lightbox, and `df-print: kable`), and you can override any of them in your own header, for example `title-block-banner: false`.

## Updating

Installed copies do not update themselves. Each project keeps the version it was given until you run:

```bash
quarto update isaacng5/quarto-folio
```

Then render again. For the R package, run the `install.packages()` line again instead. Documents you have already made keep the look they were built with.

## Example

[`template.qmd`](template.qmd) is a short analysis of New York's ozone readings from the summer of 1973, using the `airquality` data that ships with R. It shows every part of the format: figures, tables, the side panels and all three colour modes. The [live demo](https://isaacng5.github.io/quarto-folio/), [its PDF](https://isaacng5.github.io/quarto-folio/template_files/folio.pdf), [its slides](https://isaacng5.github.io/quarto-folio/template_files/slides.html) and [its Word file](https://isaacng5.github.io/quarto-folio/template_files/folio.docx) all come from that one file.

If folio is useful to you, a star on this page helps other people find it.

## Licence

MIT. The PDF and slides are set in fixed weights of [Inter](https://rsms.me/inter/), and the author line on the page in [Literata](https://github.com/googlefonts/literata). Both are under the SIL Open Font License. The icons on boxes in the PDF and Word are from [Bootstrap Icons](https://icons.getbootstrap.com), under the MIT licence.
