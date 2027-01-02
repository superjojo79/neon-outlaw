# NEON OUTLAW

- Utiliser le dépôt principal `neon-outlaw`. Pour une tâche en parallèle, créer un worktree Git dans `.worktree/<tâche>` du dépôt principal.
- Pour comparer des variantes Godot, réutiliser `.worktree/essais-godot` avec `python scripts/essais_godot.py ouvrir`. Utiliser l’installation Godot existante et son modèle d’export.
- Écrire les sorties d’essai dans `godot/build/essais/` de ce worktree. À la fin, archiver le patch et les rendus de référence avec `python scripts/essais_godot.py archiver <nom> --rendu <fichier> --terminer`. Laisser les caches, les APK et les sorties intermédiaires hors des archives d’essai.
