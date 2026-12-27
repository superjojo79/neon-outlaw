# Note de passage

À lire en premier par une nouvelle conversation. Écrite le 26 décembre 2026, version 0.47.0 (code 53).

## Où en est le dépôt

- Tout le jeu est dans `godot/` (Godot 4.8, GDScript). Branche de travail : `claude/project-thread-br4048`. `main` est en retard : ne pas y pousser.
- La campagne avance ailleurs, sur `claude/project-thread-9tzkfb` : éviter `core/campaign.gd`, `view/screens.gd`, `tests/campagne.gd`, `tests/pages.gd`. `main.gd` : seulement les parties `world.tactic` ou Terrain d'essai.
- Le combat tactique n'existe que dans Terrain d'essai, « Combat tactique ». Tout y dépend de `world.tactic` : la campagne ne doit pas changer.
- Téléphone : 0.47.0, installée le 26 décembre, essai en cours.

## Fichiers clés du combat

| Fichier | Rôle |
| --- | --- |
| `core/world.gd` | simulation à 60 pas par seconde, sans affichage |
| `core/skirmish.gd` | réglages et règles tactiques : ennemis, arrivées, abris, esquive, munitions, éventail, `WOUND` (arme contre ennemi) |
| `core/finisher.gd` | jauge, attaques spéciales, lunette (`SCOPE`, `ECHO`), arme conseillée (`needed`) |
| `core/arms.gd` | effet de la distance sur chaque arme |
| `niveaux/essai-tactique.json` | arène, abris, entrées, vagues |
| `core/yard.gd`, `core/footing.gd` | passage des mètres à l'écran, tailles, bouts de canon |
| `view/gunman.gd`, `personnages/procedural_motion.gd` | personnages articulés, vues face, dos, profil |
| `view/controls.gd`, `view/effects.gd`, `view/stage.gd` | boutons, signaux, dessin |
| `core/gatling.gd`, `view/cart.gd` | gatling, désactivée |

## Commandes, depuis `godot/`

`GODOT` est le chemin de l'exécutable console de Godot 4.8.

    bash tests/tout.sh            # sans écran
    bash tests/tout.sh ecran      # avec les tests qui dessinent
    bash outils/mesure.sh 100     # chaque arme seule contre les quatre, prudent et fonceur
    $GODOT --headless --path . -s outils/degats.gd        # dégâts par seconde, par arme et distance
    bash outils/film.sh film_lunette                      # vidéo de contrôle dans build/
    $GODOT --headless --path . --import                   # après tout nouveau dessin ou script
    $GODOT --headless --path . --export-debug android-arm64 build/X/neon-outlaw-X-arm64.apk

La version se change dans `project.godot` et `export_presets.cfg` (deux codes, deux noms). `run` compare le combat d'origine à 167 696 valeurs : elles doivent rester identiques.

## Règles du poste

- Travailler dans le dossier de travail Godot, jamais dans l'autre copie du dépôt, qui sert à une autre conversation. Ne rien supprimer qu'on n'a pas créé.
- N'installer aucun logiciel sur le PC. Laisser l'émulateur et le serveur adb en place.
- Téléphone : installer seulement avec l'accord écrit de l'utilisateur pour cette version, téléphone branché et jeu fermé ou en arrière-plan. `adb -s <série> install --user 0 -r`. En cas d'échec, ne rien désinstaller. Ne pas lancer le jeu ni simuler de geste.
- Pousser les versions stables sur la branche de travail est permis. `main`, demandes de fusion et publication : accord à part.
- Aucun chemin personnel dans les fichiers : le dépôt est public.
- Parler de Vesper au masculin. Donner les défauts d'abord, avec des mesures. Économiser les tokens.

## Pièges connus

- Le jeu se met en pause quand la fenêtre perd le focus : un test avec fenêtre doit relancer `_play()`.
- Un monde sans ennemi ni arrivée est gagné aussitôt : pour un essai posé, garder `to_spawn = 1` et `_spawn_timer = -INF`.
- `--import` et l'export modifient `assets/prologue` : `git checkout -- assets/prologue` ensuite.
- Un nouveau type d'ennemi doit figurer dans `World.FOES`, `Yard` (`TALL`, `DRAWN`, `TIPS`, `SOLID`), `Ballistics.TIPS` et `Blueprint.TYPES`.
- Le bandit change de squelette en se tournant : relire `actor.motion` à chaque pas. Refaire ses scènes si `pieces.json` change (ordre dans le README).
- Les joueurs simulés comparent des réglages ; ils ne disent pas si c'est amusant. Avec 100 parties, un écart de moins de 13 points ne prouve rien.

## Reste à faire

1. **Essai de la 0.47.0**, premier retour de l'utilisateur (26 décembre) : page de réglages validée ; changer d'arme a maintenant un intérêt ; foncer au fusil à pompe ne domine plus, sur quelques parties ; le combat est devenu « beaucoup plus difficile » (à préciser : bien ou trop ?). Lunette : « beaucoup mieux », validée ; il a eu du mal à la déclencher la première fois (jauge longue à remplir). Ne pas ralentir Vesper vers l'avant sans son accord.
2. **Gatling sur chariot** (idée de l'utilisateur). Pour l'activer, remplacer `"sniper": 1` par `"gatling": 1` dans la troisième vague de `niveaux/essai-tactique.json`. Elle roule au fond, annonce 1,5 s, balaie une bande rouge 1,5 s, puis son servant recharge 1,9 s à découvert. Une caisse à moins de 4,5 m devant Vesper arrête ses balles. Mesuré avec elle : quatre armes 76 (prudent) et 75 (fonceur), meilleure arme seule 66 et 43. Il manque un vrai dessin, un son, une épave, une ligne d'aide et l'avis de l'utilisateur. Film : `outils/film.sh film_gatling`.
3. **Bandit au masque à gaz** : monté (branche `claude/project-thread-2rgqna`), Terrain d'essai seulement, voir `core/gas.gd`. Mesuré sur 400 parties : prudent 85 % avec, 84 % sans ; fonceur 75 % et 74 % ; 0,6 grenade par partie prudente. Manquent un son, une ligne d'aide et l'avis de l'utilisateur.
4. **Vues de dos et de profil** : sniper, enforcer et robot montés sur la même branche (`art/tourne.py`, `art/tourne_scene.gd`). Elles servent aussi en campagne. De profil, la balle part jusqu'à 57 cm du canon (enforcer), 49 (robot), 45 (masqué), 21 (sniper). Restent à juger : corps du sniper sombre la nuit, acier de l'enforcer très clair.
5. **Bandit** : de profil vers la droite, la balle part jusqu'à 65 cm derrière le canon ; il tombe toujours de face.
6. **Vesper** : rien à changer sans demande. Restent sa chute (« on en parle plus tard »), la main droite peu lisible au fusil à pompe côté gauche, l'écharpe toujours à gauche.

## Nouveau Vesper (27 décembre, en option)

Réglage « Nouveau Vesper », éteint par défaut ; l'ancien reste celui du jeu tant que l'utilisateur ne les a pas comparés sur son téléphone. Construction : README, « Nouveau Vesper ». Branche `claude/project-thread-n1y5lx`, partie de `2rgqna`.

- Mêmes os et mêmes animations ; les tests de canon passent avec les deux (`tests/vesper.gd -- nouveau`, `tests/carabine.gd -- nouveau`, `tests/capture.gd` avec `nouveau`).
- Ses quatre textures ont des mipmaps (fichiers `.import`) : à garder, sinon le dessin scintille.
- Manquent aux planches : mains tenant les quatre armes vues de dos (droite gantée, gauche mécanique) et bottes au talon levé vues de dos. Elles viennent de l'ancien dessin, reteintes.
- À juger : chapeau aux clous moins lisibles que l'ancien galon doré ; foulard et chapeau posés sur le corps.

- Suite complète : seul `tests/gestes.gd` échoue (« droite, sur l'arme »), de façon variable, de même sur la base cc00750.
