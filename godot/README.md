# Pilote Godot : niveau 2, « La Ligne des néons »

Godot 4.8, moteur Compatibility, Android en portrait. Les commandes partent de ce dossier.

- `core/` : règles portées de `src/core`, sans affichage. Pas fixe de 1/60 s.
- `view/` : affichage interpolé, lumières 2D, interface. Le fond se remplace dans `view/backdrop.gd`.
- `view/yard.gd` : projection d'affichage, à l'échelle du décor. `core/perspective.gd` reste celle de la simulation, où tirs et contacts se calculent.
- Fond peint : `docs/rendu/gare-peinte-echelle.webp` (branche `claude/project-thread-br4048`), prolongé vers le bas par `art/sol.py`. `art/ciel.py` sert aux images sans ciel prolongé.
- `art/relief.py` calcule les normales. `art/station.py` produit le décor Blender et les caisses.

Tests contre le moteur TypeScript :

    node ../node_modules/rolldown/bin/cli.mjs tests/reference.ts --platform node -o build/reference.mjs
    node build/reference.mjs tests/reference.json
    godot --headless --path . -s tests/run.gd

Tests de l'affichage, puis hauteurs mesurées sur l'image (`docs/echelle.webp`) :

    godot --headless --path . -s tests/vue.gd
    godot --path . --resolution 1080x1890 -s tests/echelle.gd -- <dossier>
    python art/metres.py <dossier> planche.png

APK : `godot --headless --path . --export-debug pilote-arm64 build/pilote-arm64.apk`
