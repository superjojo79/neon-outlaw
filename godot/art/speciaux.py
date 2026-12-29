"""Vignettes des attaques spéciales, recadrées dans l'illustration d'ouverture, et bouffée de fumée.
Depuis godot/ : python3 art/speciaux.py"""
from PIL import Image, ImageChops, ImageDraw, ImageFilter

ART = Image.open("art/sources/vesper-ouverture.jpg").convert("RGB")
# Cadres en pixels de l'illustration (941 x 1672), tous au format du bandeau (400 x 130).
CADRES = {
    "revolver": (200, 1340, 940, 1580),    # la main sur la crosse
    "dual": (130, 880, 870, 1120),         # foulard au vent et cartouchière
    "shotgun": (240, 1140, 940, 1368),     # le bras mécanique
    "carbine": (250, 700, 710, 850),       # l'œil
}
for nom, cadre in CADRES.items():
    ART.crop(cadre).resize((600, 195), Image.LANCZOS).save(f"assets/speciaux/{nom}.webp", quality=90)

# Fumée : une bouffée du rendu Blender, bords fondus, en niveaux de gris pour être teintée au jeu.
brut = Image.open("art/sources/fumee.png").crop((200, 20, 350, 170))
gris = brut.convert("L").point(lambda v: min(255, int(v * 1.5 + 40)))
rond = Image.new("L", brut.size, 0)
ImageDraw.Draw(rond).ellipse((14, 14, 136, 136), fill=255)
alpha = ImageChops.multiply(brut.getchannel("A"), rond.filter(ImageFilter.GaussianBlur(9)))
Image.merge("RGBA", (gris, gris, gris, alpha)).resize((128, 128), Image.LANCZOS).save("assets/speciaux/fumee.webp", quality=92)
