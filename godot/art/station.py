"""Décor du niveau 2, « La Ligne des néons » : gare de nuit, encrée.

    blender -b --factory-startup -P station.py -- [--scale 1.0] [--out rendus] [--etalonnage | --caisses]

La caméra reprend src/core/perspective.ts, routes[1] = [205, 273, 15, 133].
Le point de fuite est en (205, 273 - 14) sur la scène de 400 x 700. La plaque
couvre les lignes TOP à BOTTOM, au-delà de la scène, pour les écrans allongés
(src/core/viewport.ts). Sorties : station-plaque.png et station-scene.png.
"""
import argparse
import math
import os
import random
import sys
import time

import bpy
import numpy as np
from mathutils import Matrix, Vector

args = argparse.ArgumentParser()
args.add_argument('--scale', type=float, default=1.0)
args.add_argument('--out', default=os.path.join(os.path.dirname(os.path.abspath(__file__)), 'rendus'))
args.add_argument('--etalonnage', action='store_true', help='reprend brut.png sans refaire le rendu')
args.add_argument('--caisses', action='store_true', help='rend seulement les trois états de la caisse')
args = args.parse_args(sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else [])
os.makedirs(args.out, exist_ok=True)
start = time.time()

W, TOP, BOTTOM = 400, -240, 780          # unités de la scène
VX, VY = 205, 259                         # point de fuite
FOCAL, EYE = 500, 2.0                     # focale en unités de scène, hauteur en m
PX = 3.6 * args.scale                     # 1440 pixels pour 400 unités
TRACK = -5 / 411 * EYE                    # l'axe passe de x = 205 à x = 200
GAUGE = 1.4
random.seed(7)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


def at(sx, sy, depth):
    """Point du monde vu en (sx, sy) à la profondeur donnée."""
    return Vector(((sx - VX) * depth / FOCAL, depth, EYE + (VY - sy) * depth / FOCAL))


# ------------------------------------------------------------------ matières

FOG = (.018, .125, .135)


class Graph:
    def __init__(self, name):
        self.mat = bpy.data.materials.new(name)
        self.mat.use_nodes = True
        self.tree = self.mat.node_tree
        self.tree.nodes.clear()

    def add(self, kind, inputs=None, **props):
        node = self.tree.nodes.new('ShaderNode' + kind)
        for key, value in props.items():
            setattr(node, key, value)
        for key, value in (inputs or {}).items():
            socket = node.inputs[key]
            if isinstance(value, bpy.types.NodeSocket):
                self.tree.links.new(value, socket)
            else:
                if isinstance(value, tuple) and socket.type == 'VECTOR':
                    value = value[:3]
                socket.default_value = value
        return node

    def math(self, op, a, b=0.0, c=0.0):
        return self.add('Math', {0: a, 1: b, 2: c}, operation=op).outputs[0]

    def mul(self, color, factor):
        return self.add('VectorMath', {0: color, 'Scale': factor}, operation='SCALE').outputs[0]

    def plus(self, a, b):
        return self.add('VectorMath', {0: a, 1: b}, operation='ADD').outputs[0]

    def times(self, a, b):
        return self.add('VectorMath', {0: a, 1: b}, operation='MULTIPLY').outputs[0]

    def mix(self, factor, a, b):
        node = self.add('MixRGB', {'Fac': factor, 'Color1': a, 'Color2': b})
        return node.outputs[0]

    def ramp(self, value, stops, constant=True):
        node = self.add('ValToRGB', {'Fac': value})
        ramp = node.color_ramp
        ramp.interpolation = 'CONSTANT' if constant else 'LINEAR'
        while len(ramp.elements) < len(stops):
            ramp.elements.new(.5)
        for element, (position, color) in zip(ramp.elements, stops):
            element.position = position
        for element, (position, color) in zip(ramp.elements, stops):
            element.color = (*([color] * 3 if isinstance(color, (int, float)) else color), 1)
        return node.outputs[0]

    def noise(self, scale, detail=3.0, stretch=(1, 1, 1), distortion=0.0):
        pos = self.add('NewGeometry').outputs['Position']
        vec = self.times(pos, stretch)
        return self.add('TexNoise', {'Vector': vec, 'Scale': scale, 'Detail': detail,
                                     'Distortion': distortion}).outputs[0]

    def emit(self, color):
        shader = self.add('Emission', {'Color': color}).outputs[0]
        out = self.add('OutputMaterial')
        self.tree.links.new(shader, out.inputs['Surface'])
        return self.mat


def rgba(color):
    return (*color, 1)


def toon(name, color, grain=None, hatch=.5, fog=230, steps=None, light=1.0):
    """Lumière en aplats, limites tremblées au pinceau, hachures à l'encre."""
    g = Graph(name)
    lit = g.add('ShaderToRGB', {0: g.add('BsdfDiffuse', {'Color': (1, 1, 1, 1)}).outputs[0]}).outputs[0]
    hsv = g.add('SeparateColor', {0: lit}, mode='HSV').outputs
    brush = g.math('MULTIPLY_ADD', g.noise(2.6, 5), .34, -.17)
    value = g.math('MULTIPLY', hsv[2], g.math('ADD', brush, light))
    value = g.ramp(value, steps or [(0, .10), (.07, .22), (.2, .42), (.42, .72), (.75, 1)])
    shade = g.add('CombineColor', {0: hsv[0], 1: hsv[1], 2: value}, mode='HSV').outputs[0]
    base = rgba(color)
    if grain:
        scale, stretch = grain
        lines = g.ramp(g.noise(scale, 4, stretch, .4), [(0, .35), (.40, 1 - hatch), (.46, 1), (.62, 1.0)])
        base = g.times(base, lines)
    out = g.times(shade, base)
    if fog:
        depth = g.add('CameraData').outputs['View Distance']
        haze = g.math('SUBTRACT', 1, g.math('EXPONENT', g.math('DIVIDE', depth, -fog)))
        out = g.mix(haze, out, rgba(FOG))
    return g.emit(out)


def puffy(name, color, steps, bump):
    """Nuées : relief bosselé, trois ou quatre valeurs et cerne d'encre rompu."""
    g = Graph(name)
    relief = g.noise(bump, 5, (1, 1, 1.25), .6)
    normal = g.add('Bump', {'Height': relief, 'Strength': .5, 'Distance': .3 / bump}).outputs[0]
    lit = g.add('ShaderToRGB', {0: g.add('BsdfDiffuse', {'Color': (1, 1, 1, 1), 'Normal': normal}).outputs[0]}).outputs[0]
    hsv = g.add('SeparateColor', {0: lit}, mode='HSV').outputs
    shade = g.add('CombineColor', {0: hsv[0], 1: hsv[1], 2: g.ramp(hsv[2], steps)}, mode='HSV').outputs[0]
    facing = g.add('LayerWeight', {'Blend': .5}).outputs['Facing']
    edge = g.math('GREATER_THAN', g.math('ADD', facing, g.math('MULTIPLY_ADD', relief, .5, -.25)), .93)
    return g.emit(g.mix(g.math('MULTIPLY', edge, .62), g.times(shade, rgba(color)), (.006, .055, .066, 1)))


def ballast(name, color, scale, fog=230):
    """Cailloux dessinés un à un : cellules cernées, chacune de sa valeur."""
    g = Graph(name)
    pos = g.add('NewGeometry').outputs['Position']
    wobble = g.add('TexNoise', {'Vector': pos, 'Scale': scale * .8, 'Detail': 2}).outputs['Color']
    vec = g.plus(pos, g.mul(wobble, .45 / scale))
    cell = g.add('TexVoronoi', {'Vector': vec, 'Scale': scale})
    edge = g.add('TexVoronoi', {'Vector': vec, 'Scale': scale}, feature='DISTANCE_TO_EDGE').outputs['Distance']
    tint = g.add('SeparateColor', {0: cell.outputs['Color']}).outputs[0]
    stone = g.ramp(tint, [(0, .30), (.3, .52), (.58, .8), (.86, 1.45)])
    top = g.ramp(edge, [(0, .10), (.055, .62), (.16, 1.0)])
    lit = g.add('ShaderToRGB', {0: g.add('BsdfDiffuse', {'Color': (1, 1, 1, 1)}).outputs[0]}).outputs[0]
    out = g.times(g.times(g.times(stone, top), lit), rgba(color))
    depth = g.add('CameraData').outputs['View Distance']
    haze = g.math('SUBTRACT', 1, g.math('EXPONENT', g.math('DIVIDE', depth, -fog)))
    return g.emit(g.mix(haze, out, rgba(FOG)))


def glow(name, color, power=1.0):
    g = Graph(name)
    flicker = g.math('MULTIPLY_ADD', g.noise(1.7, 2), .7, .65)
    return g.emit(g.mul(rgba(color), g.math('MULTIPLY', flicker, power)))


def rail_steel():
    """Acier bleu-vert : reflets de lune posés par touches le long du rail."""
    g = Graph('rail')
    pos = g.add('NewGeometry').outputs['Position']
    y = g.add('SeparateXYZ', {0: pos}).outputs['Y']
    glint = g.ramp(g.noise(1.15, 2, (.25, .55, .25)), [(0, (.012, .05, .062)), (.42, (.03, .15, .17)),
                                                      (.55, (.07, .36, .38)), (.66, (.32, .85, .82))])
    far = g.ramp(g.math('DIVIDE', y, 80), [(0, 0.0), (.9, 1.0)], constant=False)
    return g.emit(g.mix(far, glint, (.10, .48, .47, 1)))


def sky():
    g = Graph('ciel')
    pos = g.add('NewGeometry').outputs['Position']
    z = g.math('DIVIDE', g.add('SeparateXYZ', {0: pos}).outputs['Z'], 1000)
    wave = g.math('MULTIPLY_ADD', g.noise(.004, 4, (1, 1, 3)), .16, -.08)
    base = g.ramp(g.math('ADD', z, wave), [(0, (.045, .27, .27)), (.10, (.028, .19, .20)), (.2, (.016, .118, .135)),
                                           (.33, (.009, .067, .085)), (.5, (.005, .037, .054)),
                                           (.72, (.003, .021, .036))])
    # Longs cirrus traités en trois valeurs, comme des aplats de gouache.
    streak = g.noise(.0085, 7, (.42, 1, 2.1), .55)
    wisps = g.ramp(streak, [(0, 0.0), (.56, .32), (.605, .62), (.66, 1.0)])
    height = g.ramp(z, [(0, 1.0), (.42, .8), (.75, .22)], constant=False)
    base = g.mix(g.math('MULTIPLY', g.add('SeparateColor', {0: wisps}).outputs[0], height), base,
                 (.04, .235, .235, 1))
    cells = g.add('TexVoronoi', {'Vector': pos, 'Scale': .085, 'Randomness': 1.0})
    size = g.math('MULTIPLY', g.add('SeparateColor', {0: cells.outputs['Color']}).outputs[0], .115)
    star = g.math('LESS_THAN', cells.outputs['Distance'], g.math('SUBTRACT', size, .035))
    free = g.math('LESS_THAN', streak, .56)
    return g.emit(g.mix(g.math('MULTIPLY', star, free), base, (.36, .9, .84, 1)))


def moon_skin():
    g = Graph('lune')
    seas = g.ramp(g.noise(.026, 5, (1, 1, 1), .8), [(0, (.13, .60, .56)), (.41, (.24, .80, .73)),
                                                 (.49, (.42, 1.0, .90)), (.62, (.56, 1.12, 1.0))])
    return g.emit(seas)


M = {
    'wood': toon('wood', (.115, .072, .088), (7, (1, 1, 1)), .5),
    'beam': toon('beam', (.075, .062, .070), (9, (1, 1, .12)), .5),
    'roof': toon('roof', (.066, .092, .108), (5, (1, .2, 1)), .45),
    'sleeper': toon('sleeper', (.36, .135, .215), (30, (.07, 1.5, 1)), .5),
    'gravel': toon('gravel', (.235, .092, .15), (22, (1, 1, 1)), .35),
    'dirt': toon('dirt', (.052, .036, .056), (7, (.55, 1.6, 1)), .55),
    'slab': toon('slab', (.13, .12, .13), (3, (1, 1, 1)), .4),
    'iron': toon('iron', (.050, .060, .068), None),
    'plate': toon('plate', (.13, .13, .15), (14, (1, 1, 1)), .5),
    'rail': rail_steel(),
    'railside': toon('railside', (.085, .062, .070), (8, (2, .5, 1)), .5),
    'stone': toon('stone', (.105, .125, .135), (2.2, (1, 1, 1.4)), .45),
    'mesa': toon('mesa', (.050, .125, .135), (.075, (1, 1, .16)), .5, fog=1150),
    'mesafar': toon('mesafar', (.055, .165, .170), (.06, (1, 1, .16)), .35, fog=900),
    'cloud': puffy('cloud', (.115, .47, .46), [(0, .10), (.10, .20), (.24, .40), (.46, .72), (.78, 1.12)], .030),
    'smoke': puffy('smoke', (.36, .60, .57), [(0, .16), (.10, .30), (.26, .52), (.5, .82), (.8, 1.1)], 1.5),
    'bed': ballast('bed', (.30, .125, .205), 7.5),
    'yard': ballast('yard', (.185, .085, .135), 5.2),
    'crate': toon('crate', (.66, .36, .20), (7, (.22, 1, 1.6)), .45, fog=0),
    'crateframe': toon('crateframe', (.42, .21, .13), (9, (.5, 1, .5)), .4, fog=0),
    'brass': toon('brass', (.95, .66, .26), None, fog=0),
    'hollow': toon('hollow', (.05, .03, .05), None, fog=0),
    'amber': glow('amber', (1.0, .52, .11), 1.25),
    'lamp': glow('lamp', (1.0, .66, .22), 2.3),
    'dusk': glow('dusk', (.022, .135, .14), 1),
    'moon': moon_skin(),
    'sky': sky(),
}

# ----------------------------------------------------------------- géométrie


class Builder:
    """Regroupe les volumes par matière : peu d'objets, rendu rapide."""

    def __init__(self, name):
        self.name, self.parts = name, {}

    def mesh(self, mat, verts, faces):
        v, f = self.parts.setdefault(mat, ([], []))
        base = len(v)
        v.extend(tuple(p) for p in verts)
        f.extend(tuple(i + base for i in face) for face in faces)

    def box(self, mat, x0, x1, y0, y1, z0, z1, turn=0.0):
        cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
        c, s = math.cos(turn), math.sin(turn)
        pts = [(x, y, z) for z in (z0, z1) for x, y in ((x0, y0), (x1, y0), (x1, y1), (x0, y1))]
        pts = [(cx + (x - cx) * c - (y - cy) * s, cy + (x - cx) * s + (y - cy) * c, z) for x, y, z in pts]
        self.mesh(mat, pts, [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)])

    def tube(self, mat, a, b, r0, r1=None, sides=12):
        a, b = Vector(a), Vector(b)
        r1 = r0 if r1 is None else r1
        q = (b - a).to_track_quat('Z', 'Y')
        pts = [p + q @ Vector((r * math.cos(t), r * math.sin(t), 0))
               for p, r in ((a, r0), (b, r1)) for t in (i * math.tau / sides for i in range(sides))]
        faces = [(i, (i + 1) % sides, sides + (i + 1) % sides, sides + i) for i in range(sides)]
        faces += [tuple(reversed(range(sides))), tuple(range(sides, 2 * sides))]
        self.mesh(mat, pts, faces)

    def beam(self, mat, a, b, size):
        self.tube(mat, a, b, size * .7071, sides=4)

    def prism(self, mat, outline, y0, y1):
        n = len(outline)
        pts = [(x, y, z) for y in (y0, y1) for x, z in outline]
        faces = [tuple(range(n)), tuple(reversed(range(n, 2 * n)))]
        faces += [(i, n + i, n + (i + 1) % n, (i + 1) % n) for i in range(n)]
        self.mesh(mat, pts, faces)

    def build(self, ink=True, smooth=False):
        out = []
        for mat, (verts, faces) in self.parts.items():
            mesh = bpy.data.meshes.new(f'{self.name}-{mat}')
            mesh.from_pydata(verts, [], faces)
            mesh.materials.append(M[mat])
            mesh.update()
            if smooth:
                mesh.shade_smooth()
            obj = bpy.data.objects.new(mesh.name, mesh)
            collection(('encre' if ink is True else ink) if ink else 'sans-encre').objects.link(obj)
            out.append(obj)
        return out


def collection(name):
    found = bpy.data.collections.get(name)
    if not found:
        found = bpy.data.collections.new(name)
        scene.collection.children.link(found)
    return found


def ball(subdivisions):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=subdivisions, radius=1)
    obj = bpy.context.object
    verts = np.array([v.co[:] for v in obj.data.vertices])
    faces = [tuple(p.vertices) for p in obj.data.polygons]
    bpy.data.objects.remove(obj, do_unlink=True)
    return verts, faces


BALL1, BALL2 = ball(2), ball(3)


def track():
    b, fine = Builder('voie'), Builder('ballast')
    fine.mesh('yard', [(-500, .5, -.03), (500, .5, -.03), (500, 900, -.03), (-500, 900, -.03)], [(0, 1, 2, 3)])
    fine.mesh('bed', [(-3.1, .5, -.015), (3.1, .5, -.015), (2.9, 90, -.015), (-2.9, 90, -.015)], [(0, 1, 2, 3)])
    for i in range(96):
        y = 1.0 + i + random.uniform(-.05, .05)
        half = 2.42 + random.uniform(-.12, .12)
        b.box('sleeper', TRACK - half, TRACK + half + random.uniform(-.08, .08), y - .21, y + .21, -.02,
              .085 + random.uniform(-.01, .012), random.uniform(-.014, .014))
        for side in (-1, 1):
            x = TRACK + side * GAUGE
            if y < 45:
                b.box('plate', x - .20, x + .20, y - .15, y + .15, .08, .115)
                for dx in (-.145, .145):
                    b.tube('iron', (x + dx, y - .07, .11), (x + dx, y - .07, .17), .036, .028, 6)
    for side in (-1, 1):
        x = TRACK + side * GAUGE
        b.box('railside', x - .11, x + .11, .6, 88, .11, .14)
        b.box('railside', x - .03, x + .03, .6, 88, .14, .22)
        b.box('railside', x - .062, x + .062, .6, 88, .215, .262)
        b.box('rail', x - .05, x + .05, .6, 88, .262, .268)
    # Cailloux tirés uniformément à l'écran, puis reportés sur le sol.
    verts, faces = BALL1
    for i in range(4200):
        dy = 13 + 520 * random.random() ** .92
        depth = FOCAL * EYE / dy
        x = random.uniform(-215, 215) * depth / FOCAL
        on_bed = abs(x - TRACK) < 2.9
        if not on_bed and random.random() < .45:
            continue
        r = max(random.uniform(.022, .048) * (1 if on_bed else .75), 1.0 * depth / FOCAL)
        spin = Matrix.Rotation(random.random() * 6.3, 3, 'Z')
        squash = np.array([r * random.uniform(.8, 1.5), r, r * random.uniform(.45, .8)])
        jag = verts * squash * (1 + .16 * np.random.default_rng(i).uniform(-1, 1, (len(verts), 1)))
        pts = jag @ np.array(spin).T + np.array([x, depth, r * .15])
        fine.mesh('gravel', pts, faces)
    b.build()
    fine.build(ink=False)


def lamp_light(where, power, radius=.12, color=(1, .50, .13)):
    data = bpy.data.lights.new('lanterne', 'POINT')
    data.energy, data.color, data.shadow_soft_size = power, color, radius
    data.use_shadow = False  # la lune seule découpe des ombres nettes
    obj = bpy.data.objects.new('lanterne', data)
    obj.location = where
    scene.collection.objects.link(obj)


def lantern(b, x, y, z):
    b.tube('iron', (x, y, z + .42), (x, y, z + .9), .025, sides=5)
    b.tube('iron', (x, y, z + .26), (x, y, z + .5), .38, .06, 8)
    b.tube('lamp', (x, y, z - .3), (x, y, z + .26), .2, .27, 8)
    b.tube('iron', (x, y, z - .38), (x, y, z - .3), .14, .22, 8)
    for i in range(4):
        t = i * math.pi / 2 + .5
        b.tube('iron', (x + .2 * math.cos(t), y + .2 * math.sin(t), z - .3),
               (x + .27 * math.cos(t), y + .27 * math.sin(t), z + .26), .016, sides=4)


def platforms():
    b = Builder('quais')
    for s in (-1, 1):
        def box(mat, x0, x1, *rest):
            b.box(mat, min(s * x0, s * x1), max(s * x0, s * x1), *rest)
        box('slab', 9.0, 17, 8, 86, 0, .42)
        box('wood', 8.85, 9.5, 8, 86, .42, .56)
        for i in range(39):
            box('wood', 9.52, 16.8, 8 + 2 * i, 9.92 + 2 * i, .42, .54)
        # Marquise : toit à deux pentes, lambrequin et poteaux à consoles.
        edge, ridge, back = 9.15, 12.4, 15.8
        roof = [(s * edge, 5.15), (s * ridge, 6.35), (s * back, 5.5), (s * back, 5.3), (s * ridge, 6.12), (s * edge, 4.95)]
        b.prism('roof', roof if s > 0 else roof[::-1], 9, 84)
        for i in range(76):
            y = 9 + i
            b.beam('roof', (s * edge, y, 5.18), (s * ridge, y, 6.39), .06)
        box('beam', edge - .06, edge + .08, 9, 84, 4.72, 5.2)
        for i in range(150):
            box('beam', edge - .05, edge + .03, 9 + i * .5, 9.32 + i * .5, 4.5, 4.74)
        for y in range(12, 86, 6):
            for x in (10.0, 15.2):
                b.box('slab', s * x - .27, s * x + .27, y - .27, y + .27, .54, 1.05)
                b.box('beam', s * x - .14, s * x + .14, y - .14, y + .14, 1.05, 5.2)
                b.box('beam', s * x - .22, s * x + .22, y - .22, y + .22, 3.85, 4.02)
                for dy in (-1, 1):
                    b.beam('beam', (s * x, y, 3.7), (s * x, y + dy * 1.35, 4.95), .15)
                b.beam('beam', (s * x, y, 3.7), (s * (x + (1.5 if x < 12 else -1.5)), y, 5.1), .15)
            box('beam', 10, 15.2, y - .09, y + .09, 4.95, 5.2)
            lantern(b, s * 9.95, y + 3, 3.55)
            lamp_light((s * 9.0, y + 3, 3.3), 760)
            if y < 70:
                lantern(b, s * 14.2, y + 1.4, 3.6)
        # Garde-corps, malles, tonneaux et bancs, hors de l'aire de jeu.
        for z in (1.1, 1.6):
            box('beam', 15.35, 15.45, 9, 84, z, z + .09)
        for i in range(75):
            box('beam', 15.37, 15.43, 9 + i, 9.08 + i, .54, 1.62)
        for y, x, kind in ((21, 11.2, 'c'), (25.4, 10.9, 'b'), (26.3, 11.6, 'b'), (33, 11.0, 'c'), (34.1, 11.4, 'c'),
                           (39, 12.4, 's'), (46, 11, 'b'), (51, 12.4, 's'), (58, 11, 'c'), (64, 11.2, 'b')):
            y += 1.4 * (s > 0)
            if kind == 'c':
                b.box('wood', s * x - .52, s * x + .52, y - .45, y + .45, .54, 1.5, .1 * s)
                for z in (.6, 1.36):
                    b.box('beam', s * x - .56, s * x + .56, y - .49, y + .49, z, z + .1, .1 * s)
            elif kind == 'b':
                for z0, z1, r0, r1 in ((.54, 1.05, .33, .42), (1.05, 1.56, .42, .33)):
                    b.tube('wood', (s * x, y, z0), (s * x, y, z1), r0, r1, 14)
                for z in (.68, 1.36):
                    b.tube('iron', (s * x, y, z), (s * x, y, z + .06), .41, .41, 14)
            else:
                b.box('wood', s * x - .3, s * x + .3, y - 1, y + 1, .95, 1.05)
                b.box('wood', s * (x + .3) - .05, s * (x + .3) + .05, y - 1, y + 1, 1.05, 1.7)
    b.build()


def arch(rx, rz, z0, n=28, x=0.0):
    return [(x + rx * math.cos(math.pi * i / n), z0 + rz * math.sin(math.pi * i / n)) for i in range(n + 1)]


def station():
    b, y = Builder('gare'), 92.0
    # Grande verrière en plein cintre, encadrée par deux pavillons.
    outer = arch(11.6, 9.0, 6.4)
    b.prism('stone', [(11.6, 5.4)] + outer + [(-11.6, 5.4)], y, y + 6)
    for x in (-11.3, 11.3):
        b.box('stone', x - 1.1, x + 1.1, y - .8, y + 6, 0, 9.6)
        b.box('beam', x - 1.4, x + 1.4, y - 1.1, y + 6, 9.6, 10.1)
        b.prism('roof', [(x - 1.5, 10.1), (x + 1.5, 10.1), (x, 12.0)], y - 1.1, y + 6)
    rim = arch(12.1, 9.6, 6.4)
    for p, q in zip(rim, rim[1:]):
        b.beam('roof', (p[0], y - .5, p[1]), (q[0], y - .5, q[1]), .75)
    glass = arch(9.4, 6.9, 6.7)
    b.prism('amber', glass, y - .12, y - .05)
    inner = arch(9.5, 7.0, 6.7)
    for p, q in zip(inner, inner[1:]):
        b.beam('beam', (p[0], y - .3, p[1]), (q[0], y - .3, q[1]), .42)
    for i in range(-8, 9):
        x = i * 1.12
        top = 6.7 + 6.9 * math.sqrt(max(0, 1 - (x / 9.4) ** 2))
        b.box('beam', x - (.13 if i % 4 == 0 else .06), x + (.13 if i % 4 == 0 else .06), y - .3, y - .1, 6.5, top)
    for z in (8.4, 10.1, 11.8):
        half = 9.4 * math.sqrt(1 - ((z - 6.7) / 6.9) ** 2)
        b.box('beam', -half, half, y - .3, y - .1, z - .07, z + .07)
    b.box('beam', -10.6, 10.6, y - .7, y + .2, 5.7, 6.7)
    # Lanternon central.
    b.box('stone', -2.3, 2.3, y - .2, y + 4, 15.2, 17.6)
    for x in (-1.4, 0, 1.4):
        b.box('amber', x - .45, x + .45, y - .3, y - .2, 15.9, 17.1)
    b.prism('roof', [(-3.3, 17.6), (3.3, 17.6), (.9, 19.2), (0, 20.6), (-.9, 19.2)], y - .9, y + 4.6)
    b.tube('iron', (0, y, 20.4), (0, y, 22.6), .09, .03, 5)
    # Halle ouverte : fond bleu-vert, piles et lampes fuyantes.
    b.box('dusk', -10.4, 10.4, y + 5.4, y + 5.5, 0, 5.8)
    for side in (-1, 1):
        for i in range(5):
            x = side * (9.6 - i * 1.35)
            b.box('beam', x - .16, x + .16, y + i, y + i + .3, 0, 5.8)
            b.tube('lamp', (x - side * .55, y + i, 3.3), (x - side * .55, y + i, 3.75), .16, .2, 6)
            b.beam('beam', (x, y + i, 4.2), (x - side * 1.3, y + i, 5.7), .22)
    for s in (-1, 1):
        lo, hi = sorted((s * 12.4, s * 22.5))
        b.box('stone', lo, hi, y + 1, y + 7, 0, 7.6)
        b.box('beam', lo - .3, hi + .3, y + .7, y + 7, 7.5, 8.0)
        b.mesh('roof', [(lo - .5, y + .4, 8), (hi + .5, y + .4, 8), (hi - 1.4, y + 4, 10.6), (lo + 1.4, y + 4, 10.6)],
               [(0, 1, 2, 3)])
        for k in range(3):
            x = s * (14.4 + k * 3.1)
            b.box('beam', x - 1.05, x + 1.05, y + .7, y + 1, 3.7, 6.9)
            b.box('amber', x - .85, x + .85, y + .6, y + .7, 3.9, 6.7)
            for dx in (-.28, .28):
                b.box('beam', x + dx - .05, x + dx + .05, y + .5, y + .62, 3.9, 6.7)
            b.box('beam', x - .85, x + .85, y + .5, y + .62, 5.25, 5.36)
    for obj in b.build():
        obj.visible_shadow = False
    for x in (-6, 0, 6):
        lamp_light((x, y - 5, 8), 900, .8)


def engine():
    b, y, x = Builder('locomotive'), 74.0, TRACK
    b.tube('iron', (x, y, 2.75), (x, y + 9, 2.75), 1.22, 1.22, 28)
    b.tube('plate', (x, y - .12, 2.75), (x, y, 2.75), 1.05, 1.2, 28)
    b.tube('iron', (x, y - .2, 2.75), (x, y - .1, 2.75), .62, .7, 20)
    for i in range(12):
        t = i * math.tau / 12
        b.tube('plate', (x + 1.1 * math.cos(t), y - .2, 2.75 + 1.1 * math.sin(t)),
               (x + 1.1 * math.cos(t), y, 2.75 + 1.1 * math.sin(t)), .06, sides=6)
    b.box('iron', x - .36, x + .36, y - .5, y + .2, 4.0, 4.75)
    b.tube('lamp', (x, y - .58, 4.38), (x, y - .5, 4.38), .36, .36, 18)
    b.tube('iron', (x, y + 1.3, 3.8), (x, y + 1.3, 5.3), .33, .38, 14)
    b.tube('iron', (x, y + 1.3, 5.3), (x, y + 1.3, 5.95), .42, .74, 14)
    b.tube('iron', (x, y + 4, 3.7), (x, y + 4, 4.7), .55, .4, 14)
    b.box('iron', x - 1.7, x + 1.7, y + 7, y + 10, 1.4, 5.3)
    b.prism('roof', [(x - 1.95, 5.2), (x + 1.95, 5.2), (x + 1.2, 5.75), (x - 1.2, 5.75)], y + 6.6, y + 10.4)
    for s in (-1, 1):
        b.box('amber', x + s * 1.42 - .2, x + s * 1.42 + .2, y + 6.93, y + 7, 3.7, 4.7)
        b.tube('iron', (x + s * 1.45, y - .3, 1.05), (x + s * 1.45, y + 2.3, 1.05), .42, .42, 14)
        b.tube('plate', (x + s * .95, y - .75, 1.45), (x + s * .95, y - .45, 1.45), .24, .2, 12)
        b.tube('lamp', (x + s * 1.35, y - .62, 1.95), (x + s * 1.35, y - .5, 1.95), .13, .13, 10)
    b.box('plate', x - 1.7, x + 1.7, y - .5, y - .2, 1.15, 1.75)
    for i in range(-5, 6):
        b.beam('plate', (x + i * .27, y - .4, 1.15), (x + i * .33, y - 1.5 + abs(i) * .16, .25), .1)
    b.beam('plate', (x - 1.7, y - .75, .25), (x, y - 1.55, .25), .12)
    b.beam('plate', (x + 1.7, y - .75, .25), (x, y - 1.55, .25), .12)
    b.build()
    lamp_light((x, y - 2.2, 4.2), 500, .3, (1, .68, .3))


def tower():
    b, (x, y) = Builder('chateau'), (21.5, 68.0)
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.beam('beam', (x + sx * 3.3, y + sy * 3.3, 0), (x + sx * 2.1, y + sy * 2.1, 12.6), .42)
    for z0, z1 in ((1, 4.8), (4.8, 8.6), (8.6, 12.4)):
        w0, w1 = 3.3 - z0 * .095, 3.3 - z1 * .095
        for sy in (-1, 1):
            b.beam('beam', (x - w0, y + sy * w0, z0), (x + w1, y + sy * w1, z1), .2)
            b.beam('beam', (x + w0, y + sy * w0, z0), (x - w1, y + sy * w1, z1), .2)
            b.beam('beam', (x - w1, y + sy * w1, z1), (x + w1, y + sy * w1, z1), .28)
    b.tube('beam', (x, y, 12.5), (x, y, 12.9), 4.2, 4.2, 26)
    for i in range(26):
        t = i * math.tau / 26
        b.tube('beam', (x + 4 * math.cos(t), y + 4 * math.sin(t), 12.9), (x + 4 * math.cos(t), y + 4 * math.sin(t), 14.1), .05, sides=4)
    for z in (13.5, 14.1):
        for i in range(26):
            t, u = i * math.tau / 26, (i + 1) * math.tau / 26
            b.beam('beam', (x + 4 * math.cos(t), y + 4 * math.sin(t), z), (x + 4 * math.cos(u), y + 4 * math.sin(u), z), .09)
    b.tube('wood', (x, y, 12.9), (x, y, 18.6), 3.25, 3.1, 30)
    for i in range(30):
        t = (i + .5) * math.tau / 30
        b.beam('beam', (x + 3.26 * math.cos(t), y + 3.26 * math.sin(t), 12.9), (x + 3.12 * math.cos(t), y + 3.12 * math.sin(t), 18.6), .07)
    for z in (13.9, 15.7, 17.6):
        b.tube('iron', (x, y, z), (x, y, z + .16), 3.32, 3.32, 30)
    b.tube('roof', (x, y, 18.6), (x, y, 21.2), 3.9, .35, 30)
    b.tube('iron', (x, y, 21.1), (x, y, 23.2), .16, .03, 6)
    b.box('amber', x - .35, x + .35, y - 3.4, y - 3.2, 15.9, 17.3)
    # Cheminées et silo derrière les quais.
    for cx, cy, r, h in ((17.2, 84, .8, 13), (19.6, 86, .65, 12)):
        b.tube('stone', (cx, cy, 0), (cx, cy, h), r * 1.2, r, 14)
        b.tube('iron', (cx, cy, h), (cx, cy, h + .7), r * 1.25, r * 1.25, 14)
    b.tube('wood', (-25, 88, 0), (-25, 88, 10), 2.3, 2.3, 18)
    b.tube('roof', (-25, 88, 10), (-25, 88, 12.4), 2.8, .3, 18)
    b.build()


def mesas():
    b = Builder('mesas')

    def butte(mat, sx, width, top, depth, seed, foot=250):
        rnd = random.Random(seed)
        n = 46
        cx = at(sx, 0, depth).x
        r = width * depth / FOCAL / 2
        high = at(0, top, depth).z
        low = at(0, foot, depth).z
        rings = [(2.5, -20), (1.75, low), (1.22, low + (high - low) * .42), (1.06, low + (high - low) * .47),
                 (1.0, low + (high - low) * .74), (.93, low + (high - low) * .77), (.9, high)]
        ridges = [1 + .15 * rnd.uniform(-1, 1) for _ in range(n)]
        verts = []
        for k, (scale, z) in enumerate(rings):
            for i in range(n):
                t = i * math.tau / n
                w = ridges[i] if k > 1 else 1 + (ridges[i] - 1) * .5
                verts.append((cx + r * scale * w * math.cos(t), depth + r * scale * w * math.sin(t) * .6,
                              z + (rnd.uniform(-.025, .025) * high if k > 1 else 0)))
        faces = [(k * n + i, k * n + (i + 1) % n, (k + 1) * n + (i + 1) % n, (k + 1) * n + i)
                 for k in range(len(rings) - 1) for i in range(n)]
        faces.append(tuple(range((len(rings) - 1) * n, len(rings) * n)))
        b.mesh(mat, verts, faces)

    butte('mesafar', 262, 60, 206, 760, 5)
    butte('mesafar', 330, 95, 196, 780, 6)
    butte('mesafar', 158, 34, 188, 700, 1)
    butte('mesa', 72, 66, 139, 520, 2)
    butte('mesa', 18, 25, 145, 500, 3)
    butte('mesa', 42, 10, 153, 510, 9)
    butte('mesa', 124, 17, 162, 540, 4)
    butte('mesa', 392, 70, 168, 560, 8)
    for obj in b.build():
        obj.visible_shadow = False


def puffs(b, mat, items, data=BALL2):
    verts, faces = data
    for center, r, squash in items:
        b.mesh(mat, verts * np.array([r, r * .7, r * squash]) + np.array(center), faces)


def clouds():
    b = Builder('nuages')

    def bank(sx, sy, width, height, depth, seed, count=46):
        rnd = random.Random(seed)
        unit, items = depth / FOCAL, []
        for i in range(count * 3):
            u = rnd.uniform(-1, 1)
            crest = height * (1 - abs(u) ** 1.7) * (.62 + .38 * math.sin(u * 7 + seed))
            v = rnd.random() ** .8
            r = (.13 + .17 * (1 - v)) * height * (1.05 - .5 * abs(u)) * rnd.uniform(.6, 1.2)
            items.append((at(sx + u * width / 2, sy - v * crest, depth + rnd.uniform(-26, 26) + 24 * v), r * unit, .82))
        for i in range(16):
            u = rnd.uniform(-1.12, 1.12)
            items.append((at(sx + u * width / 2, sy + rnd.uniform(-1, 3), depth - 10), height * rnd.uniform(.10, .19) * unit, .42))
        puffs(b, 'cloud', items)

    bank(52, 74, 190, 62, 850, 1, 64)
    bank(150, 96, 120, 26, 830, 2)
    bank(372, 118, 150, 66, 840, 3, 60)
    bank(300, 150, 110, 24, 800, 11, 34)
    bank(10, 128, 110, 30, 820, 4)
    bank(214, 158, 100, 14, 810, 5, 30)
    bank(392, 22, 90, 26, 860, 6, 34)
    bank(210, 12, 110, 13, 870, 7, 28)
    bank(70, -62, 200, 40, 880, 8, 52)
    bank(330, -120, 210, 44, 880, 9, 52)
    bank(110, -186, 180, 26, 880, 10, 40)
    for obj in b.build(ink=False, smooth=True):
        obj.visible_shadow = False

    s = Builder('fumee')
    rnd, items = random.Random(12), []
    # La fumée part de la cheminée puis file vers la droite sous la lune.
    path = [(205, 226), (208, 210), (217, 194), (229, 178), (243, 164), (252, 148), (262, 138), (284, 134), (306, 128)]
    for i in range(110):
        t = (i / 109) ** .8 * (len(path) - 1)
        k = min(int(t), len(path) - 2)
        f = t - k
        px = path[k][0] * (1 - f) + path[k + 1][0] * f
        py = path[k][1] * (1 - f) + path[k + 1][1] * f
        r = 1.8 + 2.15 * t ** .92
        items.append((at(px + rnd.uniform(-.8, .8) * r, py + rnd.uniform(-.8, .8) * r, 78 + rnd.uniform(-1, 1)),
                      r * rnd.uniform(.5, .95) * 78 / FOCAL, .92))
    puffs(s, 'smoke', items)
    s.build(ink=False, smooth=True)


def heavens():
    b = Builder('ciel')
    b.mesh('sky', [(-900, 1000, -60), (900, 1000, -60), (900, 1000, 1200), (-900, 1000, 1200)], [(0, 1, 2, 3)])
    disc = [at(271 + 28 * math.cos(t), 50 + 28 * math.sin(t), 940) for t in (i * math.tau / 96 for i in range(96))]
    b.mesh('moon', disc, [tuple(range(96))])
    for obj in b.build(ink=False, smooth=True):
        obj.visible_shadow = False


# -------------------------------------------------------------- lumière, vue

def sun(name, direction, power, color, shadow=True):
    data = bpy.data.lights.new(name, 'SUN')
    data.energy, data.color, data.angle, data.use_shadow = power, color, .02, shadow
    obj = bpy.data.objects.new(name, data)
    obj.rotation_euler = Vector(direction).to_track_quat('-Z', 'Y').to_euler()
    scene.collection.objects.link(obj)


def ink(layer, name, group, color, near, far, reach, creases=True):
    lines = layer.freestyle_settings.linesets.new(name)
    lines.select_by_collection = True
    lines.collection = collection(group)
    lines.select_silhouette = lines.select_border = True
    lines.select_crease = creases
    style = lines.linestyle
    style.color, style.thickness, style.caps = color, near * args.scale, 'ROUND'
    depth = style.thickness_modifiers.new('distance', 'DISTANCE_FROM_CAMERA')
    depth.range_min, depth.range_max = 2, reach
    depth.value_min, depth.value_max = far * args.scale, near * args.scale
    depth.blend = 'MIX'
    depth.influence = 1
    # Épaisseur irrégulière, comme une plume.
    pen = style.thickness_modifiers.new('plume', 'NOISE')
    pen.amplitude, pen.period = far * .5 * args.scale, 26


def render():
    cam = bpy.data.cameras.new('cam')
    obj = bpy.data.objects.new('cam', cam)
    obj.location, obj.rotation_euler = (0, 0, EYE), (math.pi / 2, 0, 0)
    scene.collection.objects.link(obj)
    scene.camera = obj
    height = BOTTOM - TOP
    cam.sensor_fit, cam.sensor_width = 'HORIZONTAL', 36
    cam.lens = 36 * FOCAL / W
    # Les décalages s'expriment en fraction du plus grand côté utile, la largeur ici.
    cam.shift_x = (W / 2 - VX) / W
    cam.shift_y = (VY - (TOP + BOTTOM) / 2) / W
    cam.clip_start, cam.clip_end = .1, 3000
    r = scene.render
    r.engine = 'BLENDER_EEVEE' if 'BLENDER_EEVEE' in {e.identifier for e in r.bl_rna.properties['engine'].enum_items} else 'BLENDER_EEVEE_NEXT'
    r.resolution_x, r.resolution_y, r.resolution_percentage = round(W * PX), round(height * PX), 100
    scene.eevee.taa_render_samples = 24
    scene.view_settings.view_transform = 'Standard'
    r.use_freestyle = True
    r.line_thickness_mode = 'ABSOLUTE'
    layer = scene.view_layers[0]
    layer.use_freestyle = True
    layer.freestyle_settings.crease_angle = math.radians(140)
    for old in list(layer.freestyle_settings.linesets):
        layer.freestyle_settings.linesets.remove(old)
    ink(layer, 'traits', 'encre', (.004, .010, .016), 4.6, 1.0, 70)
    world = bpy.data.worlds.new('nuit')
    scene.world = world
    world.use_nodes = True
    background = next(n for n in world.node_tree.nodes if n.type == 'BACKGROUND')
    background.inputs[0].default_value, background.inputs[1].default_value = (.12, .50, .52, 1), .16
    r.filepath = os.path.join(args.out, 'brut.png')
    r.image_settings.file_format = 'PNG'
    r.image_settings.color_depth = '16'
    bpy.ops.render.render(write_still=True)


# --------------------------------------------------- finition, sans dépendance

def pixels(path):
    image = bpy.data.images.load(path)
    image.colorspace_settings.name = 'Non-Color'
    w, h = image.size
    data = np.empty(w * h * 4, np.float32)
    image.pixels.foreach_get(data)
    return data.reshape(h, w, 4)[::-1, :, :3].copy()


def save(path, rgb):
    h, w = rgb.shape[:2]
    image = bpy.data.images.new('sortie', w, h, alpha=False)
    image.colorspace_settings.name = 'Non-Color'
    full = np.ones((h, w, 4), np.float32)
    full[..., :3] = np.clip(rgb, 0, 1)
    image.pixels.foreach_set(full[::-1].ravel())
    image.filepath_raw, image.file_format = path, 'PNG'
    image.save()


def blur(a, radius):
    radius = max(1, int(radius))
    for _ in range(3):
        for axis in (0, 1):
            pad = [(0, 0)] * 3
            pad[axis] = (radius + 1, radius)
            c = np.cumsum(np.pad(a, pad, mode='edge'), axis=axis, dtype=np.float64)
            n = a.shape[axis]
            hi = np.take(c, range(2 * radius + 1, 2 * radius + 1 + n), axis=axis)
            lo = np.take(c, range(0, n), axis=axis)
            a = ((hi - lo) / (2 * radius + 1)).astype(np.float32)
    return a


def finish():
    rgb = pixels(os.path.join(args.out, 'brut.png'))
    h, w = rgb.shape[:2]
    # Le premier plan s'éteint en prune : personnages et tirs s'y détachent.
    rows = TOP + (np.arange(h) + .5) / PX
    fall = np.clip((rows - 285) / 330, 0, 1)[:, None, None] ** .8
    rgb = rgb * (1 - fall * (1 - np.array([.60, .47, .56], np.float32)))
    # Étalonnage : noirs d'encre, couleurs denses, flammes ambrées.
    rgb = np.clip(rgb, 0, 1) ** 1.5 * 1.24
    grey = rgb.mean(axis=2, keepdims=True)
    rgb = np.clip(grey + (rgb - grey) * 1.22, 0, 1)
    night = np.clip((130 - rows) / 330, 0, 1)[:, None, None]
    lit = np.clip(rgb.max(axis=2, keepdims=True) * 2 - .9, 0, 1)
    rgb = rgb * (1 - .5 * night * (1 - lit))
    warm = np.clip((rgb[..., :1] - rgb[..., 2:]) * 1.8, 0, 1)
    rgb = rgb * (1 - warm * np.array([0, .20, .45], np.float32))
    # Halo des lanternes et de la lune, calculé au quart de la taille.
    small = rgb[::4, ::4]
    peak = small.max(axis=2, keepdims=True)
    bright = small * np.clip((peak - .62) / .3, 0, 1)
    bright *= np.where(small[..., :1] > small[..., 2:], 1.15, .30)
    halo = blur(bright, 3 * PX / 3.6) * .42 + blur(bright, 12 * PX / 3.6) * .55 + blur(bright, 34 * PX / 3.6) * .5
    halo = np.repeat(np.repeat(halo, 4, 0), 4, 1)[:h, :w]
    halo = blur(halo, 3)
    rgb = 1 - (1 - np.clip(rgb, 0, 1)) * (1 - np.clip(halo, 0, .9))
    grain = np.random.default_rng(3).normal(0, 1, (h, w, 1)).astype(np.float32)
    rgb = rgb * (1 + .035 * blur(grain, 1) * 3)
    save(os.path.join(args.out, 'station-plaque.png'), rgb)
    top = round(-TOP * PX)
    save(os.path.join(args.out, 'station-scene.png'), rgb[top:top + round(700 * PX)])


def crates():
    """Caisse intacte, fendue, éventrée : trois cases côte à côte, fond transparent."""
    b = Builder('caisses')
    for state in range(3):
        x = (state - 1) * 2.7
        rnd = random.Random(state + 4)
        b.box('hollow', x - .9, x + .9, -.8, .9, .1, 1.7)
        for i in range(4):
            z = .1 + i * .41
            if state == 2 and i == 2:
                b.box('crate', x - .95, x - .35, -.98, -.86, z, z + .37, .05)
                b.box('crate', x + .52, x + .95, -.98, -.86, z + .03, z + .36, -.06)
                continue
            if state and i == 1:
                b.box('crate', x - .95, x + .12, -.98, -.86, z, z + .38, .02)
                b.box('crate', x + .2, x + .95, -.98, -.86, z - .02, z + .35, -.03)
                continue
            b.box('crate', x - .95, x + .95, -.98, -.86, z, z + .385)
        for i in range(4):
            y = -.95 + i * .48
            if state == 2 and i == 1:
                continue
            b.box('crate', x - .98, x + .98, y, y + .45, 1.7, 1.79)
        for side in (-1, 1):
            b.box('crateframe', x + side * .87 - .13, x + side * .87 + .13, -1.08, -.96, 0, 1.82)
            for z in (.13, 1.66):
                b.box('brass', x + side * .87 - .17, x + side * .87 + .17, -1.12, -1.05, z - .14, z + .14)
                b.tube('iron', (x + side * .87, -1.16, z), (x + side * .87, -1.1, z), .05, sides=8)
        if state < 2:
            b.box('crateframe', x - .76, x + .76, -1.06, -.97, 1.55, 1.79)
        b.box('crateframe', x - .76, x + .76, -1.06, -.97, .02, .24)
        for k in range(state * 5):
            a, z = x + rnd.uniform(-.6, .6), rnd.uniform(.4, 1.5)
            b.beam('hollow', (a, -1.01, z), (a + rnd.uniform(-.3, .3), -1.01, z + rnd.uniform(-.22, .22)), .035)
    b.build()
    sun('cle', (.45, .75, -.7), 3.2, (1, .96, .92), False)
    sun('contre', (-.6, .3, -.5), .7, (.7, .9, 1), False)
    cam = bpy.data.cameras.new('cam')
    cam.type, cam.ortho_scale = 'ORTHO', 8.1
    obj = bpy.data.objects.new('cam', cam)
    obj.location, obj.rotation_euler = (0, -12 * math.cos(.3), 1.02 + 12 * math.sin(.3)), (math.pi / 2 - .3, 0, 0)
    scene.collection.objects.link(obj)
    scene.camera = obj
    r = scene.render
    r.engine, r.film_transparent = 'BLENDER_EEVEE', True
    r.resolution_x, r.resolution_y = 768, 256
    scene.view_settings.view_transform = 'Standard'
    r.use_freestyle, r.line_thickness_mode = True, 'ABSOLUTE'
    layer = scene.view_layers[0]
    layer.use_freestyle = True
    for old in list(layer.freestyle_settings.linesets):
        layer.freestyle_settings.linesets.remove(old)
    ink(layer, 'traits', 'encre', (.03, .015, .03), 2.6, 2.6, 90)
    r.filepath = os.path.join(args.out, 'caisses.png')
    bpy.ops.render.render(write_still=True)


if args.caisses:
    crates()
    sys.exit()
if not args.etalonnage:
    for part in (track, platforms, station, engine, tower, mesas, clouds, heavens):
        part()
    # La lune éclaire de derrière, à droite. Un appoint dessine les façades.
    sun('lune', (-.35, -.75, -.85), 2.9, (.50, .95, 1.0))
    sun('appoint', (.55, .72, -.45), .8, (.36, .76, .88), False)
    render()
    print(f'RENDU {time.time() - start:.0f} s', flush=True)
finish()
print(f'FINI {time.time() - start:.0f} s', flush=True)
