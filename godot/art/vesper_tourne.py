"""Vesper à la carabine, tout le corps tourné : le buste et le manteau vus sous une série d'angles.

    python art/vesper_tourne.py        (depuis godot/, après art/vesper.py)

Les pièces peintes de personnages/vesper sont enroulées sur un volume à section
elliptique, puis tournées. Écrit tourne.webp, tourne_n.webp et tourne.json. Les
places sont dans les unités du dessin, deux par pixel.
"""
import json

import numpy as np
from PIL import Image
from scipy import ndimage

import trois_quarts as essai
from trois_quarts import AX, D, H, NEW, W, cloth, meta, outline, over, piece, trim

STEP, LAST = 5, 60
relief = np.asarray(Image.open(D + 'pieces_n.webp').convert('RGB')).astype(np.float32)


def normals(name):
    x, y, w, h = meta[name]['region']
    cx, cy = meta[name]['corner']
    c = np.full((H, W, 3), (128, 128, 255), np.float32)
    X, Y = int(round(cx / 2)), int(round(cy / 2)) + 10
    c[Y:Y + h, X:X + w] = relief[y:y + h, x:x + w]
    return c


def turn(c, light, axis, yaw, depth, to, plain=None, smooth=14):
    """Tourne une pièce et ses normales. Au-delà du bord dessiné : drap uni, ou l'autre pan après un pli."""
    big = min(1, abs(np.degrees(yaw)) / 25)
    edge = .985 - .125 * big
    al = c[..., 3] > 60
    out, lit_out = np.zeros_like(c), np.full_like(light, 128.0)
    lit_out[..., 2] = 255
    xs = np.arange(W)
    rows = np.where(al.any(1))[0]
    l = np.array([np.where(al[y])[0][0] for y in rows], float)
    r = np.array([np.where(al[y])[0][-1] for y in rows], float)
    l = ndimage.gaussian_filter1d(ndimage.minimum_filter1d(l, 9), smooth)
    r = ndimage.gaussian_filter1d(ndimage.maximum_filter1d(r, 9), smooth)
    lim = np.arcsin(edge)
    for y, a0, a1 in zip(rows, l, r):
        mid, a = (a0 + a1) / 2, max(4, (a1 - a0) / 2)
        b = a * depth
        R, d = np.hypot(a * np.cos(yaw), b * np.sin(yaw)), np.arctan2(b * np.sin(yaw), a * np.cos(yaw))
        s = (xs - (to + (mid - axis) * np.cos(yaw))) / R
        t = np.arcsin(np.clip(s, -1, 1)) + d
        e = np.abs(t)
        inner = np.sin(np.minimum(e, lim))
        if plain is None:
            # Le pli descend en biais ; après lui vient l'autre pan, dans le même sens.
            slant = lim - .10 * np.sin(y / 23.0) * big
            past = e > slant
            p = np.where(past, -.86 + (e - slant) * .72, inner)
            shade = np.where(past, .80 + .20 * np.clip((e - slant) / .5, 0, 1), 1) * (1 - .62 * big * np.exp(-((e - slant) / .045) ** 2))
            mix = 0 * e
        else:
            past = e > lim
            p = np.where(past, edge - (e - lim) * .6, inner)
            shade = np.where(past, 1 - .30 * np.clip((e - lim) / .5, 0, 1), 1)
            mix = np.clip((e - lim + .12) / .24, 0, 1)
            mix = mix * mix * (3 - 2 * mix)
        src = mid + a * np.sign(t) * p
        ok = np.abs(s) < 1
        for i in range(4):
            v = np.interp(src, xs, c[y, :, i])
            if plain is not None:
                v = v * (1 - mix) + mix * np.interp(src, xs, plain[y, :, i])
            out[y, :, i] = np.where(ok, v * (shade if i < 3 else 1), 0)
        n = np.stack([np.interp(src, xs, light[y, :, i]) for i in range(3)], -1) / 127.5 - 1
        nx, nz = n[:, 0] * np.cos(yaw) - n[:, 2] * np.sin(yaw), n[:, 0] * np.sin(yaw) + n[:, 2] * np.cos(yaw)
        n = np.stack([nx, n[:, 1], np.maximum(nz, .2)], -1)
        n /= np.linalg.norm(n, axis=-1, keepdims=True)
        lit_out[y] = np.where(ok[:, None], (n + 1) * 127.5, lit_out[y])
    return out, lit_out


def hips(c, light, cut=366):
    """Hanches jamais peintes, sous la ceinture : le drap du dessous y remonte, à la largeur de chaque rang."""
    out, lit, xs = c.copy(), light.copy(), np.arange(W)
    ends = lambda y: np.where(c[y, :, 3] > 60)[0][[0, -1]]
    for y in range(np.where((c[..., 3] > 60).any(1))[0][0], cut):
        (a, b), low = ends(y), int(cut + (cut - y) * .4)
        p, q = ends(low)
        at = p + (xs - a) * (q - p) / (b - a)
        inside = (xs >= a) & (xs <= b)
        for i in range(3):
            out[y, :, i] = np.where(inside, np.interp(at, xs, c[low, :, i]) * (1 - .3 * (cut - y) / 70), 0)
            lit[y, :, i] = np.interp(at, xs, light[low, :, i])
        out[y, :, 3] = np.where(inside, 255, 0)
    return out, lit


def finish(c, k, fade=H * 2):
    """Bord propre, liseré du dessin, puis halo turquoise."""
    if NEW:                             # le nouveau dessin porte déjà son liseré
        return c * np.clip((fade + 12 - np.arange(H)) / 12, 0, 1)[:, None, None]
    k = k * np.clip((fade - np.arange(H)) / 8, 0, 1)[:, None, None]
    done = c * (1 - k) + outline(trim(c)) * k
    return over(essai.halo(done) * k, done) * np.clip((fade + 24 - np.arange(H)) / 16, 0, 1)[:, None, None]


def swing(c, yaw, flat=False):
    """Le long manteau du nouveau dessin : un pan déchiqueté enroulé sur un volume se déforme.
    Il pivote d'un bloc, resserré autour de la colonne, le bas en retard sur la taille."""
    k = 1 - .30 * (1 - np.cos(yaw))
    lag = -46 * np.sin(yaw) / 250                        # pixels de décalage par rang sous la taille
    y, x = np.mgrid[0:H, 0:W].astype(float)
    at = AX + (x - AX - lag * np.clip(y - 320, 0, None)) / k
    out = np.stack([ndimage.map_coordinates(c[..., i], [y, at], order=1, cval=128 if flat else 0) for i in range(c.shape[2])], -1)
    return out


def views():
    under = np.zeros((H, W, 4), np.float32)
    light = np.full((H, W, 3), (128, 128, 255), np.float32)
    for name in ('lining', 'coat_l', 'coat_r'):
        p = piece(name)
        light = np.where(p[..., 3:] > 127, normals(name), light)
        under = over(under, p)
    under, light = hips(under, light)
    torso, plain = cloth()
    body = normals('carb_body')
    for deg in range(-LAST, LAST + 1, STEP):
        yaw, k = np.radians(deg), np.clip((abs(deg) - 5) / 20, 0, 1)
        coat, coat_n = (swing(under, yaw), swing(light, yaw, True)) if NEW else turn(under, light, AX, yaw, .72, AX)
        bust, bust_n = turn(torso, body, AX - 8, yaw, .66, AX - 8 * (1 - k), plain)
        yield finish(coat, k), coat_n, finish(bust, k, 332), bust_n


def box(images):
    seen = np.max([i[..., 3] for i in images], 0) > 3
    ys, xs = np.where(seen.any(1))[0], np.where(seen.any(0))[0]
    return max(0, xs[0] - 3), max(0, ys[0] - 3), min(W, xs[-1] + 4), min(H, ys[-1] + 4)


def plainer(c):
    """Couleur non prémultipliée, étalée sous le bord."""
    a = c[..., 3:] / 255
    rgb = c[..., :3] / np.maximum(a, .004)
    near = ndimage.distance_transform_edt(c[..., 3] < 24, return_distances=False, return_indices=True)
    return np.where(c[..., 3:] < 24, rgb[near[0], near[1]], rgb), c[..., 3]


def main():
    all_ = list(views())
    shelves = {'coat': [(c, n) for c, n, _, _ in all_], 'torso': [(b, n) for _, _, b, n in all_]}
    sleeve = essai.clean('arm_l', (478, 410), (452, 540), 40 if NEW else 25)
    arm = piece('fore_l')
    dim = lambda c, k: np.concatenate([c[..., :3] * k, c[..., 3:]], -1)
    single = {'sleeve': (sleeve, normals('arm_l')), 'fore': (arm, normals('fore_l')), 'sleeve_far': (dim(sleeve, .72), normals('arm_l')), 'fore_far': (dim(arm, .82), normals('fore_l'))}
    if NEW:                             # le bras droit a son propre dessin
        cuff, hand = piece('turn_sleeve_r'), piece('turn_fore_r')
        single |= {'sleeve_r': (cuff, normals('turn_sleeve_r')), 'fore_r': (hand, normals('turn_fore_r')),
                   'sleeve_far_r': (dim(cuff, .72), normals('turn_sleeve_r')), 'fore_far_r': (dim(hand, .82), normals('turn_fore_r'))}
    wide, cells, info, y, x, tall = 2048, [], {'step': STEP, 'last': LAST, 'views': {}, 'pieces': {}}, 0, 0, 0
    for name, items in list(shelves.items()) + [(n, [v]) for n, v in single.items()]:
        x0, y0, x1, y1 = box([i for i, _ in items])
        w, h = x1 - x0, y1 - y0
        spots = []
        for ink, light in items:
            if x + w + 2 > wide:
                x, y, tall = 0, y + tall + 2, 0
            cells.append((x, y, ink[y0:y1, x0:x1], light[y0:y1, x0:x1]))
            spots.append([int(x), int(y)])
            x, tall = x + w + 2, max(tall, h)
        entry = {'corner': [int(x0 * 2), int((y0 - 10) * 2)], 'size': [int(w), int(h)]}
        if len(items) > 1:
            info['views'][name] = entry | {'at': spots}
        else:
            info['pieces'][name] = {'corner': entry['corner'], 'region': spots[0] + entry['size']}
    high = y + tall
    sheet, relief_out = np.zeros((high, wide, 4), np.float32), np.full((high, wide, 3), (128, 128, 255), np.float32)
    for x, y, ink, light in cells:
        rgb, a = plainer(ink)
        h, w = a.shape
        sheet[y:y + h, x:x + w] = np.concatenate([rgb, a[..., None]], -1)
        relief_out[y:y + h, x:x + w] = light
    Image.fromarray(sheet.clip(0, 255).astype('uint8')).save(D + 'tourne.webp', quality=92, method=6, exact=True)
    Image.fromarray(relief_out.clip(0, 255).astype('uint8')).save(D + 'tourne_n.webp', quality=90, method=6)
    json.dump(info, open(D + 'tourne.json', 'w'), indent=1)
    print('TOURNE', sheet.shape, {k: v['size'] for k, v in info['views'].items()})


if __name__ == '__main__':
    main()
