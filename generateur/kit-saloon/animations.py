"""Animations sobres tirées des images peintes : rotor de l'éolienne (image peinte) et feu de camp (vidéo Gamma).
usage : python animations.py   (numpy, Pillow)
Écrit les planches *_film.png et, dans kit.json, `boucle` : colonnes, rangs, vignettes, images par seconde."""
import json
import subprocess
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

from gemini_camp import ICI

# éolienne.png : moyeu, rayons du rotor et pale modèle, en pixels
MOYEU, DEDANS, DEHORS, PALES = (296, 157), 62, 172, 18


def secteur(taille, angle, ouverture, dedans, dehors):
    y, x = np.mgrid[0:taille[1], 0:taille[0]]
    dx, dy = x - MOYEU[0], y - MOYEU[1]
    r = np.hypot(dx, dy)
    ecart = (np.degrees(np.arctan2(dx, -dy)) - angle + 180) % 360 - 180
    return (r >= dedans) & (r <= dehors) & (np.abs(ecart) <= ouverture)


def masque(image, garde):
    a = np.asarray(image).copy()
    a[~garde] = 0
    return Image.fromarray(a)


def eolienne():
    image = Image.open(ICI / 'eolienne.png').convert('RGBA')
    couronne = secteur(image.size, 0, 180, DEDANS, DEHORS)
    fond = masque(image, ~couronne)
    d = ImageDraw.Draw(fond)
    for bas, haut in (((264, 334), (290, 168)), ((330, 334), (304, 168))):    # le mât caché par les pales
        d.line([bas, haut], fill=(70, 58, 46, 255), width=7)
    fond.alpha_composite(masque(image, secteur(image.size, 0, 180, 0, DEDANS)))
    pale = masque(image, secteur(image.size, -12.5, 10, DEDANS, DEHORS))
    images = []
    for i in range(8):
        cadre = fond.copy()
        for k in range(PALES):
            cadre.alpha_composite(pale.rotate(-(k * 360 / PALES + i * 360 / PALES / 8), resample=Image.BICUBIC, center=MOYEU))
        cadre.alpha_composite(masque(image, secteur(image.size, 0, 180, 0, 30)))
        images.append(cadre)
    return images, 8


def feu():
    "le feu animé par Gamma (vidéo sur fond noir) : une image sur deux, fond détouré"
    with tempfile.TemporaryDirectory() as dossier:
        subprocess.run(['ffmpeg', '-v', 'error', '-i', str(ICI / 'sources' / 'feu-camp-gamma.mp4'),
                        '-vf', "select='not(mod(n\\,2))'", '-fps_mode', 'vfr', f'{dossier}/%03d.png'], check=True)
        images = []
        for fichier in sorted(Path(dossier).glob('*.png')):
            a = np.asarray(Image.open(fichier).convert('RGB'))
            noir = a.max(axis=2) < 16
            marques, n = ndimage.label(noir)
            tailles = ndimage.sum_labels(noir, marques, range(1, n + 1))
            fond = np.isin(marques, 1 + np.flatnonzero(tailles > 400))    # les noirs du dessin restent
            alpha = Image.fromarray((~fond * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(.8))
            cadre = Image.fromarray(a).convert('RGBA')
            cadre.putalpha(alpha)
            images.append(cadre)
    boites = [c.getchannel('A').point(lambda v: 255 if v > 60 else 0).getbbox() for c in images]
    boite = (min(b[0] for b in boites), min(b[1] for b in boites), max(b[2] for b in boites), max(b[3] for b in boites))
    return [c.crop(boite) for c in images[:64]], 12


def main():
    kit = json.loads((ICI / 'kit.json').read_text('utf8'))
    for nom, fabrique, cote, colonnes, rangs in (('eolienne', eolienne, 440, 4, 2), ('feu', feu, 192, 8, 8)):
        images, cadence = fabrique()
        h = cote
        w = round(h * images[0].width / images[0].height)
        planche = Image.new('RGBA', (colonnes * w, rangs * h))
        for i, cadre in enumerate(images):
            planche.paste(cadre.resize((w, h), Image.LANCZOS), (i % colonnes * w, i // colonnes * h))
        planche.save(ICI / f'{nom}_film.png')
        kit['pieces'][nom].update(image=[f'{nom}_film.png', 0, 0, 1 / colonnes, 1 / rangs], boucle=[colonnes, rangs, len(images), cadence])
    feu_ = kit['pieces']['feu']
    feu_['largeur'] = round(feu_['hauteur'] * w / h, 2)
    (ICI / 'kit.json').write_text(json.dumps(kit, ensure_ascii=False, indent=1) + '\n', 'utf8')


if __name__ == '__main__':
    main()
