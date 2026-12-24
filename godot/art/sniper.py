"""Découpe le tireur d'élite en pièces pour la scène Sniper.tscn.

    python art/sniper.py assets/syndicate.webp assets/syndicate_n.webp personnages/sniper

Contours en millièmes de case. Le fusil et ses deux mains sont d'un seul tenant ;
le manteau qu'ils cachaient vient de l'autre pan, retourné.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

from pieces import N, U, cut, figure, mask, pack, tidy

K = U / 1000
GUN = [(434, 226), (458, 222), (520, 256), (556, 276), (572, 262), (556, 246), (580, 232), (640, 262), (662, 282), (692, 286), (784, 344), (760, 398), (742, 398), (712, 384), (752, 412),
       (808, 440), (925, 512), (962, 540), (944, 572), (800, 486), (752, 476), (705, 458), (640, 458), (605, 430), (590, 404), (548, 388), (500, 382), (462, 356), (456, 300), (476, 296), (510, 292), (434, 250)]
FORE = [(352, 296), (392, 284), (460, 296), (472, 326), (464, 356), (378, 376), (350, 356)]
PIECES = [
    ('head', [(360, 5), (620, 5), (620, 100), (562, 112), (550, 150), (540, 172), (500, 182), (455, 168), (436, 140), (440, 112), (360, 100)], []),
    ('torso', [(300, 150), (420, 100), (560, 100), (650, 180), (720, 330), (700, 400), (560, 420), (520, 470), (505, 500), (470, 492), (425, 512), (412, 556), (346, 556), (346, 420), (330, 380),
               (262, 350), (215, 352), (270, 230)],
     [[(440, 130), (550, 130), (560, 220), (430, 220)]]),
    ('foot_l', [(395, 985), (400, 935), (425, 890), (498, 890), (502, 985)], []),
    ('foot_r', [(502, 970), (506, 890), (545, 890), (570, 970)], []),
    ('shin_l', [(388, 690), (505, 690), (508, 775), (498, 780), (500, 915), (418, 915), (418, 780), (388, 775)], [[(424, 880), (496, 880), (494, 912), (426, 912)]]),
    ('shin_r', [(503, 700), (580, 700), (576, 765), (556, 770), (550, 910), (503, 910)], [[(505, 880), (546, 880), (546, 906), (505, 906)]]),
    ('thigh_l', [(400, 500), (470, 485), (500, 500), (496, 700), (398, 700)], [[(410, 440), (498, 440), (498, 520), (405, 520)], [(408, 680), (490, 680), (486, 712), (412, 712)]]),
    ('thigh_r', [(498, 480), (530, 500), (560, 590), (580, 620), (580, 710), (500, 710)], [[(500, 440), (560, 440), (562, 600), (502, 600)], [(508, 690), (570, 690), (568, 722), (510, 722)]]),
]
UP = [(496, 800), (660, 800), (664, 925), (630, 985), (500, 985), (500, 925)]     # botte à la semelle visible, case 8
# Pan droit du manteau, là où passait le fusil.
SIDE = [(540, 200), (642, 205), (662, 262), (684, 330), (694, 400), (704, 470), (560, 470), (500, 400), (500, 300)]
JACKET = (430, 300, 110, 95)
BACK = [(345, 390), (560, 390), (640, 560), (680, 770), (640, 780), (600, 800), (560, 780), (500, 800), (440, 780), (400, 800), (350, 770), (335, 600)]


def scaled(shape):
    return [scaled(p) if isinstance(p, list) else (p[0] * K, p[1] * K) for p in shape]


def dark(rgb, relief, alpha, where, shade):
    w = where[..., None]
    return rgb * (1 - w) + np.asarray(shade, np.float32) * w, np.where(w > .5, (128, 128, 255), relief).astype(np.float32), np.maximum(alpha, where)


def jacket():
    """Veste sous la cape : celle qu'il montre au début de sa chute, assombrie par l'ombre du manteau."""
    sheet = Image.open(Path(sys.argv[1]).parent / 'falls.webp').convert('RGB')
    cell = sheet.crop((0, 313, 313, 626)).resize((N, N), Image.LANCZOS)
    x, y, w, h = [int(v * N / 1000) for v in JACKET]
    patch = np.asarray(cell).astype(np.float32)[y:y + h, x:x + w]
    rows, cols = np.mgrid[0:N, 0:N]
    rows, cols = rows % (2 * h), cols % (2 * w)
    return patch[np.where(rows < h, rows, 2 * h - 1 - rows), np.where(cols < w, cols, 2 * w - 1 - cols)] * .62


def bare(art, gun, fore):
    """Le corps sans le fusil ni l'avant-bras."""
    rgb, relief, alpha, _, _ = art
    cloth = jacket()
    rgb, relief, alpha = dark(rgb, relief, alpha, ndimage.gaussian_filter(ndimage.maximum_filter(fore, 13), 2), cloth)
    wide = ndimage.maximum_filter(gun, 9)
    shift = int(round((980 - 1000) * N / 1000))
    turn = lambda a: np.roll(a[:, ::-1], shift, 1)
    other = turn(relief).copy()
    other[..., 0] = 255 - other[..., 0]
    side = mask(scaled(SIDE)) * wide
    body = mask(scaled([(400, 215), (560, 215), (560, 420), (400, 420)])) * wide * (1 - side)
    out = np.clip(wide - side - body, 0, 1)
    w = side[..., None]
    rgb, relief = rgb * (1 - w) + turn(rgb) * w, np.where(w > .5, other, relief)
    rgb, relief, alpha = dark(rgb, relief, alpha, body, cloth)
    alpha = np.maximum(alpha * (1 - out), side)
    # Le liseré suit le nouveau bord.
    edge = side * np.clip(1 - ndimage.minimum_filter(alpha, 11), 0, 1)
    return rgb * (1 - edge[..., None]) + np.array([150, 62, 24], np.float32) * edge[..., None], relief, alpha


def cape(art, hidden):
    rgb, relief, alpha, _, _ = art
    hole = np.clip(ndimage.minimum_filter(hidden, 7) * 1.5, 0, 1)      # il passe un peu sous les autres pièces
    rows, cols = np.mgrid[0:N, 0:N] / N
    fold = .75 + .25 * np.sin(cols * 58 + 1.5 * np.sin(rows * 7)) * np.clip(rows - .45, 0, .4) / .4
    deep = np.array([44, 19, 40], np.float32) * (fold * (.35 + .65 * np.clip(rows - .4, 0, .4) / .4))[..., None]
    full = (alpha * (1 - hole) + mask(scaled(BACK)) * hole) * np.clip((rows - .36) * 60, 0, 1)
    return rgb * (1 - hole[..., None]) + deep * hole[..., None], full, np.where(hole[..., None] > .5, (128, 128, 255), relief).astype(np.float32)


def main():
    out = Path(sys.argv[3])
    out.mkdir(parents=True, exist_ok=True)
    rest = figure(0 + 4)
    gun, fore = mask(scaled(GUN)), mask(scaled(FORE))
    done = {'gun': cut(rest, gun, []), 'fore_l': cut(rest, fore * (1 - gun), scaled([[(330, 300), (360, 298), (360, 362), (330, 362)], [(440, 302), (482, 306), (482, 350), (440, 352)]]))}
    rgb, relief, alpha = bare(rest, gun, fore)
    body = (rgb, relief, alpha, alpha, rgb)
    left = np.ones((N, N), np.float32)
    for name, shape, under in PIECES:
        shape = mask(scaled(shape))
        done[name] = cut(body, shape * left, scaled(under))
        left = left * (1 - shape)
    done['cape'] = cape(body, 1 - left)
    done['up'] = cut(figure(8), scaled(UP), [])
    done = {name: tidy(piece) for name, piece in done.items()}
    pack(done, list(done), dict.fromkeys(done, (0, 0)), out, 1000)


main()
