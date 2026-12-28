"""Providence, ville morte : façades du saloon aux fenêtres éteintes et ciel blafard.

    python3 kit-gare/mort.py
"""
from pathlib import Path

import numpy as np
from PIL import Image

ICI = Path(__file__).resolve().parent
SALOON = ICI.parent / 'kit-saloon'


def teinte(a, gris, couleur):
    """Mélange chaque pixel à sa propre clarté, teintée : `gris` de 0 à 1."""
    clair = a[..., :3] @ np.array([.3, .6, .1])
    return a[..., :3] * (1 - gris) + clair[..., None] * np.array(couleur) * gris


for nom in ('magasin', 'galerie', 'eglise', 'pignon_saloon'):
    a = np.asarray(Image.open(SALOON / f'{nom}.png').convert('RGBA')).astype(np.float32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    allume = (r > 140) & (g > 80) & (r > b + 50) & (g > b + 10)    # vitres et lampes
    rgb = teinte(a, .45, (.95, .95, 1.1)) * .9
    rgb[allume] = teinte(a, .9, (.5, .55, .7))[allume] * .28
    a[..., :3] = rgb.clip(0, 255)
    Image.fromarray(a.astype(np.uint8), 'RGBA').save(ICI / f'{nom.split("_")[0]}_mort.png')

a = np.asarray(Image.open(ICI / 'ciel-aube-orange.png').convert('RGBA')).astype(np.float32)
a[..., :3] = (teinte(a, .7, (1.06, 1.0, .98)) * .92 + 14).clip(0, 255)
Image.fromarray(a.astype(np.uint8), 'RGBA').save(ICI / 'ciel-aube-morte.png')
