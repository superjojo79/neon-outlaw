# Neon Outlaw

Jeu de tir pour Android en portrait. À Red Mesa, Vesper remonte la piste des batteries volées par le Syndicat Dust. Six niveaux, neuf types d’adversaires et un duel en trois phases contre le Baron Neon.

<p align="center">
  <img src="docs/menu.png" width="220" alt="Vesper devant Red Mesa au coucher du soleil">
  <img src="docs/jeu.png" width="220" alt="Combat sur la voie ferrée">
  <img src="docs/duel.png" width="220" alt="Deux cibles marquées pendant le Duel">
</p>

## Jouer

Fais glisser le doigt sur le terrain pour déplacer Vesper. Le tir est automatique. Utilise **Impulsion** pour détruire les projectiles proches et toucher les ennemis autour de toi. Sa recharge de base dure neuf secondes. Le bouton Retour met le combat en pause.

**Duel** ralentit l’action à 20 % pendant trois secondes. Touche les ennemis à l’écran pour les marquer. À la fin du ralenti, chaque cible marquée encore en vie reçoit un tir critique. Chaque élimination après la première dans le même Duel rapporte 50 points supplémentaires. La recharge de base dure quinze secondes dès l’activation. Sur ordinateur, appuie sur D et clique sur les cibles.

Dans **Arsenal**, achète une arme puis touche **Équiper** pour la sélectionner. Le revolver est disponible dès le départ. Essaie les pistolets jumeaux pour maintenir un feu nourri, le fusil à pompe pour sa gerbe à courte portée ou la carabine pour les tirs à distance. Tu peux changer d’arme avant une mission sans payer à nouveau.

L’onglet **Compétences** propose trois branches de trois rangs chacune.

- **As du tir** augmente les dégâts puis la cadence. Au dernier rang, chaque quatrième tir est renforcé.
- **Réflexes cyber** ajoute un bouclier et améliore Impulsion. Au dernier rang, le bouclier se régénère après trois secondes sans dégâts.
- **Œil mort** prolonge le Duel et renforce ses critiques. Dès le premier rang, une élimination peut provoquer un ricochet et réduit la recharge. Au deuxième, tu peux gagner jusqu’à 1,2 seconde de marquage supplémentaire. Au troisième, un contact peut marquer deux ennemis voisins.

Les caisses et les barricades interceptent les tirs des deux camps jusqu’à leur destruction. Méfie-toi des cavaliers mécaniques, des drones explosifs et du Marshal.

Surveille le faisceau du tireur de précision et les charges ennemies. Chaque niveau a son morceau, et l’atelier une valse country lente. Lorsque les tirs se rapprochent, que Vesper est en difficulté ou qu’un boss entre en scène, un coup de fouet et une cloche tombent sur le temps, puis percussions et cordes s’ajoutent au thème. Au palier suivant arrivent trompettes et chœur. Au premier niveau, *Red Mesa — La Poursuite* prend le relais par un fondu. Toutes les pistes sont disponibles hors ligne dans le jeu et dans le prototype HTML. Voir [docs/musique.md](docs/musique.md).

Entre les niveaux, dépense les crédits à l’atelier. L’expérience augmente le rang de Vesper indépendamment des achats. Le score mesure la performance. L’application mémorise localement les niveaux terminés, les achats et le passage au niveau suivant. Un combat interrompu reprend au début du niveau après fermeture du processus. La désinstallation efface les données.

## Perspective et sensations de tir

Chaque mission dispose de son propre point de fuite et de sa propre largeur de route. La simulation reste en coordonnées 400 × 700. Le rendu projette les personnages, les obstacles, les projectiles et les impacts sur la route. Le déplacement tactile utilise la projection inverse et le Duel choisit les cibles selon leur distance au doigt à l’écran.

Chaque arme a son propre recul, ses effets de tir et sa signature sonore. L’option **Secousses** se règle dans le menu et en pause. Le réglage système de réduction des animations a priorité sur cette option.

## Illustration et animation

La version 0.12.0 utilise six planches originales générées avec OpenAI ImageGen puis encodées en WebP. Le portrait de Vesper, les six vignettes de chapitre et les six paysages sont embarqués dans le jeu. Les planches se trouvent dans `src/render`. Les chapitres se lisent sur deux colonnes et trois lignes, les paysages sur trois colonnes et deux lignes.

Les deux planches transparentes de personnages contiennent chacune 16 cases. Dans `outlaw.webp`, chaque ligne correspond à une arme et comporte quatre poses de Vesper. Dans `syndicate.webp`, les deux premières lignes présentent les adversaires ordinaires, la troisième des poses d’attaque et la dernière le Marshal et les trois phases du Baron. Le moteur prépare les contours une fois au chargement et utilise un dessin vectoriel de secours si la planche est indisponible. Le viseur du Duel est dessiné dans `sight.svg` et exporté avec Inkscape en PNG.

Les vibrations du Duel et des dégâts sont désactivées par défaut. Sur un appareil compatible, active **Vibrations** depuis le menu principal ou la pause. La préférence est enregistrée localement. Android déclare la permission `VIBRATE`.

Le moteur anime les personnages, les armes et les effets en temps réel. Le réglage système de réduction des animations désactive le mouvement des paysages. Lors des affrontements avec le Marshal et le Baron, une jauge indique les points de vie restants. Le Baron passe du blindage à la surcharge puis à la furie.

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

Pour inspecter les animations, exécuter `node scripts/combat.mjs` après installation du navigateur Playwright. La planche `reports/combat.png` montre les quatre armes de Vesper, les sept ennemis armés ordinaires et les trois phases du Baron, avec un cadrage fixe par ligne. Le script mesure la trajectoire à chaque pas de 1/60 s. Il isole les tirs sans collisions ni secousses pour faciliter la comparaison.

La commande `node scripts/movement.mjs` produit une planche de contrôle dans `reports/movement.png` et un clip de six secondes dans `reports/movement.mp4`. Elle utilise Chromium et FFmpeg installé localement. Chaque cadrage suit un personnage pendant un départ, un demi-tour, un arrêt et un tir. La capture utilise un scénario contrôlé à 30 images par seconde. Elle ne mesure pas les performances sur Android.

Voir le [bilan de validation](docs/statut.md) et le [suivi Android](https://github.com/superjojo79/neon-outlaw/issues/1).

## Licence

[Apache License 2.0](LICENSE)
