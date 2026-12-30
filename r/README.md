# foliodown

[folio](https://github.com/isaacng5/quarto-folio) for R Markdown. Press Knit and get a web page with the contents on one side, every figure and table on the other, and light, dark and paper colours to read it in. Or a PDF that looks the same.

**[See what it looks like](https://isaacng5.github.io/quarto-folio/)**

If you use Quarto, you want [folio itself](https://github.com/isaacng5/quarto-folio) instead. The two look the same.

## Get started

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

Knit makes the first one. The arrow next to the button offers both. In RStudio there is also a starter file under New File, R Markdown, From Template, folio.

You need RStudio 2023.06 or newer for the page, and 2024.09 or newer for the PDF, which brings the tool that draws it. There is no LaTeX to install. Without RStudio, install [Quarto](https://quarto.org/docs/get-started/) 1.5 or newer, which has the same tools inside.

## Writing

Write as you always have. These get you the most out of it:

- **Give charts a name and a caption.** ```` ```{r ozone, fig.cap="Ozone against temperature. Each point is one day."} ```` gets a number, a place in the side panel, and its first sentence as the title there.
- **Data frames print as tables** on their own. The chunk option `tab.cap` gives one a caption.
- **Refer to things** with `\@ref(fig:ozone)` and `\@ref(tab:months)`, as in bookdown, or with `@fig-ozone` and `@tbl-months`, as in Quarto.
- **Tabs** (`{.tabset}`) and Quarto's callout boxes (`::: {.callout-note}`) both work.

## Options

For both, under the format's name:

| | |
|:--|:--|
| `mode` | The colours a reader sees first: `light`, `dark`, `paper`, or `auto` to follow their own system. Or set `folio-mode` at the top of the document, for both at once. |
| `toc`, `toc_depth`, `toc_title` | The list of contents. |
| `number_sections` | Numbered headings. |
| `fig_width`, `fig_height` | Size of the charts, in inches. |

Only for the page: `code_folding` (`none`, `show` or `hide`), `self_contained`, `css`, and whatever else `html_document` takes. Only for the PDF: `paper` (`a4`, `us-letter` and so on).

See `?foliodown::folio_html` and `?foliodown::folio_pdf` for the rest.

## Good to know

- Interactive charts and tables work on the page, but a PDF cannot hold them.
- Tables from gt work in both. So do kableExtra's, though the PDF needs `always_allow_html: true` at the top of the document.
- To update, run the `install_github()` line again.

## Licence

MIT. The page uses [Bootstrap](https://getbootstrap.com), [GLightbox](https://github.com/biati-digital/glightbox) and styles from [Quarto](https://quarto.org), all MIT. The PDF is set in fixed weights of [Inter](https://rsms.me/inter/), and the author line on the page in [Literata](https://github.com/googlefonts/literata), both under the SIL Open Font License.
