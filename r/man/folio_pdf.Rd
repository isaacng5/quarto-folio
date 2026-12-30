\name{folio_pdf}
\alias{folio_pdf}
\title{A PDF that looks like the folio web page}
\description{
The same document as \code{\link{folio_html}} makes, laid out for paper: the same
colours and type, with the contents, figures and tables listed on the first page.
It needs no LaTeX.
}
\usage{
folio_pdf(
  mode = NULL, toc = TRUE, toc_depth = 3, toc_title = "Contents",
  number_sections = FALSE, paper = "a4", fig_width = 7.5, fig_height = 4,
  fig_caption = TRUE, dev = "png", df_print = "kable", keep_typ = FALSE,
  includes = NULL, md_extensions = NULL, pandoc_args = NULL
)
}
\arguments{
\item{mode}{\code{"light"}, \code{"dark"} or \code{"paper"}. A PDF cannot follow
the reader's system setting, so \code{"auto"} means light.}
\item{toc, toc_depth, toc_title}{Whether to list the contents, how many levels
deep, and what to call them.}
\item{number_sections}{Whether to number the headings.}
\item{paper}{The size of the paper, by the name Typst knows it, such as
\code{"a4"} or \code{"us-letter"}.}
\item{fig_width, fig_height, fig_caption, dev}{Size of the charts in inches,
whether they get captions, and the graphics device that draws them.}
\item{df_print}{How data frames print, as in \code{\link{folio_html}}.}
\item{keep_typ}{Whether to keep the Typst file the PDF is made from.}
\item{includes, md_extensions, pandoc_args}{As in
\code{\link[rmarkdown]{html_document}}, except that anything included is Typst.}
}
\details{
The PDF is drawn by Typst, which comes with RStudio 2024.09 or newer and with
Quarto 1.5 or newer. Interactive widgets cannot be printed. Tables from gt can,
and so can those from kableExtra if the document says
\code{always_allow_html: true}.
}
\section{Letters}{
A \code{letter} field at the top of the document turns the PDF into a letter:
\preformatted{letter:
  about: report.Rmd
  to: |
    The Editor
    The Journal
  closing: "Yours sincerely,"}
\code{about} takes the title, your name, affiliation and email from another
document, and you can leave it out and use \code{title}, \code{author} and
\code{from} instead. \code{card: false} drops the shaded box around your name, and
\code{signature} takes a picture of yours.
}
\value{An R Markdown output format, for the \code{output} field of a document.}
\seealso{\code{\link{folio_html}}, \code{\link{folio_slides}}}
\examples{
\dontrun{
rmarkdown::render("report.Rmd", foliodown::folio_pdf(mode = "paper"))
}
}
