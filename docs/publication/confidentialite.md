# Confidentialité, « Sécurité des données » et RGPD

## Constat dans le code (version 0.47.0, vérifié le 27/12/2026)

| Sujet | Constat |
| --- | --- |
| Réseau | Aucun appel réseau dans le code du jeu ; pas de permission `INTERNET` |
| Permissions | `VIBRATE` seule (contrôlée sur l'APK de debug de `main` par GitHub Actions ; préréglage inchangé sur cette branche) |
| Données écrites | Partie et réglages en JSON, dans le stockage privé de l'application (`user://`), avec une copie de secours |
| Lectures système | Mode audio (appel en cours, `audio/calls.gd`), échelle des animations (`core/calm.gd`) ; rien n'est conservé ni transmis |
| SDK tiers | Aucun : ni publicité, ni statistiques, ni rapport de plantage ajouté |
| Sauvegarde Android | `user_data_backup/allow` non réglé, donc désactivé (valeur par défaut de Godot) |

**À refaire sur l'AAB final**, et à chaque ajout d'un SDK, d'un lien ou d'un réseau.

## Formulaire « Sécurité des données »

Question « Votre application collecte-t-elle ou partage-t-elle des données utilisateur ? » : **Non**.

Pour Google, « collecter » veut dire sortir les données de l'appareil ; un traitement local n'est pas à déclarer. Le formulaire et la politique restent obligatoires, même sans aucune donnée. Une application limitée au test interne en est dispensée, pas un test fermé ([Google](https://support.google.com/googleplay/android-developer/answer/10787469)).

## RGPD

- **Le jeu.** La [recommandation mobile de la CNIL](https://www.cnil.fr/sites/cnil/files/2025-04/recommandation-applications-mobiles-modifiee.pdf) (§ 3.3) : quand le traitement est lancé par l'utilisateur, sous son contrôle, dans un environnement cloisonné sans accès d'un tiers, l'éditeur n'est ni responsable de traitement ni sous-traitant. Le jeu remplit ces critères. La sauvegarde est nécessaire au service demandé : pas de bandeau de consentement.
- **Ce qui relève en revanche de vous** : les e-mails de contact et la liste des testeurs. Base : intérêt légitime. Ne demander que l'adresse, prévenir les testeurs, ne pas les mettre en copie visible, effacer la liste après la mise en production.
- **Google** traite ses propres données (installations, plantages Android vitals) comme responsable distinct.

À faire valider : la qualification ci-dessus, et le besoin d'un registre si vous publiez au nom de votre activité.

Texte pour les testeurs : « Votre adresse sert uniquement à vous inscrire au test de Neon Outlaw. Elle est saisie dans la Google Play Console, n'est partagée avec personne d'autre et sera effacée de ma liste à la fin du test. Pour la retirer avant : [À REMPLIR : contact]. »

## Politique de confidentialité (texte à publier)

Règles Google : titre explicite, nom de l'application ou du développeur, contact, données traitées, conservation et suppression ; page publique, sans restriction géographique, pas un PDF ; lien ou texte aussi dans l'application ([Google](https://support.google.com/googleplay/android-developer/answer/10144311)). La page Crédits du jeu en donne la version courte.

---

### Politique de confidentialité de Neon Outlaw

Dernière mise à jour : [À REMPLIR : date]
Éditeur : [À REMPLIR : nom affiché sur Google Play] — Contact : [À REMPLIR : e-mail dédié]

**En bref.** Neon Outlaw fonctionne hors ligne. Son éditeur ne collecte, ne reçoit, ne vend et ne partage aucune donnée personnelle. Il n'y a ni compte, ni publicité, ni mesure d'audience, ni achat.

**Sur votre appareil.** La progression et les réglages sont enregistrés dans l'espace privé du jeu. Ils n'en sortent pas et ne sont pas inclus dans la sauvegarde Android. Ils sont conservés jusqu'à la désinstallation ou l'effacement des données de l'application, qui les supprime.

**Réglages du téléphone lus par le jeu.** La réduction des animations (pour l'affichage) et le mode audio (pour mettre la partie en pause pendant un appel). Ils ne sont ni conservés ni transmis. Le jeu n'accède ni au contenu ni au numéro des appels.

**Permission.** Vibreur uniquement, désactivé par défaut dans le jeu.

**Google Play.** Le téléchargement et les rapports techniques d'Android sont traités par Google selon [ses propres règles](https://policies.google.com/privacy).

**Si vous nous écrivez.** Votre adresse et votre message servent à vous répondre (intérêt légitime), et sont effacés au plus tard [À REMPLIR : 12 mois] après le dernier échange. Vous pouvez demander l'accès, la rectification, l'effacement ou vous opposer, à l'adresse ci-dessus, et saisir votre autorité de contrôle (en France, la [CNIL](https://www.cnil.fr/)).

**Enfants.** Le jeu s'adresse aux personnes de 13 ans et plus et ne collecte aucune donnée sur elles.

**Changements.** Toute évolution sera publiée sur cette page avant d'être appliquée.
