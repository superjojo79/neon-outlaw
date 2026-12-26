"""Couleurs du bandit : chapeau, cape et écharpe seulement ; l'ombre et le trait restent ceux du dessin."""
import numpy as np
from PIL import Image
from scipy import ndimage

# Teinte voulue et clarté : cape et écharpe, puis chapeau.
SLATE, MUSTARD = ((92, 112, 134), 1.25), ((178, 116, 34), 1.0)
BLACK, GREY = ((52, 54, 62), .85), ((150, 152, 158), 1.35)
CHOSEN = (MUSTARD, GREY)


def hsv(rgb):
    top, low = rgb.max(-1), rgb.min(-1)
    gap = np.maximum(top - low, 1e-6)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    hue = np.where(top == r, (g - b) / gap % 6, np.where(top == g, (b - r) / gap + 2, (r - g) / gap + 4)) * 60
    return (hue + 180) % 360 - 180, gap / np.maximum(top, 1e-6), top


def dye(rgb, alpha, brim, cape=CHOSEN[0], hat=CHOSEN[1], down=None, wide=False):
    """Couleurs de 0 à 1. `brim` : bas du chapeau en pixels, 0 s'il n'y en a pas. `down` : le tissu rouge
    s'arrête à cette ligne. `wide` : la pièce n'est que du tissu, ses reflets orange compris."""
    if cape is None:
        return rgb
    out = rgb.copy()
    hue, sat, light = hsv(rgb)
    rows = np.arange(rgb.shape[0])[:, None]
    red = np.clip((sat - .35) / .12, 0, 1) * np.clip((13 - np.abs(hue - 1)) / 5, 0, 1)
    if wide:
        red = np.clip((sat - .22) / .12, 0, 1) * np.clip((27 - np.abs(hue - 4)) / 6, 0, 1)
    if down is not None:
        red = red * (rows < down)
    felt = np.clip((40 - np.abs(hue - 14)) / 8, 0, 1) * (rows < brim) * (light < .56) * (1 - red * ((rows > brim * .8) | (brim > rows.size)))
    for weight, (tone, gain) in ((red, cape), (felt, hat)):
        weight = ndimage.gaussian_filter(weight * (alpha > .3), .7)[..., None]
        grey = (rgb @ [.45, .4, .15])[..., None]
        out = out * (1 - weight) + np.clip(grey * gain * 2.1 * np.array(tone) / 255, 0, 1) * weight
    return out


def keyed(path):
    """Planche sur fond vert : couleurs de 0 à 1 et opacité, reflet vert du bord retiré."""
    a = np.asarray(Image.open(path).convert('RGB')).astype(float) / 255
    green = a[..., 1] - np.maximum(a[..., 0], a[..., 2])
    alpha = np.clip(1 - (green - .08) / .3, 0, 1)
    a[..., 1] = np.minimum(a[..., 1], np.maximum(a[..., 0], a[..., 2]) + .02)
    return a, alpha
