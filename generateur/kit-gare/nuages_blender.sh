#!/bin/sh
# Refait les rendus gris des six plans de nuages (environ 8 min sur 4 coeurs), puis lancer dessiner.py et rendre.js.
# Rendu du 2026-12-23 avec : pip install bpy==5.3.1
set -e
cd "$(dirname "$0")" && mkdir -p nuages
python3 nuages_blender.py "$PWD/nuages/nuit-0.png" 10 1080 32 0.4 0.3 .28 '[[150,1010,520,95],[620,985,480,70],[990,1010,460,120]]'
python3 nuages_blender.py "$PWD/nuages/nuit-1.png" 11 1080 32 0.4 0.3 .28 '[[120,850,700,210],[930,790,760,190]]'
python3 nuages_blender.py "$PWD/nuages/nuit-2.png" 12 1080 32 0.4 0.3 .28 '[[90,430,860,330],[1040,290,780,270],[500,110,760,170]]'
python3 nuages_blender.py "$PWD/nuages/jour-0.png" 20 1080 32 -0.5 0.1 .28 '[[720,990,520,85],[1010,940,460,100],[80,940,420,85]]'
python3 nuages_blender.py "$PWD/nuages/jour-1.png" 21 1080 32 -0.5 0.1 .28 '[[930,800,760,250],[110,770,620,190]]'
python3 nuages_blender.py "$PWD/nuages/jour-2.png" 22 1080 32 -0.5 -0.25 .28 '[[1010,390,840,320],[90,330,760,270],[560,120,860,180]]'
