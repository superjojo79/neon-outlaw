"""Prépare la planche de la Veuve (Gamma, 16:9) pour tourne.py : mise à 1376×768, fusil couché (bouche à
droite, lunette dessus) et manteau de dos (le manteau ouvert, doublure comblée) ajoutés sous la planche.

    python art/veuve_planche.py      (depuis godot/)
"""
import numpy as np
from PIL import Image

GREEN = (0, 255, 0)
sheet = Image.open('art/sources/veuve-planche-gamma.jpg').convert('RGB').resize((1376, 768), Image.LANCZOS)
out = Image.new('RGB', (1376, 1200), GREEN)
out.paste(sheet, (0, 0))
rifle = sheet.crop((1218, 100, 1320, 700)).transpose(Image.TRANSPOSE)
rifle = rifle.transpose(Image.FLIP_LEFT_RIGHT).transpose(Image.ROTATE_180).transpose(Image.FLIP_LEFT_RIGHT)
out.paste(GREEN, (1218, 100, 1320, 700))
out.paste(rifle, (20, 1070))
coat = np.asarray(sheet.crop((880, 400, 1070, 720))).astype(float)
light = coat.max(-1)
green = coat[..., 1] - np.maximum(coat[..., 0], coat[..., 2]) > 60
lining = (~green) & (light < 34)
rows, cols = np.mgrid[0:320, 0:190]
lining &= (np.abs(cols - 100) < 26 + (rows - 30) * .16) & (rows > 24)
cloth = np.median(coat[(~green) & (light > 38) & (light < 75)], axis=0)
coat[lining] = (coat[lining] - np.median(coat[lining], axis=0)) * 1.8 + cloth
out.paste(Image.fromarray(coat[:, ::-1].clip(0, 255).astype(np.uint8)), (900, 800))
out.save('art/sources/veuve-planche.png')
