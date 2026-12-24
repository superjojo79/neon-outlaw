"""Découpe l'enforcer en pièces pour la scène Enforcer.tscn.

    python art/enforcer.py assets/syndicate.webp assets/syndicate_n.webp personnages/enforcer

Contours en millièmes de case. Ce que le bouclier cache est la moitié gauche retournée ;
le pistolet, dessiné seulement de face, est celui du bandit, agrandi et noirci.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

from pieces import N, U, cut, figure, mask, pack, tidy

K = U / 1000
AXIS = 1025                # un point en x a son reflet en AXIS - x
SHIELD = [(552, 182), (592, 158), (780, 178), (862, 200), (895, 250), (895, 420), (884, 660), (878, 810), (845, 862), (580, 862), (530, 822), (534, 640), (535, 330), (552, 320)]
FORE = [(75, 510), (105, 370), (150, 318), (205, 326), (240, 350), (282, 385), (278, 465), (245, 520), (256, 590), (222, 645), (95, 645)]
UPPER = [(172, 256), (292, 299), (312, 292), (306, 350), (280, 384), (240, 350), (205, 326), (172, 322)]
HEAD = [(440, 5), (568, 5), (562, 95), (590, 118), (572, 160), (535, 190), (490, 186), (448, 152), (438, 100)]
TORSO = [(160, 75), (440, 75), (590, 75), (865, 75), (865, 250), (735, 299), (715, 292), (725, 384), (745, 392), (745, 500), (560, 492), (550, 575), (478, 575), (466, 492), (280, 500), (280, 392), (300, 384),
         (312, 292), (292, 299), (160, 256)]
FOOT = [(190, 975), (200, 900), (245, 852), (262, 836), (330, 820), (400, 838), (436, 880), (436, 975)]
SHIN = [(268, 612), (300, 604), (445, 604), (460, 700), (448, 780), (436, 880), (400, 838), (330, 820), (262, 836), (215, 875), (246, 730), (268, 690)]
THIGH = [(292, 484), (490, 478), (484, 600), (452, 645), (440, 606), (300, 604), (285, 600)]
BACK = [(262, 590), (300, 470), (725, 470), (765, 590), (700, 615), (640, 735), (600, 715), (560, 772), (520, 742), (485, 738), (470, 640), (380, 600), (300, 610)]
UNDER = {
    'fore_l': [[(180, 285), (262, 300), (262, 380), (165, 370)]],
    'upper_l': [[(215, 200), (320, 215), (315, 310), (205, 290)], [(180, 318), (290, 318), (262, 395), (170, 385)]],
    'torso': [[(440, 90), (590, 90), (580, 190), (450, 190)]],
    'foot': [[(268, 795), (412, 795), (418, 870), (262, 870)]],
    'shin': [[(320, 540), (440, 540), (440, 640), (315, 640)]],
    'thigh': [[(330, 420), (490, 420), (490, 510), (315, 510)]],
}


def scaled(shape):
    return [scaled(p) if isinstance(p, list) else (p[0] * K, p[1] * K) for p in shape]


def mirror(a):
    return np.roll(a[:, ::-1], int(round((AXIS - 1000) * N / 1000)), 1)


def flipped(art):
    out = [mirror(a) for a in art]
    out[1] = np.stack([256 - out[1][..., 0], out[1][..., 1], out[1][..., 2]], -1).astype(np.float32)
    return out


def pistol():
    """Le revolver du bandit, canon vers le bas, sous le poing."""
    rgb, alpha, relief = cut(figure(0), scaled([(206, 560), (262, 560), (266, 600), (258, 640), (240, 655), (228, 772), (176, 772), (186, 700), (204, 610)]), [])
    s = N / 1000
    k, (a, b), (p, q) = 1.25, (235, 575), (168, 585)
    pull = lambda c: ndimage.affine_transform(c, (1 / k, 1 / k), ((b - q / k) * s, (a - p / k) * s), order=1)
    grey = pull(rgb @ np.array([.3, .5, .2], np.float32))
    return np.stack([grey * .92, grey * .84, grey], -1), pull(alpha), np.stack([pull(relief[..., i]) for i in range(3)], -1)


def main():
    out = Path(sys.argv[3])
    out.mkdir(parents=True, exist_ok=True)
    rest = figure(3)
    other = flipped(rest)
    shield = mask(scaled(SHIELD))
    hid = ndimage.maximum_filter(shield, 9)
    body = []
    for a, b in zip(rest, other):
        w = hid if a.ndim == 2 else hid[..., None]
        body.append((a * (1 - w) + b * w).astype(np.float32))
    done = {'shield': cut(rest, shield, []), 'fore_l': cut(rest, scaled(FORE), scaled(UNDER['fore_l'])), 'upper_l': cut(rest, scaled(UPPER), scaled(UNDER['upper_l'])), 'head': cut(rest, scaled(HEAD), [])}
    done['torso'] = cut(body, mask(scaled(TORSO)) * (1 - mask(scaled(HEAD))), scaled(UNDER['torso']))
    for side, art in (('l', rest), ('r', other)):
        turn = (lambda s: s) if side == 'l' else (lambda s: [[(AXIS - x, y) for x, y in p] for p in s] if isinstance(s[0], list) else [(AXIS - x, y) for x, y in s])
        for name, shape in (('foot', FOOT), ('shin', SHIN), ('thigh', THIGH)):
            done[f'{name}_{side}'] = cut(art, scaled(turn(shape)), scaled(turn(UNDER[name])))
    rows = np.mgrid[0:N, 0:N][0] / N
    dark = np.array([40, 22, 36], np.float32) * (.5 + .5 * np.clip(rows - .5, 0, .3) / .3)[..., None]
    done['cape'] = dark, mask(scaled(BACK), 2), np.full((N, N, 3), (128, 128, 255), np.float32)
    done['gun'] = pistol()
    done = {name: tidy(piece) for name, piece in done.items()}
    pack(done, list(done), dict.fromkeys(done, (0, 0)), out, 1000)


main()
