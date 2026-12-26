"""Essaie des couleurs de chapeau et de cape sur le bandit, à la taille du jeu.

    python art/bandit_couleurs.py <décor sombre.png> <décor clair.png> docs/bandit-couleurs.png

Seuls le chapeau, la cape et l'écharpe changent ; l'ombre et le trait restent ceux du dessin.
"""
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage

# Teinte, saturation et clarté voulues : cape, chapeau.
SLATE, MUSTARD = ((92, 112, 134), 1.25), ((206, 152, 40), 1.35)
BLACK, GREY = ((52, 54, 62), .85), ((150, 152, 158), 1.35)
CHOICES = [('Actuel', None, None), ('Cape ardoise, chapeau noir', SLATE, BLACK), ('Cape moutarde, chapeau gris', MUSTARD, GREY)]


def hsv(rgb):
    top, low = rgb.max(-1), rgb.min(-1)
    gap = np.maximum(top - low, 1e-6)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    hue = np.where(top == r, (g - b) / gap % 6, np.where(top == g, (b - r) / gap + 2, (r - g) / gap + 4)) * 60
    return (hue + 180) % 360 - 180, gap / np.maximum(top, 1e-6), top


def keyed(image):
    """Fond vert rendu transparent, reflet vert du bord retiré."""
    a = np.asarray(image.convert('RGB')).astype(float) / 255
    green = a[..., 1] - np.maximum(a[..., 0], a[..., 2])
    alpha = np.clip(1 - (green - .08) / .3, 0, 1)
    a[..., 1] = np.minimum(a[..., 1], np.maximum(a[..., 0], a[..., 2]) + .02)
    return np.dstack([a, alpha])


def dyed(piece, cape, hat, brim):
    """`brim` : bas du chapeau, en pixels ; au-dessus, tout ce qui n'est pas liseré est du chapeau."""
    if cape is None:
        return piece
    out = piece.copy()
    hue, sat, light = hsv(piece[..., :3])
    rows = np.arange(piece.shape[0])[:, None]
    red = np.clip((sat - .35) / .12, 0, 1) * np.clip((13 - np.abs(hue - 1)) / 5, 0, 1)
    felt = np.clip((40 - np.abs(hue - 14)) / 8, 0, 1) * (rows < brim) * (light < .56) * (1 - red * (rows > brim * .8))
    for weight, (tone, gain) in ((red, cape), (felt, hat)):
        weight = ndimage.gaussian_filter(weight * (piece[..., 3] > .3), .7)[..., None]
        grey = (piece[..., :3] @ [.45, .4, .15])[..., None]
        out[..., :3] = out[..., :3] * (1 - weight) + np.clip(grey * gain * 2.1 * np.array(tone) / 255, 0, 1) * weight
    return out


def image(piece):
    return Image.fromarray((np.clip(piece, 0, 1) * 255).astype(np.uint8), 'RGBA')


def figures(cape, hat):
    sheet = keyed(Image.open('art/sources/bandit-planche.png'))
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
