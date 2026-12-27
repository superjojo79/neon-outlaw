"""Retouche les trois images de bande dessinée de l'arc 2 et les agrandit deux fois.

    python art/arc2_bd.py        (depuis godot/)

Originaux (Google Gemini, 756×1344) dans art/sources/. Le turquoise, réservé à Vesper, passe au jaune
électrique (batteries du convoi, voyants du drone) ; le bas de Providence est assombri derrière le texte.
"""
import numpy as np
from PIL import Image, ImageFilter

from teinte import hsv

SCENES = {'wagons': 'wagons-scene.png', 'providence': 'providence-scene.png', 'vane': 'vane-chute-scene.png'}
TEAL = {'wagons': (100, 80, 430, 300), 'providence': (440, 480, 730, 590)}      # zones à reteinter


def yellow(a, box):
    x0, y0, x1, y1 = box
    part = a[y0:y1, x0:x1]
    hue, sat, light = hsv(part)
    weight = np.clip((sat - .2) / .15, 0, 1) * np.clip((55 - np.abs(np.abs(hue) - 180)) / 10, 0, 1) * np.clip((light - .3) / .15, 0, 1)
    tone = np.clip(light[..., None] * np.array([1.06, 1.0, .34]) + np.clip(light - .75, 0, 1)[..., None] * np.array([0, 0, .9]), 0, 1)
    part[...] = part * (1 - weight[..., None]) + tone * weight[..., None]


def main():
    for name, source in SCENES.items():
        a = np.asarray(Image.open('art/sources/' + source).convert('RGB').resize((756, 1344), Image.LANCZOS)).astype(np.float32) / 255
        a = a.copy()
        if name in TEAL:
            yellow(a, TEAL[name])
        if name == 'providence':
            rows = np.arange(a.shape[0], dtype=np.float32)
            a *= (1 - .5 * np.clip((rows - 820) / 330, 0, 1))[:, None, None]
        image = Image.fromarray((a * 255).clip(0, 255).astype(np.uint8))
        image = image.resize((1512, 2688), Image.LANCZOS).filter(ImageFilter.UnsharpMask(1.4, 45, 2))
        image.save('assets/arc2/%s.webp' % name, quality=88, method=6)


main()
