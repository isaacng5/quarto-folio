#!/bin/bash
set -euo pipefail
url=https://isaacng5.github.io/quarto-folio
cd "$(mktemp -d)"
git clone -q https://github.com/isaacng5/quarto-folio.git .

cat > head.html <<HTML
<meta name="description" content="A Quarto and R Markdown template that turns one file into a web page, a PDF, a Word document and a talk, with side panels for contents and figures, and light, dark and paper modes.">
<meta property="og:type" content="website">
<meta property="og:site_name" content="folio">
<meta property="og:title" content="folio, a template for reports and papers">
<meta property="og:description" content="Contents on one side, every figure and table on the other, and light, dark and paper colours to read it in.">
<meta property="og:url" content="$url/">
<meta property="og:image" content="$url/template_files/card.jpg">
<meta property="og:image:width" content="2560">
<meta property="og:image:height" content="1280">
<meta property="og:image:alt" content="A folio page in paper mode turning like the leaf of a book, with dark mode underneath and light mode under that">
<meta name="twitter:card" content="summary_large_image">
HTML
echo 'include-in-header: head.html' > demo.yml

quarto render template.qmd --to folio-typst
quarto render template.qmd --to folio-docx
quarto render template.qmd --to folio-revealjs -M embed-resources:true
quarto render template.qmd --to folio-html --metadata-file demo.yml
cp screenshots/folio-card.jpg template_files/card.jpg
cp template.pdf template_files/folio.pdf
cp template.slides.html template_files/slides.html
cp template.docx template_files/folio.docx
perl -pi -e 's|href="template\.pdf"|href="template_files/folio.pdf"|g; s|href="template\.slides\.html"|href="template_files/slides.html"|g; s|href="template\.docx"|href="template_files/folio.docx"|g' template.html
grep -q 'href="template_files/folio.pdf"' template.html
grep -q 'href="template_files/slides.html"' template.html
grep -q 'href="template_files/folio.docx"' template.html
quarto publish gh-pages template.qmd --no-render --no-prompt --no-browser
echo "Live at $url/"
