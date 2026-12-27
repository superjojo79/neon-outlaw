"""Retouche les trois images de bande dessinée de l'arc 1 et les agrandit deux fois.

Usage : python3 art/arc1_bd.py DOSSIER_DES_ORIGINAUX   (depuis godot/)
Les originaux (Google Gemini, 756×1344) restent hors du dépôt. Les coordonnées
ci-dessous sont les leurs.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SOURCES = Path(sys.argv[1])
OUT = Path(__file__).resolve().parent.parent / 'assets' / 'arc1'


def load(name):
    return np.asarray(Image.open(SOURCES / name).convert('RGB'), np.float32)


def mask(shape, polygons, soft=1.5):
    """Masque lissé (0 à 1) d'une liste de polygones."""
    image = Image.new('L', (shape[1], shape[0]), 0)
    draw = ImageDraw.Draw(image)
    for points in polygons:
        draw.polygon([tuple(p) for p in points], fill=255)
    return np.asarray(image.filter(ImageFilter.GaussianBlur(soft)), np.float32)[..., None] / 255.0


def blur(a, radius):
    image = Image.fromarray(a.clip(0, 255).astype(np.uint8))
    return np.asarray(image.filter(ImageFilter.GaussianBlur(radius)), np.float32)


def light(a):
    return (a @ np.array([.3, .59, .11], np.float32))[..., None]


def save(a, name):
    image = Image.fromarray(a.clip(0, 255).astype(np.uint8))
    image = image.resize((image.width * 2, image.height * 2), Image.LANCZOS)
    image = image.filter(ImageFilter.UnsharpMask(1.4, 45, 2))
    image.save(OUT / name, quality=88, method=6)


def scorch(a, box, seed):
    """Bord brûlé de l'étoile : un liseré noir et irrégulier sur son métal."""
    x0, y0, x1, y1 = box
    part = a[y0:y1, x0:x1]
    r, g, b = part[..., 0], part[..., 1], part[..., 2]
    gold = (r > 120) & (g > 95) & (g - b > 28) & (r - g < 48)
    # Seulement le métal d'un seul tenant autour du centre : pas les reflets voisins.
    seen = np.zeros_like(gold)
    todo = [(gold.shape[0] // 2, gold.shape[1] // 2)]
    while todo:
        y, x = todo.pop()
        if 0 <= y < gold.shape[0] and 0 <= x < gold.shape[1] and not seen[y, x] and gold[y, x]:
            seen[y, x] = True
            todo += [(y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)]
    shape = Image.fromarray((seen * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.MinFilter(3))
    inner = shape.filter(ImageFilter.MinFilter(7)).filter(ImageFilter.GaussianBlur(1.6))
    ring = np.asarray(shape, np.float32) / 255 * (1 - np.asarray(inner, np.float32) / 255)
    noise = np.random.default_rng(seed).random((part.shape[0] // 4 + 1, part.shape[1] // 4 + 1))
    noise = np.asarray(Image.fromarray((noise * 255).astype(np.uint8)).resize((part.shape[1], part.shape[0]), Image.BICUBIC), np.float32) / 255
    burn = (ring * (.3 + .9 * noise)).clip(0, .72)[..., None]
    a[y0:y1, x0:x1] = part * (1 - burn) + np.array([34, 20, 14], np.float32) * burn


def retour():
    a = load('le-retour-gemini.png')
    # Faisceau peint : on retire sa lumière du ciel, le jeu en dessine un qui balaie.
    cone = [(486, 235), (505, 235), (625, 470), (470, 560), (315, 500)]
    inside = mask(a.shape, [cone], 9)
    soft = blur(a, 7)
    target = a.copy()
    for y in range(225, 575):
        left = np.median(a[y, 262:300], axis=0)
        right = np.median(a[y, 575:625] if y < 400 else a[y, 640:665] if y < 430 else left[None], axis=0)
        span = np.clip((np.arange(a.shape[1]) - 300) / 320.0, 0, 1)[:, None]
        target[y] = left * (1 - span) + right * span
    excess = np.maximum(0, soft - blur(target, 6))
    fall = np.clip((540 - np.arange(a.shape[0])) / 130.0, 0, 1)[:, None, None]
    a = a - excess * inside * fall * .82
    # Enseignes : ni texte lisible ni à peu près, et moins claires que le reste.
    signs = [[(96, 431), (182, 472), (182, 506), (94, 479)], [(608, 471), (670, 440), (672, 477), (609, 509)],
             [(667, 290), (695, 265), (695, 283), (667, 307)], [(375, 550), (404, 550), (404, 559), (375, 559)]]
    where = mask(a.shape, signs, 1.2)
    # Planches vides et usées plutôt qu'une plaque floue.
    wear = np.random.default_rng(1).normal(0, 1, (a.shape[0], a.shape[1] // 14 + 1))
    wear = np.asarray(Image.fromarray((128 + wear * 38).clip(0, 255).astype(np.uint8)).resize((a.shape[1], a.shape[0]), Image.BILINEAR), np.float32)
    a = a * (1 - where) + blur(a, 5) * .55 * (wear / 128)[..., None] * where
    save(a, 'retour.webp')


def etoile():
    a = load('l-etoile-volee-gemini.png')
    scorch(a, (334, 618, 398, 690), 3)
    save(a, 'etoile.webp')


def chute():
    a = load('la-chute-gemini.png')

    def at(points):      # relevé sur un agrandissement ×4 du coin (400, 500)
        return [(400 + x / 4, 500 + y / 4) for x, y in points]

    coat = mask(a.shape, [
        at([(668, 300), (780, 345), (940, 432), (978, 650), (942, 780), (903, 900), (968, 1090), (948, 1140),
            (1078, 1470), (1325, 1702), (1090, 1708), (958, 1540), (848, 1335), (743, 1120), (718, 955),
            (610, 952), (592, 903), (655, 885), (655, 790), (628, 772), (652, 720), (640, 600), (690, 500),
            (684, 478), (780, 478), (690, 420), (662, 330)]),
        at([(345, 478), (425, 415), (472, 442), (452, 515), (432, 520), (468, 640), (432, 720), (383, 722),
            (392, 800), (425, 832), (446, 900), (440, 1105), (400, 1185), (330, 1290), (262, 1340),
            (300, 1230), (345, 1100), (372, 990), (385, 900), (362, 760), (345, 560)]),
        at([(0, 1592), (108, 1535), (152, 1442), (248, 1322), (300, 1300), (230, 1420), (170, 1600),
            (118, 1645), (0, 1632)])], .8)
    r, g, b = a[..., 0:1], a[..., 1:2], a[..., 2:3]
    brown = np.clip((r - b - 6) / 10, 0, 1) * np.clip((215 - r) / 20, 0, 1)
    piping = np.clip((r - g - 42) / 14, 0, 1) * np.clip((r - 105) / 25, 0, 1)
    black = light(a) * np.array([.34, .33, .37], np.float32) + 2
    where = coat * brown * (1 - .65 * piping)
    a = a * (1 - where) + black * where
    # Lueur du bras mécanique éteinte.
    arm = mask(a.shape, [[(428, 610), (505, 605), (500, 760), (470, 865), (428, 865)]], 1.0)
    r, g, b = a[..., 0:1], a[..., 1:2], a[..., 2:3]
    teal = np.clip((np.minimum(g, b) - r - 8) / 14, 0, 1) * arm
    a = a * (1 - teal) + light(a) * np.array([.36, .38, .42], np.float32) * teal
    # Lucarne de la cellule : de la nuit à l'aube.
    pane = mask(a.shape, [[(0, 425), (48, 425), (48, 505), (0, 505)]], .5)
    r, g, b = a[..., 0:1], a[..., 1:2], a[..., 2:3]
    sky = np.clip((b - r - 14) / 14, 0, 1) * pane
    height = np.clip((np.arange(a.shape[0]) - 437) / 58.0, 0, 1)[:, None, None]
    dawn = np.array([184, 150, 170], np.float32) * (1 - height) + np.array([255, 186, 120], np.float32) * height
    dawn = dawn * np.clip(.45 + light(a) / 150, 0, 1.15)
    a = a * (1 - sky) + dawn * sky
    scorch(a, (488, 672, 540, 712), 5)
    save(a, 'chute.webp')


OUT.mkdir(parents=True, exist_ok=True)
retour()
etoile()
chute()
