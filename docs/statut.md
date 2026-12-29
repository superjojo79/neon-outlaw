# État de la campagne : 0.54.0

Godot 4.8, Android en portrait. La limite de livraison est `Route.shipped = 4` dans [route.gd](../godot/core/route.gd). Les 17 lieux jouables sont le camp P, les missions 1.1 à 4.3 (trois par arc) et Q1 à Q4. Voir [la reprise](../godot/docs/REPRISE.md) et [les essais encore nécessaires sur téléphone](../godot/docs/A-ESSAYER-0.54.0.md).

## Vérifier la branche depuis la racine

```sh
godot --headless --path godot --import
godot --headless --path godot -s tests/campagne.gd
bash godot/tests/tout.sh ecran
```

La deuxième commande affiche les victoires sans achat et les temps calmes par lieu. Pour ne vérifier que le canyon ou la Citadelle, ajouter respectivement `-- jouable 3 3` ou `-- jouable 4 4`. Les lignes `JOUABLE` doivent inclure 3.1, 3.2, 3.3, Q3 puis 4.1, 4.2, 4.3, Q4. La suite découpe la campagne en un contrôle des règles (`-- coeur`) et quatre simulations, chacune limitée à 600 s. Journaux : `godot/build/tests/campagne-*.log`.

Le bot maladroit doit gagner au moins 12 des 20 parties par lieu (graines 5000 à 5019), sans achat, au revolver puis avec les armes offertes dès l’arc 2. Dans Q4, il laisse le courant allumé pour protéger le prisonnier. Un second passage élimine aussitôt les ennemis, en coupant le courant devant la vitre de Sloane, pour mesurer le délai minimal entre vagues. Ce passage accéléré ne mesure pas la durée réelle d’une partie.

**Limite historique (#58).** Au commit `b3fe516`, le test de livraison simulait deux arcs et laissait cette limite active dans `_beatable()`. Les 751 vérifications ne couvraient donc pas les victoires sans achat ni les temps calmes des arcs 3 et 4. Les tests de mécanique (`arc3`, `courant`, `sloane`) et les victoires forcées de `pages` ne remplacent pas ces simulations. Le scénario de livraison reste limité à deux arcs ; la simulation doit reprendre la valeur réelle.

## Ce que valide la CI

Le [workflow Android](../.github/workflows/android.yml) s’exécute sur les pull requests, les poussées vers `main` et `claude/**`, ou manuellement. Il vérifie gdlint, les copies du générateur, l’import et une sélection d’avertissements GDScript. Il lance [la suite](../godot/tests/tout.sh) sous Xvfb, puis exporte l’APK de débogage ARM64 et contrôle signature et permissions. Un APK exporté n’est pas un essai tactile sur appareil.

### Rejouer les pistolets jumeaux (#55)

```sh
godot --headless --path godot -s tests/contact.gd -- 100 6
godot --headless --path godot -s tests/rejeu_contact.gd
godot --headless --path godot -s tests/rejeu_contact.gd -- vane 100 22
godot --headless --path godot -s tests/rejeu_contact.gd -- charger 100 24
```

Le test large compare le centre de la balle à une planche fixe. « Plein corps » signale un cas à examiner, pas nécessairement un impact manqué. Le rejeu indique les deux canons, le départ réel, la position de la balle, sa ligne au sol moins celle des pieds (positive devant), le pixel de référence, la pièce visible de la pose animée et la décision du moteur. Il observe les sprites à chaque pas, pas les effets du shader ni les images intermédiaires de l’écran.

Sans argument, le rejeu bloque la CI si, avec la graine 100, le tir 32 sur le Baron ne s’éteint plus devant lui à la limite de portée ou si le tir 40 ne le touche plus. Les tirs 22 sur Vane et 24 sur le taureau expirent également ; sur Vane, la planche fixe couvre notamment des pixels vides de la pose aux pas 174 à 176.

## Archive : 0.17.0

Tout ce qui suit, y compris les taux de victoire et les limites de publication, décrit uniquement la 0.17.0.

Le jeu Godot remplace l’ancien jeu TypeScript. Son contenu est celui du pilote 0.6.0 : six niveaux, récit, atelier, réglages, sauvegarde, musique en couches et terrain d’essai. Depuis la 0.17.0, les niveaux 1 et 2 se jouent dans des décors assemblés : le saloon cyberpunk au crépuscule, puis la gare aux rails iridescents. Leurs règles n’ont pas changé. « Couvre-feu », le saloon de nuit, est au Terrain d’essai. Les validations des versions 0.5.0 à 0.15.0 restent lisibles dans l’historique, au commit `a26bd60`.

### Limites connues en 0.17.0

- **Difficulté irrégulière.** Un joueur automatique gagne 87 % à 97 % des parties aux niveaux 1, 2, 3 et 5, 54 % au niveau 4 et 33 % au niveau 6. Contre le Baron, une seule de ses trois façons de jouer gagne.
- **Vesper sur la terre rouge.** Au niveau 1, la teinte moyenne de Vesper est proche de celle du sol (écart de 20 sur 255, contre 45 dans la gare). Ses contours clairs le détachent.
- **Décors provisoires.** Les niveaux 3, 4, 5 et 6 gardent l’image de l’ancien jeu, et leurs barrières sont des caisses.
- **Balles sur les rails.** Quand un reflet clair passe dessous, le contraste du cœur d’une balle descend à 3:1, contre 7,5:1 sans reflet. Un liseré sombre a été essayé : large, il efface la traînée turquoise ; réduit, il n’apporte rien.
- **Marche du bandit.** Ses jambes sont un peu trop écartées.
- **Musique.** Seuls les morceaux Red Mesa viennent d’un original sans perte. Les autres ont été compressés deux fois.
- **Ancienne sauvegarde.** La progression de la 0.15.0 n’est pas reprise.
- **Publication.** Le projet produit un APK de debug. Le Play Store demande un AAB signé, qui passe par la construction Gradle de Godot, pas encore configurée.

### Contrôles de la 0.17.0

- **Téléphone, pilote 0.6.0 :** campagne essayée sur un Galaxy S25 Ultra, sans ralentissement ni défaut visuel gênant signalé.
- **Téléphone, pilote 0.2.x :** 60 et 120 images par seconde mesurées sur 20 s, aucune image en retard. La campagne n’a pas encore été mesurée.
- **Tests automatiques :** `godot/tests/tout.sh` compare les règles aux références de l’ancien moteur (167 696 vérifications) et contrôle tirs, couverts, campagne, sauvegarde, sons et pages. GitHub lance les tests sans affichage et construit l’APK à chaque pull request.
- **Décors cyberpunk :** testés sur poste et émulateur. Pas encore mesurés sur téléphone.
- **Permissions :** `VIBRATE` seulement, vérifié sur l’APK à chaque construction.

### Avant une diffusion (0.17.0)

Mesurer fluidité et autonomie sur la campagne complète, régler la difficulté avec des joueurs, terminer les décors, puis préparer la clé de signature et le dossier de publication ([#3](https://github.com/superjojo79/neon-outlaw/issues/3)).
