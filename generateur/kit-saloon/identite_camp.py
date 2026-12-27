"""Identité du camp de Jonas : abris et matériel d'atelier cybernétique, ajoutés au kit du saloon.
usage : python identite_camp.py <dossier> ; puis node rendre.js sur les SVG produits.

Les abris gardent le volume de la caisse (1,2 m de côté) : seul le dessin change."""
import importlib.util
import sys
from math import cos, sin, pi
from pathlib import Path
sys.dont_write_bytecode = True
_spec = importlib.util.spec_from_file_location('camp', Path(__file__).parent / 'camp_prison.py')
c = importlib.util.module_from_spec(_spec); _spec.loader.exec_module(c)
s = c.s
Art, INK, contour, rond, lueur = c.Art, c.INK, c.contour, c.rond, c.lueur
AMBRE, AMBRE2, VIOLET, CLAIR = c.AMBRE, c.AMBRE2, c.NEON, c.CLAIR
BOIS = ['#6a4630', '#76503a', '#5c3c2a', '#80583c']
LAITON, LAITON2, ACIER = '#c08a3c', '#f0c06a', '#8a8088'


def re_corps(p):
    t = Path(p).read_text()
    return t[t.index('<g filter="url(#main)">') + 23:t.rindex('</g></svg>')]


def cadre(a):
    "planches, traverses et cornières : la forme reste celle d'une caisse, donc destructible"
    for i in range(6):
        a.plank(0, i * 60, 360, 60, False, BOIS, '#d09a64')
    for y in (0, 318):
        a.box(0, y, 360, 42, '#5a3a2a'); a.frame(0, y, 360, 42, 7); a.ink(6, y + 7, 354, y + 7, 4, '#e0ac70')
    for x in (0, 318):
        a.box(x, 0, 42, 360, '#66422e'); a.frame(x, 0, 42, 360, 7); a.ink(x + 7, 6, x + 7, 354, 4, '#e0ac70')
    for x in (21, 339):
        for y in (21, 339):
            a.box(x - 21, y - 21, 42, 42, LAITON); a.frame(x - 21, y - 21, 42, 42, 5); a.rivet(x, y, 7)


def cellule(a, x, y, w, h):
    lueur(a, x + w / 2, y + h / 2, w, h * .65, VIOLET, .55)
    a.box(x, y, w, h, '#4a2e8a'); a.box(x + w * .18, y + 6, w * .64, h - 12, VIOLET)
    a.box(x + w * .3, y + 14, w * .18, h - 28, CLAIR); a.frame(x, y, w, h, 5)
    a.box(x + w * .2, y - 14, w * .6, 14, LAITON); a.frame(x + w * .2, y - 14, w * .6, 14, 4)


def abri_accu(p):
    "1,2 m : caisse à accumulateurs de l'atelier"
    a = Art(360, 360, 401); cadre(a)
    a.box(62, 84, 236, 176, '#1c1016'); a.frame(62, 84, 236, 176, 8)
    for x in (84, 156, 228):
        cellule(a, x, 122, 48, 116)
    a.ink(108, 108, 180, 98, 8, LAITON); a.ink(180, 98, 252, 108, 8, LAITON)
    for y in (158, 204):
        a.ink(66, y, 294, y, 9, '#43303a'); a.ink(66, y - 3, 294, y - 3, 3, '#a97a78')
    a.box(120, 272, 120, 34, '#2a1a1a'); a.frame(120, 272, 120, 34, 5)
    for k in range(5):
        a.box(128 + k * 22, 280, 16, 18, AMBRE if k < 4 else '#4b2823')
    a.save(p)


def rouage(a, x, y, R, f=LAITON):
    q = []
    for k in range(24):
        r = R if k % 4 < 2 else R * .76
        q.append((x + cos(k * pi / 12) * r, y + sin(k * pi / 12) * r))
    contour(a, q, f, 6); rond(a, x, y, R * .34, '#2a1a1a', 5)


def abri_pieces(p):
    "1,2 m : caisse de pièces détachées, un bras mécanique arrimé dessus"
    a = Art(360, 360, 409); cadre(a)
    a.box(42, 140, 276, 92, '#8c4630'); a.frame(42, 140, 276, 92, 6)
    for x in range(52, 300, 52):
        a.poly([(x, 140), (x + 24, 140), (x - 6, 232), (x - 30, 232) if x > 60 else (x, 232)], AMBRE, .85)
    rouage(a, 96, 90, 42); rouage(a, 268, 278, 48, '#9a6a34')
    # avant-bras et main, sanglés en travers
    a.ink(84, 262, 190, 196, 46, '#2a1a1a'); a.ink(84, 262, 190, 196, 32, LAITON); a.ink(82, 254, 180, 193, 6, LAITON2)
    a.ink(190, 196, 262, 112, 38, '#2a1a1a'); a.ink(190, 196, 262, 112, 24, ACIER); a.ink(186, 188, 252, 110, 5, '#c8c0c8')
    rond(a, 190, 196, 24, LAITON2, 7); lueur(a, 190, 196, 26, 26, AMBRE, .7); rond(a, 190, 196, 9, AMBRE2, 4)
    for dx, dy in ((34, -46), (52, -24), (8, -54), (56, 6)):
        a.ink(264, 112, 264 + dx, 112 + dy, 15, '#2a1a1a'); a.ink(264, 112, 264 + dx, 112 + dy, 7, LAITON)
    for x in (130, 232):
        a.ink(x, 120, x - 4, 272, 16, '#3a2026'); a.ink(x - 4, 124, x - 8, 268, 3, '#a97a78')
    a.save(p)


def abimee(source, p, graine, lueurs):
    source(p); a = Art(360, 360, graine); a.o = [re_corps(p)]
    for x, y, R, n in ((120, 118, 46, 1), (256, 222, 40, 2), (92, 268, 24, 3)):
        troue(a, x, y, R, n)
    a.poly([(228, -4), (364, -4), (364, 64), (318, 46), (300, 70), (262, 40)], '#0a0608')
    for q in ((228, 2, 262, 40), (262, 40, 300, 70), (318, 46, 362, 64)):
        a.ink(*q, 7, '#c79a68')
    a.ink(150, 330, 210, 180, 7); a.ink(60, 60, 40, 190, 6)
    for x, y, coul in lueurs:
        for k in range(7):
            a.ink(x, y, x + cos(k * .9) * 34, y + sin(k * .9) * 30, 4, coul)
        lueur(a, x, y, 30, 26, coul, .8)
    a.save(p)


def troue(a, x, y, R, graine):
    import random
    r = random.Random(graine); n = 11
    q = [(x + cos(k * 2 * pi / n) * R * r.uniform(.55, 1.15), y + sin(k * 2 * pi / n) * R * r.uniform(.45, 1)) for k in range(n)]
    a.poly([(x + (u - x) * 1.18, y + (v - y) * 1.18) for u, v in q], '#c79a68'); a.poly(q, '#0a0608')
    for k in range(0, n, 2):
        u, v = q[k]
        a.ink(u, v, x + (u - x) * r.uniform(1.6, 2.3), y + (v - y) * r.uniform(1.6, 2.3), 6)


def debris(p, graine, eclats):
    "1,6 m x 0,55 m : planches au sol et restes du contenu"
    a = Art(480, 165, graine); r = a.r
    for k in range(13):
        x = max(52, min(428, 240 + (k - 6) * 27 + r.uniform(-14, 14))); y = r.uniform(92, 142)
        L, t, h = r.uniform(46, 96), r.uniform(-.55, .55), r.uniform(9, 14); u, v = cos(t) * L / 2, sin(t) * L / 2
        q = [(x - u, y - v - h), (x + u, y + v - h), (x + u + r.uniform(-9, 9), y + v + h * .4), (x - u + r.uniform(-9, 9), y - v + h * .4)]
        a.poly([(i, j + 7) for i, j in q], '#07040a', .7); contour(a, q, r.choice(BOIS), 5)
    eclats(a)
    a.save(p)


def restes_accu(a):
    for x, y, t in ((150, 118, -68), (300, 104, 74)):
        a.add(f'<g transform="rotate({t} {x} {y})">'); cellule(a, x - 17, y - 38, 34, 76); a.add('</g>')


def restes_pieces(a):
    rouage(a, 138, 108, 30)
    a.ink(232, 130, 336, 100, 30, '#2a1a1a'); a.ink(232, 130, 336, 100, 18, LAITON); rond(a, 336, 100, 17, LAITON2, 6)


def solaire(p):
    "3,2 m x 2,2 m, 130 px/m : panneaux bricolés et coffre de charge"
    a = Art(416, 286, 419)
    for x in (70, 330):
        a.ink(x, 130, x - 30, 282, 12, '#3a2630'); a.ink(x, 130, x + 26, 282, 12, '#3a2630')
    for x0 in (8, 214):
        q = [(x0 + 34, 16), (x0 + 194, 30), (x0 + 172, 150), (x0 + 6, 134)]
        contour(a, q, '#2c2250', 9)
        for k in range(1, 4):
            a.ink(x0 + 34 + k * 40, 16 + k * 3.5, x0 + 6 + k * 41.5, 134 + k * 4, 4, '#7a68c0', .8)
        a.ink(x0 + 20, 76, x0 + 184, 91, 4, '#7a68c0', .8)
        a.poly([(x0 + 44, 24), (x0 + 96, 29), (x0 + 40, 128), (x0 + 18, 125)], '#ffd27a', .35)
        a.ink(x0 + 34, 16, x0 + 194, 30, 5, '#f0b060')
    a.box(150, 214, 116, 68, '#66422e'); a.frame(150, 214, 116, 68, 7)
    for k in range(3):
        rond(a, 176 + k * 32, 248, 9, AMBRE if k < 2 else VIOLET, 4)
    s.cable(a, 90, 142, 158, 226, 34); s.cable(a, 326, 148, 258, 226, 30)
    a.save(p)


def mannequin(p):
    "1,2 m x 2,3 m, 150 px/m : carcasse de robot montée en cible"
    a = Art(180, 345, 421)
    a.ink(90, 230, 90, 318, 16, '#4b2823'); a.ink(90, 312, 34, 340, 14, '#4b2823'); a.ink(90, 312, 146, 340, 14, '#4b2823')
    contour(a, [(38, 108), (142, 108), (122, 238), (58, 238)], ACIER, 8)
    a.poly([(108, 112), (142, 108), (122, 238), (98, 238)], '#3a2030', .5)
    for R, f in ((40, '#d8c0a0'), (28, '#a8442c'), (16, '#d8c0a0'), (7, '#a8442c')):
        rond(a, 90, 166, R, f, 3)
    contour(a, [(60, 34), (120, 34), (128, 92), (52, 92)], '#6a6470', 7)
    a.box(62, 52, 56, 16, '#1d0e10'); a.box(70, 56, 16, 8, AMBRE2); lueur(a, 78, 60, 22, 14, AMBRE, .8)
    a.ink(90, 92, 90, 108, 16, '#2a1a1a'); a.ink(116, 34, 134, 6, 6, '#2a1a1a'); rond(a, 134, 8, 6, VIOLET, 3)
    a.ink(40, 118, 10, 196, 20, '#2a1a1a'); a.ink(40, 118, 10, 196, 9, LAITON); rond(a, 40, 118, 14, LAITON2, 6)
    a.ink(140, 118, 158, 146, 20, '#2a1a1a'); a.ink(158, 146, 148, 160, 6, AMBRE)
    for x, y in ((64, 130), (116, 212), (70, 214)):
        a.add(f'<circle cx="{x}" cy="{y}" r="7" fill="#140a12" stroke="#c8c0c8" stroke-width="3"/>')
    a.save(p)


def drone(p):
    "2,6 m x 1,3 m, 130 px/m : drone du Syndicat abattu"
    a = Art(338, 169, 431)
    a.ink(70, 128, 24, 60, 14, '#43303a'); a.ink(250, 120, 322, 96, 14, '#43303a')
    for x, y, t in ((24, 56, -24), (316, 94, 12)):
        a.add(f'<g transform="rotate({t} {x} {y})"><ellipse cx="{x}" cy="{y}" rx="40" ry="9" fill="#8a8088" stroke="{INK}" stroke-width="5"/></g>')
    contour(a, [(52, 160), (66, 108), (128, 76), (220, 80), (270, 118), (264, 160)], '#5a4a58', 8)
    a.poly([(190, 82), (220, 80), (270, 118), (264, 160), (206, 160)], '#2a1a2a', .6)
    a.ink(70, 108, 128, 80, 5, '#c09090'); a.ink(128, 80, 218, 83, 5, '#c09090')
    rond(a, 118, 122, 24, '#2a1a1a', 7); rond(a, 118, 122, 12, '#e0442c', 3); lueur(a, 118, 122, 30, 24, '#ff5030', .6)
    a.poly([(170, 90), (196, 132), (178, 128), (190, 158), (158, 122), (176, 124)], '#140a12')
    for k in range(5):
        a.ink(184, 118, 184 + cos(k * 1.3) * 26, 118 + sin(k * 1.3) * 22, 3, VIOLET)
    lueur(a, 184, 118, 24, 20, VIOLET, .7)
    a.save(p)


def borne_avis(p):
    "3,2 m x 7,4 m, 90 px/m : l'avis de recherche, projeté par une borne plantée au sol"
    a = Art(288, 666, 433)
    contour(a, [(98, 664), (112, 612), (176, 612), (190, 664)], '#4b3640', 7)
    a.ink(144, 612, 144, 560, 18, '#43303a'); a.ink(139, 612, 139, 560, 4, '#a97a78')
    a.box(112, 532, 64, 30, ACIER); a.frame(112, 532, 64, 30, 6); rond(a, 144, 532, 14, CLAIR, 4); lueur(a, 144, 528, 40, 22, VIOLET, .9)
    a.poly([(132, 530), (156, 530), (270, 402), (18, 402)], VIOLET, .2)
    for x in (18, 144, 270):
        a.ink(144, 528, x, 402, 2, CLAIR, .45)
    # panneau projeté
    a.box(14, 12, 260, 390, '#3a2470', .82)
    for y in range(20, 400, 12):
        a.ink(18, y, 270, y, 2, '#a890ff', .3)
    for x0, y0, dx, dy in ((14, 12, 1, 1), (274, 12, -1, 1), (14, 402, 1, -1), (274, 402, -1, -1)):
        a.ink(x0, y0, x0 + 44 * dx, y0, 8, CLAIR); a.ink(x0, y0, x0, y0 + 44 * dy, 8, CLAIR)
    a.add(f'<text x="144" y="78" text-anchor="middle" font-family="DejaVu Sans, sans-serif" font-weight="bold" font-size="33" fill="{CLAIR}">RECHERCHÉ</text>')
    contour(a, [(70, 160), (110, 148), (116, 108), (174, 108), (180, 148), (222, 160), (180, 170), (110, 170)], '#b8a0ff', 4)
    a.add(f'<circle cx="145" cy="198" r="40" fill="#8a70ff" stroke="{INK}" stroke-width="4"/>')
    a.box(120, 190, 18, 8, CLAIR); rond(a, 164, 194, 9, AMBRE, 3)
    contour(a, [(64, 318), (96, 252), (145, 236), (194, 252), (228, 318)], '#8a70ff', 4)
    for y, w in ((340, 180), (362, 132), (384, 96)):
        a.box(144 - w / 2, y, w, 9, CLAIR, .85)
    a.save(p)


PIECES = {
    'abri_accu': abri_accu,
    'abri_accu_abime': lambda p: abimee(abri_accu, p, 402, [(128, 148, VIOLET)]),
    'abri_accu_debris': lambda p: debris(p, 403, restes_accu),
    'abri_pieces': abri_pieces,
    'abri_pieces_abime': lambda p: abimee(abri_pieces, p, 410, [(232, 120, AMBRE2)]),
    'abri_pieces_debris': lambda p: debris(p, 411, restes_pieces),
    'solaire': solaire, 'mannequin': mannequin, 'drone': drone, 'borne_avis': borne_avis,
}
if __name__ == '__main__':
    d = Path(sys.argv[1]); d.mkdir(exist_ok=True)
    for n, f in PIECES.items():
        f(d / f'{n}.svg')
