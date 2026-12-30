"""Kit « Le relais » (arc 5), peint avec Gamma : détourage, images du kit, Baron, Jonas et kit.json.
usage : python kit-relais/gamma_relais.py   (numpy, Pillow, scipy)
Entrées : sources/*-gamma.jpg ; abris, transfo, sol et ciel repris du kit de la Citadelle."""
import json
import shutil
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

ICI = Path(__file__).resolve().parent
JEU = ICI.parents[1] / 'godot'
CITADELLE = ICI.parent / 'kit-citadelle'
for dossier in ('kit-citadelle', 'kit-saloon', 'kit-canyon'):
    sys.path.insert(0, str(ICI.parent / dossier))
from gamma_citadelle import part, sur_blanc  # noqa: E402
from gamma_canyon import fendu, large, raccorde, rogne, teinte  # noqa: E402


def source(nom):
    return Image.open(ICI / 'sources' / f'{nom}-gamma.jpg').convert('RGB')


def detoure(image, trou=150):
    """Fond blanc retiré : ce qui touche le bord, et les jours enclos (pieds, treillis) de `trou` px et plus."""
    a = np.asarray(image.convert('RGB'))
    marques, nombre = ndimage.label(a.min(axis=2) > 234)
    aires = np.bincount(marques.ravel(), minlength=nombre + 1)
    fond = aires >= trou
    fond[np.unique(np.concatenate([marques[0], marques[-1], marques[:, 0], marques[:, -1]]))] = True
    fond[0] = False
    plein = ndimage.binary_erosion(~fond[marques])
    alpha = Image.fromarray((plein * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(.6))
    sortie = image.convert('RGB')
    sortie.putalpha(alpha)
    return sortie.crop(alpha.point(lambda v: 255 if v > 24 else 0).getbbox())


def figures(image, noms):
    """Découpe une planche : un nom par sujet, de gauche à droite (les plus grands morceaux font foi)."""
    pixels = np.asarray(image)
    marques, nombre = ndimage.label(pixels[:, :, 3] > 40, structure=np.ones((3, 3)))
    aires = np.bincount(marques.ravel())
    aires[0] = 0
    boites = ndimage.find_objects(marques)
    milieu = lambda i: (boites[i - 1][1].start + boites[i - 1][1].stop) / 2
    grands = sorted(np.argsort(aires)[::-1][:len(noms)], key=milieu)
    chez = np.zeros(nombre + 1, np.int32)
    for i in range(1, nombre + 1):
        chez[i] = 1 + min(range(len(grands)), key=lambda k: abs(milieu(i) - milieu(grands[k])))
    sorties = {}
    for k, nom in enumerate(noms):
        morceau = pixels.copy()
        morceau[:, :, 3][chez[marques] != k + 1] = 0
        sorties[nom] = rogne(Image.fromarray(morceau))
    return sorties


def reduit(image, facteur):
    return image.resize((max(1, round(image.width * facteur)), max(1, round(image.height * facteur))), Image.LANCZOS)


def webp(image, chemin):
    chemin.parent.mkdir(parents=True, exist_ok=True)
    image.save(chemin, quality=92, method=6)


def referme(ouvert, armure):
    """Phase 2, poitrine close : le torse de la pose en armure posé sur la pose ouverte (chapeaux alignés)."""
    def chapeau(image):
        colonnes = np.nonzero(np.asarray(image)[:12, :, 3] > 40)[1]
        return int(colonnes.mean())
    cx, ax = chapeau(ouvert), chapeau(armure)
    h = ouvert.height
    rx, ry, cy = round(h * .085), round(h * .085), round(h * .30)
    torse = armure.crop((ax - rx, cy - ry, ax + rx, cy + ry))
    masque = Image.new('L', torse.size, 0)
    ImageDraw.Draw(masque).ellipse((4, 4, torse.width - 5, torse.height - 5), fill=255)
    masque = Image.fromarray(np.minimum(np.asarray(masque.filter(ImageFilter.GaussianBlur(3))), np.asarray(torse)[:, :, 3]))
    sortie = ouvert.copy()
    sortie.paste(torse, (cx - rx, cy - ry), masque)
    return sortie


def baron():
    """Les images du Baron : à l'échelle de sa planche (512 px debout), pieds en bas."""
    for planche, noms in (('baron-etats', ('armure', 'ouvert', 'nu')), ('baron-poses', ('vise', 'frappe', 'tend', 'vanne'))):
        decoupes = figures(detoure(source(planche), trou=10**8), noms)
        debout = decoupes[noms[0]]
        if 'ouvert' in decoupes:
            decoupes['ferme'] = referme(decoupes['ouvert'], decoupes['armure'])
        for nom, figure in decoupes.items():
            webp(reduit(figure, 512 / debout.height), JEU / 'personnages' / 'baron' / f'{nom}.webp')


def main():
    pieces = {}

    def ecrit(image, nom, haut):
        fichier = nom.replace('-', '_') + '.png'
        reduit(image, haut / image.height).save(ICI / fichier)
        return fichier

    def dresse(nom, image, hauteur, haut=500, **plus):
        fichier = ecrit(image, nom, haut)
        pieces[nom] = {'type': 'dresse', 'image': fichier, 'largeur': round(hauteur * image.width / image.height, 2), 'hauteur': hauteur, **plus}

    def debris(nom, image, hauteur, haut):
        fichier = ecrit(image, f'{nom}-debris', haut)
        return {'image': fichier, 'largeur': round(hauteur * image.width / image.height, 2), 'hauteur': hauteur}

    # Citerne, batterie et volant : on tire dessus, ils changent d'image.
    objets = figures(detoure(source('objets')), ('citerne', 'crevee', 'batterie', 'morte', 'volant'))
    dresse('citerne', objets['citerne'], 3.2, haut=560, couvert='caisse')
    pieces['citerne']['etats'] = {'abime': 'citerne.png', 'debris': debris('citerne', objets['crevee'], 3.2, 560)}
    dresse('batterie', objets['batterie'], 2.2, haut=460, couvert='caisse')
    pieces['batterie']['etats'] = {'abime': 'batterie.png', 'debris': debris('batterie', objets['morte'], 2.2, 460)}
    dresse('volant', objets['volant'], 1.8, haut=380, couvert='caisse')

    # La tombe de June : intacte, renversée, puis ce qu'il en reste.
    tombe = detoure(source('tombe'))
    intacte, abimee, reste = part(tombe, 0, 0, .29, .52), part(tombe, .30, 0, .50, .52), part(tombe, .26, .63, .49, 1)
    dresse('tombe', intacte, 1.5, haut=360, couvert='caisse')
    pieces['tombe']['etats'] = {'abime': ecrit(abimee, 'tombe-abime', 360), 'debris': debris('tombe', reste, .8, 200)}
    dresse('ruine', part(tombe, .505, 0, 1, 1), 6.0, haut=620)

    # Mur du relais et parapet du toit : répétés tous les `module` mètres.
    relais, toit = source('relais'), source('toit')
    for nom, image, hauteur, largeur in (('mur-relais', relais.crop((0, 0, relais.width, round(relais.height * .385))), 6, 4),
                                         ('parapet', toit.crop((0, 0, toit.width, round(toit.height * .385))), 2.2, .8)):
        mur = raccorde(large(rogne(detoure(image))))
        fichier = nom.replace('-', '_') + '.png'
        mur.resize((1200, round(1200 * hauteur / 12)), Image.LANCZOS).save(ICI / fichier)
        pieces[nom] = {'type': 'volume', 'ancre': 'face', 'cote': fichier, 'module': 12, 'largeur': largeur, 'hauteur': hauteur,
                       'bout': [fichier, 0, 0, .34, 1]}
    bas = lambda image: rogne(detoure(image.crop((0, round(image.height * .41), image.width, image.height))))
    dresse('porte-relais', bas(relais), 15, haut=900, lampes=[[-3.2, 5.0], [3.2, 5.0]])
    dresse('vanne-maitresse', bas(toit), 8, haut=640, lampes=[[-2.0, 2.0], [2.0, 2.0]])

    # Repris de la Citadelle : abris, transformateur, sol et ciel.
    citadelle = json.loads((CITADELLE / 'kit.json').read_text('utf8'))['pieces']
    for nom in ('sacs', 'caisse-fer', 'bloc-beton', 'transfo'):
        pieces[nom] = citadelle[nom]
        etats = pieces[nom]['etats']
        for fichier in {pieces[nom]['image'], etats['abime'], etats['debris']['image']}:
            shutil.copy(CITADELLE / fichier, ICI / fichier)
    Image.open(CITADELLE / 'ciel-nuit.png').save(ICI / 'ciel-nuit.png')
    Image.open(CITADELLE / 'dalle.png').convert('RGB').save(ICI / 'dalle.png')

    baron()
    # Les feux au sol, quatre dessins.
    feux = source('feux')
    feux = feux.crop((0, 0, feux.width, round(feux.height * .85)))
    for k in range(4):
        flamme = sur_blanc(feux.crop((round(feux.width * k / 4), 0, round(feux.width * (k + 1) / 4), feux.height)))
        webp(reduit(flamme, 256 / flamme.height), JEU / 'assets' / 'arc5' / f'feu{k}.webp')
    jonas = detoure(source('jonas'), trou=400)
    webp(reduit(jonas, 420 / jonas.height), JEU / 'assets' / 'arc5' / 'jonas.webp')

    kit = {
        'id': 'relais', 'nom': 'Le relais',
        'camera': {'hauteur': 5.85, 'focale': 730, 'horizon': 262},
        'ambiances': {
            'nuit': {'ciel': 'ciel-nuit.png', 'brume': [120, 60, 140], 'cible': 'tout', 'teinte': [1.0, .84, 1.3], 'force': .55, 'lampes': 1.0},
        },
        'sols': {'dalle': {'image': 'dalle.png', 'metres': 5}},
        'pieces': pieces,
    }
    (ICI / 'kit.json').write_text(json.dumps(kit, ensure_ascii=False, indent=1) + '\n', 'utf8')


if __name__ == '__main__':
    main()
