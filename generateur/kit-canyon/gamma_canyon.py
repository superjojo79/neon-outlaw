"""Kit « Le Canyon de verre » (arc 3), peint avec Gamma : détourage, images du kit et kit.json.
usage : python kit-canyon/gamma_canyon.py   (numpy, Pillow, scipy)
Ce script écrit tout le dossier : sources/*-gamma.jpg est la seule entrée."""
import json
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter
from scipy import ndimage

ICI = Path(__file__).resolve().parent
sys.path.insert(0, str(ICI.parent / 'kit-saloon'))
from gemini_camp import INK, debris, detoure  # noqa: E402


def source(nom):
    return Image.open(ICI / 'sources' / f'{nom}-gamma.jpg').convert('RGB')


def rogne(image):
    return image.crop(image.getchannel('A').point(lambda v: 255 if v > 24 else 0).getbbox())


def objets(nom, nombre, coupes=()):
    "les objets d'une planche, de gauche à droite : coupée aux plus larges bandes vides"
    image = detoure(source(nom))
    colonnes = (np.asarray(image.getchannel('A')) > 128).sum(axis=0) > 2
    marques, n = ndimage.label(~colonnes)
    trous = [s[0] for s in ndimage.find_objects(marques) if s[0].start > 0 and s[0].stop < len(colonnes)]
    coupes = [round(c * image.width) for c in coupes] or sorted((t.start + t.stop) // 2 for t in sorted(trous, key=lambda t: t.start - t.stop)[:nombre - 1])
    bords = [0, *coupes, image.width]
    return [rogne(image.crop((a, 0, b, image.height))) for a, b in zip(bords, bords[1:])]


def ecrit(image, nom, haut=None, large=None):
    w, h = (large, round(large * image.height / image.width)) if large else (round(haut * image.width / image.height), haut)
    image.resize((w, h), Image.LANCZOS).save(ICI / f'{nom}.png')
    return w / h


def miroir(image):
    "raccordable sans couture : la moitié centrale suivie de son reflet"
    moitie = image.crop((image.width // 4, 0, image.width * 3 // 4, image.height))
    double = Image.new('RGBA', (moitie.width * 2, moitie.height))
    double.paste(moitie, (0, 0))
    double.paste(moitie.transpose(Image.FLIP_LEFT_RIGHT), (moitie.width, 0))
    return double


def raccorde(image, part=.14):
    "raccordable sans symétrie visible : la queue de l'image est fondue sur sa tête"
    a = np.asarray(image).astype(np.float32)
    a[..., :3] *= a[..., 3:] / 255          # prémultiplié, sinon le vert du fond bave sur la crête
    n = int(a.shape[1] * part)
    poids = np.linspace(0, 1, n)[None, :, None]
    tete = a[:, :n] * poids + a[:, -n:] * (1 - poids)
    a = np.concatenate([tete, a[:, n:-n]], axis=1)
    a[..., :3] *= 255 / np.maximum(a[..., 3:], 1)
    return Image.fromarray(a.clip(0, 255).astype(np.uint8), 'RGBA')


def large(image, part=.72):
    "le mur est vu en enfilade : des reliefs plus larges ne se tassent pas en planches"
    image = rogne(image)
    image.putalpha(image.getchannel('A').filter(ImageFilter.MinFilter(5)))
    n = int(image.width * part)
    return image.crop(((image.width - n) // 2, 0, (image.width + n) // 2, image.height))


def teinte(image, facteurs):
    a = np.asarray(image).astype(np.float32)
    a[..., :3] *= facteurs
    return Image.fromarray(a.clip(0, 255).astype(np.uint8), 'RGBA')


def fendu(image, graine):
    "rocher et wagonnet entamés : fêlures et éclats sombres, sans toucher au contour"
    r = random.Random(graine)
    w, h = image.size
    trait = Image.new('RGBA', image.size)
    d = ImageDraw.Draw(trait)
    for x, y in ((.3, .34), (.68, .58), (.44, .76)):
        x, y = x * w, y * h
        for _ in range(5):
            points = [(x, y)]
            for i in range(4):
                u, v = points[-1]
                points.append((u + r.uniform(-.09, .09) * w, v + r.uniform(-.09, .09) * h))
            d.line(points, fill=INK, width=max(3, w // 110), joint='curve')
            d.line([(u + 2, v + 2) for u, v in points], fill=(255, 214, 170, 255), width=1)
        R = .025 * w
        d.polygon([(x + r.uniform(-R, R), y - R), (x + R, y), (x, y + R), (x - R, y + r.uniform(-R, R))], fill=(30, 16, 14, 255))
    sortie = image.copy()
    sortie.paste(trait, (0, 0), Image.composite(trait.getchannel('A'), Image.new('L', image.size), image.getchannel('A')))
    return sortie


def dechire(image, graine, part=.055):
    "bords de la planche tranchés net (haut et côtés) : une cassure de roche à la place"
    r = random.Random(graine)
    w, h = image.size
    pas = max(8, w // 28)

    def dents(longueur):
        return [(t, r.uniform(.15, 1)) for t in [*range(0, longueur, pas), longueur]]

    masque = Image.new('L', image.size, 0)
    contour = [(t, k * part * h) for t, k in dents(w)]
    contour += [(w - k * part * w, t) for t, k in dents(h)]
    contour += [(w, h), (0, h)]
    contour += [(k * part * w, t) for t, k in reversed(dents(h))]
    ImageDraw.Draw(masque).polygon(contour, fill=255)
    alpha = Image.composite(image.getchannel('A'), Image.new('L', image.size), masque)
    trait = alpha.point(lambda v: 255 if v > 128 else 0)
    bord = Image.fromarray(np.asarray(trait) - np.asarray(trait.filter(ImageFilter.MinFilter(7))))
    sortie = image.copy()
    sortie.paste(Image.new('RGBA', image.size, INK), (0, 0), bord)
    sortie.putalpha(alpha)
    return rogne(sortie)


def ciel(nom, fichier):
    "1080 x 1225 : le paysage posé sur l'horizon, le haut du ciel prolongé"
    image = source(nom)
    image = image.resize((round(image.width * 960 / image.height), 960), Image.LANCZOS)
    image = image.crop(((image.width - 1080) // 2, 0, (image.width + 1080) // 2, 960))
    haut = np.asarray(image.crop((0, 0, 1080, 4))).astype(np.float32).mean(axis=(0, 1))
    a = np.full((1225, 1080, 3), haut)
    a[265:] = np.asarray(image)
    fondu = np.linspace(0, 1, 320)[:, None, None]
    a[265:585] = haut * (1 - fondu) + a[265:585] * fondu
    Image.fromarray(a.astype(np.uint8)).save(ICI / fichier)


def sol():
    "raccordable (fondu avec lui-même décalé) et assourdi : les balles et les ennemis priment"
    a = np.asarray(source('roche').resize((1024, 1024), Image.LANCZOS)).astype(np.float32)
    for axe in (0, 1):
        poids = np.clip((np.abs(np.linspace(-1, 1, 1024)) - .6) / .4, 0, 1)
        poids = poids[:, None, None] if axe == 0 else poids[None, :, None]
        a = a * (1 - poids) + np.roll(a, 512, axis=axe) * poids
    image = ImageEnhance.Contrast(ImageEnhance.Color(Image.fromarray(a.astype(np.uint8))).enhance(.8)).enhance(.8)
    ImageEnhance.Brightness(image).enhance(.82).save(ICI / 'roche.png')


def main():
    pieces = {}

    def dresse(nom, image, largeur=None, hauteur=None, haut=500, **plus):
        r = ecrit(image, nom.replace('-', '_'), haut=haut)
        largeur = largeur or round(hauteur * r, 2)
        hauteur = hauteur or round(largeur / r, 2)
        pieces[nom] = {'type': 'dresse', 'image': f'{nom.replace("-", "_")}.png', 'largeur': largeur, 'hauteur': hauteur, **plus}

    # La paroi de verre : les trois états sur la même toile que l'intacte, pieds alignés.
    intacte, fendue, brisee = objets('paroi', 3, (.335, .65))
    toile = intacte.size
    for image, nom in ((intacte, 'paroi_verre'), (fendue, 'paroi_verre_abime')):
        fond = Image.new('RGBA', toile)
        image = image.resize((round(image.width * toile[1] / image.height), toile[1]), Image.LANCZOS)
        fond.alpha_composite(image.crop((0, 0, min(image.width, toile[0]), toile[1])), (max(0, (toile[0] - image.width) // 2), 0))
        ecrit(fond, nom, haut=560)
    r = ecrit(brisee, 'paroi_verre_debris', large=420)
    pieces['paroi-verre'] = {'type': 'dresse', 'image': 'paroi_verre.png', 'largeur': 1.15, 'hauteur': 1.8, 'couvert': 'caisse',
                             'etats': {'abime': 'paroi_verre_abime.png', 'debris': {'image': 'paroi_verre_debris.png', 'largeur': 1.45, 'hauteur': round(1.45 / r, 2)}}}

    for (nom, image), graine in zip(zip(('abri-roche', 'wagonnet'), objets('abris', 2)), (50, 60)):
        fichier = nom.replace('-', '_')
        dresse(nom, image, largeur=1.2, hauteur=1.2, haut=360, couvert='caisse')
        image = image.resize((360, 360), Image.LANCZOS)
        fendu(image, graine).save(ICI / f'{fichier}_abime.png')
        debris(image, graine + 1).save(ICI / f'{fichier}_debris.png')
        pieces[nom]['etats'] = {'abime': f'{fichier}_abime.png', 'debris': {'image': f'{fichier}_debris.png', 'largeur': 1.6, 'hauteur': 0.55}}

    # Falaises et paroi de mine : volumes de côté, répétés tous les `module` mètres.
    b = detoure(source('falaise-b'))
    for nom, image in (('falaise-a', detoure(source('falaise-a'))), ('falaise-b', teinte(b, (.92, .86, .84))), ('falaise-c', teinte(b.transpose(Image.FLIP_LEFT_RIGHT), (.86, .6, .56)))):
        fichier = nom.replace('-', '_') + '.png'
        raccorde(large(image)).resize((1000, 700), Image.LANCZOS).save(ICI / fichier)
        pieces[nom] = {'type': 'volume', 'ancre': 'face', 'cote': fichier, 'module': 10, 'largeur': 6, 'hauteur': 7, 'bout': [fichier, 0, 0, .5, 1]}
    miroir(source('paroi-mine').convert('RGBA')).resize((1024, 896), Image.LANCZOS).save(ICI / 'paroi_mine.png')
    pieces['paroi-mine'] = {'type': 'volume', 'ancre': 'face', 'cote': 'paroi_mine.png', 'module': 8, 'largeur': 5, 'hauteur': 7,
                            'bout': ['paroi_mine.png', 0, 0, .5, 1]}

    dresse('entree-mine', rogne(detoure(source('mine'))), largeur=7, hauteur=7, haut=760, lampes=[[-1.45, 3.1], [1.5, 3.1]])
    dresse('chevalement', rogne(detoure(source('chevalement'))), hauteur=12, haut=1000, lampes=[[1.45, 2.3]])
    table, drone = objets('table-drone', 2)
    dresse('table-essais', table, largeur=2.0, haut=300)
    dresse('drone', drone, largeur=1.2, haut=200, base=2.0)
    roc, event = objets('perchoir-event', 2)
    dresse('rocher-perche', roc, largeur=2.0, hauteur=2.2, haut=480)
    ecrit(event, 'event_vapeur', haut=180)
    pieces['event-vapeur'] = {'type': 'plat', 'image': 'event_vapeur.png', 'largeur': 1.4, 'hauteur': 0, 'profondeur': 0.9}
    dresse('etai', rogne(detoure(source('etai'))), largeur=6.5, hauteur=4.5, haut=680, lampes=[[0.0, 3.2]])
    for nom, image in zip(('mineuse', 'mineur'), objets('civils', 2)):
        dresse(nom, image, hauteur=1.8, haut=440)

    # Les repères : une grande pièce par lieu, au fond ou hors du couloir.
    dresse('porte-verre', dechire(rogne(detoure(source('porte-verre'))), 31), hauteur=13, haut=900)
    dresse('aiguille-nid', rogne(detoure(source('aiguille'))), hauteur=16, haut=1000)
    dresse('maison-mineurs', dechire(rogne(detoure(source('maison'))), 32), largeur=8, haut=520, lampes=[[-1.6, 1.3], [1.4, 2.0]])
    dresse('citerne-seche', rogne(detoure(source('citerne'))), hauteur=7, haut=620, lampes=[[2.4, 2.3]])

    # Le baril de poudre, fait par le fil de l'arc 3 : images déjà dans le dossier.
    pieces['baril'] = {'type': 'dresse', 'image': 'baril.png', 'largeur': 0.75, 'hauteur': 1.0, 'couvert': 'caisse',
                       'etats': {'abime': 'baril_abime.png', 'debris': {'image': 'baril_debris.png', 'largeur': 1.2, 'hauteur': 0.41}}}

    ciel('ciel-jour', 'ciel-jour-ambre.png')
    ciel('ciel-soir', 'ciel-crepuscule-violet.png')
    Image.open(ICI.parent / 'kit-saloon' / 'ciel-nuit-violette.png').save(ICI / 'ciel-nuit.png')
    mine = np.asarray(source('paroi-mine').resize((1080, 1225), Image.LANCZOS)).astype(np.float32)
    Image.fromarray((mine * np.linspace(.12, .45, 1225)[:, None, None]).astype(np.uint8)).save(ICI / 'ciel-mine.png')
    sol()

    def ambiance(fichier, brume, force, lampes, couleur=(1, 1, 1)):
        return {'ciel': fichier, 'brume': list(brume), 'cible': 'tout', 'teinte': list(couleur), 'force': force, 'lampes': lampes}

    kit = {
        'id': 'canyon', 'nom': 'Le Canyon de verre',
        'camera': {'hauteur': 5.85, 'focale': 730, 'horizon': 262},
        'ambiances': {
            'jour-ambre': ambiance('ciel-jour-ambre.png', (232, 168, 108), 0, .3),
            'crepuscule-violet': ambiance('ciel-crepuscule-violet.png', (122, 68, 138), .55, .8, (1.05, .86, 1.22)),
            'nuit': ambiance('ciel-nuit.png', (116, 72, 170), .75, 1.0, (.86, .78, 1.5)),
            'mine': ambiance('ciel-mine.png', (44, 26, 40), .45, 1.0, (.92, .8, 1.02)),
        },
        'sols': {'roche': {'image': 'roche.png', 'metres': 5}},
        'pieces': pieces,
    }
    (ICI / 'kit.json').write_text(json.dumps(kit, ensure_ascii=False, indent=1) + '\n', 'utf8')


if __name__ == '__main__':
    main()
