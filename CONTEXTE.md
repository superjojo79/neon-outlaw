# Neon Outlaw — reprise après la 0.15.0

Lire ce fichier en premier. Vérifier `git status -sb`, `git log -3 --oneline` et les exécutions Android avec `gh run list --branch main --limit 3`. Le dépôt local et la CI font foi.

## Projet

- Jeu Android portrait, solo hors ligne, sauvegarde locale, sans publicité. Identifiant `io.github.superjojo79.neonoutlaw`. TypeScript, Canvas 2D, Vite et Capacitor. Le HTML autonome sert à valider rapidement le jeu.
- Dépôt local `C:\Users\benoi\projects\neon-outlaw`, branche `main`. [Dépôt GitHub public](https://github.com/superjojo79/neon-outlaw), licence Apache 2.0. Utiliser `gh` pour le suivi, conserver l’historique Git et répondre en français.
- Style western néon illustré. Garder les personnages lisibles, les pieds sur la route en perspective et les tirs rectilignes depuis les canons, même en mouvement. Préserver le Duel, les réglages de mouvements réduits et les sauvegardes.

## État au passage de relais

- Version 0.15.0, `versionCode 13`, [issue nº 16](https://github.com/superjojo79/neon-outlaw/issues/16). La validation locale est détaillée dans [docs/statut.md](docs/statut.md). Vérifier que le SHA du run Android correspond au commit de la 0.15.0.
- `src/render/motion.ts` règle les appuis, la cadence et le retour à l’arrêt. `posture.ts` fait tourner la tête puis le buste. `facing.ts` prépare les orientations depuis les planches illustrées. `limbs.ts` et `canvas.ts` compensent les transformations pour maintenir les prises. La perte d’un canevas de tête active le repli vectoriel.
- `src/core/tactics.ts` expose approche, abri, sortie et tir. `coverPose.ts` pilote l’abaissement et le redressement. Les pas restent actifs en sortie latérale. L’équilibrage et le moteur des tirs restent ceux de la version précédente.
- Choix de la cible : réglage « Visée » (toucher ou joystick), conservé dans `neon-outlaw-aim`. `World.selectTarget` et `World.aimToward` pilotent `state.targetId`, `src/input/stick.ts` gère le joystick et les touchers brefs passent par `InputManager`. Sans cible choisie, le tir automatique reste celui de la 0.15.0.
- Les aperçus viennent de `node scripts/movement.mjs` et `node scripts/combat.mjs`. La vidéo montre les transitions de Vesper à 30 i/s et six sorties de couvert effectivement suivies d’un tir. Les planches sont dans `reports/`.
- Livrables 0.15.0 dans `C:\Users\benoi\Documents\Codex\2026-12-22\reprends-le-d-veloppement-de-neon\outputs`. Pour reconstruire, utiliser `npm.cmd run prototype`, `npm.cmd run android:debug`, puis `node scripts/gradle.mjs bundleRelease`. Sources des livrables dans `dist-preview/`, `android/app/build/outputs/` et `reports/`.

## Suite du travail

- Reprendre la prochaine évolution selon la demande et les issues. La fluidité, le confort tactile, les vibrations et le mixage sur téléphone physique restent à contrôler dans [l’issue nº 2](https://github.com/superjojo79/neon-outlaw/issues/2).
- Déployer les APK de test en mise à jour (`adb install -r`) afin de vérifier la sauvegarde existante. Distinguer l’émulateur `NeonOutlaw_API_36` du téléphone physique. L’AAB reste non signé.

## Économie de tokens

- Une conversation par version. Actualiser le mémo en remplaçant l’état périmé. Ne pas recharger les anciennes conversations.
- Lire uniquement les fonctions et diffs utiles. Conserver les logs localement et remonter les totaux ou les erreurs pertinentes. Examiner une planche réduite puis les détails suspects. Éviter les serveurs Vite concurrents.
- Déléguer les tâches indépendantes quand le gain est réel. Privilégier GPT-6 Luna pour les tâches simples et GPT-6.2 Sol à faible effort pour le code complexe si disponibles. Réserver un modèle capable à la revue indépendante du diff final, nouveaux fichiers inclus, en contexte vierge.
- Tester d’abord les modules touchés. Si les processus Vitest sont bloqués sous Windows, utiliser `node node_modules/vitest/vitest.mjs run --pool=threads` avec les fichiers ciblés. En fin de cycle, lancer `npm.cmd run test:all`, `npm.cmd audit --omit=dev`, les compilations Android et le test du HTML hors ligne. Vérifier ensuite la CI sur le SHA poussé.
