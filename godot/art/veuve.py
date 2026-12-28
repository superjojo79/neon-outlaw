"""La Veuve et Salomé, d'après leurs références détourées (images générées, Gemini).

    python art/veuve.py <dossier des références détourées>      (depuis godot/)

La lueur turquoise de l'optique et du fusil passe au vert acide : le turquoise est réservé à Vesper.
Image de jeu provisoire (une seule vue de face), jusqu'à sa planche à trois vues.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image


def acid(image):
    a = np.asarray(image.convert('RGBA')).astype(np.int16).copy()
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    glow = (g > r + 30) & (b > r + 30) & (g > 110)
    a[..., 0] = np.where(glow, (g * .72).astype(np.int16), r)
    a[..., 2] = np.where(glow, (b * .22).astype(np.int16), b)
    return Image.fromarray(a.astype(np.uint8), 'RGBA')


def main(source):
    veuve = Image.open(Path(source) / 'veuve-detouree.png')
    veuve = acid(veuve.crop(veuve.getbbox()))
    veuve.resize((round(veuve.width * 512 / veuve.height), 512), Image.LANCZOS).save('personnages/veuve/veuve.webp', quality=92, method=6)
    salome = Image.open(Path(source) / 'salome-detouree.png').convert('RGBA')
    salome.resize((round(salome.width * 961 / salome.height), 961), Image.LANCZOS).save('assets/marchands/salome.webp', quality=92, method=6)


if __name__ == '__main__':
    main(sys.argv[1])
