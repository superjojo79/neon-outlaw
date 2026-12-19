# Neon Outlaw

Jeu de tir pour Android en portrait. À Red Mesa, Vesper remonte la piste des batteries volées par le Syndicat Dust. Six niveaux, six types d’adversaires et un duel en trois phases contre le Baron Neon.

<p align="center">
  <img src="docs/menu.png" width="220" alt="Vesper devant Red Mesa au coucher du soleil">
  <img src="docs/jeu.png" width="220" alt="Deuxième niveau, attaque des drones">
</p>

## Jouer

Fais glisser le doigt sur le terrain pour déplacer Vesper. Le tir est automatique. Utilise **Impulsion** pour détruire les projectiles proches et toucher les ennemis autour de toi. Sa recharge dure neuf secondes. Le bouton Retour met le combat en pause.

**Duel** ralentit l’action à 20 % pendant trois secondes. Touche les ennemis un par un. Au retour à la vitesse normale, chaque adversaire marqué encore en vie sur le terrain reçoit un tir critique. Une seule marque par ennemi. Le pouvoir redevient disponible quinze secondes après son activation. Sur ordinateur, appuie sur D et clique sur les cibles.

Surveille le faisceau du tireur de précision et les charges ennemies. Les deux thèmes de Red Mesa alternent selon le niveau. Lorsque les tirs se rapprochent, que Vesper est en difficulté ou qu’un boss entre en scène, *Red Mesa — La Poursuite* prend le relais par un fondu progressif. Les trois pistes sont disponibles hors ligne dans le jeu et dans le prototype HTML.

Entre les niveaux, dépense les crédits à l’atelier. L’expérience augmente le rang de Vesper indépendamment des achats. Le score mesure la performance. L’application mémorise localement les niveaux terminés, les achats et le passage au niveau suivant. Un combat interrompu reprend au début du niveau après fermeture du processus. La désinstallation efface les données.

## Construire pour Android

Utiliser Node.js 24 et npm, un JDK 25 et le SDK Android 36. Le wrapper Gradle est fourni. Définir ANDROID_HOME si le SDK se trouve hors de son emplacement Windows standard.

~~~sh
npm ci
npm run android:debug
~~~

Installer le fichier android/app/build/outputs/apk/debug/app-debug.apk sur un appareil de test ou utiliser Android Studio avec npm run android:open. Le projet utilise Capacitor 8 et embarque ses ressources localement. Il ne demande pas la permission INTERNET.

La commande npm run android:bundle génère android/app/build/outputs/bundle/release/app-release.aab. Ce bundle est **non signé**. Garder la clé d’envoi hors du dépôt et signer avant distribution. Ne pas distribuer l’APK de débogage comme version de production.

## Valider le principe dans un navigateur

- npm run dev démarre Vite sur la boucle locale.
- npm run prototype génère dist-preview/neon-outlaw.html, autonome et jouable hors ligne par double-clic dans un navigateur récent.
- Les flèches et la barre d’espace permettent de jouer au clavier. La sauvegarde du navigateur est indépendante de celle d’Android.

## Qualité

~~~sh
npx playwright install chromium
npm run test:all
~~~

Ce contrôle exécute TypeScript, Oxlint, les règles de dépendances, Vitest avec couverture, les scénarios d’intégration, les propriétés fast-check et Playwright. Le test de parcours pilote Vesper à travers les six niveaux sans modifier la simulation. Les tests de mutation sont séparés (npm run test:mutation ou déclenchement manuel du workflow Android).

Voir le [bilan de validation](docs/statut.md) et le [suivi Android](https://github.com/superjojo79/neon-outlaw/issues/1).

## Licence

[Apache License 2.0](LICENSE)
