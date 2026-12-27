"""Pièces du nouveau Vesper pour personnages/vesper2/Vesper2.tscn.

    python art/vesper2.py        (depuis godot/)

Mêmes noms de pièces et mêmes os que l'ancien (art/vesper_scene.gd) : les animations
ne changent pas. Le corps vient des nouvelles planches ; les armes, les mains qui les
tiennent et les bottes au talon levé sont reprises de l'ancien dessin.
"""
import json
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

from pieces import N, U, pack
from vesper2_dessin import VIEWS, Z, accessories, bbox, body, brass, lay, lum, move, poly, purple_like, rim, trousers, waist

HERE = Path(__file__).parent
OLD = HERE.parent / 'personnages' / 'vesper'
OUT = HERE.parent / 'personnages' / 'vesper2'
S = 1.584                                  # unités du dessin par pixel de la planche
STEP = U / N                               # unités par pixel de la toile


def units(x, y):
    """Pied de la figure de dos et col : ils tombent sur ceux de l'ancien dessin."""
    return np.array([655 + (x - 193) * S, 285 + (y - 151) * S])


def render(art, m):
    """`m` : matrice 3x3 planche -> unités. Rend couleur et opacité sur la toile du jeu."""
    a, al = art
    half = 2                               # échantillonne à 2 pixels par pixel de planche
    rgba = np.dstack([a * al[..., None], al * 255]).clip(0, 255).astype(np.uint8)
    im = Image.fromarray(rgba, 'RGBA').resize((al.shape[1] * half // Z, al.shape[0] * half // Z), Image.BOX)
    inv = np.diag([half, half, 1]) @ np.linalg.inv(m) @ np.diag([STEP, STEP, 1])
    got = np.asarray(im.transform((N, N), Image.AFFINE, tuple(inv[:2].ravel()), Image.BICUBIC)).astype(np.float32)
    k = got[..., 3] / 255
    return np.clip(got[..., :3] / np.maximum(k, 1 / 255)[..., None], 0, 255), k


PLAIN = np.array([[S, 0, 655 - 193 * S], [0, S, 285 - 151 * S], [0, 0, 1]])


def onto(src, dst):
    """Amène le cadre `src` (planche) sur le cadre `dst` (unités)."""
    sx, sy = (dst[2] - dst[0]) / (src[2] - src[0]), (dst[3] - dst[1]) / (src[3] - src[1])
    return np.array([[sx, 0, dst[0] - src[0] * sx], [0, sy, dst[1] - src[1] * sy], [0, 0, 1]])


def bone(a, b, qa, qb, wide=1.34):
    """L'axe a -> b de la planche va sur qa -> qb des os."""
    a, b, qa, qb = (np.array(v, float) for v in (a, b, qa, qb))
    u, q = b - a, qb - qa
    lu, lq = np.hypot(*u), np.hypot(*q)
    u, q = u / lu, q / lq
    f = np.outer(q, u) * lq / lu + np.outer([-q[1], q[0]], [-u[1], u[0]]) * S * wide
    m = np.eye(3)
    m[:2, :2], m[:2, 2] = f, qa - f @ a
    return m


def lean(a, b, xa, xb, wide=1.3):
    """Jambe : même hauteur que la planche, penchée pour que a et b tombent sur les os."""
    px = (b[0] - a[0]) / (b[1] - a[1])
    ya, yb = units(0, a[1])[1], units(0, b[1])[1]
    qx = (xb - xa) / (yb - ya)
    sx = S * wide
    return np.array([[sx, qx * S - sx * px, xa + qx * S * -a[1] - sx * (a[0] - px * a[1])], [0, S, 285 - 151 * S], [0, 0, 1]])


WIDE = 1.2                                 # carrure élargie autour de la colonne
BROAD = np.array([[S * WIDE, 0, 655 - 193 * S * WIDE], [0, S, 285 - 151 * S], [0, 0, 1]])


BOOT = 1.2                                 # bottes agrandies d'un bloc, la semelle ne bouge pas


def cut(art, shape):
    a, al = art
    return a, al * poly(al.shape, shape)


TORSO = [(148, 140), (224, 140), (262, 170), (281, 192), (271, 250), (261, 300), (260, 338), (277, 348), (278, 398), (250, 399), (249, 382),
         (161, 368), (158, 393), (109, 392), (107, 345), (125, 338), (123, 300), (117, 262), (109, 225), (103, 195), (118, 172)]
HEAD = [(128, 42), (245, 42), (245, 125), (222, 152), (200, 170), (165, 170), (142, 150), (128, 120)]
UPPER_L = [(112, 168), (137, 178), (130, 225), (114, 262), (106, 300), (96, 312), (60, 302), (68, 250), (88, 198)]
FORE_L = [(58, 272), (110, 282), (98, 330), (86, 374), (82, 392), (36, 384), (40, 350), (54, 308)]
UPPER_R = [(256, 172), (286, 178), (307, 222), (319, 264), (313, 280), (292, 288), (272, 250), (261, 215)]
FORE_R = [(286, 266), (320, 262), (340, 310), (352, 368), (350, 388), (305, 390), (297, 362), (284, 310)]
LEGS = {                                   # contour, haut et bas sur la planche, x des os
    'thigh_l': ([(128, 370), (192, 370), (196, 430), (176, 500), (168, 548), (104, 548), (112, 478), (118, 420)], (163, 385), (138, 530), 560, 510),
    'thigh_r': ([(193, 370), (258, 370), (262, 430), (272, 500), (282, 548), (216, 548), (206, 480), (194, 430)], (222, 385), (248, 530), 735, 775),
    'shin_l': ([(98, 505), (174, 505), (160, 590), (142, 650), (138, 690), (80, 690), (90, 640), (92, 565)], (138, 525), (110, 675), 510, 490),
    'shin_r': ([(212, 505), (284, 505), (293, 565), (297, 640), (308, 690), (250, 690), (242, 640), (226, 590)], (248, 525), (274, 675), 775, 805),
}
FEET = {'foot_l': ([(62, 655), (144, 655), (156, 725), (60, 725)], 110, 490), 'foot_r': ([(242, 655), (318, 655), (330, 725), (236, 725)], 274, 805)}
# Bras : pièce, contour, axe sur la planche, puis os de départ et d'arrivée.
L1, L2 = ((118, 195), (84, 292)), ((84, 292), (61, 369))
R1, R2 = ((275, 190), (303, 278)), ((303, 278), (323, 368))
ARMS = [
    ('arm_l', UPPER_L, L1, (487, 420), (452, 555)), ('fore_l', FORE_L, L2, (452, 555), (428, 672)),
    ('dual_arm_l', UPPER_L, L1, (497, 361), (427, 436)), ('dual_fore_l', FORE_L, L2, (427, 436), (440, 318)),
    ('arm_r', UPPER_R, R1, (800, 350), (893, 452)), ('fore_r', FORE_R, R2, (893, 452), (884, 318)),
    ('aim_arm', UPPER_R, R1, (748, 350), (808, 262)), ('aim_fore', FORE_R, R2, (808, 262), (826, 188)),
    ('dual_arm_r', UPPER_R, R1, (797, 361), (882, 436)), ('dual_fore_r', FORE_R, R2, (882, 436), (874, 315)),
    ('shot_arm', UPPER_R, R1, (814, 378), (904, 418)), ('shot_fore', FORE_R, R2, (904, 418), (868, 310)),
    ('carb_arm', UPPER_R, R1, (794, 355), (884, 385)), ('carb_fore', FORE_R, R2, (884, 385), (848, 276)),
]
# Main droite des pièces d'arme (unités) : dorée sur l'ancien dessin, gantée de brun sur le nouveau.
GLOVES = {
    'gun': [(838, 232), (932, 232), (948, 322), (842, 322)], 'aim_gun': [(800, 128), (902, 128), (918, 218), (802, 218)],
    'dual_gun_r': [(826, 230), (946, 230), (948, 322), (822, 322)], 'shot_gun': [(700, 228), (806, 228), (822, 312), (698, 312)],
    'carb_gun': [(700, 232), (828, 228), (842, 312), (698, 312)], 'dual_gun_l': [], 'up_l': [], 'up_r': [],
}


def swatch(art, zone, keep):
    """Couleurs d'une matière du nouveau dessin, rangées de la plus sombre à la plus claire."""
    a, al = art
    px = a[(poly(al.shape, zone) > .9) & (al > .9) & keep(a)]
    px = px[np.argsort(lum(px))]
    k = max(1, len(px) // 64)
    return np.array([px[i:i + k].mean(0) for i in range(0, len(px) - k + 1, k)])


def recolour(a, where, ramp_):
    """Chaque pixel prend la couleur de même rang de clarté dans la matière neuve."""
    if not where.any():
        return a
    v = lum(a)
    order = np.sort(v[where])
    rank = np.searchsorted(order, v) / len(order)
    new = np.stack([np.interp(rank, np.linspace(0, 1, len(ramp_)), ramp_[:, i]) for i in range(3)], -1)
    soft = ndimage.gaussian_filter(where.astype(np.float32), .7)[..., None]
    return a + (new - a) * soft


def old(name, data, sheet, stuff):
    """Pièce de l'ancien dessin, sans son halo turquoise, aux matières du nouveau."""
    x, y, w, h = data[name]['region']
    cx, cy = (int(round(v / STEP)) for v in data[name]['corner'])
    canvas = np.zeros((N, N, 4), np.float32)
    top, left = max(0, -cy), max(0, -cx)          # quelques lignes vides peuvent dépasser de la toile
    canvas[cy + top:cy + h, cx + left:cx + w] = sheet[y + top:y + h, x + left:x + w]
    a, al = canvas[..., :3], canvas[..., 3] / 255
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    al = np.where((g > r * 1.12) & (b > r * 1.02), 0, al)
    skin = (r > g * 1.04) & (g > b * 1.1) & (r - b > 28) & (al > .3)
    if name.startswith('up_'):
        spur = skin & (r > 125) & (g > 85)
        a = recolour(recolour(a, skin & ~spur, stuff['boot']), spur, stuff['brass'])
    elif name == 'dual_gun_l':                     # main mécanique
        hand = skin & (poly(al.shape, [(370, 222), (520, 222), (520, 320), (370, 320)], 1 / STEP) > .5)
        a = recolour(a, hand, stuff['brass'])
    else:                                          # main droite gantée
        a = recolour(a, skin & (poly(al.shape, GLOVES[name], 1 / STEP) > .5), stuff['glove'])
    return a, al


def relief(colour, al):
    """Normales, comme art/relief.py : silhouette bombée et dessin intérieur."""
    def blur(v, r):
        for _ in range(3):
            v = ndimage.uniform_filter(v, 2 * r + 1, mode='nearest')
        return v
    ink = colour.mean(2) / 255 * al
    height = 15 * blur(al, 9) * al + 9 * blur(al, 3) + 7 * blur(ink, 1)
    dy, dx = np.gradient(height)
    n = np.dstack([-dx, dy, np.ones_like(dx)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return (n * .5 + .5) * 255


def plank_waist(B, A):
    """Le corps de dos, pans remontés sous le blouson : la taille devient un long manteau."""
    a, al = B
    acc, parts = A
    fig = (trousers(a, VIEWS['dos']['waist']), al * poly(al.shape, [(0, 20), (338, 20), (338, 735), (0, 735)], soft=0))
    before = fig
    y = np.arange(al.shape[0])[:, None] / Z
    for piece, dst in VIEWS['dos']['tails']:
        src = bbox(parts[piece])
        fig = lay(fig, move(acc, parts[piece] * (y > 505), al.shape, (src[0], 505, src[2], src[3]), dst))
    filled = waist(fig, before, VIEWS['dos']['waist'])
    belt = np.clip(sum(poly(al.shape, p) for p in VIEWS['dos']['front'][:3]), 0, 1) * before[1]
    cloth = ndimage.binary_opening(purple_like(before[0]), iterations=2)     # seul le cuir repasse
    belt = belt * (1 - ndimage.gaussian_filter(cloth.astype(np.float32), 1.0))
    return lay(filled, (before[0], belt))


def main():
    OUT.mkdir(exist_ok=True)
    B, A = body(), accessories()
    acc, parts = A
    lined = rim(*B, width=2.2 * Z, force=.62)
    torso = rim(*cut(plank_waist(B, A), TORSO), width=2.0 * Z, force=.55)
    done, extra = {}, {}
    for name in ('torso', 'dual_body', 'shot_body', 'carb_body'):
        done[name] = render(torso, BROAD)
    done['head'] = render(rim(*cut(B, HEAD), width=1.0 * Z, force=.45), PLAIN)
    for name, shape, axis, qa, qb in ARMS:
        done[name] = render(cut(lined, shape), bone(*axis, qa, qb))
    for name, (shape, a, b, xa, xb) in LEGS.items():
        done[name] = render(cut(lined, shape), lean(a, b, xa, xb))
    for name, (shape, px, qx) in FEET.items():
        sole = 716
        m = np.array([[S * BOOT, 0, qx - px * S * BOOT], [0, S * BOOT, units(0, sole)[1] - sole * S * BOOT], [0, 0, 1]])
        done[name] = render(cut(lined, shape), m)

    def thing(key, dst, below=0):
        al = parts[key] * (np.arange(parts[key].shape[0])[:, None] / Z > below)
        src = bbox(parts[key])
        src = (src[0], max(src[1], below), src[2], src[3])
        return render(rim(acc, al, width=2.2 * Z, force=.62), onto(src, dst))

    done['hat'] = thing('hat', (482, 78, 828, 262))
    done['scarf'] = thing('scarf', (222, 228, 738, 466))
    done['coat_l'] = thing('tail_l', (372, 600, 668, 992), 505)
    done['coat_r'] = thing('tail_r', (648, 600, 928, 992), 505)
    # Doublure : le même drap dans l'ombre, entre les pans.
    lining = thing('tail_l', (560, 560, 760, 935), 560)
    inside = poly((N, N), [(590, 600), (720, 600), (696, 790), (660, 815), (624, 790)], 1 / STEP)
    done['lining'] = (lining[0] * .55, inside)

    # Le bras droit (brassard) sur les mêmes axes, en miroir : Turned le retourne au montage.
    for name, shape, axis, qa, qb, side in (('turn_sleeve_r', UPPER_R, R1, (482, 392), (448, 556), -1),
                                            ('turn_fore_r', FORE_R, R2, (452, 548), (432, 660), -1)):
        c, al = render(cut(lined, shape), bone(*axis, qa, qb, wide=1.34 * side))
        extra[name] = (c, al, relief(c, al))

    data = json.loads((OLD / 'pieces.json').read_text('utf8'))['pieces']
    sheet = np.asarray(Image.open(OLD / 'pieces.webp').convert('RGBA')).astype(np.float32)
    brown = lambda a: (a[..., 0] > a[..., 2] * 1.25) & (lum(a) > 16)
    stuff = {
        'glove': swatch(B, [(300, 385), (345, 385), (345, 442), (300, 442)], brown),
        'boot': swatch(B, [(70, 560), (160, 560), (160, 720), (70, 720)], brown),
        'brass': swatch(B, [(50, 260), (110, 260), (100, 370), (40, 370)], lambda a: brass(a) | (lum(a) < 60)),
    }
    for name in GLOVES:
        done[name] = old(name, data, sheet, stuff)

    order = [n for n in data if n in done]
    missing = set(data) - set(done)
    assert not missing, missing
    full = {n: (done[n][0], done[n][1], relief(*done[n])) for n in order}
    full |= extra
    order += list(extra)
    pack(full, order, dict.fromkeys(order, (0, 0)), OUT, 1600)


if __name__ == '__main__':
    main()
