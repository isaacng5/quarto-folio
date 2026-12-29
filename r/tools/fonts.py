"""Cuts the fixed weights folio's PDF needs from the Inter variable fonts.

    python3 r/tools/fonts.py <folder with Google's Inter download> _extensions/folio/fonts

Needs fonttools. Inter is under the SIL Open Font License, which allows this as
long as the result stays under the same licence. The cuts have their own names
so they never clash with a copy of Inter the reader already has.
"""
import shutil, sys
from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

SRC, OUT = sys.argv[1], sys.argv[2]
ROMAN, ITALIC = "Inter-VariableFont_opsz,wght.ttf", "Inter-Italic-VariableFont_opsz,wght.ttf"
CUTS = [
    # family, style, source, weight, optical size
    ("Folio Text", "Regular", ROMAN, 400, 14),
    ("Folio Text", "Italic", ITALIC, 400, 14),
    ("Folio Text", "SemiBold", ROMAN, 600, 14),
    ("Folio Text", "Bold", ROMAN, 700, 14),
    ("Folio Text", "Bold Italic", ITALIC, 700, 14),
    ("Folio Display", "SemiBold", ROMAN, 600, 32),
    ("Folio Display", "Bold", ROMAN, 700, 32),
]
# Latin with every European accent and Vietnamese, Greek, Cyrillic, maths and arrows.
KEEP = [(0x20, 0x17F), (0x18F, 0x18F), (0x192, 0x192), (0x1A0, 0x1B0), (0x1CD, 0x1DC), (0x218, 0x21B),
        (0x259, 0x259), (0x2BB, 0x2DD), (0x300, 0x338), (0x370, 0x3FF), (0x400, 0x45F), (0x490, 0x4E9),
        (0x1E80, 0x1EF9), (0x2000, 0x206F), (0x2070, 0x209F), (0x20A0, 0x20CF), (0x2100, 0x218F),
        (0x2190, 0x21FF), (0x2200, 0x22FF), (0x2460, 0x2473), (0x25A0, 0x25FF), (0x2605, 0x2606),
        (0x2713, 0x2717), (0xFB01, 0xFB02), (0xFFFD, 0xFFFD)]
FEATURES = ["kern", "mark", "mkmk", "ccmp", "locl", "tnum", "sups", "subs", "case"]

for family, style, source, weight, size in CUTS:
    font = instancer.instantiateVariableFont(TTFont(f"{SRC}/{source}"), {"wght": weight, "opsz": size})
    cut = subset.Subsetter(subset.Options(
        layout_features=FEATURES, hinting=False, name_IDs=["*"], notdef_outline=True, glyph_names=False,
        drop_tables=["gasp", "prep", "STAT", "MVAR", "HVAR", "avar", "DSIG"]))
    cut.populate(unicodes=[u for a, b in KEEP for u in range(a, b + 1)])
    cut.subset(font)

    plain = style in ("Regular", "Italic", "Bold", "Bold Italic")
    ps = f"{family}-{style}".replace(" ", "")
    credit, licence, url = (font["name"].getDebugName(i) for i in (0, 13, 14))
    font["name"].names = []
    for i, text in {0: credit, 1: family if plain else f"{family} {style}", 2: style if plain else "Regular",
                    3: f"folio;{ps}", 4: f"{family} {style}", 5: "Version 4.001", 6: ps,
                    10: "Fixed weights cut from Inter for folio's PDF.", 13: licence, 14: url,
                    16: family, 17: style}.items():
        font["name"].setName(text, i, 3, 1, 0x409)
    bold, italic, os2 = weight == 700, source == ITALIC, font["OS/2"]
    os2.usWeightClass = weight
    os2.fsSelection = os2.fsSelection & ~0b1100001 | bold << 5 | italic | (not bold and not italic) << 6
    font["head"].macStyle = bold | italic << 1
    font.save(f"{OUT}/{ps}.ttf")
    print(ps)
shutil.copy(f"{SRC}/OFL.txt", OUT)
