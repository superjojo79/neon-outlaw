"""Met les trois images de bande dessinée de l'arc 3 (Gamma, 1536×2752) au format des scènes, 1512×2688.

    python art/arc3_bd.py        (depuis godot/)

Originaux dans art/sources/arc3-*.jpg. Aucun turquoise à reteinter.
"""
from PIL import Image, ImageFilter, ImageOps

for name in ('portes', 'mine', 'chute'):
    image = ImageOps.fit(Image.open('art/sources/arc3-%s.jpg' % name).convert('RGB'), (1512, 2688), Image.LANCZOS)
    image.filter(ImageFilter.UnsharpMask(1.2, 30, 2)).save('assets/arc3/%s.webp' % name, quality=88, method=6)
