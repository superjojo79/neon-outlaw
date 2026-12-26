"""Découpe le bandit de dos et de profil, et teint sa pose à terre.

    python art/bandit_tourne.py assets/syndicate.webp assets/syndicate_n.webp

Contours en pixels de la planche art/sources/bandit-planche.png. De dos, le dessin est retourné :
son revolver reste du même côté de l'image que de face, là où part la balle.
"""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

from pieces import N, U, cut, figure, mask, pack, tidy
from teinte import dye, keyed

RGB, ALPHA = keyed('art/sources/bandit-planche.png')
PARTS, _ = ndimage.label(ndimage.binary_dilation(ALPHA > .4, iterations=2))

# Vue : point dans le corps, décalage vers le canevas, retourné, point dans la cape, décalage de la cape,
# bas du chapeau, bas du foulard.
VIEWS = {
    'dos': [(190, 260), (123, -78), True, (520, 350), (-212, -90), 84, 0],
    'profil': [(800, 260), (-525, -78), False, (1250, 230), (-977, -86), 64, 140],
}
# De l'avant vers l'arrière : un pixel revient à la première pièce qui le contient.
CUTS = {
    'dos': [
        ('head', [(100, 75), (280, 75), (280, 150), (234, 158), (228, 170), (190, 176), (152, 170), (146, 158), (100, 150)], [[(165, 160), (215, 160), (212, 190), (168, 190)]]),
        ('fore_l', [(276, 326), (300, 318), (338, 306), (340, 395), (352, 425), (385, 545), (358, 548), (336, 455), (298, 446), (296, 400)], [[(280, 290), (322, 285), (330, 335), (282, 340)]]),
        ('fore_r', [(40, 306), (76, 318), (112, 330), (104, 400), (92, 465), (58, 465), (36, 420)], [[(55, 285), (100, 290), (108, 340), (50, 335)]]),
        ('upper_l', [(258, 196), (292, 205), (312, 262), (334, 312), (300, 332), (272, 332), (262, 280), (250, 250)], [[(238, 205), (268, 205), (272, 265), (245, 262)]]),
        ('upper_r', [(122, 196), (92, 205), (70, 262), (42, 312), (78, 330), (112, 334), (120, 280), (132, 250)], [[(112, 205), (142, 205), (135, 262), (108, 265)]]),
        ('torso', [(125, 158), (255, 158), (262, 250), (262, 332), (268, 375), (290, 385), (290, 482), (250, 482), (248, 405), (190, 398), (118, 392), (106, 385), (108, 330), (120, 290)], []),
        ('foot_l', [(238, 632), (330, 632), (330, 700), (238, 700)], []),
        ('foot_r', [(50, 632), (142, 632), (142, 700), (50, 700)], []),
        ('shin_l', [(215, 527), (302, 527), (296, 645), (240, 645)], [[(248, 630), (292, 630), (290, 655), (250, 655)]]),
        ('shin_r', [(76, 527), (165, 527), (142, 645), (82, 645)], [[(88, 630), (134, 630), (130, 655), (90, 655)]]),
        ('thigh_l', [(190, 385), (290, 385), (290, 545), (212, 545)], [[(192, 360), (255, 360), (262, 410), (192, 420)], [(222, 520), (282, 520), (280, 556), (226, 556)]]),
        ('thigh_r', [(88, 385), (190, 385), (168, 545), (82, 545)], [[(125, 360), (188, 360), (188, 420), (118, 410)], [(95, 520), (155, 520), (152, 556), (98, 556)]]),
    ],
    'profil': [
        ('head', [(720, 78), (915, 78), (915, 158), (874, 162), (870, 216), (842, 208), (802, 180), (776, 170), (770, 202), (722, 202), (722, 150), (740, 145)], [[(795, 165), (850, 165), (850, 200), (800, 195)]]),
        ('fore_l', [(905, 200), (1000, 150), (1140, 150), (1140, 260), (905, 275)], [[(872, 222), (915, 218), (915, 264), (872, 262)]]),
        ('upper_l', [(806, 206), (850, 212), (906, 212), (908, 268), (850, 268), (818, 252)], [[(788, 206), (820, 206), (822, 256), (792, 250)]]),
        ('fore_r', [(690, 306), (756, 320), (750, 440), (688, 440)], [[(706, 288), (752, 292), (752, 335), (704, 330)]]),
        ('upper_r', [(752, 200), (782, 214), (772, 290), (756, 322), (694, 308), (712, 260), (730, 222)], [[(765, 205), (795, 215), (788, 270), (762, 275)]]),
        ('torso', [(745, 160), (870, 180), (880, 262), (892, 345), (892, 398), (822, 402), (812, 488), (766, 488), (762, 398), (752, 396), (754, 300)], [[(790, 190), (850, 200), (852, 270), (800, 262)]]),
        ('foot_l', [(668, 628), (770, 640), (772, 698), (668, 698)], []),
        ('foot_r', [(880, 628), (1002, 628), (1002, 690), (880, 690)], []),
        ('shin_l', [(708, 514), (800, 538), (766, 662), (694, 640)], [[(714, 632), (750, 641), (746, 660), (711, 652)]]),
        ('shin_r', [(866, 535), (948, 532), (944, 642), (884, 642)], [[(892, 630), (936, 630), (934, 652), (894, 652)]]),
        ('thigh_l', [(752, 392), (834, 392), (840, 440), (815, 545), (735, 540), (745, 470)], [[(775, 365), (838, 365), (838, 420), (775, 420)], [(738, 515), (798, 530), (790, 560), (730, 545)]]),
        ('thigh_r', [(826, 392), (896, 392), (950, 545), (862, 548), (866, 505)], [[(800, 365), (870, 365), (880, 420), (815, 425)], [(878, 520), (938, 520), (936, 556), (880, 556)]]),
    ],
}


# Chapeau de chaque pose de chute, en part de la case.
HATS = [(.2, .04, .48, .2), (.22, .2, .46, .345), (.08, .33, .34, .5), (.81, .6, .96, .88)]


def placed(at, move, flip):
    """Élément de la planche, seul, posé sur le canevas."""
    own = ALPHA * (PARTS == PARTS[at[1], at[0]])
    rgb, alpha = np.zeros((N, N, 3)), np.zeros((N, N))
    rows, cols = np.mgrid[0:N, 0:N]
    y, x = rows - move[1], cols - move[0]
    good = (y >= 0) & (y < own.shape[0]) & (x >= 0) & (x < own.shape[1])
    rgb[good], alpha[good] = RGB[y[good], x[good]], own[y[good], x[good]]
    return (rgb[:, ::-1], alpha[:, ::-1]) if flip else (rgb, alpha)


def relief(rgb, alpha):
    """Relief tiré du dessin : bords arrondis, traits en creux."""
    high = 14 * ndimage.gaussian_filter(alpha, 7) + 3.0 * ndimage.gaussian_filter(rgb.mean(-1) * alpha, 1.6)
    down, across = np.gradient(high)
    normal = np.dstack([-across, down, np.ones_like(high)])
    return (normal / np.linalg.norm(normal, axis=-1, keepdims=True) * .5 + .5) * 255


def art(at, move, flip, brim, down=None):
    rgb, alpha = placed(at, move, flip)
    rgb = dye(rgb, alpha, brim, down=down, wide=down is None)
    return rgb * 255, relief(rgb, alpha), alpha, alpha, rgb * 255


def main():
    for view, (body, move, flip, veil, slip, brim, down) in VIEWS.items():
        out = Path('personnages/bandit') / view
        out.mkdir(parents=True, exist_ok=True)
        whole = art(body, move, flip, brim, down)

        def onto(shape):
            if isinstance(shape, list):
                return [onto(p) for p in shape]
            x = shape[0] + move[0]
            return ((N - 1 - x if flip else x) * U / N, (shape[1] + move[1]) * U / N)

        left, done = np.ones((N, N), np.float32), {}
        for name, shape, under in CUTS[view]:
            own = mask(onto(shape))
            done[name] = cut(whole, own * left, onto(under))
            left = left * (1 - own)
        done['cape'] = cut(art(veil, slip, flip, 0), np.ones((N, N), np.float32), [])
        k = U / 1000
        done['up'] = cut(figure(8), [(x * k, y * k) for x, y in [(496, 800), (660, 800), (664, 925), (630, 985), (500, 985), (500, 925)]], [])
        done = {name: tidy(piece) for name, piece in done.items()}
        pack(done, list(done), dict.fromkeys(done, (0, 0)), out, 1000)
    # Ses quatre poses de chute, première rangée de la planche ; d'après l'original, pour ne pas teindre deux fois.
    falls = Image.open('art/sources/chutes.webp').convert('RGBA')
    tile = falls.width // 4
    sheet = np.asarray(falls).astype(float) / 255
    for i in range(4):
        one = sheet[:tile, i * tile:(i + 1) * tile]
        x0, y0, x1, y1 = (round(v * tile) for v in HATS[i])
        spot = one[y0:y1, x0:x1]
        spot[..., :3] = dye(spot[..., :3], spot[..., 3], 10 * tile)
        one[..., :3] = dye(one[..., :3], one[..., 3], 0)
    Image.fromarray((sheet * 255).clip(0, 255).astype('uint8')).save('assets/falls.webp', lossless=True, exact=True)


main()
