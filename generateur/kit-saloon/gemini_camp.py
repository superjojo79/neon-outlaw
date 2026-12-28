"""Objets du camp et abris de l'arc 1 peints avec Gemini : détourage du fond vert et états abîmés, écrits à côté des autres pièces.
usage : python gemini_camp.py   (numpy, Pillow, scipy)"""
import random
from math import cos, sin, pi
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter
from scipy import ndimage

ICI = Path(__file__).resolve().parent
PLANCHE = ICI / 'sources' / 'camp-objets-gemini.png'
SOL = ICI / 'sources' / 'camp-sol-gemini.png'
INK = (27, 14, 16, 255)


def detoure(image):
    a = np.asarray(image.convert('RGB')).astype(np.int16)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    plein = g - np.maximum(r, b) < 40
    marques, n = ndimage.label(plein)
    tailles = ndimage.sum_labels(plein, marques, range(1, n + 1))
    plein = np.isin(marques, 1 + np.flatnonzero(tailles > 250))     # miettes détachées
    plein = ndimage.binary_erosion(plein)
    bord = plein & ~ndimage.binary_erosion(plein, iterations=3)
    g[bord] = np.minimum(g[bord], np.maximum(r[bord], b[bord]))     # reflet vert
    alpha = Image.fromarray((plein * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(.6))
    sortie = Image.fromarray(np.dstack([r, g, b]).astype(np.uint8))
    sortie.putalpha(alpha)
    return sortie


def objet(planche, boite):
    morceau = detoure(planche.crop(boite))
    return morceau.crop(morceau.getchannel('A').point(lambda v: 255 if v > 24 else 0).getbbox())


def face(planche, boite):
    "face avant d'une caisse : carré plein, les coins rognés sont bouchés d'encre"
    fond = Image.new('RGBA', (360, 360), INK)
    fond.alpha_composite(detoure(planche.crop(boite)).resize((360, 360), Image.LANCZOS))
    return fond


def couvercle(accu, pieces):
    "dessus commun : les planches du bandeau de la première caisse, les ferrures de la seconde"
    planche = accu.crop((40, 4, 320, 50))
    image = Image.new('RGBA', (360, 360), INK)
    for i in range(6):
        image.alpha_composite((planche if i % 2 == 0 else planche.transpose(Image.FLIP_LEFT_RIGHT)).resize((360, 58), Image.LANCZOS), (0, i * 61))
    cote = pieces.crop((0, 40, 40, 320))
    image.alpha_composite(cote, (0, 40)); image.alpha_composite(cote.transpose(Image.FLIP_LEFT_RIGHT), (320, 40))
    for bande, y in ((pieces.crop((40, 0, 320, 34)), 0), (pieces.crop((40, 326, 320, 360)), 326)):
        image.alpha_composite(bande, (40, y))
    for x in (0, 312):
        for y in (0, 312):
            image.alpha_composite(pieces.crop((x, y, x + 48, y + 48)), (x, y))
    return image


def abimee(image, graine):
    r = random.Random(graine)
    sortie = image.copy()
    d = ImageDraw.Draw(sortie)

    def trou(x, y, R):
        q = [(x + cos(k * pi / 6) * R * r.uniform(.5, 1.15), y + sin(k * pi / 6) * R * r.uniform(.45, 1)) for k in range(12)]
        d.polygon([(x + (u - x) * 1.2, y + (v - y) * 1.2) for u, v in q], fill=(196, 148, 96, 255), outline=INK)
        d.polygon(q, fill=(10, 6, 8, 255))
        for u, v in q[::3]:
            d.line([(u, v), (x + (u - x) * r.uniform(1.7, 2.4), y + (v - y) * r.uniform(1.7, 2.4))], fill=INK, width=4)

    for x, y, R in ((108, 112, 34), (256, 228, 30), (96, 274, 18)):
        trou(x, y, R)
    d.polygon([(250, 0), (359, 0), (359, 70), (318, 48), (300, 68), (270, 36)], fill=(10, 6, 8, 255))
    d.line([(250, 0), (270, 36), (300, 68), (318, 48), (359, 70)], fill=(196, 148, 96, 255), width=5)
    d.line([(150, 340), (206, 188)], fill=INK, width=5)
    return sortie


def debris(image, graine):
    "1,6 m x 0,55 m : éclats taillés dans la caisse elle-même"
    r = random.Random(graine)
    sol = Image.new('RGBA', (480, 165))
    for k in range(15):
        x0, y0 = r.randrange(0, 250), r.randrange(0, 320)
        eclat = image.crop((x0, y0, x0 + 110, y0 + 40))
        masque = Image.new('L', eclat.size)
        q = [(r.randint(0, 14), r.randint(2, 16)), (r.randint(60, 108), r.randint(0, 12)), (r.randint(80, 109), r.randint(26, 39)), (r.randint(4, 40), r.randint(24, 39))]
        ImageDraw.Draw(masque).polygon(q, fill=255)
        eclat.putalpha(masque)
        ImageDraw.Draw(eclat).line(q + q[:1], fill=INK, width=3)
        eclat = eclat.rotate(r.uniform(-35, 35), Image.BICUBIC, expand=True)
        x = int(240 + (k - 7) * 24 + r.uniform(-18, 18) - eclat.width / 2)
        y = int(r.uniform(96, 140) - eclat.height / 2)
        sol.alpha_composite(eclat, (max(0, min(480 - eclat.width, x)), max(0, min(165 - eclat.height, y))))
    return sol


def fondu(image, marge=.16):
    "bords estompés : le sable peint autour du détail se fond dans celui du camp"
    a = np.asarray(image).astype(np.float32)
    h, w = a.shape[:2]
    y, x = np.mgrid[0:h, 0:w]
    bord = ndimage.distance_transform_edt(np.pad(a[..., 3] > 128, 1))[1:-1, 1:-1]
    a[..., 3] *= np.clip(bord / (marge * min(w, h)), 0, 1)
    return Image.fromarray(a.astype(np.uint8))


def assombri(image, f):
    a = np.asarray(image).astype(np.float32)
    a[..., :3] *= f
    return Image.fromarray(a.clip(0, 255).astype(np.uint8))


def sol():
    planche = Image.open(SOL).convert('RGB')
    # Le sable de Gemini est plus clair que celui du camp : assombri, et estompé sur les bords.
    teinte = (.74, .64, .62)
    for nom, boite, marge in (('ornieres', (50, 50, 420, 365), .2), ('cables', (460, 45, 895, 372), .1), ('douilles', (935, 45, 1295, 362), .1),
                              ('plaque', (85, 415, 378, 705), 0), ('ligne_tir', (445, 470, 900, 665), 0), ('foyer', (955, 402, 1275, 710), 0)):
        image = objet(planche, boite)
        image = assombri(image, teinte if marge else .88)
        if marge:
            image = fondu(image, marge)
        image.save(ICI / f'sol_{nom}.png')
        print(nom, image.size)


# Planches des abris des autres lieux : nom, boîte sur la planche, graine des dégâts.
ABRIS = {
    'arc1-abris-a-gemini.png': (('syndicat', (39, 234, 330, 525)), ('planches', (366, 235, 653, 523)),
                                ('whisky', (689, 234, 980, 525)), ('piano', (1012, 236, 1308, 522))),
    'arc1-abris-b-gemini.png': (('scelles', (41, 230, 342, 528)), ('munitions', (362, 237, 663, 522)),
                                ('lingots', (691, 238, 975, 522)), ('bancs', (1012, 240, 1299, 523))),
}


def chaines(image):
    "de loin, les chaînes se confondaient avec le bois : métal éclairci et refroidi, planches assombries"
    a = np.asarray(image).astype(np.float32)
    rgb = a[..., :3]
    cadre = np.zeros(rgb.shape[:2], bool)
    cadre[20:-20, 20:-20] = True
    metal = cadre & (rgb.max(axis=2) - rgb.min(axis=2) < 55) & (rgb.mean(axis=2) > 55)
    rgb[metal] = np.clip(rgb[metal].mean(axis=1, keepdims=True) * 1.55 * np.array([.96, 1.0, 1.12]), 0, 255)
    rgb[cadre & ~metal] *= .76
    return Image.fromarray(a.clip(0, 255).astype(np.uint8))


def abris():
    graine = 20
    for fichier, liste in ABRIS.items():
        planche = Image.open(ICI / 'sources' / fichier).convert('RGB')
        for nom, boite in liste:
            image = face(planche, boite)
            # La peinture de Gemini est sourde : ravivée pour rester lisible sous les teintes du soir et de la nuit.
            image = ImageEnhance.Brightness(ImageEnhance.Color(image).enhance(1.45)).enhance(1.14)
            if nom == 'scelles':
                image = chaines(image)
            image.save(ICI / f'abri_{nom}.png')
            abimee(image, graine).save(ICI / f'abri_{nom}_abime.png')
            debris(image, graine + 10).save(ICI / f'abri_{nom}_debris.png')
            graine += 1


def main():
    sol()
    planche = Image.open(PLANCHE).convert('RGB')
    accu, pieces = face(planche, (43, 297, 270, 497)), face(planche, (308, 267, 537, 497))
    for nom, image, graine in (('abri_accu', accu, 1), ('abri_pieces', pieces, 2)):
        image.save(ICI / f'{nom}.png')
        abimee(image, graine).save(ICI / f'{nom}_abime.png')
        debris(image, graine + 10).save(ICI / f'{nom}_debris.png')
    couvercle(accu, pieces).save(ICI / 'abri_dessus.png')
    abris()
    for nom, boite in (('cible_robot', (560, 180, 772, 575)), ('solaire', (790, 255, 1058, 505)), ('drone', (1055, 296, 1344, 488))):
        image = objet(planche, boite)
        image.save(ICI / f'{nom}.png')
        print(nom, image.size)


if __name__ == '__main__':
    main()
