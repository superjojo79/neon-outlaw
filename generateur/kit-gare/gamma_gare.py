"""Gare et Providence peintes avec Gamma : détourage, écriture des pièces et des tailles dans kit.json.
usage : python kit-gare/gamma_gare.py   (numpy, Pillow, scipy)
Reprend les caisses, barils et lampadaire peints du kit saloon, et passe au violet le turquoise
restant (rails, ciel de nuit) : le turquoise est réservé aux balles."""
import json
import shutil
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFont

ICI = Path(__file__).resolve().parent
SALOON = ICI.parent / 'kit-saloon'
sys.path.insert(0, str(SALOON))
from gemini_camp import detoure  # noqa: E402

COPIES = ('caisse', 'caisse_abimee', 'caisse_debris', 'baril', 'baril_abime', 'baril_debris', 'lampadaire')


def source(nom):
    return Image.open(ICI / 'sources' / f'{nom}-gamma.jpg').convert('RGB')


def piece(nom):
    image = detoure(source(nom))
    return image.crop(image.getchannel('A').point(lambda v: 255 if v > 24 else 0).getbbox())


def ecrit(image, nom, largeur=None, hauteur=None):
    if largeur:
        image = image.resize((largeur, round(largeur * image.height / image.width)), Image.LANCZOS)
    else:
        image = image.resize((round(hauteur * image.width / image.height), hauteur), Image.LANCZOS)
    image.save(ICI / f'{nom}.png')
    return image.width / image.height


def violet(chemin):
    "les teintes turquoise (et elles seules) passent au violet"
    image = Image.open(chemin).convert('RGBA')
    hsv = np.asarray(image.convert('RGB').convert('HSV')).copy()
    teinte = hsv[..., 0]
    turquoise = (teinte > 105) & (teinte < 150)
    teinte[turquoise] = (teinte[turquoise].astype(np.int16) + 62).astype(np.uint8)
    rvb = Image.fromarray(hsv, 'HSV').convert('RGB')
    rvb.putalpha(image.getchannel('A'))
    rvb.save(chemin)


def gabarit(nom):
    """Le baril peint prend exactement le contour de l'ancien : la silhouette de tir en vient,
    et la difficulté des niveaux avec barils a été réglée dessus."""
    patron = Image.open(ICI / 'sources' / f'{nom}-gabarit.png').convert('RGBA').getchannel('A')
    peint = Image.open(ICI / f'{nom}.png').convert('RGBA')
    peint = peint.crop(peint.getchannel('A').point(lambda v: 255 if v > 128 else 0).getbbox())
    x0, y0, x1, y1 = patron.point(lambda v: 255 if v > 128 else 0).getbbox()
    w, h = x1 - x0, y1 - y0
    fond = Image.new('RGBA', patron.size, (38, 18, 16, 255))
    large = peint.resize((round(w * 1.1), round(h * 1.1)), Image.LANCZOS)     # déborde : les coins arrondis sont remplis
    fond.alpha_composite(large, (max(0, x0 - round(w * .05)), max(0, y0 - round(h * .05))))
    fond.putalpha(patron)
    fond.save(ICI / f'{nom}.png')


def halle():
    image = piece('halle')
    w, h = image.size
    fond = Image.new('RGBA', (w, h))
    d = ImageDraw.Draw(fond)
    d.rectangle([w * .4, h * .7, w * .6, h - 2], fill=(20, 12, 18, 255))   # l'embrasure des portes
    fond.alpha_composite(image)
    # le panneau laissé vide reçoit le nom de la gare
    boite = (w * .435, h * .635, w * .565, h * .705)
    d = ImageDraw.Draw(fond)
    d.rectangle(boite, fill=(30, 18, 30, 255), outline=(150, 100, 70, 255), width=6)
    police = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', round((boite[3] - boite[1]) * .68))
    d.text(((boite[0] + boite[2]) / 2, (boite[1] + boite[3]) / 2), 'RED MESA', font=police, fill=(214, 170, 255, 255), anchor='mm')
    return ecrit(fond, 'halle', largeur=1700)


def sol():
    "raccordable : l'image est fondue avec elle-même décalée d'une demi-largeur"
    a = np.asarray(source('ballast').resize((1024, 1024), Image.LANCZOS)).astype(np.float32)
    for axe in (0, 1):
        x = np.abs(np.linspace(-1, 1, a.shape[axe]))
        poids = np.clip((x - .6) / .4, 0, 1)
        poids = poids[:, None, None] if axe == 0 else poids[None, :, None]
        a = a * (1 - poids) + np.roll(a, a.shape[axe] // 2, axis=axe) * poids
    Image.fromarray((a * .62).astype(np.uint8)).save(ICI / 'ballast.png')


def main():
    kit = json.loads((ICI / 'kit.json').read_text('utf8'))
    pieces = kit['pieces']
    saloon = json.loads((SALOON / 'kit.json').read_text('utf8'))['pieces']

    kit['sols']['sable'] = json.loads((SALOON / 'kit.json').read_text('utf8'))['sols']['sable']
    for nom in COPIES + ('sable',):
        shutil.copyfile(SALOON / f'{nom}.png', ICI / f'{nom}.png')
    for nom in ('baril', 'baril_abime'):
        gabarit(nom)
    for cle in ('largeur', 'hauteur', 'lampes'):
        pieces['lampadaire'][cle] = saloon['lampadaire'][cle]

    r = ecrit(piece('puits'), 'puits', largeur=600)
    pieces['puits'].update(largeur=3.0, hauteur=round(3.0 / r, 2))

    r = ecrit(piece('maison-morte'), 'maison_morte', hauteur=1100)
    pieces['maison-morte'] = {'type': 'volume', 'ancre': 'face', 'cote': 'maison_morte.png', 'module': 7.5,
                              'largeur': 7, 'hauteur': 8.4, 'bout': 'pignon_mort.png', 'hauteur_bout': 5.6}

    r = ecrit(piece('poteau'), 'poteau', hauteur=900)
    pieces['poteau'] = {'type': 'dresse', 'image': 'poteau.png', 'largeur': round(6.5 * r, 2), 'hauteur': 6.5}

    r = ecrit(piece('wagon-cote'), 'wagon', largeur=1760)
    ecrit(piece('wagon-bout'), 'wagon_bout', largeur=480)
    for nom in ('wagon', 'rame'):
        pieces[nom].update(cote='wagon.png', bout='wagon_bout.png', module=12, toit=[46, 36, 40])
    pieces['wagon']['lueur'] = [40, 20, 48]

    r = ecrit(piece('motrice'), 'motrice', hauteur=840)
    pieces['motrice'].update(largeur=round(4.2 * r, 2), hauteur=4.2)

    r = ecrit(piece('atelier'), 'atelier', hauteur=900)
    pieces['atelier'].update(module=10.5)   # longueurs des niveaux inchangées

    image = piece('quai')
    r = ecrit(image, 'quai', hauteur=800)
    module = 5
    # les deux lanternes, en pixels de la planche, ramenées en mètres dans un module
    brute = detoure(source('quai')).getchannel('A').point(lambda v: 255 if v > 24 else 0).getbbox()
    lampes = [[round((x - brute[0]) / (brute[2] - brute[0]) * module, 2), round((brute[3] - y) / (brute[3] - brute[1]) * 4.5, 2)]
              for x, y in ((497, 858), (1553, 858))]
    pieces['quai-couvert'].update(module=module, lampes=lampes, toit=[84, 58, 40], plancher=[0.9, 70, 48, 36])

    r = ecrit(piece('chateau'), 'chateau', hauteur=1080)
    pieces['chateau-eau'].update(largeur=round(12 * r, 2), hauteur=12)

    r = halle()
    pieces['halle'].update(largeur=round(14 * r, 1), hauteur=14)

    ecrit(piece('coffre'), 'coffre', largeur=360)
    sol()
    for nom in ('voie', 'voie_reflet', 'ciel-nuit-turquoise'):
        violet(ICI / f'{nom}.png')
    kit['ambiances']['nuit-turquoise']['brume'] = [86, 62, 140]

    (ICI / 'kit.json').write_text(json.dumps(kit, ensure_ascii=False, indent=1) + '\n', 'utf8')


if __name__ == '__main__':
    main()
