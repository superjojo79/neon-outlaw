"""Essai, images fixes : le marshal tourné vers sa cible, crosse à l'épaule, d'après ses pièces peintes.

    python art/marshal_tourne.py <sortie.png>        (depuis godot/)

Places en millièmes de la case du dessin, comme dans marshal.py.
"""
import json, sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

import trois_quarts as t

D = 'personnages/marshal/'
t.meta = json.load(open(D + 'pieces.json'))['pieces']
t.sheet = np.asarray(Image.open(D + 'pieces.webp').convert('RGBA')).astype(np.float32)
K = 1.252
H, W, over = t.H, t.W, t.over
u = lambda p: (p[0] * K, p[1] * K)
px = lambda p: np.array([p[0] * K / 2 + 40, p[1] * K / 2 + 10])


def piece(name):
    return np.roll(t.piece(name), 40, 1)


def zone(points, soft=1.0):
    im = Image.new('L', (W, H))
    ImageDraw.Draw(im).polygon([tuple(px(p)) for p in points], fill=255)
    return ndimage.gaussian_filter(np.asarray(im) / 255., soft)[..., None]


def limb(src, a, b, to_a, to_b, wide=1.0, flip=False, dim=1.0):
    """Pose un dessin d'axe a -> b sur to_a -> to_b."""
    a, b, qa, qb = px(a), px(b), px(to_a), px(to_b)
    v, q = (b - a) / np.hypot(*(b - a)), (qb - qa)
    r = np.array([-q[1], q[0]]) / np.hypot(*q) * (-wide if flip else wide)
    F = np.outer(q, v) / np.hypot(*(b - a)) + np.outer(r, np.array([-v[1], v[0]]))
    A = np.linalg.inv(F)
    c = t.warp(src, A, a - A @ qa)
    c[..., :3] *= dim
    return c


def shift(c, x, y=0, size=1.0, about=(505, 500)):
    p = px(about)
    A = np.eye(2) / size
    return t.warp(c, A, p - A @ (p + np.array([x, y]) * K / 2))


PAD = {-1: [(120, 80), (322, 60), (352, 160), (345, 262), (300, 330), (120, 330)], 1: [(664, 60), (850, 60), (850, 345), (720, 345), (672, 262), (655, 170)]}
SPINE = 505


def pose(way):
    """`way` : -1 vise à gauche de l'image, 0 de face, 1 à droite."""
    yaw = np.radians(42 * way)
    cs, sn = np.cos(yaw), np.sin(yaw)
    chest = piece('torso')
    pads = {s: chest * zone(PAD[s]) for s in PAD}
    core = t.trim(chest * (1 - np.maximum(zone(PAD[-1]), zone(PAD[1]))), 5)
    if way:
        core = t.cyl(core, px((SPINE, 0))[0], -yaw, depth=.72)
        core = t.trim(core, 5)
    # Épaules : la plus proche de l'œil grandit un peu et passe devant.
    at = {s: np.array([SPINE + s * 238 * cs + 60 * sn, 250 + s * -way * 10]) for s in (-1, 1)}
    pad = {s: shift(pads[s], at[s][0] - (SPINE + s * 238), at[s][1] - 250, 1 - s * way * .07, (SPINE + s * 238, 250)) for s in pads}
    c = shift(piece('cape') * 1.0, 0)
    c = t.warp(c, np.diag([1 / (1 - .18 * abs(way)), 1]), np.array([px((SPINE, 0))[0] * (1 - 1 / (1 - .18 * abs(way))), 0]))
    legs = {-1: ('l', 400), 1: ('r', 605)}
    for s in sorted(legs, key=lambda s: -s * way):          # la jambe proche en dernier
        for n in ('foot_', 'shin_', 'thigh_'):
            c = over(c, shift(piece(n + legs[s][0]), -s * 100 * (1 - cs) + 14 * sn, -s * way * 14))
    head = shift(piece('head'), 34 * sn)
    butt, tip, wide = {1: ((345, 318), (838, 640), .95), 0: ((392, 330), (440, 720), 1.0), -1: ((420, 330), (70, 640), .95)}[way]
    butt, tip = np.array(butt, float), np.array(tip, float)
    on = lambda k, off=0: butt + (tip - butt) * k + np.array([0, off])
    gun = limb(piece('gun'), (322, 348), (955, 640), butt, tip, wide, way < 0)
    # Le poing dessiné sur la poignée, puis la main du fût, à portée du bras.
    d = (tip - butt) / np.hypot(*(tip - butt))
    side = np.array([-d[1], d[0]]) * (-1 if way < 0 else 1)
    grip, fore = on(.114) + side * 70 * wide, on({1: .60, 0: .50, -1: .46}[way], 14)
    hand = limb(piece('hand_r'), (650, 528), (722, 566), fore + [-34, 0], fore + [36, 14], 1.0, way < 0)
    A, F = (piece('arm_l'), (265, 245), (200, 395)), (piece('fore_l'), (200, 395), (365, 445))
    B, G = (piece('arm_r'), (740, 262), (762, 385)), (piece('fore_r'), (762, 385), (688, 548))
    right = lambda e, dim=1: [limb(*A, at[-1], e, dim=dim), limb(*F, e, grip, dim=dim)]
    left = lambda e, dim=1: [limb(*B, at[1] + [0, 12], e, dim=dim), limb(*G, e, fore + [10, -6], dim=dim)]
    # Bras ramené devant le ventre : l'avant-bras de l'autre côté, retourné.
    across = lambda s, e: [limb(*B, s, e, 1.05), limb(*F, e, fore + [18, 2], 1.0, True)]
    if way > 0:
        order = left(at[1] + [40, 150], .8) + [pad[1], core, head] + right(at[-1] + [-62, 150]) + [gun, hand, pad[-1]]
    elif way == 0:
        order = [core, head] + right(at[-1] + [-50, 150]) + [gun] + across(at[1] + [-8, 40], np.array([668, 478])) + [hand, pad[1], pad[-1]]
    else:
        order = right(at[-1] + [-40, 130], .8) + [pad[-1], core, head, gun] + across(at[1] + [-14, 50], np.array([520, 500])) + [hand, pad[1]]
    for item in order:
        c = over(c, item)
    return c


if __name__ == '__main__':
    out = []
    for way in (-1, 0, 1):
        c = pose(way)
        out.append((c[..., :3] * 1.3 + np.array([44, 40, 60], np.float32) * (1 - c[..., 3:] / 255))[:, 10:690])
    Image.fromarray(np.concatenate(out, 1).clip(0, 255).astype('uint8')).save(sys.argv[1])
