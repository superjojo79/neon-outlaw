# Archive de la 0.47.0

Pour reprendre le projet actuel, lire [CONTEXTE.md](../../CONTEXTE.md).

- Version 0.47.0 (code 53), branche locale `visee`, prologue sonorisé (`829v6n`) et licence de main réunis. Téléphone : 0.47.0 (installée le 26/12, à essayer ; 0.46.0 essayée : roulade, menu, bandit et fluidité validés). Poussé sur `claude/project-thread-br4048` ; accord du 26/12 pour les versions stables suivantes (ni main, ni PR, ni téléphone).
- En cours : prototype tactique, `core/skirmish.gd` (réglages et règles), `niveaux/essai-tactique.json`, `tests/tactique.gd`. Seulement si `world.tactic` ; `main.gd` touché pour cela. Attaque spéciale, `core/finisher.gd` : les quatre armes faites ; les abris arrêtent le Verdict (`World.screen`). Coffre d'acier indestructible (contact `acier`). Premier essai (0.42.2) : « addictif », esquive, lunette, choix d'arme et charge au fusil à pompe corrigés en 0.43.0 ; snipers postés et vague bloquée en 0.44.0 ; éventail des armes en 0.45.0 ; bandit de dos et de profil en 0.46.0, validé ; un problème par ennemi, résultat de la lunette et panneau d'essai en 0.47.0, à essayer. Gatling : prototype désactivé. La suite se fait dans d'autres conversations : lire `docs/PASSAGE.md`.
- Fait : carabine et fusil à pompe à deux mains, tout le corps tourné ; pompe et levier entre deux coups.
- Fait : marshal tourné (`art/marshal_tourne.py`, `personnages/squared.gd`), difficulté du niveau 4 inchangée. Enforcer et robot : bras plié au coude (0.36.0), corps toujours de face. Main droite et rechargement de Vesper retouchés (0.37.0, deux essais chacun, ne pas insister). Armes : réglage `roles` (0.38.0), à essayer sur téléphone. Campagne et boutique : autre chantier (`claude/project-thread-9tzkfb`), ne pas toucher `core/campaign.gd`, `view/screens.gd`, `main.gd`. Prologue : attendre images et texte.
- Reste : main droite peu lisible au fusil à pompe côté gauche ; tête et chapeau qui se décalent sans tourner ; écharpe toujours à gauche.
- En attente d'avis : chute de Vesper, tir sur ennemi masqué. Encore en ancien dessin animé : Baron, chargeur, cavalier.
- Émulateur : lancer avec `-gpu host`, sinon personnages et sol manquent.
- Contrôles : `tests/tout.sh` ; pour les armes, `tests/carabine.gd`, `tests/visee.gd`, `tests/vesper.gd`.
