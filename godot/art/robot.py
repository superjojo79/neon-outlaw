"""Découpe le robot en pièces pour la scène Robot.tscn.

    python art/robot.py assets/syndicate.webp assets/syndicate_n.webp personnages/robot

Contours en millièmes de case. Son canon n'est dessiné que de face : celui-ci est
fait du tuyau de son épaule, retourné, agrandi et bleui.
"""
import sys
from pathlib import Path

import numpy as np
from scipy import ndimage

from pieces import N, U, cut, figure, mask, pack, tidy

K = U / 1000
# De l'avant vers l'arrière : un pixel revient à la première pièce qui le contient.
PIECES = [
    ('fore_l', [(65, 500), (80, 420), (140, 370), (180, 385), (240, 430), (282, 440), (274, 560), (255, 600), (266, 670), (200, 716), (95, 704), (100, 612), (65, 585)], [[(200, 350), (258, 350), (252, 460), (188, 445)]]),
    ('fore_r', [(722, 445), (770, 430), (815, 385), (860, 370), (905, 405), (946, 520), (938, 595), (912, 612), (912, 704), (830, 718), (752, 692), (765, 620), (738, 560)], [[(755, 350), (812, 350), (824, 445), (760, 460)]]),
    ('head', [(430, 40), (592, 40), (588, 150), (572, 205), (445, 205), (426, 150)], []),
    ('upper_l', [(186, 288), (306, 306), (302, 385), (278, 445), (240, 430), (180, 385), (165, 345), (165, 300)], [[(215, 215), (300, 215), (300, 315), (205, 300)]]),
    ('upper_r', [(700, 312), (822, 296), (828, 385), (770, 430), (728, 445), (700, 390)], [[(712, 215), (795, 215), (805, 300), (712, 315)]]),
    ('torso', [(285, 90), (328, 15), (422, 15), (440, 180), (445, 205), (572, 205), (590, 150), (592, 15), (712, 15), (745, 95), (750, 165), (842, 285), (822, 296), (700, 312), (700, 390), (728, 445),
               (722, 508), (632, 512), (558, 520), (556, 630), (468, 630), (455, 520), (392, 512), (285, 512), (278, 440), (302, 385), (306, 306), (186, 288), (150, 250), (250, 155)],
     [[(445, 140), (572, 140), (575, 225), (440, 225)]]),
    ('thigh_l', [(292, 610), (322, 510), (392, 505), (468, 520), (468, 610), (425, 668), (385, 645), (305, 645)], [[(335, 430), (460, 430), (460, 530), (325, 530)]]),
    ('thigh_r', [(545, 520), (632, 505), (692, 512), (716, 625), (700, 660), (640, 655), (585, 672), (545, 610)], [[(552, 430), (675, 430), (685, 530), (552, 530)]]),
    ('shin_l', [(236, 740), (285, 668), (305, 640), (370, 640), (425, 662), (444, 740), (460, 780), (444, 884), (395, 885), (330, 838), (262, 852), (216, 835)], [[(320, 580), (402, 580), (402, 690), (315, 690)]]),
    ('shin_r', [(585, 668), (640, 650), (716, 688), (744, 760), (750, 862), (690, 850), (600, 888), (560, 878), (556, 800), (538, 760)], [[(605, 590), (690, 590), (695, 700), (605, 700)]]),
    ('foot_l', [(185, 980), (196, 910), (235, 888), (262, 852), (330, 838), (395, 885), (428, 885), (432, 980)], [[(280, 800), (398, 800), (398, 880), (280, 880)]]),
    ('foot_r', [(555, 980), (555, 880), (600, 888), (690, 850), (728, 885), (772, 910), (805, 980)], [[(598, 800), (715, 800), (715, 890), (598, 890)]]),
]


def scaled(shape):
    return [scaled(p) if isinstance(p, list) else (p[0] * K, p[1] * K) for p in shape]


def rods(piece, art, shape, under):
    """Vérins sombres là où l'articulation s'ouvre, au lieu d'une couleur étalée."""
    rgb, full, relief = piece
    seen = (shape * (art[2] > .5))[..., None]
    cols = np.mgrid[0:N, 0:N][1] * 1000 / N
    for poly in under:
        xs = [p[0] for p in poly]
        u = (cols - (min(xs) + max(xs)) / 2) / ((max(xs) - min(xs)) / 2)
        shine = np.clip(1 - u ** 2, 0, 1) * .7 + .9 * np.exp(-((u + .3) / .12) ** 2) + .25
        w = mask(scaled(poly))[..., None] * (1 - seen)
        rgb = rgb * (1 - w) + np.array([50, 40, 40], np.float32) * shine[..., None] * w
    return rgb.astype(np.float32), full, relief


def cannon(art):
    rgb, full, relief = cut(art, scaled([(338, 28), (406, 28), (406, 60), (400, 72), (404, 180), (344, 180), (346, 72), (338, 60)]), [])
    s, k = N / 1000, 1.3
    # sortie (180, 868) -> entrée (372, 28), haut en bas
    pull = lambda c: ndimage.affine_transform(c, (-1 / k, 1 / k), ((28 + 868 / k) * s, (372 - 180 / k) * s), order=1)
    grey = pull(rgb @ np.array([.3, .5, .2], np.float32))[..., None]
    paint = .35 * np.stack([pull(rgb[..., i]) for i in range(3)], -1) + .65 * grey * np.array([.82, .84, .94], np.float32)
    turned = np.stack([pull(relief[..., i]) for i in range(3)], -1)
    turned[..., 1] = 256 - turned[..., 1]
    return paint, pull(full), turned


def main():
    out = Path(sys.argv[3])
    out.mkdir(parents=True, exist_ok=True)
    rest = figure(1)
    left = np.ones((N, N), np.float32)
    done = {}
    for name, shape, under in PIECES:
        shape = mask(scaled(shape))
        done[name] = rods(cut(rest, shape * left, scaled(under)), rest, shape * left, under)
        left = left * (1 - shape)
    done['gun'] = cannon(rest)
    done = {name: tidy(piece) for name, piece in done.items()}
    pack(done, list(done), dict.fromkeys(done, (0, 0)), out, 1000)


main()
