"""Portraits des marchands et leur comptoir, écrits dans assets/marchands/.

    python3 art/marchands.py odile-detouree.png jonas-marchand-gemini.png rivet-detoure.png
    python3 art/marchands.py saloon

Odile et Rivet arrivent détourés. Jonas est sur fond vert : on retire le vert, le trait de
table et le liseré jaune, sans passer le trait d'encre.
"""
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parents[1] / "assets" / "marchands"
TABLE = range(962, 984)     # rangées du trait de table de l'image de Jonas
SALOON = Path(__file__).parent / "sources" / "saloon-odile-planche.png"
BAND = (380, 1102)          # rangées gardées : étagères et établi, au format de l'étal


def keyed(path):
    from scipy import ndimage   # le saloon s'en passe

    rgb = np.asarray(Image.open(path).convert("RGB")).astype(np.int16)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    solid = g - np.maximum(r, b) < 18
    # Trait de table et ombre verdâtre dessous : seulement de part et d'autre des
    # mains, pour ne pas trouer le métal du revolver.
    sides = np.ones(r.shape[1], bool)
    sides[195:550] = False
    shade = (g > r + 2) & (g > b)
    solid[960:1010] &= ~(shade[960:1010] & sides)
    before = solid.copy()
    for y in TABLE:
        solid[y] &= (before[TABLE.start - 8] & before[TABLE.stop + 8]) | ~sides
    # Liseré jaune : on pèle depuis le bord tant que ce n'est pas de l'encre.
    ink = (r * 3 + g * 6 + b) // 10 < 75
    halo = ~ink & (r > b + 30) & (g > b + 15)
    for _ in range(9):
        edge = solid & ~ndimage.binary_erosion(solid)
        solid &= ~(edge & halo)
    # Miettes détachées.
    labels, count = ndimage.label(solid)
    sizes = ndimage.sum_labels(solid, labels, range(1, count + 1))
    solid = np.isin(labels, 1 + np.flatnonzero(sizes > 400))
    # Petits trous ouverts par le vert dans les reflets turquoise.
    holes, n = ndimage.label(ndimage.binary_fill_holes(solid) & ~solid)
    small = ndimage.sum_labels(holes > 0, holes, range(1, n + 1))
    solid |= np.isin(holes, 1 + np.flatnonzero(small < 400))
    solid = ndimage.binary_erosion(solid)
    near = solid & ~ndimage.binary_erosion(solid, iterations=4)
    g[near] = np.minimum(g[near], np.maximum(r[near], b[near]))
    alpha = Image.fromarray((solid * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(.6))
    image = Image.fromarray(np.dstack([r, g, b]).astype(np.uint8))
    image.putalpha(alpha)
    return image


def counter(width=1200, height=450, top=192):
    """Comptoir peint : plateau de planches vu d'en haut, puis la façade."""
    rnd = random.Random(7)
    image = Image.new("RGBA", (width, height))
    draw = ImageDraw.Draw(image)
    ink = (27, 16, 18, 255)

    def grain(box, base, count):
        x0, y0, x1, y1 = box
        draw.rectangle(box, fill=base)
        for _ in range(count):
            x, y = rnd.uniform(x0, x1), rnd.uniform(y0 + 2, y1 - 2)
            length = rnd.uniform(20, 130)
            tone = rnd.choice([-28, -18, -10, 12, 20])
            colour = tuple(max(0, min(255, c + tone)) for c in base[:3]) + (255,)
            draw.line([(x, y), (min(x1, x + length), y + rnd.uniform(-2, 2))], fill=colour, width=rnd.choice([1, 2, 3]))

    y = 0
    for depth, tone in ((52, (86, 49, 36)), (62, (104, 60, 41)), (top - 114, (122, 71, 46))):
        grain((0, y, width, y + depth), tone + (255,), 90)
        draw.line([(0, y), (width, y)], fill=ink, width=4)
        y += depth
    grain((0, top, width, top + 34), (146, 87, 52, 255), 80)      # chant du plateau
    draw.line([(0, top), (width, top)], fill=(214, 148, 88, 255), width=5)
    draw.line([(0, top + 34), (width, top + 34)], fill=ink, width=6)
    x = 0
    while x < width:
        board = rnd.randint(120, 170)
        grain((x, top + 37, x + board, height), (64 + rnd.randint(-6, 8), 35, 32, 255), 45)
        draw.line([(x, top + 37), (x, height)], fill=ink, width=5)
        x += board
    # Néon sous le chant : la touche cyberpunk du décor.
    glow = Image.new("RGBA", image.size)
    ImageDraw.Draw(glow).line([(0, top + 46), (width, top + 46)], fill=(70, 249, 210, 210), width=14)
    image.alpha_composite(glow.filter(ImageFilter.GaussianBlur(9)))
    draw.line([(0, top + 46), (width, top + 46)], fill=(190, 255, 236, 255), width=4)
    return image


def saloon():
    """Fond de l'étal d'Odile : recadré, adouci, et assombri là où elle se tient."""
    image = Image.open(SALOON).convert("RGB")
    image = image.crop((0, BAND[0], image.width, BAND[1])).filter(ImageFilter.GaussianBlur(1.1))
    h, w = image.height, image.width
    y, x = np.mgrid[0:h, 0:w]
    behind = np.clip(1.3 - np.hypot((x - w / 2) / (w * .36), (y - h * .36) / (h * .46)), 0, 1)
    shade = .94 - .34 * behind
    pixels = np.asarray(image) * shade[..., None]
    OUT.mkdir(parents=True, exist_ok=True)
    Image.fromarray(pixels.astype(np.uint8)).save(OUT / "saloon-odile.webp", quality=92, method=6)


def main(odile, jonas, rivet):
    OUT.mkdir(parents=True, exist_ok=True)
    for name, image in (("odile", Image.open(odile).convert("RGBA")), ("jonas", keyed(jonas)),
                        ("rivet", Image.open(rivet).convert("RGBA"))):
        box = image.getchannel("A").point(lambda a: 255 if a > 24 else 0).getbbox()
        image = image.crop(box)
        image.save(OUT / f"{name}.webp", quality=92, method=6)
        line = TABLE.start - box[1]
        print(name, image.size, "trait de table à", round(line / image.height, 3) if name == "jonas" else "-")
    counter().save(OUT / "comptoir.webp", quality=90, method=6)


if __name__ == "__main__":
    if sys.argv[1:] == ["saloon"]:
        saloon()
    else:
        main(*sys.argv[1:4])
