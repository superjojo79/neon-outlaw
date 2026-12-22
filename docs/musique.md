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

Chaque morceau de niveau comprend trois couches de même durée (`base`, `tension`, `fury`) et un accent (`sting`). `src/audio/tension.ts` convertit la pression en paliers : le premier à 3, le second à 5. Chaque palier se quitte après quatre secondes de calme. `src/audio/layers.ts` démarre les couches ensemble et cale les montées sur le temps suivant. L’accent revient au plus toutes les six secondes.

Un seul morceau reste décodé en mémoire. Si un fichier ne peut pas être lu, Red Mesa le remplace.

## Régénérer les fichiers

La partition est dans `scripts/music/compose.py`, les instruments et effets dans `studio.py`.

```
pip install numpy scipy mido
python scripts/music/compose.py --font chemin/FluidR3_GM.sf2 --only rails --preview reports/musique
```

Il faut FluidSynth et ffmpeg dans le PATH. La banque FluidR3 GM (Frank Wen, licence MIT) fournit les instruments acoustiques et n’est pas incluse dans le dépôt. Le sifflet, la guitare twang, la guimbarde, le fouet et la basse néon sont synthétisés. Après un changement de tempo ou de longueur, reporter les valeurs dans `src/audio/songs.ts`.
