"""Découpe le marshal en pièces pour la scène Marshal.tscn.

    python art/marshal.py assets/syndicate.webp assets/syndicate_n.webp personnages/marshal

Contours en millièmes de case. Le fusil et ses deux mains sont d'un seul tenant ;
le ventre et la ceinture qu'ils cachaient viennent de la planche des chutes.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

from pieces import N, U, cut, figure, mask, pack, tidy

K = U / 1000
GUN = [(326, 352), (358, 318), (388, 330), (470, 370), (560, 382), (640, 440), (700, 468), (850, 548), (965, 608), (978, 634), (956, 670), (928, 666), (800, 610), (735, 594), (700, 592),
       (655, 566), (632, 530), (590, 510), (560, 496), (500, 486), (450, 503), (400, 506), (364, 482), (354, 440), (362, 398), (420, 392)]
FORE = [(150, 350), (235, 325), (310, 346), (388, 384), (366, 402), (362, 488), (330, 492), (230, 482), (148, 440)]
HAND = [(636, 512), (668, 504), (722, 532), (730, 580), (704, 594), (668, 574), (640, 544)]
PIECES = [
    ('fore_r', [(678, 400), (715, 372), (800, 362), (832, 376), (856, 420), (838, 500), (815, 540), (700, 540)], []),
    ('head', [(355, 0), (655, 0), (655, 100), (590, 124), (560, 180), (470, 186), (442, 150), (430, 118), (355, 105)], []),
    ('arm_r', [(664, 280), (700, 262), (800, 300), (812, 376), (690, 398), (672, 380)], [[(690, 235), (780, 240), (785, 300), (690, 300)], [(700, 350), (800, 350), (805, 420), (700, 420)]]),
    ('arm_l', [(140, 290), (232, 264), (300, 288), (336, 300), (340, 352), (150, 356)], [[(232, 232), (265, 212), (300, 228), (318, 270), (312, 310), (222, 310), (218, 262)], [(168, 335), (305, 335), (290, 430), (175, 430)]]),
    ('torso', [(140, 100), (825, 90), (832, 335), (700, 345), (686, 420), (690, 582), (560, 548), (545, 560), (546, 600), (500, 606), (468, 600), (455, 566), (352, 596), (340, 668), (296, 668),
               (300, 520), (338, 480), (338, 300), (300, 288), (232, 264), (140, 290)], [[(440, 130), (590, 130), (595, 200), (435, 200)]]),
    ('foot_l', [(295, 896), (438, 896), (438, 988), (295, 988)], [[(322, 868), (430, 868), (430, 900), (322, 900)]]),
    ('foot_r', [(503, 902), (700, 902), (700, 992), (503, 992)], [[(520, 872), (682, 872), (682, 906), (520, 906)]]),
    ('shin_l', [(318, 738), (450, 748), (436, 910), (318, 910)], [[(338, 690), (430, 690), (430, 770), (338, 770)]]),
    ('shin_r', [(503, 706), (690, 740), (690, 920), (503, 920)], [[(530, 670), (670, 670), (670, 770), (530, 770)]]),
    ('thigh_l', [(300, 600), (460, 560), (462, 640), (446, 768), (298, 742)], [[(350, 520), (470, 520), (460, 620), (330, 620)]]),
    ('thigh_r', [(540, 520), (650, 540), (690, 640), (694, 764), (526, 734)], [[(540, 480), (660, 490), (676, 620), (545, 620)]]),
]
BACK = [(300, 290), (690, 290), (722, 400), (738, 520), (740, 860), (690, 880), (640, 868), (560, 884), (470, 880), (400, 880), (290, 872), (232, 520), (262, 400)]
EDGE = [(330, 330), (680, 330), (690, 520), (800, 520), (862, 655), (560, 700), (300, 520), (150, 480), (150, 340)]     # corps et cape sous l'arme


def scaled(shape):
    return [scaled(p) if isinstance(p, list) else (p[0] * K, p[1] * K) for p in shape]


def move(a, shift):
    """Décale une image de `shift` millièmes (x, y)."""
    return ndimage.shift(a, (shift[1] * N / 1000, shift[0] * N / 1000) + (0,) * (a.ndim - 2), order=1)


def mirror(a, total):
    """Retourne une image : ce qui était en x passe en `total` - x."""
    return np.roll(a[:, ::-1], int(round((total - 1000) * N / 1000)), 1)


def belly(rgb):
    """Lames d'armure prises au plastron de sa chute, puis la ceinture dessinée, retournée à droite."""
    sheet = Image.open(Path(sys.argv[1]).parent / 'falls.webp').convert('RGBA')
    cell = sheet.crop((0, 940, 313, 1253)).resize((N, N), Image.LANCZOS)
    paint = np.full((N, N, 3), (24, 17, 18), np.float32)
    plate = mask(scaled([(385, 240), (600, 240), (592, 300), (560, 292), (500, 288), (440, 300), (395, 330), (375, 322)]), 2)
    s = N / 1000
    for band in (3, 2, 1, 0):
        k = 1 / (1.22 - .04 * band)
        put = (k, 0, (490 - 530 * k) * s, 0, k, (300 - (372 + 48 * band) * k) * s)
        ink = np.asarray(cell.transform((N, N), Image.AFFINE, put, Image.BICUBIC)).astype(np.float32)[..., :3]
        w = np.asarray(Image.fromarray(plate * 255).transform((N, N), Image.AFFINE, put, Image.BILINEAR))[..., None] / 255
        paint = paint * (1 - w) + ink * (1.12 - .12 * band) * w
    belt = mirror(mask(scaled([(352, 545), (540, 497), (540, 537), (352, 592)]), 1), 1076)[..., None]
    return paint * (1 - belt) + mirror(rgb, 1076) * .9 * belt


def bare(art, hidden):
    """Le corps sans le fusil ni l'avant-bras qui le tient."""
    rgb, relief, alpha, _, _ = art
    wide = ndimage.maximum_filter(hidden, 9)
    w = wide[..., None]
    flat = np.where(w > .5, (128, 128, 255), relief).astype(np.float32)
    return rgb * (1 - w) + belly(rgb) * w, flat, np.maximum(alpha * (1 - wide), mask(scaled(EDGE)) * wide)


def cape(art, body):
    """La cape seule : fond sombre jusqu'aux épaules, pan droit complété par le gauche."""
    rgb, relief, alpha, _, _ = art
    rows, cols = np.mgrid[0:N, 0:N] / N
    fold = .75 + .25 * np.sin(cols * 50 + 1.5 * np.sin(rows * 7))
    deep = np.array([34, 25, 27], np.float32) * (fold * (.55 + .45 * np.clip(rows - .5, 0, .35) / .35))[..., None]
    full = mask(scaled(BACK), 2)
    kept = alpha * (1 - np.clip(ndimage.maximum_filter(body, 7) * 1.5, 0, 1))
    left = kept * mask(scaled([(230, 490), (330, 490), (330, 940), (0, 940), (0, 760)]))
    right = kept * mask(scaled([(690, 690), (850, 650), (1000, 760), (1000, 960), (690, 960)]), 2)
    spare = mirror(left, 945) * (cols > .645) * (rows < .72)
    out = deep
    for ink, w in ((mirror(rgb, 945), spare), (rgb, np.maximum(left, right))):
        out = out * (1 - w[..., None]) + ink * w[..., None]
        full = np.maximum(full, w)
    drawn = np.maximum(left, right)[..., None] > .5
    return out, full, np.where(drawn, relief, (128, 128, 255)).astype(np.float32)


def main():
    out = Path(sys.argv[3])
    out.mkdir(parents=True, exist_ok=True)
    rest = figure(12)
    gun, fore = mask(scaled(GUN)), mask(scaled(FORE))
    hand = mask(scaled(HAND))
    done = {'gun': cut(rest, gun * (1 - hand), []), 'hand_r': cut(rest, hand, []), 'fore_l': cut(rest, fore * (1 - gun), [])}
    done['fore_l'] = over(done['fore_l'], stub([(350, 402), (392, 407), (390, 478), (350, 482)]))
    done['gun'] = over(done['gun'], [move(a, (-.88 * -100, .476 * 100)) for a in cut(rest, gun * (1 - hand) * mask(scaled([(500, 400), (640, 460), (636, 545), (500, 520)])), [])])
    rgb, relief, alpha = bare(rest, np.maximum(gun, fore))
    # L'avant-bras droit et la cape gardent leur dessin, sans le ventre d'emprunt.
    body = (rgb, relief, alpha, alpha, rgb)
    left = np.ones((N, N), np.float32)
    for name, shape, under in PIECES:
        shape = mask(scaled(shape))
        if name == 'fore_r':
            done[name] = over(cut(art_without(rest, gun), shape, []), sleeve(done['fore_l']))
        else:
            done[name] = cut(body, shape * left, scaled(under))
        left = left * (1 - shape)
    done['cape'] = cape(rest, np.maximum(1 - left, np.maximum(gun, fore)))
    done = {name: tidy(piece) for name, piece in done.items()}
    pack(done, list(done), dict.fromkeys(done, (0, 0)), out, 1000)


def stub(shape):
    """Cuir sombre du poignet, sous le gantelet."""
    return np.full((N, N, 3), (52, 35, 22), np.float32), mask(scaled([shape])[0]), np.full((N, N, 3), (128, 128, 255), np.float32)


def over(front, back):
    a, b = front[1][..., None], back[1][..., None]
    whole = a + b * (1 - a)
    return tuple([(front[0] * a + back[0] * b * (1 - a)) / np.maximum(whole, .01), whole[..., 0], np.where(a > .5, front[2], back[2])])


def sleeve(piece):
    """Le gantelet droit, sous l'arme : celui du bras gauche, retourné et posé du coude à la main."""
    a, b = np.array([205, 400.]), np.array([365, 445.])
    p, q = np.array([768, 400.]), np.array([690, 548.])
    u, v = (b - a) / np.hypot(*(b - a)), (q - p) / np.hypot(*(q - p))
    turn = lambda d: np.array([-d[1], d[0]])
    # sortie -> entrée
    back = np.outer(u, v) * np.hypot(*(b - a)) / np.hypot(*(q - p)) - np.outer(turn(u), turn(v)) * 1.12
    s = N / 1000
    off = (a - back @ p) * s
    m, o = back[::-1, ::-1], off[::-1]
    pull = lambda c: ndimage.affine_transform(c, m, o, order=1)
    paint, full, _ = piece
    return np.stack([pull(paint[..., i]) for i in range(3)], -1) * .85, pull(full), np.full((N, N, 3), (128, 128, 255), np.float32)


def art_without(art, gun):
    rgb, relief, alpha, _, _ = art
    alpha = alpha * (1 - ndimage.maximum_filter(gun, 7))
    return rgb, relief, alpha, alpha, rgb


main()
