# Note de passage

À lire en premier par une nouvelle conversation. Écrite le 26 décembre 2026, mise à jour le 27 pour la version 0.48.0 (code 54) : voir « Version 0.48.0 » à la fin.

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
| `core/gatling.gd`, `view/cart.gd` | gatling, éteinte par défaut |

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

1. **Essai de la 0.47.0** : lunette, panneau, intérêt de changer d'arme. Le fonceur au fusil à pompe gagne 48 parties sur 100, contre 73 avant. S'il domine encore, ralentir Vesper vers l'avant est une piste, à ne pas appliquer sans l'accord de l'utilisateur.
2. **Gatling sur chariot** (idée de l'utilisateur), dessinée (planche Gemini, `art/gatling.py`, `view/cart.gd`) : Terrain d'essai, « Gatling (3e vague) : oui ». Éteinte par défaut ; elle prend la place des deux enforcers de la dernière vague (`Gatling.added`). Un passage, deux rafales, les caisses balayées cèdent, l'acier tient. Simulé, quatre armes, 100 parties (sans → avec) : fonceur 78 → 90, mobile 88 → 83, terré 80 → 80. Jumeaux hors de portée depuis le fond (14 m). Manquent : son de rotation et de tir propre, ligne d'aide, avis de l'utilisateur. L'arme de profil se lit mal quand elle plonge presque à la verticale vers Vesper. Film : `outils/film.sh film_gatling`, `docs/gatling.mp4`.
   « Jauge spéciale : rapide » (même panneau) remplit la jauge six fois plus vite, pour essayer les spéciaux (`Finisher.quick`).
3. **Bandit au masque à gaz** : Terrain d'essai seulement (`core/gas.gd`). Réglage du 27 décembre : à l'abri depuis 0,5 s, il s'arrête et lance, une grenade toutes les 7 s au plus, 4 PV par seconde dans le nuage. Mesuré sur 400 parties : prudent 76 % avec, 84 % sans ; fonceur 75 % et 74 % ; 1,8 grenade par partie prudente (0,6 avant), 0,7 pour le fonceur. Le masqué rend donc la prudence à peu près égale à la charge : à juger en jeu. Le son est emprunté (celui d'une phase du Baron) ; pas de ligne d'aide ni d'avis de l'utilisateur.
4. **Vues de dos et de profil** : sniper, enforcer et robot montés (`art/tourne.py`, `art/tourne_scene.gd`). Elles servent aussi en campagne. Restent à juger : corps du sniper sombre la nuit, acier de l'enforcer très clair.
5. **Bandit** : il tombe toujours de face. Le départ des balles de profil est corrigé pour tous les ennemis (`Stage._lift`, dessin seulement).
6. **Vesper** : rien à changer sans demande. Restent sa chute (« on en parle plus tard »), la main droite peu lisible au fusil à pompe côté gauche, l'écharpe toujours à gauche.

## Campagne sur carte (branche `claude/project-thread-zpqtej`)

- `core/route.gd` : lieux, règles de difficulté par lieu, composants ; `Route.shipped` = dernier arc livré (1). `view/carte.gd` : dessin.
- `core/campaign.gd` : sauvegarde v2 (lieux terminés, meilleur score par lieu, composants, choix), reprise de la v1. `decide()` existe, aucun choix écrit.
- `world.gd` : une seule ligne ajoutée, `lull` (temps en plus entre deux vagues, 1,65 s par défaut).
- Reste : trophées sans effet, décors du camp et de la prison, équilibrage à la main de l'arc 1, mode infini (issue GitHub).

## Combat tactique dans l'arc 1 (branche `claude/project-thread-7o4mpo`)

Réunit la campagne (3fee418) et la gatling (676a56d). Version inchangée (0.47.0), aucune installation.

- Un lieu passe au combat tactique dès que son fichier le dit (`tactique`) : `niveaux/arc1-*.json` donne alors tout (vagues, abris, entrées, `calme`), sans passer par les règles de `Route`. Le décor est recopié des deux niveaux du saloon, inchangé.
- `calme` : la vague suivante attend la mort du dernier ennemi, puis ce nombre de secondes.
- Menaces : bandit (prologue), robot (1.1), bouclier (1.2), arrivées dans le dos et Cole (1.3). Le taureau est retiré de l'arc 1 : il n'a pas de règles tactiques.
- Cole a désormais ses règles propres (voir « Duel contre Cole » plus bas).
- Au combat tactique, Vesper emporte toutes les armes possédées. Les arcs 2 et suivants (anciennes sauvegardes) gardent deux armes, Duel et Onde.
- Mesure d'un lieu : `outils/partie.gd -- revolver 100 next neuf place [maladroit] lieu=1.3` ; armé : `toutes … expert lieu=1.3 armes=revolver,dual,shotgun achats=damage_1`.
- Armes offertes : table `Campaign.GIFTS` (jumeaux après le prologue, pompe après 1.1, carabine après 1.3, comme avant), libellés `GIFT_LABELS`. Une partie enregistrée les reçoit à la reprise. La boutique ne vend donc plus aucune arme : les prix de `WEAPONS` ne servent plus.
- Gatling au Terrain d'essai, non corrigée : garder un des deux boucliers ramène le fonceur de 91 à 82 mais fait tomber le joueur prudent de 84 à 68.
- Reste : les rangs « Œil mort » et une partie de « Réflexes cyber » (Onde) n'ont plus d'effet au combat tactique, à traiter avec la progression et la boutique.

## Réunion du 27 décembre (branche `claude/project-thread-2rgqna`)

Réunit 7o4mpo (campagne, gatling, arc 1 tactique) et les planches d'ennemis. Version inchangée (0.47.0), aucune installation.

- 27 tests sans écran au vert. À l'écran, seul `gestes` échoue (« droite, sur l'arme »), comme sur la 0.47.0.
- Arc 1 et prologue : 30 mesures (cinq lieux, trois joueurs, revolver seul ou armé, 100 parties) identiques à celles de 7o4mpo avec les mêmes commandes. Avec le revolver seul à 1.1, le joueur prudent gagne 97 fois, pas 100.
- Le Vesper redessiné (autre conversation) n'est pas réuni ici.

## Duel contre Cole (branche `claude/project-thread-eak27e`, part de 2rgqna)

Version inchangée (0.47.0), ni installation, ni PR.

- Dessin : `art/sources/marshal-planche.png`, monté par `art/tourne.py marshal` puis `art/tourne_scene.gd -- marshal face|dos|profil`. Manches du manteau retirées, celle de droite reportée sur le bras de chair ; le bras mécanique reste nu. L'ancien marshal (scène, `squared.gd`, `marshal*.py`) est supprimé : l'historique le garde. Ce dessin sert aussi aux niveaux non tactiques.
- Règles : `core/cole.gd`, tous les réglages en tête. Tir ajusté (trait rouge figé, au-delà de 7,5 m), éventail (trois traits orange, en deçà), recharge de 2,6 s après deux salves (dégâts x1,8, sinon x0,65), tir ajusté doublé sous la moitié de sa vie. Vie x2,8. `niveaux/arc1-prison.json` : un bandit au lieu de deux à la dernière vague.
- Choix sans l'utilisateur, à confirmer : garde qui amortit, escorte réduite, éventail de .65 s même à bout portant (le test `_snap` l'admet).
- Simulé, 1.3, armes offertes, 100 parties (avant → après) : prudent 95 → 94, maladroit 75 → 80, fonceur 78 → 35. Revolver seul : prudent 92 → 95, maladroit 73 → 77. Pompe seul fonceur : 42 → 2. Jumeaux seuls : 14 → 15 (leurs munitions ne suffisent pas, comme avant). Le duel dure environ 12 s en simulation, avec 1,5 recharge. Cela ne dit rien du plaisir.
- Reste : son propre pour la recharge, réplique d'entrée et choix épargner/tuer (histoire), pose à terre (il bascule tel quel), lisibilité de Cole au loin sur téléphone. Film : `outils/film.sh film_cole` (dernière vague seule). Test : `tests/cole.gd`.

## Étal des marchands (branche `claude/project-thread-sev65o`)

- `view/etal.tscn` + `etal.gd` (`Stall`) : décor du lieu, portrait, comptoir, nom et mot. Styles du texte dans la scène. Un marchand de plus : son image dans `Stall.PORTRAITS`.
- La boutique appartient au dernier lieu fini (`Screens._stall_place`), le camp au départ : son marchand et son décor. Un marchand peut avoir son propre fond (`Stall.DECORS`) : Odile a son intérieur de saloon (`python3 art/marchands.py saloon`).
- Identité du camp (`generateur/kit-saloon/identite_camp.py`) : abris `abri-accu` et `abri-pieces` au volume de la caisse, panneaux solaires, silhouettes de tir en bois, drone abattu, avis de recherche posé sur une borne (validé par l'auteur).
- Identité des autres lieux de l'arc 1 (`identite_arc1.py`) : couvre-feu (caisses scellées, volets cloués, mât et herses), Dernier Saloon (casiers à bouteilles, pianos, arche « Chez Odile »), prison (scellés, munitions, projecteurs), cloche (lingots, bancs d'église, cloche et creusets). Mêmes positions d'abris, barils inchangés.
- `art/marchands.py` refait les images (sources dans le dossier partagé du projet, hors dépôt).
- `Campaign.RETIRED` : « Œil mort » n'est plus vendu (sans effet au combat tactique).
- En-tête de la boutique : toutes les armes possédées (elles partent toutes au combat tactique ; les arcs 2 et suivants des anciennes sauvegardes n'en emportent que deux).
- Réplique d'Odile changée en « Le verre est offert. Le reste se paie. » (les armes sont offertes), à confirmer par l'auteur ; le document d'histoire garde l'ancienne.

## Scènes BD de l'arc 1 (branche `claude/project-thread-5t20rb`)

- `view/scenes.gd` : trois scènes d'une case (retour avant 1.1, étoile avant 1.3, chute après 1.3), jouées par `Prologue`. `tests/scenes.gd` les couvre.
- Rien de neuf dans la sauvegarde : une scène d'entrée joue tant que le lieu n'est pas gagné (une fois par lancement), la chute à la première victoire. Le récit d'un lieu a un bouton « Revoir la scène ».
- Les scènes ne se jouent d'office qu'en jeu (`main.scenes_on`), pas sous les autres tests.
- `art/arc1_bd.py DOSSIER` refait les images (originaux dans le dossier partagé, hors dépôt).
- Sons réutilisés du prologue : `crepuscule`, `trahison`, `maison`.
- Légendes nouvelles, à valider par l'auteur.
- Dans un shader de toile, `COLOR` contient déjà la texture : garder la teinte dans un `varying` depuis `vertex()` (`Prologue.HAZE`, `Scenes.STREET`).

## Nouveau Vesper (27 décembre, en option)

Réglage « Nouveau Vesper », éteint par défaut ; l'ancien reste celui du jeu tant que l'utilisateur ne les a pas comparés sur son téléphone. Construction : README, « Nouveau Vesper ». Branche `claude/project-thread-n1y5lx`, partie de `2rgqna`.

- Mêmes os et mêmes animations ; les tests de canon passent avec les deux (`tests/vesper.gd -- nouveau`, `tests/carabine.gd -- nouveau`, `tests/capture.gd` avec `nouveau`).
- Ses quatre textures ont des mipmaps (fichiers `.import`) : à garder, sinon le dessin scintille.
- Manquent aux planches : mains tenant les quatre armes vues de dos (droite gantée, gauche mécanique) et bottes au talon levé vues de dos. Elles viennent de l'ancien dessin, reteintes.
- À juger : chapeau aux clous moins lisibles que l'ancien galon doré ; foulard et chapeau posés sur le corps.

- Suite complète : seul `tests/gestes.gd` échoue (« droite, sur l'arme »), de façon variable, de même sur la base cc00750.

## Version 0.48.0 (branche `claude/project-thread-eak27e`)

Réunit le duel contre Cole, onvdsr (campagne, boutique sev65o, décors h9n0n2, scènes 5t20rb, crédits) et le nouveau Vesper de n1y5lx au commit dc2a43b (carrure élargie, couleurs réchauffées, pantalon nettoyé ; d'abord réuni à 7b4939a), en option éteinte (`new_hero`). C'est la base à essayer ; les sections précédentes décrivent chaque chantier. Ni PR, ni fusion dans `main`, ni installation.

- Vérifié le 27 décembre : tests avec et sans écran (`gestes` a échoué dans la suite complète puis réussi relancé seul : échec intermittent, déjà vu sur la 0.47.0) ; parcours neuf P, 1.1, Q1, 1.2, 1.3 avec les trois scènes et la boutique, combats gagnés d'office ; reprise de sauvegardes écrites par le code 0.47.0 (24d1f8d) après 0 à 6 niveaux.
- Une partie 0.47.0 ayant gagné au moins un niveau retrouve tout l'arc 1 « fait » : les scènes ne s'y jouent pas d'office, mais chaque lieu fait se rejoue depuis la carte (moitié des crédits, sans points) et « Revoir la scène » montre ses scènes, chute comprise.
- Simulé, 100 parties, prudent / maladroit / fonceur, armes offertes : P 100/100/100, 1.1 100/99/100, Q1 97/87/93, 1.2 99/93/99, 1.3 94/80/35. Revolver seul, prudent / maladroit : P 100/100, 1.1 97/97, Q1 99/77, 1.2 96/88, 1.3 95/77.
- `generateur/kit-gare` contient de nouveau le coffre d'acier. `livrer.py --controle` signale encore les niveaux `arc1-*` et `essai-tactique`, sans source dans le générateur : c'est attendu.
- APK non construit : il doit l'être sur le poste de l'utilisateur, avec la même clé que la version installée (sinon Android refuse la mise à jour sans désinstaller, ce qui efface la partie). `--import` puis `--export-debug android-arm64`.
- Points à essayer : `docs/A-ESSAYER-0.48.0.md`.

## Arc 2, La Ligne (branche `claude/project-thread-n6hwgh`)

- Niveaux : `generateur/arc2-{triage,depot,dette,providence}.json`, puis `livrer.py`. `Route.shipped` = 2.
- 2.1 tireurs d'élite, 2.2 bandit au gaz, 2.3 à Providence avec la gatling puis Vane (voir « Duel contre Vane »).
- Récompenses qui agissent : étoile, éperons (`recovery`), munitions lourdes et canon long (`power`). Rivet vend `clip_dual` et `spare_shotgun`.
- Providence : `generateur/kit-gare/mort.py` (façades éteintes, ciel pâle) et la pièce `puits`.
- Aucun ennemi introuvable ni intouchable (`Skirmish.HUNT`) : parmi les deux derniers, repère après 3 s caché ; visé pour rien 6 s, il quitte son abri. `tests/debusquer.gd` le vérifie dans chaque niveau tactique.
- Tireur d'élite serré à moins de 7 m : trois balles en éventail (`Skirmish.SIDEARM`). Vaut pour tous les niveaux. Il rompt d'abord le contact s'il le peut ; l'éventail part quand il ne peut plus reculer. Vers 5 m les trois balles touchent ensemble (environ quatre fois un tir de bandit) : la parade est la roulade pendant l'annonce de 0,5 s.
- Difficulté, joueurs simulés, armes offertes, 100 parties (prudent / maladroit / fonceur) : 2.1 95/58/57, 2.2 81/85/71, Q2 89/59/72, 2.3 87/69/50. À régler après essai.

## Version 0.49.0 (branche `claude/project-thread-jmfn5h`, part de `main` 0.48.0)

Trois retours de l'utilisateur après la 0.48.0. Ni PR, ni fusion, ni APK, ni installation.

- **Lunette** (`core/finisher.gd`, `SCOPE`) : la croix part du buste et reste centrée sur l'ennemi ; monter jusqu'à la tête reste à faire. Visée constante (0,25 fois le doigt), plus d'accélération ni de frein. Lever le doigt dans le vide ou sur l'acier ne tire pas ; un toucher passe à l'ennemi suivant ; la fin du temps tire.
- **Arc 1 plus dur** : plus d'ennemis du prologue au Dernier Saloon (sources dans `generateur/`), vie de Cole 2,8 → 3,1. Temps calmes et dégâts inchangés. Simulé, 100 parties, armes offertes, prudent / maladroit (avant → après) : P 100/100 → 100/100 (PV perdus 10 → 15), 1.1 100/98 → 98/94, Q1 98/88 → 95/74, 1.2 99/86 → 95/81, 1.3 94/58 → 94/54. Revolver seul, maladroit : 100, 70, 70, 74, 76 (le test exige 60).
- **Transitions** (`view/curtain.gd`, `Curtain`) : carton d'entrée (1,15 s avant le combat, musique basse puis montante), bandeau de victoire ou de défaite avant la page, fondus entre les pages. Un toucher passe. Commun à tous les lieux, arc 2 compris. Actif en jeu seulement (`main.staged`) ; test `tests/transitions.gd`, film `outils/film.sh film_transitions`.
- Non fait : le Terrain d'essai n'a pas de transitions ; pas de son propre au carton (celui du Duel).

## Version 0.50.0 (branche `claude/project-thread-jmfn5h`)

Réunit la 0.49.0, les décors de l'arc 1 et le saloon d'Odile (`v0oof3`, 3ee7c2c) et l'arc 2 sans le duel contre Vane (`n6hwgh`, 802c9a6). Code 56. Ni PR, ni fusion, ni APK, ni installation. Un seul conflit, `art/marchands.py` (portrait de Rivet et fond du saloon).

- **Réglage « Aguerri »**, éteint par défaut (`Skirmish.VETERAN`, commit 2c83b15, à annuler seul au besoin) : dégâts reçus x1,3, visées des combats tactiques 20 % plus courtes. Choix du coordinateur, pas encore vu par l'utilisateur. Les rafales de la gatling et la grenade ne sont pas accélérées.
- Simulé, 100 parties, armes offertes, victoires et PV perdus, normal → Aguerri :

| Lieu | Bon joueur | Maladroit |
| --- | --- | --- |
| P | 100 % 15 → 100 % 22 | 100 % 25 → 98 % 45 |
| 1.1 | 98 % 51 → 93 % 74 | 94 % 79 → 45 % 111 |
| Q1 | 95 % 68 → 71 % 95 | 74 % 93 → 34 % 113 |
| 1.2 | 95 % 65 → 79 % 86 | 81 % 84 → 50 % 108 |
| 1.3 | 94 % 53 → 78 % 72 | 54 % 93 → 35 % 103 |
| 2.1 | 95 % 60 → 72 % 87 | 59 % 98 → 34 % 110 |
| 2.2 | 81 % 74 → 61 % 98 | 59 % 101 → 24 % 116 |
| Q2 | 89 % 71 → 54 % 107 | 49 % 101 → 23 % 117 |
| 2.3 | 87 % 69 → 53 % 101 | 37 % 110 → 19 % 117 |

- Le mode normal de l'arc 2 est dur pour un maladroit (37 à 59 % armes offertes). À juger à l'essai.
- `tests/gestes.gd` : ses échecs répétés venaient du test, pas des commandes. Il juge des durées de geste, et le rendu logiciel allongeait les images (234 à 305 ms mesurées pour un balayage de 110 ms). Il n'affiche plus d'images : 0 échec sur 5 passages. En jeu, un balayage parti du bouton d'arme vers l'éventail doit durer moins de 170 ms pour esquiver ; plus lent, il choisit l'arme sous le doigt.

## Duel contre Vane (branche `claude/project-thread-n6hwgh`, à partir de la 0.50.0)

- Règles : `godot/core/vane.gd`, réglages en tête. Quatrième vague de 2.3, seule. En selle (`cavalier`) : elle longe le fond et balaie de 5 balles ; les caisses les arrêtent. Sous 55 % de sa vie la monture tombe, elle continue à pied (`vane`) : elle court d'un flanc à l'autre, deux tirs, et un fouet toutes les 4,5 s (bande jaune au sol 0,95 s). Touché, Vesper est traîné de 2,6 m vers elle, hors de son abri. Manqué, elle reste 1,9 s à découvert (dégâts x1,8).
- Dessin : `art/tourne.py vane` puis `art/tourne_scene.gd -- vane face|dos|profil` ; en selle, image unique `art/monture.py`. Pas de manteau à pied. Images du duel : `outils/planche_vane.gd`.
- Simulé, 2.3 entier, 100 parties, armes offertes : prudent 87 %, maladroit 70 %, fonceur 44 % (prison de l’arc 1 : 94 / 54). Un bandit et l’enforcer de moins à la 3e vague, sans quoi le niveau ne passait plus « gagnable sans achat » (9 sur 20). Bandit resté dans le dos : corrigé en 0.51.0.
- Scènes : `WAGONS` (avant 2.1), `PROVIDENCE` (avant 2.3), `VANE` (après 2.3) dans `view/scenes.gd` ; images retouchées par `art/arc2_bd.py` (turquoise passé en jaune, bas de Providence assombri). Lueurs animées ; le faisceau du drone ne balaie pas.
- Reste : son du fouet et du galop (sons empruntés), réplique d'entrée, pose à terre de Vane (elle bascule), animation de la course.

## Version 0.51.0 (branche `claude/project-thread-n6hwgh`)

Réunit la 0.50.0, le duel contre Vane et ses scènes, et les décors peints avec Gemini (`v0oof3-camp-lumiere`, 38bce39). Code 57. Ni PR, ni fusion dans `main`, ni APK, ni installation. Aucun conflit. Points à essayer : `A-ESSAYER-0.51.0.md`.

- **Parties qui ne finissaient plus** : un bandit passé dans le dos pouvait alterner sans fin entre deux couloirs, au fond, sans ligne de tir (4 parties sur 100 en 2.3, joueur maladroit). Parmi les deux derniers, après 10 s dans le dos sans tirer, il revient devant (`Skirmish.HUNT.rear`). Après correction : 0 bloquée ; victoires inchangées (87 / 70 / 44). `tests/debusquer.gd` le vérifie.
- **Derniers décors** (`v0oof3-camp-lumiere`, cf032fc) : façades peintes (Gemini, Gamma) et hologrammes animés. Un conflit, `generateur/kit-gare/dessiner.py`.
- **Parties bloquées, suite** : Vane à pied butait sur une caisse, masquée. Elle est maintenant débusquée comme les autres (0 bloquée sur 240 parties rejouées du 2.3).
- **Frisson**, pour les deux modes (réglages dans `Skirmish.DANGER`, `GRAZE`, `ASSAULT`) : sous 30 % de vie, le décor se décolore, le bord bat en rouge, battement de cœur, musique au palier haut ; balle frôlée : sifflement, petite secousse (réglage « Secousses »), +2 % de jauge au plus toutes les 2 s ; dernière vague (et celle qui précède un chef, sauf au camp) : visées 8 % plus courtes, abris usés 1,25 fois plus vite, ennemis plus près et plus sur les flancs. `tests/frisson.gd`.
- **Mesuré avant le frisson → après**, joueurs simulés, armes offertes, 80 parties par case, victoires (avant le correctif de Vane, après lequel le 2.3 maladroit passe de 58 à 66) :

| Lieu | Normal, maladroit | Normal, prudent | Normal, fonceur | Aguerri, maladroit | Aguerri, prudent |
| --- | --- | --- | --- | --- | --- |
| P | 100 → 100 | 100 → 100 | 100 → 100 | 98 → 98 | 100 → 100 |
| 1.1 | 76 → 66 | 96 → 94 | 100 → 100 | 30 → 30 | 72 → 72 |
| Q1 | 91 → 92 | 96 → 99 | 96 → 91 | 60 → 51 | 84 → 80 |
| 1.2 | 90 → 84 | 100 → 100 | 98 → 98 | 55 → 50 | 84 → 85 |
| 1.3 | 85 → 72 | 89 → 92 | 22 → 22 | 52 → 39 | 84 → 84 |
| 2.1 | 59 → 62 | 96 → 90 | 60 → 58 | 36 → 26 | 74 → 74 |
| 2.2 | 88 → 80 | 80 → 86 | 70 → 62 | 35 → 46 | 60 → 51 |
| Q2 | 66 → 60 | 88 → 78 | 70 → 62 | 25 → 15 | 58 → 50 |
| 2.3 | 71 → 58 | 86 → 81 | 39 → 40 | 24 → 24 | 59 → 46 |

- **Poids**, après la réunion des dernières retouches (`v0oof3-camp-lumiere`, 4d2cdc2, textures compressées) : textures en mémoire 232-245 (0.50.0) → 243-274 Mo ; paquet de données 91 → 104 Mo.
- **Réglages après la suite de tests** (le dernier assaut rendait 1.2 et 1.3 trop durs sans achat) : assaut adouci (visées 8 % plus courtes, abris usés 1,25 fois plus vite) ; Vane, vie 2,5 → 2,1 et fouet 1,6 → 1,5. Le tableau ci-dessus date d'avant cet adoucissement : la 0.51.0 est donc un peu plus facile que ses colonnes « après ».

## Version 0.52.0 (code 58) : arc 3

- Branche `claude/project-thread-isqz63`. Règles : `core/ricochet.gd`, `drone.gd`, `heat.gd`, `veuve.gd` ; affichage : `view/canyon.gd` ; essais : `tests/arc3.gd`.
- Vesper retient son tir direct quand un civil est sur la ligne (pas au fusil à pompe, ni en ricochet).
- La Veuve n'est pas dans les essais d'ennemis de `contact` et `couverts` : elle n'existe qu'au combat tactique.
- Film de contrôle : `bash outils/film.sh` ne prend pas d'argument de lieu ; voir l'en-tête de `outils/film_arc3.gd`.
- À essayer : `A-ESSAYER-0.52.0.md`.

## Version 0.53.0 (code 59) : histoire de l'arc 3 et Veuve articulée

- Images Gamma : scènes avant 3.1 et 3.2, après 3.3 (`view/scenes.gd`, `art/arc3_bd.py`) ; planche de la Veuve (`art/veuve_planche.py` puis `art/tourne.py veuve` et `art/tourne_scene.gd`). `scipy` est requis pour `tourne.py`.
- Recette Gamma : `generate_image`, `referenceImages` = adresses raw GitHub d'images du dépôt, consigne longue en anglais (« hand-painted graphic-novel, fine dark ink outlines, watercolor », « NOT flat vector », « no text, no turquoise »). 70 crédits par image.

## Arc 4, La Citadelle (branche `claude/project-thread-66f06e`, 0.54.0, code 60)

- Courant : `core/power.gd`, `view/blackout.gd`. Recousus : `core/sewn.gd`. Sloane : `core/sloane.gd` (réglages en tête). Prisonnier : contact `enchaine` (seuls les tirs ennemis dans le noir le touchent).
- Niveaux `generateur/arc4-*.json` puis `livrer.py` ; kit `generateur/kit-citadelle/gamma_citadelle.py`.
- `Route.shipped` = 4. Choix « jonas » (`pardonne` ou `seul`) enregistré, sans effet avant l'arc 5.
- Tests : `tests/courant.gd`, `tests/sloane.gd`. Films : `outils/film_courant.gd`, `outils/film_sloane.gd`.
- Simulé, 40 parties (avisé / maladroit), armes offertes : 4.1 environ 80 / 60 %, 4.2 92 / 83 %, Q4 83 / 70 %, 4.3 65 / 65 %. Le joueur simulé apprend mal le courant : à juger à l'essai.


## Arc 5 (29 décembre) : visible

`Route.shipped = 5` (accord du 29 décembre). Règles : `core/water.gd` (citernes et courant), `core/baron.gd` (duel), `core/ally.gd` (Jonas), `core/tomb.gd` (quête de la tombe), dessin dans `view/flood.gd` et `view/baron_rig.gd` (jambes articulées, découpe par `art/baron_rig.py`), scènes dans `view/scenes.gd`, kit `generateur/kit-relais/`, tests `tests/arc5.gd`.

Difficulté réglée par simulation seulement (20 parties, sans achat) : F.1 13/20, F.2 12/20, Q5 17/20, F.1 sans Jonas 12/20. Aucun essai humain. À confirmer : les légendes des scènes. Essai à faire : `docs/A-ESSAYER-arc5.md`. Bras droit de Vesper reteint en cuir dans les scènes des arcs 1 à 4 (`art/vesper_bras.py`) : seul le gauche est mécanique.

## « Aguerri » durci sur les arcs 2 et 3 (30/12)

Avis après la 0.55.0 : arcs 2 et 3 finis en « Aguerri », très bien mais un peu faciles, la Veuve battue du premier coup. Mode normal et arcs 1, 4 et 5 inchangés (parties simulées identiques avant et après pour 2.2 et 3.3 en normal, 1.3 et 4.3 en Aguerri).

- **Cause mesurée** : l'équipement. Sans achat, ces arcs sont durs en Aguerri ; avec dégâts, cadence, compétences et pièces, les ennemis mouraient avant de tirer (3.3 : 7 tirs ennemis contre 14).
- **`core/grit.gd`** : la vie des ennemis suit une part du surcroît de puissance de feu (40 % à l'arc 2, 80 % à l'arc 3), leurs visées et la charge des drones raccourcissent (12 % au plus), un ennemi de plus à la fois si le surcroît dépasse 70 %, dégâts en plus selon armure et bouclier (20 % au plus). Sans équipement, rien de tout cela ne s'applique.
- **Veuve en Aguerri** (équipée ou non) : second tir à découvert 0,75 s après le premier, dégâts x1,25, recharge 2,6 → 1,6 s, reprise après un tir coupé 1,4 → 0,7 s, drones appelés à 65 % de sa vie au lieu de 50 %.
- Joueur simulé « expert », 60 parties, Vesper équipé, victoires avant → après : 2.1 60 → 50, 2.2 60 → 52, Q2 57 → 39, 2.3 56 → 45, 3.1 59 → 42, 3.2 60 → 55, Q3 54 → 44, 3.3 60 → 54 (prudent 59 → 28). Équipement supposé : arc 2, Pistolet et Cadence Neon, étoile, munitions lourdes, rangs 1/1/0 ; arc 3, les mêmes plus Double Neon, chargeurs de Rivet, peau de céramique, éperons, canon long, rangs 2/2/0. La vraie sauvegarde du téléphone n'est pas connue.
- `outils/partie.gd` accepte `objets=` et `competences=2,2,0`.
