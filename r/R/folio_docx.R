folio_docx <- function(toc = TRUE, toc_depth = 3, toc_title = "Contents", number_sections = FALSE,
                       fig_width = 7.5, fig_height = 4, fig_caption = TRUE, dev = "png",
                       df_print = "kable", reference_docx = NULL, md_extensions = NULL,
                       pandoc_args = NULL) {
  if (!is.null(reference_docx)) {
    asked <- list(
      toc = !missing(toc) && toc, toc_depth = toc_depth, number_sections = number_sections,
      fig_width = if (!missing(fig_width)) fig_width, fig_height = if (!missing(fig_height)) fig_height,
      fig_caption = fig_caption, df_print = df_print, reference_docx = reference_docx,
      md_extensions = md_extensions, pandoc_args = pandoc_args
    )
    return(do.call(rmarkdown::word_document, asked[!vapply(asked, is.null, NA)]))
  }
  need_pandoc()
  args <- c(
    "--reference-doc", rmarkdown::pandoc_path_arg(asset("folio.docx")),
    meta("folio-toc", if (isTRUE(toc)) "true" else "false"),
    meta("folio-depth", toc_depth), meta("toc-title", toc_title),
    meta("folio-number", if (isTRUE(number_sections)) "true" else "false"),
    meta("link-citations", "true"),
    pandoc_args
  )
  drawing <- chunks(dpi = 300, dev = dev, fig.width = fig_width, fig.height = fig_height, fig.retina = NULL)
  draw <- drawing$knit_hooks$plot
  drawing$knit_hooks$plot <- function(x, options) {
    if (is.null(options$out.width) && is.null(options$out.height)) options$out.width <- paste0(options$fig.width, "in")
    draw(x, options)
  }
  rmarkdown::output_format(
    knitr = drawing,
    pandoc = rmarkdown::pandoc_options(
      to = "docx", from = rmarkdown::from_rmarkdown(fig_caption, md_extensions), args = args,
      lua_filters = c(asset("foliodown.lua"), asset("word.lua"))
    ),
    clean_supporting = TRUE,
    df_print = printer(df_print)
  )
}
