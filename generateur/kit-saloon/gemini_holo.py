"""Hologrammes peints avec Gemini sur fond noir : la lumière devient transparence.
usage : python gemini_holo.py   (numpy, Pillow, scipy, ffmpeg)
Chaque hologramme a deux visages, que le jeu fait alterner : le premier est animé, tiré d'une vidéo
(planche de vignettes), le second est une image fixe."""
import json
import subprocess
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

from gemini_camp import ICI

A = ICI / 'sources' / 'holo-a.png'
B = ICI / 'sources' / 'holo-b.png'
# (planche, découpe, cadre du panneau) en pixels de la planche
AVIS = ((A, (30, 148, 442, 815), (48, 162, 424, 802)), (B, (62, 115, 455, 645), (76, 126, 443, 637)))
CARTES = ((A, (452, 208, 770, 765), (466, 222, 756, 752)), (B, (518, 112, 885, 645), (532, 124, 874, 635)))


# Vidéos 540 x 960 : cadre du panneau, en pixels
VIDEOS = {'avis_holo': ('holo-affiche.mp4', (70, 122, 486, 835)), 'carte_holo': ('holo-carte.mp4', (54, 86, 484, 876))}
IPS, COLONNES, RANGS = 12, 8, 8


def animation(nom):
    "les images de la vidéo, détourées, rangées dans une planche de vignettes de 160 x 240"
    fichier, cadre = VIDEOS[nom]
    with tempfile.TemporaryDirectory() as dossier:
        subprocess.run(['ffmpeg', '-v', 'error', '-i', str(ICI / 'sources' / fichier), '-vf', f'fps={IPS}', f'{dossier}/%03d.png'], check=True)
        images = [Image.open(f).convert('RGB') for f in sorted(Path(dossier).glob('*.png'))][:COLONNES * RANGS]
    # même découpe pour toutes : l'hologramme ne tremble pas
    boite = (cadre[0] - 30, cadre[1] - 16, cadre[2] + 16, cadre[3] + 16)
    planche = Image.new('RGBA', (160 * COLONNES, 240 * RANGS))
    for i, image in enumerate(images):
        vignette = poser(lumiere(image, boite, cadre, False), (156, 236))
        planche.alpha_composite(vignette, (i % COLONNES * 160 + 2, i // COLONNES * 240 + 2))
    return planche, len(images)


def lumiere(chemin, boite, cadre, rogner=True):
    "fond noir -> alpha, posé sur un voile violet presque opaque : sans lui, l'hologramme disparaît dans le ciel du soir"
    source = chemin if isinstance(chemin, Image.Image) else Image.open(chemin).convert('RGB')
    a = np.asarray(source.crop(boite)).astype(np.float32)
    clair = np.clip((a.max(axis=2) - 8) / 247, 0, 1)
    alpha = np.clip(clair ** .6 * 1.12, 0, 1)
    teinte = np.clip(a * 1.18 / np.maximum(alpha, .06)[..., None], 0, 255)
    image = Image.fromarray(np.dstack([teinte, alpha * 255]).astype(np.uint8), 'RGBA')
    voile = Image.new('RGBA', image.size)
    ImageDraw.Draw(voile).rounded_rectangle([cadre[0] - boite[0], cadre[1] - boite[1], cadre[2] - boite[0], cadre[3] - boite[1]], 18, fill=(34, 16, 74, 214))
    voile.alpha_composite(image)
    return voile.crop(voile.getchannel('A').point(lambda v: 255 if v > 40 else 0).getbbox()) if rogner else voile


def poser(image, taille):
    "centré en largeur, calé en bas, dans une toile commune aux deux visages"
    f = min(taille[0] / image.width, taille[1] / image.height)
    image = image.resize((round(image.width * f), round(image.height * f)), Image.LANCZOS)
    toile = Image.new('RGBA', taille)
    toile.alpha_composite(image, ((taille[0] - image.width) // 2, taille[1] - image.height))
    return toile


def projecteur():
    "l'appareil, plein, et le faisceau qui monte jusqu'au bas de l'écran : toile de 3,2 m sur 3,1 m, 100 px par mètre"
    a = np.asarray(Image.open(A).convert('RGB').crop((770, 180, 1010, 825)))
    plein = ndimage.binary_closing(a.max(axis=2) > 26, iterations=3)
    plein = ndimage.binary_fill_holes(plein)
    marques, n = ndimage.label(plein)
    plein = marques == 1 + np.argmax(ndimage.sum_labels(plein, marques, range(1, n + 1)))
    alpha = Image.fromarray((plein * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(.6))
    corps = Image.fromarray(a).convert('RGBA')
    corps.putalpha(alpha)
    corps = corps.crop(alpha.getbbox())
    corps = corps.resize((round(corps.width * 260 / corps.height), 260), Image.LANCZOS)
    toile = Image.new('RGBA', (320, 310))
    cone = Image.new('RGBA', toile.size)
    d = ImageDraw.Draw(cone)
    d.polygon([(160, 92), (24, 0), (296, 0)], fill=(150, 100, 255, 46))
    for x in (24, 92, 228, 296):
        d.line([(160, 92), (x, 0)], fill=(190, 150, 255, 90), width=2)
    toile.alpha_composite(cone.filter(ImageFilter.GaussianBlur(1.2)))
    toile.alpha_composite(corps, ((320 - corps.width) // 2, 50))
    return toile


def anime(nombre, nom):
    "réglages de la pièce : la vignette fixe (mouvements réduits), l'autre visage et le film"
    return {'image': [f'{nom}.png', 0, 0, 1 / COLONNES, 1 / RANGS], 'alterne': f'{nom}_2.png', 'film': [COLONNES, RANGS, nombre, IPS]}


def main():
    fixes = {'avis_holo': poser(lumiere(*AVIS[1]), (480, 720)), 'carte_holo': poser(lumiere(*CARTES[1]), (480, 720))}
    animes = {nom: animation(nom) for nom in VIDEOS}
    for nom, image in fixes.items():
        animes[nom][0].save(ICI / f'{nom}.png')
        image.save(ICI / f'{nom}_2.png')
    nombre = {nom: n for nom, (_, n) in animes.items()}
    projecteur().save(ICI / 'projecteur_holo.png')
    # la gare (niveaux d'essai) garde une affiche fixe : un second film y pèserait 5 Mo pour rien
    fixes['avis_holo'].save(ICI.parent / 'kit-gare' / 'avis_holo.png')
    chemin = ICI / 'kit.json'
    kit = json.loads(chemin.read_text(encoding='utf8'))
    p = kit['pieces']
    p['avis-holo'].update(largeur=3.2, hauteur=4.8, **anime(nombre['avis_holo'], 'avis_holo'))
    p['carte-holo'].update(largeur=3.4, hauteur=5.1, **anime(nombre['carte_holo'], 'carte_holo'))
    p['borne-avis'] = {'type': 'dresse', **anime(nombre['avis_holo'], 'avis_holo'), 'largeur': 3.2, 'hauteur': 4.8, 'base': 3.0}
    p['borne-avis-basse'] = {'type': 'dresse', **anime(nombre['avis_holo'], 'avis_holo'), 'largeur': 2, 'hauteur': 3, 'base': 1.85}
    p['projecteur-holo'] = {'type': 'dresse', 'image': 'projecteur_holo.png', 'largeur': 3.2, 'hauteur': 3.1}
    p['projecteur-holo-bas'] = {'type': 'dresse', 'image': 'projecteur_holo.png', 'largeur': 2, 'hauteur': 1.94}
    chemin.write_text(json.dumps(kit, indent=1, ensure_ascii=False) + '\n', encoding='utf8')


if __name__ == '__main__':
    main()
