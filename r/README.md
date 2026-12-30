# foliodown

[folio](https://github.com/isaacng5/quarto-folio) for R Markdown. Press Knit and get a web page with the contents on one side, every figure and table on the other, and light, dark and paper colours to read it in. Or a PDF or Word document that looks the same, or a talk made from the same file.

**[See what it looks like](https://isaacng5.github.io/quarto-folio/)**

If you use Quarto, you want [folio itself](https://github.com/isaacng5/quarto-folio) instead. The two look the same.

## Get started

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

Knit makes the first one. The arrow next to the button offers them all. In RStudio there are also starter files under New File, R Markdown, From Template: folio, folio slides and folio letter.

You need RStudio 2023.06 or newer for the page, and 2024.09 or newer for the PDF, which brings the tool that draws it. There is no LaTeX to install. Without RStudio, install [Quarto](https://quarto.org/docs/get-started/) 1.5 or newer, which has the same tools inside.

## Writing

Write as you always have. These get you the most out of it:

- **Give charts a name and a caption.** ```` ```{r ozone, fig.cap="Ozone against temperature. Each point is one day."} ```` gets a number, a place in the side panel, and its first sentence as the title there.
- **Data frames print as tables** on their own. The chunk option `tab.cap` gives one a caption.
- **Refer to things** with `\@ref(fig:ozone)` and `\@ref(tab:months)`, as in bookdown, or with `@fig-ozone` and `@tbl-months`, as in Quarto.
- **Tabs** (`{.tabset}`) and Quarto's callout boxes (`::: {.callout-note}`) both work.

## Slides

`folio_slides` next to `folio_html` or `folio_pdf` makes a short version of your report. Each paragraph becomes its main sentence, each chart and table gets a slide, and the full text goes into your speaker notes. Press S to see them. On its own, it makes a talk from exactly what you write: one `#` for a section, two for a slide. [More about the slides](https://github.com/isaacng5/quarto-folio#slides).

## Letters

A `letter` block at the top of the document turns `folio_pdf` into a letter:

```yaml
output: foliodown::folio_pdf
letter:
  about: report.Rmd
  to: |
    The Editor
    The Journal
  closing: "Yours sincerely,"
```

`about` takes the title, your name and your address from the report. Without one, use `title`, `author` and `from`.

## Word

`folio_docx` makes a Word document that looks like the PDF and can be edited like any other. For a journal's own template, set `reference_docx`, and folio's styling switches off. Tables made with kableExtra don't work in Word. That's a limit of kableExtra's.

## Options

For the page and the PDF, under the format's name:

| | |
|:--|:--|
| `mode` | The colours a reader sees first: `light`, `dark`, `paper`, or `auto` to follow their own system. Or set `folio-mode` at the top of the document, for both at once. |
| `toc`, `toc_depth`, `toc_title` | The list of contents. |
| `number_sections` | Numbered headings. |
| `fig_width`, `fig_height` | Size of the charts, in inches. |

Only for the page: `code_folding` (`none`, `show` or `hide`), `self_contained`, `css`, and whatever else `html_document` takes. Only for the PDF: `paper` (`a4`, `us-letter` and so on).

For slides: `short`, `footer` and `incremental`.

See `?foliodown::folio_html`, `?foliodown::folio_pdf`, `?foliodown::folio_slides` and `?foliodown::folio_docx` for the rest.

## Good to know

- Interactive charts and tables work on the page, but a PDF cannot hold them.
- Tables from gt work in both. So do kableExtra's, though the PDF needs `always_allow_html: true` at the top of the document.
- To update, run the `install.packages()` line again. `remotes::install_github("isaacng5/quarto-folio/r")` works too, straight from GitHub.

## Licence

MIT. The page uses [Bootstrap](https://getbootstrap.com), [GLightbox](https://github.com/biati-digital/glightbox), [reveal.js](https://revealjs.com), [Tabby](https://github.com/cferdinandi/tabby) and styles from [Quarto](https://quarto.org), all MIT. The PDF is set in fixed weights of [Inter](https://rsms.me/inter/), and the author line on the page in [Literata](https://github.com/googlefonts/literata), both under the SIL Open Font License.
