"""Découpe le bandit, vu de face, en pièces pour la scène Bandit.tscn.

    python art/bandit.py assets/syndicate.webp assets/syndicate_n.webp personnages/bandit

Contours en millièmes de case. Case 0 : au repos ; case 8 : en joue, d'où viennent
le buste, le poing armé et la botte à la semelle visible.
"""
import sys
from pathlib import Path

import numpy as np

from pieces import N, U, cut, figure, mask, pack, tidy

# De l'avant vers l'arrière : un pixel revient à la première pièce qui le contient.
# contour visible, puis zones à compléter sous les autres pièces.
PIECES = [
    ('fore_l', [(232, 398), (300, 395), (362, 412), (362, 470), (310, 520), (312, 640), (250, 652), (228, 775), (172, 775), (188, 690), (203, 560), (232, 480)],
     [[(262, 350), (345, 350), (350, 415), (250, 410)]]),
    ('head', [(355, 5), (645, 5), (645, 135), (590, 150), (572, 178), (540, 200), (500, 208), (462, 195), (440, 172), (425, 150), (355, 135)], []),
    ('scarf', [(600, 165), (890, 165), (890, 425), (840, 425), (745, 330), (725, 270), (660, 232), (612, 222)], [[(585, 180), (650, 185), (650, 235), (590, 232)]]),
    ('upper_l', [(285, 290), (325, 225), (372, 205), (402, 235), (400, 320), (372, 392), (345, 430), (235, 418), (240, 370)], [[(365, 215), (420, 240), (410, 330), (372, 392)]]),
    ('torso', [(375, 160), (392, 190), (645, 150), (645, 225), (705, 290), (730, 385), (690, 412), (640, 412), (628, 512), (560, 522), (505, 482), (455, 508), (402, 565),
               (390, 652), (330, 652), (325, 480), (365, 470), (368, 398), (380, 300)],
     [[(330, 235), (400, 210), (410, 420), (362, 420)], [(430, 140), (585, 140), (600, 240), (430, 240)]]),
    ('fore_r', [(608, 400), (702, 405), (722, 520), (716, 608), (638, 608), (625, 560), (638, 470)], [[(632, 340), (700, 340), (702, 430), (632, 430)]]),
    ('foot_l', [(250, 980), (420, 980), (414, 872), (318, 872), (255, 930)], []),
    ('foot_r', [(555, 872), (662, 872), (730, 930), (730, 980), (555, 980)], []),
    ('shin_l', [(330, 700), (458, 700), (452, 800), (415, 812), (412, 908), (298, 908), (328, 800), (318, 765)], [[(325, 860), (408, 860), (405, 903), (322, 903)]]),
    ('shin_r', [(530, 700), (668, 700), (662, 790), (658, 908), (563, 908), (562, 812), (528, 800)], [[(572, 860), (652, 860), (656, 903), (574, 903)]]),
    ('thigh_l', [(385, 560), (400, 500), (505, 470), (510, 560), (475, 640), (458, 718), (345, 718), (352, 652), (390, 645)],
     [[(405, 430), (505, 430), (505, 520), (400, 520)], [(365, 680), (446, 680), (440, 728), (366, 728)]]),
    ('thigh_r', [(500, 470), (630, 500), (640, 600), (645, 718), (538, 718), (530, 640), (503, 560)],
     [[(505, 430), (622, 430), (628, 520), (505, 520)], [(552, 680), (638, 680), (638, 728), (554, 728)]]),
]
# Case, contour, zones à compléter, décalage.
OTHERS = {
    'fire_body': (8, [(392, 165), (455, 150), (600, 160), (640, 175), (655, 232), (700, 290), (706, 395), (690, 432), (664, 440), (662, 560), (620, 520), (560, 465), (500, 478),
                      (455, 500), (415, 560), (408, 625), (350, 625), (348, 470), (366, 400), (335, 350), (400, 325), (424, 290), (422, 215), (396, 190)],
                  [[(352, 215), (425, 190), (430, 330), (345, 345)]], (-17, 4)),
    'aim_gun': (8, [(262, 80), (345, 80), (396, 185), (422, 215), (424, 290), (400, 325), (340, 350), (275, 300), (275, 230), (300, 195), (262, 140)], [], (-17, 4)),
    # Le revolver seul, qui lui échappe à la chute.
    'gun': (0, [(208, 556), (262, 556), (266, 600), (258, 640), (240, 655), (226, 768), (178, 768), (186, 700), (204, 610)], [], (0, 0)),
    'up': (8, [(496, 800), (660, 800), (664, 925), (630, 985), (500, 985), (500, 925)], [], (0, 0)),
}
# Dos de la cape, que cachaient le corps et les jambes.
BACK = [(400, 400), (640, 400), (690, 560), (680, 800), (640, 825), (600, 795), (560, 822), (500, 790), (440, 825), (400, 795), (360, 820), (328, 790), (335, 640), (395, 560)]
K = U / 1000


def scaled(shape):
    return [scaled(p) if isinstance(p, list) else (p[0] * K, p[1] * K) for p in shape]


def cape(art, hidden):
    rgb, relief, alpha, _, _ = art
    hole = np.clip(hidden * 1.5, 0, 1)
    rows, cols = np.mgrid[0:N, 0:N] / N
    fold = .75 + .25 * np.sin(cols * 58 + 1.5 * np.sin(rows * 7)) * np.clip(rows - .45, 0, .4) / .4
    dark = np.array([58, 17, 21], np.float32) * (fold * (.35 + .65 * np.clip(rows - .4, 0, .4) / .4))[..., None]
    full = (alpha * (1 - hole) + mask(scaled(BACK)) * hole) * np.clip((rows - .40) * 60, 0, 1)
    flat = np.full((N, N, 3), (128, 128, 255), np.float32)
    return rgb * (1 - hole[..., None]) + dark * hole[..., None], full, np.where(hole[..., None] > .5, flat, relief)


def main():
    out = Path(sys.argv[3])
    out.mkdir(parents=True, exist_ok=True)
    rest = figure(0)
    left = np.ones((N, N), np.float32)
    done = {}
    for name, shape, under in PIECES:
        shape = mask(scaled(shape))
        done[name] = cut(rest, shape * left, scaled(under))
        left = left * (1 - shape)
    done['cape'] = cape(rest, 1 - left)
    shift = dict.fromkeys(done, (0, 0))
    for name, (cell, shape, under, move) in OTHERS.items():
        done[name] = cut(figure(cell), scaled(shape), scaled(under))
        shift[name] = (move[0] * K, move[1] * K)
    done = {name: tidy(piece) for name, piece in done.items()}
    pack(done, list(done), shift, out, 1000)


main()
