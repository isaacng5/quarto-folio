word <- function(lines = NULL, format = folio_docx(), part = "word/document.xml") {
  dir <- tempfile("folio")
  dir.create(dir)
  file.copy(c("doc.Rmd", "refs.bib", "pic.png"), dir)
  file <- file.path(dir, "doc.Rmd")
  if (!is.null(lines)) writeLines(lines, file)
  out <- rmarkdown::render(file, format, quiet = TRUE)
  read_part(out, part)
}
read_part <- function(file, part) {
  dir <- tempfile("docx")
  utils::unzip(file, exdir = dir)
  paste(readLines(file.path(dir, part), warn = FALSE, encoding = "UTF-8"), collapse = "\n")
}
times <- function(x, what) lengths(regmatches(x, gregexpr(what, x, perl = TRUE)))
skip_without_pandoc <- function() skip_if_not(rmarkdown::pandoc_available("3.0"))

expect_sound <- function(xml) {
  xml <- gsub("(?s)<!--.*?-->", "", xml, perl = TRUE)
  tags <- regmatches(xml, gregexpr("<[^>]+>", xml))[[1]]
  tags <- tags[!grepl("^<[?!]|/>$", tags)]
  open <- character()
  for (tag in tags) {
    name <- sub("^</?([^ >/]+).*$", "\\1", tag)
    if (!startsWith(tag, "</")) open <- c(open, name)
    else {
      if (!identical(tail(open, 1), name)) return(fail(paste("</", name, "> closes ", tail(open, 1))))
      open <- head(open, -1)
    }
  }
  expect_length(open, 0)
  cells <- regmatches(xml, gregexpr("(?s)<[^<>]+>(?=\\s*</w:tc>)", xml, perl = TRUE))[[1]]
  expect_true(all(cells %in% c("</w:p>", "<w:p/>", "<w:p />")))
  ids <- regmatches(xml, gregexpr("<w:bookmarkStart w:id=\"[0-9]+\"", xml))[[1]]
  expect_equal(anyDuplicated(ids), 0)
  expect_equal(length(ids), times(xml, "<w:bookmarkEnd "))
  expect_equal(times(xml, "fldCharType=\"begin\""), times(xml, "fldCharType=\"end\""))
  named <- sub(".*w:name=\"([^\"]+)\".*", "\\1", regmatches(xml, gregexpr("<w:bookmarkStart [^>]+>", xml))[[1]])
  linked <- unique(sub(".*w:anchor=\"([^\"]+)\".*", "\\1", regmatches(xml, gregexpr("<w:hyperlink w:anchor=[^>]+>", xml))[[1]]))
  expect_true(all(linked %in% named))
  expect_no_match(xml, "[\u0001-\u0008\u000b\u000c\u000e-\u001f]")
}

test_that("a Word file is sound, and built from named styles", {
  skip_without_pandoc()
  xml <- word(format = folio_docx(number_sections = TRUE))
  expect_sound(xml)
  for (style in c("Title", "Author", "Date", "TOC1", "TableofFigures", "Heading1", "TableCaption", "TableHeading", "TableText", "ImageCaption",
                  "CaptionedFigure", "SourceCode", "CodeOutput", "BoxTitle", "TabTitle", "BlockText", "Bibliography")) {
    expect_match(xml, paste0("w:pStyle w:val=\"", style, "\""), fixed = TRUE)
  }
  expect_match(xml, "w:tblStyle w:val=\"WarningBox\"", fixed = TRUE)
  expect_equal(times(xml, "SEQ Figure "), 3)
  expect_equal(times(xml, "SEQ Table "), 2)
  expect_equal(times(xml, "<pic:pic[ >]"), 6)
  expect_equal(times(xml, "wp:docPr descr=\"[^\"]"), 5)
  expect_no_match(xml, "#callout|#figure|w:dirty=\"true\"(?=(?:(?!<!--).)*$)", perl = TRUE)
  expect_match(xml, "w:pgSz w:h=\"16838\" w:w=\"11906\"", fixed = TRUE)
})

test_that("odd words, code and tables do not break a Word file", {
  skip_without_pandoc()
  wide <- paste0("| ", paste(paste0("Measurement_", 1:25), collapse = " | "), " |")
  xml <- word(c(
    "---", "title: \"100% of _it_ [x] #1 & C# -- <b>\"", "subtitle: \"A & B\"", "author: [\"A & B -- C\", C#]", "date: 2026-01-02", "lang: en-GB",
    "keywords: [C#, R & D]", "categories: [a_b, \"x < y\"]", "abstract: Short, with `code` -- and more.", "---", "", "# One & <two>", "",
    "::: {.callout-note}", "A note.", "", "::: {.callout-tip}", "In a note.", ":::", ":::", "",
    "- item", "", "  ::: {.callout-tip}", "  In a list.", "  :::", "", wide, paste0("|", strrep("--|", 25)), paste0("| ", paste(1000 + 1:25, collapse = " | "), " |"), "",
    "```", "output \u001b[31mred\u001b[0m & <tags>", "```", "", "![](pic.png)", "", "***", "", "Done."
  ))
  expect_sound(xml)
  expect_gt(times(xml, "<w:tblHeader "), 2)
  expect_match(xml, "2 January 2026", fixed = TRUE)
  expect_equal(times(xml, "w:tblStyle w:val=\"(Note|Tip)Box\""), 3)
  expect_equal(times(xml, "<pic:pic[ >]"), 4)
})

test_that("neighbouring boxes, tables and code blocks stay apart", {
  skip_without_pandoc()
  xml <- word(c(
    "---", "title: T", "---", "", "```r", "one()", "```", "", "```r", "two()", "```", "", "| a |", "|--|", "| 1 |", "", "| b |", "|--|", "| 2 |", "",
    "::: {.callout-note}", "One.", ":::", "", "::: {.callout-tip}", "Two.", ":::"
  ))
  expect_sound(xml)
  expect_equal(times(xml, "<w:tblStyle w:val=\"CodeBox\""), 2)
  expect_no_match(xml, "</w:tbl>\\s*<w:tbl>")
})

test_that("someone else's reference file switches folio off", {
  skip_without_pandoc()
  own <- tempfile(fileext = ".docx")
  rmarkdown::pandoc_convert(normalizePath("refs.bib"), to = "docx", from = "commonmark", output = own)
  lines <- c("---", "title: T", "author: A", "---", "", "# One", "", "::: {.callout-note}", "A note.", ":::", "", "![A picture.](pic.png)", "", "```{r}", "head(cars, 2)", "```")
  expect_identical(
    word(lines, folio_docx(reference_docx = own)),
    word(lines, rmarkdown::word_document(reference_docx = own, df_print = "kable"))
  )
})

test_that("the contents can be left out", {
  skip_without_pandoc()
  expect_no_match(word(format = folio_docx(toc = FALSE)), "TOC \\\\o")
})

test_that("this copy of the Word files matches the Quarto extension", {
  ext <- file.path("..", "..", "..", "_extensions", "folio")
  skip_if_not(dir.exists(ext))
  for (file in c("word.lua", "folio.docx", file.path("icons", list.files(file.path(ext, "icons"))))) {
    expect_identical(unname(tools::md5sum(file.path(ext, file))), unname(tools::md5sum(asset(file))), info = "Run r/tools/update.sh")
  }
})

test_that("the words of a Word file are in the text itself, not in shapes", {
  skip_without_pandoc()
  xml <- word(c(
    "---", "title: Real title", "subtitle: Under it", "categories: [One, Two]", "---", "", "# A heading", "",
    "::: {.callout-note}", "## Box title", "Box words.", ":::", "", "- [x] Finished", "", "```r", "code()", "```"
  ))
  expect_sound(xml)
  plain <- gsub("(?s)<mc:AlternateContent.*?</mc:AlternateContent>", "", xml, perl = TRUE)
  for (words in c("Real title", "Under it", "A heading", "Box title", "Box words.", "Finished", "code")) expect_match(plain, words, fixed = TRUE)
  first <- regmatches(xml, regexpr("(?<=<w:pStyle w:val=\")[^\"]+", xml, perl = TRUE))
  expect_equal(first, "Title")
  expect_equal(times(xml, "name=\"Corner\""), 12)
  held <- regmatches(xml, gregexpr("(?s)<w:txbxContent>.*?</w:txbxContent>", xml, perl = TRUE))[[1]]
  expect_true(all(grepl("w:val=\"Category\"", held, fixed = TRUE)))
})

test_that("lists in a Word file are real lists with the right numbers", {
  skip_without_pandoc()
  lines <- c("---", "title: T", "---", "", "- one", "    - two", "", "Words.", "", "1. a", "2. b", "    a. c", "    b. d", "", "Words.", "", "8. h", "9. i", "10. j")
  xml <- gsub("(?s)<!--.*?-->", "", word(lines), perl = TRUE)
  used <- function(what) unique(sub(".*\"([0-9]+)\".*", "\\1", regmatches(xml, gregexpr(paste0("<w:", what, " w:val=\"[0-9]+\"/>"), xml))[[1]]))
  expect_equal(used("numId"), c("1", "1001", "1002", "1003"))
  expect_equal(times(xml, "<w:numPr>"), 9)
  numbers <- word(lines, part = "word/numbering.xml")
  list_of <- function(id) regmatches(numbers, regexpr(paste0("(?s)<w:num [^>]*w:numId=\"", id, "\".*?</w:num>"), numbers, perl = TRUE))
  look_of <- function(id) {
    shape <- sub("(?s).*w:abstractNumId w:val=\"([0-9]+)\".*", "\\1", list_of(id), perl = TRUE)
    regmatches(numbers, regexpr(paste0("(?s)<w:abstractNum [^>]*w:abstractNumId=\"", shape, "\".*?</w:abstractNum>"), numbers, perl = TRUE))
  }
  expect_match(look_of("1"), "\u2022", fixed = TRUE)
  expect_match(look_of("1001"), "w:numFmt w:val=\"decimal\"", fixed = TRUE)
  expect_match(look_of("1002"), "w:numFmt w:val=\"lowerLetter\"", fixed = TRUE)
  expect_match(list_of("1003"), "w:startOverride w:val=\"8\"", fixed = TRUE)
})

test_that("headings that start at level two are still headings in Word", {
  skip_without_pandoc()
  xml <- word(c("---", "title: T", "---", "", "## First", "", "Words.", "", "### Under it", "", "Words.", "", "## Second", "", "See [the first](#first)."))
  expect_sound(xml)
  expect_equal(times(xml, "w:pStyle w:val=\"Heading1\""), 2)
  expect_equal(times(xml, "w:pStyle w:val=\"Heading2\""), 1)
  numbered <- word(c("---", "title: T", "---", "", "# First", "", "## Under it", "", "Words."), folio_docx(number_sections = TRUE))
  expect_match(gsub("<[^>]+>", "", numbered), "1 First.*1.1 Under it")
})

test_that("the contents have their own bookmarks, so updating them breaks no other link", {
  skip_without_pandoc()
  xml <- word()
  expect_sound(xml)
  lists <- regmatches(xml, regexpr("(?s)<w:sdtContent>.*?</w:sdtContent>", xml, perl = TRUE))
  linked <- sub(".*w:anchor=\"([^\"]+)\".*", "\\1", regmatches(lists, gregexpr("<w:hyperlink w:anchor=[^>]+>", lists))[[1]])
  expect_gt(length(linked), 4)
  expect_true(all(grepl("^_Toc[0-9]{9}$", linked)))
  expect_equal(anyDuplicated(linked), 0)
})
