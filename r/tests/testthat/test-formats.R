knit <- function(format, file = "doc.Rmd") {
  dir <- tempfile("folio")
  dir.create(dir)
  file.copy(c(file, "refs.bib", "pic.png"), dir)
  out <- rmarkdown::render(file.path(dir, file), format, quiet = TRUE)
  if (grepl("html$", out)) paste(readLines(out, warn = FALSE, encoding = "UTF-8"), collapse = "\n") else out
}
main <- function(html) {
  from <- regexpr("<main ", html, fixed = TRUE)
  to <- regexpr("</main>", html, fixed = TRUE)
  gsub("data:[^\"]+", "data", substr(html, from, to))
}
count <- function(x, what) lengths(regmatches(x, gregexpr(what, x)))
words <- function(x) gsub("\\s+", " ", gsub("<[^>]+>", "", x))

skip_without_pandoc <- function() skip_if_not(rmarkdown::pandoc_available("3.0"))
skip_without_typst <- function() skip_if(inherits(try(find_typst(), silent = TRUE), "try-error"))

test_that("a page has its panels, title and numbered figures", {
  skip_without_pandoc()
  html <- knit(folio_html())
  page <- main(html)
  expect_true(grepl("id=\"quarto-sidebar-toc-left\"", html, fixed = TRUE))
  expect_true(grepl("folio-bar__title", html, fixed = TRUE))
  expect_match(page, "<h1 class=\"title\">A test</h1>")
  expect_match(page, "<p class=\"affiliation\">London</p>")
  expect_equal(count(page, "<figure class=\"quarto-float quarto-float-fig"), 4)
  expect_equal(count(page, "<figure class=\"quarto-float quarto-float-tbl"), 2)
  text <- words(page)
  expect_match(text, "Figure\u00a01: First chart. More about it, see Table\u00a01.", fixed = TRUE)
  expect_match(text, "Figure\u00a02: Second chart.", fixed = TRUE)
  expect_match(text, "Figure\u00a03: A pair.", fixed = TRUE)
  expect_match(text, "Table\u00a01: From kable.", fixed = TRUE)
  expect_match(text, "Table\u00a02: From a chunk option.", fixed = TRUE)
  expect_match(text, "By hand. No number.", fixed = TRUE)
  expect_no_match(text, "Figure\u00a04", fixed = TRUE)
})

test_that("references are links to the right place, written either way", {
  skip_without_pandoc()
  page <- main(knit(folio_html()))
  start <- "See Figure\u00a01, Figure\u00a02, Table\u00a01, Table\u00a02, Equation\u00a0(1) and Section"
  expect_match(words(page), start, fixed = TRUE)
  for (id in c("fig:one", "fig-two", "tab:rows", "tab:tbl-new", "eq:e", "tabs")) {
    expect_match(page, paste0("href=\"#", id, "\""), fixed = TRUE)
    expect_match(page, paste0(" id=\"", id, "\""), fixed = TRUE)
  }
  expect_no_match(page, "@ref", fixed = TRUE)
  expect_no_match(page, "(#", fixed = TRUE)
  expect_match(words(page), "As Smith (2020) says", fixed = TRUE)
})

test_that("widgets and other people's tables get numbers too", {
  skip_without_pandoc()
  skip_if_not_installed("htmlwidgets")
  dir <- tempfile("folio")
  dir.create(dir)
  file <- file.path(dir, "w.Rmd")
  writeLines(c(
    "---", "title: x", "---", "", "@fig-w and Table \\@ref(tab:raw).", "",
    "```{r fig-w, fig.cap=\"A widget. More.\"}",
    "htmlwidgets::createWidget(\"none\", list(), package = \"foliodown\")", "```", "",
    "```{r raw, tab.cap=\"Drawn by hand. More.\"}",
    "knitr::asis_output(\"\\n```{=html}\\n<table><tr><td>1</td></tr></table>\\n```\\n\")", "```"
  ), file)
  out <- rmarkdown::render(file, folio_html(), quiet = TRUE)
  page <- main(paste(readLines(out, warn = FALSE, encoding = "UTF-8"), collapse = "\n"))
  expect_match(words(page), "Figure\u00a01 and Table\u00a01.", fixed = TRUE)
  expect_match(words(page), "Figure\u00a01: A widget.", fixed = TRUE)
  expect_match(words(page), "Table\u00a01: Drawn by hand.", fixed = TRUE)
  expect_equal(count(page, "<figure class=\"quarto-float"), 2)
})

test_that("tabs, callouts and quotes take folio's shape", {
  skip_without_pandoc()
  page <- main(knit(folio_html()))
  expect_equal(count(page, "role=\"tabpanel\""), 2)
  expect_match(page, "data-bs-target=\"#tabset-1-2\"", fixed = TRUE)
  expect_match(page, "callout-warning callout-titled")
  expect_match(page, "Mind out")
  expect_match(page, "<blockquote class=\"blockquote\">")
})

test_that("sections at # and ## come out at the same level", {
  skip_without_pandoc()
  page <- main(knit(folio_html(number_sections = TRUE)))
  expect_match(page, "<h2[^>]*><span class=\"header-section-number\">1</span>")
  expect_no_match(page, "<h1 (?!class=\"title\")", perl = TRUE)
  expect_match(words(page), "Section\u00a02", fixed = TRUE)

  dir <- tempfile("folio")
  dir.create(dir)
  file <- file.path(dir, "two.Rmd")
  writeLines(c("---", "title: x", "---", "", "## One", "", "```{r}", "# a comment", "1", "```", "", "### Two"), file)
  expect_null(shift_headings(file, TRUE, 3, 2))
  expect_equal(shift_headings(file, TRUE, 3, 1), "--shift-heading-level-by=-1")
  writeLines(c("# One", "", "## Two"), file)
  expect_equal(shift_headings(file, TRUE, 3, 2), c("--shift-heading-level-by=1", "--toc-depth", "4"))
  expect_null(shift_headings(file, TRUE, 3, 1))
})

test_that("the options do what they say", {
  skip_without_pandoc()
  expect_true(grepl("var m=\"paper\"", knit(folio_html(mode = "paper")), fixed = TRUE))
  expect_match(main(knit(folio_html(code_folding = "hide"))), "<details class=\"code-fold\"><summary>Code</summary>", fixed = TRUE)
  expect_match(main(knit(folio_html(code_folding = "show"))), "<details class=\"code-fold\" open><summary>", fixed = TRUE)
  expect_false(grepl("<nav id=\"TOC\"", knit(folio_html(toc = FALSE)), fixed = TRUE))
  expect_error(folio_html(mode = "blue"), "should be one of")
})

test_that("one file holds everything, and does not carry MathJax around", {
  skip_without_pandoc()
  html <- knit(folio_html())
  expect_false(grepl("(src|href)=\"(?!data:|#|https?:)[^\"]+\\.(js|css|png)\"", html, perl = TRUE))
  expect_true(grepl("s.src=\"https://cdn.jsdelivr.net/npm/mathjax", html, fixed = TRUE))
  expect_lt(nchar(html), 2.5e6)
})

test_that("the PDF is made, and in the same type everywhere", {
  skip_without_pandoc()
  skip_without_typst()
  dir <- tempfile("folio")
  dir.create(dir)
  file.copy(c("doc.Rmd", "refs.bib", "pic.png"), dir)
  out <- rmarkdown::render(
    file.path(dir, "doc.Rmd"), folio_pdf(mode = "paper", number_sections = TRUE, keep_typ = TRUE), quiet = TRUE
  )
  expect_equal(basename(out), "doc.pdf")
  expect_equal(readBin(out, "raw", 5), charToRaw("%PDF-"))
  expect_gt(file.size(out), 50000)
  typ <- paste(readLines(file.path(dir, "doc.typ"), encoding = "UTF-8"), collapse = "\n")
  expect_equal(count(typ, "image\\(\"[^\"]*(png|jpg)\""), 5)
  expect_match(typ, "#let folio-mode = \"paper\"", fixed = TRUE)
  expect_match(typ, "#link(<fig:one>)", fixed = TRUE)
  expect_false(dir.exists(file.path(dir, "doc_files")))
})

test_that("odd titles, languages and margins do not trip either format", {
  skip_without_pandoc()
  dir <- tempfile("folio")
  dir.create(dir)
  file <- file.path(dir, "odd.Rmd")
  writeLines(c(
    "---", "title: \"100% of _it_ [x] #1 & C#\"", "author: [A & B, C#]", "date: 2026-01-02",
    "lang: en-GB", "keywords: [C#, R & D]", "categories: [a_b]", "abstract: Short, with `code`.",
    "margin: {y: 2cm}", "---", "", "# One", "", "\"Quoted\", don't, 5 -- 6 and a\\_b.", "", "## Two", "",
    "- [ ] todo", "- [x] done", "", "`x <- \"a\"` and `C:\\\\temp`", "", "Term", ":   Definition"
  ), file)
  page <- main(paste(readLines(rmarkdown::render(file, folio_html(), quiet = TRUE), encoding = "UTF-8"), collapse = "\n"))
  expect_match(words(page), "100% of it [x] #1 &amp; C#", fixed = TRUE)
  expect_match(page, "quarto-category\">a_b<", fixed = TRUE)
  skip_without_typst()
  expect_gt(file.size(rmarkdown::render(file, folio_pdf(), quiet = TRUE)), 10000)
  expect_gt(file.size(rmarkdown::render(file, folio_pdf(mode = "dark", toc = FALSE), quiet = TRUE)), 10000)
})

test_that("tables drawn in HTML reach the PDF", {
  skip_without_pandoc()
  skip_without_typst()
  dir <- tempfile("folio")
  dir.create(dir)
  file <- file.path(dir, "t.Rmd")
  writeLines(c(
    "---", "title: x", "---", "", "Table \\@ref(tab:a) and Table \\@ref(tab:b).", "",
    "```{r a, echo=FALSE, tab.cap=\"First. More.\"}",
    "knitr::asis_output(\"\\n```{=html}\\n<div><table><thead><tr><th>h</th></tr></thead><tbody><tr><td>cell one</td></tr></tbody></table></div>\\n```\\n\")", "```", "",
    "```{r b, echo=FALSE}",
    "knitr::asis_output(\"<table>\\n<caption>(\\\\#tab:b)Second. More.</caption>\\n<tr><td>cell two</td></tr></table>\")", "```"
  ), file)
  rmarkdown::render(file, folio_pdf(keep_typ = TRUE), quiet = TRUE)
  typ <- paste(readLines(file.path(dir, "t.typ"), encoding = "UTF-8"), collapse = "\n")
  typ <- substr(typ, regexpr("#show: folio-page", typ, fixed = TRUE), nchar(typ))
  for (x in c("cell one", "cell two", "First. More.", "Second. More.", "<tab:a>", "<tab:b>")) expect_match(typ, x, fixed = TRUE)
  expect_no_match(typ, "#tab:", fixed = TRUE)
})

test_that("the page asks nobody else for its font, and describes its figures", {
  skip_without_pandoc()
  html <- knit(folio_html())
  expect_no_match(html, "fonts.g(oogleapis|static).com")
  expect_match(html, "font-family: ?\"?Literata")
  expect_match(html, "url\\([\"']?data:[^)]*woff2")
  pictures <- regmatches(main(html), gregexpr("<img[^>]*>", main(html)))[[1]]
  expect_true(all(grepl("alt=\"[^\"]", pictures)))
})

test_that("Typst is found whichever way Quarto prints its version", {
  skip_on_os("windows")
  fake <- tempfile("quarto")
  for (to in c("", " >&2")) {
    writeLines(c("#!/bin/sh", paste0("echo 'typst 0.11.0 (2bf9f95d)'", to)), fake)
    Sys.chmod(fake, "755")
    expect_equal(typst_version(list(cmd = fake, first = "typst")), package_version("0.11.0"))
  }
  writeLines(c("#!/bin/sh", "echo 'needs system 10.15.7' >&2", "exit 1"), fake)
  expect_null(typst_version(list(cmd = fake, first = "typst")))
})

test_that("sizes for the PDF are ones Typst understands", {
  expect_equal(unit("0.8\\linewidth"), "80%")
  expect_equal(unit("\\textwidth"), "100%")
  expect_equal(unit(400), "400px")
  expect_equal(unit("50%"), "50%")
  expect_null(unit(NULL))
})

test_that("this copy of the look matches the Quarto extension", {
  ext <- file.path("..", "..", "..", "_extensions", "folio")
  skip_if_not(dir.exists(ext))
  for (file in c("folio.html", "folio.lua", "typst-template.typ", "typst-show.typ", "literata/literata.css", "slides/slides.js", "slides/fonts.css")) {
    expect_identical(readLines(file.path(ext, file)), readLines(asset(file)), info = "Run r/tools/update.sh")
  }
})

test_that("a table with far too many columns is split, and pictures stay under their heading", {
  skip_without_typst()
  dir <- tempfile("folio")
  dir.create(dir)
  file.copy("pic.png", dir)
  wide <- paste0("| ", paste(paste0("Measurement_", 1:25), collapse = " | "), " |")
  writeLines(c(
    "---", "title: T", "keywords: [one, \"https://example.com/a\"]", "---", "", "# A", "", wide,
    paste0("|", strrep("--|", 25)), paste0("| ", paste(1000 + 1:25, collapse = " | "), " |"), "",
    "# B", "", "![One.](pic.png)", "", "# C", "", "Words."
  ), file.path(dir, "t.Rmd"))
  rmarkdown::render(file.path(dir, "t.Rmd"), folio_pdf(keep_typ = TRUE), quiet = TRUE)
  typ <- paste(readLines(file.path(dir, "t.typ"), encoding = "UTF-8"), collapse = "\n")
  typ <- substr(typ, regexpr("#show: folio-page", typ, fixed = TRUE), nchar(typ))
  expect_gt(count(typ, "#folio-table\\("), 1)
  expect_equal(count(typ, "folio-still.update"), 2)
  html <- rmarkdown::render(file.path(dir, "t.Rmd"), folio_html(), quiet = TRUE)
  html <- paste(readLines(html, encoding = "UTF-8", warn = FALSE), collapse = "\n")
  expect_match(html, "<meta name=\"keywords\" content=\"one,\\s*https://example.com/a\">")
})

write_in <- function(lines, name = "t.Rmd") {
  dir <- tempfile("folio")
  dir.create(dir)
  file.copy("pic.png", dir)
  writeLines(lines, file.path(dir, name), useBytes = TRUE)
  file.path(dir, name)
}
deck <- function(file, ...) {
  out <- rmarkdown::render(file, folio_slides(...), quiet = TRUE)
  html <- paste(readLines(out, encoding = "UTF-8", warn = FALSE), collapse = "\n")
  gsub("\\s+", " ", sub("(?s)^.*<div class=\"slides\">(.*?)<script>\\s*Reveal.initialize.*$", "\\1", html, perl = TRUE))
}
heads <- function(html) trimws(words(unlist(regmatches(html, gregexpr("(?s)<h[12][^>]*>.*?</h[12]>", html, perl = TRUE)))))

test_that("a deck becomes slides and keeps every word", {
  skip_without_pandoc()
  html <- deck(write_in(c(
    "---", "title: A talk", "author: {name: Ada, affiliation: Somewhere}", "output: foliodown::folio_slides", "---", "",
    "# Part", "", "## Words", "", "One sentence. And a second one that stays.", "", "::: notes", "Say hello.", ":::", "",
    "## Chart", "", "```{r one, echo=FALSE, fig.cap=\"First. Then more.\"}", "plot(1)", "```", "",
    "## Code", "", "```{r}", "1 + 1", "```", "",
    "## Tabs", "", "::: {.panel-tabset}", "### A", "", "a", "", "### B", "", "b", ":::", "",
    "## Box", "", "::: {.callout-tip}", "## Title", "Inside.", ":::"
  )), footer = "A line at the foot")
  expect_equal(heads(html), c("A talk", "Part", "Words", "Chart", "Code", "Tabs", "Box"))
  expect_match(html, "And a second one that stays.", fixed = TRUE)
  expect_match(html, "<aside class=\"notes\">\\s*<p>Say hello.")
  expect_match(words(html), "Figure\u00a01: First. Then more.", fixed = TRUE)
  expect_match(html, "<div class=\"footer footer-default\">A line at the foot</div>", fixed = TRUE)
  expect_match(html, "sourceCode r", fixed = TRUE)
  expect_equal(count(html, "data-tabby-default"), 1)
  expect_match(html, "<div class=\"callout callout-tip callout-titled callout-style-default\">", fixed = TRUE)
  expect_match(html, "quarto-title-affiliation\">Somewhere", fixed = TRUE)
})

report <- c(
  "---", "title: A report", "author: Ada", "output:", "  foliodown::folio_html: default", "  foliodown::folio_slides: default", "---", "",
  "# Results", "", "## Heat", "",
  "Heat mattered most of all here. The rest of this paragraph is only for the notes. Ozone climbs steeply after a point (Figure \\@ref(fig:heat)).", "",
  "```{r heat, fig.cap=\"Ozone against heat. Each point is a day.\"}", "plot(1)", "```", "",
  "## Months", "", "@tbl-months gives the averages. July was the worst month for ozone by a long way.", "",
  "```{r months, tab.cap=\"Monthly averages. Every day counts.\"}", "data.frame(a = 1:2, b = 3:4)", "```", "",
  "## Limits", "", "- **One summer.** These are five months of readings from a single year, and they describe that year and nothing more.",
  "- **One city.** Nothing in these readings says what happened anywhere else in the world during the same few months."
)
test_that("a report is shortened into a talk, and its text goes into the notes", {
  skip_without_pandoc()
  file <- write_in(report)
  html <- deck(file)
  expect_equal(heads(html), c("A report", "Results", "Ozone climbs steeply after a point", "July was the worst month for ozone by a long way", "Limits"))
  notes <- paste(unlist(regmatches(html, gregexpr("(?s)<aside class=\"notes\">.*?</aside>", html, perl = TRUE))), collapse = " ")
  shown <- gsub("(?s)<aside class=\"notes\">.*?</aside>", "", html, perl = TRUE)
  expect_match(notes, "only for the notes", fixed = TRUE)
  expect_no_match(shown, "only for the notes", fixed = TRUE)
  expect_match(shown, "Heat mattered most of all here.", fixed = TRUE)
  expect_no_match(shown, "sourceCode r", fixed = TRUE)
  expect_match(words(shown), "One summer\\s+One city")
  expect_no_match(html, "??", fixed = TRUE)
  whole <- deck(file, short = FALSE)
  expect_match(gsub("(?s)<aside class=\"notes\">.*?</aside>", "", whole, perl = TRUE), "only for the notes", fixed = TRUE)
})

test_that("a letter takes its details from the report and prints nothing else", {
  skip_without_typst()
  file <- write_in(sub("^author: Ada$", "author: {name: Ada Lovelace, email: ada@example.com, affiliation: Somewhere}", report), "report.Rmd")
  letter <- file.path(dirname(file), "letter.Rmd")
  writeLines(c(
    "---", "abstract: Not for a letter.", "keywords: [not, this]", "letter:", "  about: report.Rmd", "  to: |", "    The Editor", "    The Journal",
    "  closing: Yours sincerely,", "---", "", "Dear Editor,", "", "Thank you."
  ), letter)
  old <- setwd(dirname(file))
  on.exit(setwd(old))
  rmarkdown::render(letter, folio_pdf(keep_typ = TRUE), quiet = TRUE)
  typ <- paste(readLines(sub("Rmd$", "typ", letter), encoding = "UTF-8"), collapse = "\n")
  typ <- substr(typ, regexpr("#show: folio-page", typ, fixed = TRUE), nchar(typ))
  expect_match(typ, "title: [A report]", fixed = TRUE)
  expect_match(typ, "Ada Lovelace", fixed = TRUE)
  expect_match(typ, "from: ([Somewhere], [ada\\@example.com], )", fixed = TRUE)
  expect_match(typ, "to: ([The Editor], [The Journal], )", fixed = TRUE)
  expect_match(typ, "Yours sincerely,", fixed = TRUE)
  expect_no_match(typ, "Not for a letter", fixed = TRUE)
  expect_no_match(typ, "keywords:", fixed = TRUE)
})

test_that("accents and other alphabets in a table reach both formats", {
  skip_without_typst()
  dir <- tempfile("folio")
  dir.create(dir)
  rows <- c("voil\u00e0", "\u00c5ngstr\u00f6m \u00c5", "\u9999\u6e2f\u5927\u5b78", "\u7814\u7a76\u5165")
  text <- c("---", "title: \"\u00c0 \u5165\"", "---", "", "# \u00c0", "", "| \u00c0 | N |", "|---|--:|", paste0("| ", rows, " | 1 |"))
  writeLines(enc2utf8(text), file.path(dir, "t.Rmd"), useBytes = TRUE)
  rmarkdown::render(file.path(dir, "t.Rmd"), folio_pdf(keep_typ = TRUE), quiet = TRUE)
  typ <- paste(readLines(file.path(dir, "t.typ"), encoding = "UTF-8"), collapse = "\n")
  html <- rmarkdown::render(file.path(dir, "t.Rmd"), folio_html(), quiet = TRUE)
  html <- paste(readLines(html, encoding = "UTF-8", warn = FALSE), collapse = "\n")
  for (row in rows) {
    expect_match(typ, row, fixed = TRUE)
    expect_match(html, row, fixed = TRUE)
  }
  if (Sys.info()[["sysname"]] == "Darwin") expect_match(typ, "\"Hiragino Sans GB\"", fixed = TRUE)
})
