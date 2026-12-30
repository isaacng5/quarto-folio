\name{folio_docx}
\alias{folio_docx}
\title{A Word document that looks like the folio PDF}
\description{
The same document as \code{\link{folio_pdf}} makes, as a Word file. It is an
ordinary Word document: every part of it uses a named style, so it can be edited
and restyled in Word.
}
\usage{
folio_docx(
  toc = TRUE, toc_depth = 3, toc_title = "Contents", number_sections = FALSE,
  fig_width = 7.5, fig_height = 4, fig_caption = TRUE, dev = "png",
  df_print = "kable", reference_docx = NULL, md_extensions = NULL,
  pandoc_args = NULL
)
}
\arguments{
\item{toc, toc_depth, toc_title}{Whether to list the contents, how many levels
deep, and what to call them.}
\item{number_sections}{Whether to number the headings.}
\item{fig_width, fig_height, fig_caption, dev}{Size of the charts in inches,
whether they get captions, and the graphics device that draws them.}
\item{df_print}{How data frames print, as in \code{\link{folio_html}}.}
\item{reference_docx}{A Word file whose styles to use instead, such as the one a
journal provides. Everything of folio's then switches off, and the document is
the one \code{\link[rmarkdown]{word_document}} makes.}
\item{md_extensions, pandoc_args}{As in \code{\link[rmarkdown]{word_document}}.}
}
\details{
The contents list has links but no page numbers, because only Word knows on which
page things fall. To add them, click the list in Word and choose Update Table.

The text is set in Inter. Where Inter is not installed, Word uses Arial.
}
\value{An R Markdown output format, for the \code{output} field of a document.}
\seealso{\code{\link{folio_html}}, \code{\link{folio_pdf}}}
\examples{
\dontrun{
rmarkdown::render("report.Rmd", foliodown::folio_docx())
}
}
