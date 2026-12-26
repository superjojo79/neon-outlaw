"""Essaie des couleurs de chapeau et de cape sur le bandit, à la taille du jeu.

    python art/bandit_couleurs.py <décor sombre.png> <décor clair.png> docs/bandit-couleurs.png

Seuls le chapeau, la cape et l'écharpe changent ; l'ombre et le trait restent ceux du dessin.
"""
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage

from teinte import BLACK, GREY, MUSTARD, SLATE, dye, keyed

CHOICES = [('Actuel', None, None), ('Cape ardoise, chapeau noir', SLATE, BLACK), ('Cape moutarde, chapeau gris', MUSTARD, GREY)]


def dyed(piece, cape, hat, brim):
    return np.dstack([dye(piece[..., :3], piece[..., 3], brim, cape, hat), piece[..., 3]])


def image(piece):
    return Image.fromarray((np.clip(piece, 0, 1) * 255).astype(np.uint8), 'RGBA')


def figures(cape, hat):
    sheet = np.dstack(keyed('art/sources/bandit-planche.png'))
    names, _ = ndimage.label(ndimage.binary_dilation(sheet[..., 3] > .4, iterations=2))
    parts = []
    for x, y in ((190, 260), (520, 350), (800, 260), (1250, 230)):
        one = sheet.copy()
        one[..., 3] *= names == names[y, x]
        parts.append(one)
    back, veil, side, wing = [image(dyed(p, cape, hat, 162)) for p in parts[:1]] + [image(dyed(parts[1], cape, hat, 0))] \
        + [image(dyed(parts[2], cape, hat, 142)), image(dyed(parts[3], cape, hat, 0))]
    behind = Image.new('RGBA', back.size)
    behind.alpha_composite(back)
    behind.paste(veil, (-333, -12), veil)
    top = back.crop((0, 0, back.width, 172))
    behind.alpha_composite(top)
    walk = Image.new('RGBA', back.size)
    walk.paste(wing, (-452, -8), wing)
    walk.alpha_composite(side)
    old = Image.open('assets/syndicate.webp').convert('RGBA')
    cell = old.width // 4
    front = np.asarray(old.crop((0, 0, cell, cell))).astype(float) / 255
    front = image(dyed(front, cape, hat, .135 * cell))
    return [f.crop(f.getbbox()) for f in (front, behind, walk)]


def main(dark, bright, out):
    scenes = [Image.open(p).convert('RGB').crop((0, 660, 720, 1090)) for p in (dark, bright)]
    font = ImageFont.truetype('arial.ttf', 26)
    whole = Image.new('RGB', (720 * 3 + 20, 40 + 430 * 2 + 10), (14, 16, 24))
    pen = ImageDraw.Draw(whole)
    for i, (title, cape, hat) in enumerate(CHOICES):
        pen.text((730 * i + 14, 5), title, (235, 230, 215), font)
        group = figures(cape, hat)
        for j, scene in enumerate(scenes):
            shot = scene.copy()
            # Près : même recul que Vesper. Loin : au fond du terrain.
            for (x, foot, tall), f in zip([(400, 370, 168), (520, 370, 168), (640, 370, 168), (330, 85, 84), (400, 85, 84), (480, 85, 84)], group * 2):
                size = (round(f.width * tall / f.height), tall)
                small = f.resize(size, Image.LANCZOS)
                shot.paste(small, (x - size[0] // 2, foot - tall), small)
            whole.paste(shot, (730 * i, 40 + 440 * j))
    whole.save(out)


main(*sys.argv[1:])
