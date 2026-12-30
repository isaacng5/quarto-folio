folio_slides <- function(mode = NULL, short = NULL, footer = NULL, incremental = FALSE,
                         fig_width = 6.2, fig_height = 3.85, fig_caption = TRUE, dev = "png",
                         df_print = "kable", self_contained = TRUE, css = NULL, includes = NULL,
                         mathjax = "https://cdn.jsdelivr.net/npm/mathjax@3/es5/tex-chtml-full.js",
                         extra_dependencies = NULL, md_extensions = NULL, pandoc_args = NULL, ...) {
  need_pandoc()
  args <- c(
    "--standalone", "--template", rmarkdown::pandoc_path_arg(asset("slides.html")), "--slide-level=2",
    meta("folio-mode", check_mode(mode)),
    if (isTRUE(incremental)) "--incremental",
    if (!is.null(footer)) rmarkdown::pandoc_variable_arg("footer", footer),
    if (!is.null(mathjax)) c("--mathjax", rmarkdown::pandoc_variable_arg("mathjax-url", mathjax)),
    rmarkdown::includes_to_pandoc_args(includes),
    pandoc_args
  )
  rmarkdown::output_format(
    knitr = chunks(
      dpi = 130, dev = dev, fig.width = fig_width, fig.height = fig_height, fig.retina = 2
    ),
    pandoc = rmarkdown::pandoc_options(
      to = "revealjs", from = rmarkdown::from_rmarkdown(fig_caption, md_extensions), args = args,
      ext = ".slides.html",
      lua_filters = c(asset("folio.lua"), asset("foliodown.lua"))
    ),
    pre_knit = function(input, ...) {
      if (is_short(short, rmarkdown::yaml_front_matter(input))) {
        knitr::opts_chunk$set(echo = FALSE, warning = FALSE, message = FALSE)
      }
    },
    pre_processor = function(metadata, ...) {
      if (is.null(metadata[["folio-slides"]])) meta("folio-slides", if (is_short(short, metadata)) "short" else "full")
    },
    clean_supporting = self_contained,
    df_print = printer(df_print),
    base_format = rmarkdown::html_document_base(
      theme = NULL, self_contained = self_contained, mathjax = NULL, css = css,
      extra_dependencies = c(stage(), extra_dependencies), ...
    )
  )
}

is_short <- function(short, metadata) {
  if (!is.null(metadata[["folio-slides"]])) return(identical(metadata[["folio-slides"]], "short"))
  if (!is.null(short)) return(isTRUE(short))
  output <- metadata$output
  if (is.list(output)) output <- names(output)
  any(!grepl("slides$|revealjs|ioslides|slidy|beamer|powerpoint|xaringan", output))
}

stage <- function() {
  list(
    htmltools::htmlDependency(
      "folio-slides", utils::packageVersion("foliodown"), src = asset("slides"),
      script = c("reveal.js", "notes.js", "tabby.min.js", "slides.js"),
      stylesheet = c("slides.css", "fonts.css")
    ),
    htmltools::htmlDependency(
      "folio-literata", "3.103", src = asset("literata"), stylesheet = "literata.css"
    )
  )
}
