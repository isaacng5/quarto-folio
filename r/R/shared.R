asset <- function(name) system.file("folio", name, package = "foliodown", mustWork = TRUE)

meta <- function(name, value) if (!is.null(value)) c("--metadata", paste0(name, "=", value))

need_pandoc <- function() {
  if (rmarkdown::pandoc_available("3.0")) return(invisible())
  stop(
    "folio needs pandoc 3.0 or newer. It comes with RStudio 2023.06 or newer, ",
    "and with Quarto 1.3 or newer (https://quarto.org).",
    call. = FALSE
  )
}

# NULL leaves the choice to folio-mode at the top of the document, or to light.
check_mode <- function(mode) {
  if (is.null(mode)) return(NULL)
  match.arg(tolower(mode), c("light", "dark", "paper", "auto"))
}

# Some people start their sections at #, others at ##. Either way the first
# level ends up looking like a section, and the contents go as deep as asked.
shift_headings <- function(input, toc, depth, start) {
  lines <- readLines(input, warn = FALSE, encoding = "UTF-8")
  front <- which(lines == "---" | lines == "...")
  if (length(front) > 1 && front[1] == 1) lines <- lines[-seq_len(front[2])]
  fence <- grepl("^\\s*(```|~~~)", lines)
  lines <- lines[!fence & cumsum(fence) %% 2 == 0]
  marks <- nchar(regmatches(lines, regexpr("^#{1,6}(?=\\s)", lines, perl = TRUE)))
  if (any(grepl("^=+\\s*$", lines[-1]) & nzchar(trimws(lines[-length(lines)])))) marks <- c(marks, 1)
  if (!length(marks) || min(marks) == start) return(NULL)
  by <- start - min(marks)
  # Asked for three levels, a document that starts at # means #, ## and ###.
  c(
    paste0("--shift-heading-level-by=", by),
    if (toc && start == 2) c("--toc-depth", min(6, depth + max(by, 0)))
  )
}

chunks <- function(dpi, ...) {
  rmarkdown::knitr_options(
    opts_knit = list(bookdown.internal.label = TRUE),
    opts_chunk = list(dpi = dpi, comment = NA, ...),
    knit_hooks = list(plot = hook_figure, chunk = hook_table)
  )
}

# Every figure with a caption goes out as one marked block. The filter then
# numbers it and lays it out, the same way for the page and the PDF.
hook_figure <- function(x, options) {
  if (identical(options$fig.show, "animate")) return(knitr::hook_plot_md(x, options))
  caption <- options$fig.cap
  named <- length(caption) == 1 && !is.na(caption) && nzchar(caption)
  alone <- options$fig.show == "asis" || options$fig.num <= 1
  first <- alone || options$fig.cur <= 1
  last <- alone || options$fig.cur == options$fig.num
  align <- options$fig.align

  if (knitr::is_html_output()) {
    picture <- options
    picture$fig.cap <- NULL
    picture$fig.align <- "default"
    picture$fig.show <- "asis"
    picture$fig.num <- 1
    # knitr sets a width of its own for sharp charts. Here they fill the column.
    own <- options$fig.width * options$dpi / (options$fig.retina %||% 1)
    if (isTRUE(all.equal(suppressWarnings(as.numeric(options$out.width)), own))) picture$out.width <- NULL
    if (is.null(picture$fig.alt) && named) picture$fig.alt <- plain(caption)
    img <- sub("<!-- -->$", "", knitr::hook_plot_md(x, picture))
  } else {
    img <- picture(x, options)
  }
  if (!named) return(if (alone) paste0("\n\n", img, "<!-- -->\n\n") else img)

  id <- paste0(
    options$label, if (options$fig.num > 1 && options$fig.show == "asis") paste0("-", options$fig.cur)
  )
  if (!grepl("^fig-", id)) id <- paste0(options$fig.lp %||% "fig:", id)
  side <- if (align %in% c("left", "right")) paste0(' align="', align, '"')
  paste0(
    if (first) paste0("\n\n::::: {.folio-figure #", id, side, "}\n"),
    img,
    if (last) paste0("\n\n::: folio-caption\n", caption, "\n:::\n:::::\n\n")
  )
}

# tab.cap for a table that did not come from a data frame or kable().
hook_table <- function(x, options) {
  x <- knitr::hooks_markdown()$chunk(x, options)
  # Keeps a table drawn in HTML in one piece, so the PDF can read it.
  if (!knitr::is_html_output() && !grepl("```{=html}", x, fixed = TRUE)) {
    x <- gsub("(?ms)^\\s*(<table.*?</table>)", "\n\n```{=html}\n\\1\n```\n\n", x, perl = TRUE)
  }
  caption <- table_caption(options)
  if (is.null(caption) || grepl("(\\#tab:", x, fixed = TRUE)) return(x)
  paste0(
    "\n\n::::: {.folio-table #tab:", options$label, "}\n", x, "\n\n::: folio-caption\n", caption, "\n:::\n:::::\n\n"
  )
}
table_caption <- function(options) options$tab.cap %||% options[["tbl-cap"]] %||% options$tbl.cap

# A picture in Markdown, for the PDF. knitr would write HTML as soon as it has a
# size, and HTML never reaches a PDF.
picture <- function(x, options) {
  size <- c(width = unit(options$out.width), height = unit(options$out.height))
  paste0("![](<", x, ">)", if (length(size)) paste0("{", paste0(names(size), "=", size, collapse = " "), "}"))
}

unit <- function(x) {
  if (is.null(x) || is.na(x)) return(NULL)
  # The LaTeX way of saying a share of the page: 0.8\\linewidth.
  share <- "^([0-9.]*)\\\\(linewidth|textwidth|columnwidth)$"
  if (grepl(share, x)) {
    part <- sub(share, "\\1", x)
    return(paste0(100 * (if (nzchar(part)) as.numeric(part) else 1), "%"))
  }
  if (grepl("^[0-9.]+$", x)) paste0(x, "px") else as.character(x)
}

`%||%` <- function(x, y) if (is.null(x)) y else x

# A caption without its Markdown, for people who use a screen reader.
plain <- function(x) {
  x <- gsub("!?\\[([^]]*)\\]\\([^)]*\\)", "\\1", x)
  trimws(gsub("[*_`$]", "", x))
}

# Data frames print as clean tables, with tab.cap or tbl-cap as the caption.
printer <- function(df_print) {
  if (!identical(df_print, "kable")) return(df_print)
  function(x, ...) {
    caption <- table_caption(knitr::opts_current$get())
    lines <- c("", knitr::kable(x, caption = caption, ...), "")
    if (knitr::is_html_output()) lines <- c("<div class=\"kable-table\">", lines, "</div>")
    knitr::asis_output(paste(c("", lines, ""), collapse = "\n"))
  }
}
