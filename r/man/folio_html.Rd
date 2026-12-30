\name{folio_html}
\alias{folio_html}
\title{A folio web page}
\description{
Turns an R Markdown document into a web page with the contents on one side,
every figure and table on the other, and light, dark and paper colours to read
it in. It is one file that opens anywhere, unless you say otherwise.
}
\usage{
folio_html(
  mode = NULL, toc = TRUE, toc_depth = 3, toc_title = "Contents",
  number_sections = FALSE, code_folding = c("none", "show", "hide"),
  fig_width = 7.5, fig_height = 4.5, fig_caption = TRUE, dev = "png",
  df_print = "kable", self_contained = TRUE, css = NULL, includes = NULL,
  mathjax = "https://cdn.jsdelivr.net/npm/mathjax@3/es5/tex-chtml-full.js",
  extra_dependencies = NULL, pandoc_args = NULL, ...
)
}
\arguments{
\item{mode}{The colours a reader sees first: \code{"light"}, \code{"dark"},
\code{"paper"}, or \code{"auto"} to follow their own system setting. Readers can
still switch, and their choice wins. Left out, it comes from \code{folio-mode} at
the top of the document, or is light.}
\item{toc, toc_depth, toc_title}{Whether to list the contents, how many levels
deep, and what to call them.}
\item{number_sections}{Whether to number the headings.}
\item{code_folding}{Whether code starts folded away (\code{"hide"}), starts open
but can be folded (\code{"show"}), or cannot be folded.}
\item{fig_width, fig_height, fig_caption, dev}{Size of the charts in inches,
whether they get captions, and the graphics device that draws them.}
\item{df_print}{How data frames print. \code{"kable"} gives clean tables, and
takes a caption from the chunk option \code{tab.cap} or \code{tbl-cap}.}
\item{self_contained}{Whether to pack everything into one file.}
\item{css, includes, extra_dependencies, pandoc_args}{As in
\code{\link[rmarkdown]{html_document}}.}
\item{mathjax}{Where to load MathJax from. It is only loaded by a page that has
maths on it. \code{NULL} leaves it out.}
\item{...}{Anything else \code{\link[rmarkdown]{html_document}} takes.}
}
\details{
Figures and tables with a caption are numbered, and the first sentence of the
caption becomes the title in the side panel. Refer to them either way:
\code{\\@ref(fig:label)} and \code{\\@ref(tab:label)} as in bookdown, or
\code{@fig-label} and \code{@tbl-label} as in Quarto.

Tabs (\code{.tabset}) and Quarto's callouts (\code{.callout-note} and the others)
both work.
}
\value{An R Markdown output format, for the \code{output} field of a document.}
\seealso{\code{\link{folio_pdf}} for a PDF that looks the same, and
\code{\link{folio_slides}} for a talk.}
\examples{
\dontrun{
rmarkdown::render("report.Rmd", foliodown::folio_html(mode = "paper"))
}
}
