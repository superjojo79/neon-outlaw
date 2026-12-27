"""Nouveau dessin de Vesper : détourage, couleurs et vues de dos, trois quarts et profil.

    python art/vesper2_dessin.py <sortie.png>      (depuis godot/)

Les planches sont des images générées (art/sources/vesper-corps-planche.png et
vesper-accessoires-planche.png). Les contours sont tracés en pixels de ces planches.
art/vesper2.py en tire les pièces du jeu.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

HERE = Path(__file__).parent
Z = 4                                   # agrandissement de travail
LISERE = np.array([240, 128, 36], np.float32)
LUEUR = np.array([232, 112, 36], np.float32)       # reflet chaud, à l'intérieur du trait
# Drap du manteau, du plus sombre au plus clair : prune.
PRUNE = [(0, (16, 6, 9)), (.30, (46, 19, 27)), (.55, (72, 31, 42)), (.80, (120, 56, 52)), (1, (212, 122, 72))]


def poly(shape, points, z=Z, soft=1.0):
    im = Image.new('L', (shape[1], shape[0]))
    ImageDraw.Draw(im).polygon([(x * z, y * z) for x, y in points], fill=255)
    a = np.asarray(im).astype(np.float32) / 255
    return ndimage.gaussian_filter(a, soft) if soft else a


def keyed(name):
    """Couleur et opacité d'une planche à fond vert. Le halo olive de la planche est pelé
    depuis le fond jusqu'au trait noir : le laiton, cerné de noir, n'est pas touché."""
    im = Image.open(HERE / 'sources' / name).convert('RGB')
    a = np.asarray(im.resize((im.width * Z, im.height * Z), Image.LANCZOS)).astype(np.float32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    ground = g - np.maximum(r, b) > 45
    halo = (g >= r * .90) & (g > b + 14) & (a.max(-1) > 55)
    for _ in range(4 * Z):
        ground |= ndimage.binary_dilation(ground) & halo
    solid = ~ground
    solid = ndimage.binary_opening(solid, iterations=1)
    a[..., 1] = np.where(g > np.maximum(r, b) + 6, np.maximum(r, b) + 6, g)      # reflet vert du fond
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    olive = (g >= r) & (g > b * 1.3) & (g > 90)                                  # halo pris dans un creux
    a[olive] *= .3
    return a, ndimage.gaussian_filter(solid.astype(np.float32), 1.2)


def lum(a):
    return a[..., 0] * .299 + a[..., 1] * .587 + a[..., 2] * .114


def ramp(v, stops):
    at = [s[0] for s in stops]
    return np.stack([np.interp(v, at, [s[1][i] for s in stops]) for i in range(3)], -1).astype(np.float32)


def dye(a, where, stops, mid=.52):
    """Teint `where` : la clarté médiane de la zone tombe à `mid` de la rampe, le trait reste noir."""
    if not (where > .5).any():
        return a
    v = lum(a)
    med = np.median(v[where > .5])
    out = ramp(np.clip(v / max(med, 1) * mid, 0, 1), stops)
    return a + (out - a) * where[..., None]


def purple(a):
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    return ndimage.binary_closing((b > g * 1.06) & (r > g * 1.02) & (b > 22), iterations=2)


def reddish(a):
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    return (r > g * 1.45) & (r > b * 1.25) & (r > 40)


def browns(a, where, k):
    """Chevelure : le noir bleuté devient brun foncé."""
    v = lum(a)[..., None]
    out = np.clip(v * np.array(k, np.float32) + np.array([8, 3, 1], np.float32), 0, 255)
    return a + (out - a) * where[..., None]


def body():
    a, al = keyed('vesper-corps-planche.png')
    shape = al.shape
    y = np.arange(shape[0])[:, None] / Z
    # Blouson : tout le violet du dessin.
    cloth = ndimage.gaussian_filter((purple(a) & (y < 420)).astype(np.float32), 1.0)
    a = dye(a, cloth * al, PRUNE, .50)
    # Cheveux des quatre vues : sombres et peu teintés, au-dessus des cols.
    heads = np.maximum.reduce([poly(shape, p) for p in (
        [(128, 40), (245, 40), (245, 160), (215, 172), (160, 172), (128, 140)],
        [(462, 40), (575, 40), (560, 100), (545, 120), (540, 165), (500, 170), (465, 140)],
        [(770, 40), (890, 40), (885, 95), (862, 80), (845, 105), (838, 140), (835, 170), (790, 170), (770, 140)],
        [(1095, 40), (1220, 40), (1220, 165), (1190, 165), (1190, 95), (1165, 80), (1140, 95), (1130, 165), (1100, 165)])])
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    hair = heads * al * ((lum(a) < 115) & (r < b * 1.45 + 6) & (lum(a) > 9) & ~purple(a))
    a = browns(a, ndimage.gaussian_filter(hair, 1.0), (1.42, .98, .70))
    return warm(a), al


def part(a, al, box):
    """Le plus grand îlot d'une zone de la planche."""
    x0, y0, x1, y1 = [v * Z for v in box]
    marks, n = ndimage.label(al[y0:y1, x0:x1] > .5)
    sizes = ndimage.sum(np.ones_like(marks), marks, range(1, n + 1))
    keep = ndimage.binary_dilation(marks == 1 + int(np.argmax(sizes)), iterations=3)
    out = np.zeros_like(al)
    out[y0:y1, x0:x1] = al[y0:y1, x0:x1] * keep
    return out


def accessories():
    a, al = keyed('vesper-accessoires-planche.png')
    hat = part(a, al, (80, 30, 440, 240))
    hat34 = part(a, al, (500, 30, 850, 240))
    side = part(a, al, (895, 30, 1280, 210))
    scarf = part(a, al, (715, 248, 1190, 445))
    scarf_flat = part(a, al, (120, 248, 612, 475))
    tails = [part(a, al, box) for box in ((140, 440, 425, 740), (540, 440, 812, 740), (868, 440, 1150, 740))]
    # Chapeau : cuir prune sombre, les clous de laiton restent.
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    brass = (g > b * 1.6) & (r > 135) & (g > 90)
    hats = np.clip(hat + hat34 + side, 0, 1)
    a = dye(a, hats * ~brass * (lum(a) > 8), [(0, (10, 5, 9)), (.45, (50, 24, 32)), (.7, (80, 42, 46)), (1, (150, 100, 92))], .44)
    # Les clous du chapeau : laiton clair, pour se lire de loin comme l'ancien galon.
    studs = ndimage.binary_dilation((hats > .5) & brass, iterations=3)
    a = a + (np.clip(a * np.array([1.6, 1.45, 1.0], np.float32), 0, 255) - a) * ndimage.gaussian_filter(studs.astype(np.float32), 1.0)[..., None]
    # Foulard : rouge profond.
    scarves = np.clip(scarf + scarf_flat, 0, 1)
    a = dye(a, scarves * (lum(a) > 14), [(0, (14, 3, 6)), (.3, (66, 8, 18)), (.55, (130, 18, 28)), (.8, (176, 36, 36)), (1, (226, 96, 72))], .53)
    # Pans : le même drap que le blouson ; la ceinture peinte dessus est coupée plus loin.
    y = np.arange(al.shape[0])[:, None] / Z
    cloth = np.clip(sum(tails), 0, 1) * (y > 502)
    a = dye(a, cloth * (lum(a) > 10), PRUNE, .48)
    return warm(a), dict(hat=hat, hat34=hat34, hat_side=side, scarf=scarf, tail_l=tails[0], tail_r=tails[1], tail_side=tails[2])


def brass(a):
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    return (r > 95) & (g > r * .62) & (g < r * .93) & (b < r * .58)


def warm(a):
    """Laiton plus chaud et plus vif."""
    k = ndimage.gaussian_filter(brass(a).astype(np.float32), 1.0)[..., None]
    return a + (np.clip(a * np.array([1.16, 1.04, .80], np.float32), 0, 255) - a) * k


def trousers(a, zone, top=336, bottom=425):
    """Le pantalon gris qui dépassait sous la ceinture devient le manteau dans l'ombre."""
    r, b = a[..., 0], a[..., 2]
    y = np.arange(a.shape[0])[:, None] / Z
    inside = np.zeros(a.shape[:2], np.float32)
    xs = [p[0] for p in zone]
    inside[:, (min(xs) - 4) * Z:(max(xs) + 6) * Z] = 1
    grey = (r - b < 30) & (b - r < 8) & (lum(a) > 26) & (lum(a) < 135) & (y > top) & (y < bottom)
    grey = ndimage.binary_closing(grey & (inside > 0), iterations=2)
    return dye(a, ndimage.gaussian_filter(grey.astype(np.float32), 1.0), PRUNE, .34)


def rim(a, al, width=1.7 * Z, force=.9, glow=.46):
    """Liseré orange de la BD, posé autour de la silhouette entière."""
    solid = al > .5
    d = ndimage.distance_transform_edt(~solid)
    # Lueur sur le tissu et le cuir, sous le trait noir, qui reste intact.
    deep = ndimage.distance_transform_edt(solid)
    near = np.clip(1 - np.abs(deep - 2.4 * Z) / (2.2 * Z), 0, 1) * glow * np.clip((lum(a) - 14) / 30, 0, 1) * solid
    a = a + (LUEUR - a) * near[..., None]
    edge = ndimage.gaussian_filter(((d > 0) & (d <= width)).astype(np.float32), 1.0) * force * (1 - al)
    out = al + edge * (1 - al)
    colour = (a * al[..., None] + LISERE * (edge * (1 - al))[..., None]) / np.maximum(out, .003)[..., None]
    return np.where(out[..., None] > .003, colour, a), np.clip(out, 0, 1)


# ------------------------------------------------------------------ vues entières
def move(a, al, shape, src, dst):
    """Amène la zone `src` (x0, y0, x1, y1) d'une planche sur `dst` d'une toile `shape`."""
    sx, sy = (dst[2] - dst[0]) / (src[2] - src[0]), (dst[3] - dst[1]) / (src[3] - src[1])
    data = (1 / sx, 0, (src[0] - dst[0] / sx) * Z, 0, 1 / sy, (src[1] - dst[1] / sy) * Z)
    size = (shape[1], shape[0])
    rgba = np.dstack([a * al[..., None], al * 255]).clip(0, 255).astype(np.uint8)
    got = np.asarray(Image.fromarray(rgba, 'RGBA').transform(size, Image.AFFINE, data, Image.BICUBIC)).astype(np.float32)
    k = got[..., 3] / 255
    return np.clip(got[..., :3] / np.maximum(k, 1 / 255)[..., None], 0, 255), k


def lay(base, top):
    (c, a), (d, b) = base, top
    out = b + a * (1 - b)
    return (d * b[..., None] + c * (a * (1 - b))[..., None]) / np.maximum(out, .003)[..., None], out


def bbox(al):
    ys, xs = np.where(al > .5)
    return xs.min() / Z, ys.min() / Z, (xs.max() + 1) / Z, (ys.max() + 1) / Z


def wear(c, al, where, fabric, strength=.9):
    """Usure du dos : le grain peint des pans, reporté sur le blouson."""
    v = lum(fabric)
    grain = np.clip((v - ndimage.gaussian_filter(v, 5 * Z)) / 60, -1, 1)
    k = 1 + grain * strength * .55
    return c * (1 + (k - 1) * where * al)[..., None]


def weave(shape, fabric, mask_):
    """Drap continu tiré d'un morceau de pan, répété en miroir."""
    ys, xs = np.where(mask_ > .9)
    cx, cy = int(np.median(xs)), int(np.percentile(ys, 55))
    r = 14 * Z
    tile = fabric[cy - r:cy + r, cx - r:cx + r]
    tile = np.concatenate([tile, tile[::-1]], 0)
    tile = np.concatenate([tile, tile[:, ::-1]], 1)
    reps = (shape[0] // tile.shape[0] + 1, shape[1] // tile.shape[1] + 1, 1)
    return np.tile(tile, reps)[:shape[0], :shape[1]]


# Par vue : cadre, ceinture et ce qui repasse devant les pans, pans, écharpe, chapeau.
VIEWS = {
    'dos': {
        'box': (0, 20, 338, 735), 'belt': 3,
        'waist': [(128, 300), (256, 300), (262, 376), (122, 376)],
        'front': [[(160, 345), (250, 357), (250, 382), (160, 368)], [(111, 342), (126, 338), (160, 342), (159, 393), (110, 391)],
                  [(250, 348), (269, 347), (276, 362), (276, 398), (251, 399)],
                  [(112, 182), (122, 215), (120, 262), (105, 300), (90, 360), (88, 450), (25, 450), (38, 340), (62, 270), (80, 215)],
                  [(268, 190), (282, 182), (305, 230), (325, 290), (348, 370), (350, 450), (295, 450), (296, 380), (285, 310), (270, 255), (262, 215)]],
        'tails': [('tail_l', (48, 344, 196, 590)), ('tail_r', (188, 344, 328, 590))],
        'scarf': (45, 132, 232, 224), 'hat': ('hat', (127, 38, 249, 100)),
    },
    'trois_quarts': {
        'box': (335, 20, 680, 735), 'belt': 3,
        'waist': [(452, 300), (573, 300), (580, 376), (445, 376)],
        'front': [[(462, 345), (558, 357), (558, 383), (462, 369)], [(433, 340), (466, 342), (464, 393), (433, 391)], [(553, 347), (589, 350), (591, 399), (553, 400)],
                  [(432, 185), (440, 220), (430, 270), (420, 320), (415, 440), (375, 445), (385, 340), (395, 260), (410, 200)],
                  [(560, 190), (585, 195), (610, 260), (652, 320), (665, 450), (625, 455), (602, 380), (585, 320), (570, 260), (555, 220)]],
        'tails': [('tail_l', (382, 346, 517, 590)), ('tail_r', (508, 346, 640, 588))],
        'scarf': (378, 132, 562, 224), 'hat': ('hat34', (455, 38, 577, 100)),
    },
    'profil': {
        'box': (665, 20, 1045, 735), 'belt': 2,
        'waist': [(775, 300), (846, 300), (848, 376), (772, 376)],
        'front': [[(772, 347), (868, 345), (868, 380), (772, 374)], [(788, 345), (829, 345), (828, 398), (787, 396)],
                  [(752, 180), (782, 190), (778, 240), (762, 280), (778, 340), (782, 385), (787, 444), (740, 450), (718, 370), (722, 300), (735, 250), (735, 200)]],
        'tails': [('tail_side', (708, 346, 846, 590))],
        'scarf': (676, 140, 862, 232), 'hat': ('hat_side', (762, 40, 894, 98)),
    },
}


def waist(fig, before, zone, top=312, bottom=376):
    """Rang par rang, le drap des pans (pris plus bas) est étiré sur la largeur de la taille."""
    c, k = fig[0].copy(), fig[1].copy()
    inside = poly(k.shape, zone, soft=2.0)
    rows, spans, srcs = [], [], []
    for y in range(top * Z, bottom * Z):
        xs = np.where(inside[y] > .5)[0]
        src = y + int((372 - top) * Z - (y - top * Z) * .35)
        cloth = np.where((fig[1][src] > .9) & purple_like(fig[0][src]))[0]
        if len(xs):
            cloth = cloth[(cloth > xs[0] - 30 * Z) & (cloth < xs[-1] + 30 * Z)]
        if len(xs) and len(cloth):
            rows.append(y)
            srcs.append(src)
            spans.append((xs[0] - 2 * Z, xs[-1] + 2 * Z, cloth[0] + 3 * Z, cloth[-1] - 3 * Z))
    spans = ndimage.gaussian_filter1d(np.array(spans, np.float32), 8 * Z, axis=0, mode='nearest')
    for y, src, (x0, x1, c0, c1) in zip(rows, srcs, spans):
        x = np.arange(int(x0), int(x1))
        at = np.interp(x, [x0, x1], [c0, c1])
        mix = inside[y, x] * np.clip((y / Z - top) / 18, 0, 1) * (before[1][y, x] > .5)
        shade = 1 - .25 * np.clip((y / Z - 330) / 22, 0, 1)
        for i in range(3):
            c[y, x, i] += (np.interp(at, np.arange(k.shape[1]), fig[0][src, :, i]) * shade - c[y, x, i]) * mix
    return c, k


def view(name, B, A):
    spec = VIEWS[name]
    a, al = B
    acc, parts = A
    shape = al.shape
    x0, y0, x1, y1 = spec['box']
    frame = np.zeros(shape, np.float32)
    frame[y0 * Z:y1 * Z, x0 * Z:x1 * Z] = 1
    fig = (a.copy(), al * frame)
    marks, n = ndimage.label(fig[1] > .5)
    sizes = ndimage.sum(np.ones_like(marks), marks, range(1, n + 1))
    fig = (fig[0], fig[1] * ndimage.binary_dilation(marks == 1 + int(np.argmax(sizes)), iterations=4))
    # Le drap des pans, pour le raccord à la taille et l'usure du dos.
    key = spec['tails'][0][0]
    src = bbox(parts[key])
    src = (src[0], 505, src[2], src[3])
    swatch = weave(shape, acc, parts[key] * (np.arange(shape[0])[:, None] / Z > 505))
    y = np.arange(shape[0])[:, None] / Z
    back = ndimage.gaussian_filter((purple_like(fig[0]) & (y > 175) & (y < 345)).astype(np.float32), 2)
    fig = (wear(fig[0], fig[1], back, swatch), fig[1])
    fig = (trousers(fig[0], spec['waist']), fig[1])
    before = fig
    for piece, dst in spec['tails']:
        src = bbox(parts[piece])
        cut = parts[piece] * (y > 505)
        fig = lay(fig, move(acc, cut, shape, (src[0], 505, src[2], src[3]), dst))
    # Manteau continu : sous le blouson, les plis des pans remontent jusqu'à son ourlet.
    fig = waist(fig, before, spec['waist'])
    for i, shape_ in enumerate(spec['front']):
        keep = poly(shape, shape_) * before[1]
        if i < spec['belt']:                        # du ceinturon, seul le cuir repasse : pas le drap
            keep = keep * (1 - ndimage.gaussian_filter(ndimage.binary_opening(purple_like(before[0]), iterations=2).astype(np.float32), 1.0))
        fig = lay(fig, (before[0], keep))
    s = parts['scarf']
    fig = lay(fig, move(acc, s, shape, bbox(s), spec['scarf']))
    h, dst = spec['hat']
    fig = lay(fig, move(acc, parts[h], shape, bbox(parts[h]), dst))
    c, k = rim(*fig)
    return c[y0 * Z:y1 * Z, x0 * Z:x1 * Z], k[y0 * Z:y1 * Z, x0 * Z:x1 * Z]


def purple_like(a):
    """Drap déjà teint en prune."""
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    return (r > g * 1.6) & (b > g * 1.2)


def main():
    B, A = body(), accessories()
    shots = [view(n, B, A) for n in VIEWS]
    h = max(s[0].shape[0] for s in shots)
    w = sum(s[0].shape[1] for s in shots)
    out = np.zeros((h, w, 3), np.float32) + np.array([196, 168, 128], np.float32)
    x = 0
    for c, k in shots:
        hh, ww = k.shape
        out[:hh, x:x + ww] = out[:hh, x:x + ww] * (1 - k[..., None]) + c * k[..., None]
        x += ww
    Image.fromarray(out.clip(0, 255).astype(np.uint8)).resize((w // 2, h // 2), Image.LANCZOS).save(sys.argv[1])


if __name__ == '__main__':
    main()
