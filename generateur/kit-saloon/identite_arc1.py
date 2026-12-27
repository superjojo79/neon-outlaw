"""Identité des lieux de l'arc 1 : abris et repères du couvre-feu, du Dernier Saloon, de la prison et de la cloche.
usage : python identite_arc1.py <dossier> ; puis node rendre.js sur les SVG produits.

Les abris gardent le volume de la caisse (1,2 m de côté) : seul le dessin change. Les barils explosifs
ne changent pas, pour rester reconnaissables."""
import importlib.util
import sys
from math import cos, sin, pi
from pathlib import Path
sys.dont_write_bytecode = True
_spec = importlib.util.spec_from_file_location('identite', Path(__file__).parent / 'identite_camp.py')
k = importlib.util.module_from_spec(_spec); _spec.loader.exec_module(k)
Art, INK, contour, rond, lueur, s, lampe_a = k.Art, k.INK, k.contour, k.rond, k.lueur, k.s, k.c.lampe_a
AMBRE, AMBRE2, VIOLET, CLAIR, LAITON, LAITON2 = k.AMBRE, k.AMBRE2, k.VIOLET, k.CLAIR, k.LAITON, k.LAITON2
ROUGE, ROUGE2, BOIS = '#b8342c', '#ff6a50', k.BOIS


def texte(a, mot, x, y, taille, f, contour_=True):
    bord = f' stroke="{INK}" stroke-width="{max(2, taille // 9)}" paint-order="stroke"' if contour_ else ''
    a.add(f'<text x="{x}" y="{y}" text-anchor="middle" font-family="DejaVu Sans, sans-serif" font-weight="bold" '
          f'font-size="{taille}" fill="{f}"{bord}>{mot}</text>')


def bloc(a, x, y, w, h, f, t=6):
    a.box(x, y, w, h, f); a.frame(x, y, w, h, t)


# ------------------------------------------------------------------- couvre-feu

def abri_syndicat(p):
    "caisse de confiscation : rubans rouges et sceau du Syndicat"
    a = Art(360, 360, 501); k.cadre(a)
    bloc(a, 54, 66, 252, 228, '#4a3a4c', 8)
    for y in (84, 252):
        a.box(58, y, 244, 26, ROUGE)
        for x in range(66, 300, 40):
            a.poly([(x, y), (x + 18, y), (x + 4, y + 26), (x - 14, y + 26) if x > 66 else (x, y + 26)], '#f0e0d0', .85)
        a.frame(58, y, 244, 26, 4)
    rond(a, 180, 180, 58, ROUGE, 8); lueur(a, 180, 180, 66, 66, ROUGE2, .5)
    contour(a, [(180, 138), (216, 204), (144, 204)], '#f0d8c0', 5)
    rond(a, 180, 184, 11, '#2a1014', 3)
    for x, y in ((76, 132), (284, 132), (76, 228), (284, 228)):
        a.rivet(x, y, 8)
    a.save(p)


def abri_planches(p):
    "volets cloués en barricade, avis de couvre-feu placardé"
    a = Art(360, 360, 505); k.cadre(a)
    bloc(a, 46, 46, 268, 268, '#24141a', 8)
    for x0, y0, x1, y1 in ((20, 70, 340, 130), (340, 196, 20, 150), (20, 300, 340, 236), (40, 24, 330, 336)):
        a.ink(x0, y0, x1, y1, 50, INK); a.ink(x0, y0, x1, y1, 37, '#80503a'); a.ink(x0, y0 - 10, x1, y1 - 10, 5, '#e0ac70')
        for x, y in ((x0, y0), (x1, y1)):
            a.rivet(x + (x1 - x0 if x == x0 else x0 - x1) * .07, y + (y1 - y0 if x == x0 else y0 - y1) * .07, 9)
    a.add('<g transform="rotate(-5 180 188)">')
    bloc(a, 104, 130, 152, 118, '#ecd9b4', 6)
    texte(a, 'COUVRE-FEU', 180, 162, 21, ROUGE, False); texte(a, '21H', 180, 220, 52, '#5a2414', False)
    a.add('</g>')
    a.save(p)


# ------------------------------------------------------------------- couvre-feu (repères)

def guetteur(p):
    "4 m x 9 m, 80 px/m : mât du couvre-feu, sirène, projecteur et panneau projeté"
    a = Art(320, 720, 511)
    for x0, x1 in ((140, 92), (180, 228)):
        a.ink(x0, 150, x1, 716, 16, '#3a2630'); a.ink(x0 - 4, 150, x1 - 4, 716, 4, '#a97a78')
    for y0, y1 in ((190, 330), (330, 480), (480, 640)):
        w = lambda y: 20 + (y - 150) / 566 * 48
        a.ink(160 - w(y0), y0, 160 + w(y1), y1, 8, '#3a2630'); a.ink(160 + w(y0), y0, 160 - w(y1), y1, 8, '#3a2630')
    bloc(a, 112, 120, 96, 44, '#5a4a58', 7)
    lueur(a, 160, 78, 100, 80, ROUGE2, .7)
    contour(a, [(130, 120), (136, 66), (160, 48), (184, 66), (190, 120)], ROUGE, 7)
    a.ink(148, 108, 152, 70, 8, '#ffd0c0')
    for x0, x1 in ((112, 40), (208, 280)):
        a.ink(x0, 138, x1, 118, 10, '#2a1a1a'); rond(a, x1, 116, 26, '#5a4a58', 7); rond(a, x1, 118, 14, '#fff0c0', 4); lueur(a, x1, 118, 40, 36, AMBRE2, .7)
    bloc(a, 34, 262, 252, 108, '#4a1430', 8); lueur(a, 160, 316, 140, 74, ROUGE2, .35)
    texte(a, 'COUVRE-FEU', 160, 312, 35, '#ffe0d8'); texte(a, '21H', 160, 354, 34, ROUGE2)
    a.save(p)


def herse(p):
    "1,4 m x 1 m, 150 px/m : cheval de frise et lampe rouge"
    a = Art(210, 150, 515)
    for x in (48, 105, 162):
        a.ink(x - 40, 140, x + 40, 36, 13, '#4b2823'); a.ink(x + 40, 140, x - 40, 36, 13, '#4b2823')
        a.ink(x - 38, 134, x + 36, 40, 3, '#d08050')
    bloc(a, 6, 78, 198, 22, '#5a3a2a', 5)
    for x in range(14, 196, 40):
        a.poly([(x, 78), (x + 18, 78), (x + 6, 100), (x - 12, 100) if x > 14 else (x, 100)], ROUGE, .9)
    lueur(a, 105, 26, 34, 30, ROUGE2, .8); rond(a, 105, 30, 14, ROUGE2, 6); a.ink(105, 46, 105, 78, 7, '#2a1a1a')
    a.save(p)


# ------------------------------------------------------------------- Dernier Saloon

def bouteille(a, x, y, h, f):
    contour(a, [(x - 17, y), (x - 17, y - h * .62), (x - 7, y - h * .76), (x - 7, y - h), (x + 7, y - h), (x + 7, y - h * .76), (x + 17, y - h * .62), (x + 17, y)], f, 5)
    a.box(x - 12, y - h * .46, 24, h * .26, '#ecd9b4'); a.ink(x - 9, y - h * .56, x - 9, y - 8, 3, '#ffe9b8', .8)


def abri_whisky(p):
    "casier à bouteilles de la réserve d'Odile"
    a = Art(360, 360, 521); k.cadre(a)
    bloc(a, 46, 46, 268, 268, '#1d0e10', 8)
    for y in (170, 300):
        lueur(a, 180, y - 50, 150, 60, AMBRE, .45)
        for i in range(5):
            bouteille(a, 80 + i * 50, y, 108, ['#a85a20', '#c87a28', '#8c4618', '#c87a28', '#a85a20'][i])
        bloc(a, 46, y, 268, 16, '#6a3f26', 4)
    a.save(p)


def abri_piano(p):
    "piano mécanique du saloon, rouleau lumineux et clavier"
    a = Art(360, 360, 525)
    bloc(a, 4, 4, 352, 352, '#4a2024', 9)
    bloc(a, 0, 0, 360, 34, '#66302c', 7); a.ink(8, 8, 352, 8, 4, '#e0906c')
    bloc(a, 52, 56, 256, 108, '#2a1216', 7)
    lueur(a, 180, 110, 130, 56, VIOLET, .7); a.box(72, 70, 216, 80, '#4a2e8a')
    for i in range(34):
        a.box(78 + (i * 47) % 204, 76 + (i * 29) % 62, 14, 8, CLAIR)
    bloc(a, 14, 184, 332, 30, '#66302c', 6)
    bloc(a, 22, 214, 316, 56, '#ecd9b4', 6)
    for x in range(46, 336, 26):
        a.ink(x, 214, x, 270, 4)
        if (x // 26) % 7 not in (2, 6):
            a.box(x - 8, 214, 15, 32, '#1d0e10')
    for x in (30, 298):
        bloc(a, x, 270, 32, 86, '#66302c', 6)
    bloc(a, 98, 290, 164, 48, '#3a161a', 6); texte(a, 'ODILE', 180, 326, 34, LAITON2)
    a.save(p)


def restes_bouteilles(a):
    for x, t in ((130, -74), (250, 66), (330, -58)):
        a.add(f'<g transform="rotate({t} {x} 118)">'); bouteille(a, x, 146, 62, '#c87a28'); a.add('</g>')


def restes_piano(a):
    for x, y, t in ((140, 108, -24), (240, 126, 12), (322, 104, 40)):
        a.add(f'<g transform="rotate({t} {x} {y})">'); bloc(a, x - 34, y - 9, 68, 18, '#ecd9b4', 4); a.box(x - 12, y - 9, 12, 11, '#1d0e10'); a.add('</g>')


def arche(p):
    "11 m x 7 m, 80 px/m : arche d'enseigne au-dessus de la rue"
    a = Art(880, 560, 531)
    for x in (30, 822):
        bloc(a, x, 90, 28, 468, '#4b2823', 7); a.ink(x + 7, 96, x + 7, 554, 4, '#d08050')
    a.ink(44, 190, 180, 96, 14, '#4b2823'); a.ink(836, 190, 700, 96, 14, '#4b2823')
    bloc(a, 8, 78, 864, 22, '#5a2f26', 6)
    bloc(a, 232, 14, 416, 148, '#2a1220', 9)
    for y in (26, 150):
        for x in range(248, 640, 28):
            rond(a, x, y, 6, AMBRE2, 3)
    lueur(a, 440, 88, 220, 90, ROUGE2, .5)
    texte(a, 'CHEZ ODILE', 440, 92, 58, '#ffd8c8')
    texte(a, 'DERNIER SALOON', 440, 134, 32, AMBRE2)
    s.cable(a, 44, 100, 232, 120, 44); s.cable(a, 648, 120, 836, 100, 44)
    lampe_a(a, 130, 140, 1.1); lampe_a(a, 750, 140, 1.1)
    a.save(p)


# ------------------------------------------------------------------- prison

def abri_scelles(p):
    "pièces à conviction : chaîne, cadenas et étiquette"
    a = Art(360, 360, 541); k.cadre(a)
    bloc(a, 52, 56, 256, 62, '#e0c8a0', 6); texte(a, 'SCELLÉS', 180, 103, 50, '#5a2414', False)
    for x0, y0, x1, y1 in ((30, 130, 330, 310), (330, 130, 30, 310)):
        for i in range(12):
            x, y = x0 + (x1 - x0) * i / 11, y0 + (y1 - y0) * i / 11
            a.add(f'<ellipse cx="{x:.0f}" cy="{y:.0f}" rx="{19 if i % 2 else 11}" ry="{11 if i % 2 else 17}" fill="none" stroke="{INK}" stroke-width="13"/>')
            a.add(f'<ellipse cx="{x:.0f}" cy="{y:.0f}" rx="{19 if i % 2 else 11}" ry="{11 if i % 2 else 17}" fill="none" stroke="#b0a8b4" stroke-width="6"/>')
    a.add(f'<path d="M154,212 v-22 a26,26 0 0 1 52,0 v22" fill="none" stroke="{INK}" stroke-width="20"/><path d="M154,212 v-22 a26,26 0 0 1 52,0 v22" fill="none" stroke="#b0a8b4" stroke-width="9"/>')
    lueur(a, 180, 244, 70, 60, AMBRE, .5)
    bloc(a, 134, 208, 92, 80, LAITON, 7); rond(a, 180, 240, 13, '#2a1a1a', 3); a.ink(180, 244, 180, 268, 9, '#2a1a1a')
    a.save(p)


def abri_munitions(p):
    "coffre de munitions de la garde, peint en vert"
    a = Art(360, 360, 545)
    bloc(a, 4, 4, 352, 352, '#55643c', 10)
    for y in (96, 250):
        a.ink(10, y, 350, y, 8); a.ink(12, y + 8, 348, y + 8, 3, '#96a468')
    for x in (4, 318):
        bloc(a, x, 4, 38, 352, '#3c4a2c', 7)
        for y in (30, 130, 230, 330):
            a.rivet(x + 19, y, 7)
    bloc(a, 110, 34, 140, 40, '#2a2418', 5)
    for i in range(6):
        x = 76 + i * 37
        contour(a, [(x, 232), (x, 148), (x + 12, 120), (x + 24, 148), (x + 24, 232)], LAITON, 5)
        a.ink(x + 6, 154, x + 6, 224, 4, LAITON2)
    texte(a, 'GARDE  ·  COLE', 180, 318, 34, AMBRE2)
    a.save(p)


def restes_scelles(a):
    for i in range(9):
        a.add(f'<ellipse cx="{110 + i * 32}" cy="{112 + (i % 3) * 10}" rx="{17 if i % 2 else 9}" ry="9" fill="none" stroke="{INK}" stroke-width="11"/>')
        a.add(f'<ellipse cx="{110 + i * 32}" cy="{112 + (i % 3) * 10}" rx="{17 if i % 2 else 9}" ry="9" fill="none" stroke="#b0a8b4" stroke-width="5"/>')


def douilles(a):
    for i in range(11):
        x, y = 90 + (i * 83) % 300, 96 + (i * 31) % 50
        a.ink(x, y, x + 26, y + (i % 3 - 1) * 12, 16); a.ink(x, y, x + 26, y + (i % 3 - 1) * 12, 9, LAITON2)


def projecteur(p):
    "1,4 m x 2,6 m, 130 px/m : projecteur de la garde sur trépied"
    a = Art(182, 338, 551)
    for x in (30, 91, 152):
        a.ink(91, 190, x, 334, 13, '#3a2630')
    a.ink(91, 110, 91, 200, 16, '#3a2630'); a.ink(86, 112, 86, 198, 4, '#a97a78')
    bloc(a, 66, 236, 50, 40, '#5a4a58', 5); rond(a, 78, 256, 6, ROUGE2, 2)
    lueur(a, 91, 72, 88, 76, AMBRE2, .8)
    rond(a, 91, 74, 56, '#5a4a58', 9); rond(a, 91, 74, 40, '#fff0c0', 6); a.ink(91, 34, 91, 114, 6, '#8a8088'); a.ink(51, 74, 131, 74, 6, '#8a8088')
    a.save(p)


# ------------------------------------------------------------------- la cloche

def abri_lingots(p):
    "caisse de la fonderie : lingots de laiton tirés des cloches"
    a = Art(360, 360, 561); k.cadre(a)
    bloc(a, 46, 46, 268, 268, '#1d0e10', 8); lueur(a, 180, 210, 150, 120, AMBRE, .5)
    for j in range(4):
        n = 4 if j % 2 == 0 else 3
        for i in range(n):
            x = 56 + i * 64 + (32 if n == 3 else 0); y = 244 - j * 62
            contour(a, [(x, y + 62), (x + 10, y + 8), (x + 52, y + 8), (x + 62, y + 62)], ['#c08a3c', '#d09a48', '#b07c32'][(i + j) % 3], 5)
            a.ink(x + 14, y + 18, x + 46, y + 18, 5, LAITON2)
    a.save(p)


def abri_bancs(p):
    "bancs d'église empilés en barricade"
    a = Art(360, 360, 565)
    a.box(16, 10, 328, 344, '#241014')
    for x in (10, 318):
        bloc(a, x, 0, 34, 360, '#4b2823', 7)
        rond(a, x + 17, 26, 12, '#66422e', 5)
    for i, y in enumerate((26, 110, 194, 278)):
        x = 26 if i % 2 else 40
        bloc(a, x, y, 290, 34, '#80503a', 7); a.ink(x + 8, y + 9, x + 280, y + 9, 5, '#e0ac70')
        bloc(a, x + 6, y + 34, 276, 34, '#5c3428', 6)
        for u in (x + 66, x + 222):
            a.ink(u, y + 40, u, y + 64, 7); a.ink(u - 11, y + 48, u + 11, y + 48, 7)
    a.save(p)


def restes_bancs(a):
    for x, y, t in ((150, 112, -14), (310, 126, 9)):
        a.add(f'<g transform="rotate({t} {x} {y})">'); bloc(a, x - 70, y - 12, 140, 24, '#80503a', 5); a.ink(x, y - 8, x, y + 8, 6); a.ink(x - 8, y - 2, x + 8, y - 2, 6); a.add('</g>')


def restes_lingots(a):
    for x, y, t in ((130, 112, -12), (240, 130, 8), (336, 106, 22)):
        a.add(f'<g transform="rotate({t} {x} {y})">'); contour(a, [(x - 34, y + 14), (x - 24, y - 14), (x + 24, y - 14), (x + 34, y + 14)], '#d09a48', 5); a.ink(x - 18, y - 6, x + 18, y - 6, 4, LAITON2); a.add('</g>')


def cloche(p):
    "7 m x 8 m, 80 px/m : la cloche de l'église pendue à la grue du Syndicat"
    a = Art(560, 640, 571)
    for x0, x1 in ((110, 34), (450, 526)):
        a.ink(x0, 60, x1, 636, 30, '#4b2823'); a.ink(x0 - 7, 60, x1 - 7, 636, 6, '#d08050')
    bloc(a, 60, 34, 440, 46, '#5a2f26', 8)
    for x in (110, 280, 450):
        a.rivet(x, 57, 9)
    a.ink(280, 80, 280, 190, 9, '#8a8088'); rond(a, 280, 100, 24, '#5a4a58', 7)
    lueur(a, 280, 330, 210, 200, AMBRE, .3)
    contour(a, [(232, 214), (250, 186), (310, 186), (328, 214), (352, 250), (366, 372), (412, 432), (420, 462), (140, 462), (148, 432), (194, 372), (208, 250)], '#b07c32', 10)
    a.poly([(316, 204), (352, 250), (366, 372), (412, 432), (420, 462), (330, 462)], '#5a3420', .6)
    for y, x0, x1 in ((262, 206, 354), (398, 176, 384)):
        a.ink(x0, y, x1, y, 10, '#6a4020'); a.ink(x0, y - 8, x1, y - 8, 4, LAITON2)
    a.ink(232, 270, 218, 390, 9, '#f8dc98')
    rond(a, 280, 482, 24, '#8a5a28', 8)
    a.ink(316, 190, 270, 330, 8, '#1d0e10'); a.ink(270, 330, 292, 388, 6, '#1d0e10')
    bloc(a, 168, 552, 224, 70, '#3a1420', 7); texte(a, 'FONDERIE', 280, 600, 37, ROUGE2)
    a.save(p)


def creuset(p):
    "1,5 m x 1,8 m, 140 px/m : creuset de fonderie, métal en fusion"
    a = Art(210, 252, 575)
    for x0, x1 in ((40, 22), (170, 188)):
        a.ink(x0, 130, x1, 248, 14, '#3a2630')
    a.ink(30, 200, 180, 200, 9, '#3a2630')
    lueur(a, 105, 224, 80, 40, AMBRE, .8)
    for x0, c in ((62, '#e8501e'), (96, AMBRE), (126, '#e8501e')):
        a.poly([(x0, 240), (x0 + 12, 196), (x0 + 22, 240)], c)
    contour(a, [(24, 70), (186, 70), (164, 176), (46, 176)], '#5a5058', 9)
    lueur(a, 105, 66, 96, 50, AMBRE2, .8)
    a.add(f'<ellipse cx="105" cy="70" rx="80" ry="22" fill="#ffd27a" stroke="{INK}" stroke-width="8"/><ellipse cx="98" cy="70" rx="44" ry="10" fill="#fff0c0"/>')
    a.ink(36, 104, 174, 104, 9, '#8a8088'); a.ink(52, 112, 62, 160, 6, '#a97a78')
    a.save(p)


ABRIS = {
    'abri_syndicat': (abri_syndicat, 502, [(180, 180, ROUGE2)], lambda a: None),
    'abri_planches': (abri_planches, 506, [], lambda a: None),
    'abri_whisky': (abri_whisky, 522, [(180, 190, AMBRE2)], restes_bouteilles),
    'abri_piano': (abri_piano, 526, [(150, 110, VIOLET)], restes_piano),
    'abri_scelles': (abri_scelles, 542, [(250, 170, AMBRE2)], restes_scelles),
    'abri_munitions': (abri_munitions, 546, [(220, 180, AMBRE)], douilles),
    'abri_lingots': (abri_lingots, 562, [(150, 120, AMBRE2)], restes_lingots),
    'abri_bancs': (abri_bancs, 566, [], restes_bancs),
}
PIECES = {f.__name__: f for f in (guetteur, herse, arche, projecteur, cloche, creuset)}
for _n, (_f, _g, _l, _r) in ABRIS.items():
    PIECES[_n] = _f
    PIECES[_n + '_abime'] = lambda p, f=_f, g=_g, l=_l: k.abimee(f, p, g, l)
    PIECES[_n + '_debris'] = lambda p, g=_g, r=_r: k.debris(p, g + 1, r)
if __name__ == '__main__':
    d = Path(sys.argv[1]); d.mkdir(exist_ok=True)
    for n, f in PIECES.items():
        f(d / f'{n}.svg')
