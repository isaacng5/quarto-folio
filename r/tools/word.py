import json, sys, zipfile
from pathlib import Path

EXT = Path(sys.argv[1])
SANS, SERIF, MONO = "Inter", "Literata", "Menlo"
FONTS = [
    (SANS, "Arial", "020B0604020202020204", "swiss", "variable"),
    (SERIF, "Georgia", "02040502050405020303", "roman", "variable"),
    (MONO, "Consolas", "020B0609020204030204", "modern", "fixed"),
    ("Cambria Math", "", "02040503050406030204", "roman", "variable"),
]
INK, SOFT, MUTED = "0E0E0C", "2A2A26", "6B6B66"
LINE, RULE, CARD, PANEL, CHIP, CODE = "E2E2E2", "A3A39E", "F2F2F0", "F7F7F5", "F0F0EE", "7D12BA"
BOXES = {"Note": "0758E5", "Tip": "00A047", "Warning": "EB9113", "Important": "CC1914", "Caution": "FC5300"}
WIDE, HALF = 9070, 4676
OOXML = "http://schemas.openxmlformats.org"
W = f'xmlns:w="{OOXML}/wordprocessingml/2006/main"'
R = f'xmlns:r="{OOXML}/officeDocument/2006/relationships"'
HEAD = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'


def tag(name, **values):
    return f"<w:{name}" + "".join(f' w:{k}="{v}"' for k, v in values.items()) + "/>"


def edges(sides, colour, size, space):
    return "".join(tag(s, val="single", sz=size, space=space[s], color=colour) for s in sides)


def box(colour, x, top, bottom, size=5):
    space = {"top": top, "left": x, "bottom": bottom, "right": x}
    return "<w:pBdr>" + edges(space, colour, size, space) + "</w:pBdr>"


def para(before=None, after=None, line=None, exact=None, least=None, left=None, right=None, hang=None, stay=False, whole=False, border="", fill=None,
         tabs=(), number=None, snug=False, side=None, level=None, outline=None, breaks=None):
    out = ""
    if stay: out += tag("keepNext")
    if whole: out += tag("keepLines")
    if number: out += "<w:numPr>" + (tag("ilvl", val=number[1]) if number[1] else "") + tag("numId", val=number[0]) + "</w:numPr>"
    out += border
    if fill: out += tag("shd", val="clear", color="auto", fill=fill)
    if tabs: out += "<w:tabs>" + "".join(tag("tab", val=k, pos=p) for k, p in tabs) + "</w:tabs>"
    if breaks is not None: out += tag("suppressAutoHyphens", val=breaks)
    space = {k: v for k, v in (("before", before), ("after", after), ("line", line)) if v is not None}
    if line is not None: space["lineRule"] = "auto"
    if exact is not None: space.update(line=exact, lineRule="exact")
    if least is not None: space.update(line=least, lineRule="atLeast")
    if space: out += tag("spacing", **space)
    indent = {k: v for k, v in (("left", left), ("right", right), ("hanging", hang)) if v is not None}
    if indent: out += tag("ind", **indent)
    if snug: out += tag("contextualSpacing")
    if side: out += tag("jc", val=side)
    if level: out += tag("textAlignment", val=level)
    if outline is not None: out += tag("outlineLvl", val=outline)
    return out


def run(font=None, bold=None, italic=None, caps=False, colour=None, track=None, size=None, under=None, edge=None, fill=None, raw=False, up=None):
    out = ""
    if font: out += tag("rFonts", ascii=font, hAnsi=font, cs=font)
    for name, on in (("b", bold), ("i", italic)):
        if on is not None: out += tag(name, **({} if on else {"val": "0"})) + tag(name + "Cs", **({} if on else {"val": "0"}))
    if caps: out += tag("caps")
    if raw: out += tag("noProof")
    if colour: out += tag("color", val=colour, **({"themeColor": "text1"} if colour == INK else {}))
    if track is not None: out += tag("spacing", val=track)
    if size: out += tag("sz", val=size) + tag("szCs", val=size)
    if under: out += tag("u", val="single" if under != "none" else "none", **({"color": under} if under != "none" else {}))
    if edge: out += tag("bdr", val="single", sz=4, space=0, color=edge)
    if fill: out += tag("shd", val="clear", color="auto", fill=fill)
    if up: out += tag("vertAlign", val=up)
    return out


def key(name):
    return "".join(w[0].upper() + w[1:] for w in name.split())


BUILT_IN = {"Normal", "Body Text", "Title", "Subtitle", "Date", "Bibliography", "Block Text", "footnote text", "caption", "TOC Heading",
            "footer", "table of figures", "Hyperlink", "FollowedHyperlink", "footnote reference", "Default Paragraph Font", "Normal Table", "Strong", "Emphasis"}
styles = []


def style(name, p="", r="", base="Normal", then=None, kind="paragraph", rank=1, link=None, show=True, more="", ident=None, default=False):
    ident = ident or key(name)
    own = name not in BUILT_IN and not name.startswith(("heading ", "toc "))
    out = f'<w:style w:type="{kind}"' + (' w:default="1"' if default else "") + (' w:customStyle="1"' if own else "") + f' w:styleId="{ident}">'
    out += tag("name", val=name)
    if base: out += tag("basedOn", val=base)
    if then: out += tag("next", val=then)
    if link: out += tag("link", val=link)
    out += tag("uiPriority", val=rank)
    if not show: out += tag("semiHidden") + tag("unhideWhenUsed")
    if show: out += tag("qFormat")
    if p: out += f"<w:pPr>{p}</w:pPr>"
    if r: out += f"<w:rPr>{r}</w:rPr>"
    styles.append(out + more + "</w:style>")


GAP = 118
style("Normal", base=None, rank=0, default=True)
style("Body Text", para(after=GAP), rank=0)
style("First Paragraph", base="BodyText", then="BodyText", rank=0)
style("After Table", para(before=206), base="BodyText", then="BodyText", rank=2)
style("Before Table", para(after=163), base="BodyText", then="BodyText", rank=2)
style("Between Tables", para(before=206, after=163), base="BodyText", then="BodyText", rank=2)
style("Compact", para(after=GAP, snug=True), base="BodyText", rank=2)

card = dict(left=458, right=458, border=box(CARD, 21, 21, 0), fill=CARD)
style("Title", para(before=0, after=165, line=216, stay=True, breaks=1, **card), run(bold=True, track=-20, size=55), then="Subtitle", rank=10)
style("Subtitle", para(before=0, after=0, line=254, breaks=1, **card), run(size=25), then="Author", rank=11)
style("Card Labels", para(before=212, after=4, line=316, **card), then="Author", rank=11)
style("Category", para(before=0, after=0, line=240, side="center"), run(caps=True, colour=SOFT, size=14), rank=11)
style("Card Foot", para(before=0, after=0, exact=367, **card), run(size=2), then="Author", rank=40)
style("Author Label", para(before=306, after=40, line=240, stay=True, tabs=[("left", HALF)]), run(bold=True, colour=MUTED, size=15), then="Author", rank=12)
people = dict(tabs=[("left", HALF)], left=HALF, hang=HALF)
value = run(font=SERIF, italic=True, colour=MUTED, size=20)
style("Author", para(after=136, line=273, stay=True, snug=True, **people), value, then="BodyText", rank=12)
style("Date", para(after=136, line=273, **people), value, then="BodyText", rank=12)
style("Abstract Title", para(before=200, after=70, line=240, stay=True), run(caps=True, colour=SOFT, size=16), then="Abstract", rank=13)
style("Abstract", para(after=GAP, line=280), run(size=18), rank=13)

for level, (size, before, after, track) in enumerate(
        [(45, 653, 360, -10), (33, 470, 160, -6), (24, 297, 90, -2), (20, 240, 70, 0), (20, 300, 60, 0), (20, 300, 60, 0),
         (20, 300, 60, 0), (20, 300, 60, 0), (20, 300, 60, 0)], 1):
    rule = "<w:pBdr>" + edges(["bottom", "between"], LINE, 5, {"bottom": 6, "between": 6}) + "</w:pBdr>" if level == 1 else ""
    style(f"heading {level}", para(before=before, after=after, line=240, stay=True, whole=True, border=rule, breaks=1, outline=level - 1, **(dict(right=28) if level == 1 else {})),
          run(bold=True, italic=True if level > 5 else None, colour=INK, track=track, size=size), then="FirstParagraph", rank=9, ident=f"Heading{level}")

style("Block Text", para(before=269, after=263, least=307, left=260, right=260), run(font=SERIF, italic=True, colour=INK, size=21), base="BodyText", rank=14)
style("footnote text", para(after=40, line=250), run(colour=MUTED, size=16), rank=30, ident="FootnoteText")
style("Footnote Block Text", para(left=300, right=300, after=40), base="FootnoteText", rank=30)
style("Bibliography", para(after=GAP, left=300, hang=300), rank=31)
style("Definition Term", para(after=30, stay=True), run(bold=True), then="Definition", rank=15)
style("Definition", para(after=GAP, left=320), rank=15)

style("caption", para(before=0, after=200, line=266), run(colour=MUTED, size=18), rank=16, ident="Caption")
style("Table Caption", para(before=200, after=130, stay=True), base="Caption", rank=16)
style("Image Caption", para(before=150, after=280), base="Caption", rank=16)
style("Part Caption", para(before=80, after=160), base="Caption", rank=16)
style("Figure", para(before=168, after=220, line=240), rank=17)
style("Captioned Figure", para(before=240, after=0, stay=True), base="Figure", rank=17)

tight = dict(before=0, after=0, line=250)
style("Table Text", para(whole=True, **tight), run(size=18), rank=18)
style("Table Heading", para(stay=True), run(bold=True, colour=INK), base="TableText", rank=18)
for name, size in (("Small", 15), ("Tiny", 12)):
    style(f"Table Text {name}", r=run(size=size), base="TableText", rank=18)
    style(f"Table Heading {name}", r=run(size=size), base="TableHeading", rank=18)
    style(f"Table Text {name} Kept", para(stay=True), base=f"TableText{name}", rank=18, show=False)
style("Table Text Kept", para(stay=True), base="TableText", rank=18, show=False)
style("Table End", para(before=0, after=0, exact=80), run(size=12), then="BodyText", rank=40)
style("Front End", para(before=0, after=0, exact=320), run(size=2), then="BodyText", rank=40)
style("Heading Gap", para(before=0, after=0, exact=54, stay=True), run(size=2), then="BodyText", rank=40)
style("Table Gap", para(before=148), base="TableEnd", then="BodyText", rank=40)

code = run(font=MONO, size=16, raw=True)
style("Source Code", para(before=0, after=0, line=278, breaks=1), code, rank=19)
style("Code Edge", para(before=0, after=0, exact=133, right=-180, side="right", stay=True), run(size=2), rank=40)
style("Code Foot", para(before=0, after=0, exact=80, right=-180, side="right"), run(size=2), rank=40)
style("Code Output", para(before=60, after=155, line=278, breaks=1), code, rank=19)
style("Equation", para(before=90, after=218, line=240), then="BodyText", rank=22)
style("Rule", para(before=0, after=243, line=240, border="<w:pBdr>" + edges(["bottom"], LINE, 5, {"bottom": 1}) + "</w:pBdr>"), run(size=12), then="BodyText", rank=22)
style("Box Title", para(before=0, after=42, stay=True, level="center"), run(bold=True, colour=INK), then="BodyText", rank=20)
style("Box Edge", para(before=0, after=0, exact=173, right=-260, side="right", stay=True), run(size=2), then="BoxTitle", rank=40)
style("Box Foot", para(before=0, after=0, exact=20, right=-260, side="right"), run(size=2), rank=40)
style("Tab Title", para(before=240, after=120, stay=True, border="<w:pBdr>" + edges(["bottom"], LINE, 5, {"bottom": 4}) + "</w:pBdr>"),
      run(bold=True, size=19), then="BodyText", rank=21)

style("TOC Heading", para(before=130, after=97, line=240, stay=True), run(bold=True, colour=MUTED, size=14), then="TOC1", rank=39)
for level, (left, size, colour) in enumerate([(0, 17, SOFT), (140, 16, MUTED), (280, 16, MUTED)], 1):
    style(f"toc {level}", para(after=56, line=240, left=left, right=300, tabs=[("right", 4240)]), run(colour=colour, size=size), then="Normal", rank=39, ident=f"TOC{level}")
style("table of figures", para(after=110, line=250), run(bold=True, colour=INK, size=16), then="Normal", rank=39, ident="TableofFigures")
style("footer", para(after=0, line=240, side="center"), run(colour=MUTED, size=16), rank=99, ident="Footer")

char = dict(kind="character", base="DefaultParagraphFont")
style("Default Paragraph Font", kind="character", base=None, rank=1, show=False, default=True)
style("Verbatim Char", r=run(font=MONO, raw=True), rank=22, **char)
style("Inline Code", r=run(font=MONO, colour=CODE, size=17, fill=CHIP, raw=True), rank=22, **char)
style("Inline Code Small", r=run(font=MONO, colour=CODE, size=14, fill=CHIP, raw=True), rank=22, **char)
style("Title Small", r=run(size=42), rank=10, **char)
style("Title Tiny", r=run(size=33), rank=10, **char)
style("Hyperlink", r=run(colour=INK, under=RULE), rank=23, **char)
style("FollowedHyperlink", r=run(colour=INK, under=RULE), rank=23, **char)
style("footnote reference", r=run(up="superscript"), rank=30, ident="FootnoteReference", **char)
style("Tag Gap", r=run(track=24), rank=40, **char)
style("Contents Link", rank=39, **char)
style("Contents Label", r=run(font=MONO, bold=False, colour=INK, size=13, raw=True), rank=39, **char)
style("Section Number", rank=39, **char)

theme = json.loads((EXT / "folio.theme").read_text())["text-styles"]
for name, look in theme.items():
    name = {"Others": "Other"}.get(name, name) + "Tok"
    style(name, r=run(colour=look["text-color"].strip("#").upper(), bold=True if look.get("bold") else None), rank=50, **char)


def table(name, borders="", margins=(0, 0, 0, 0), fill=None, inside="", rank=60, base="TableNormal", ident=None, size=None):
    inner = "".join(tag(s, w=v, type="dxa") for s, v in zip(("top", "left", "bottom", "right"), margins))
    more = "<w:tblPr>" + tag("tblInd", w=0, type="dxa") + (f"<w:tblBorders>{borders}</w:tblBorders>" if borders else "") + f"<w:tblCellMar>{inner}</w:tblCellMar></w:tblPr>"
    if fill: more += "<w:tcPr>" + tag("shd", val="clear", color="auto", fill=fill) + "</w:tcPr>"
    style(name, r=run(size=size), more=more + inside, kind="table", base=base, rank=rank, ident=ident)


none = {s: 0 for s in ("top", "left", "bottom", "right", "insideH")}
styles.append('<w:style w:type="table" w:default="1" w:styleId="TableNormal"><w:name w:val="Normal Table"/><w:uiPriority w:val="99"/><w:semiHidden/><w:unhideWhenUsed/>'
              '<w:tblPr><w:tblInd w:w="0" w:type="dxa"/><w:tblCellMar><w:top w:w="0" w:type="dxa"/><w:left w:w="0" w:type="dxa"/><w:bottom w:w="0" w:type="dxa"/><w:right w:w="0" w:type="dxa"/></w:tblCellMar></w:tblPr></w:style>')
first = '<w:tblStylePr w:type="firstRow"><w:tcPr><w:tcBorders>' + edges(["bottom"], INK, 8, none) + "</w:tcBorders></w:tcPr></w:tblStylePr>"
table("Table", edges(["top", "bottom", "insideH"], LINE, 5, none), (64, 140, 62, 140), inside=first)
table("Columns")
for name, colour in BOXES.items():
    tint = "".join(f"{round(255 - (255 - int(colour[i:i + 2], 16)) * .07):02X}" for i in (0, 2, 4))
    table(f"{name} Box", edges(["top", "left", "bottom", "right"], LINE, 4, none), (0, 260, 0, 260), fill=tint, size=18)
table("Code Box", edges(["top", "left", "bottom", "right"], LINE, 4, none), (0, 180, 0, 180), fill=PANEL)

defaults = ('<w:docDefaults><w:rPrDefault><w:rPr><w:rFonts w:asciiTheme="minorHAnsi" w:eastAsiaTheme="minorEastAsia" w:hAnsiTheme="minorHAnsi" w:cstheme="minorBidi"/>'
            f'<w:color w:val="{INK}" w:themeColor="text1"/><w:sz w:val="20"/><w:szCs w:val="20"/><w:lang w:val="en-GB" w:eastAsia="en-US" w:bidi="ar-SA"/></w:rPr></w:rPrDefault>'
            '<w:pPrDefault><w:pPr><w:spacing w:after="0" w:line="288" w:lineRule="auto"/></w:pPr></w:pPrDefault></w:docDefaults>')


def font(name, other, panose, family, pitch):
    return (f'<w:font w:name="{name}">' + (tag("altName", val=other) if other else "") + tag("panose1", val=panose) + tag("charset", val="00")
            + tag("family", val=family) + tag("pitch", val=pitch) + "</w:font>")


def scheme():
    colours = dict(dk1=INK, lt1="FFFFFF", dk2=MUTED, lt2=CARD, accent1="2A4A3A", accent2="A8843A", accent3="0758E5", accent4="00A047",
                   accent5="EB9113", accent6="CC1914", hlink=INK, folHlink=INK)
    fill = '<a:solidFill><a:schemeClr val="phClr"/></a:solidFill>'
    line = f'<a:ln w="6350">{fill}<a:prstDash val="solid"/></a:ln>'
    face = f'<a:latin typeface="{SANS}"/><a:ea typeface=""/><a:cs typeface=""/>'
    return (HEAD + f'<a:theme xmlns:a="{OOXML}/drawingml/2006/main" name="folio"><a:themeElements><a:clrScheme name="folio">'
            + "".join(f'<a:{k}><a:srgbClr val="{v}"/></a:{k}>' for k, v in colours.items())
            + f'</a:clrScheme><a:fontScheme name="folio"><a:majorFont>{face}</a:majorFont><a:minorFont>{face}</a:minorFont></a:fontScheme>'
            + f'<a:fmtScheme name="folio"><a:fillStyleLst>{fill * 3}</a:fillStyleLst><a:lnStyleLst>{line * 3}</a:lnStyleLst>'
            + "<a:effectStyleLst>" + "<a:effectStyle><a:effectLst/></a:effectStyle>" * 3 + f"</a:effectStyleLst><a:bgFillStyleLst>{fill * 3}</a:bgFillStyleLst></a:fmtScheme>"
            + "</a:themeElements></a:theme>")


def page(kind):
    return f'<w:{kind} w:type="separator" w:id="-1"><w:p><w:r><w:separator/></w:r></w:p></w:{kind}><w:{kind} w:type="continuationSeparator" w:id="0"><w:p><w:r><w:continuationSeparator/></w:r></w:p></w:{kind}>'


field = "".join(f"<w:r>{x}</w:r>" for x in ('<w:fldChar w:fldCharType="begin"/>', '<w:instrText xml:space="preserve"> PAGE </w:instrText>',
                                               '<w:fldChar w:fldCharType="separate"/>', "<w:t>1</w:t>", '<w:fldChar w:fldCharType="end"/>'))
sample = "".join(f'<w:p><w:pPr><w:pStyle w:val="{s}"/></w:pPr><w:r><w:t>{t}</w:t></w:r></w:p>' for s, t in (
    ("Title", "Title"), ("Subtitle", "Subtitle"), ("Author", "Author"), ("Heading1", "Heading 1"), ("BodyText", "Change the styles in this file to change how every document looks.")))
section = ('<w:sectPr><w:footerReference w:type="default" r:id="rId9"/><w:pgSz w:w="11906" w:h="16838"/>'
           '<w:pgMar w:top="1417" w:right="1418" w:bottom="1417" w:left="1418" w:header="708" w:footer="794" w:gutter="0"/><w:cols w:space="708"/></w:sectPr>')
settings = ('<w:zoom w:percent="100"/><w:defaultTabStop w:val="720"/><w:characterSpacingControl w:val="doNotCompress"/>'
            '<w:footnotePr><w:footnote w:id="-1"/><w:footnote w:id="0"/></w:footnotePr>'
            f'<w:compat><w:compatSetting w:name="compatibilityMode" w:uri="http://schemas.microsoft.com/office/word" w:val="15"/></w:compat>'
            '<m:mathPr><m:mathFont m:val="Cambria Math"/><m:brkBin m:val="before"/><m:brkBinSub m:val="--"/><m:smallFrac m:val="0"/><m:dispDef/>'
            '<m:lMargin m:val="0"/><m:rMargin m:val="0"/><m:defJc m:val="centerGroup"/><m:wrapIndent m:val="1440"/><m:intLim m:val="subSup"/><m:naryLim m:val="undOvr"/></m:mathPr>'
            '<w:themeFontLang w:val="en-GB"/><w:clrSchemeMapping w:bg1="light1" w:t1="dark1" w:bg2="light2" w:t2="dark2" w:accent1="accent1" w:accent2="accent2"'
            ' w:accent3="accent3" w:accent4="accent4" w:accent5="accent5" w:accent6="accent6" w:hyperlink="hyperlink" w:followedHyperlink="followedHyperlink"/>'
            '<w:decimalSymbol w:val="."/><w:listSeparator w:val=","/>')

levels = "".join(f'<w:lvl w:ilvl="{i}">' + tag("start", val=1) + tag("numFmt", val="bullet") + tag("lvlText", val="•") + tag("lvlJc", val="left") + "<w:pPr>" + tag("ind", left=round(432.5 * (i + 1)), hanging=253)
                 + "</w:pPr></w:lvl>" for i in range(9))
bullets = f'<w:abstractNum w:abstractNumId="1">{tag("multiLevelType", val="hybridMultilevel")}{levels}</w:abstractNum><w:num w:numId="1"><w:abstractNumId w:val="1"/></w:num>'

parts = {
    "word/styles.xml": ("styles", f"<w:styles {W}>{defaults}{''.join(styles)}</w:styles>"),
    "word/settings.xml": ("settings", f'<w:settings {W} xmlns:m="{OOXML}/officeDocument/2006/math">{settings}</w:settings>'),
    "word/webSettings.xml": ("webSettings", f"<w:webSettings {W}/>"),
    "word/fontTable.xml": ("fontTable", f"<w:fonts {W}>{''.join(font(*f) for f in FONTS)}</w:fonts>"),
    "word/numbering.xml": ("numbering", f"<w:numbering {W}>{bullets}</w:numbering>"),
    "word/footnotes.xml": ("footnotes", f"<w:footnotes {W}>{page('footnote')}</w:footnotes>"),
    "word/comments.xml": ("comments", f"<w:comments {W}/>"),
    "word/footer1.xml": ("footer", f'<w:ftr {W}><w:p><w:pPr><w:pStyle w:val="Footer"/></w:pPr>{field}</w:p></w:ftr>'),
}
word = "application/vnd.openxmlformats-officedocument.wordprocessingml"
kinds = "".join(f'<Override PartName="/{p}" ContentType="{word}.{k}+xml"/>' for p, (k, _) in parts.items())
links = "".join(f'<Relationship Id="rId{i}" Type="{OOXML}/officeDocument/2006/relationships/{k}" Target="{p[5:]}"/>' for i, (p, (k, _)) in enumerate(parts.items(), 2))
rels = f'<Relationships xmlns="{OOXML}/package/2006/relationships">'
files = {
    "[Content_Types].xml": f'<Types xmlns="{OOXML}/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
                           f'<Default Extension="xml" ContentType="application/xml"/><Override PartName="/word/document.xml" ContentType="{word}.document.main+xml"/>'
                           '<Override PartName="/word/theme/theme1.xml" ContentType="application/vnd.openxmlformats-officedocument.theme+xml"/>'
                           f'<Override PartName="/docProps/core.xml" ContentType="application/vnd.openxmlformats-package.core-properties+xml"/>{kinds}</Types>',
    "_rels/.rels": rels + f'<Relationship Id="rId1" Type="{OOXML}/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>'
                          f'<Relationship Id="rId2" Type="{OOXML}/package/2006/relationships/metadata/core-properties" Target="docProps/core.xml"/></Relationships>',
    "docProps/core.xml": f'<cp:coreProperties xmlns:cp="{OOXML}/package/2006/metadata/core-properties" xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:title>folio</dc:title></cp:coreProperties>',
    "word/_rels/document.xml.rels": rels + links + f'<Relationship Id="rId1" Type="{OOXML}/officeDocument/2006/relationships/theme" Target="theme/theme1.xml"/></Relationships>',
    "word/_rels/footnotes.xml.rels": rels + "</Relationships>",
    "word/theme/theme1.xml": scheme()[len(HEAD):],
    "word/document.xml": f"<w:document {W} {R}><w:body>{sample}{section}</w:body></w:document>",
    **{p: body for p, (_, body) in parts.items()},
}

with zipfile.ZipFile(EXT / "folio.docx", "w", zipfile.ZIP_DEFLATED) as out:
    for name, body in files.items():
        out.writestr(zipfile.ZipInfo(name, (2026, 1, 1, 0, 0, 0)), HEAD + body, zipfile.ZIP_DEFLATED)
print("folio.docx", (EXT / "folio.docx").stat().st_size)
