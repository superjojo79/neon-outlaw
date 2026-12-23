# Décor peint en haute définition

Ces images ne sont plus dans le jeu depuis la 0.17.0 : la gare cyberpunk les remplace. `gare-blender.webp` est l’autre essai, produit par `godot/art/station.py`.

`gare-peinte-hd.webp` (1440 × 2520) agrandit le deuxième paysage de `godot/assets/fonds.webp`, cadré de (420, 2) à (834, 625). L'agrandissement ×4 utilise le modèle `realesrgan-x4plus-anime`, puis l'image est ramenée aux proportions de la scène de 400 × 700.

`gare-peinte-echelle.webp` remplace la voie géante par des voies à l'échelle des personnages. Elle est produite par `python voies.py gare-peinte-hd.webp gare-peinte-echelle.webp`.

Échelle du sol, en unités de scène par mètre : `0,171 × (y − 262)`, où `y` est la ligne des pieds et 262 l'horizon. Vesper mesure 1,80 m et l'écartement des rails 1,435 m.

L'image finale couvre la scène de y = -205 à 700, ciel prolongé compris. La peinture d'origine (414 × 623) était étirée de 16 % en hauteur, d'où une lune ovale. Le script lui rend ses proportions autour de l'horizon. Un repère du décor placé à `y` dans l'ancienne image se trouve maintenant à `262 + (y − 262) / 1,163`.
