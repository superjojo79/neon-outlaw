"""Découpe le Baron peint en pièces pour sa marche : un haut par posture, deux jeux de jambes.
usage : python art/baron_rig.py   (numpy, Pillow ; depuis godot/)
Écrit personnages/baron/rig.webp et view/baron_cuts.gd."""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ICI = Path(__file__).resolve().parents[1]
BARON = ICI / 'personnages' / 'baron'
UNIT = 512.0
HAUTS = ('armure', 'ferme', 'ouvert', 'nu', 'vise', 'frappe', 'tend', 'vanne')
JAMBES = {'arme': 'ferme', 'nu': 'nu'}
# Articulations en pixels de l'image debout (512 px), x compté depuis le milieu des pieds.
HANCHE, GENOU, CHEVILLE = (30, 262), (44, 364), (56, 462)


def image(nom):
    a = np.array(Image.open(BARON / f'{nom}.webp').convert('RGBA'))
    bas = a[-24:, :, 3] > 40
    xs = np.nonzero(bas)[1]
    milieu = a.shape[1] / 2
    cx = (xs[xs < milieu].mean() + xs[xs >= milieu].mean()) / 2
    return a, float(cx), a.shape[0] - 512      # décalage : les bras levés dépassent en haut


def masque(forme, taille):
    m = Image.new('L', (taille[1], taille[0]), 0)
    forme(ImageDraw.Draw(m))
    return np.asarray(m.filter(ImageFilter.GaussianBlur(1.2)), np.float32) / 255.0


def couper(a, m):
    b = a.copy()
    b[:, :, 3] = (a[:, :, 3] * m).astype(np.uint8)
    return b


def haut(nom):
    a, cx, dy = image(nom)
    def jambes(d):
        # Tout ce qui est sous le bassin, entre les deux mains.
        d.polygon([(cx - 78, dy + 292), (cx - 30, dy + 280), (cx, dy + 304), (cx + 30, dy + 280),
                   (cx + 78, dy + 292), (cx + 96, dy + 345), (cx + 110, dy + 513), (cx - 110, dy + 513), (cx - 96, dy + 345)], fill=255)
    sans = masque(jambes, a.shape[:2])
    if nom == 'vanne':  # le volant passe devant les cuisses
        sans *= 1.0 - masque(lambda d: d.ellipse((cx - 74, dy + 206, cx + 74, dy + 354), fill=255), a.shape[:2])
    return couper(a, 1.0 - sans), cx, dy


def jambe(a, cx, dy, sens, haut_y, bas_y):
    x0, x1 = (cx - 112, cx) if sens < 0 else (cx, cx + 112)
    def forme(d):
        if haut_y < 300:  # la cuisse : les mains, plus loin du milieu, n'en sont pas
            d.polygon([(cx, dy + haut_y), (cx + sens * 70, dy + haut_y), (cx + sens * 76, dy + 310),
                       (cx + sens * 100, dy + 330), (cx + sens * 100, dy + bas_y), (cx, dy + bas_y)], fill=255)
        else:
            d.rectangle((x0, dy + haut_y, x1 - 1, dy + bas_y), fill=255)
    return couper(a, masque(forme, a.shape[:2]))


def main():
    pieces = []
    for nom in HAUTS:
        a, cx, dy = haut(nom)
        pieces.append((f'{nom}/torso', a, cx, dy))
    for jeu, nom in JAMBES.items():
        a, cx, dy = image(nom)
        for cote, sens in (('l', -1), ('r', 1)):
            for piece, y0, y1 in (('thigh', 256, 378), ('shin', 350, 470), ('foot', 452, 513)):
                pieces.append((f'{jeu}/{piece}_{cote}', jambe(a, cx, dy, sens, y0, y1), cx, dy))
    large = 2048
    x, y, rang, places = 2, 2, 0, []
    for cle, a, cx, dy in pieces:
        im = Image.fromarray(a)
        boite = im.getchannel('A').point(lambda v: 255 if v > 8 else 0).getbbox()
        morceau = im.crop(boite)
        if x + morceau.width + 2 > large:
            x, y, rang = 2, y + rang + 4, 0
        places.append((cle, morceau, x, y, ((boite[0] - cx) * 1000 / UNIT + 500, (boite[1] - dy) * 1000 / UNIT)))
        x += morceau.width + 4
        rang = max(rang, morceau.height)
    planche = Image.new('RGBA', (large, y + rang + 2), (0, 0, 0, 0))
    lignes = []
    for cle, morceau, x, y, coin in places:
        planche.paste(morceau, (x, y))
        lignes.append(f'\t&"{cle}": [Rect2({x}, {y}, {morceau.width}, {morceau.height}), Vector2({coin[0]:.1f}, {coin[1]:.1f})],')
    planche.save(BARON / 'rig.webp', quality=92, method=6)
    millieme = lambda p, sens: f'Vector2({500 + sens * p[0] * 1000 / UNIT:.1f}, {p[1] * 1000 / UNIT:.1f})'
    joints = ', '.join(f'{n} = [{millieme(p, -1)}, {millieme(p, 1)}]' for n, p in (('hip', HANCHE), ('knee', GENOU), ('ankle', CHEVILLE)))
    (ICI / 'view' / 'baron_cuts.gd').write_text(
        'class_name BaronCuts\nextends RefCounted\n## Produit par art/baron_rig.py. Pièce : rectangle dans la planche, puis son coin en millièmes\n'
        '## de la hauteur du Baron debout (x compté autour de 500).\n\n'
        f'const JOINTS := {{{joints}}}\nconst PARTS := {{\n' + '\n'.join(lignes) + '\n}\n', 'utf8')


if __name__ == '__main__':
    main()
