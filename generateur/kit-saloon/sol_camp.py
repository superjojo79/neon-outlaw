"""Détails posés à plat sur le sol du camp : ornières, pas, ligne de tir, câbles et débris.
usage : python sol_camp.py <dossier> ; puis node rendre.js sur les SVG produits. 100 px/m, le haut de l'image est au loin."""
import importlib.util
import sys
from math import cos, sin, pi
from pathlib import Path
sys.dont_write_bytecode = True
_spec = importlib.util.spec_from_file_location('camp', Path(__file__).parent / 'camp_prison.py')
c = importlib.util.module_from_spec(_spec); _spec.loader.exec_module(c)
Art, INK = c.Art, c.INK


def ligne(a, d, coul, e, o=1.0, tirets=''):
    t = f' stroke-dasharray="{tirets}"' if tirets else ''
    a.add(f'<path d="{d}" fill="none" stroke="{coul}" stroke-width="{e}" stroke-linecap="round" opacity="{o}"{t}/>')


def ornieres(p):
    "2,2 m x 9 m : passage de la roulotte"
    a = Art(220, 900, 601)
    for x in (48, 164):
        d = f'M{x},896 C{x - 14},620 {x + 30},380 {x - 6},6'
        ligne(a, d, '#3a1c18', 30, .7); ligne(a, d, '#1e0e0e', 30, .75, '7 15'); ligne(a, d.replace(f'M{x},', f'M{x + 15},'), '#e8b080', 6, .6)
    a.save(p)


def pas(p):
    "1,2 m x 5 m : traces de bottes"
    a = Art(120, 500, 603); r = a.r
    for i in range(11):
        x = 38 + (i % 2) * 44 + r.uniform(-7, 7); y = 470 - i * 43 + r.uniform(-6, 6)
        a.add(f'<g transform="rotate({r.uniform(-12, 12):.0f} {x:.0f} {y:.0f})" opacity=".85">'
              f'<ellipse cx="{x:.0f}" cy="{y:.0f}" rx="9" ry="16" fill="#3c2019"/><ellipse cx="{x:.0f}" cy="{y + 22:.0f}" rx="7" ry="7" fill="#3c2019"/></g>')
    a.save(p)


def douille(a, x, y, t):
    a.add(f'<g transform="rotate({t:.0f} {x:.0f} {y:.0f})"><rect x="{x - 11:.0f}" y="{y - 4:.0f}" width="22" height="9" rx="3" fill="#c89a48" stroke="{INK}" stroke-width="2.5"/></g>')


def caillou(a, x, y, R):
    q = [(x + cos(k * pi / 3) * R * a.r.uniform(.7, 1.2), y + sin(k * pi / 3) * R * a.r.uniform(.5, .9)) for k in range(6)]
    a.poly([(u + 2, v + 4) for u, v in q], '#4a2a24', .8); a.poly(q, a.r.choice(['#b98660', '#8a5a44', '#a06e50']))


def douilles(p):
    "2 m x 2 m : douilles de l'entraînement et cailloux"
    a = Art(200, 200, 607); r = a.r
    for _ in range(14):
        douille(a, r.gauss(100, 34), r.gauss(100, 34), r.uniform(0, 180))
    for _ in range(9):
        caillou(a, r.uniform(14, 186), r.uniform(14, 186), r.uniform(5, 11))
    a.save(p)


def ligne_tir(p):
    "5,4 m x 0,5 m : planche de la ligne de tir, clouée au sol"
    a = Art(540, 50, 609); r = a.r
    for x, w in ((4, 176), (188, 160), (356, 178)):
        a.box(x, 16, w, 24, '#3c2018', .6); a.plank(x, 8, w, 24, False, ['#a06c44', '#8e5c3a'], '#e0ac70'); a.frame(x, 8, w, 24, 4)
        for u in (x + 12, x + w - 12):
            a.rivet(u, 20, 4)
    for x in (92, 270, 446):
        ligne(a, f'M{x - 16},20 L{x + 16},20', '#ecd9b4', 7, .9)
    a.save(p)


def cables(p):
    "3 m x 4 m : câbles des accumulateurs, raccord lumineux"
    a = Art(300, 400, 611)
    for d in ('M6,30 C90,60 40,180 150,210 S230,300 210,396', 'M6,70 C80,100 60,220 150,210 S270,150 292,190'):
        ligne(a, d, '#e0ac80', 13, .35); ligne(a, d, INK, 14); ligne(a, d, '#8a70ff', 4, .85)
    a.add(f'<ellipse cx="150" cy="212" rx="34" ry="22" fill="#8a70ff" opacity=".45" filter="url(#halo2)"/>')
    a.box(126, 196, 50, 32, '#4b3640'); a.frame(126, 196, 50, 32, 5)
    for x, f in ((140, '#f0a040'), (162, '#e4dcff')):
        a.add(f'<circle cx="{x}" cy="212" r="6" fill="{f}"/>')
    a.save(p)


def plaque(p):
    "1,8 m x 1,8 m : trappe métallique de l'atelier, joint violet"
    a = Art(180, 180, 613)
    a.box(6, 6, 168, 168, '#3c2420', .7)
    a.box(16, 16, 148, 148, '#7a6260'); a.frame(16, 16, 148, 148, 6)
    ligne(a, 'M28,28 H152 V152 H28 Z', '#8a70ff', 5, .9)
    for x in range(48, 140, 22):
        ligne(a, f'M{x},52 L{x - 12},128', '#4a3438', 8, .8)
    for x in (40, 140):
        for y in (40, 140):
            a.rivet(x, y, 6)
    a.poly([(16, 130), (64, 164), (16, 164)], '#a0704c', .8); a.poly([(120, 16), (164, 16), (164, 56)], '#a0704c', .7)
    a.save(p)


PIECES = {f.__name__: f for f in (ornieres, pas, douilles, ligne_tir, cables, plaque)}
if __name__ == '__main__':
    d = Path(sys.argv[1]); d.mkdir(exist_ok=True)
    for n, f in PIECES.items():
        f(d / f'sol_{n}.svg')
