#show: folio-page.with(
$if(title)$
  title: [$title$],
$endif$
$if(subtitle)$
  subtitle: [$subtitle$],
$endif$
$if(by-author)$
  authors: (
$for(by-author)$
$if(it.name.literal)$
    (name: [$it.name.literal$], places: ($for(it.affiliations)$$if(it.name)$[$it.name$], $endif$$endfor$)),
$endif$
$endfor$
  ),
$elseif(author)$
  authors: ($for(author)$(name: [$author$], places: ()), $endfor$),
$endif$
$if(date)$
  date: [$date$],
$endif$
$if(date-modified)$
  modified: [$date-modified$],
$endif$
$if(categories)$
  categories: ($for(categories)$[$categories$], $endfor$),
$endif$
$if(keywords)$
  keywords: ($for(keywords)$[$keywords$], $endfor$),
$endif$
$if(abstract)$
  abstract: [$abstract$],
$endif$
$if(folio-letter)$
  letter: (
    from: ($for(folio-from)$[$folio-from$], $endfor$),
    to: ($for(folio-to)$[$folio-to$], $endfor$),
    plain: $if(folio-plain)$true$else$false$endif$,
  ),
$endif$
  labels: (
$if(labels.authors)$
    authors: [$labels.authors$],
$endif$
$if(labels.affiliations)$
    places: [$labels.affiliations$],
$endif$
$if(labels.published)$
    date: [$labels.published$],
$endif$
$if(labels.modified)$
    modified: [$labels.modified$],
$endif$
$if(labels.keywords)$
    keywords: [$labels.keywords$],
$endif$
$if(labels.abstract)$
    abstract: [$labels.abstract$],
$endif$
  ),
$if(lang)$
  lang: "$lang$",
$endif$
$if(region)$
  region: "$region$",
$endif$
$if(papersize)$
  paper: "$papersize$",
$endif$
$if(margin-geometry)$
  margin: none,
$elseif(margin)$
  margin: ($for(margin/pairs)$$margin.key$: $margin.value$, $endfor$),
$endif$
$if(mainfont)$
  font: "$mainfont$",
$endif$
$if(fontsize)$
  fontsize: $fontsize$,
$endif$
$if(folio-faces)$
  faces: ($for(folio-faces)$("$folio-faces.letters$", "$folio-faces.font$"), $endfor$),
$endif$
$if(section-numbering)$
  section-numbering: "$section-numbering$",
$endif$
$if(toc)$
  toc: true,
$endif$
$if(toc-title)$
  toc-title: [$toc-title$],
$endif$
$if(toc-depth)$
  toc-depth: $toc-depth$,
$endif$
$if(columns)$
  cols: $columns$,
$endif$
)
