import string
from pathlib import Path

from PIL import Image,ImageDraw,ImageFont


# Settings

FONT_FILE = "PressStart2P-Regular.ttf"
OUTPUT_FILE = "FONT_PKG.vhd"

FONT_HEIGHT = 64

FONT_SIZE = FONT_HEIGHT

PADDING_X = 8
PADDING_Y = 8


# Characters

UPPERCASE = string.ascii_uppercase
LOWERCASE = string.ascii_lowercase
DIGITS = string.digits

SYMBOLS = (
    " "
    "!"
    "?"
    "."
    ","
    ":"
    ";"
    "+"
    "-"
    "="
    "_"
    "/"
    "\\"
    "("
    ")"
    "["
    "]"
    "<"
    ">"
)

ALL_CHARACTERS = (
    UPPERCASE +
    LOWERCASE +
    DIGITS +
    SYMBOLS
)


OUTPUT_PATH = Path.cwd() / OUTPUT_FILE


print("Generating:",OUTPUT_PATH)


# Load font

try:

    font = ImageFont.truetype(
        FONT_FILE,
        FONT_SIZE
    )

except:

    print("Font not found:",FONT_FILE)
    exit()


print("Font loaded")
print("Characters:",len(ALL_CHARACTERS))
print("Render size:",FONT_SIZE)



# VHDL header

PACKAGE_HEADER = f"""
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

package FONT_PKG is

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


end package FONT_PKG;

"""


all_luts = []
all_widths = []


print("Header ready")

# Render character

def render_character(ch):

    bbox = font.getbbox(ch)

    w = bbox[2]-bbox[0]
    h = bbox[3]-bbox[1]

    img = Image.new(
        "L",
        (
            w+2*PADDING_X,
            h+2*PADDING_Y
        ),
        0
    )

    draw = ImageDraw.Draw(img)

    draw.text(
        (
            PADDING_X-bbox[0],
            PADDING_Y-bbox[1]
        ),
        ch,
        fill=255,
        font=font
    )

    return img



# Resize to FPGA height
def resize_character(img):

    w,h = img.size

    scale = FONT_HEIGHT/h

    new_w = max(
        1,
        int(w*scale)
    )

    return img.resize(
        (
            new_w,
            FONT_HEIGHT
        ),
        Image.LANCZOS
    )

# Convert grayscale to binary

def threshold_image(img):

    return img.point(
        lambda p:255 if p>128 else 0
    ).convert("1")



# Find horizontal spans

def find_spans(row):

    spans=[]

    inside=False
    start=0


    for x,p in enumerate(row):

        if p and not inside:

            inside=True
            start=x


        elif not p and inside:

            spans.append(
                (
                    start,
                    x-1
                )
            )

            inside=False


    if inside:

        spans.append(
            (
                start,
                len(row)-1
            )
        )


    return spans



# Convert bitmap to LUT + width

def bitmap_to_lut(img):

    lut=[]

    w,h = img.size

    pixels = img.load()


    min_x=w
    max_x=0


    # Find character width

    for y in range(h):

        for x in range(w):

            if pixels[x,y]:

                if x<min_x:
                    min_x=x

                if x>max_x:
                    max_x=x


    if max_x>=min_x:

        char_width=max_x-min_x+1

    else:

        char_width=FONT_HEIGHT//2



    # Generate rows

    for y in range(h):

        row=[]

        for x in range(w):

            row.append(
                1 if pixels[x,y] else 0
            )


        spans=find_spans(row)


        data=[]

        for s in spans[:4]:

            data.append(s[0] - min_x)
            data.append(s[1] - min_x)


        while len(data)<8:

            data.append(-1)



        lut.append(
            tuple(data)
        )


    return lut,char_width



# Complete character conversion

def generate_character(ch):

    img = render_character(ch)

    img = resize_character(img)

    img = threshold_image(img)

    lut,width = bitmap_to_lut(img)

    return lut,width

# Convert one row into VHDL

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



# Convert character LUT

def character_to_vhdl(lut):

    out=[]

    out.append("(")


    for i,row in enumerate(lut):

        line="    "+span_to_vhdl(row)

        if i != len(lut)-1:

            line += ","

        out.append(line)


    out.append(")")


    return "\n".join(out)



# Generate FONT memory

def generate_font_memory():

    out=[]


    for index,ch in enumerate(ALL_CHARACTERS):

        print(
            "Generating",
            repr(ch),
            index
        )


        lut,width = generate_character(ch)


        all_luts.append(lut)

        all_widths.append(width)


        out.append(
            "-- "+repr(ch)
        )


        out.append(
            character_to_vhdl(lut)
        )


        if index != len(ALL_CHARACTERS)-1:

            out[-1] += ","


    return "\n".join(out)



# Generate width table

def generate_width_memory():

    out=[]


    for i,w in enumerate(all_widths):

        line="    "+str(w)


        if i != len(all_widths)-1:

            line += ","


        out.append(line)



    return "\n".join(out)



# Create VHDL file

def generate_vhdl():

    print()
    print("Generating FONT_PKG.vhd")
    print()


    font_data = generate_font_memory()


    width_data = generate_width_memory()


    footer = PACKAGE_FOOTER.replace(
        "WIDTH_DATA",
        width_data
    )


    return (
        PACKAGE_HEADER
        +
        font_data
        +
        footer
    )

# Main execution

def main():

    print()
    print("-----------------------------")
    print("Starting font compilation")
    print("-----------------------------")
    print()


    vhdl = generate_vhdl()


    with open(
        OUTPUT_PATH,
        "w",
        encoding="utf-8"
    ) as file:

        file.write(vhdl)



    print()
    print("-----------------------------")
    print("FONT GENERATION COMPLETE")
    print("-----------------------------")
    print()

    print("File:")
    print(OUTPUT_PATH)

    print()

    print("Characters:")
    print(len(ALL_CHARACTERS))

    print()

    print("Height:")
    print(FONT_HEIGHT)

    print()

    print("Format:")
    print("4 spans per scanline")



if __name__=="__main__":

    main()