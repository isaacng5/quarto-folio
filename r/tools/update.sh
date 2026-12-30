#!/bin/bash
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
ext=$(cd "$here/../_extensions/folio" && pwd)
out=$here/inst/folio
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

mkdir -p "$work/_extensions" && cp -R "$ext" "$work/_extensions/"
printf -- '---\ntitle: x\nformat: folio-html\n---\n\n## A\n\n```r\nx <- 1\n```\n\n![a](a.png)\n' > "$work/x.qmd"
printf 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==' | base64 -d > "$work/a.png"
(cd "$work" && quarto render x.qmd --quiet)
libs=$work/x_files/libs

printf -- '---\ntitle: x\nformat: folio-revealjs\n---\n\n## A\n\n```r\nx <- 1\n```\n' > "$work/s.qmd"
(cd "$work" && quarto render s.qmd --quiet)
deck=$work/s_files/libs
mkdir -p "$out/slides"
{
  cat "$deck/revealjs/dist/reset.css" "$deck/revealjs/dist/reveal.css" "$deck"/quarto-html/quarto-syntax-highlighting-*.css
  python3 - "$work"/s*.html <<'PY2'
import re, sys
page = open(sys.argv[1], encoding="utf8").read()
print("\n".join(re.findall(r"<style[^>]*>(.*?)</style>", page[:page.index("<body")], re.S)))
PY2
  cat "$deck"/revealjs/dist/theme/quarto-*.css
} | sed -e '/^\/\*# sourceMappingURL/d' -e 's/@import"[^"]*";//g' > "$out/slides/slides.css"
cp "$deck/revealjs/dist/reveal.js" "$deck/revealjs/plugin/notes/notes.js" "$deck/quarto-html/tabby.min.js" "$out/slides/"
cp "$ext"/slides/slides.js "$ext"/slides/fonts.css "$ext"/slides/*.woff2 "$out/slides/"

mkdir -p "$out/fonts" "$out/literata"
cat "$libs"/bootstrap/bootstrap-*.min.css "$libs"/quarto-html/quarto-syntax-highlighting-*.css \
    "$libs"/quarto-contrib/glightbox/glightbox.min.css "$libs"/quarto-contrib/glightbox/lightbox.css \
    | sed '/^\/\*# sourceMappingURL/d' > "$out/folio.css"
cp "$libs/bootstrap/bootstrap.min.js" "$libs/quarto-contrib/glightbox/glightbox.min.js" "$out/"
cp "$ext/folio.html" "$ext/folio.lua" "$ext/typst-template.typ" "$ext/typst-show.typ" "$out/"
cp "$ext/word.lua" "$ext/folio.docx" "$out/"
mkdir -p "$out/icons" && cp "$ext"/icons/* "$out/icons/"
cp "$ext"/fonts/* "$out/fonts/"
cp "$ext"/literata/* "$out/literata/"

{
  echo "Made by tools/update.sh with Quarto $(quarto --version). Do not edit these files here."
  echo "folio.css bootstrap.min.js glightbox.min.js folio.html folio.lua typst-template.typ typst-show.typ word.lua folio.docx icons/ fonts/ literata/"
  (cd "$ext" && cat folio.scss folio.html folio.lua typst-template.typ typst-show.typ word.lua folio.docx icons/* fonts/* literata/* | cksum | cut -d' ' -f1)
} > "$out/SOURCE"
echo "The R package now matches the extension."
