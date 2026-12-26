"""Découpe la planche de la gatling (Google Gemini) en pièces, depuis godot/ : python3 art/gatling.py

Retire le fond vert et le liseré jaune-orange, garde la lueur des patins, ôte la poignée en double de
l'arme et remplace le casque et le masque du tireur par la tête de profil du bandit (chapeau, foulard).
Les cadres sont en points de la planche, repris par view/cart.gd.
"""
import json

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

sheet = np.asarray(Image.open('art/sources/gatling-planche.png').convert('RGB')).astype(np.float32)
r, g, b = sheet[..., 0], sheet[..., 1], sheet[..., 2]
spill = g - np.maximum(r, b)
alpha = np.clip((60 - spill) / 40, 0, 1)
rgb = sheet.copy()
rgb[..., 1] = np.minimum(g, np.maximum(r, b) + 8)

# Liseré : tout ce qui est jaune-orange clair à moins de 6 points du vide.
near = ndimage.binary_dilation(alpha < .5, iterations=6)
rim = near & (r > 105) & (g > 75) & (r - b > 35) & (g > r * .55)
glow = np.zeros_like(rim)
for x0, y0, x1, y1 in ((45, 458, 162, 512), (255, 458, 372, 512)):   # patins
    glow[y0:y1, x0:x1] = True
alpha[rim & ~glow] = 0
alpha = np.minimum(alpha, ndimage.uniform_filter(alpha, 2) * 1.2).clip(0, 1)
art = Image.fromarray(np.dstack([rgb, alpha * 255]).astype(np.uint8), 'RGBA')


def keep(image, polygon, inside=True):
    mask = Image.new('L', image.size, 0 if inside else 255)
    ImageDraw.Draw(mask).polygon(polygon, fill=255 if inside else 0)
    out = np.array(image)
    out[..., 3] = (out[..., 3].astype(np.uint16) * np.asarray(mask) // 255).astype(np.uint8)
    return Image.fromarray(out, 'RGBA')


def save(image, name, box):
    part = np.array(image.crop(box))
    label, count = ndimage.label(part[..., 3] > 20)
    sizes = np.bincount(label.ravel())
    part[..., 3][(sizes[label] < 700) | (label == 0)] = 0      # éclats de découpe
    Image.fromarray(part, 'RGBA').save(f'assets/gatling/{name}.webp', lossless=True, exact=True)


save(art, 'chariot', (20, 280, 400, 515))
save(art, 'epave', (950, 270, 1325, 515))

# Arme : la poignée et son câble partent (le tireur tient les siennes) ; le support reste fixe.
gun = keep(art, [(380, 255), (445, 255), (445, 362), (449, 362), (449, 406), (380, 406)], False)
MOUNT = [(498, 362), (532, 362), (548, 380), (572, 374), (578, 418), (625, 405), (625, 505), (465, 505), (465, 420), (500, 405)]
save(keep(gun, MOUNT), 'support', (395, 260, 720, 505))
save(keep(gun, MOUNT, False), 'canon', (395, 260, 720, 505))

# Tireur : tête de profil du bandit, œil rendu orange (le turquoise est réservé à Vesper).
body = keep(art, [(756, 260), (856, 260), (856, 346), (850, 368), (812, 366), (798, 346), (790, 330), (756, 330)], False)
pieces = json.load(open('personnages/bandit/profil/pieces.json'))['pieces']
x, y, w, h = pieces['head']['region']
head = np.array(Image.open('personnages/bandit/profil/pieces.webp').convert('RGBA').crop((x, y, x + w, y + h)))
teal = (head[..., 1].astype(int) - head[..., 0] > 40) & (head[..., 2].astype(int) - head[..., 0] > 40)
light = head[..., 1][teal].astype(np.float32)
head[..., :3][teal] = np.stack([np.minimum(255, light * 1.15), light * .62, light * .18], 1).astype(np.uint8)
head = Image.fromarray(head, 'RGBA')
head = head.crop(head.getbbox())
wide = 118
head = head.resize((wide, round(head.height * wide / head.width)), Image.LANCZOS)
body.alpha_composite(head, (750, 368 - head.height))
body = keep(body, [(700, 250), (722, 250), (722, 420), (700, 420)], False)   # bout des canons voisins
save(body, 'tireur', (700, 255, 950, 490))
