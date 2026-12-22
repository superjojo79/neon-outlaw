# Validation de la version 0.15.0

268 tests Vitest et 24 scénarios Playwright passent, dont la campagne complète, le Duel, la pause, les mouvements réduits et le repli après perte du contexte Canvas de la tête. TypeScript, Oxlint et les règles de dépendances passent. Le prototype HTML autonome a permis de démarrer une partie, de se déplacer, de faire une pause et de reprendre depuis `file://` dans Chromium hors ligne.

La vidéo de 10 secondes à 30 i/s montre la marche, la course, les diagonales, le demi-tour et l’arrêt de Vesper. Le bandit, le robot et l’enforcer se mettent à couvert et en sortent par chacun des deux côtés avant de tirer. Les planches vérifient les poses et les raccords, dont le bord du chapeau, le cou et les prises. Le contrôle des quatre armes de Vesper et de tous les adversaires armés, dont les trois phases du Baron, mesure un écart maximal à la droite initiale de 5,2 × 10⁻¹³ pixel sur 666 positions.

L’APK debug a été installé en mise à jour sur l’émulateur `NeonOutlaw_API_36`. La sauvegarde du niveau 2 à 600 points a été comparée à l’identique et la reprise sur « La Ligne des néons » a permis un glissement tactile, une pause et un retour en jeu. L’AAB est non signé. Le manifeste de production ne demande ni Internet ni accès au stockage. La fluidité sur téléphone physique reste à mesurer ([#2](https://github.com/superjojo79/neon-outlaw/issues/2)).

La revue de sécurité indépendante en contexte vierge a relevé un défaut de repli lors de la perte d’un canevas secondaire. Le repli vectoriel a été étendu et le correctif revérifié. Aucun constat bloquant dans la revue finale. Aucun changement de dépendance et aucune vulnérabilité connue signalée par `npm audit --omit=dev`.

# Validation de la version 0.14.0

262 tests Vitest et 22 scénarios Playwright passent, dont la campagne complète et le rendu de secours en cas de refus de lecture des pixels. Le prototype autonome fonctionne hors ligne. L’APK installé en mise à jour sur l’émulateur API 36 conserve la sauvegarde à 600 points. Reprise, déplacement et tir vérifiés sur la voie ferrée.

Le contrôle visuel des départs de tir couvre les quatre armes et les trois phases du Baron. Les 666 positions calculées restent à moins de 0,000001 pixel de la droite initiale. Un second scénario suit Vesper, le bandit, le sniper et le Marshal pendant six secondes à 30 images par seconde. Les tests de mouvement vérifient le retard du tissu lors des demi-tours à 30, 60 et 120 Hz, les prises en mouvement et la pause. La mesure de fluidité sur téléphone physique reste ouverte (#2).

La revue indépendante a signalé un risque faible sur le délai d’encodage vidéo. Le script limite désormais FFmpeg à 90 secondes et conserve les diagnostics en cas d’échec. La main de soutien visible des armes longues de Vesper suit le garde-main. Le manifeste de production ne demande pas INTERNET. Aucun changement de dépendance et aucune vulnérabilité connue signalée par l’audit npm de production.

# Validation de la version 0.13.0

252 tests Vitest et 20 scénarios Playwright passent, dont la campagne complète et les contrôles de spatialisation. Le prototype HTML autonome a démarré hors ligne et permis de jouer puis de mettre en pause. L’APK debug installé en mise à jour sur émulateur API 36 a conservé la sauvegarde à 600 points. Reprise et déplacement vérifiés sur la voie ferrée.

La planche de contrôle couvre les quatre armes, les sept adversaires armés hors boss et les trois phases du Baron. Sur 666 positions calculées, l’écart maximal à la droite de départ est inférieur à 0,000001 pixel. La planche permet de contrôler visuellement les jonctions entre armes et personnages. La mesure numérique porte uniquement sur les trajectoires.

La revue indépendante du code n’a relevé aucun défaut de sécurité bloquant. La fermeture du serveur de contrôle est garantie même si celle de Chromium échoue. Le manifeste fusionné de production 0.13.0 ne demande pas INTERNET. Aucun changement de dépendance. L’audit npm des dépendances de production ne signale aucune vulnérabilité connue. Fluidité, vibrations et mixage restent à évaluer sur téléphone physique (#2).

# Validation de la version 0.12.0

228 tests Vitest et 18 scénarios Playwright passent. Le prototype fonctionne hors ligne. Les six planches WebP correspondent aux sources dans le HTML, l’APK debug et l’AAB non signé. La mise à jour sur émulateur API 36 a permis de reprendre sur la voie ferrée. Voir aussi la [planche de chute](illustration-0.12.md).

Sur les six chapitres, avec dix graines par chapitre et le tir du héros désactivé pour former des groupes, les fortes superpositions passent de 34,8 % en 0.11.0 à 6,5 %. Cette mesure de proximité des centres projetés ne mesure pas les pixels masqués ni la fluidité sur téléphone.

La revue indépendante a permis de corriger le compteur du Duel quand un chargeur marqué percute une barrière. Aucun ajout de permission Android ni de dépendance. npm audit ne signale aucune vulnérabilité. Le confort de jeu et les performances sur téléphone restent à contrôler (#2).

# Validation de la version 0.11.0

214 tests Vitest et 18 scénarios Playwright passent. Les contrôles couvrent les six perspectives, la visée du Duel et les ennemis hors champ. Le prototype autonome a été testé hors ligne. La mise à jour Android sur émulateur API 36 conserve la sauvegarde à 600 points et la reprise sur la voie ferrée.

La revue a identifié un risque de dégâts hors champ, corrigé et testé. La seconde revue statique indépendante n’a relevé aucun problème bloquant. La fluidité en charge, le mix des quatre armes et le confort des secousses restent à mesurer sur téléphone physique (issue #2).

# Validation de la version 0.10.0

204 tests Vitest et 18 scénarios Playwright passent. Le navigateur vérifie notamment le dessin des personnages, le repli en cas d’allocation impossible et la persistance du réglage de vibrations. Les cinq WebP et le viseur PNG du prototype autonome, de l’APK debug et de l’AAB non signé correspondent aux sources.

Une mise à jour sur émulateur API 36 a conservé la campagne à 600 points et permis de reprendre le deuxième niveau. La revue statique indépendante a signalé un risque de disparition des acteurs en cas d’échec de création du contexte de dessin. Le repli vectoriel est corrigé et testé. Le manifeste fusionné déclare VIBRATE et ne demande pas INTERNET. Il reste à mesurer la fluidité et à tester les vibrations sur appareil physique (issue #2).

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
