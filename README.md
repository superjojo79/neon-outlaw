# Neon Outlaw

Jeu de tir pour Android en portrait, fait avec Godot. À Red Mesa, Vesper remonte la piste des batteries volées par le Syndicat Dust. Un prologue, cinq arcs et cinq quêtes annexes, jusqu’au duel contre le Baron Neon.

![Accueil, récit, combat et atelier](godot/docs/campagne-0.6.0.webp)

## Jouer

Fais glisser le doigt sur le terrain pour déplacer Vesper. Le tir est automatique. Touche un ennemi pour le choisir, ou active la visée au joystick dans les réglages. Le bouton Retour met le combat en pause.

- **Onde** détruit les projectiles proches et touche les ennemis autour de Vesper. Recharge de base : neuf secondes.
- **Duel** ralentit l’action pendant trois secondes. Touche les ennemis pour les marquer : chacun reçoit un tir critique à la fin du ralenti. Recharge de base : quinze secondes.
- Les caisses arrêtent les tirs des deux camps jusqu’à leur destruction.

Entre les niveaux, l’atelier vend des armes, des améliorations et des compétences. La partie est enregistrée sur l’appareil. Un niveau interrompu se reprend à son début. Désinstaller le jeu efface la sauvegarde.

Le jeu fonctionne hors ligne, sans publicité. Sa seule permission Android est `VIBRATE`.

Sur ordinateur : flèches pour se déplacer, Espace pour l’Onde, D pour le Duel, Échap pour la pause.

## Organisation

| Dossier | Contenu |
| --- | --- |
| [godot/](godot/README.md) | Le jeu et ses tests |
| [generateur/](generateur/FORMAT.md) | Kits de décor et niveaux, source des copies de `godot/kits` et `godot/niveaux` |
| [scripts/music/](docs/musique.md) | Composition de la musique |
| [docs/](docs/statut.md) | État du jeu, musique et décors |

## Construire

Il faut [Godot 4.8](https://godotengine.org/download/archive/4.8-stable/) et ses modèles d’export, un JDK et les outils de compilation du SDK Android. Leurs chemins se règlent dans l’éditeur, sous Export > Android.

~~~sh
mkdir -p godot/build
godot --headless --path godot --import
godot --headless --path godot --export-debug android-arm64 build/neon-outlaw-arm64.apk
~~~

L’APK est écrit dans `godot/build/`. C’est une version de test : ne pas la distribuer. Un APK ne met à jour le jeu installé que s’il est signé avec la même clé. Celui de GitHub reçoit une clé nouvelle à chaque construction : il ne remplace donc pas une version déjà installée.

## Tester

~~~sh
GODOT=chemin/vers/godot bash godot/tests/tout.sh
GODOT=chemin/vers/godot bash godot/tests/tout.sh ecran
python generateur/livrer.py --controle
~~~

`ecran` ajoute les tests qui dessinent le jeu. Après une modification dans `generateur/`, lancer `python generateur/livrer.py` pour mettre à jour les copies du jeu.

## Ancienne version

Jusqu’à la 0.15.0, le jeu était écrit en TypeScript avec Capacitor. Son dernier état est le commit [a26bd60](https://github.com/superjojo79/neon-outlaw/tree/a26bd60).

## Licence

- **Code** : [Apache License 2.0](LICENSE).
- **Images, sons (musique comprise), personnages et histoire** : [CC BY-NC-ND 4.0](https://creativecommons.org/licenses/by-nc-nd/4.0/deed.fr).
- **Partitions et code de dessin** : tous droits réservés. Détails dans [LICENSE-CONTENUS.md](LICENSE-CONTENUS.md).
