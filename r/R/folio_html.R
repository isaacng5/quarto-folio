#' A folio web page. Documented in man/folio_html.Rd.
#' @noRd
folio_html <- function(mode = NULL, toc = TRUE, toc_depth = 3, toc_title = "Contents",
                       number_sections = FALSE, code_folding = c("none", "show", "hide"),
                       fig_width = 7.5, fig_height = 4.5, fig_caption = TRUE, dev = "png",
                       df_print = "kable", self_contained = TRUE, css = NULL, includes = NULL,
                       mathjax = "https://cdn.jsdelivr.net/npm/mathjax@3/es5/tex-chtml-full.js",
                       extra_dependencies = NULL, pandoc_args = NULL, ...) {
  need_pandoc()
  code_folding <- match.arg(code_folding)
  includes$after_body <- c(includes$after_body, asset("folio.html"), asset("foliodown.html"))
  args <- c(
    meta("folio-mode", check_mode(mode)),
    meta("folio-code", code_folding),
    meta("folio-number", if (isTRUE(number_sections)) "true" else "false"),
    if (toc) rmarkdown::pandoc_variable_arg("toc-title", toc_title),
    # The page fetches this itself, and only when it has maths to show. Left to
    # R Markdown, the whole of MathJax would be packed into every document.
    if (!is.null(mathjax)) c("--mathjax", rmarkdown::pandoc_variable_arg("mathjax-url", mathjax))
  )
  base <- rmarkdown::html_document(
    toc = toc, toc_depth = toc_depth, theme = NULL, highlight = "pygments",
    template = asset("page.html"), fig_width = fig_width, fig_height = fig_height,
    fig_retina = 2, math_method = NULL, fig_caption = fig_caption, dev = dev, df_print = printer(df_print),
    self_contained = self_contained, css = css, includes = includes,
    extra_dependencies = c(look(), extra_dependencies),
    pandoc_args = c(args, pandoc_args), ...
  )
  rmarkdown::output_format(
    knitr = chunks(dpi = 96, fig.retina = 2),
    pandoc = rmarkdown::pandoc_options(
      # The older html4, which R Markdown picks by itself, has no figures or sections.
      to = "html5", from = base$pandoc$from, lua_filters = asset("foliodown.lua")
    ),
    pre_processor = function(metadata, input_file, ...) {
      shift_headings(input_file, toc, toc_depth, start = 2)
    },
    clean_supporting = self_contained,
    base_format = base
  )
}

# The stylesheet and the two scripts it leans on, and the font for the author line.
look <- function() {
  list(
    htmltools::htmlDependency(
      "folio", utils::packageVersion("foliodown"), src = asset(""),
      script = c("bootstrap.min.js", "glightbox.min.js"), stylesheet = "folio.css",
      all_files = FALSE
    ),
    htmltools::htmlDependency(
      "folio-literata", "3.103", src = asset("literata"), stylesheet = "literata.css"
    )
  )
}
