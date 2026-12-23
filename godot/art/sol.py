"""Prolonge le sol sous la ligne 700 en gardant la perspective.

    python sol.py image.webp sortie.webp

Une ligne ajoutée reprend une ligne plus lointaine, agrandie autour du point de
fuite. Le décalage est un nombre entier de traverses, trouvé par comparaison.
L'image couvre les lignes -205 à 700, la sortie -205 à 772.
"""
import sys

import numpy as np
from PIL import Image

TOP = -205
# Tout le calcul se fait depuis le haut de l'image.
HORIZON, AXIS, BOTTOM = 262 - TOP, 205, 772 - TOP
art = np.asarray(Image.open(sys.argv[1]).convert('RGB')).astype(np.float32)
k = art.shape[1] / 400
end = art.shape[0] / k


def far(rows, shift):
    """Lignes prises plus loin de `shift`, en 1 / distance à l'horizon."""
    v = 1 / (1 / (rows - HORIZON) + shift) + HORIZON
    ratio = ((v - HORIZON) / (rows - HORIZON))[:, None]
    x = (AXIS + (np.arange(art.shape[1]) / k - AXIS) * ratio) * k
    y = np.repeat((v * k)[:, None], art.shape[1], 1)
    x0, y0 = np.clip(x.astype(int), 0, art.shape[1] - 2), np.clip(y.astype(int), 0, art.shape[0] - 2)
    fx, fy = (x - x0)[..., None], (y - y0)[..., None]
    return ((art[y0, x0] * (1 - fx) + art[y0, x0 + 1] * fx) * (1 - fy)
            + (art[y0 + 1, x0] * (1 - fx) + art[y0 + 1, x0 + 1] * fx) * fy)


seam = np.arange(round((end - 24) * k), art.shape[0]) / k
least = 1 / (end - 4 - HORIZON) - 1 / (BOTTOM - HORIZON)
shifts = np.linspace(least, least + 5e-4, 160)
errors = [np.abs(far(seam, s) - art[-len(seam):]).mean() for s in shifts]
shift = shifts[int(np.argmin(errors))]
print('raccord', round(float(min(errors)), 2), 'moyen', round(float(np.mean(errors)), 2))
rows = np.arange(art.shape[0] - len(seam), round(BOTTOM * k)) / k
new = far(rows, shift)
mix = np.clip(np.arange(len(rows)) / len(seam), 0, 1)[:, None, None]
new[:len(seam)] = new[:len(seam)] * mix[:len(seam)] + art[-len(seam):] * (1 - mix[:len(seam)])
out = np.concatenate([art[:-len(seam)], new])
Image.fromarray(np.clip(out, 0, 255).astype(np.uint8)).save(sys.argv[2], quality=95)
