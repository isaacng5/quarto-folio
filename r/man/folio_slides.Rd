\name{folio_slides}
\alias{folio_slides}
\title{Slides in the folio style}
\description{
A talk in the same colours and type as \code{\link{folio_html}}. A \code{#} heading
starts a section and a \code{##} heading starts a slide. Everything is made to fit:
charts and text shrink a little, and anything longer rolls up as you press Next.
}
\usage{
folio_slides(
  mode = NULL, short = NULL, footer = NULL, incremental = FALSE,
  fig_width = 6.2, fig_height = 3.85, fig_caption = TRUE, dev = "png",
  df_print = "kable", self_contained = TRUE, css = NULL, includes = NULL,
  mathjax = "https://cdn.jsdelivr.net/npm/mathjax@3/es5/tex-chtml-full.js",
  extra_dependencies = NULL, md_extensions = NULL, pandoc_args = NULL, ...
)
}
\arguments{
\item{mode}{\code{"light"}, \code{"dark"}, \code{"paper"} or \code{"auto"}, which
follows the computer's own setting. Press D while presenting to switch.}
\item{short}{Whether to shorten a report into a talk. See below. The default does
it when the document also makes a page or a PDF.}
\item{footer}{Words for the foot of each slide. Without it, the author and title.}
\item{incremental}{Whether lists appear one point at a time.}
\item{fig_width, fig_height, fig_caption, dev}{Size of the charts in inches,
whether they get captions, and the graphics device that draws them.}
\item{df_print}{How data frames print, as in \code{\link{folio_html}}.}
\item{self_contained, css, includes, extra_dependencies, md_extensions, pandoc_args, ...}{As
in \code{\link[rmarkdown]{html_document_base}}.}
\item{mathjax}{Where to load MathJax from, for equations. \code{NULL} for none.}
}
\section{A talk from a report}{
When the same document also lists \code{\link{folio_html}} or
\code{\link{folio_pdf}}, the slides are a short version of it. Each paragraph
becomes its main sentence, each chart and table gets a slide, and the headline is
the sentence in the text that mentions it. The full text goes into the speaker
notes. Code, warnings and messages are left out. Use \code{short = FALSE} to keep
every word.
}
\section{Presenting}{
Press S for the speaker notes, F for full screen, O for an overview and D to change
the colours. To save a PDF, add \code{?print-pdf} to the address in Chrome and
print. There, long slides are split over several pages instead of rolling.
}
\value{An R Markdown output format, for the \code{output} field of a document.}
\seealso{\code{\link{folio_html}}, \code{\link{folio_pdf}}}
\examples{
\dontrun{
rmarkdown::render("talk.Rmd", foliodown::folio_slides(mode = "paper"))
}
}
