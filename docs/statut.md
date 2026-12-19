# Validation de la version 0.6.0

189 tests Vitest et 10 scénarios Playwright réussis. La campagne se termine avec Duel, le chargeur apparaît après la première vague et le tireur de précision verrouille sa visée. Les tests vérifient le marquage unique, les critiques multiples, la pause, la recharge et la lecture musicale. TypeScript, Oxlint et règles de dépendances passent.

Le HTML autonome a été ouvert hors ligne dans Chromium. La piste dure 71,11 secondes après fondu en boucle (ACE-Step 1.5, graine 518233, 108 BPM demandés). Le rendu musical et la transition restent à apprécier à l’écoute. Le MP3 et le code du jeu sont présents dans les deux archives Android recompilées. Relecture de sécurité du changement sans régression identifiée. Les essais sur appareil restent à effectuer.
# Validation de la version 0.5.0

## Contrôles locaux

- TypeScript, Oxlint et règles d’architecture sans erreur.
- 185 tests Vitest et 6 scénarios Playwright réussis. Les deux profils Playwright utilisent Chromium, dont un profil tactile Pixel 7.
- Couverture Vitest du moteur de 100 % des lignes et 96,53 % des branches. Pour la campagne, 99,39 % et 93,61 %. Le rendu Canvas est exercé dans Playwright et sur émulateur mais non instrumenté par Vitest. Le total Vitest incluant le rendu est de 60,21 % des lignes.
- Mutation ciblée sur collision.ts avec 18 mutations détectées, 3 erreurs de compilation et aucune mutation survivante. Le score global reste à établir.
- APK debug et AAB release non signé compilés. Installation, lancement, glissement tactile, reprise de l’atelier après réinstallation sans effacement, puis niveau 2 observés sur Android API 36 émulé.
- Prototype HTML autonome lancé hors ligne dans Chromium, du menu à la pause.

## Revue de sécurité

Relecture indépendante du code, du stockage, des dépendances, de la CI et des manifestes fusionnés. Aucun constat critique ou élevé. Les écritures refusées par le stockage déclenchent un avertissement et une reprise depuis la mémoire de session. Le contexte de test est absent des livrables. Le serveur de développement est limité au poste local. Les actions GitHub sont épinglées par révision et Gradle par somme SHA-256. Aucun accès réseau requis par le manifeste release, sauvegarde Android désactivée. L’audit npm local a signalé zéro vulnérabilité connue après mise à jour des dépendances indirectes. Ces constats portent sur cette version et ne constituent pas une certification.

## Avant diffusion

Mesurer fluidité, latence, autonomie et lisibilité sur téléphones physiques. Vérifier les interruptions, la reprise, le son et les découpes d’écran. Évaluer la difficulté avec des joueurs. Exécuter la campagne de mutation complète. Préparer la clé d’envoi et le dossier de publication séparément.
