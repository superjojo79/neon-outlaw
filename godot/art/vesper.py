"""Découpe Vesper au revolver en pièces pour la scène Vesper.tscn.

    python art/vesper.py art/sources/outlaw.webp art/sources/outlaw_n.webp personnages/vesper

Les contours sont en 1252 unités par case (quatre par pixel de la planche). Au
repos, les pièces superposées redonnent le dessin d'origine. Sous les pièces de
devant, chaque pièce est prolongée par sa couleur la plus proche. Les cuisses,
absentes de la planche, reprennent le tissu du haut des bottes.
Écrit pieces.webp, pieces_n.webp et pieces.json.
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

U = 1252          # unités par case
S = 2             # pixels de travail par pixel de la planche
N = 313 * S
TEAL = np.array([0x72, 0xff, 0xe4], np.float32)

# De l'avant vers l'arrière : un pixel revient à la première pièce qui le contient.
# contour visible, puis zone à compléter sous les pièces de devant.
PIECES = [
    ('gun', [(835, 55), (905, 55), (950, 240), (945, 300), (915, 312), (850, 312), (835, 290)], []),
    ('fore_r', [(850, 308), (920, 308), (935, 400), (930, 440), (915, 462), (895, 455), (880, 410), (850, 365)], [(858, 270), (912, 270), (914, 330), (856, 330)]),
    ('scarf', [(205, 255), (300, 238), (430, 240), (515, 280), (535, 262), (560, 268), (575, 285), (650, 262), (700, 258), (745, 268), (770, 296),
               (735, 318), (690, 345), (640, 368), (590, 388), (540, 398), (500, 384), (478, 384), (420, 398), (408, 415), (345, 440), (325, 485),
               (312, 440), (230, 465), (262, 400), (330, 360), (395, 325), (290, 328), (225, 292)], []),
    ('hat', [(490, 80), (815, 80), (815, 215), (770, 240), (725, 240), (690, 230), (600, 228), (575, 240), (540, 240), (490, 215)], []),
    ('head', [(490, 200), (815, 200), (815, 235), (765, 262), (762, 292), (560, 292), (545, 262), (490, 235)],
     [(555, 245), (556, 210), (572, 172), (600, 146), (632, 133), (660, 130), (690, 135), (720, 150), (742, 178), (754, 212), (755, 245), (745, 330), (575, 330)]),
    ('fore_l', [(380, 520), (412, 528), (440, 560), (505, 562), (498, 610), (472, 680), (466, 750), (375, 750)], []),
    ('arm_l', [(470, 385), (512, 385), (512, 470), (506, 575), (440, 570), (395, 535), (425, 440)], [(470, 330), (560, 330), (570, 470), (506, 590), (430, 585), (425, 470)]),
    ('torso', [(470, 380), (520, 300), (600, 290), (770, 285), (800, 325), (775, 400), (792, 500), (780, 530), (835, 560), (835, 682), (700, 675),
               (695, 598), (650, 592), (590, 612), (512, 636), (505, 560), (512, 470), (512, 385)],
     [(510, 310), (775, 295), (760, 400), (520, 420)]),
    ('arm_r', [(765, 300), (850, 330), (890, 400), (930, 450), (900, 500), (790, 505), (770, 400)], [(730, 320), (800, 315), (925, 430), (915, 480), (880, 495), (740, 480)]),
    ('coat_l', [(520, 590), (660, 590), (652, 660), (640, 760), (622, 870), (615, 985), (540, 940), (470, 870), (335, 980), (335, 900), (470, 700)],
     [(530, 560), (664, 560), (650, 680), (560, 700)]),
    ('coat_r', [(660, 590), (835, 590), (870, 740), (925, 900), (915, 925), (880, 970), (840, 925), (800, 880), (745, 885), (665, 970), (668, 900), (682, 800), (672, 680)],
     [(656, 560), (810, 560), (835, 690), (690, 700)]),
    ('lining', [(590, 600), (720, 600), (720, 940), (590, 940)], [(560, 600), (760, 600), (740, 860), (700, 900), (600, 900), (570, 860)]),
    ('foot_l', [(360, 1085), (560, 1085), (560, 1200), (360, 1200)], []),
    ('foot_r', [(720, 1085), (930, 1085), (930, 1200), (720, 1200)], []),
    ('shin_l', [(430, 860), (580, 860), (560, 1100), (430, 1100)], [(455, 850), (565, 850), (550, 960), (520, 1110), (450, 1110), (455, 960)]),
    ('shin_r', [(700, 860), (860, 860), (850, 1100), (730, 1100)], [(712, 850), (832, 850), (832, 960), (840, 1110), (765, 1110), (735, 960)]),
]
THIGHS = {'thigh_l': [(510, 600), (640, 600), (625, 760), (570, 940), (455, 940), (470, 760)], 'thigh_r': [(665, 600), (800, 600), (838, 760), (835, 940), (715, 940), (690, 760)]}


# Écharpe à retirer des bustes des autres cases : la nôtre bouge.
SCARF = {4: [(380, 305), (440, 330), (540, 290), (600, 280), (680, 262), (748, 280), (752, 303), (690, 338), (640, 372), (600, 397), (560, 415), (480, 408), (380, 408)],
         8: [(380, 262), (470, 292), (500, 285), (560, 262), (650, 252), (728, 272), (728, 294), (680, 318), (620, 343), (560, 380), (500, 384), (380, 390)],
         12: [(380, 272), (480, 300), (530, 283), (640, 268), (748, 285), (742, 303), (690, 338), (620, 374), (570, 405), (480, 400), (380, 400)]}
# Pièces prises dans les autres cases : case, contour, zones à compléter, décalage.
OTHERS = {
    # Double revolver : buste et deux bras.
    'dual_body': (4, [(500, 300), (560, 285), (770, 285), (800, 315), (806, 360), (800, 420), (800, 470), (780, 530), (835, 560), (835, 682), (700, 675), (700, 598),
                      (650, 592), (590, 612), (505, 645), (505, 560), (512, 500), (518, 440), (500, 400), (505, 330)], [], (-8, -4)),
    'dual_arm_r': (4, [(800, 330), (830, 350), (850, 380), (865, 375), (895, 395), (912, 430), (900, 472), (850, 497), (800, 482), (800, 400)],
                   [[(750, 375), (806, 350), (806, 480), (755, 470)], [(855, 350), (908, 350), (908, 410), (870, 410)]], (-8, -4)),
    'dual_fore_r': (4, [(845, 303), (920, 303), (924, 400), (922, 440), (903, 452), (890, 415), (860, 385), (845, 375)], [[(856, 268), (912, 268), (914, 330), (856, 330)]], (-8, -4)),
    'dual_gun_r': (4, [(830, 78), (888, 78), (902, 210), (938, 260), (938, 302), (915, 311), (850, 311), (832, 275)], [], (-8, -4)),
    'dual_arm_l': (4, [(395, 412), (522, 405), (518, 472), (470, 492), (430, 487), (395, 450)], [[(445, 335), (545, 320), (530, 470), (440, 480)]], (-8, -4)),
    'dual_fore_l': (4, [(398, 302), (482, 302), (482, 345), (470, 350), (405, 330)], [[(408, 272), (474, 272), (478, 395), (420, 405), (404, 340)]], (-8, -4)),
    'dual_gun_l': (4, [(452, 78), (502, 78), (498, 235), (498, 280), (480, 306), (410, 306), (393, 280), (400, 230), (428, 180)], [], (-8, -4)),
    # Fusil : buste, bras droit, arme et main.
    'shot_body': (8, [(480, 300), (560, 275), (700, 265), (750, 303), (790, 330), (800, 360), (796, 440), (760, 500), (750, 520), (792, 545), (802, 690), (664, 680), (672, 592),
                      (620, 585), (560, 605), (480, 640), (500, 560), (452, 490), (452, 450), (488, 440), (484, 385), (470, 370)], [], (24, 8)),
    'shot_arm': (8, [(795, 343), (815, 350), (850, 358), (892, 385), (902, 400), (897, 430), (840, 464), (785, 453), (790, 400)],
                 [[(745, 380), (800, 355), (800, 452), (748, 445)], [(820, 335), (885, 350), (890, 395), (830, 380)]], (24, 8)),
    'shot_fore': (8, [(815, 288), (838, 281), (862, 285), (882, 320), (905, 350), (905, 385), (890, 397), (860, 365), (810, 346)], [[(824, 250), (858, 250), (868, 300), (818, 300)]], (24, 8)),
    'shot_gun': (8, [(713, 242), (750, 225), (772, 202), (800, 188), (850, 180), (925, 133), (960, 138), (980, 168), (976, 186), (880, 246), (866, 252), (861, 286), (835, 284),
                     (815, 292), (795, 275), (780, 278), (745, 302), (722, 292), (710, 264)], [], (24, 8)),
    # Carabine.
    'carb_body': (12, [(485, 310), (560, 283), (740, 283), (762, 300), (797, 325), (802, 350), (792, 430), (776, 450), (770, 520), (802, 545), (827, 690), (690, 680), (695, 590),
                       (640, 585), (580, 605), (495, 650), (510, 570), (450, 500), (450, 465), (468, 440), (466, 400), (475, 385)], [], (4, 0)),
    'carb_arm': (12, [(798, 328), (850, 345), (880, 365), (894, 375), (887, 410), (840, 439), (783, 431), (790, 380)],
                 [[(748, 365), (800, 340), (800, 432), (753, 430)], [(815, 320), (880, 325), (886, 375), (830, 355)]], (4, 0)),
    'carb_fore': (12, [(812, 263), (838, 257), (864, 261), (882, 300), (902, 335), (900, 360), (886, 372), (850, 340), (806, 327)], [[(822, 228), (860, 228), (866, 275), (816, 275)]], (4, 0)),
    'carb_gun': (12, [(713, 256), (758, 215), (800, 190), (835, 168), (890, 143), (975, 92), (1005, 85), (1025, 108), (1017, 132), (985, 137), (915, 182), (885, 217), (868, 237),
                      (864, 263), (835, 261), (818, 270), (800, 255), (770, 270), (758, 303), (722, 292)], [], (4, 0)),
    # Bras levé du tir au revolver.
    'aim_arm': (3, [(738, 283), (765, 283), (805, 262), (850, 280), (875, 300), (858, 345), (815, 392), (816, 440), (798, 462), (758, 482), (752, 400), (742, 340)],
                [(790, 255), (850, 255), (860, 300), (800, 300)], (-20, -20)),
    'aim_fore': (3, [(755, 288), (775, 245), (795, 235), (812, 200), (850, 194), (885, 205), (884, 240), (890, 300), (872, 314), (852, 288), (808, 270)],
                 [(822, 165), (872, 165), (876, 215), (815, 215)], (-20, -20)),
    'aim_gun': (3, [(795, 0), (910, 0), (910, 190), (882, 212), (850, 197), (808, 202), (795, 130)], [], (-20, -20)),
    # Bottes au talon levé, semelle visible.
    'up_l': (1, [(540, 1035), (645, 1035), (645, 1120), (628, 1142), (655, 1155), (655, 1205), (535, 1205), (532, 1152), (495, 1120), (495, 1070)], [], (0, 0)),
    'up_r': (2, [(608, 1035), (705, 1035), (715, 1150), (695, 1165), (695, 1200), (555, 1200), (555, 1150), (590, 1138), (606, 1090)], [], (0, 0)),
}


def mask(points, soft=1.0):
    im = Image.new('L', (N, N))
    for shape in points if points and isinstance(points[0], list) else [points] if points else []:
        ImageDraw.Draw(im).polygon([(x * N / U, y * N / U) for x, y in shape], fill=255)
    return np.asarray(im.filter(ImageFilter.GaussianBlur(soft)) if soft else im).astype(np.float32) / 255


def spread(image, known):
    """Prolonge l'image hors de `known` par la couleur connue la plus proche."""
    near = ndimage.distance_transform_edt(~known, return_distances=False, return_indices=True)
    full = image[near[0], near[1]]
    smooth = np.stack([ndimage.gaussian_filter(full[..., i], 2.5) for i in range(3)], -1)
    return np.where(known[..., None], image, smooth)


def load(path, mode, cell=0):
    sheet = Image.open(path).convert(mode)
    x, y = int(cell % 4 * 313.5), int(cell // 4 * 313.5)
    return np.asarray(sheet.crop((x, y, x + 313, y + 313)).resize((N, N), Image.LANCZOS)).astype(np.float32)


def figure(cell):
    ink, relief = load(sys.argv[1], 'RGBA', cell), load(sys.argv[2], 'RGB', cell)
    alpha = np.clip(ink[..., 3] / 255, 0, 1)
    rgb = ink[..., :3]
    # Liseré turquoise discret, posé une fois autour de la silhouette entière.
    r = .006 * N
    edge = np.maximum.reduce([ndimage.shift(alpha, s, order=1) for s in ((0, r), (0, -r), (r / 2, 0), (-r, 0))]) * .45
    whole = alpha + edge * (1 - alpha)
    colour = np.where(whole[..., None] > .003, (rgb * alpha[..., None] + TEAL / 1.5 * (edge * (1 - alpha))[..., None]) / np.maximum(whole, .003)[..., None], rgb)
    return rgb, relief, alpha, whole, colour


def main():
    out = Path(sys.argv[3])
    out.mkdir(parents=True, exist_ok=True)
    rgb, relief, alpha, whole, colour = figure(0)

    left = np.ones((N, N), np.float32)
    owner = {}
    for name, shape, _ in PIECES:
        owner[name] = mask(shape) * left
        left = left * (1 - mask(shape))
    # Les pixels oubliés, dont le liseré, reviennent à la pièce la plus proche.
    names = [p[0] for p in PIECES]
    stack = np.stack([owner[n] for n in names])
    solid = stack.max(0) > .5
    near = ndimage.distance_transform_edt(~solid, return_distances=False, return_indices=True)
    best = stack.argmax(0)[near[0], near[1]]
    for i, n in enumerate(names):
        owner[n] = np.maximum(owner[n], (best == i) * left)

    done = {}
    for name, _, under in PIECES:
        own = owner[name] * (alpha if name == 'lining' else whole)
        known = (owner[name] > .9) & (alpha > .97)
        fill = mask(under) if under else np.zeros((N, N), np.float32)
        full = np.maximum(own, fill * (alpha > .5 if name in ('coat_l', 'coat_r') else 1.0))
        paint = spread(rgb, known)
        light = spread(relief, known)
        # Le liseré ne déborde pas dans les zones complétées.
        seen = ((owner[name] > .02) & ((alpha > .5) | (fill < .5)))[..., None]
        done[name] = (np.where(seen, colour, paint), full, np.where(seen & (alpha[..., None] > .5), relief, light))
    # Crâne sans chapeau : les mèches de la nuque, seules dessinées, en éventail.
    k = N / U
    paint, full, light = done['head']
    ys, xs = np.mgrid[0:N, 0:N] / k
    turn = np.arctan2(238 - ys, xs - 655)
    reach = np.hypot((xs - 655) / 100, (ys - 238) / 110)
    dome = (ys < 243) & (full > .01)
    rows = np.clip((262 - 20 * np.abs((reach * 1.6) % 2 - 1)) * k, 0, N - 1)
    cols = np.clip((738 - 166 * (turn / np.pi)) * k, 0, N - 1)
    lit = .8 + .4 * np.clip((reach - .55) / .4, 0, 1)
    for i in range(3):
        strand = ndimage.map_coordinates(rgb[..., i], [rows, cols], order=1)
        paint[..., i] = np.where(dome, strand * lit + (10, 6, 5)[i], paint[..., i])
    slope = np.stack([128 + 80 * np.cos(turn) * np.clip(reach, 0, 1), 128 + 80 * np.sin(turn) * np.clip(reach, 0, 1), np.full((N, N), 215.0)], -1)
    done['head'] = (paint, full, np.where(dome[..., None], slope, light).astype(np.float32))
    for name, shape in THIGHS.items():
        side = name[-1]
        base = done['shin_' + side]
        k = N / U
        paint, light = base[0].copy(), base[2].copy()
        top, low = int(885 * k), int(935 * k)
        for y in range(int(590 * k), top + 1):
            turn = (top - y) % (2 * (low - top))
            row = top + (turn if turn < low - top else 2 * (low - top) - 1 - turn)
            shade = .55 + .3 * (y / k - 590) / 300
            paint[y] = base[0][row] * shade
            light[y] = base[2][row]
        done[name] = (paint, mask(shape), light)

    # Contrôle : au repos, empilées, les pièces redonnent la planche.
    # Le chapeau d'abord posé, puis la chevelure cachée dessous.
    order = ['thigh_l', 'thigh_r', 'shin_l', 'shin_r', 'foot_l', 'foot_r', 'lining', 'arm_r', 'arm_l', 'coat_l', 'coat_r', 'torso', 'fore_l', 'head', 'hat', 'scarf', 'fore_r', 'gun']
    back = np.full((N, N, 3), 110, np.float32)
    seen = back.copy()
    for name in order:
        c, a, _ = done[name]
        seen = seen * (1 - a[..., None]) + c * a[..., None]
    wanted = back * (1 - whole[..., None]) + colour * whole[..., None]
    gap = np.abs(seen - wanted).max(-1)
    print('écart au repos : moyenne %.2f, plus de 24 : %.2f %% du corps' % (gap[whole > .1].mean(), 100 * (gap[whole > .1] > 24).mean()))
    Image.fromarray(np.concatenate([wanted, seen, np.repeat(gap[..., None], 3, -1) * 2], 1).clip(0, 255).astype('uint8')).save(out / 'controle.png')

    shift = dict.fromkeys(order, (0, 0))
    for name, (cell, shape, under, move) in OTHERS.items():
        rgb, relief, alpha, whole, colour = figure(cell)
        own, fill = mask(shape), mask(under)
        if name.endswith('body'):
            gone = mask(SCARF[cell])
            fill = np.maximum(fill, own * gone * (alpha > .5))
            own = own * (1 - gone)
        known = (own > .9) & (alpha > .97)
        seen = ((own > .02) & ((alpha > .5) | (fill < .5)))[..., None]
        done[name] = (np.where(seen, colour, spread(rgb, known)), np.maximum(own * whole, fill), np.where(seen & (alpha[..., None] > .5), relief, spread(relief, known)))
        order.append(name)
        shift[name] = move

    # Planche des pièces, marge de 4 pixels.
    boxes = {}
    for name in order:
        ys, xs = np.where(done[name][1] > .01)
        boxes[name] = [max(0, xs.min() - 4), max(0, ys.min() - 4), min(N, xs.max() + 5), min(N, ys.max() + 5)]
    wide, x, y, tall, place = 1200, 0, 0, 0, {}
    for name in sorted(order, key=lambda n: boxes[n][1] - boxes[n][3]):
        w, h = boxes[name][2] - boxes[name][0], boxes[name][3] - boxes[name][1]
        if x + w > wide:
            x, y, tall = 0, y + tall, 0
        place[name] = (x, y)
        x, tall = x + w, max(tall, h)
    sheet, normal = np.zeros((y + tall, wide, 4), np.float32), np.zeros((y + tall, wide, 3), np.float32)
    normal[:] = (128, 128, 255)
    data = {}
    for name in order:
        x0, y0, x1, y1 = boxes[name]
        px, py = place[name]
        c, a, n = done[name]
        sheet[py:py + y1 - y0, px:px + x1 - x0] = np.dstack([c, a * 255])[y0:y1, x0:x1]
        normal[py:py + y1 - y0, px:px + x1 - x0] = n[y0:y1, x0:x1]
        data[name] = {'region': [int(v) for v in (px, py, x1 - x0, y1 - y0)], 'corner': [round(x0 * U / N + shift[name][0], 1), round(y0 * U / N + shift[name][1], 1)]}
    Image.fromarray(sheet.clip(0, 255).astype('uint8')).save(out / 'pieces.webp', lossless=True, exact=True)
    Image.fromarray(normal.clip(0, 255).astype('uint8')).save(out / 'pieces_n.webp', lossless=True)
    (out / 'pieces.json').write_text(json.dumps({'unites': U / N, 'pieces': data}, indent=1), 'utf8')
    print(sheet.shape)


main()
