# État de la version 0.16.0

Le jeu Godot remplace l’ancien jeu TypeScript. Son contenu est celui du pilote 0.6.0 : six niveaux, récit, atelier, réglages, sauvegarde, musique en couches et terrain d’essai. Les validations des versions 0.5.0 à 0.15.0 restent lisibles dans l’historique, au commit `a26bd60`.

## Limites connues

- **Difficulté irrégulière.** Un joueur automatique gagne environ 90 % des parties aux niveaux 1, 2, 3 et 5, 57 % au niveau 4 et 33 % au niveau 6. Contre le Baron, une seule de ses trois façons de jouer gagne.
- **Décors provisoires.** Les niveaux 1, 3, 4, 5 et 6 gardent l’image de l’ancien jeu, et leurs barrières sont des caisses.
- **Marche du bandit.** Ses jambes sont un peu trop écartées.
- **Musique.** Seuls les morceaux Red Mesa viennent d’un original sans perte. Les autres ont été compressés deux fois.
- **Ancienne sauvegarde.** La progression de la 0.15.0 n’est pas reprise.
- **Publication.** Le projet produit un APK de debug. Le Play Store demande un AAB signé, qui passe par la construction Gradle de Godot, pas encore configurée.

## Contrôles

- **Téléphone, pilote 0.6.0 :** campagne essayée sur un Galaxy S25 Ultra, sans ralentissement ni défaut visuel gênant signalé.
- **Téléphone, pilote 0.2.x :** 60 et 120 images par seconde mesurées sur 20 s, aucune image en retard. La campagne n’a pas encore été mesurée.
- **Tests automatiques :** `godot/tests/tout.sh` compare les règles aux références de l’ancien moteur (167 696 vérifications) et contrôle tirs, couverts, campagne, sauvegarde, sons et pages. GitHub lance les tests sans affichage et construit l’APK à chaque pull request.
- **Permissions :** `VIBRATE` seulement, vérifié sur l’APK à chaque construction.

## Avant une diffusion

Mesurer fluidité et autonomie sur la campagne complète, régler la difficulté avec des joueurs, terminer les décors, puis préparer la clé de signature et le dossier de publication ([#3](https://github.com/superjojo79/neon-outlaw/issues/3)).
