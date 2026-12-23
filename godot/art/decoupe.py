"""Découpe le bandit et le robot en pièces articulées.

    python decoupe.py assets/syndicate.webp assets/marcheurs.webp view/cuts.gd

Les contours sont en millièmes de case. Les pièces se recouvrent aux
articulations. La cape est complétée derrière les jambes et la main.
"""
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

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

# Rangement en étagères, avec une marge contre les bavures.
boxes, x, y, shelf, WIDTH, PAD = {}, 0, 0, 0, 2048, 6
crops = {}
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
Image.fromarray(np.clip(atlas, 0, 255).astype(np.uint8)).save(sys.argv[2], quality=93)
print(atlas.shape)
lines = ['class_name Cuts', 'extends RefCounted', '## Produit par art/decoupe.py. Pièce : rectangle dans marcheurs.webp, puis', '## position de son coin dans la case, en millièmes. Une case fait %d pixels.' % CELL, '', 'const CELL := %d.0' % CELL, 'const PARTS := {']
for name, (bx, by, w, h, left, top) in sorted(boxes.items()):
    lines.append(f'\t&"{name}": [Rect2({bx}, {by}, {w}, {h}), Vector2({left / CELL * 1000:.1f}, {top / CELL * 1000:.1f})],')
open(sys.argv[3], 'w', encoding='utf8', newline='\n').write('\n'.join(lines + ['}', '']))
