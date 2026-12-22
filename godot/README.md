# Pilote Godot : niveau 2, « La Ligne des néons »

Godot 4.8, moteur Compatibility, Android en portrait. Les commandes partent de ce dossier.

- `core/` : règles portées de `src/core`, sans affichage. Pas fixe de 1/60 s.
- `view/` : affichage interpolé, lumières 2D, interface. Le fond se remplace dans `view/backdrop.gd`.
- `art/ciel.py` prolonge un fond peint vers le haut. `art/relief.py` calcule les normales. `art/station.py` produit le décor Blender et les caisses.

Tests contre le moteur TypeScript :

    node ../node_modules/rolldown/bin/cli.mjs tests/reference.ts --platform node -o build/reference.mjs
    node build/reference.mjs tests/reference.json
    godot --headless --path . -s tests/run.gd

APK : `godot --headless --path . --export-debug pilote-arm64 build/pilote-arm64.apk`
