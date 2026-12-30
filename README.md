# folio

**A template for reports, papers and analyses that are easy to read and easy to move around. For Quarto, and for R Markdown's Knit button.**

Write your `.qmd` or `.Rmd` exactly as before. folio turns it into a web page with the contents on one side, every figure and table on the other, and light, dark and paper colours to read it in. It also makes a PDF that looks the same.

[![folio in use: scrolling, jumping to a figure, switching colours and hiding the side panels](screenshots/folio-demo.gif)](https://isaacng5.github.io/quarto-folio/)

**[Open the live demo](https://isaacng5.github.io/quarto-folio/)**, or [the same document as a PDF](https://isaacng5.github.io/quarto-folio/template_files/folio.pdf)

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

Then set the formats in your YAML header. The first line is the web page and the second is the PDF. Keep whichever you want.

```yaml
format:
  folio-html: default
  folio-typst: default
```

`quarto render paper.qmd` makes both. The Render button in RStudio or Positron makes one at a time, starting with the first.

Both commands put the extension in an `_extensions` folder inside your project. If you use version control, commit that folder too.

## With the Knit button

folio also comes as an R package, so it works with R Markdown and Knit. In R:

```r
install.packages("remotes")
remotes::install_github("isaacng5/quarto-folio/r")
```

Then, at the top of your `.Rmd`:

```yaml
output:
  foliodown::folio_html: default
  foliodown::folio_pdf: default
```

Knit makes the web page, and the arrow beside it makes the PDF. References like `\@ref(fig:name)`, tabs and code folding work as they always have. [More about the R package](r/README.md).

## What it adds

- The title stays pinned to the top, with a thin bar that fills as you read.
- Contents sit on the left. Every figure and table is listed on the right with a small thumbnail, and clicking one takes you straight to it.
- Each side has a button to hide it, and the text widens into the space. On a smaller window the panels tuck themselves away, and on a phone they open over the page.
- The page keeps your place when you resize the window or hide a panel.
- Links to a figure inside a closed tab or a folded callout open it for you.
- One button cycles between light, dark and paper colours. The page remembers the reader's choice, and always prints in the light colours.
- Data frames print as clean tables on their own, so there is no need to call `kable()`.
- Long words, web addresses, wide tables and big equations stay inside the page, on a phone too.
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

For a journal with its own style, `folio-pdf` and `folio-docx` are plain Quarto output that you can set up as you like.

## Three ways to read

| Light | Dark | Paper |
|:---:|:---:|:---:|
| [![A folio document in light mode](screenshots/folio-light.png)](screenshots/folio-light.png) | [![A folio document in dark mode](screenshots/folio-dark.png)](screenshots/folio-dark.png) | [![A folio document in paper mode](screenshots/folio-paper.png)](screenshots/folio-paper.png) |

## Options

- `folio-mode`: the colours a reader sees first. `light` (the default), `dark`, `paper`, or `auto` to follow the reader's own system setting. Readers can still switch, and their choice wins. A PDF cannot switch, so it keeps the colours it was made in, and `auto` means light.
- `papersize`: for the PDF. A4 unless you say otherwise, for example `papersize: us-letter`.
- **Captions**: the first sentence of a figure or table caption becomes its title in the side panel, and the rest shows as the caption.

  ```r
  #| label: fig-ozone
  #| fig-cap: "Ozone against temperature. Each point is one day."
  ```

Everything else from Quarto's HTML and Typst formats still works. folio only changes a few defaults (contents on the left, the title banner, lightbox, and `df-print: kable`), and you can override any of them in your own header, for example `title-block-banner: false`.

## Updating

Installed copies do not update themselves. Each project keeps the version it was given until you run:

```bash
quarto update isaacng5/quarto-folio
```

Then render again. For the R package, run the `install_github()` line again instead. Documents you have already made keep the look they were built with.

## Example

[`template.qmd`](template.qmd) is a short analysis of New York's ozone readings from the summer of 1973, using the `airquality` data that ships with R. It shows every part of the format: figures, tables, the side panels and all three colour modes. The [live demo](https://isaacng5.github.io/quarto-folio/) is that same file, rendered.

If folio is useful to you, a star on this page helps other people find it.

## Licence

MIT. The PDF is set in fixed weights of [Inter](https://rsms.me/inter/), and the author line on the page in [Literata](https://github.com/googlefonts/literata). Both are under the SIL Open Font License.
