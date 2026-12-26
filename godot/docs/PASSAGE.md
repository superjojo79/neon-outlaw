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
3. **Bandit au masque à gaz** : planche validée, `art/sources/bandit-masque-planche.png`. Suivre `art/bandit_tourne.py` et `art/bandit_tourne_scene.gd`. Placer le raccord du poncho de profil sous le bras, vérifier la lisibilité de nuit. Rôle proposé, pas validé : grenade à gaz annoncée, qui fait sortir de l'abri.
4. **Vues de dos et de profil des autres ennemis.** Part du temps de marche, sur 50 parties simulées avec la gatling dans les vagues :

   | Ennemi | De profil | De dos | Vers Vesper |
   | --- | --- | --- | --- |
   | sniper | 80 % | 20 % | moins de 1 % |
   | robot | 68 % | 10 % | 22 % |
   | enforcer | 64 % | 3 % | 33 % |

   Ordre conseillé : sniper, enforcer, robot. Une planche Gemini par ennemi (face, dos, profil droit) : trois images si la première convient. Le profil gauche est le miroir. Les autres ennemis n'apparaissent pas dans le combat tactique.
   **Sniper : planche reçue**, `art/sources/sniper-planche.png` (face, dos, profil droit, trois vues de la cape et fusil, tous séparés, fond vert). À savoir avant de monter :
   - Elle change le personnage : cape écrue au lieu de violette, un œil orange au lieu de deux verres turquoise. Refaire aussi la vue de face, sinon il changerait de couleur en se tournant.
   - De profil, les bras sont dessinés en visée devant le buste, sans fusil : il faut les détacher et reboucher la veste dessous. La cape en cachera une partie.
   - Aucune pose à terre : reteindre sa ligne de `assets/falls.webp` (voir `art/teinte.py`) ou demander un dessin.
   - Un liseré jaune entoure les pièces et les trous de la cape : à retirer au détourage.
   - Vérifier de nuit que la cape claire n'attire pas plus l'œil que Vesper, et au désert qu'elle ne se fond pas dans le sable.
   **Enforcer : planche reçue** le 26 décembre, à ranger sous `art/sources/enforcer-planche.png` (face, dos, profil droit, bouclier en trois vues, fond vert). À savoir avant de monter :
   - Armure gris acier au lieu de violette. Le coffre d'acier du décor a le même gris et les mêmes rayures jaunes et noires : risque de confusion. Le gris neutre se teinte bien (`art/teinte.py`) ; couleur à faire choisir par l'utilisateur. Refaire aussi la vue de face.
   - Le revolver est dessiné dans la main sur les trois vues : le détacher de face et de dos, où il pend vers le bas.
   - De profil, un seul bras, tendu devant le buste : reboucher l'armure derrière lui. Le bras du bouclier manque ; le bouclier peut le cacher.
   - Aucune pose à terre : reteindre sa ligne de `assets/falls.webp`.
   **Robot : planche reçue** le 26 décembre, `art/sources/robot-planche.png` (face, dos, profil droit, fond vert). La plus fidèle des trois : même dessin et mêmes couleurs que le jeu. À savoir avant de monter :
   - Elle lui donne un gros revolver, que le robot du jeu n'a pas. Le montrer sur toutes les vues ou sur aucune, sinon il apparaîtrait en se tournant ; choix de l'utilisateur. Avec l'arme, reprendre le bout du canon (`Yard.SWING`, `Yard.TIPS`).
   - De profil, le bras tendu cache le haut du buste et une partie du foyer : à reboucher.
   - De dos, le foyer orange ne se voit plus : vérifier de nuit qu'il reste lisible, au besoin par un liseré ou une lueur aux cheminées.
   - Aucune pose à terre nécessaire : sa chute est animée par le code.
5. **Bandit** : de profil vers la droite, la balle part jusqu'à 65 cm derrière le canon ; il tombe toujours de face.
6. **Vesper** : rien à changer sans demande. Restent sa chute (« on en parle plus tard »), la main droite peu lisible au fusil à pompe côté gauche, l'écharpe toujours à gauche.
