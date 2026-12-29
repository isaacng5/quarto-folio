# folio

**A Quarto template for reports, papers and analyses that are easy to read and easy to move around.**

Write your `.qmd` or `.Rmd` exactly as before. folio turns it into a web page with the contents on one side, every figure and table on the other, and light, dark and paper colours to read it in.

[![folio in use: scrolling, jumping to a figure, switching colours and hiding the side panels](screenshots/folio-demo.gif)](https://isaacng5.github.io/quarto-folio/)

**[Open the live demo](https://isaacng5.github.io/quarto-folio/)**

## Get started

You need [Quarto](https://quarto.org/docs/get-started/) 1.4 or later.

To start a new document from the template:

```bash
quarto use template isaacng5/quarto-folio
```

To add folio to a project you already have:

```bash
quarto add isaacng5/quarto-folio
```

Then set the format in your YAML header:

```yaml
format: folio-html
```

Render as you normally would, with `quarto render paper.qmd` (or `paper.Rmd`) or the Render button in RStudio or Positron. The Knit button for `.Rmd` uses R Markdown rather than Quarto, so it will not pick up folio.

Both commands put the extension in an `_extensions` folder inside your project. If you use version control, commit that folder too.

## What it adds

- The title stays pinned to the top, with a thin bar that fills as you read.
- Contents sit on the left. Every figure and table is listed on the right with a small thumbnail, and clicking one takes you straight to it.
- Each side has a button to hide it, and the text widens into the space. On a smaller window the panels tuck themselves away, and on a phone they open over the page.
- The page keeps your place when you resize the window or hide a panel.
- Links to a figure inside a closed tab or a folded callout open it for you.
- One button cycles between light, dark and paper colours. The page remembers the reader's choice, and always prints in the light colours.
- Data frames print as clean tables on their own, so there is no need to call `kable()`.
- Quarto's own title banner and lightbox are switched on, so figures open full size when clicked.

PDF and Word are left alone. `folio-pdf` and `folio-docx` are plain Quarto output.

## Three ways to read

| Light | Dark | Paper |
|:---:|:---:|:---:|
| [![A folio document in light mode](screenshots/folio-light.png)](screenshots/folio-light.png) | [![A folio document in dark mode](screenshots/folio-dark.png)](screenshots/folio-dark.png) | [![A folio document in paper mode](screenshots/folio-paper.png)](screenshots/folio-paper.png) |

## Options

- `folio-mode`: the colours a reader sees first. `light` (the default), `dark`, `paper`, or `auto` to follow the reader's own system setting. Readers can still switch, and their choice wins.
- **Captions**: the first sentence of a figure or table caption becomes its title in the side panel, and the rest shows as the caption.

  ```r
  #| label: fig-ozone
  #| fig-cap: "Ozone against temperature. Each point is one day."
  ```

Everything else from Quarto's HTML format still works. folio only changes a few defaults (contents on the left, the title banner, lightbox, and `df-print: kable`), and you can override any of them in your own header, for example `title-block-banner: false`.

## Updating

Installed copies do not update themselves. Each project keeps the version it was given until you run:

```bash
quarto update isaacng5/quarto-folio
```

Then render again. Documents you have already rendered keep the look they were built with.

## Example

[`template.qmd`](template.qmd) is a short analysis of New York's ozone readings from the summer of 1973, using the `airquality` data that ships with R. It shows every part of the format: figures, tables, the side panels and all three colour modes. The [live demo](https://isaacng5.github.io/quarto-folio/) is that same file, rendered.

## Licence

MIT
