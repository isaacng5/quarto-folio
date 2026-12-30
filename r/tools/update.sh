#!/bin/bash
# Brings the R package in step with the Quarto extension. Run it after changing
# anything in _extensions/folio, from anywhere:
#
#   bash r/tools/update.sh
#
# Everything it writes is listed in inst/folio/SOURCE. Those files are never
# edited by hand. The rest of inst/folio belongs to the package.
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
ext=$(cd "$here/../_extensions/folio" && pwd)
out=$here/inst/folio
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# Quarto turns folio.scss into plain CSS, so let it, and take the result.
mkdir -p "$work/_extensions" && cp -R "$ext" "$work/_extensions/"
printf -- '---\ntitle: x\nformat: folio-html\n---\n\n## A\n\n```r\nx <- 1\n```\n\n![a](a.png)\n' > "$work/x.qmd"
printf 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==' | base64 -d > "$work/a.png"
(cd "$work" && quarto render x.qmd --quiet)
libs=$work/x_files/libs

mkdir -p "$out/fonts" "$out/literata"
cat "$libs"/bootstrap/bootstrap-*.min.css "$libs"/quarto-html/quarto-syntax-highlighting-*.css \
    "$libs"/quarto-contrib/glightbox/glightbox.min.css "$libs"/quarto-contrib/glightbox/lightbox.css \
    | sed '/^\/\*# sourceMappingURL/d' > "$out/folio.css"
cp "$libs/bootstrap/bootstrap.min.js" "$libs/quarto-contrib/glightbox/glightbox.min.js" "$out/"
cp "$ext/folio.html" "$ext/folio.lua" "$ext/typst-template.typ" "$ext/typst-show.typ" "$out/"
cp "$ext"/fonts/* "$out/fonts/"
cp "$ext"/literata/* "$out/literata/"

{
  echo "Made by tools/update.sh with Quarto $(quarto --version). Do not edit these files here."
  echo "folio.css bootstrap.min.js glightbox.min.js folio.html folio.lua typst-template.typ typst-show.typ fonts/ literata/"
  (cd "$ext" && cat folio.scss folio.html folio.lua typst-template.typ typst-show.typ fonts/* literata/* | cksum | cut -d' ' -f1)
} > "$out/SOURCE"
echo "The R package now matches the extension."
