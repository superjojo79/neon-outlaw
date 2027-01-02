# Neon Outlaw — reprise

Lire ce fichier en premier, puis [docs/statut.md](docs/statut.md). Vérifier `git status -sb`, `git log -3 --oneline` et `gh run list --limit 3`. Le dépôt et la CI font foi.

Version 0.54.0. Les quatre premiers arcs sont jouables. Pour la Citadelle, voir les [essais sur téléphone](godot/docs/A-ESSAYER-0.54.0.md). Les notes REPRISE et PASSAGE dans godot/docs sont des archives.

## Projet

- Jeu Android en portrait, solo, hors ligne, sans publicité. Identifiant `io.github.superjojo79.neonoutlaw`, code sous Apache 2.0, images, musique et histoire réservées (`LICENSE-CONTENUS.md`), dépôt public. N’ajouter aucun contenu d’un tiers sans noter sa licence dans ce fichier. Répondre en français.
- Depuis la 0.16.0, le jeu est la version Godot 4.8 du dossier `godot/`. L’ancien jeu TypeScript s’arrête au commit `a26bd60`. Dans les commentaires, `src/…` désigne ce commit.
- Style western néon peint. Vesper est un homme : en parler au masculin.
- Rester critique et factuel : mesurer, et signaler les défauts en premier.

## Règles du jeu à préserver

- Les balles vont droit à l’écran, depuis le canon. Elles ne touchent que ce qui est à leur profondeur, et ce qui est dessiné compte.
- Personnages et décor partagent la même échelle en mètres (`core/yard.gd`).
- Les règles d’origine (dégâts, cadences, vagues) sont comparées à des références figées, `godot/tests/reference.json` et `combat.json`.
- Garder les mouvements réduits, l’option de secousses et le format des sauvegardes.

## Godot natif d’abord

Règle fixée par l’utilisateur le 23 décembre 2026 : « Je préfère que nous consacrions notre temps à rendre Vesper exceptionnel plutôt qu’à développer notre propre logiciel d’animation à l’intérieur de Godot. »

- Examiner d’abord les fonctions natives de Godot.
- Privilégier scènes réutilisables, ressources éditables et outils d’animation quand le bénéfice est concret. L’utilisateur ne retouche pas lui-même dans l’éditeur : le confort d’édition n’est pas un critère.
- Justifier tout système maison par le gameplay, la direction artistique ou une mesure.

## Travailler

- Kits et niveaux : modifier `generateur/`, puis lancer `python generateur/livrer.py`. Ne pas retoucher les copies de `godot/kits` et `godot/niveaux`.
- Version : `config/version` dans `godot/project.godot`, `version/name` et `version/code` pour les deux préréglages de `godot/export_presets.cfg`.
- Tests : `bash godot/tests/tout.sh`, avec `ecran` pour ceux qui dessinent. Détails dans [godot/README.md](godot/README.md).
- Analyse, bloquante en CI : `gdlint godot` (réglages dans `gdlintrc`, version dans `godot/outils/analyse-requirements.txt`) et `bash godot/outils/avertissements.sh` après un `--import`.
- Téléphone : mise à jour par `adb install -r`, sans désinstaller, pour garder la sauvegarde. Distinguer l’émulateur du téléphone.

## Économie de tokens

- Lire seulement les fonctions et les diffs utiles. Garder les journaux sur le disque et ne remonter que les totaux et les erreurs.
- Tester d’abord ce qui est touché, puis tout en fin de cycle.
- Remplacer l’état périmé de ce mémo au lieu de l’allonger.
