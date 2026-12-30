# Licence des contenus

Ce dépôt a trois régimes :

- **le code** est sous [Apache License 2.0](LICENSE) ;
- **les images, les sons, les personnages et l’histoire** sont sous [CC BY-NC-ND 4.0](https://creativecommons.org/licenses/by-nc-nd/4.0/legalcode.fr) ;
- **les autres contenus réservés** décrits ci-dessous ne sont sous aucune de ces deux licences.

Copyright © 2026 Benoit JOSEPH.

## CC BY-NC-ND 4.0

Tous les fichiers d’images et de sons du dépôt (`png`, `webp`, `jpg`, `svg`, `ogg`, `opus`, `wav`, `flac`, `mp3`), quel que soit leur dossier, musique enregistrée comprise, ainsi que les personnages et l’histoire décrits ci-dessous, sont mis à disposition sous la licence [Creative Commons Attribution - Pas d’Utilisation Commerciale - Pas de Modification 4.0 International](https://creativecommons.org/licenses/by-nc-nd/4.0/deed.fr). Vous pouvez les copier et les redistribuer sans les modifier, à des fins non commerciales, en citant « Neon Outlaw, © Benoit JOSEPH » et la licence.

- **Personnages** : leur apparence, et les scènes de `godot/personnages/` (`.tscn` : découpes, squelettes, animations).
- **Histoire** : récit, dialogues, légendes, titres de chapitres et de quêtes, noms et descriptions des personnages et des lieux, qu’ils soient dans un document ou dans le code (par exemple `godot/core/campaign.gd`). Dans un fichier de code, seuls ces contenus sont visés : le programme reste sous Apache 2.0.

Cette licence ne porte ni sur les partitions ni sur le code de dessin, ni sur le nom et l’icône en tant que marque.

## Contenus réservés

Tous droits réservés sur ce qui suit. Sans autorisation écrite préalable du titulaire, il est interdit de copier, modifier, distribuer, publier ou exploiter les contenus réservés, gratuitement ou contre paiement, seuls ou dans une autre œuvre. Restent permis les usages que la loi autorise sans accord, ainsi que la consultation et le fork sur GitHub prévus par ses conditions d’utilisation.

1. **Vidéos** (`mp4`).
2. **Partitions** : les mélodies, partitions et arrangements, y compris quand ils sont écrits dans du code (`scripts/music/`).
3. **Dessins écrits en code** : les formes, couleurs et compositions décrites par les scripts qui dessinent les images ou les personnages (`generateur/`, `godot/art/`).

Les portraits des marchands (`godot/assets/marchands/odile.webp`, `jonas.webp`) ont été générés avec Google Gemini par l’auteur du jeu, puis détourés par `godot/art/marchands.py`, qui dessine aussi leur comptoir. L'intérieur de saloon derrière Odile (`godot/art/sources/saloon-odile-planche.png`, `godot/assets/marchands/saloon-odile.webp`) a été généré de la même façon, puis recadré et adouci par ce script. Les objets et détails de sol du camp de Jonas, les abris et grands repères de l'arc 1, les accessoires communs et la façade du saloon (`generateur/kit-saloon/sources/*-gemini.png` et les images qu'en tirent les scripts `gemini_*.py`) ont aussi été générés avec Google Gemini par l'auteur du jeu. Les hologrammes (`sources/holo-*.png`) et leurs deux animations (`sources/holo-*.mp4`) ont été produits par l'auteur avec un outil d'IA. Les bâtiments (`generateur/kit-saloon/sources/*-gamma.jpg`) et les décors de la gare et de Providence (`generateur/kit-gare/sources/*-gamma.jpg`, montés par `gamma_gare.py`) ont été générés par IA avec Gamma. Les décors du Canyon de verre (`generateur/kit-canyon/sources/*-gamma.jpg`, montés par `gamma_canyon.py`), personnages civils compris, ont été générés par IA avec Gamma.

Le portrait de Salomé (`godot/assets/marchands/salome.webp`) provient d'une image de référence générée par IA avec Google Gemini par l'auteur du jeu, détourée et recolorée. La planche de la Veuve (`godot/art/sources/veuve-planche-gamma.jpg`, préparée par `veuve_planche.py` et découpée par `tourne.py`, pièces dans `godot/personnages/veuve/`) et les trois images des scènes de l'arc 3 (`godot/art/sources/arc3-*.jpg`, `godot/assets/arc3/`) ont été générées par IA avec Gamma, à partir d'images du jeu.

Les images de l’arc 4 ont été générées par IA avec Gamma : les trois scènes (`godot/assets/arc4/`), le docteur Sloane et son bras chirurgical (`godot/personnages/sloane/`), le portrait du Docteur Abel (`godot/assets/marchands/abel.webp`) et le kit de la Citadelle (`generateur/kit-citadelle/sources/*-gamma.jpg`, monté par `gamma_citadelle.py`).

Les images de l’arc 5 ont été générées par IA avec Gamma : le Baron Neon du duel final (`godot/personnages/baron/`), Jonas sur son perchoir (`godot/assets/arc5/`) ses scènes et l’épilogue (`godot/art/sources/arc5-*.jpg`, `godot/assets/arc5/`), les feux et le kit du relais (`generateur/kit-relais/sources/*-gamma.jpg`, monté par `gamma_relais.py`).

Les vignettes des attaques spéciales (`godot/assets/speciaux/`) sont recadrées dans l’illustration d’ouverture du jeu (`godot/art/sources/vesper-ouverture.jpg`), générée par IA, par `godot/art/speciaux.py`.

Les trois images des scènes de l’arc 1 (`godot/assets/arc1/`) ont été générées avec Google Gemini par l’auteur du jeu, puis retouchées et agrandies par `godot/art/arc1_bd.py`.

## Ce qui n’est pas réservé

Les éléments de tiers gardent leur propre licence et ne sont pas revendiqués ici :

- **FluidR3 GM** (Frank Wen, licence MIT) : banque d’instruments utilisée pour rendre une partie de la musique. Elle n’est pas incluse dans le dépôt. Sa mention :

  > Copyright © 2000-2002, 2008 Frank Wen
  >
  > Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:
  >
  > The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.
  >
  > THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
- **MuseScore General** (S. Christian Collins et contributeurs, licence MIT, certaines parties dans le domaine public ou sous CC0) : banque utilisée pour la trompette et les cordes de l’incendie du prologue. Elle n’est pas incluse dans le dépôt. Elle dérive de FluidR3 (Frank Wen, mention ci-dessus) et de FluidR3 Mono (Copyright © 2014-2017 Michael Cowgill, même licence). Copyright de l’adaptation © 2018-2021 S. Christian Collins ; la licence MIT ci-dessus s’applique.
- **Godot Engine** (licence MIT) et les composants qu’il embarque dans le jeu construit, dont sa police par défaut.

## Contenus produits avec des outils d’IA

Une partie des images a été générée avec OpenAI ImageGen ou Google Gemini, et une partie de la musique ou des sons avec des outils d’IA, dont ACE-Step (par exemple le solo d’harmonica du crépuscule, dans le prologue, relecture d’une mélodie composée pour le jeu). Les planches du bandit de dos et de profil, du bandit au masque à gaz, du sniper, de l’enforcer et du robot (`godot/art/sources/bandit-planche.png`, `bandit-masque-planche.png`, `sniper-planche.png`, `enforcer-planche.png`, `robot-planche.png`, `vesper-corps-planche.png`, `vesper-accessoires-planche.png`) ont été générées avec Google Gemini par l’auteur du jeu, comme le fond de la carte de campagne (`godot/assets/carte.webp`). La planche du marshal Cole (`godot/art/sources/marshal-planche.png`, pièces dans `godot/personnages/marshal/`) a été générée avec Google Gemini par l’auteur du jeu, puis découpée et retouchée par `godot/art/tourne.py`. La planche de la gatling (`godot/art/sources/gatling-planche.png`, pièces dans `godot/assets/gatling/`) l’a été aussi, puis retouchée par `godot/art/gatling.py`. Les planches de Vane (`godot/art/sources/vane-planche.png`, `vane-monture-planche.png`, pièces dans `godot/personnages/vane/` et `godot/personnages/cavalier/`) et les trois images des scènes de l’arc 2 (`godot/art/sources/wagons-scene.png`, `providence-scene.png`, `vane-chute-scene.png`, `godot/assets/arc2/`) ont été générées avec Google Gemini par l’auteur du jeu, puis découpées ou retouchées par `godot/art/tourne.py`, `monture.py` et `arc2_bd.py`. Le droit d’auteur sur une production générée par IA est incertain et dépend du pays. La réservation ci-dessus vaut dans la mesure où des droits existent ; elle n’en crée pas.

## Versions déjà publiées

Les versions publiées avant l’ajout de ce fichier l’ont été sous Apache License 2.0 sans exception. Les droits ainsi accordés restent acquis : ce fichier ne les retire pas. Il vaut pour les versions qui le contiennent, et en particulier pour les contenus nouveaux ou modifiés.
