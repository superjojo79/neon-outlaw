"""Vane en selle : la monture et la cavalière d'après leur planche (images générées, Gemini).

    python art/monture.py        (depuis godot/)

La jambe éloignée passe derrière la monture, la lueur des patins est retirée (Godot la refait),
le pistolet argenté est repris en cuivre. Écrit personnages/cavalier/cavalier.webp, _n.webp et cavalier.json.
"""
import json

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

from teinte import keyed
from tourne import relief

SHEET = 'art/sources/vane-monture-planche.png'
SPLIT = 755                      # à gauche la monture, à droite la cavalière
FAR_LEG = [(1084, 376), (1108, 377), (1165, 416), (1198, 458), (1188, 500), (1180, 540), (1176, 600), (1215, 640), (1210, 664),
           (1096, 652), (1096, 600), (1104, 500), (1128, 470), (1110, 452), (1078, 440), (1070, 420)]
PISTOL = [(996, 318), (1014, 300), (1040, 318), (1072, 332), (1120, 352), (1116, 366), (1062, 350), (1040, 358), (1012, 344)]
SCALE = .80                      # la cavalière par rapport à sa monture
SEAT, HIPS = (300, 276), (1032, 398)     # creux de la selle, bassin de la cavalière
COPPER = np.array([1.28, .86, .56])
MUZZLE = (1114, 359)             # bouche du pistolet, sur la planche


def poly(points, shape):
    im = Image.new('L', (shape[1], shape[0]))
    ImageDraw.Draw(im).polygon(points, fill=255)
    return np.asarray(im) > 0


def layer(rgb, alpha):
    return Image.fromarray((np.dstack([rgb, alpha]) * 255).round().astype(np.uint8), 'RGBA')


def main():
    rgb, alpha = keyed(SHEET)
    raw = np.asarray(Image.open(SHEET).convert('RGB')).astype(float) / 255
    rows, cols = np.mgrid[0:alpha.shape[0], 0:alpha.shape[1]]
    # Lueur jaune sous les patins : claire ou verdâtre, jamais dans l'acier.
    glow = (cols < SPLIT) & (rows > 500) & (((raw[..., 1] > raw[..., 2] + .14) & (raw[..., 1] >= raw[..., 0] - .04)))
    alpha = np.where(glow, 0, alpha)
    # Ne restent que les grands morceaux : les miettes de la lueur tombent.
    marks, n = ndimage.label(alpha > .5)
    sizes = ndimage.sum_labels(np.ones_like(alpha), marks, range(1, n + 1))
    keep = np.isin(marks, 1 + np.flatnonzero(sizes > 400))
    alpha = alpha * ndimage.maximum_filter(keep, 3)

    silver = poly(PISTOL, alpha.shape) & (rgb.max(-1) - rgb.min(-1) < .12)
    rgb = np.where(silver[..., None], np.clip(rgb * COPPER, 0, 1), rgb)

    far = poly(FAR_LEG, alpha.shape)
    mount = layer(rgb, np.where(cols < SPLIT, alpha, 0))
    body = layer(rgb, np.where((cols >= SPLIT) & ~far, alpha, 0))
    leg = layer(rgb * .82, np.where(far, alpha, 0))

    def place(image):
        small = image.resize((round(image.width * SCALE), round(image.height * SCALE)), Image.LANCZOS)
        at = (round(SEAT[0] - HIPS[0] * SCALE), round(SEAT[1] - HIPS[1] * SCALE))
        out = Image.new('RGBA', mount.size)
        out.paste(small, at, small)
        return out, at

    canvas = Image.new('RGBA', (mount.width, mount.height + 200))
    top = 140
    for part in (place(leg)[0], mount, place(body)[0]):
        canvas.alpha_composite(part, (0, top))
    box = canvas.getbbox()
    cut = canvas.crop(box)
    at = place(body)[1]
    muzzle = (at[0] + MUZZLE[0] * SCALE - box[0], at[1] + MUZZLE[1] * SCALE + top - box[1])

    a = np.asarray(cut).astype(np.float32) / 255
    cut.save('personnages/cavalier/cavalier.webp', lossless=True, exact=True)
    Image.fromarray(relief(a[..., :3], a[..., 3]).clip(0, 255).astype(np.uint8)).save('personnages/cavalier/cavalier_n.webp', lossless=True)
    # Le dessous des patins est le bas de la monture, pas des bottes.
    solid = np.asarray(mount)[..., 3] > 128
    skids = int(np.flatnonzero(solid.any(1)).max()) + top - box[1]
    with open('personnages/cavalier/cavalier.json', 'w', encoding='utf8') as out:
        json.dump({'size': cut.size, 'skids': skids, 'muzzle': [round(v, 1) for v in muzzle]}, out)
    print(cut.size, skids, muzzle)


main()
