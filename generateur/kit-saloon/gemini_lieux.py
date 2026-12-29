"""Accessoires communs, grands repères et camp peints avec Gemini : détourage, écrits à côté des autres pièces.
usage : python gemini_lieux.py   (numpy, Pillow, scipy)
Écrit aussi dans kit.json la taille en mètres et les lampes, mesurées sur l'image."""
import json
import random

import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFont

from gemini_camp import ICI, INK, detoure, objet, face, abimee, debris

# fichier : {image : (boîte sur la planche, hauteur écrite en px, pièces, largeur m, hauteur m, lampes en px de la planche)}
PLANCHES = {
    'commun-accessoires-gemini.png': {
        'baril': ((140, 55, 322, 320), 340, ('baril',), .75, 1.0, ()),
        'lampadaire': ((570, 25, 772, 402), 800, ('lampadaire',), None, 4.0, ((601, 140), (743, 140))),
        'abreuvoir': ((882, 145, 1302, 298), 160, (), None, None, ()),
        'herse': ((478, 458, 872, 725), 220, ('herse',), 1.44, 1.0, ()),
        'projecteur': ((995, 350, 1245, 725), 338, ('projecteur',), 1.4, 2.3, ((1085, 425),)),
    },
    'commun-2-gemini.png': {
        'eolienne': ((1018, 220, 1275, 712), 880, ('eolienne',), None, 11.0, ()),
        'cloture': ((558, 478, 1002, 708), 240, ('cloture',), None, 1.35, ()),
    },
    'arc1-reperes-gemini.png': {
        'cloche': ((25, 185, 415, 678), 640, ('cloche',), None, 8.0, ()),
        'guetteur': ((410, 95, 616, 678), 720, ('guetteur',), None, 9.0, ((440, 232), (580, 232), (512, 125))),
        'arche': ((613, 222, 1028, 675), 500, ('arche-odile',), 7.8, 6.2, ((815, 268),)),
        'mirador': ((1037, 95, 1325, 678), 700, ('mirador',), None, 10.0, ((1059, 232),)),
    },
    'camp-lieu-gemini.png': {
        'caravane': ((48, 20, 475, 375), 468, ('caravane',), None, 3.6, ((143, 192),)),
        'tente': ((492, 40, 938, 374), 390, ('tente',), None, 3.0, ((692, 232),)),
        'feu': ((1005, 40, 1280, 378), 285, ('feu',), None, 1.9, ((1140, 322),)),
        'rocher': ((55, 455, 450, 718), 220, ('rocher',), None, 2.2, ()),
        'cactus': ((580, 388, 768, 726), 504, ('cactus',), None, 4.2, ()),
        'etabli': ((880, 440, 1300, 722), 200, ('etabli',), None, 1.2, ()),
    },
}


def reflets(image):
    "les halos peints autour des lampes prennent le vert du fond : plafonné"
    a = np.asarray(image).copy().astype(np.int16)
    a[..., 1] = np.minimum(a[..., 1], np.maximum(a[..., 0], a[..., 2]) + 28)
    return Image.fromarray(a.astype(np.uint8))


def impacts(image, graine):
    r = random.Random(graine)
    sortie = image.copy()
    d = ImageDraw.Draw(sortie)
    w, h = image.size
    for x, y, R in ((.34, .3, .09), (.66, .62, .08), (.4, .8, .05)):
        x, y, R = x * w, y * h, R * w
        d.ellipse([x - R * 1.5, y - R * 1.5, x + R * 1.5, y + R * 1.5], fill=(196, 148, 120, 255), outline=INK, width=3)
        d.ellipse([x - R, y - R, x + R, y + R], fill=(10, 6, 8, 255))
        for _ in range(4):
            d.line([(x, y), (x + r.uniform(-3, 3) * R, y + r.uniform(-3, 3) * R)], fill=INK, width=3)
    d.line([(w * .2, h * .52), (w * .36, h * .58), (w * .5, h * .5)], fill=INK, width=5)
    return sortie


def caisse():
    "caisse commune : la face avant seule (le dessus peint en perspective est écarté), abîmée et en éclats"
    planche = Image.open(ICI / 'sources' / 'commun-2-gemini.png').convert('RGB')
    image = ImageEnhance.Brightness(ImageEnhance.Color(face(planche, (108, 138, 391, 381))).enhance(1.25)).enhance(1.1)
    image.save(ICI / 'caisse.png')
    abimee(image, 30).save(ICI / 'caisse_abimee.png')
    debris(image, 31).save(ICI / 'caisse_debris.png')


def allumee(image):
    a = np.asarray(image).astype(np.float32)
    clair = np.clip((a[..., 0] - 150) / 70, 0, 1) * np.clip((a[..., 1] - 90) / 60, 0, 1)
    f = (.66 + .42 * clair)[..., None]
    a[..., :3] = a[..., :3] * f * np.array([1.04, .93, .92])
    return Image.fromarray(a.clip(0, 255).astype(np.uint8))


def saloon():
    "façade le long de la rue, et pignon fait de ses deux travées latérales (sans la porte)"
    planche = detoure(Image.open(ICI / 'sources' / 'saloon-facade-gemini.png').convert('RGB'))
    # assombrie pour se fondre dans la rue du soir, les fenêtres allumées gardant leur éclat
    planche = allumee(planche)
    facade = planche.crop((47, 47, 1043, 875))
    facade.resize((1300, 1105), Image.LANCZOS).save(ICI / 'saloon.png')
    pignon = Image.new('RGBA', (630, 747))
    pignon.paste(planche.crop((83, 128, 398, 875)), (0, 0))
    pignon.paste(planche.crop((692, 128, 1007, 875)), (315, 0))
    pignon.resize((800, 700), Image.LANCZOS).save(ICI / 'pignon_saloon.png')


def magasin():
    "façade du magasin, générée avec Gamma en prenant celle du saloon pour référence"
    image = detoure(Image.open(ICI / 'sources' / 'magasin-facade-gamma.jpg').convert('RGB'))
    image = image.crop(image.getchannel('A').point(lambda v: 255 if v > 24 else 0).getbbox())
    allumee(image).resize((1200, 1040), Image.LANCZOS).save(ICI / 'magasin.png')


# Affiches du bureau : Gamma les a écrites en anglais (découpe des titres, en pixels de la planche)
TITRES = ((900, 374, 992, 408), (1013, 468, 1058, 488), (1754, 408, 1842, 438), (650, 938, 692, 958), (2060, 955, 2112, 975), (2138, 968, 2199, 990))


def franciser(image):
    d = ImageDraw.Draw(image)
    for x0, y0, x1, y1 in TITRES:
        papier = image.getpixel((x0 + 3, y1 - 3))
        d.rectangle([x0 + 2, y0 + 4, x1 - 3, y1 - 3], fill=papier)
        taille = y1 - y0 - 6
        while taille > 6 and d.textlength('PRIME', font=ImageFont.load_default(taille)) > x1 - x0 - 8:
            taille -= 1
        d.text(((x0 + x1) / 2, (y0 + y1) / 2), 'PRIME', font=ImageFont.load_default(taille), fill=INK[:3], anchor='mm',
               stroke_width=1, stroke_fill=INK[:3])


def planche_gamma(nom):
    image = Image.open(ICI / 'sources' / f'{nom}-gamma.jpg').convert('RGB')
    if nom == 'bureau':
        franciser(image)
    image = detoure(image)
    return image.crop(image.getchannel('A').point(lambda v: 255 if v > 24 else 0).getbbox())


def batiments(kit):
    "église, bureau, maison du shérif, galerie et cellules : générés avec Gamma, le saloon en référence"
    eglise = planche_gamma('eglise')
    allumee(eglise).resize((540, 1020), Image.LANCZOS).save(ICI / 'eglise.png')
    kit['eglise'].update(largeur=round(17 * eglise.width / eglise.height, 2), hauteur=17)
    allumee(planche_gamma('sherif')).resize((975, 702), Image.LANCZOS).save(ICI / 'sherif.png')
    kit['sherif']['bout'] = 'pignon_saloon.png'
    allumee(planche_gamma('bureau')).resize((1120, 630), Image.LANCZOS).save(ICI / 'bureau.png')
    # galerie : découpée au bord des poteaux, pour que les travées se raccordent
    galerie = detoure(Image.open(ICI / 'sources' / 'galerie-gamma.jpg').convert('RGB')).crop((146, 121, 1712, 2203))
    allumee(galerie).resize((500, 700), Image.LANCZOS).save(ICI / 'galerie.png')
    # mur plein : pas de fond vert à retirer
    mur = Image.open(ICI / 'sources' / 'cellules-gamma.jpg').convert('RGBA')
    allumee(mur).resize((600, 600), Image.LANCZOS).save(ICI / 'cellules.png')
    # lampes posées sur les lanternes peintes
    kit['bureau']['lampes'] = [[-7.6, 3.6], [1.3, 2.8], [7.6, 3.6]]
    kit['galerie']['lampes'] = [[1.25, 2.2]]
    kit['cellules']['lampes'] = [[2.0, 2.6]]
    kit['cellules']['bout'] = ['cellules.png', 0.0, 0.0, 0.14, 1]


def main():
    saloon()
    magasin()
    caisse()
    chemin = ICI / 'kit.json'
    kit = json.loads(chemin.read_text(encoding='utf8'))
    batiments(kit['pieces'])
    for fichier, liste in PLANCHES.items():
        planche = Image.open(ICI / 'sources' / fichier).convert('RGB')
        for nom, (boite, haut, pieces, largeur, hauteur, lampes) in liste.items():
            image = objet(planche, boite)
            # position de la découpe sur la planche, pour placer les lampes
            x0, y0 = plein(planche, boite)
            w, h = image.size
            largeur = largeur or (hauteur and round(hauteur * w / h, 2))
            image = reflets(image)
            image = ImageEnhance.Brightness(ImageEnhance.Color(image).enhance(1.2)).enhance(1.08)
            if pieces and nom != 'baril':
                taille = (round(haut * largeur / hauteur), haut)
            else:
                taille = (260, 340) if nom == 'baril' else (480, 160)
            image = image.resize(taille, Image.LANCZOS)
            if nom == 'arche':
                image = enseigne(image)
            image.save(ICI / f'{nom}.png')
            for piece in pieces:
                p = kit['pieces'][piece]
                p['largeur'], p['hauteur'] = largeur, hauteur
                if lampes:
                    p['lampes'] = [[round(((x - x0) / w - .5) * largeur, 2), round((1 - (y - y0) / h) * hauteur, 2)] for x, y in lampes]
                else:
                    p.pop('lampes', None)
            if nom == 'baril':
                impacts(image, 40).save(ICI / 'baril_abime.png')
                debris(image.resize((360, 360), Image.LANCZOS), 41).save(ICI / 'baril_debris.png')
            print(nom, image.size, largeur, hauteur)
    chemin.write_text(json.dumps(kit, indent=1, ensure_ascii=False) + '\n', encoding='utf8')


def enseigne(image):
    "sous la poutre de l'arche : le nom du lieu du niveau 1.2"
    d = ImageDraw.Draw(image)
    w, h = image.size
    x0, x1, y0, y1 = w * .23, w * .77, h * .285, h * .375
    for x in (x0 + 24, x1 - 24):
        d.line([(x, h * .24), (x, y0)], fill=(60, 48, 42, 255), width=5)
    d.rounded_rectangle([x0, y0, x1, y1], radius=6, fill=(74, 46, 32, 255), outline=INK, width=4)
    police = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', round((y1 - y0) * .6))
    d.text(((x0 + x1) / 2, (y0 + y1) / 2), 'DERNIER SALOON', font=police, fill=(255, 214, 150, 255), anchor='mm')
    return image


def plein(planche, boite):
    "coin haut gauche de l'objet détouré, en pixels de la planche"
    x, y = detoure(planche.crop(boite)).getchannel('A').point(lambda v: 255 if v > 24 else 0).getbbox()[:2]
    return boite[0] + x, boite[1] + y


if __name__ == '__main__':
    main()
