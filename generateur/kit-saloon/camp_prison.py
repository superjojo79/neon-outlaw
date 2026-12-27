"""Pièces du camp de Jonas et de la prison de Cole, ajoutées au kit du saloon.
usage : python camp_prison.py <dossier> ; puis node rendre.js sur les SVG produits."""
import importlib.util
import sys
from math import cos, sin, pi
from pathlib import Path
sys.dont_write_bytecode = True
# Les deux kits ont un « dessiner.py » : celui du saloon se charge sous un autre nom.
_spec = importlib.util.spec_from_file_location('saloon', Path(__file__).parent / 'dessiner.py')
s = importlib.util.module_from_spec(_spec); _spec.loader.exec_module(s)
Art, INK, lampe_a = s.Art, s.INK, s.lampe_a

AMBRE, AMBRE2, NEON, CLAIR = '#f0a040', '#ffd27a', '#8a70ff', '#e4dcff'


def contour(a, q, f, t=7):
    a.poly(q, f)
    for i in range(len(q)):
        a.ink(*q[i], *q[(i + 1) % len(q)], t)


def lueur(a, x, y, rx, ry, c=AMBRE, o=.45):
    a.add(f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" fill="{c}" opacity="{o}" filter="url(#halo2)"/>')


def rond(a, x, y, r, f, t=7):
    a.add(f'<circle cx="{x:.0f}" cy="{y:.0f}" r="{r}" fill="{f}" stroke="{INK}" stroke-width="{t}"/>')


def etoile(a, x, y, R, f='#f0b050'):
    q = [(x + cos(-pi / 2 + k * pi / 5) * (R if k % 2 == 0 else R * .44),
          y + sin(-pi / 2 + k * pi / 5) * (R if k % 2 == 0 else R * .44)) for k in range(10)]
    lueur(a, x, y, R, R, f, .4)
    contour(a, q, f, max(3, R * .12))


def affiche(a, x, y, w, h, tour=0):
    a.add(f'<g transform="rotate({tour} {x + w / 2} {y + h / 2})">')
    contour(a, [(x, y), (x + w, y), (x + w, y + h), (x, y + h * .96)], '#c9a878', 4)
    a.box(x + w * .15, y + h * .1, w * .7, h * .1, '#5a2414')
    a.add(f'<circle cx="{x + w * .5}" cy="{y + h * .45}" r="{w * .17}" fill="#6a3f30"/>')
    a.box(x + w * .22, y + h * .36, w * .56, h * .05, '#3f201f')
    a.box(x + w * .2, y + h * .74, w * .6, h * .05, '#5a2414'); a.box(x + w * .3, y + h * .84, w * .4, h * .05, '#5a2414')
    a.add('</g>')


def sable(p):
    "4 m x 4 m, raccordable"
    a = Art(1024, 1024, 307); r = a.r; N = 1024

    def wrap(f, x, y, m):
        for i in (-N, 0, N):
            for j in (-N, 0, N):
                if -m < x + i < N + m and -m < y + j < N + m:
                    f(x + i, y + j)
    for _ in range(230):
        x, y, L, h = r.uniform(0, N), r.uniform(0, N), r.uniform(60, 170), r.uniform(12, 40)
        q = [(cos(k * pi / 6) * L * r.uniform(.7, 1.1), sin(k * pi / 6) * h * r.uniform(.6, 1.1)) for k in range(12)]
        c = r.choice(['#9a6448', '#8a5640', '#a66e4c', '#915c43'])
        wrap(lambda X, Y: a.poly([(X + u, Y + v) for u, v in q], c, .45), x, y, 190)
    for _ in range(120):   # rides laissées par le vent
        x, y, L = r.uniform(0, N), r.uniform(0, N), r.uniform(50, 150)
        def f(X, Y):
            a.add(f'<path d="M{X:.0f},{Y:.0f} q{L / 2:.0f},{-14} {L:.0f},0" fill="none" stroke="#c08a60" stroke-width="4" opacity=".55"/>')
            a.add(f'<path d="M{X:.0f},{Y + 7:.0f} q{L / 2:.0f},{-14} {L:.0f},0" fill="none" stroke="#6a4032" stroke-width="3" opacity=".55"/>')
        wrap(f, x, y, 180)
    for _ in range(240):
        x, y, R = r.uniform(0, N), r.uniform(0, N), r.uniform(3, 9)
        q = [(cos(k * pi / 3) * R * r.uniform(.7, 1.1), sin(k * pi / 3) * R * r.uniform(.55, .85)) for k in range(6)]
        def f(X, Y):
            a.poly([(X + u * 1.25, Y + v * 1.25 + 2) for u, v in q], '#54302a')
            a.poly([(X + u, Y + v) for u, v in q], '#ae7a54')
        wrap(f, x, y, 20)
    for _ in range(46):    # touffes sèches
        x, y = r.uniform(0, N), r.uniform(0, N)
        brins = [(r.uniform(-24, 24), r.uniform(14, 34)) for _ in range(7)]
        wrap(lambda X, Y: [a.ink(X + d * .2, Y, X + d, Y - h, 4, '#b08a50', .8) for d, h in brins], x, y, 40)
    a.save(p)
    t = Path(p).read_text().replace('<g filter="url(#main)">', '<rect width="100%" height="100%" fill="#945f45"/><g>')
    Path(p).write_text(t)


def dalles(p):
    "4 m x 4 m, raccordable : pavés irréguliers de la cour"
    a = Art(1024, 1024, 311); r = a.r; N = 1024; rang = 8; h = N / rang
    for j in range(rang):
        coupes = [r.uniform(0, 40)]
        while coupes[-1] < N - 130:
            coupes.append(coupes[-1] + r.uniform(110, 190))
        coupes.append(coupes[0] + N)
        for x0, x1 in zip(coupes, coupes[1:]):
            c = r.choice(['#5e4e56', '#63535a', '#5a4a53', '#665559', '#605058'])
            j0, j1, j2, j3 = (r.uniform(-9, 9) for _ in range(4))
            graine = r.random()
            for dx in (-N, 0):
                q = [(x0 + dx + 7 + j0, j * h + 7), (x1 + dx - 7 + j1, j * h + 9 + j2), (x1 + dx - 9, (j + 1) * h - 8 + j3), (x0 + dx + 9, (j + 1) * h - 7)]
                a.poly(q, c)
                a.ink(*q[0], *q[1], 4, '#7a666c', .7, sag=.4)
                a.ink(*q[3], *q[2], 7, '#2a1c24', .7, sag=.4)
                if graine < .4:
                    a.ink(q[0][0] + 24, q[0][1] + 20, q[0][0] + 70, q[0][1] + 66, 3, '#2a1c24', .9)
    for _ in range(500):
        x, y = r.uniform(10, N - 10), r.uniform(10, N - 10)
        a.add(f'<circle cx="{x:.0f}" cy="{y:.0f}" r="{r.choice([2, 2, 3, 5])}" fill="{r.choice(["#2a1c24", "#8a7478"])}" opacity=".7"/>')
    a.save(p)
    t = Path(p).read_text().replace('<g filter="url(#main)">', '<rect width="100%" height="100%" fill="#40313a"/><g>')
    Path(p).write_text(t)


def caravane(p):
    "5,4 m x 3,6 m, 130 px/m : la roulotte-atelier de Jonas, porte à gauche"
    a = Art(702, 468, 313); r = a.r
    for x in (270, 560):
        rond(a, x, 408, 56, '#2a1c20', 10); rond(a, x, 408, 24, '#8c6a62', 6)
    coque = [(20, 390), (16, 170), (44, 116), (110, 92), (600, 92), (664, 120), (688, 180), (686, 390)]
    contour(a, coque, '#8a7670', 10)
    for x, y, w, h, c in ((250, 100, 120, 90, '#7a5448'), (540, 300, 130, 80, '#6a6a72'), (370, 320, 90, 60, '#96805e'), (30, 300, 70, 80, '#7a5448')):
        a.box(x, y, w, h, c); a.frame(x, y, w, h, 5)
        for u in (x + 9, x + w - 9):
            for v in (y + 9, y + h - 9):
                a.rivet(u, v, 4)
    for y in (200, 292):
        a.ink(20, y, 684, y, 5)
        a.ink(24, y + 6, 680, y + 6, 3, '#c4ada0', .7)
    a.poly([(560, 96), (600, 92), (664, 120), (688, 180), (686, 390), (620, 390), (640, 180)], '#2a1a20', .4)
    # porte ouverte et lumière
    a.box(76, 168, 118, 224, '#1d0e10'); a.box(88, 180, 94, 212, AMBRE); a.poly([(88, 180), (182, 180), (182, 250), (88, 300)], AMBRE2, .7)
    a.box(96, 300, 40, 92, '#5a2414', .8); a.frame(76, 168, 118, 224, 8)
    lueur(a, 134, 300, 70, 110)
    for k in range(3):
        a.box(64 - k * 9, 392 + k * 24, 140 + k * 18, 16, '#4b2823'); a.frame(64 - k * 9, 392 + k * 24, 140 + k * 18, 16, 4)
    # fenêtres et auvent
    for x in (272, 436):
        a.window(x, 222, 110, 66, 3, 2)
    contour(a, [(240, 206), (580, 206), (612, 172), (214, 172)], '#a85a3c', 7)
    for k in range(1, 8):
        a.ink(214 + k * 50, 172, 240 + k * 42.5, 206, 5, '#e0a06a')
    for k in range(9):
        a.poly([(240 + k * 37.8, 206), (259 + k * 37.8, 228), (278 + k * 37.8, 206)], '#8c4630')
    # toit : bagages, mât, câbles violets
    for x, y, w, h, c in ((150, 46, 110, 48, '#5a4030'), (270, 62, 80, 32, '#43303a'), (452, 40, 96, 54, '#6a4a34')):
        a.box(x, y, w, h, c); a.frame(x, y, w, h, 6); a.ink(x + 4, y + 8, x + w - 4, y + 8, 3, '#c79a68')
    a.ink(626, 100, 640, 6, 8, '#4b3640'); a.ink(58, 112, 52, 30, 8, '#4b3640')
    s.cable(a, 52, 32, 150, 50, 40); s.cable(a, 260, 52, 452, 46, 46); s.cable(a, 548, 46, 640, 8, 30)
    s.tube(a, [(110, 108), (200, 134), (330, 112), (470, 140), (600, 110)], NEON, 6)
    lampe_a(a, 232, 250, .8)
    a.ink(686, 372, 700, 384, 12, '#4b3640'); a.box(640, 390, 14, 66, '#4b3640'); a.frame(640, 390, 14, 66, 4)
    a.save(p)


def tente(p):
    "4,4 m x 3 m, 130 px/m : toile ouverte, lumière à droite"
    a = Art(572, 390, 317); r = a.r
    a.ink(286, 0, 286, 70, 9, '#4b2823')
    contour(a, [(14, 384), (60, 190), (286, 48), (512, 190), (558, 384)], '#8e6248', 9)
    a.poly([(286, 48), (512, 190), (558, 384), (430, 384)], '#3a1a22', .4)
    for x, y in ((60, 190), (170, 119), (402, 119), (512, 190)):
        a.ink(286, 48, x, y, 5)
    for x0, x1 in ((90, 70), (170, 150), (250, 236)):
        a.ink(x0, 190, x1, 380, 4, '#5c3a2e')
    # ouverture
    contour(a, [(330, 384), (398, 150), (492, 384)], '#2a1216', 7)
    a.poly([(346, 384), (399, 176), (476, 384)], AMBRE); a.poly([(362, 384), (400, 240), (452, 384)], AMBRE2, .8)
    a.poly([(398, 150), (330, 384), (372, 384)], '#a8785a'); a.ink(398, 150, 372, 384, 6)
    lueur(a, 410, 310, 70, 90)
    for x, y, w, h in ((80, 250, 90, 70), (196, 214, 70, 56)):
        a.box(x, y, w, h, '#a88a62'); a.frame(x, y, w, h, 4)
        for u in range(x + 8, x + w, 14):
            a.ink(u, y - 5, u + 4, y + 6, 3); a.ink(u, y + h - 5, u + 4, y + h + 6, 3)
    for x0, x1 in ((14, 0), (558, 570)):
        a.ink(x0, 370, x1, 388, 7, '#c79a68')
    lampe_a(a, 318, 214, .75)
    a.save(p)


def feu(p):
    "1,8 m x 1,9 m, 150 px/m : feu, trépied et cafetière"
    a = Art(270, 285, 331)
    lueur(a, 135, 215, 96, 70, '#ff8a30', .55)
    for x0, x1 in ((40, 135), (230, 135)):
        a.ink(x0, 272, x1, 28, 9, '#2a1a1a'); a.ink(x0 + 3, 272, x1 + 3, 28, 3, '#b08458')
    for x, y, t in ((70, 252, -14), (116, 258, 16)):
        a.add(f'<g transform="rotate({t} {x + 50} {y})">'); a.box(x, y - 9, 104, 20, '#4a2a1e'); a.frame(x, y - 9, 104, 20, 4); a.add('</g>')
    for q, c in (([(76, 246), (92, 186), (112, 214), (132, 132), (156, 204), (174, 172), (196, 246)], '#e8501e'),
                 ([(96, 246), (114, 204), (126, 222), (140, 170), (160, 220), (176, 246)], AMBRE),
                 ([(116, 246), (134, 206), (146, 228), (156, 216), (162, 246)], '#ffe9a8')):
        a.poly(q, c)
    a.ink(135, 30, 135, 120, 5, '#2a1a1a')
    contour(a, [(108, 120), (162, 120), (170, 168), (100, 168)], '#5a6068', 6)
    a.ink(162, 134, 190, 126, 8, '#43303a'); a.ink(116, 132, 118, 158, 4, '#b8c0c8')
    for x, y, R in ((48, 264, 22), (84, 274, 20), (124, 278, 22), (168, 276, 20), (206, 270, 23), (232, 254, 17)):
        contour(a, [(x - R, y + 4), (x - R * .5, y - R * .6), (x + R * .6, y - R * .5), (x + R, y + 3), (x, y + R * .35)], '#6a5458', 5)
    a.save(p)


def etabli(p):
    "1,6 m x 1,2 m, 150 px/m : caisse de tir et bouteilles"
    a = Art(240, 180, 337)
    s.mur(a, 12, 80, 216, 98, 'brun', False, 32); a.frame(12, 80, 216, 98, 6)
    a.box(0, 66, 240, 18, '#6a3f26'); a.frame(0, 66, 240, 18, 5); a.ink(4, 70, 236, 70, 3, '#e0a05c')
    for i, x in enumerate((34, 74, 114, 154, 196)):
        c = ['#3f6a48', '#7a5a2a', '#3f6a48', '#8c4630', '#7a5a2a'][i]
        contour(a, [(x - 12, 66), (x - 12, 30), (x - 5, 18), (x - 5, 4), (x + 5, 4), (x + 5, 18), (x + 12, 30), (x + 12, 66)], c, 4)
        a.ink(x - 6, 34, x - 6, 58, 3, '#e8d8a0', .8)
    a.save(p)


def rocher(p):
    "3,4 m x 2,2 m, 100 px/m"
    a = Art(340, 220, 341)
    contour(a, [(4, 214), (26, 128), (70, 96), (92, 40), (170, 14), (222, 52), (246, 100), (304, 118), (336, 214)], '#8a4a3a', 9)
    a.poly([(170, 14), (222, 52), (246, 100), (304, 118), (336, 214), (232, 214), (206, 110)], '#4a2230', .7)
    for q in ((92, 40, 112, 130), (112, 130, 90, 212), (170, 14, 168, 80), (26, 128, 108, 132), (206, 110, 232, 212), (246, 100, 206, 110)):
        a.ink(*q, 6)
    a.ink(94, 42, 168, 18, 5, '#e08a55'); a.ink(30, 130, 70, 100, 5, '#e08a55')
    for x in (30, 64, 270, 300):
        for d in (-12, -4, 5, 13):
            a.ink(x, 216, x + d, 216 - 34 + abs(d), 4, '#b08a50')
    a.save(p)


def aiguille(p):
    "6 m x 11 m, 60 px/m : piton de grès au loin"
    a = Art(360, 660, 347); r = a.r
    contour(a, [(6, 656), (60, 500), (78, 470), (92, 190), (126, 150), (134, 40), (196, 24), (206, 120), (250, 146), (262, 430), (300, 480), (354, 656)], '#8e3f42', 9)
    a.poly([(196, 24), (206, 120), (250, 146), (262, 430), (300, 480), (354, 656), (226, 656), (188, 180)], '#541f3a', .75)
    for y in (190, 268, 340, 430, 500, 580):
        dx = (y - 150) * .06 if y < 470 else (y - 470) * .7
        a.ink(90 - dx, y, 260 + dx * .7, y + r.uniform(-8, 8), 5, '#541f3a')
        a.ink(94 - dx, y - 7, 190, y - 9, 4, '#e08a55', .8)
    for x in (130, 168, 214):
        a.ink(x, r.uniform(180, 240), x + r.uniform(-12, 12), r.uniform(360, 460), 4)
    a.save(p)


def cactus(p):
    "1,8 m x 4,2 m, 120 px/m"
    a = Art(216, 504, 349)
    def bras(q):
        P = 'M' + ' L'.join(f'{x},{y}' for x, y in q)
        for w, c in ((52, INK), (40, '#4a5a3a'), (8, '#3a462e')):
            a.add(f'<path d="{P}" fill="none" stroke="{c}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"/>')
        a.add(f'<path d="{P}" fill="none" stroke="#c8a860" stroke-width="3" opacity=".8" transform="translate(-13,-2)"/>')
    bras([(104, 282), (40, 276), (36, 170)]); bras([(116, 220), (180, 208), (182, 96)]); bras([(110, 496), (110, 40)])
    a.save(p)


def lanterne(p):
    "0,9 m x 2,6 m, 150 px/m : lanterne sur un piquet"
    a = Art(135, 390, 353)
    a.ink(46, 30, 46, 388, 18, '#4b2823'); a.ink(40, 30, 40, 388, 4, '#d08050'); a.ink(46, 44, 108, 44, 10, '#4b2823'); a.ink(46, 108, 88, 46, 8, '#4b2823')
    a.ink(100, 44, 100, 66, 5); lampe_a(a, 100, 104, .9)
    a.save(p)


def barreaux(a, x, y, w, h, n, c=AMBRE):
    "cellule : fond sombre, barreaux parcourus d'un courant ambre"
    a.box(x - 12, y - 12, w + 24, h + 24, '#43303a'); a.frame(x - 12, y - 12, w + 24, h + 24, 7)
    a.box(x, y, w, h, '#140a12')
    a.poly([(x, y + h), (x, y + h * .78), (x + w * .6, y + h * .7), (x + w, y + h * .82), (x + w, y + h)], '#3a2026')
    for i in range(n):
        X = x + (i + .5) * w / n
        a.add(f'<path d="M{X:.0f},{y} V{y + h}" stroke="{c}" stroke-width="{w / n * .5:.0f}" opacity=".3" filter="url(#halo2)"/>')
        a.ink(X, y, X, y + h, 13); a.ink(X, y + 4, X, y + h - 4, 6, c, sag=.3); a.ink(X - 1, y + 8, X - 1, y + h - 8, 2, AMBRE2, sag=.3)
    a.ink(x, y + h * .36, x + w, y + h * .36, 14, '#43303a'); a.ink(x, y + h * .36 - 4, x + w, y + h * .36 - 4, 3, '#a97a78')
    a.frame(x, y, w, h, 7)


def pierres(a, x, y, w, h, haut=46):
    a.box(x, y, w, h, '#3a2932')
    r = a.r
    for j in range(int(h / haut)):
        u = x - r.uniform(0, 60)
        while u < x + w:
            L = r.uniform(62, 124)
            x0, x1 = max(x, u + 3), min(x + w, u + L - 3)
            if x1 - x0 > 14:
                a.box(x0, y + j * haut + 3, x1 - x0, haut - 6, r.choice(['#6a545c', '#5c4750', '#735c62', '#55414b']))
                a.ink(x0 + 5, y + j * haut + 8, x1 - 6, y + j * haut + 8, 3, '#a97a78', .8)
                a.ink(x0 + 3, y + (j + 1) * haut - 4, x1 - 3, y + (j + 1) * haut - 4, 4)
            u += L


def cellules(p):
    "mur de la cour : module de 4 m x 4 m, 150 px/m, une grille au milieu"
    a = Art(600, 600, 359)
    pierres(a, 0, 40, 600, 560)
    s.corniche(a, 0, 14, 600, 34)
    barreaux(a, 176, 210, 248, 390, 6)
    a.box(150, 168, 300, 26, '#4b2823'); a.frame(150, 168, 300, 26, 5); s.tube(a, [(170, 152), (430, 152)], NEON, 6)
    affiche(a, 44, 250, 84, 116, -4); affiche(a, 476, 270, 76, 104, 5)
    for x in (0, 572):
        a.box(x, 40, 28, 560, '#4b2823'); a.frame(x, 40, 28, 560, 6); a.ink(x + 6, 46, x + 6, 594, 4, '#d08050')
    for k in range(11):   # barbelés
        x = k * 60
        a.add(f'<circle cx="{x}" cy="14" r="13" fill="none" stroke="{INK}" stroke-width="5"/>')
    s.cable(a, 0, 60, 600, 66, 60)
    a.save(p)


def bureau(p):
    "16 m x 9 m, 70 px/m : l'ancien bureau du shérif, devenu prison"
    a = Art(1120, 630, 367)
    for x, w in ((0, 300), (820, 300)):   # ailes de cellules
        pierres(a, x, 230, w, 400, 40)
        s.corniche(a, x, 206, w, 28)
        for u in (x + 42, x + 176):
            barreaux(a, u, 292, 100, 110, 4)
            barreaux(a, u, 472, 100, 110, 4)
    pierres(a, 300, 170, 520, 460, 40)
    a.poly([(330, 176), (330, 88), (432, 88), (432, 34), (688, 34), (688, 88), (790, 88), (790, 176)], '#3f201f')
    s.mur(a, 440, 42, 240, 130, 'brun'); s.mur(a, 338, 96, 94, 76, 'brun'); s.mur(a, 690, 96, 94, 76, 'brun')
    s.corniche(a, 420, 16, 280, 26); s.corniche(a, 322, 72, 112, 22); s.corniche(a, 686, 72, 112, 22); s.corniche(a, 286, 162, 548, 34)
    etoile(a, 560, 92, 42)
    s.enseigne(a, 'SHÉRIF', 560, 142, 24, c='#f0b050')
    for x in (346, 672):
        barreaux(a, x, 296, 100, 130, 4)
    for x, t in ((318, -5), (740, 4)):
        affiche(a, x, 476, 64, 92, t)
    affiche(a, 392, 488, 56, 80, 6)
    # auvent et grande porte
    a.box(488, 368, 144, 262, '#1d0e10'); s.mur(a, 500, 380, 120, 250, 'gris', True, 30); a.frame(488, 368, 144, 262, 8)
    a.box(532, 410, 56, 52, AMBRE)
    for u in (546, 560, 574):
        a.ink(u, 406, u, 466, 7)
    a.frame(532, 410, 56, 52, 5); rond(a, 604, 520, 8, '#e0a84b', 3)
    for y in (400, 530):
        a.ink(500, y, 620, y, 10, '#24181c')
    contour(a, [(300, 252), (820, 252), (850, 320), (270, 320)], '#4b3640', 7)
    for u in range(1, 16):
        a.ink(300 + u * 32.5, 252, 270 + u * 36.3, 320, 4)
    a.box(270, 318, 580, 18, '#5a2f26'); a.frame(270, 318, 580, 18, 5)
    for x in (282, 466, 640, 824):
        a.box(x, 336, 18, 294, '#4b2823'); a.frame(x, 336, 18, 294, 5); a.ink(x + 4, 340, x + 4, 626, 3, '#d08050')
    for x in (400, 720):
        a.ink(x, 336, x, 356, 4); lampe_a(a, x, 392, 1.0)
    s.tube(a, [(14, 240), (290, 240)], NEON, 6); s.tube(a, [(830, 240), (1106, 240)], NEON, 6)
    s.cable(a, 40, 206, 340, 90, 70); s.cable(a, 790, 90, 1090, 206, 70); s.boitier(a, 252, 500, 40, 64)
    a.save(p)


def mirador(p):
    "3,6 m x 10 m, 70 px/m"
    a = Art(252, 700, 373)
    for x0, x1 in ((66, 18), (186, 234)):
        a.ink(x0, 240, x1, 698, 18, '#4b2823'); a.ink(x0 - 4, 240, x1 - 4, 698, 4, '#d08050')
    for y0, y1 in ((250, 392), (392, 540), (540, 694)):
        w = lambda y: 60 + (y - 240) / 458 * 48
        a.ink(126 - w(y0), y0, 126 + w(y1), y1, 8, '#4b2823'); a.ink(126 + w(y0), y0, 126 - w(y1), y1, 8, '#4b2823')
        a.ink(126 - w(y1), y1, 126 + w(y1), y1, 10, '#5a2f26')
    s.mur(a, 34, 166, 184, 78, 'gris', True, 26); a.frame(34, 166, 184, 78, 6); a.box(24, 240, 204, 16, '#5a2f26'); a.frame(24, 240, 204, 16, 5)
    for x in (42, 196):
        a.box(x, 86, 14, 82, '#4b2823'); a.frame(x, 86, 14, 82, 4)
    a.box(56, 92, 140, 74, '#1d0e10')
    contour(a, [(14, 92), (126, 16), (238, 92)], '#4b3640', 7)
    lueur(a, 126, 132, 46, 36, AMBRE2, .8); rond(a, 126, 132, 24, '#fff0c0', 7)
    for i in range(12):
        a.add(f'<circle cx="{34 + i * 16.8:.0f}" cy="{152}" r="3" fill="{INK}"/>')
    a.ink(34, 152, 218, 152, 6, '#43303a')
    a.save(p)


PIECES = 'sable dalles caravane tente feu etabli rocher aiguille cactus lanterne cellules bureau mirador'.split()
if __name__ == '__main__':
    d = Path(sys.argv[1]); d.mkdir(exist_ok=True)
    for n in PIECES:
        globals()[n](d / f'{n}.svg')
