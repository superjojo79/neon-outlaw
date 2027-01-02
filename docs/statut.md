# État de la version 0.54.0

La campagne Godot comprend le prologue, les arcs 1 à 4 et les quêtes Q1 à Q4. Le relais et le toit sont prévus sur la carte. Pour une nouvelle partie, la version livrée s’arrête à la Citadelle. Le choix concernant Jonas est enregistré et attend ses conséquences dans l’arc 5.

## Vérifier la campagne

Depuis la racine, avec Godot 4.8, lancer une première importation puis les tests. La commande avec `ecran` demande un affichage.

```sh
godot --headless --path godot --import
bash godot/tests/tout.sh ecran
```

Le workflow Android analyse les scripts, lance la suite avec affichage sous Xvfb et construit un APK de débogage arm64. Vérifier le résultat sur le commit concerné. Le test graphique `tests/essai.gd` vérifie la présence des adversaires. Il ne valide ni la fluidité sur téléphone ni la libération de toutes les ressources à la fermeture.

Pour isoler la progression et les simulations, lancer les commandes suivantes. Les deux nombres sont les bornes incluses des arcs. Le prologue appartient à l’arc 0. Le dernier lot ignore les lieux encore indisponibles.

```sh
godot --headless --path godot -s tests/campagne.gd
godot --headless --path godot -s tests/campagne.gd -- lieux 0 1
godot --headless --path godot -s tests/campagne.gd -- lieux 2 2
godot --headless --path godot -s tests/campagne.gd -- lieux 3 3
godot --headless --path godot -s tests/campagne.gd -- lieux 4 5
```

Le test de progression simule notamment une ancienne livraison limitée à deux arcs. Les lots de jouabilité utilisent chacun la valeur de `Route.shipped` du jeu. Ils contrôlent les intervalles entre vagues et demandent au moins 12 victoires sur 20 sans achat par lieu. Les journaux de la suite se trouvent dans `godot/build/tests/campagne-*.log`.

## Mesures locales et limites

Sur Windows, les 17 lieux ont passé ce seuil. Les missions 4.1, 4.2 et 4.3 ont donné respectivement 16, 15 et 16 victoires. Le bot protège le prisonnier de Q4 en maintenant le courant (16 victoires contre 11 avec sa stratégie habituelle). Les mêmes graines servent à chaque comparaison. Ces résultats ne mesurent pas la difficulté pour un joueur qui découvre les règles.

Le test de contact compare les tirs à une planche fixe. Il vérifie séparément les deux canons des jumeaux à 12 et 16 mètres. Le test `tests/jumeaux.gd` rejoue aussi les 320 premiers pas de la graine 100 face au Baron. Il relève les pixels opaques des pièces articulées et l’écart en profondeur. Les tirs superposés au personnage à l’écran peuvent encore se trouver devant lui lorsqu’ils atteignent leur portée maximale.

Le test graphique local a affiché les 15 adversaires sans Sprite2D orphelin en sortie. Godot a encore signalé d’autres objets à la fermeture. Contrôler leur évolution au fil de plusieurs missions avant de conclure à une fuite en jeu.

## À contrôler sur téléphone

Suivre la [fiche d’essai de la Citadelle](../godot/docs/A-ESSAYER-0.54.0.md). Vérifier que le premier conseil permet de repérer les transformateurs, que le joueur se déplace après la coupure et qu’il comprend la vitre de Sloane. Mesurer aussi la fluidité, la chauffe et l’autonomie sur une longue partie ([#2](https://github.com/superjojo79/neon-outlaw/issues/2)).

---

# Archive de la 0.17.0

Les limites et chiffres qui suivent concernent exclusivement l’ancienne campagne en six niveaux.

Le jeu Godot remplace l’ancien jeu TypeScript. Son contenu est celui du pilote 0.6.0 : six niveaux, récit, atelier, réglages, sauvegarde, musique en couches et terrain d’essai. Depuis la 0.17.0, les niveaux 1 et 2 se jouent dans des décors assemblés : le saloon cyberpunk au crépuscule, puis la gare aux rails iridescents. Leurs règles n’ont pas changé. « Couvre-feu », le saloon de nuit, est au Terrain d’essai. Les validations des versions 0.5.0 à 0.15.0 restent lisibles dans l’historique, au commit `a26bd60`.

## Limites connues

- **Difficulté irrégulière.** Un joueur automatique gagne 87 % à 97 % des parties aux niveaux 1, 2, 3 et 5, 54 % au niveau 4 et 33 % au niveau 6. Contre le Baron, une seule de ses trois façons de jouer gagne.
- **Vesper sur la terre rouge.** Au niveau 1, la teinte moyenne de Vesper est proche de celle du sol (écart de 20 sur 255, contre 45 dans la gare). Ses contours clairs le détachent.
- **Décors provisoires.** Les niveaux 3, 4, 5 et 6 gardent l’image de l’ancien jeu, et leurs barrières sont des caisses.
- **Balles sur les rails.** Quand un reflet clair passe dessous, le contraste du cœur d’une balle descend à 3:1, contre 7,5:1 sans reflet. Un liseré sombre a été essayé : large, il efface la traînée turquoise ; réduit, il n’apporte rien.
- **Marche du bandit.** Ses jambes sont un peu trop écartées.
- **Musique.** Seuls les morceaux Red Mesa viennent d’un original sans perte. Les autres ont été compressés deux fois.
- **Ancienne sauvegarde.** La progression de la 0.15.0 n’est pas reprise.
- **Publication.** Le projet produit un APK de debug. Le Play Store demande un AAB signé, qui passe par la construction Gradle de Godot, pas encore configurée.

## Contrôles

- **Téléphone, pilote 0.6.0 :** campagne essayée sur un Galaxy S25 Ultra, sans ralentissement ni défaut visuel gênant signalé.
- **Téléphone, pilote 0.2.x :** 60 et 120 images par seconde mesurées sur 20 s, aucune image en retard. La campagne n’a pas encore été mesurée.
- **Tests automatiques :** `godot/tests/tout.sh` compare les règles aux références de l’ancien moteur (167 696 vérifications) et contrôle tirs, couverts, campagne, sauvegarde, sons et pages. GitHub lance les tests sans affichage et construit l’APK à chaque pull request.
- **Décors cyberpunk :** testés sur poste et émulateur. Pas encore mesurés sur téléphone.
- **Permissions :** `VIBRATE` seulement, vérifié sur l’APK à chaque construction.

## Avant une diffusion

Mesurer fluidité et autonomie sur la campagne complète, régler la difficulté avec des joueurs, terminer les décors, puis préparer la clé de signature et le dossier de publication ([#3](https://github.com/superjojo79/neon-outlaw/issues/3)).
