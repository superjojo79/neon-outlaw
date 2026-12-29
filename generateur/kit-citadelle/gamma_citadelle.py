"""Kit « La Citadelle » (arc 4), peint avec Gamma : détourage, images du kit et kit.json.
usage : python kit-citadelle/gamma_citadelle.py   (numpy, Pillow, scipy)
Entrées : sources/*-gamma.jpg, et le ciel de nuit, le sol et la table d'essais des kits déjà peints."""
import json
import shutil
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageEnhance, ImageFilter
from scipy import ndimage

ICI = Path(__file__).resolve().parent
sys.path.insert(0, str(ICI.parent / 'kit-saloon'))
sys.path.insert(0, str(ICI.parent / 'kit-canyon'))
from gemini_camp import debris, detoure  # noqa: E402
from gamma_canyon import fendu, large, raccorde, rogne, teinte  # noqa: E402


def source(nom):
    return Image.open(ICI / 'sources' / f'{nom}-gamma.jpg').convert('RGB')


def sur_blanc(image):
    '''Détoure un sujet peint sur fond blanc : seul le blanc relié au bord disparaît.'''
    a = np.asarray(image.convert('RGB'))
    blanc = a.min(axis=2) > 232
    marques, _ = ndimage.label(blanc)
    bords = np.unique(np.concatenate([marques[0], marques[-1], marques[:, 0], marques[:, -1]]))
    plein = ndimage.binary_erosion(~np.isin(marques, bords[bords > 0]))
    alpha = Image.fromarray((plein * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(.6))
    sortie = image.convert('RGB')
    sortie.putalpha(alpha)
    return sortie.crop(alpha.point(lambda v: 255 if v > 24 else 0).getbbox())


def part(image, x0, y0, x1, y1):
    w, h = image.size
    return rogne(image.crop((round(x0 * w), round(y0 * h), round(x1 * w), round(y1 * h))))


def ecrit(image, nom, haut=None, large_=None):
    w, h = (large_, round(large_ * image.height / image.width)) if large_ else (round(haut * image.width / image.height), haut)
    image.resize((w, h), Image.LANCZOS).save(ICI / f'{nom}.png')
    return w / h


def main():
    pieces = {}

    def dresse(nom, image, largeur=None, hauteur=None, haut=500, **plus):
        r = ecrit(image, nom.replace('-', '_'), haut=haut)
        largeur = largeur or round(hauteur * r, 2)
        hauteur = hauteur or round(largeur / r, 2)
        pieces[nom] = {'type': 'dresse', 'image': f'{nom.replace("-", "_")}.png', 'largeur': largeur, 'hauteur': hauteur, **plus}

    # Le transformateur sur son poteau : allumé, puis grillé (ce qui reste après le tir).
    boitiers = detoure(source('transfo'))
    allume, grille = part(boitiers, 0, 0, .5, 1), part(boitiers, .5, 0, 1, 1)
    dresse('transfo', allume, hauteur=2.4, haut=520, couvert='caisse')
    r = ecrit(grille, 'transfo_grille', haut=520)
    pieces['transfo']['etats'] = {'abime': 'transfo.png', 'debris': {'image': 'transfo_grille.png', 'largeur': round(2.4 * r, 2), 'hauteur': 2.4}}

    abris = detoure(source('abris'))
    for graine, (nom, image, largeur) in enumerate((('sacs', part(abris, 0, 0, .435, 1), 1.25), ('caisse-fer', part(abris, .437, 0, .72, .47), 1.2),
                                                     ('bloc-beton', part(abris, .437, .47, .752, 1), 1.3), ('armoire', part(abris, .755, 0, 1, 1), .95))):
        fichier = nom.replace('-', '_')
        dresse(nom, image, largeur=largeur, haut=380, couvert='caisse')
        petit = image.resize((380, round(380 * image.height / image.width)), Image.LANCZOS)
        fendu(petit, 70 + graine).save(ICI / f'{fichier}_abime.png')
        debris(petit, 80 + graine).save(ICI / f'{fichier}_debris.png')
        pieces[nom]['etats'] = {'abime': f'{fichier}_abime.png', 'debris': {'image': f'{fichier}_debris.png', 'largeur': 1.6, 'hauteur': 0.55}}

    # Le rempart : la rangée du bas de la planche, répétée tous les `module` mètres.
    mur = source('rempart')
    mur = detoure(mur.crop((0, round(mur.height * .42), mur.width, round(mur.height * .835))))
    for nom, image in (('rempart-a', mur), ('rempart-b', teinte(mur.transpose(Image.FLIP_LEFT_RIGHT), (.82, .78, .9)))):
        fichier = nom.replace('-', '_') + '.png'
        raccorde(large(image)).resize((1200, 600), Image.LANCZOS).save(ICI / fichier)
        pieces[nom] = {'type': 'volume', 'ancre': 'face', 'cote': fichier, 'module': 12, 'largeur': 4, 'hauteur': 6, 'bout': [fichier, 0, 0, .34, 1]}

    dresse('porte-citadelle', rogne(detoure(source('porte'))), hauteur=16, haut=1000, lampes=[[-3.0, 4.0], [3.0, 4.0]])

    # Le prisonnier 7 (civil de la quête) et le docteur Sloane (image de jeu, de face).
    captif = detoure(source('prisonnier'))
    dresse('prisonnier', part(captif, 0, 0, 1, .84), hauteur=1.35, haut=400)
    planche = detoure(source('sloane'))
    face = part(planche, .40, 0, .60, 1)
    dossier = ICI.parents[1] / 'godot' / 'personnages' / 'sloane'
    dossier.mkdir(parents=True, exist_ok=True)
    face.resize((round(face.width * 512 / face.height), 512), Image.LANCZOS).save(dossier / 'sloane.webp', quality=92, method=6)

    bras = sur_blanc(source('bras'))
    bras.resize((round(bras.width * 512 / bras.height), 512), Image.LANCZOS).save(dossier / 'bras.webp', quality=92, method=6)

    abel = sur_blanc(source('abel'))
    abel = abel.resize((644, round(abel.height * 644 / abel.width)), Image.LANCZOS)
    abel.save(ICI.parents[1] / 'godot' / 'assets' / 'marchands' / 'abel.webp', quality=92, method=6)

    # Repris des kits déjà peints : la table d'essais, le ciel de nuit et le sol (assombri).
    canyon = ICI.parent / 'kit-canyon'
    shutil.copy(canyon / 'table_essais.png', ICI / 'table_essais.png')
    pieces['table-essais'] = json.loads((canyon / 'kit.json').read_text('utf8'))['pieces']['table-essais']
    Image.open(ICI.parent / 'kit-saloon' / 'ciel-nuit-violette.png').save(ICI / 'ciel-nuit.png')
    dalle = source('sol').resize((1024, 1024), Image.LANCZOS)
    ImageEnhance.Brightness(ImageEnhance.Contrast(dalle).enhance(.8)).enhance(.75).save(ICI / 'dalle.png')

    kit = {
        'id': 'citadelle', 'nom': 'La Citadelle',
        'camera': {'hauteur': 5.85, 'focale': 730, 'horizon': 262},
        'ambiances': {
            'nuit': {'ciel': 'ciel-nuit.png', 'brume': [108, 62, 160], 'cible': 'tout', 'teinte': [.92, .82, 1.4], 'force': .6, 'lampes': 1.0},
        },
        'sols': {'dalle': {'image': 'dalle.png', 'metres': 5}},
        'pieces': pieces,
    }
    (ICI / 'kit.json').write_text(json.dumps(kit, ensure_ascii=False, indent=1) + '\n', 'utf8')


if __name__ == '__main__':
    main()
