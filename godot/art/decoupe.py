"""Découpe les marcheurs en pièces articulées.

    python decoupe.py assets/syndicate.webp assets/marcheurs.webp assets/colosses.webp view/cuts.gd

Les contours sont en millièmes de case. Les pièces se recouvrent aux
articulations. La cape est complétée derrière les jambes et la main.
"""
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

CELL = 640
sheet = Image.open(sys.argv[1]).convert('RGBA')
side = sheet.width / 4

BANDIT = {
    'thigh_l': [(385, 560), (400, 500), (505, 470), (510, 560), (475, 640), (458, 712), (345, 718), (352, 652), (390, 645)],
    'thigh_r': [(500, 470), (630, 500), (640, 600), (645, 718), (538, 715), (530, 640), (503, 560)],
    'shin_l': [(330, 688), (458, 688), (452, 800), (415, 812), (412, 908), (298, 908), (328, 800), (318, 765)],
    'shin_r': [(530, 688), (668, 688), (662, 790), (658, 908), (563, 908), (562, 812), (528, 800)],
    'foot_l': [(250, 980), (420, 980), (414, 872), (318, 872), (255, 930)],
    'foot_r': [(555, 872), (662, 872), (730, 930), (730, 980), (555, 980)],
    'torso': [(355, 5), (645, 5), (645, 150), (612, 178), (645, 225), (705, 290), (730, 385), (690, 402), (640, 402), (628, 512),
              (560, 522), (505, 482), (455, 508), (402, 565), (390, 652), (330, 652), (325, 480), (365, 470), (368, 398),
              (345, 425), (235, 418), (240, 370), (285, 280), (330, 220), (392, 190), (375, 160), (355, 130)],
    'fore_l': [(232, 385), (362, 385), (362, 470), (310, 520), (312, 640), (250, 652), (228, 775), (172, 775), (188, 690), (203, 560), (232, 480)],
    'fore_r': [(608, 400), (702, 405), (722, 520), (716, 608), (638, 608), (625, 560), (638, 470)],
    'scarf': [(590, 165), (890, 165), (890, 425), (840, 425), (700, 290), (640, 225)],
}
ROBOT = {
    'thigh_l': [(292, 498), (430, 495), (455, 560), (455, 640), (425, 690), (300, 690), (300, 610)],
    'thigh_r': [(570, 495), (710, 498), (708, 640), (690, 700), (585, 690), (555, 610)],
    'shin_l': [(290, 636), (375, 636), (425, 668), (455, 740), (445, 888), (225, 888), (215, 800)],
    'shin_r': [(590, 660), (712, 665), (745, 800), (742, 888), (565, 888), (540, 770)],
    'foot_l': [(182, 980), (190, 930), (240, 842), (370, 842), (425, 880), (430, 980)],
    'foot_r': [(552, 980), (555, 870), (630, 848), (735, 848), (800, 930), (802, 980)],
    'pelvis': [(385, 400), (625, 400), (632, 510), (560, 540), (550, 630), (460, 630), (450, 540), (380, 510)],
    'torso': [(285, 80), (325, 20), (410, 20), (425, 120), (440, 195), (590, 195), (605, 120), (620, 20), (700, 20), (738, 100),
              (722, 200), (700, 300), (722, 420), (720, 500), (630, 512), (600, 455), (400, 455), (385, 512), (280, 505), (280, 420),
              (305, 300), (300, 200)],
    'head': [(425, 45), (590, 45), (600, 160), (590, 222), (425, 222), (415, 160)],
    'upper_l': [(150, 250), (190, 170), (262, 158), (312, 210), (312, 300), (290, 390), (255, 430), (195, 425), (180, 380), (160, 300)],
    'upper_r': [(692, 230), (720, 175), (770, 180), (842, 285), (825, 330), (830, 410), (800, 445), (735, 440), (712, 340), (690, 300)],
    'fore_l': [(55, 500), (75, 420), (140, 368), (205, 405), (275, 440), (272, 590), (258, 700), (180, 715), (95, 700), (95, 610), (60, 570)],
    'fore_r': [(722, 440), (800, 425), (845, 382), (905, 415), (945, 560), (910, 620), (912, 710), (820, 722), (752, 690), (758, 600), (720, 560)],
}
BANDIT_FIRE = [(250, 0), (900, 0), (900, 368), (775, 368), (815, 560), (715, 560), (690, 440), (662, 460), (656, 558), (600, 505), (530, 465),
               (470, 505), (412, 565), (408, 625), (352, 625), (348, 470), (368, 410), (335, 350), (262, 300)]
ROBOT_FIRE = [(130, 0), (960, 0), (960, 690), (750, 690), (742, 500), (640, 505), (600, 472), (540, 452), (400, 440), (380, 472), (318, 472),
              (325, 415), (130, 425)]


def cell(n):
    box = [round(v * side) for v in (n % 4, n // 4, n % 4 + 1, n // 4 + 1)]
    return np.asarray(sheet.crop(box).resize((CELL, CELL), Image.LANCZOS)).astype(np.float32)


def mask(points, soft=.8):
    big = Image.new('L', (CELL * 2, CELL * 2))
    ImageDraw.Draw(big).polygon([(x * CELL / 500, y * CELL / 500) for x, y in points], fill=255)
    return np.asarray(big.resize((CELL, CELL), Image.LANCZOS).filter(ImageFilter.GaussianBlur(soft))).astype(np.float32) / 255


def piece(art, shape):
    out = art.copy()
    out[..., 3] *= shape
    return out


def cape(art, hidden, back):
    """Étoffe seule. Ce que cachaient le corps et les jambes devient un dos sombre
    à plis, dans le contour `back`."""
    hole = np.clip(hidden * 1.5, 0, 1)
    rows, cols = np.mgrid[0:CELL, 0:CELL]
    fold = .75 + .25 * np.sin(cols / 11 + 1.5 * np.sin(rows / 90)) * np.clip(rows / CELL - .45, 0, .4) / .4
    fill = np.array([58, 17, 21], np.float32) * (fold * (.35 + .65 * np.clip(rows / CELL - .4, 0, .4) / .4))[..., None]
    out = art.copy()
    out[..., :3] = art[..., :3] * (1 - hole[..., None]) + fill * hole[..., None]
    out[..., 3] = art[..., 3] * (1 - hole) + 255 * mask(back) * hole
    out[..., 3] *= np.clip((rows - .40 * CELL) / 10, 0, 1)
    return out


pieces = {}
for name, art, parts in (('bandit', cell(0), BANDIT), ('robot', cell(1), ROBOT)):
    for part, points in parts.items():
        pieces[f'{name}/{part}'] = piece(art, mask(points))
rest, fire = cell(0), cell(8)
joined = lambda names: np.max([mask(BANDIT[n]) for n in names], 0)
legs = joined(['thigh_l', 'thigh_r', 'shin_l', 'shin_r', 'foot_l', 'foot_r', 'fore_r'])
cloth = rest.copy()
cloth[..., 3] *= 1 - joined(['fore_l', 'scarf'])
pieces['bandit/cape'] = cape(cloth, np.maximum(legs, joined(['torso'])),
                             [(400, 400), (640, 400), (690, 560), (680, 800), (640, 825), (600, 795), (560, 822), (500, 790), (440, 825), (400, 795),
                              (360, 820), (328, 790), (335, 640), (395, 560)])
pieces['bandit/fire'] = piece(fire, mask(BANDIT_FIRE))
stride = mask([(395, 470), (670, 470), (675, 985), (395, 985), (398, 700)])
pieces['bandit/fire_cape'] = cape(fire, np.maximum(stride, mask(BANDIT_FIRE)),
                                  [(370, 400), (665, 400), (690, 600), (680, 760), (640, 785), (590, 755), (540, 785), (480, 750), (430, 785), (395, 760),
                                   (350, 600)])
pieces['robot/fire'] = piece(cell(9), mask(ROBOT_FIRE))

# ------------------------------------------------------------------ les colosses
# Enforcer, marshal et Baron. Leur grain natif est de 313 pixels par case : 420 suffit.
# Une jambe cachée par le bouclier ou le manteau est le miroir de l'autre.
small = pieces
CELL = 420
pieces = {}


def union(shapes):
    return np.max([mask(p) for p in shapes], 0)


def mirrored(art, axis):
    """Symétrique autour de `axis`, en millièmes de case."""
    out = np.zeros_like(art)
    shift = round(2 * axis * CELL / 1000) - CELL
    flipped = art[:, ::-1]
    a, b = max(0, shift), min(CELL, CELL + shift)
    out[:, a:b] = flipped[:, a - shift:b - shift]
    return out


def cloth_of(art, hidden, removed, back, tone):
    """Manteau : retire les pièces mobiles, comble ce qu'elles cachaient d'un dos sombre."""
    out = art.copy()
    out[..., 3] *= 1 - np.clip(removed * 1.5, 0, 1)
    hole = np.clip(hidden * 1.5, 0, 1)
    rows, cols = np.mgrid[0:CELL, 0:CELL] / CELL
    fold = .75 + .25 * np.sin(cols * 58 + 1.5 * np.sin(rows * 7)) * np.clip(rows - .45, 0, .4) / .4
    fill = np.array(tone, np.float32) * (fold * (.35 + .65 * np.clip(rows - .4, 0, .4) / .4))[..., None]
    out[..., :3] = out[..., :3] * (1 - hole[..., None]) + fill * hole[..., None]
    out[..., 3] = out[..., 3] * (1 - hole) + 255 * mask(back) * hole
    out[..., 3] *= np.clip((rows - .42) * 60, 0, 1)
    # Miettes restées autour des pièces retirées.
    marks, count = ndimage.label(out[..., 3] > 20)
    if count > 1:
        sizes = ndimage.sum(np.ones_like(marks), marks, range(1, count + 1))
        out[..., 3] *= marks == 1 + int(np.argmax(sizes))
    return out


def giant(name, art, parts, cape_back=None, tone=None, axis=None, erased=None):
    shapes = {k: union(v if isinstance(v[0], list) else [v]) for k, v in parts.items()}
    arms = np.max([v for k, v in shapes.items() if k.startswith('fore')] + [np.zeros((CELL, CELL))], 0)
    for part, shape in shapes.items():
        if part in ('torso', 'skirt'):
            shape = shape * (1 - arms)
        pieces[f'{name}/{part}'] = piece(art, shape)
        if axis and part.endswith('_l') and not part.startswith('fore'):
            pieces[f'{name}/{part[:-1]}r'] = mirrored(pieces[f'{name}/{part}'], axis)
    if cape_back:
        hidden = np.max([v for k, v in shapes.items() if not k.startswith('fore')], 0)
        pieces[f'{name}/cape'] = cloth_of(art, np.maximum(hidden, mask(cape_back)), np.maximum(arms, mask(erased)) if erased else arms, cape_back, tone)


giant('enforcer', cell(3), {
    'thigh_l': [(296, 500), (345, 455), (470, 455), (478, 560), (465, 645), (440, 668), (290, 640), (300, 580)],
    'shin_l': [(293, 608), (425, 608), (448, 700), (442, 882), (222, 882), (225, 830), (248, 740), (272, 700), (262, 650)],
    'foot_l': [(188, 980), (193, 900), (240, 843), (405, 843), (430, 880), (432, 980)],
    'pelvis': [[(440, 440), (560, 440), (560, 770), (520, 750), (478, 750), (470, 640), (470, 520)], [(250, 480), (330, 480), (318, 600), (255, 615)]],
    'torso': [(440, 10), (560, 10), (612, 82), (690, 88), (742, 140), (890, 200), (890, 830), (850, 868), (565, 868), (525, 830), (540, 740),
              (535, 480), (460, 482), (380, 480), (300, 498), (262, 498), (272, 395), (318, 372), (215, 372), (180, 325), (155, 250), (200, 140),
              (290, 82), (350, 78), (440, 110)],
    'fore_l': [(68, 520), (80, 440), (105, 345), (165, 315), (215, 345), (276, 385), (276, 460), (248, 520), (252, 600), (228, 655), (150, 658),
               (90, 612), (90, 550)],
}, axis=510)
pieces['enforcer/fire'] = piece(cell(11), mask([(150, 0), (700, 0), (730, 130), (860, 188), (890, 420), (935, 700), (925, 762), (730, 798), (690, 768),
    (645, 520), (560, 470), (480, 462), (400, 452), (320, 470), (300, 495), (238, 485), (248, 400), (310, 368), (150, 345)]))
giant('marshal', cell(12), {
    'thigh_l': [(340, 545), (460, 530), (460, 700), (442, 762), (300, 738), (322, 640)],
    'thigh_r': [(538, 500), (640, 500), (692, 600), (695, 758), (526, 728), (545, 600)],
    'shin_l': [(312, 725), (442, 740), (450, 800), (434, 912), (316, 912), (322, 830)],
    'shin_r': [(518, 700), (682, 730), (690, 800), (686, 912), (514, 908), (505, 860), (512, 770)],
    'foot_l': [(296, 980), (300, 920), (328, 868), (422, 868), (432, 980)],
    'foot_r': [(508, 985), (508, 930), (545, 862), (672, 862), (700, 920), (700, 985)],
    'pelvis': [(430, 500), (575, 490), (550, 700), (452, 700)],
    'torso': [(355, 0), (660, 0), (660, 110), (765, 150), (825, 290), (812, 350), (862, 400), (855, 480), (822, 540), (980, 600), (980, 640),
              (945, 670), (850, 628), (740, 590), (690, 592), (640, 562), (560, 520), (530, 538), (352, 592), (356, 662), (294, 668), (300, 560),
              (312, 510), (290, 492), (160, 474), (138, 390), (158, 290), (138, 270), (188, 150), (300, 98), (362, 110)],
}, [(290, 480), (720, 480), (760, 650), (735, 880), (690, 862), (640, 885), (580, 860), (500, 885), (440, 862), (370, 885), (300, 862), (250, 880),
    (262, 700)], (44, 36, 36))
BOOT = {
    'thigh_l': [(395, 490), (520, 490), (535, 640), (532, 745), (385, 745), (385, 640)],
    'shin_l': [(368, 690), (532, 690), (542, 860), (505, 905), (335, 905), (322, 860), (350, 780)],
    'foot_l': [(325, 985), (330, 900), (362, 845), (480, 845), (505, 900), (508, 985)],
}
SKIRT = [[(300, 540), (440, 500), (405, 620), (368, 765), (325, 700), (268, 695), (290, 610)],
         [(505, 480), (690, 470), (725, 640), (752, 752), (650, 775), (592, 832), (562, 700), (525, 560)]]
BACK = [(300, 440), (720, 440), (760, 650), (745, 875), (690, 850), (640, 880), (580, 850), (520, 880), (460, 852), (390, 880), (320, 850), (258, 880),
        (262, 650)]
REAR_BOOT = [(505, 840), (665, 840), (665, 985), (505, 985)]
FORE_L = [(45, 480), (60, 400), (108, 362), (200, 382), (258, 440), (248, 520), (242, 600), (216, 668), (100, 655), (82, 590), (55, 560)]
FORE_R = [(950, 480), (935, 400), (890, 362), (800, 382), (742, 440), (752, 520), (758, 600), (784, 668), (900, 655), (918, 590), (945, 560)]
TORSO = [(100, 0), (900, 0), (900, 330), (850, 410), (745, 450), (705, 470), (722, 645), (690, 640), (600, 505), (500, 500), (400, 560), (298, 615),
         (296, 560), (322, 470), (262, 450), (150, 410), (100, 330)]
for look in (1, 2):
    giant(f'boss{look}', cell(12 + look), BOOT | {'skirt': SKIRT, 'torso': TORSO, 'fore_l': FORE_L, 'fore_r': FORE_R}, BACK, (60, 24, 42), axis=505, erased=REAR_BOOT)
giant('boss3', cell(15), {
    'thigh_l': [(330, 500), (500, 495), (512, 600), (505, 725), (300, 725), (290, 620)],
    'shin_l': [(305, 640), (505, 640), (510, 800), (485, 900), (325, 900), (318, 800), (290, 720)],
    'foot_l': [(302, 985), (310, 900), (345, 840), (465, 840), (490, 900), (495, 985)],
    'skirt': [[(275, 590), (330, 510), (380, 500), (335, 640), (250, 710)], [(505, 480), (690, 470), (715, 640), (745, 755), (650, 760), (592, 815), (560, 700), (520, 560)]],
    'torso': [(40, 0), (960, 0), (960, 290), (880, 340), (850, 420), (745, 450), (705, 470), (722, 620), (680, 615), (600, 505), (500, 500), (400, 560),
              (280, 605), (282, 560), (310, 470), (255, 450), (150, 410), (110, 340), (40, 260)],
    'fore_l': [(8, 590), (15, 520), (45, 420), (78, 362), (160, 388), (235, 430), (228, 500), (200, 560), (204, 640), (150, 675), (60, 645), (45, 600)],
    'fore_r': [(985, 590), (980, 440), (940, 362), (850, 385), (752, 425), (762, 500), (802, 570), (808, 640), (860, 675), (945, 645), (955, 590)],
}, BACK, (60, 20, 42), axis=490, erased=REAR_BOOT)
colossal = pieces


# Rangement en étagères, avec une marge contre les bavures.
def pack(pieces, side, path):
    WIDTH, PAD = 2048, 6
    boxes, crops, x, y, shelf = {}, {}, 0, 0, 0
    for name, art in pieces.items():
        ys, xs = np.where(art[..., 3] > 6)
        crops[name] = (xs.min(), ys.min(), art[ys.min():ys.max() + 1, xs.min():xs.max() + 1])
    for name in sorted(crops, key=lambda n: -crops[n][2].shape[0]):
        left, top, art = crops[name]
        h, w = art.shape[:2]
        if x + w + PAD > WIDTH:
            x, y, shelf = 0, y + shelf + PAD, 0
        boxes[name] = (x + PAD // 2, y + PAD // 2, w, h, left, top)
        x, shelf = x + w + PAD, max(shelf, h)
    atlas = np.zeros((y + shelf + PAD, WIDTH, 4), np.float32)
    for name, (bx, by, w, h, _, _) in boxes.items():
        atlas[by:by + h, bx:bx + w] = crops[name][2]
    Image.fromarray(np.clip(atlas, 0, 255).astype(np.uint8)).save(path, quality=93)
    print(path, atlas.shape)
    return [f'\t&"{name}": [Rect2({bx}, {by}, {w}, {h}), Vector2({left / side * 1000:.1f}, {top / side * 1000:.1f})],'
            for name, (bx, by, w, h, left, top) in sorted(boxes.items())]


lines = ['class_name Cuts', 'extends RefCounted', '## Produit par art/decoupe.py. Pièce : rectangle dans la planche, puis position de',
         '## son coin dans la case, en millièmes. CELL : pixels par case.', '', 'const CELL := 640.0', 'const PARTS := {']
lines += pack(small, 640, sys.argv[2]) + ['}', '', 'const GIANT_CELL := 420.0', 'const GIANTS := {']
lines += pack(colossal, 420, sys.argv[3])
open(sys.argv[4], 'w', encoding='utf8', newline='\n').write('\n'.join(lines + ['}', '']))
