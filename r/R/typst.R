# Typst draws the PDF. It comes with Quarto, and so with RStudio, right next to
# the pandoc that R Markdown already uses.
find_typst <- function() {
  exe <- if (.Platform$OS.type == "windows") "typst.exe" else "typst"
  own <- c(Sys.getenv("FOLIO_TYPST"), file.path(rmarkdown::find_pandoc()$dir, exe), Sys.which("typst"))
  own <- own[nzchar(own) & file.exists(own)]
  quarto <- c(Sys.getenv("QUARTO_PATH"), Sys.which("quarto"))
  quarto <- quarto[nzchar(quarto) & file.exists(quarto)]
  tries <- c(
    lapply(own, function(x) list(cmd = x, first = character())),
    lapply(quarto, function(x) list(cmd = x, first = "typst"))
  )
  for (t in tries) {
    t$version <- typst_version(t)
    if (!is.null(t$version) && t$version >= "0.11") return(t)
  }
  stop(
    "folio_pdf() needs Typst 0.11 or newer, the tool that draws the PDF. ",
    "It comes with RStudio 2024.09 or newer and with Quarto 1.5 or newer (https://quarto.org).",
    call. = FALSE
  )
}

typst_version <- function(t) {
  # Some versions of Quarto print this as if it were an error message, so read both.
  said <- tryCatch(
    suppressWarnings(system2(t$cmd, c(t$first, "--version"), stdout = TRUE, stderr = TRUE)),
    error = function(e) character()
  )
  found <- regmatches(said, regexpr("typst [0-9]+[.][0-9]+[.][0-9]+", said))
  if (length(found)) package_version(sub("typst ", "", found[1]))
}

typst <- function(input, output, verbose = FALSE) {
  t <- find_typst()
  # A picture may sit outside the document's folder, so allow the whole disk.
  root <- if (.Platform$OS.type == "windows") substr(normalizePath(getwd(), "/"), 1, 3) else "/"
  args <- c(
    t$first, "compile", "--root", shQuote(root), "--font-path", shQuote(asset("fonts")),
    shQuote(input), shQuote(output)
  )
  if (verbose) cat(t$cmd, args, "\n")
  said <- suppressWarnings(system2(t$cmd, args, stdout = TRUE, stderr = TRUE))
  status <- attr(said, "status")
  if (!is.null(status) && status != 0) {
    stop("Typst could not make the PDF:\n", paste(said, collapse = "\n"), call. = FALSE)
  }
  if (verbose && length(said)) message(paste(said, collapse = "\n"))
  invisible(output)
}
