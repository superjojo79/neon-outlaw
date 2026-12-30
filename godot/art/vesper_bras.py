"""Seul le bras GAUCHE de Vesper est mécanique : reteinte en cuir le laiton du bras droit
dans les cases des arcs 1 à 4 (retouche du 30 décembre, sans repeindre). Les zones sont
des polygones en pixels de l'image ; seuls les tons de laiton y changent, l'encre reste.

    python art/vesper_bras.py        (depuis godot/ ; numpy, Pillow)

Les images de assets/ sont modifiées sur place ; repasser ne change presque plus rien.
"""
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

# Polygones relevés sur des agrandissements : (abscisse, ordonnée, échelle) du repère, puis les points.
ZONES = {
    'arc1/chute': ((640, 1200, 1.483, 30, 30), [(75, 210), (190, 85), (260, 150), (320, 210), (345, 195), (410, 198), (410, 232), (368, 235), (385, 265), (450, 300), (448, 325), (395, 328), (355, 358), (305, 352), (255, 308), (195, 285), (105, 250)]),
    'arc1/retour': ((880, 1480, 1.9, 742, 76), [(778, 85), (825, 45), (875, 30), (905, 105), (885, 170), (885, 215), (875, 250), (888, 305), (850, 330), (798, 275), (768, 248), (792, 172), (780, 150)]),
    'arc2/vane': ((640, 1200, 1.6, 1365, 32), [(1412, 235), (1535, 100), (1585, 188), (1665, 285), (1722, 350), (1718, 392), (1662, 410), (1605, 412), (1555, 345), (1515, 332), (1432, 262)]),
    'arc3/chute': ((500, 2040, 1.09, 0, 416), [(55, 416), (208, 416), (220, 520), (242, 615), (266, 675), (266, 765), (232, 795), (178, 765), (146, 720), (156, 640), (130, 592), (105, 500)]),
    'arc4/chute': ((540, 1920, .993, 666, 416), [(664, 416), (800, 416), (870, 555), (878, 580), (905, 618), (930, 690), (935, 725), (890, 738), (848, 740), (796, 728), (775, 660), (786, 602), (742, 578), (695, 490)]),
    'arc4/citadelle': ((460, 2130, 2.08, 1333, 416), [(1405, 562), (1522, 495), (1556, 590), (1576, 680), (1586, 795), (1542, 815), (1494, 804), (1480, 740), (1505, 692), (1445, 620)]),
}
CUIR = np.array([96.0, 56.0, 42.0])


def reteinte(nom, repere, points):
    x0, y0, echelle, dx, dy = repere
    chemin = 'assets/%s.webp' % nom
    image = Image.open(chemin).convert('RGB')
    zone = Image.new('L', image.size, 0)
    ImageDraw.Draw(zone).polygon([(x0 + (x - dx) / echelle, y0 + (y - dy) / echelle) for x, y in points], fill=255)
    zone = np.asarray(zone.filter(ImageFilter.MinFilter(7)).filter(ImageFilter.GaussianBlur(1.5)), np.float32) / 255.0
    a = np.asarray(image, np.float32)
    teinte, saturation, valeur = np.moveaxis(np.asarray(image.convert('HSV'), np.float32), -1, 0)
    degres = teinte * 360.0 / 255.0
    # Le laiton : jaunes et ocres, et leurs éclats presque blancs ; l'encre et la manche n'en sont pas.
    laiton = np.clip((degres - 22.0) / 6.0, 0, 1) * np.clip((66.0 - degres) / 6.0, 0, 1) * np.clip((valeur - 40.0) / 25.0, 0, 1)
    laiton *= np.clip((saturation - 45.0) / 30.0, 0, 1) + np.clip((valeur - 200.0) / 30.0, 0, 1) * np.clip(1.0 - (saturation - 45.0) / 30.0, 0, 1)
    poids = (np.clip(laiton, 0, 1) * zone)[..., None]
    lum = a @ np.array([.3, .59, .11], np.float32)
    # Le cuir renvoie moins de lumière que le métal : les reflets sont écrasés.
    cuir = CUIR * np.clip((lum / 130.0) ** .65, .25, 1.35)[..., None]
    sortie = a * (1.0 - poids) + cuir * poids
    Image.fromarray(np.clip(sortie, 0, 255).astype(np.uint8)).save(chemin, quality=90, method=6)


for nom, (repere, points) in ZONES.items():
    reteinte(nom, repere, points)
