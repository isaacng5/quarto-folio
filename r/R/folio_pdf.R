#' The same look as a PDF. Documented in man/folio_pdf.Rd.
#' @noRd
folio_pdf <- function(mode = NULL, toc = TRUE, toc_depth = 3, toc_title = "Contents",
                      number_sections = FALSE, paper = "a4", fig_width = 7.5, fig_height = 4,
                      fig_caption = TRUE, dev = "png", df_print = "kable", keep_typ = FALSE,
                      includes = NULL, md_extensions = NULL, pandoc_args = NULL) {
  need_pandoc()
  args <- c(
    "--standalone", "--template", rmarkdown::pandoc_path_arg(asset("document.typ")),
    meta("folio-mode", check_mode(mode)),
    meta("folio-number", if (isTRUE(number_sections)) "true" else "false"),
    meta("link-citations", "true"),
    if (toc) c(
      "--toc", "--toc-depth", toc_depth,
      rmarkdown::pandoc_variable_arg("toc-title", toc_title)
    ),
    if (isTRUE(number_sections)) rmarkdown::pandoc_variable_arg("section-numbering", "1.1.1"),
    rmarkdown::pandoc_variable_arg("papersize", paper),
    rmarkdown::includes_to_pandoc_args(includes),
    pandoc_args
  )
  rmarkdown::output_format(
    knitr = chunks(
      dpi = 300, dev = dev, fig.width = fig_width, fig.height = fig_height, fig.retina = NULL
    ),
    pandoc = rmarkdown::pandoc_options(
      to = "typst", from = rmarkdown::from_rmarkdown(fig_caption, md_extensions), args = args,
      ext = ".pdf", lua_filters = c(asset("foliodown.lua"), asset("folio.lua")),
      convert_fun = function(input, to, from, output, citeproc, options, verbose, ...) {
        typ <- sub("[.]pdf$", ".typ", output)
        # Without this, pandoc before 3.8 leaves the citations for Typst to look up.
        rmarkdown::pandoc_convert(input, "typst-citations", from, typ, citeproc, options, verbose)
        # Paths are taken from the folder the document is in.
        old <- setwd(dirname(normalizePath(input[1])))
        on.exit(setwd(old), add = TRUE)
        typst(typ, output, verbose)
        if (!keep_typ) unlink(typ)
      }
    ),
    pre_processor = function(metadata, input_file, ...) {
      shift_headings(input_file, toc, toc_depth, start = 1)
    },
    clean_supporting = TRUE,
    df_print = printer(df_print)
  )
}
