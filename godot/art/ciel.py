"""Prolonge le ciel peint vers le haut pour les écrans allongés.

    python ciel.py image.webp sortie.webp [lune_x lune_y rayon]

L'image couvre la scène 400 x 700. La sortie couvre les lignes -205 à 700. Le
ciel ajouté est un miroir assombri, dont la lune est recouverte par un morceau
de ciel voisin. Coordonnées de la lune en unités de scène.
"""
import sys

import numpy as np
from PIL import Image, ImageFilter

source, target = sys.argv[1:3]
mx, my, mr = map(float, sys.argv[3:6]) if len(sys.argv) > 5 else (270, 49, 48)
image = Image.open(source).convert('RGB')
k = image.width / 400
rows = round(205 * k)
sky = np.asarray(image.crop((0, 0, image.width, rows))).astype(np.float32)
yy, xx = np.mgrid[0:rows, 0:image.width]
shift = round(105 * k)
mask = np.clip((mr * k * 1.25 - np.hypot(xx - mx * k, yy - my * k)) / (mr * k * .35), 0, 1)
mask = np.asarray(Image.fromarray((mask * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(3 * k)), np.float32)[..., None] / 255
sky = sky * (1 - mask) + np.roll(sky, shift, axis=1) * mask
sky = sky[::-1]
shade = np.linspace(.42, 1, rows)[:, None, None]
sky *= shade
out = Image.new('RGB', (image.width, image.height + rows))
out.paste(Image.fromarray(np.clip(sky, 0, 255).astype(np.uint8)), (0, 0))
out.paste(image, (0, rows))
out.save(target, quality=90)
print(out.size)
