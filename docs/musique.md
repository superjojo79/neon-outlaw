# Musique

| Lieu | Morceau | Caractère |
| --- | --- | --- |
| Menu | Red Mesa (ACE-Step) | Thème d’origine |
| 1. Le Dernier Saloon | Red Mesa original, puis La Poursuite (ACE-Step) | Fondu entre deux pistes |
| 2. La Ligne des néons | `rails` | Galop en ré mineur, 126 BPM, sifflet et guitare twang |
| 3. Le Canyon de verre | `canyon` | Valse en la mineur, 104 BPM, ocarina et boîte à musique |
| 4. La Citadelle | `citadel` | Marche en mi mineur, 96 BPM, trompette bouchée et caisse claire |
| 5. Le Dernier Relais | `relay` | Rythme de train en sol mineur, 88 BPM, harmonica |
| 6. Le Baron Neon | `baron` | Boléro de duel en do mineur, 88 BPM, montre à gousset et orgue |
| Atelier | `shop` | Valse country lente en sol majeur, 80 BPM |

Les mélodies sont originales. L’inspiration des westerns italiens tient à l’instrumentation et aux rythmes.

## Couches et pression

Chaque morceau de niveau comprend trois couches de même durée (`base`, `tension`, `fury`) et un accent (`sting`). `godot/audio/tension.gd` convertit la pression en paliers : le premier à 3, le second à 5. Chaque palier se quitte après quatre secondes de calme. `godot/audio/jukebox.gd` démarre les couches ensemble et cale les montées sur le temps suivant. L’accent revient au plus toutes les six secondes.

Les fichiers sont lus au fil de l’eau.

## Régénérer les fichiers

La partition est dans `scripts/music/compose.py`, les instruments et effets dans `studio.py`.

```
pip install numpy scipy mido
python scripts/music/compose.py --font chemin/FluidR3_GM.sf2 --only rails --preview reports/musique
```

Il faut FluidSynth et ffmpeg dans le PATH. La banque FluidR3 GM (Frank Wen, licence MIT) fournit les instruments acoustiques et n’est pas incluse dans le dépôt. Le sifflet, la guitare twang, la guimbarde, le fouet et la basse néon sont synthétisés. Après un changement de tempo ou de longueur, reporter les valeurs dans `godot/audio/songs.gd`.

Le script écrit de l’Ogg Vorbis dans `godot/assets/musique`, car Godot ne lit pas l’Opus. Les fichiers actuels, sauf ceux de Red Mesa, ont été convertis depuis l’Opus du commit `a26bd60`. Les régénérer avec le script éviterait cette double compression. La sortie Vorbis du script n’a pas encore été essayée.
