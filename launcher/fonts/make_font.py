#!/usr/bin/env python3
"""Makes the launcher's two fonts out of Outfit, a free font whose letters are close to those of the PlayOnline Viewer.

    pip install fonttools skia-pathops ttfautohint-py
    python make_font.py "Outfit[wght].ttf"

The viewer sets its letters bold, large and wide apart. Windows Forms can't change the space between letters, so the
space is part of these fonts. Outfit: https://github.com/Outfitio/Outfit-Fonts, SIL Open Font License, see OFL.txt.
"""

import sys
from io import BytesIO
from pathlib import Path

from fontTools import subset
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import TTFont
from fontTools.ttLib.scaleUpem import scale_upem
from fontTools.varLib.instancer import OverlapMode, instantiateVariableFont
from ttfautohint import ttfautohint

FAMILY = "Roguelite Viewer"
STYLES = {"Regular": 500, "Bold": 700}
SIZE = 1.04  # Letters nearly as large as those of Verdana, which the launcher used before
LETTER_SPACE = {"Regular": 0.02, "Bold": 0.05}  # In em, after each letter
WORD_SPACE = 0.06  # In em, on top of that
ASCENT, DESCENT = 1.005, 0.21  # In em, as in Verdana, so that lines keep their height


def add_diamond(font: TTFont, em: int) -> None:
    """The news line puts a black diamond between its messages."""
    pen = TTGlyphPen(None)
    middle, half, left = int(em * 0.36), int(em * 0.25), int(em * 0.05)
    pen.moveTo((left, middle))
    pen.lineTo((left + half, middle + half))
    pen.lineTo((left + 2 * half, middle))
    pen.lineTo((left + half, middle - half))
    pen.closePath()
    font["glyf"]["diamond"] = pen.glyph()
    font["hmtx"]["diamond"] = (2 * left + 2 * half, left)
    font.setGlyphOrder(list(dict.fromkeys([*font.getGlyphOrder(), "diamond"])))
    for table in font["cmap"].tables:
        if table.isUnicode():
            table.cmap[0x25C6] = "diamond"


def make(source: str, style: str, weight: int) -> None:
    font = instantiateVariableFont(TTFont(source), {"wght": weight}, overlap=OverlapMode.REMOVE)
    options = subset.Options(layout_features=[], name_IDs=[0, 13, 14], notdef_outline=True)
    subsetter = subset.Subsetter(options)
    subsetter.populate(unicodes=[*range(0x20, 0x7F), *range(0xA0, 0x180), *range(0x2010, 0x2027), 0x20AC, 0x2122])
    subsetter.subset(font)

    # Larger letters in the same em
    em = font["head"].unitsPerEm
    scale_upem(font, round(em * SIZE))
    font["head"].unitsPerEm = em

    names = {glyph: code for code, glyph in font.getBestCmap().items()}
    for glyph, (width, left) in list(font["hmtx"].metrics.items()):
        if width > 0:
            extra = LETTER_SPACE[style] + (WORD_SPACE if names.get(glyph) in (0x20, 0xA0) else 0)
            font["hmtx"][glyph] = (width + round(em * extra), left)

    add_diamond(font, em)

    metrics, header = font["OS/2"], font["hhea"]
    ascent, descent = round(em * ASCENT), round(em * DESCENT)
    header.ascent, header.descent, header.lineGap = ascent, -descent, 0
    metrics.usWinAscent, metrics.usWinDescent = ascent, descent
    metrics.sTypoAscender, metrics.sTypoDescender, metrics.sTypoLineGap = ascent, -descent, 0
    metrics.fsType = 0
    metrics.usWeightClass = 700 if style == "Bold" else 400
    metrics.fsSelection = 0x20 if style == "Bold" else 0x40
    font["head"].macStyle = 1 if style == "Bold" else 0

    full = FAMILY if style == "Regular" else f"{FAMILY} {style}"
    names = {1: FAMILY, 2: style, 3: f"{full}, made from Outfit", 4: full, 5: "Version 1.000", 6: full.replace(" ", "") + f"-{style}"}
    for number, text in names.items():
        font["name"].setName(text, number, 3, 1, 0x409)

    data = BytesIO()
    font.save(data)
    target = Path(__file__).with_name(f"viewer-{style.lower()}.ttf")
    target.write_bytes(ttfautohint(in_buffer=data.getvalue(), no_info=True, windows_compatibility=False, hinting_range_min=8, hinting_range_max=40))
    print(target.name, target.stat().st_size)


if __name__ == "__main__":
    for name, wanted in STYLES.items():
        make(sys.argv[1], name, wanted)
