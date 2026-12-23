"""Cartes de normales des planches, pour que les lampes modèlent les volumes.

    blender -b --factory-startup -P relief.py -- planche.webp [autre.png ...]

Écrit planche_n.webp dans ../assets. Le relief vient de la silhouette, bombée,
et du dessin intérieur.
"""
import os
import sys

import bpy
import numpy as np

here = os.path.dirname(os.path.abspath(__file__))


def blur(a, radius):
    for _ in range(3):
        for axis in (0, 1):
            pad = [(0, 0), (0, 0)]
            pad[axis] = (radius + 1, radius)
            c = np.cumsum(np.pad(a, pad, mode='edge'), axis=axis, dtype=np.float64)
            n = a.shape[axis]
            a = (np.take(c, range(2 * radius + 1, 2 * radius + 1 + n), axis=axis) - np.take(c, range(n), axis=axis)) / (2 * radius + 1)
    return a


for path in sys.argv[sys.argv.index('--') + 1:]:
    image = bpy.data.images.load(os.path.abspath(path))
    image.colorspace_settings.name = 'Non-Color'
    w, h = image.size
    data = np.empty(w * h * 4, np.float32)
    image.pixels.foreach_get(data)
    data = data.reshape(h, w, 4)[::-1]
    alpha = data[..., 3]
    ink = data[..., :3].mean(axis=2) * alpha
    height = 15 * blur(alpha, max(2, w // 130)) * alpha + 9 * blur(alpha, max(1, w // 420)) + 7 * blur(ink, 1)
    dy, dx = np.gradient(height)
    normal = np.dstack([-dx, dy, np.full_like(dx, 1.0)])
    normal /= np.linalg.norm(normal, axis=2, keepdims=True)
    out = np.ones((h, w, 4), np.float32)
    out[..., :3] = normal * .5 + .5
    result = bpy.data.images.new('relief', w, h)
    result.colorspace_settings.name = 'Non-Color'
    result.pixels.foreach_set(out[::-1].ravel())
    result.file_format = 'PNG'
    name = os.path.splitext(os.path.basename(path))[0]
    result.filepath_raw = os.path.join(here, 'rendus', name + '_n.png')
    result.save()
    print('RELIEF', name, w, h)
