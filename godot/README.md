# Neon Outlaw sous Godot

Godot 4.8, moteur Compatibility, Android en portrait. Les commandes partent de ce dossier.

- `core/` : règles portées de `src/core`, sans affichage. Ici comme dans les commentaires, `src/` désigne l’ancien jeu TypeScript, au commit `a26bd60`. Pas fixe de 1/60 s.
- `view/` : affichage interpolé, lumières 2D, interface. Le fond se remplace dans `view/backdrop.gd`.
- `core/yard.gd` : géométrie de la gare, à l'échelle du décor. Elle sert au dessin, au doigt, aux tirs et aux contacts. Une balle avance tout droit à l'écran et porte sa ligne au sol, du tireur à la profondeur visée. Elle ne touche que ce qui est à sa profondeur, sur la partie pleine du corps.
- `core/perspective.gd` : géométrie du jeu d'origine. Elle garde l'écartement des ennemis et la comparaison avec TypeScript (`World.fitted = false`).
- `view/walker.gd` : marche du robot et des colosses, réglée en mètres. Un pied posé ne bouge plus jusqu'à son lever. Les pièces viennent de `art/decoupe.py`, qui écrit aussi `view/cuts.gd`.
- `core/pace.gd` : fluidité mesurée à l'horloge sur 20 s de jeu, pauses exclues. Le `delta` de Godot est lissé et cache les à-coups.
- `view/cadence.gd` : bouton 60/120 Hz par `Surface.setFrameRate`. Android reste libre de refuser.
- Balles ennemies : le dessin compte. Contact dès que la balle entre dans le corps de Vesper (`Yard.FLESH`), sauf si une caisse doit l'arrêter avant.
- Caisses : une caisse placée entre le tireur et son but arrête la balle dès que la balle dessinée y entre (`Yard.CRATE`). Une caisse derrière le but ou derrière le tireur n'arrête rien.
- Niveaux lus dans un fichier : `core/blueprint.gd` contrôle un JSON au format 1 (`niveaux/`, voir `../generateur/FORMAT.md`), `view/kit.gd` assemble le décor de `kits/` une fois au chargement. `kits/` et `niveaux/` sont des copies de `../generateur`, écrites par `python ../generateur/livrer.py`. Les couverts restent des objets séparés, touchés selon leur dessin.
- Visée automatique : un ennemi masqué par une caisse passe après un ennemi dégagé. Le choix au doigt reste prioritaire. Sans cible, Vesper garde la balle qu'une caisse arrêterait.
- Prologue : `view/prologue.gd` porte, case par case, l'image (`assets/prologue/`, sources Gemini agrandies ×2 avec realesrgan-x4plus-anime), la durée, la caméra, les textes et les lueurs. Images importées avec perte (0,85). Lecture automatique au premier lancement, relecture par « Prologue » au menu, « Images fixes » coupe mouvements et effets. Son : `scripts/music/prologue.py`, une ambiance par groupe de cases. Images générées par IA (Gemini) et solo d'harmonica relu par ACE-Step : mention sur la page « Crédits » du menu, avec la confidentialité et les licences de tiers.
- Difficulté : `Level.STATION` règle les ennemis présents à la fois (`cap`), le rythme des arrivées et le total. `Level.NEON_LINE` reste la référence du moteur TypeScript.
- `art/relief.py` calcule les normales. `art/station.py` a produit les caisses peintes et une gare Blender, abandonnée. L'ancienne gare peinte, `art/sol.py` et `art/ciel.py` ne servent plus au jeu : images et explications dans `../docs/rendu/`.

Tests contre le moteur TypeScript. Ils couvrent PV, dégâts, cadences, déplacements, vagues, couverts et tirages. Les trajectoires et les contacts du pilote (`World.fitted = true`) diffèrent volontairement : ils relèvent de `tests/vue.gd`, et leur effet sur la difficulté de `tests/bilan.gd`.

    godot --headless --path . -s tests/run.gd

`tests/reference.json` et `tests/combat.json` sont figés. Pour les régénérer, extraire le commit `a26bd60`, y copier `reference.ts` et `combat.ts` dans `godot/tests/`, puis, à sa racine :

    npm ci
    node node_modules/rolldown/bin/cli.mjs godot/tests/reference.ts --platform node -o reference.mjs
    node reference.mjs reference.json

`bash tests/tout.sh` lance les tests sans affichage, `bash tests/tout.sh ecran` tous les tests qui rendent un verdict. La variable `GODOT` donne le chemin de l’exécutable.

### Comparer des variantes dans une seule copie

Depuis la racine du dépôt principal, ouvrir la copie d’essai. À la première ouverture, le script prend `HEAD` par défaut. Donner `--base <révision>` pour choisir une autre base.

~~~sh
python scripts/essais_godot.py ouvrir
godot --headless --path .worktree/essais-godot/godot --import
~~~

Modifier les fichiers dans `.worktree/essais-godot/godot/` et écrire les captures destinées au tri dans son sous-dossier `build/essais/`. Fermer Godot avant de terminer l’essai. Utiliser une option `--rendu` par fichier de référence, avec un chemin relatif à `build/essais/`.

~~~sh
python scripts/essais_godot.py archiver visee-vesper --rendu comparaison.png --terminer
~~~

L’archive locale se trouve dans `reports/essais-godot/visee-vesper/`. Elle contient `base.txt`, le patch Git si le projet a changé et les rendus sélectionnés. Avec `--terminer`, le script vérifie et enregistre le patch, puis annule les changements archivés, vide `build/essais/` et garde le cache d’import pour la variante suivante. Omettre `--terminer` pour poursuivre le même essai. Pour reprendre une variante, ouvrir la révision indiquée dans `base.txt` et appliquer `essai.patch` avec `git apply` depuis le worktree d’essai.

Tests des tirs et de l'affichage, puis hauteurs mesurées sur l'image (`docs/echelle.webp`) :

    godot --headless --path . -s tests/vue.gd
    godot --headless --path . -s tests/bilan.gd -- 100 10
    godot --headless --path . -s tests/marche.gd
    godot --headless --path . -s tests/contact.gd -- 100 6
    godot --headless --path . -s tests/caisses.gd -- 100 5
    godot --headless --path . -s tests/niveau.gd
    godot --path . -s tests/niveaux.gd
    godot --path . -s tests/assemblage.gd -- res://niveaux/gare-triage.json apercu.png
    godot --headless --path . -s tests/bilan.gd -- 100 30 cap=4 spawn_rate=1.0
    godot --path . --resolution 480x900 -s tests/souris.gd
    godot --path . --resolution 480x1000 -s tests/essai.gd
    godot --path . --resolution 1600x900 -s tests/tailles.gd -- tailles.png
    godot --path . --resolution 540x1200 -s tests/cadence.gd
    godot --path . --resolution 1080x1890 -s tests/echelle.gd -- <dossier>
    python art/metres.py <dossier> planche.png

APK : `godot --headless --path . --export-debug android-arm64 build/neon-outlaw-arm64.apk` (`android-x86_64` pour l’émulateur)

## Nouveau Vesper (en option, pas encore validé sur téléphone)

Réglage « Nouveau Vesper », éteint par défaut : `personnages/vesper2/Vesper2.tscn`, mêmes os et mêmes animations que l'ancien.

- `art/vesper2_dessin.py <sortie.png>` : détoure les planches `art/sources/vesper-corps-planche.png` et `vesper-accessoires-planche.png`, teint, et assemble les vues de dos, trois quarts et profil.
- `art/vesper2.py` : les pièces du jeu. Les armes, les mains qui les tiennent et les bottes au talon levé viennent encore de l'ancien dessin.
- Le bras gauche est mécanique, le droit porte un brassard : `Turned.arts` donne à chaque bras son dessin.

      python art/vesper2.py
      VESPER=vesper2 python art/vesper_tourne.py
      godot --headless --path . --import
      godot --headless --path . -s art/vesper_scene.gd -- vesper2

`tests/vesper.gd` et `tests/carabine.gd` acceptent `nouveau` pour vérifier ou filmer ce dessin.

## Vesper articulé (0.19.0)

Vesper est la scène `personnages/vesper/Vesper.tscn`, avec ses quatre armes, partout dans le jeu.

- `art/vesper.py` découpe `art/sources/outlaw.webp` en 38 pièces ; `art/vesper_scene.gd` écrit la scène : 43 os, manteau et écharpe déformés (`Polygon2D`), animations et `AnimationTree`. Seuls le crâne sans chapeau et les cuisses sont complétés par programme.
- `personnages/grip.gd` : un bras et son arme. Le bout du canon dessiné est `Yard.muzzle`, d'où partent les balles. Une arme de plus = ses pièces dans `OTHERS`, ses os et une ligne de `GRIPS`.
- `personnages/procedural_motion.gd` garde les appuis au sol, le talon levé et la perspective, chute comprise.
- L'animation avance avec le temps de la simulation : pause et Duel la suivent. Seule la chute suit l'horloge, la partie étant finie ; l'écran de défaite l'attend (`Gunman.FALL`).
- `tests/vesper.gd` vérifie canons, pieds, pause et chute ; `-- film <dossier> <arme>` écrit les images à 60 par seconde, `-- chute <image>` une planche de la chute.

    python art/vesper.py art/sources/outlaw.webp art/sources/outlaw_n.webp personnages/vesper
    godot --headless --path . -s art/vesper_scene.gd

Pourquoi pas `SkeletonModificationStack2D` pour la jambe et le bras : la documentation 4.8 le classe expérimental, et `TwoBoneIK` ne fait que tourner deux os. Essai sur deux os de 100 unités : but atteint sans échelle ; 10 unités trop court pour un but à 210, car il n'étire pas ; 42 et 66 unités d'écart quand le premier os est réduit de moitié en hauteur. Or la jambe raccourcit avec la perspective, et le canon doit tomber juste.

## Bandit articulé (0.20.2)

Le bandit reprend la méthode de Vesper, vu de face : `personnages/bandit/Bandit.tscn`, 16 pièces, 25 os, sans dessin nouveau.

- Commun aux deux : `art/pieces.py` (découpe), `art/figure_scene.gd` (atelier des scènes), `personnages/grip.gd`, `personnages/procedural_motion.gd`, `view/gunman.gd`.
- Propre au bandit : ses contours (`art/bandit.py`), ses os et ses animations (`art/bandit_scene.gd`).
- `ProceduralMotion` se règle par personnage : `facing` (de dos ou de face), `near` (écart des pieds), `limbs` (la jambe avancée passe devant), `topple` et `droop` (chute sur le flanc, du côté du coup), `crouch` (derrière un couvert).
- À terre, le corps articulé cède la place en un dixième de seconde à la pose dessinée de `falls.webp` (`LANDING` et `LAID` dans `view/stage.gd`) ; son revolver lui échappe et reste au sol (`_slip_gun`).
- `tests/bandit.gd` vérifie canon, pieds, pause, chute et raccord des deux côtés ; `-- film <dossier>` écrit les images de `docs/bandit-comparaison.mp4`.

    python art/bandit.py assets/syndicate.webp assets/syndicate_n.webp personnages/bandit
    godot --headless --path . -s art/bandit_scene.gd

## Un problème par ennemi, résultat de la lunette (0.47.0)

Terrain d'essai seulement ; la campagne ne change pas.

- `Skirmish.WOUND` : jumeaux contre les bandits, fusil à pompe contre l'enforcer, carabine contre le sniper et le robot, revolver dans le dos. Aucune arme ne descend sous la moitié de ses dégâts. `Finisher.needed` donne le conseil affiché ; à moins de 11 m, un ennemi derrière du bois appelle le fusil à pompe.
- Chaque vague mêle au moins deux problèmes (`niveaux/essai-tactique.json`).
- Mesure, 100 parties simulées par cas (`outils/mesure.sh`), les quatre armes en suivant le conseil contre la meilleure arme seule, revolver en secours : prudent 88 contre 69 (revolver), fonceur 78 contre 49 (jumeaux). Fonceur au fusil à pompe : 48, contre 73 avant.
- Lunette : la vue reste 1,1 s sur la cible après le coup (`Finisher.ECHO`) et dit tête, corps, manqué et de quel côté, ou arrêté par l'acier. Toucher l'écran l'écourte.
- Panneau du Terrain d'essai : texte court, « Toutes les commandes » pour le reste, page qui défile, « Commencer » toujours visible (`tests/panneau.gd`).
- Gatling sur chariot (`core/gatling.gd`, `view/cart.gd`) : prototype désactivé, absent des vagues. Voir `docs/PASSAGE.md`.

## Bandit de face, de dos et de profil (0.46.0)

- Il se tourne vers sa marche, ou vers Vesper quand il vise ou s'arrête (`Gunman._face`), à 11 radians par seconde, toujours en passant par le profil. Dans la campagne aussi ; aucune règle de tir ne change.
- Trois squelettes, un seul visible : `Bandit.tscn`, `dos/BanditDos.tscn`, `profil/BanditProfil.tscn`. `ProceduralMotion.adopt` passe pas, visée et couvert de l'un à l'autre. Le profil gauche est le miroir du droit.
- De dos le dessin est retourné : le revolver reste du côté de l'image d'où part la balle. De profil, le bras part de sa propre épaule : la balle dessinée part du canon montré et rejoint le but en ligne droite (`Stage._lift`) ; la simulation, elle, ne change pas.
- Il tombe toujours de face, seule pose à terre dessinée.
- Cape et écharpe moutarde, chapeau gris (`art/teinte.py`) ; le chevron de l'arme conseillée est blanc.
- Refaire les dessins, dans cet ordre, avec Python :

      python art/bandit.py assets/syndicate.webp assets/syndicate_n.webp personnages/bandit
      python art/bandit_tourne.py assets/syndicate.webp assets/syndicate_n.webp
      godot --headless --path . --import
      godot --headless --path . -s art/bandit_tourne_scene.gd -- dos
      godot --headless --path . -s art/bandit_tourne_scene.gd -- profil

## Éventail des armes (0.45.0)

Dans le Terrain d'essai seulement ; la campagne garde ses deux armes et son bouton.

- Un appui sur le bouton d'arme ouvre l'éventail (`Controls.FAN`), un second prend l'arme ; appuyer, glisser, relâcher marche aussi. Chaque arme montre chargeur et réserve ; la conseillée est dorée, la vide est grisée et refusée.
- Toucher à côté, ou de nouveau le bouton, ferme sans rien changer ni désigner. Sans choix, il se ferme en 4 s.
- Ralenti à 30 %, au plus 1 s (`Skirmish.WHEEL`) ; la réserve revient de 0,1 s par seconde. Vesper ralentit aussi. En ouvrant et fermant sans cesse pendant 10 s, on gagne 0,56 s.
- L'autre pouce déplace et esquive toujours. Un trajet très vif parti du bouton reste une esquive.
- `tests/gestes.gd` joue ces gestes avec des doigts simulés, bouton à droite et à gauche.

## Snipers postés et munitions (0.44.0)

- **Snipers** (`Skirmish.ALOOF`) : ils n'avancent plus, n'arrivent ni de flanc ni dans le dos, changent de poste après deux tirs et reculent sous 10 m. Avant, ils se rapprochaient à chaque changement de place, et contournaient Vesper de près quand ils ne le voyaient plus. Sans vue depuis deux postes, ils tirent sur le bois qui le cache. Toutes les armes à longue portée les atteignent.
- **Fusil à pompe** : 8 cartouches de réserve, 1 rendue par ennemi (18 et 2 avant ; `Skirmish.AMMO`). À sec, « PLUS DE CARTOUCHES », passage au revolver, point rouge sous l'arme ; le bouton saute les armes vides.
- **Vague bloquée** : quand Vesper tenait le fond du terrain, l'ennemi suivant n'avait plus d'entrée permise et n'arrivait jamais. Les portes restent ouvertes en dernier recours.

Joueur simulé, 100 parties : qui fonce, fusil à pompe 73, jumeaux 80, toutes les armes 62 ; prudent, toutes les armes 79, revolver 80. Foncer rapporte donc encore autant que la prudence. Piste non appliquée : avancer à 60 % de la vitesse ramène le fusil à pompe qui fonce à 60, sans gêner le joueur prudent.

## Retours du premier essai (0.43.0)

- **Esquive** : n'importe quel doigt, dans les deux sens. Avant, la moitié gauche ne servait qu'au déplacement et les boutons de droite avalaient le geste. Le doigt qui déplace Vesper esquive d'un coup sec (`Skirmish.FLICK`) ; un bouton répond au lever ou après 0,11 s. Test : `tests/gestes.gd`.
- **Lunette** (0.49.0) : 7 s, ralenti ×0,10. La croix part du buste et reste centrée sur l'ennemi : il reste à monter jusqu'à la tête (visée 4 fois plus lente que le doigt, sans accélération). Lever le doigt ne tire que sur un ennemi ; un toucher passe au suivant. Pause : douce, normale ou vive.
- **Conseil d'arme** près de la cible : chevron doré si l'arme convient ; sinon l'arme conseillée, cerclée de rouge si celle en main est mauvaise (`Finisher.needed`, `Finisher.poor`).
- **Tir d'instinct** (`Skirmish.SNAP`) : à moins de 5 m, un ennemi s'arrête et tire vite, au lieu de courir sans répondre.

Joueur simulé qui fonce, 60 parties, avant puis après : fusil à pompe 56 → 47 victoires et 49 → 90 PV perdus ; jumeaux 54 → 49 et 48 → 88 ; revolver 53 → 16 et 79 → 115. Les mesures précédentes du fusil à pompe (7 sur 120) venaient d'un joueur qui ne s'approchait jamais.

## Attaque spéciale, prototype (0.42.1)

Dans le combat tactique seulement, un bouton remplace Duel et Onde. Réglages et règles : `core/finisher.gd`. Vidéo, jauge accélérée : `docs/attaque-speciale.mp4` (Verdict, lunette, Rafale).

- **Jauge commune** : 60 s pour se remplir seule ; plus vite avec un ennemi abattu, la bonne arme, un baril ou une balle évitée par la roulade. Elle se vide à chaque usage.
- **Revolver, Verdict** : ralenti, trois cibles au plus, puis trois coups à la hanche. Sans choix, il prend sa cible et les plus proches. Un abri l'arrête : une cible masquée porte « ABRITÉ » et se refuse ; si toutes le sont, « TOUS ABRITÉS » et la jauge reste pleine. Une cible qui s'abrite après coup fait perdre la balle, qui abîme l'abri comme une balle ordinaire (jamais l'acier).
- **Fusil à pompe, Souffle** : 0,75 s de chargement, puis une onde de 6 m qui blesse, repousse, brise les abris proches et efface les balles.
- **Carabine, Lunette** : ralenti de 7 s, image grossie, Vesper immobile. Glisser vise, lever le doigt tire. Tête : mortel ; corps : 60 % de la vie. La balle perce le bois, l'acier l'arrête.
- **Jumeaux, Rafale** : 2,4 s de tir sur deux ennemis à la fois ; un seul s'il est désigné ou s'il est le dernier. Les chargeurs ne se vident pas.
- Baron et Marshal perdent 15 % de leur vie au plus par coup spécial et n'en meurent jamais.

**Coffre d'acier** (`coffre` du kit gare, contact `"acier"`) : il ne cède jamais. Vesper retient son tir quand l'acier cache sa cible ; un ennemi qui ne voit plus Vesper vient le contourner, au besoin dans son dos.

Parties simulées, 120 par équipement, avant puis après l'arrêt du Verdict par les abris : toutes les armes 109 → 107 victoires, revolver 106 → 99, carabine 60 → 59, fusil à pompe 9 → 7, jumeaux 6 → 6. Le joueur simulé à une seule arme ne revient jamais au revolver : ces trois derniers chiffres sont pessimistes.
Limites : l'avantage à changer d'arme reste mince ; vers la gauche, l'arme à la hanche passe de l'autre côté du corps.

## Combat tactique, prototype (0.39.0)

Seulement dans le terrain d'essai, bouton « Combat tactique (prototype) » ; la campagne ne change pas.
Tous les réglages et les règles sont dans `core/skirmish.gd`. Vidéo jouée par un joueur simulé : `docs/combat-tactique.mp4`.

- **Tir** : toucher un ennemi ou un baril le désigne, Vesper tire seul tant qu'il est là. Deux options à l'écran : cible à terre, changement d'arme.
- **Abri** : près d'une caisse, Vesper se baisse s'il n'a pas de cible ou s'il recharge ; il se découvre pour tirer. La caisse protège de face seulement et finit par céder.
- **Esquive** : balayage à droite de l'écran. Roulade à découvert, sans tir, protégée une fois toutes les 3 s ; glissade vers un abri proche, avec tir, sans protection.
- **Munitions** : bouton Recharger, rapide tant qu'il reste une balle, lent à vide, 20 % plus court à l'abri. Deux recharges avec plus de la moitié du chargeur en 6 s enrayent l'arme 2,5 s.
- **Ennemis** : ils visent, se cachent, changent de place ; deux tireurs au plus à la fois.
- **Arrivées** : portes de wagon, abris, flancs, téléportation du robot, signalées environ une seconde avant.
- **Derrière Vesper** : seul le revolver tire, par-dessus l'épaule.

Format de niveau : `"tactique": true`, contact `"explosif"` et liste `entrees` (`sorte` : `porte`, `flanc`, `abri`, `teleportation` ; position ou couvert ; `taille` maximale).

Parties simulées, 120 par équipement : toutes les armes 100 victoires, 76 PV perdus, 29 s ; revolver seul 95 victoires, 82 PV, 36 s.
Limites : l'écart entre les deux reste faible ; un ennemi arrivé par l'arrière est dessiné de face ; les portes ne s'ouvrent pas à l'image ; roulade et glissade sont des poses simples.

## Un rôle par arme (0.38.0)

Réglage `roles` de `core/arms.gd`. Dégâts par seconde sur un robot seul, en part du revolver, avant puis après :

| Arme | 4 m | 8 m | 12 m | 14 m | 20 m |
| --- | --- | --- | --- | --- | --- |
| Revolver | 1 | 1 | 1 | 1 | 1 |
| Jumeaux | 1,6 | 1,6 | 1,6 | 1,6 | 0 |
| Fusil à pompe | 2,0 → 1,7 | 2,0 → 1,0 | 2,0 → 1,0 | 1,2 → 0,6 | 0 |
| Carabine | 1,3 → 0,7 | 1,4 → 0,8 | 1,3 | 1,3 | 1,4 |

720 parties simulées par équipement : fusil à pompe seul, 99 % → 92 % de victoires et 39 → 120 PV perdus ;
revolver seul inchangé (95 %, 100 PV). Limite : ces joueurs simulés ne gagnent rien de mesurable à changer d'arme,
ni avant ni après ; seul un essai dira si le geste devient intéressant. La carabine seule reste la plus sûre (98 %).

## Main droite et rechargement de Vesper (0.37.0)

Entre deux tirs, l'arme bascule nettement et marque un temps : levier à la carabine, pompe au fusil. Le tir
suivant coupe toujours le geste. Quand Vesper vise presque droit devant du côté gauche, sa main droite
apparaît entre l'arme et le chapeau, bien à la carabine, à peine au fusil à pompe. `docs/main-droite.png` : 0.34.0 en haut.

## Enforcer et robot : bras plié (0.36.0)

Leur bras pivotait d'un bloc à l'épaule et l'avant-bras paraissait décroché. Il pivote maintenant au coude
dessiné, qui reste sous l'épaulière : avant-bras, canon et balle sont alignés (`Yard.SWING`). Le canon tire
donc de plus bas. 2 880 parties simulées sur les six niveaux, comparées à la 0.34.0 : 2 788 gagnées contre 2 791.
Films avant/après : `docs/enforcer.mp4`, `docs/robot.mp4`. Leur corps, lui, reste de face.

## Marshal Cole (remplace les marshals de la 0.30.0 et de la 0.35.0)

Trois vues peintes, comme le sniper : `art/tourne.py marshal` puis `art/tourne_scene.gd -- marshal face|dos|profil`. Ses règles de duel : `core/cole.gd`, `tests/cole.gd`.

## Fusil à pompe à deux mains (0.34.0)

- `Turned` sert aussi au fusil à pompe : même corps tourné, l'arme changée par `guns`. Le départ des plombs reste celui de `Stance`.
- Entre deux coups, la main gauche tire la pompe ; à la carabine, le levier est plus ample. Un tir coupe toujours le geste.
- `tests/carabine.gd` vérifie les deux armes ; `-- film <dossier> shotgun` écrit les images de `docs/fusil.mp4`.

## Carabine à deux mains (0.33.0)

- À la carabine, tout le corps de Vesper tourne vers la cible (`personnages/turned.gd`) ; les autres armes gardent leur dessin. `Stance.whole = false` rend l'ancien buste en miroir.
- `python art/vesper_tourne.py`, après `art/vesper.py`, puis `godot --headless --path . --import` et `-s art/vesper_scene.gd`. Le script enroule le buste et le manteau peints sur un volume et en tire 25 vues, de −60° à 60°, avec leurs normales. Le jeu fond deux vues voisines.
- L'arme est posée sur la ligne de tir de `Stance`, inchangée ; les bras la rejoignent. Le levier entre deux coups est seulement dessiné : un tir le coupe net.
- La chute garde le dessin de dos.
- `tests/carabine.gd` : mêmes tirs aux mêmes instants qu'avec l'ancien dessin, mains sur l'arme ; `-- film <dossier> carbine [avant]` écrit les images de `docs/carabine.mp4`.

## Planches à trois vues (sniper, enforcer, robot, bandit au masque)

- `python art/tourne.py`, puis `godot --headless --path . --import`, puis `godot --headless --path . -s art/tourne_scene.gd -- <sniper|enforcer|robot|masked> <face|dos|profil>` (le robot garde sa vue de face).
- La découpe est automatique : chaque pixel du corps revient à l'os le plus proche. On ne règle que les articulations, en pixels de la planche. `tourne.py` reteint aussi les poses à terre du sniper et de l'enforcer.
- Comparaison : `outils/film_planches.gd` (face, profil, dos, tir, chute, de nuit et à l'aube).

## Bandit au masque (Terrain d'essai)

- Il lance une grenade à gaz sur un Vesper resté une demi-seconde à l'abri (`core/gas.gd`), même sans être encore posté, au plus une toutes les 7 s : point de chute marqué 1,8 s avant le nuage, qui relève Vesper et lui prend 4 PV par seconde. Annonce : cercle « GAZ », « GAZ : SORTEZ ! » au-dessus de Vesper tant qu'il est dans la zone, un son au lancer et à l'éclatement. Dessin : `view/fumes.gd`. Film : `outils/film.sh film_gaz`.
- `outils/partie.gd` accepte `sans-masque` (chaque masqué redevient un bandit) et `compte` (grenades, secondes dans le nuage).

## Robot articulé (0.32.0)

- `python art/robot.py assets/syndicate.webp assets/syndicate_n.webp personnages/robot`, puis `godot --headless --path . -s art/robot_scene.gd`. La scène reprend les gestes du bandit.
- Son canon, dessiné seulement de face, est fait du tuyau de son épaule. Coudes et genoux s'ouvrent sur des vérins sombres (`rods`).
- Il n'a pas de pose dessinée à terre : c'est son corps articulé qui reste au sol.
- `tests/robot.gd` ; `-- film <dossier>` écrit les images de `docs/robot.mp4`.

## Enforcer articulé (0.31.0)

- Dessiné depuis sa planche : voir « Planches à trois vues ». Valeurs de `Yard` inchangées : les tirs et les contacts sont les mêmes qu'avant.

## Tireur d'élite articulé (0.29.0)

- Dessiné depuis sa planche : voir « Planches à trois vues ». Valeurs de `Yard` inchangées : les tirs et les contacts sont les mêmes qu'avant.

## Bandit : pas chassés et levée du bras (0.28.0)

- `ProceduralMotion.shuffle` raccourcit le pas de côté et écarte les pieds pour qu'ils ne se croisent plus.
- Le bras se lève en 0,2 s avec un départ et un arrêt adoucis ; la lueur de visée suit le bout de l'arme montrée.

## Vesper se tourne vers sa cible (0.27.0)

- `core/stance.gd` : `TURNED` l'active depuis la 0.27.1 ; à faux, le canon fixe d'avant revient. Revolver, fusil à pompe et carabine ; les pistolets jumeaux ne changent pas.
- Aucun dessin nouveau : à gauche, le buste passe en miroir ; l'arme pivote à la crosse et raccourcit vers le fond.
- Le bout du canon bouge, donc le départ des balles aussi : jusqu'à 1,2 m vers la gauche, 0,4 m vers la droite. Sans cible, le tir garde son couloir d'avant (`World._lane`) ; sinon le niveau 6 devient nettement plus dur.
- `World.hero_tip` donne ce départ. `tests/visee.gd`, `vesper.gd` et `vue.gd` comparent à ce départ, plus à `Yard.muzzle` ; `docs/tourne.mp4` compare avant et après.

## Un Duel par arme (0.26.0)

- `core/showdown.gd` réunit les effets et leurs réglages : Verdict (revolver), Rafale (pistolets jumeaux), Décharge (fusil à pompe), Percée (carabine). L'arme en main à la fin du Duel décide.
- Le moteur d'origine (`fitted` à faux) garde le Duel d'origine pour toutes les armes.
- `tests/duel.gd` vérifie les quatre effets ; `docs/duel.mp4` les montre.

## Deux armes par niveau (0.25.0)

- `Campaign.hero.weapon` et `hero.second` sont les armes emportées, choisies dans l'arsenal. Le terrain d'essai garde les quatre.
- La carabine (`Campaign.GIFT`) est offerte une fois le premier niveau gagné, et aux campagnes déjà plus loin. Une sauvegarde sans `second` reste lisible.

## Bras de Vesper et réglages d'armes (0.23.0)

- Le bras ne dépasse plus `Grip.ARM`. Quand Vesper vise à gauche, son buste penche (`ProceduralMotion.TILT`) ; au-delà, l'arme cède quelques degrés. Le départ des balles ne bouge pas.
- `core/arms.gd` réunit les portées et la perte de dégâts avec la distance. `CHOICE` choisit le réglage du jeu : depuis la 0.38.0, `roles` ; avant, `mesure` (jumeaux à 14 m, carabine +15 %) ; `actuel` rend les valeurs d'avant.
- `Aiming.CLOSE` (0.24.0, à l'essai) fait venir chaque tireur plus près, à sa distance et d'un pas pressé ; le sniper reste loin. `Aiming.APPROACH` l'active, éteint par défaut.

## Changer d'arme en jeu (0.22.0)

- Le bouton au-dessus de l'onde (touche C) passe à l'arme suivante de `World.carried`, liste de longueur libre ; il disparaît avec une seule arme. Avec le joystick de visée, il passe à gauche, au-dessus du Duel.
- Aucun tir pendant `World.SWAP` (0,35 s), sans pause. Chaque arme garde sa recharge : alterner ne rapporte pas de dégâts.
- L'arme choisie en jeu ne change pas celle équipée dans l'arsenal.
- `tests/arsenal.gd` vérifie l'ordre, le délai, la recharge et le toucher à deux doigts.
- Les tests avec affichage se lancent l'un après l'autre : le jeu se met en pause quand sa fenêtre perd le focus.

## Visée et arrêts (0.21.0)

- Le canon dessiné suit la balle, sans limite d'angle. `Grip.axis` est le cap du canon sur le dessin, `Body.goal` le but du dernier tir. Le bout du canon de Vesper ne bouge pas : sa balistique est inchangée.
- Le bras du bandit pivote à l'épaule (`Yard.SWING`) : épaule, canon et but sont alignés.
- `core/aiming.gd` réunit tous les réglages des tireurs : portée, durée de visée, arrêt après le tir, cadence, écarts d'une salve. Chacun s'arrête, vise la place de Vesper, tire, repart ; le sniper reste. Personne ne tire dans un couvert : il avance jusqu'à dégager sa ligne.
- Ces règles ne valent que pour les niveaux dessinés (`World.fitted`) : les traces du moteur d'origine sont inchangées.
- `tests/visee.gd` compare le canon à l'écran au départ réel des balles, `tests/arrets.gd` vérifie les règles ; `docs/visee.mp4` les montre.

## Ennemis, armes et essais (0.4.0)

Les dix ennemis, les quatre armes, le Duel, l'onde et le bouclier suivent les règles du moteur TypeScript (`tests/combat.json`). Tailles et hauteurs de vol, en mètres : `TALL` et `LIFT` dans `core/yard.gd` ; `tests/tailles.gd` en dessine la planche. Le bandit est une scène articulée comme Vesper ; robot, enforcer et Baron ont une marche calculée (`view/walker.gd`, pièces découpées par `art/decoupe.py`) ; sniper, taureau et cavalier sont d'une seule pièce.

Le panneau du terrain d’essai choisit le niveau, l'arme, le rang des trois compétences (0 à 3) et un ennemi à essayer seul. `Stage.warm()` dessine une fois, presque invisible, tout ce qui n'apparaît qu'en combat, pour que rien ne se compile pendant la partie. Un blocage de plus de 100 ms s'écrit dans le journal (`BLOCAGE`).

## Couverts et balles (0.4.1)

Vesper et les ennemis au sol longent les couverts sans y entrer. L'emprise se calcule en mètres dans `core/footing.gd` : largeur et profondeur du couvert, demi-largeur des pieds, déplacement balayé. Seuls le drone et la mine passent au-dessus ; le taureau brise la caisse qu'il touche. Un doigt posé juste derrière une caisse y arrête Vesper.

Les plombs d'un même tir s'arrêtent sur l'ennemi que ce tir vient d'abattre. Une balle dessinée sur un ennemi juste derrière sa ligne le touche.

    godot --headless --path . -s tests/couverts.gd -- 100 4
    godot --headless --path . -s tests/marche.gd -- colosses

## Musique, bruitages et vibrations (0.5.0)

`audio/` reprend `src/audio`. `jukebox.gd` joue les couches d'un morceau ensemble et cale les montées sur le temps. `sound.gd` choisit la musique selon le lieu et la pression, puis associe un bruit ou une vibration à chaque événement. Le champ `musique` d'un niveau prend une clé de `songs.gd` : `red-mesa`, `rails`, `canyon`, `citadel`, `relay` ou `baron`.

Godot ne lit pas l'Opus. Les morceaux d’origine ont donc été convertis en Vorbis (`ffmpeg -c:a libvorbis -q:a 6`), sauf les trois Red Mesa, repartis des WAV d’origine (`-q:a 5`). Les originaux sans perte des autres morceaux n’ont pas été retrouvés. Les bruitages, synthétisés à la volée dans le navigateur, sont rendus en fichiers par `python art/sons.py assets/sons`.

Les réglages sont dans `user://reglages.json`, écrits par `core/store.gd` : fichier temporaire relu, copie de l'ancien, puis remplacement.

    godot --headless --path . -s tests/son.gd

## Campagne (0.6.0)

![Accueil, récit, combat et atelier](docs/campagne-0.6.0.webp)

`core/campaign.gd` porte les règles de `src/game` : six niveaux, récit, expérience, crédits, améliorations, armes, compétences. Les gains d’un niveau ne comptent que s’il est gagné. `view/screens.gd` dessine les pages, `main.gd` les enchaîne. Le terrain d’essai et ses mesures restent accessibles depuis l’accueil, sans toucher à la campagne.

- Sauvegarde : `user://campagne.json`, version 1, contrôlée à la lecture. Un fichier abîmé laisse la place à la copie précédente (`.bak`). Si l’écriture échoue, un message le dit et la partie continue.
- Difficulté : `Campaign.PACE` donne, par niveau, les ennemis présents à la fois, le rythme, le total et la taille des vagues. Points de vie et dégâts sont ceux du jeu d’origine. `tests/campagne.gd -- bilan` fait jouer un automate qui achète entre les niveaux.
- Provisoire : les niveaux 3, 4, 5 et 6 gardent leur image du premier jeu (`assets/fonds.webp`), et leurs barrières sont des caisses.
- Boutons : au moins 54 unités, soit 48 dp sur un écran large de 360 dp. En fin de combat, ils ne répondent qu’après 0,8 s, pour qu’un appui destiné au jeu ne les touche pas.

    godot --headless --path . -s tests/campagne.gd
    godot --headless --path . -s tests/campagne.gd -- bilan 15 100
    godot --path . --resolution 432x936 -s tests/pages.gd -- encoche
    godot --path . --resolution 480x1000 -s tests/joystick.gd

## Effets et cadence d'affichage

Un effet dure le même temps à 30, 60 et 120 images par seconde. Le voile du Duel est un `Tween` natif de 150 ms, arrêté par la pause et immédiat si le système demande moins d'animations. Les autres effets suivent l'horloge ou le pas de simulation.

    godot --headless --fixed-fps 30 --path . -s tests/voile.gd -- 30

## Gare cyberpunk

![Le Triage et Le Dépôt pendant un combat](docs/gare-cyberpunk.webp)

Le reflet des voies (`sols.voie.reflet` du kit) défile et l'avis holographique respire. `Kit.moving()` les sort de l'image fixe. Un calque à part contient ce qui les recouvre : le shader les place ainsi sous les ombres et le décor, sans redessiner le fond. Si le système demande moins d'animations (`core/calm.gd`), ils restent figés.

Le niveau 2 de la campagne se joue dans ce décor, le niveau 1 dans le saloon ci-dessous. `Campaign.SCENES` associe un fichier à un niveau : il donne le décor et les couverts, `Campaign.plan()` garde les règles, et `tests/campagne.gd` vérifie que les deux concordent. Sur 120 parties automatiques, 114 gagnées contre 115 avec l'ancienne gare.

![La Ligne des néons, niveau 2](docs/ligne-des-neons.webp)

![Le Dernier Saloon, niveau 1, et Couvre-feu](docs/saloon-cyberpunk.webp)

`tests/reflet.gd` vérifie le défilement, la boucle de 13 s, l'arrêt, et un contraste d'au moins 3:1 entre le cœur d'une balle et le rail sous elle.

    godot --path . --resolution 720x1260 -s tests/reflet.gd -- <dossier>
