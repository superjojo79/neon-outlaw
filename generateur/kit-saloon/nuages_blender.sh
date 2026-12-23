#!/bin/sh
# Refait les rendus gris des six plans de nuages du saloon, puis lancer dessiner.py et ../kit-gare/rendre.js.
# Rendu du 2026-12-23 avec : pip install bpy==5.3.1
set -e
cd "$(dirname "$0")" && mkdir -p nuages
B=../kit-gare/nuages_blender.py
python3 $B "$PWD/nuages/crepuscule-0.png" 30 1080 32 0.1 -0.1 .32 '[[170,1000,460,90],[600,960,420,60],[960,1000,440,105]]'
python3 $B "$PWD/nuages/crepuscule-1.png" 31 1080 32 0.45 -0.2 .28 '[[110,820,720,210],[560,700,420,70]]'
python3 $B "$PWD/nuages/crepuscule-2.png" 32 1080 32 -0.35 -0.4 .3 '[[960,640,700,230],[170,430,860,260],[820,230,820,230]]'
python3 $B "$PWD/nuages/violette-0.png" 40 1080 32 -0.4 0.3 .28 '[[120,1000,460,90],[540,1010,420,75],[930,970,560,110]]'
python3 $B "$PWD/nuages/violette-1.png" 41 1080 32 -0.4 0.3 .28 '[[930,860,760,230],[210,790,620,150]]'
python3 $B "$PWD/nuages/violette-2.png" 42 1080 32 -0.45 0.2 .28 '[[930,470,800,340],[170,250,740,210],[640,110,620,150]]'
