# foliodown 1.4.1

* In the PDF, a table taller than a page carries on to the next one. Before, its last rows could land on top of each other. A row stays in one piece unless it is very long.
* In the PDF, a picture with a link target of its own, or inside a div, keeps its size. Before, it could disappear. Links to such pictures now work on the page and in slides too.
* Figures and tables that you number by hand, such as "Table S5a: Sample", appear in the lists at the front of the PDF and the Word document, as they already did on the page.
* When four or more authors share affiliations, each one is listed once, with small numbers after the names.
* Slides: a long caption is cut to its first sentences and the rest goes into your speaker notes, so charts are bigger. Notes under a table go there too. A long list of references rolls up like any other slide, and a sentence that cites somebody else's work is never used as a headline.
* Confidence intervals stay on one line where there is room.
* In Word, a table of up to 24 rows stays on one page, and the word Contents is never left alone at the foot of a page.

# foliodown 1.4.0

* New: `folio_slides()` makes a talk. Next to the page or the PDF, it is a short version of your report with the full text in your speaker notes. On its own, it shows exactly what you write.
* New: `folio_docx()` makes a Word document that looks like the PDF. Every heading, list, box and table is ordinary Word text that anyone can edit. Set `reference_docx` to a journal's own template and folio's styling switches off.
* New: letters. A `letter` block at the top of a document turns `folio_pdf()` into a letter. It can take the title, your name and your address from a report.
* On the page, long tables, code and captions fold behind a button that says how much there is. Wide tables slide sideways and keep their first column in view. `folio-fold: false` at the top of the document switches this off.
* Boxes have a thin even line and a light tint, and neither they nor quotes have a bar down the side.
* In the PDF, tables with several columns are no longer smaller than the others, and a very wide table is split before a heading has to break.
* Small pictures sit on the left in every format. The chunk option `fig.align` moves them, and the caption goes with them.
* In the PDF, lists have even gaps, and tick boxes no longer have a bullet beside them.

# foliodown 1.3.5

* On a Mac, a table with Chinese or some accented letters in it no longer stops the PDF from being made. Labels in those alphabets work too.
* On a Mac, the PDF shows Korean, Hindi and six other scripts instead of empty boxes, and Chinese and Japanese are in a font that matches the page.

# foliodown 1.3.4

* On phones and tablets, a page with no figures or tables no longer has an empty white panel over the text.
* Long code in the list of contents breaks without gaining a hyphen.

# foliodown 1.3.3

* Very long words, web addresses, code and equations stay inside the page and the PDF. Before, they could run off the edge.
* A table with too many columns for a PDF page is split into several, one under the other. Before, the text shrank until nobody could read it.
* Very tall pictures, and ones asked for at a huge size, are made to fit.
* In the PDF, a section with only charts in it keeps them under its heading.
* A web address among the keywords no longer spills onto the page.

# foliodown 1.3.2

* The page brings its own font, so it no longer asks Google for one.
* The labels above the author and date, the numbers beside smaller headings, and some code colours are darker and easier to read.
* A table too wide for the page can be reached with the Tab key and moved with the arrow keys.
* `folio_pdf()` finds the Typst inside Quarto 1.6 when R runs outside RStudio. Before, it could say Typst was missing.

# foliodown 1.3.1

* The PDF no longer has a bar across the top of each page. The page number is now at the foot. The margins are an even 2.5 cm.
* Printing the web page leaves a proper margin.

# foliodown 1.3.0

* First version. `folio_html()` makes the web page and `folio_pdf()` the PDF, both from the Knit button.
