"""Met les images de bande dessinée de l'arc 5 (Gamma, 1536×2752) au format des scènes, 1512×2688.

    python art/arc5_bd.py        (depuis godot/)

Originaux dans art/sources/arc5-*.jpg.
"""
from PIL import Image, ImageFilter, ImageOps

for name in ('relais', 'toit', 'chute', 'aube', 'pompes', 'camp', 'veuve'):
    image = ImageOps.fit(Image.open('art/sources/arc5-%s.jpg' % name).convert('RGB'), (1512, 2688), Image.LANCZOS)
    image.filter(ImageFilter.UnsharpMask(1.2, 30, 2)).save('assets/arc5/%s.webp' % name, quality=88, method=6)
