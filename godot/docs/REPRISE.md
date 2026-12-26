# Note de reprise

- Version 0.38.0 (code 42), branche locale `visee`. Téléphone : 0.37.0 (26/12). Poussé jusqu’à la 0.38.0 sur `claude/project-thread-br4048` ; accord du 26/12 pour les versions stables suivantes (ni main, ni PR, ni téléphone).
- Fait : carabine et fusil à pompe à deux mains, tout le corps tourné ; pompe et levier entre deux coups.
- Fait : marshal tourné (`art/marshal_tourne.py`, `personnages/squared.gd`), difficulté du niveau 4 inchangée. Enforcer et robot : bras plié au coude (0.36.0), corps toujours de face. Main droite et rechargement de Vesper retouchés (0.37.0, deux essais chacun, ne pas insister). Armes : réglage `roles` (0.38.0), à essayer sur téléphone. Campagne et boutique : autre chantier (`claude/project-thread-9tzkfb`), ne pas toucher `core/campaign.gd`, `view/screens.gd`, `main.gd`. Prologue : attendre images et texte.
- Reste : main droite peu lisible au fusil à pompe côté gauche ; tête et chapeau qui se décalent sans tourner ; écharpe toujours à gauche.
- En attente d'avis : chute de Vesper, tir sur ennemi masqué. Encore en ancien dessin animé : Baron, chargeur, cavalier.
- Émulateur : lancer avec `-gpu host`, sinon personnages et sol manquent.
- Contrôles : `tests/tout.sh` ; pour les armes, `tests/carabine.gd`, `tests/visee.gd`, `tests/vesper.gd`.
