# Bilan de progression

Mesure reproductible des gains, du catalogue et de la difficulté de la campagne, référence « avant » pour les réglages #87 et #88. L'outil ne change aucune règle de jeu.

- Date : 2 janvier 2027.
- Commit : `8cc575b` (`main`, version 0.56.4) ; l'outil et ce document sont ajoutés par la PR de #83.
- Commandes, depuis la racine du dépôt :

      godot --headless --path godot -s outils/bilan_progression.gd -- eco
      godot --headless --path godot -s outils/bilan_progression.gd -- combat

  `tout` enchaîne les deux. `eco` dure moins d'une seconde ; `combat` enchaîne 128 passes de 20 parties (environ 35 minutes). Le script détourne `Campaign.path` vers un fichier temporaire : il ne lit ni n'écrit la partie du joueur.

## Économie

| Lieu | Arc | Ennemis | Crédits | XP | Crédits cumulés | Niveau | XP du niveau |
|---|---:|---:|---:|---:|---:|---:|---:|
| P | 0 | 9 | 90 | 450 | 90 | 3 | 200/225 |
| 1.1 | 1 | 16 | 172 | 845 | 262 | 5 | 483/505 |
| 1.2 | 1 | 14 | 168 | 820 | 430 | 7 | 41/1 135 |
| 1.3 | 1 | 10 | 164 | 720 | 594 | 7 | 761/1 135 |
| 2.1 | 2 | 14 | 176 | 850 | 770 | 8 | 476/1 702 |
| 2.2 | 2 | 15 | 178 | 855 | 948 | 8 | 1 331/1 702 |
| 2.3 | 2 | 14 | 344 | 1 380 | 1 292 | 9 | 1 009/2 553 |
| 3.1 | 3 | 15 | 170 | 825 | 1 462 | 9 | 1 834/2 553 |
| 3.2 | 3 | 14 | 156 | 750 | 1 618 | 10 | 31/3 829 |
| 3.3 | 3 | 11 | 314 | 1 250 | 1 932 | 10 | 1 281/3 829 |
| 4.1 | 4 | 11 | 138 | 670 | 2 070 | 10 | 1 951/3 829 |
| 4.2 | 4 | 12 | 198 | 675 | 2 268 | 10 | 2 626/3 829 |
| 4.3 | 4 | 11 | 424 | 1 460 | 2 692 | 11 | 257/5 743 |
| F.1 | 5 | 14 | 204 | 840 | 2 896 | 11 | 1 097/5 743 |
| F.2 | 5 | 4 | 438 | 1 685 | 3 334 | 11 | 2 782/5 743 |
| Q1 | 1 | 15 | 162 | 795 | 3 496 | 11 | 3 577/5 743 |
| Q2 | 2 | 14 | 160 | 780 | 3 656 | 11 | 4 357/5 743 |
| Q3 | 3 | 14 | 148 | 720 | 3 804 | 11 | 5 077/5 743 |
| Q4 | 4 | 13 | 202 | 745 | 4 006 | 12 | 79/8 614 |
| Q5 | 5 | 14 | 148 | 735 | 4 154 | 12 | 814/8 614 |

- 15 lieux principaux : 184 ennemis, 3 334 crédits (3 034 en ne comptant que `World.FOES`, 300 de primes de Recousus), 14 075 XP.
- 5 quêtes : 70 ennemis, 820 crédits, 3 775 XP.
- Total : 254 ennemis, 4 154 crédits, 17 850 XP ; Vesper finit niveau 12, 814/8 614 XP.

### Catalogue

| Poste | Articles | Crédits |
|---|---:|---:|
| Ajouts d'armes (`Campaign.UPGRADES`) | 7 | 1 070 |
| Composants du corps vendus (`Route.ITEMS` avec `price`) | 3 | 350 |
| Rangs de compétence vendus (hors retirés) | 6 | 500 |
| Total | 16 | 1 920 |

- Ratio des 15 lieux principaux sur le catalogue : 3 334 / 1 920 = 173,6 % (cible ~60 %).
- Sans les primes de Recousus : 3 034 / 1 920 = 158,0 %.
- Le catalogue (1 920 crédits) est atteint après le lieu 3.3 (1 932 crédits cumulés).

### Ce que compte `eco`

- Crédits et XP : somme, sur les vagues de `Campaign.plan_of(id)`, de la prime de chaque ennemi.
- Recousus (`sewn`, absents de `World.FOES`) : un Recousu est un bandit (`Sewn.BODY`) ; libéré dans le noir, il paie `Sewn.BOUNTY` fois la prime d'un bandit, soit 20 crédits et 50 XP (`core/sewn.gd`). Abattu sans être libéré, il ne paie que 10 crédits.
- Pilleurs de la tombe (`raider`, Q5) : absents de `World.FOES` eux aussi, ils suivent `Tomb.BODY` (un bandit) : 10 crédits et 50 XP.
- Hors gouttes aléatoires (santé, XP, crédits), hors rejeux et hors objets d'un lieu raté.
- Ordre de `Route.PLACES` : les cinq quêtes y figurent après F.2. Le cumul et le niveau suivent cet ordre, pas la chronologie réelle d'ouverture (Q1 s'ouvre dès 1.1).
- Niveau : `Campaign._gain` appliqué lieu après lieu au total d'XP cumulé, en partant du niveau 1.
- Catalogue : seuls les postes payants. Les trois armes autres que le revolver (`Campaign.WEAPONS` : jumeaux 90, fusil à pompe 160, carabine 220 crédits) sont offertes par P, 1.1 et 1.3 : jamais payées, elles ne sont pas comptées. `deadeye` est retiré de la vente (`Campaign.RETIRED`) : ses rangs ne sont pas comptés.

## Combat

### Méthode

- Chaque case est une passe de `outils/partie.gd` avec les arguments de `_beatable()` de `tests/campagne.gd` : 20 parties (graines 0 à 19), `next`, `neuf`, `place`, `lieu=<id>` ; le score est la ligne `victoires X/20`.
- Commun aux quatre profils : revolver seul jusqu'à 1.3 ; à partir de l'arc 2, `toutes`, `expert` et `armes=revolver` plus les trois armes offertes par la campagne (`Campaign.GIFTS` : jumeaux à P, fusil à pompe à 1.1, carabine à 1.3) ; Q4 avec `sans-courant`, comme dans `campagne.gd` : le bot ne coupe pas le courant, et le prisonnier ne risque rien en pleine lumière.
- Quatre profils :

| profil | équipement | mode |
|---|---|---|
| nu-normal | aucun achat | normal |
| max-normal | maximum atteignable avant ce lieu | normal |
| nu-aguerri | aucun achat | `aguerri` |
| max-aguerri | maximum atteignable | `aguerri` |

- Les profils `nu` ne reçoivent ni `achats=`, ni `objets=`, ni `competences=` : Vesper garde l'équipement de départ, les armes offertes par la campagne à partir de l'arc 2 et les compétences par défaut.
- `maladroit` : le bot vise et esquive tard, n'esquive qu'une fois sur trois, ne recharge pas et ne lance pas de spécial. Les profils `max` jouent chaque case deux fois : avec `maladroit`, puis sans cette option (« habile »).
- Maximum atteignable avant le lieu : les ajouts de `Campaign.UPGRADES` vendus à ce moment (`RIVET` après 1.3, `SALOME` après 2.3, comme `Campaign.shelf`), les trophées des lieux précédents et les composants payants, un seul par emplacement (`Route.SLOTS`) par priorité (torse `plating`, jambes `boots`, bras `trigger` puis `sloane_arm`, œil `scope`), plus tous les objets sans emplacement ; `competences=3,3,0`. Le détail est dans le tableau ci-dessous.
- Une quête compte dès que son lieu d'origine est terminé, sans attendre le lieu principal suivant : Q1 apporte `heavy_rounds` dès 1.2, Q2 `long_barrel` dès 2.2, Q5 `medallion` dès F.2. Pour une quête elle-même, les lieux terminés s'arrêtent à son lieu d'origine (Q1 ne reçoit que P et 1.1).
- F.1 (`rewards`) impose de choisir entre `jonas_revolver` (pardonner) et `wild_heart` (partir seul) : pour F.2 et Q5, qui le suivent, le script joue les deux variantes et retient le meilleur score de la case.

### Équipement des profils max

| Lieu | Achats | Objets | Compétences |
|---|---|---|---|
| P | damage_1,fireRate_1,volley_1 | plating,boots | 3,3,0 |
| 1.1 | damage_1,fireRate_1,volley_1 | plating,boots | 3,3,0 |
| 1.2 | damage_1,fireRate_1,volley_1 | plating,boots,heavy_rounds | 3,3,0 |
| 1.3 | damage_1,fireRate_1,volley_1 | plating,boots,heavy_rounds | 3,3,0 |
| 2.1 | damage_1,fireRate_1,volley_1,clip_dual,spare_shotgun | plating,boots,heavy_rounds | 3,3,0 |
| 2.2 | damage_1,fireRate_1,volley_1,clip_dual,spare_shotgun | plating,boots,heavy_rounds,long_barrel | 3,3,0 |
| 2.3 | damage_1,fireRate_1,volley_1,clip_dual,spare_shotgun | plating,boots,heavy_rounds,long_barrel | 3,3,0 |
| 3.1 | damage_1,fireRate_1,volley_1,clip_dual,spare_shotgun,clip_revolver,clip_carbine | plating,boots,heavy_rounds,long_barrel | 3,3,0 |
| 3.2 | damage_1,fireRate_1,volley_1,clip_dual,spare_shotgun,clip_revolver,clip_carbine | plating,boots,heavy_rounds,long_barrel | 3,3,0 |
| 3.3 | damage_1,fireRate_1,volley_1,clip_dual,spare_shotgun,clip_revolver,clip_carbine | plating,boots,heavy_rounds,long_barrel | 3,3,0 |
| 4.1 | damage_1,fireRate_1,volley_1,clip_dual,spare_shotgun,clip_revolver,clip_carbine | plating,boots,scope,heavy_rounds,long_barrel | 3,3,0 |
| 4.2 | damage_1,fireRate_1,volley_1,clip_dual,spare_shotgun,clip_revolver,clip_carbine | plating,boots,trigger,scope,heavy_rounds,long_barrel | 3,3,0 |
| 4.3 | damage_1,fireRate_1,volley_1,clip_dual,spare_shotgun,clip_revolver,clip_carbine | plating,boots,trigger,scope,heavy_rounds,long_barrel | 3,3,0 |
| F.1 | damage_1,fireRate_1,volley_1,clip_dual,spare_shotgun,clip_revolver,clip_carbine | plating,boots,trigger,scope,heavy_rounds,long_barrel | 3,3,0 |
| F.2 | damage_1,fireRate_1,volley_1,clip_dual,spare_shotgun,clip_revolver,clip_carbine | plating,boots,trigger,scope,heavy_rounds,long_barrel,medallion + jonas_revolver ou wild_heart | 3,3,0 |
| Q1 | damage_1,fireRate_1,volley_1 | plating,boots | 3,3,0 |
| Q2 | damage_1,fireRate_1,volley_1,clip_dual,spare_shotgun | plating,boots,heavy_rounds | 3,3,0 |
| Q3 | damage_1,fireRate_1,volley_1,clip_dual,spare_shotgun,clip_revolver,clip_carbine | plating,boots,heavy_rounds,long_barrel | 3,3,0 |
| Q4 | damage_1,fireRate_1,volley_1,clip_dual,spare_shotgun,clip_revolver,clip_carbine | plating,boots,scope,heavy_rounds,long_barrel | 3,3,0 |
| Q5 | damage_1,fireRate_1,volley_1,clip_dual,spare_shotgun,clip_revolver,clip_carbine | plating,boots,trigger,scope,heavy_rounds,long_barrel + jonas_revolver ou wild_heart | 3,3,0 |

### Résultats

`COMBAT : 128 passes, 0 échecs.` Six passes par lieu, dix pour F.2 et Q5 (les deux choix de F.1 pour chaque profil `max` et chaque style) ; aucun échec technique, aucun `SCRIPT ERROR`. Chaque case donne les victoires sur 20 parties.

#### Normal

| Lieu | nu-normal (maladroit) | max-normal (maladroit) | max-normal (habile) |
|---|---:|---:|---:|
| P | 20/20 | 20/20 | 20/20 |
| 1.1 | 15/20 | 20/20 | 20/20 |
| 1.2 | 12/20 | 20/20 | 20/20 |
| 1.3 | 13/20 | 20/20 | 20/20 |
| 2.1 | 13/20 | 20/20 | 20/20 |
| 2.2 | 18/20 | 20/20 | 20/20 |
| 2.3 | 13/20 | 20/20 | 20/20 |
| 3.1 | 17/20 | 20/20 | 20/20 |
| 3.2 | 18/20 | 20/20 | 20/20 |
| 3.3 | 17/20 | 20/20 | 20/20 |
| 4.1 | 16/20 | 20/20 | 20/20 |
| 4.2 | 15/20 | 20/20 | 20/20 |
| 4.3 | 16/20 | 20/20 | 20/20 |
| F.1 | 13/20 | 20/20 | 20/20 |
| F.2 | 12/20 | 20/20 | 20/20 |
| Q1 | 12/20 | 20/20 | 20/20 |
| Q2 | 13/20 | 20/20 | 20/20 |
| Q3 | 13/20 | 20/20 | 19/20 |
| Q4 | 16/20 | 20/20 | 20/20 |
| Q5 | 17/20 | 18/20 | 20/20 |

#### Aguerri

| Lieu | nu-aguerri (maladroit) | max-aguerri (maladroit) | max-aguerri (habile) |
|---|---:|---:|---:|
| P | 20/20 | 20/20 | 20/20 |
| 1.1 | 7/20 | 20/20 | 20/20 |
| 1.2 | 7/20 | 20/20 | 20/20 |
| 1.3 | 4/20 | 20/20 | 20/20 |
| 2.1 | 6/20 | 16/20 | 20/20 |
| 2.2 | 8/20 | 13/20 | 17/20 |
| 2.3 | 6/20 | 19/20 | 20/20 |
| 3.1 | 7/20 | 16/20 | 18/20 |
| 3.2 | 13/20 | 20/20 | 20/20 |
| 3.3 | 5/20 | 11/20 | 16/20 |
| 4.1 | 12/20 | 16/20 | 16/20 |
| 4.2 | 10/20 | 15/20 | 17/20 |
| 4.3 | 9/20 | 6/20 | 17/20 |
| F.1 | 9/20 | 7/20 | 13/20 |
| F.2 | 3/20 | 4/20 | 9/20 |
| Q1 | 4/20 | 20/20 | 20/20 |
| Q2 | 5/20 | 12/20 | 18/20 |
| Q3 | 6/20 | 18/20 | 16/20 |
| Q4 | 7/20 | 5/20 | 15/20 |
| Q5 | 15/20 | 19/20 | 20/20 |

### Lecture et limites

- Normal : le mode ne sépare presque pas les profils. Sans aucun achat, le bot maladroit gagne 12 à 20 parties sur 20 partout (au pire 12/20 à 1.2, F.2 et Q1 ; 20/20 à P) : le seuil de `_beatable()` (12/20) est tenu partout, de justesse à ces trois lieux. Avec l'équipement max, il fait 20/20 partout, sauf Q5 maladroit (18/20) et Q3 habile (19/20).
- Aguerri : l'écart avec le mode normal domine tout le reste. Sans achat, Vesper garde 20/20 à P puis tombe à 7/20 (1.1), 7/20 (1.2), 4/20 (1.3) ; 5 à 13/20 sur les arcs 2 à 4 ; 3/20 à F.2 ; 4/20 à Q1 ; il remonte à 15/20 à Q5.
- Aguerri avec l'équipement max, maladroit : 20/20 à P et sur tout l'arc 1, puis 16/20 (2.1), 13 (2.2), 19 (2.3), 16 (3.1), 20 (3.2), 11 (3.3), 16 (4.1), 15 (4.2), 6 (4.3), 7 (F.1), 4 (F.2), 20 (Q1), 12 (Q2), 18 (Q3), 5 (Q4), 19 (Q5). En habile : 20/20 à P et sur tout l'arc 1, puis 20 (2.1), 17 (2.2), 20 (2.3), 18 (3.1), 20 (3.2), 16 (3.3), 16 (4.1), 17 (4.2), 17 (4.3), 13 (F.1), 9 (F.2), 20 (Q1), 18 (Q2), 16 (Q3), 15 (Q4), 20 (Q5).
- La difficulté n'est pas monotone en aguerri max : 4.3 (6/20 maladroit, 17/20 habile) et Q4 (5/20, 15/20) tombent sous 4.2 (15/20, 17/20) et Q3 (18/20, 16/20), avec un équipement égal ou supérieur (4.2, 4.3 et F.1 ont le même équipement ; Q4 ajoute `scope` à celui de Q3). Q1 (20/20 dans les deux styles) ne se distingue pas des lieux de l'arc 1, et Q5 (19/20, 20/20) est bien plus facile que F.1 et F.2. Ce sont donc les lieux eux-mêmes qui creusent ces trous, pas un palier d'équipement.
- F.1 : à F.2, `wild_heart` mène en normal maladroit (20/20 contre 18/20 pour `jonas_revolver`) ; en aguerri, `wild_heart` mène en maladroit (4/20 contre 2/20) mais `jonas_revolver` mène en habile (9/20 contre 6/20). À Q5, les deux variantes sont à égalité en normal (18/20 maladroit, 20/20 habile) et quasi en aguerri (19/20 contre 18/20 maladroit, 20/20 habile). Le « meilleur des deux » retenu par case mélange donc parfois les variantes (F.2 aguerri : `wild_heart` en maladroit, `jonas_revolver` en habile).
- 20 parties par case : un écart d'une ou deux victoires n'est pas significatif (la borne basse à 95 % d'une case à 20/20 est d'environ 83 %) ; les écarts de dix victoires et plus le sont.
- Les profils `max` mesurent une disponibilité, pas un budget : `achats=` et `objets=` sont appliqués directement par `partie.gd` (le joueur simulé part en plus avec 5000 crédits via `neuf`), sans vérifier que les crédits gagnés avant le lieu les paient.
- La règle « un seul composant par emplacement » et l'ordre de priorité de l'issue laissent de côté des objets gagnés ou achetés : `star` (1.3), `ceramic` (Q3) et le composant payant `heart` (100 crédits) au torse devant `plating`, `spurs` (2.3) aux jambes devant `boots`, `sloane_arm` (4.3) au bras dès que `trigger` (Q4) est disponible. Le maximum mesuré est celui que fixe l'issue, pas nécessairement le meilleur choix possible.
- Ce que le banc ne mesure pas : les gouttes et rejeux (voir `eco`), le niveau de Vesper en combat (les compétences sont fixées à `3,3,0`), ni la difficulté pour un joueur humain (le bot « habile » reste `partie.gd` sans `maladroit`). `aguerri` est le mode des réglages (`veteran`). Le rendu sur téléphone n'est pas vérifié ici.
