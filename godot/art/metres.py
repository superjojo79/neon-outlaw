"""Mesure les silhouettes en mètres, d'après l'écartement des rails dans l'image.

    python metres.py dossier planche.png

Lit les images de tests/echelle.gd. Rien ne vient du code du jeu : les rails
sont repérés dans l'image vide et la hauteur par différence avec elle.
"""
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

folder, target = sys.argv[1:3]
load = lambda n: np.asarray(Image.open(f'{folder}/{n}.png').convert('RGB')).astype(np.float32)
NAMES = {'hero': ('Vesper', 1.8), 'bandit': ('Bandit', 1.8), 'robot': ('Robot', 2.2), 'cover': ('Caisse', 1.2)}
sheet, labels = None, []
for line in (340, 450, 640):
    empty = load(f'{line}-vide')
    k = empty.shape[1] / 400
    if sheet is None:
        sheet = empty.copy()
    # Écartement : les deux crêtes bleu-vert autour de l'axe, sur neuf lignes.
    gauges = []
    for row in range(int((line - 4) * k), int((line + 4) * k)):
        shine = (empty[row, :, 1] + empty[row, :, 2]) / 2 - empty[row, :, 0]
        middle, reach = 205 * k, .1227 * (row / k - 262) * k
        span = lambda a, b: int(a) + int(shine[int(a):int(b) + 1].argmax())
        gauges.append(span(middle + reach * .6, middle + reach * 1.4) - span(middle - reach * 1.4, middle - reach * .6))
    metre = float(np.median(gauges)) / 1.435
    for kind, (name, real) in NAMES.items():
        shot = load(f'{line}-{kind}')
        mask = np.abs(shot - empty).max(2) > 14
        rows, cols = np.where(mask.sum(1) > 1)[0], np.where(mask.sum(0) > 1)[0]
        tall = (rows[-1] - rows[0] + 1) / metre
        wanted = real * (1 + .4 * max(0, (462 - line) / 134))
        print(f'{line} {name:7} {tall:.2f} m, voulu {wanted:.2f} m, écart {100 * (tall / wanted - 1):+.0f} %, {rows[-1] - rows[0] + 1} px sur {empty.shape[1]}')
        sheet[mask] = shot[mask]
        labels.append(((cols[0] + cols[-1]) / 2, rows[-1] + 4, f'{tall:.2f}'))
picture = Image.fromarray(sheet.astype(np.uint8))
draw = ImageDraw.Draw(picture)
for x, y, text in labels:
    draw.text((x, y), text, fill='white', anchor='mt', font=ImageFont.truetype('arial.ttf', 15 if y < 700 else 22), stroke_width=2, stroke_fill='black')
picture.save(target)
