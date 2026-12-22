# Neon Outlaw — reprise de la 0.15.0

Lire ce fichier en premier. Vérifier ensuite `git status -sb`, `git log -3 --oneline` et `gh issue view 16 --json title,state,body`. Ce mémo décrit un point de reprise. Le dépôt et les résultats actuels font foi.

## Projet

- Jeu Android portrait, solo hors ligne, sauvegarde locale, sans publicité. Identifiant `io.github.superjojo79.neonoutlaw`. TypeScript, Canvas 2D, Vite et Capacitor. Le HTML autonome sert à tester le gameplay.
- Dépôt public [superjojo79/neon-outlaw](https://github.com/superjojo79/neon-outlaw), Apache 2.0. Utiliser la CLI `gh` pour le suivi, conserver l’historique Git. Répondre en français.
- Style western néon illustré. Garder les personnages lisibles, les pieds sur la route en perspective et les tirs rectilignes depuis les canons, même en mouvement. Préserver le Duel, les réglages de mouvements réduits et les sauvegardes.

## État au passage de relais

Dernière version jouable validée sur `main` au commit `7c6362c` (0.14.0). [Issue nº 16](https://github.com/superjojo79/neon-outlaw/issues/16) pour la 0.15.0, versionCode 13.

**Le travail 0.15.0 est local, non commité.** Reprendre dans `C:\Users\benoi\projects\neon-outlaw` sur ce poste. Un clone de GitHub seul ne contient pas ce travail. Préserver les modifications et les deux nouveaux fichiers non suivis `src/render/coverPose.ts` et `src/render/facing.ts`. Ne pas réinitialiser le dépôt.

- `src/render/motion.ts` gère les appuis, la cadence, le freinage et les genoux fléchis. `posture.ts` fait tourner la tête avant le buste. `limbs.ts` adapte les épaules et les bras. `canvas.ts` assemble les couches et compense les transformations pour maintenir les prises.
- `src/core/tactics.ts` expose approche, abri, sortie et tir. `coverPose.ts` pilote l’accroupissement. Les pas restent actifs en sortie latérale. Conserver l’équilibrage existant.
- L’agent chargé de `facing.ts` a été interrompu par épuisement des crédits. Le fichier expose déjà `prepareFacing`, `drawFacing` et `headLandmarks`. Inspecter le résultat et ajouter les tests manquants. Vérifier les jonctions chapeau, cou, épaules et les poses de tir.
- Au dernier contrôle, TypeScript et les 17 tests ciblés de mouvement, posture et tactique passent. L’ancien échec du seuil de course ne se reproduit plus. Suite complète, contrôle visuel, Android et revue de sécurité restent à faire pour cette version.

## Suite du travail

1. Vérifier les mouvements gauche, droite et diagonales, les demi-tours, marche/course/arrêt, puis les couverts des bandits, robots et enforcers des deux côtés. Vérifier aussi la destruction d’un abri, la pause, le Duel et les mouvements réduits. Corriger les défauts observés. Blender et Krita sont disponibles si utiles.
2. Adapter `scripts/movement.mjs` encore en 0.14.0. Montrer les transitions à vitesse représentative et une vraie séquence de couvert. Réutiliser `node scripts/combat.mjs` pour les canons et trajectoires. Inspecter les planches dans `reports/`. Les mesures seules ne valident pas les raccords.
3. Lancer `npm.cmd run test:all`, `npm.cmd audit --omit=dev`, `npm.cmd run prototype`, `npm.cmd run android:debug` puis `node scripts/gradle.mjs bundleRelease`. Tester le HTML hors ligne et la mise à jour APK sur l’émulateur `NeonOutlaw_API_36` sans effacer la sauvegarde. Distinguer émulateur et téléphone physique. Suivi matériel dans #2.
4. Faire une revue de sécurité indépendante en contexte vierge sur le diff final, nouveaux fichiers inclus. Corriger et revérifier. Actualiser `docs/statut.md` et ce mémo. Synchroniser avec GitHub, vérifier la CI, clôturer #16 si validée. Pas de publication Play Store.
5. Livrer HTML, APK debug, AAB non signé et aperçus versionnés dans `C:\Users\benoi\Documents\Codex\2026-12-18\je-veux-que-tu-cr-es\outputs`. Sources respectives dans `dist-preview/`, `android/app/build/outputs/` et `reports/`.

## Économie de tokens

- Une conversation par version. Actualiser le mémo en remplaçant l’état périmé. Ne pas recharger l’historique des conversations.
- Lire uniquement les fonctions et diffs utiles. Conserver les logs localement et remonter les totaux ou les erreurs pertinentes. Examiner une planche réduite puis les détails suspects. Réutiliser les scripts locaux.
- Déléguer des tâches indépendantes, avec contexte vierge, périmètres distincts et compte rendu bref. Privilégier GPT-6 Luna pour les tâches simples et GPT-6.2 Sol à effort faible pour le code si disponibles. Réserver un modèle capable à la revue finale. Ne pas relancer les chantiers déjà terminés.
- Tester d’abord les modules touchés. Si les processus Vitest sont bloqués sous Windows, utiliser `node node_modules/vitest/vitest.mjs run --pool=threads tests/unit/motion.test.ts tests/unit/posture.test.ts tests/unit/tactics.test.ts`. Garder la validation complète de fin de cycle. Éviter les serveurs Vite concurrents.
