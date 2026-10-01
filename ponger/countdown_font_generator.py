import string
from pathlib import Path

from PIL import Image
from PIL import ImageDraw
from PIL import ImageFont


# ==========================================================
# SETTINGS
# ==========================================================

FONT_FILE = "PressStart2P-Regular.ttf"
OUTPUT_FILE = "COUNTDOWN_FONT_PKG.vhd"

FONT_HEIGHT = 256

FONT_SIZE = FONT_HEIGHT

PADDING_X = 24
PADDING_Y = 24


# ==========================================================
# CHARACTERS
# ==========================================================

ALL_CHARACTERS = "321GO! "


OUTPUT_PATH = Path.cwd() / OUTPUT_FILE


print("Generating :", OUTPUT_PATH)


# ==========================================================
# LOAD FONT
# ==========================================================

try:

    font = ImageFont.truetype(
        FONT_FILE,
        FONT_SIZE
    )

except:

    print("Cannot open :", FONT_FILE)
    exit()


print("Font Loaded")
print("Characters :", len(ALL_CHARACTERS))
print("Height :", FONT_HEIGHT)



# ==========================================================
# VHDL HEADER
# ==========================================================

PACKAGE_HEADER = f"""
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

package COUNTDOWN_FONT_PKG is

constant FONT_HEIGHT : integer := {FONT_HEIGHT};

constant MAX_SPANS : integer := 4;

type SPAN_RECORD is record

    left1  : integer;
    right1 : integer;

    left2  : integer;
    right2 : integer;

    left3  : integer;
    right3 : integer;

    left4  : integer;
    right4 : integer;

end record;


type LETTER_LUT is array
(
    0 to FONT_HEIGHT-1
)
of SPAN_RECORD;


type FONT_MEMORY is array
(
    0 to {len(ALL_CHARACTERS)-1}
)
of LETTER_LUT;


type WIDTH_MEMORY is array
(
    0 to {len(ALL_CHARACTERS)-1}
)
of integer;


constant FONT : FONT_MEMORY :=

(
"""


PACKAGE_FOOTER = """

);


constant CHAR_WIDTH : WIDTH_MEMORY :=
(
WIDTH_DATA
);

end package COUNTDOWN_FONT_PKG;

"""


all_widths = []



# ==========================================================
# RENDER CHARACTER
# ==========================================================

def render_character(ch):

    bbox = font.getbbox(ch)

    w = bbox[2] - bbox[0]
    h = bbox[3] - bbox[1]

    img = Image.new(

        "L",

        (

            w + PADDING_X * 2,

            h + PADDING_Y * 2

        ),

        0

    )

    draw = ImageDraw.Draw(img)

    draw.text(

        (

            PADDING_X - bbox[0],

            PADDING_Y - bbox[1]

        ),

        ch,

        fill=255,

        font=font

    )

    return img
# ==========================================================
# CROP TO CONTENT
# ==========================================================

def crop_character(img):

    bbox = img.getbbox()

    if bbox is None:
        return img

    return img.crop(bbox)


# ==========================================================
# CENTER CHARACTER
# ==========================================================

def center_character(img):

    w, h = img.size

    canvas = Image.new(
        "L",
        (
            w + PADDING_X * 2,
            FONT_HEIGHT
        ),
        0
    )

    x = PADDING_X
    y = (FONT_HEIGHT - h) // 2

    canvas.paste(img, (x, y))

    return canvas


# ==========================================================
# CONVERT TO BLACK/WHITE
# ==========================================================

def threshold_image(img):

    return img.point(
        lambda p: 255 if p > 128 else 0
    ).convert("1")


# ==========================================================
# FIND SPANS
# ==========================================================

def find_spans(row):

    spans = []

    inside = False
    start = 0

    for x, pixel in enumerate(row):

        if pixel and not inside:

            inside = True
            start = x

        elif (not pixel) and inside:

            spans.append(
                (
                    start,
                    x - 1
                )
            )

            inside = False

    if inside:

        spans.append(
            (
                start,
                len(row) - 1
            )
        )

    return spans


# ==========================================================
# BITMAP -> LUT
# ==========================================================

def bitmap_to_lut(img):

    lut = []

    w, h = img.size

    pixels = img.load()

    min_x = w
    max_x = -1

    for y in range(h):

        for x in range(w):

            if pixels[x, y]:

                if x < min_x:
                    min_x = x

                if x > max_x:
                    max_x = x

    if max_x < min_x:

        char_width = FONT_HEIGHT // 2

    else:

        char_width = max_x - min_x + 1

    for y in range(h):

        row = []

        for x in range(w):

            row.append(
                1 if pixels[x, y] else 0
            )

        spans = find_spans(row)

        data = []

        for s in spans[:4]:

            data.append(s[0])
            data.append(s[1])

        while len(data) < 8:

            data.append(-1)

        lut.append(tuple(data))

    return lut, char_width


# ==========================================================
# COMPLETE CHARACTER
# ==========================================================

def generate_character(ch):

    img = render_character(ch)

    img = crop_character(img)

    img = center_character(img)

    img = threshold_image(img)

    lut, width = bitmap_to_lut(img)

    return lut, width
# ==========================================================
# ROW -> VHDL
# ==========================================================

def span_to_vhdl(row):

    return (

        "("

        + str(row[0]) + ","

        + str(row[1]) + ","

        + str(row[2]) + ","

        + str(row[3]) + ","

        + str(row[4]) + ","

        + str(row[5]) + ","

        + str(row[6]) + ","

        + str(row[7])

        + ")"

    )


# ==========================================================
# CHARACTER -> VHDL
# ==========================================================

def character_to_vhdl(lut):

    out = []

    out.append("(")

    for i, row in enumerate(lut):

        line = "    " + span_to_vhdl(row)

        if i != len(lut) - 1:

            line += ","

        out.append(line)

    out.append(")")

    return "\n".join(out)


# ==========================================================
# FONT MEMORY
# ==========================================================

def generate_font_memory():

    out = []

    for index, ch in enumerate(ALL_CHARACTERS):

        print("Generating", repr(ch))

        lut, width = generate_character(ch)

        all_widths.append(width)

        out.append("-- " + repr(ch))

        out.append(character_to_vhdl(lut))

        if index != len(ALL_CHARACTERS) - 1:

            out[-1] += ","

    return "\n".join(out)


# ==========================================================
# WIDTH TABLE
# ==========================================================

def generate_width_memory():

    out = []

    for i, width in enumerate(all_widths):

        line = "    " + str(width)

        if i != len(all_widths) - 1:

            line += ","

        out.append(line)

    return "\n".join(out)


# ==========================================================
# BUILD PACKAGE
# ==========================================================

def generate_vhdl():

    print()

    print("-----------------------------")

    print("Generating COUNTDOWN_FONT_PKG")

    print("-----------------------------")

    print()

    font_data = generate_font_memory()

    width_data = generate_width_memory()

    footer = PACKAGE_FOOTER.replace(

        "WIDTH_DATA",

        width_data

    )

    return (

        PACKAGE_HEADER

        + font_data

        + footer

    )


# ==========================================================
# MAIN
# ==========================================================

def main():

    print()

    print("-----------------------------------")

    print("Countdown Font Generator")

    print("-----------------------------------")

    print()

    vhdl = generate_vhdl()

    with open(

        OUTPUT_PATH,

        "w",

        encoding="utf-8"

    ) as file:

        file.write(vhdl)

    print()

    print("-----------------------------------")

    print("DONE")

    print("-----------------------------------")

    print()

    print("File :", OUTPUT_PATH)

    print("Characters :", len(ALL_CHARACTERS))

    print("Height :", FONT_HEIGHT)


if __name__ == "__main__":

    main()
