# Architecture Android

Le moteur TypeScript est embarqué dans une WebView Capacitor. Le prototype HTML utilise le même moteur. Les graphismes sont dessinés par Canvas 2D et la musique est lue depuis un MP3 embarqué et les bruitages sont synthétisés par Web Audio. Les deux fonctionnent sans téléchargement.

- src/core gère le monde, les trajectoires, les collisions et les vagues. Le temps simulé avance par pas de 1/60 s.
- src/game orchestre les six niveaux, les améliorations et la reprise aux points de contrôle. Les données de campagne sont validées et versionnées.
- src/main.ts synchronise les phases, les gestes, les menus et le cycle de vie Android.
- src/render, src/input et src/audio isolent les périphériques et le rendu.
- android contient le projet Gradle, l’icône et le mode immersif. Les ressources web sont régénérées avec npm run android:sync.

Le [bilan](statut.md) décrit les contrôles réalisés. Les anciens journaux de construction du prototype sont conservés dans l’historique Git.
