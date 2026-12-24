"""Outils communs aux découpes de personnages (vesper.py, bandit.py).

Une pièce est un triplet : couleur, opacité, relief. Les contours sont en 1252
unités par case.
"""
import json
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

U = 1252          # unités par case
S = 2             # pixels de travail par pixel de la planche
N = 313 * S


def mask(points, soft=1.0):
    im = Image.new('L', (N, N))
    for shape in points if points and isinstance(points[0], list) else [points] if points else []:
        ImageDraw.Draw(im).polygon([(x * N / U, y * N / U) for x, y in shape], fill=255)
    return np.asarray(im.filter(ImageFilter.GaussianBlur(soft)) if soft else im).astype(np.float32) / 255


def spread(image, known):
    """Prolonge l'image hors de `known` par la couleur connue la plus proche."""
    near = ndimage.distance_transform_edt(~known, return_distances=False, return_indices=True)
    full = image[near[0], near[1]]
    smooth = np.stack([ndimage.gaussian_filter(full[..., i], 2.5) for i in range(3)], -1)
    return np.where(known[..., None], image, smooth)


def load(path, mode, cell):
    sheet = Image.open(path).convert(mode)
    x, y = int(cell % 4 * 313.5), int(cell // 4 * 313.5)
    return np.asarray(sheet.crop((x, y, x + 313, y + 313)).resize((N, N), Image.LANCZOS)).astype(np.float32)


def figure(cell, trim=None):
    """Dessin, relief et opacité d'une case, puis les mêmes avec un liseré de couleur `trim`."""
    ink, relief = load(sys.argv[1], 'RGBA', cell), load(sys.argv[2], 'RGB', cell)
    alpha = np.clip(ink[..., 3] / 255, 0, 1)
    rgb = ink[..., :3]
    if trim is None:
        return rgb, relief, alpha, alpha, rgb
    # Liseré discret, posé une fois autour de la silhouette entière.
    r = .006 * N
    edge = np.maximum.reduce([ndimage.shift(alpha, s, order=1) for s in ((0, r), (0, -r), (r / 2, 0), (-r, 0))]) * .45
    whole = alpha + edge * (1 - alpha)
    colour = np.where(whole[..., None] > .003, (rgb * alpha[..., None] + trim / 1.5 * (edge * (1 - alpha))[..., None]) / np.maximum(whole, .003)[..., None], rgb)
    return rgb, relief, alpha, whole, colour


def cut(cell_art, shape, under, clip=None):
    """Pièce : contour visible, puis zones complétées par la couleur la plus proche."""
    rgb, relief, alpha, whole, colour = cell_art
    own, fill = shape if isinstance(shape, np.ndarray) else mask(shape), mask(under)
    if clip is not None:
        fill = np.maximum(fill, own * clip * (alpha > .5))
        own = own * (1 - clip)
    known = (own > .9) & (alpha > .97)
    seen = ((own > .02) & ((alpha > .5) | (fill < .5)))[..., None]
    return np.where(seen, colour, spread(rgb, known)), np.maximum(own * whole, fill), np.where(seen & (alpha[..., None] > .5), relief, spread(relief, known))


def tidy(piece, least=.04):
    """Retire les miettes : îlots plus petits que `least` de la pièce."""
    paint, full, light = piece
    marks, count = ndimage.label(ndimage.binary_opening(full > .1, iterations=2))
    sizes = ndimage.sum(np.ones_like(marks), marks, range(1, count + 1))
    keep = np.isin(marks, 1 + np.flatnonzero(sizes > least * sizes.sum()))
    return paint, full * ndimage.binary_dilation(keep, iterations=4), light


def pack(done, order, shift, out, wide):
    """Écrit pieces.webp, pieces_n.webp et pieces.json, avec une marge de 4 pixels."""
    boxes = {}
    for name in order:
        ys, xs = np.where(done[name][1] > .01)
        boxes[name] = [max(0, xs.min() - 4), max(0, ys.min() - 4), min(N, xs.max() + 5), min(N, ys.max() + 5)]
    x, y, tall, place = 0, 0, 0, {}
    for name in sorted(order, key=lambda n: boxes[n][1] - boxes[n][3]):
        w, h = boxes[name][2] - boxes[name][0], boxes[name][3] - boxes[name][1]
        if x + w > wide:
            x, y, tall = 0, y + tall, 0
        place[name] = (x, y)
        x, tall = x + w, max(tall, h)
    sheet, normal = np.zeros((y + tall, wide, 4), np.float32), np.zeros((y + tall, wide, 3), np.float32)
    normal[:] = (128, 128, 255)
    data = {}
    for name in order:
        x0, y0, x1, y1 = boxes[name]
        px, py = place[name]
        c, a, n = done[name]
        sheet[py:py + y1 - y0, px:px + x1 - x0] = np.dstack([c, a * 255])[y0:y1, x0:x1]
        normal[py:py + y1 - y0, px:px + x1 - x0] = n[y0:y1, x0:x1]
        data[name] = {'region': [int(v) for v in (px, py, x1 - x0, y1 - y0)], 'corner': [round(x0 * U / N + shift[name][0], 1), round(y0 * U / N + shift[name][1], 1)]}
    Image.fromarray(sheet.clip(0, 255).astype('uint8')).save(out / 'pieces.webp', lossless=True, exact=True)
    Image.fromarray(normal.clip(0, 255).astype('uint8')).save(out / 'pieces_n.webp', lossless=True)
    (out / 'pieces.json').write_text(json.dumps({'unites': U / N, 'pieces': data}, indent=1), 'utf8')
    print(sheet.shape)

