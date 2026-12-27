# Publication sur Google Play : brouillons

Préparé le 27 décembre 2026 sur la version 0.47.0. **Rien n'est publié ni envoyé à Google. Ce n'est pas un avis juridique.**

| Document | Contenu |
| --- | --- |
| [confidentialite.md](confidentialite.md) | Politique de confidentialité, « Sécurité des données », RGPD |
| [ia.md](ia.md) | Inventaire IA, AI Act, règles Google Play |
| [classification-age.md](classification-age.md) | Réponses préparées pour l'IARC et public cible |
| [fiche-play.md](fiche-play.md) | Titre, descriptions, visuels |

Les champs `[À REMPLIR : …]` restent vides dans ce dépôt public : remplissez-les hors du dépôt, sauf pour la politique publiée.

## Ce qui bloque aujourd'hui

1. **Pas de compte développeur connu.** Tout le calendrier en dépend.
2. **Pas d'AAB.** Le préréglage produit un APK (`use_gradle_build=false`).
3. **Pas d'adresse publique** pour la politique de confidentialité, ni d'adresse de contact.
4. **Le contenu est court** : prologue, arc 1 et une quête. Le « Terrain d'essai » est encore au menu.
5. **L'identifiant `io.github.superjojo79.neonoutlaw` devient définitif au premier envoi.** Le changer après, c'est publier une autre application.

## Repris de NextGlyph

Choix lus dans son dépôt le 27/12 ([PLAY-CONSOLE](https://github.com/superjojo79/nextglyph/blob/main/docs/PLAY-CONSOLE.md), [PUBLISHING](https://github.com/superjojo79/nextglyph/blob/main/docs/PUBLISHING.md)) :

- Identifiant sur le même modèle (`io.github.superjojo79.…`) : celui de Neon Outlaw peut rester.
- Application gratuite, 13 ans et plus.
- Politique de confidentialité servie par la page GitHub du fichier : pas besoin de GitHub Pages.
- Signature avec **votre** clé, importée dans Play (PEPK) et non générée par Google, pour une même signature sur F-Droid, GitHub et Play. À préférer à l'étape 4 ci-dessous ; une clé distincte de celle de NextGlyph.
- AAB et APK signés par GitHub Actions sur étiquette, clé dans les secrets d'un environnement protégé.
- Non notés dans son dépôt : type de compte Play et e-mail de contact.

## F-Droid d'abord

- **Bloquant : la licence.** F-Droid exige un logiciel libre et des contenus qu'il a le droit de redistribuer, même sous licence non commerciale ([règles](https://f-droid.org/docs/Inclusion_Policy/)). « Tous droits réservés » est donc refusé. La licence la plus restrictive qui devrait convenir : CC BY-NC-ND 4.0 sur les contenus embarqués, signalée « [NonFreeAssets](https://f-droid.org/docs/Anti-Features/) ». **Elle est irrévocable.** À confirmer avec les relecteurs.
- Godot est géré : un [modèle de recette](https://gitlab.com/fdroid/fdroiddata/-/blob/master/templates/build-godot.yml) compile le moteur depuis les sources.
- **Choix du 27/12 : CC BY-NC-ND 4.0 pour les images, les sons, les personnages et l'histoire**, écrit dans `LICENSE-CONTENUS.md` (sur cette branche).
- **Point à surveiller** : les partitions (`scripts/music/`) et le code de dessin restent réservés. Ils sont dans le dépôt, pas dans l'APK, mais un relecteur F-Droid peut le relever.
- Préparé, **jamais construit** : préréglage d'export « F-Droid », fiche `fastlane/` (fr-FR, en-US, icône), [projet de recette](fdroid/io.github.superjojo79.neonoutlaw.yml).
- Restent : la clé, des captures, fusion sur `main`, étiquette, essai de la recette (compilation de Godot, longue), demande d'ajout sur GitLab.
- Ni compte Play, ni AAB, ni 12 testeurs. Les testeurs F-Droid ne comptent pas pour Play.
- La vérification des développeurs Android vise aussi les APK hors Play : dans le monde en 2027 (source : la fiche NextGlyph, non revérifiée).
- L'origine IA des images laisse un doute sur les droits qu'une licence peut accorder : le signaler dans la demande.

## Vos étapes (vous seul)

1. **Compte.** Existe-t-il ? Sinon choisir son type. 25 USD une fois, 18 ans au moins ([Google](https://support.google.com/googleplay/android-developer/answer/6112435)).

| | Personnel | Organisation |
| --- | --- | --- |
| Test fermé avant production | Oui si créé après le 13/11/2023 : 12 testeurs inscrits 14 jours de suite, puis demande d'accès (réponse en 7 jours en général) | Non visé par cette règle |
| Affiché au public | Nom légal, pays, e-mail ; adresse complète si vous monétisez | Nom, adresse, D-U-N-S, e-mail, téléphone |
| Prérequis | Vérification d'identité et d'un appareil Android | Numéro D-U-N-S |

   Sources : [test](https://support.google.com/googleplay/android-developer/answer/14151465), [informations affichées](https://support.google.com/googleplay/android-developer/answer/13628312).

2. **Statut « professionnel » (DSA).** À déclarer pour l'EEE ; les comptes existants ont jusqu'au 1er février 2027 ([Google](https://support.google.com/googleplay/android-developer/answer/17594752)). Un jeu de loisir gratuit, sans publicité ni achat, est « peu susceptible » de faire de vous un professionnel. Si vous publiez au nom de votre activité de conseil, c'est l'inverse, et une fausse déclaration est interdite. **À valider.**
3. **Testeurs** (compte personnel) : en recruter 15 à 20 pour en garder 12. Leurs adresses sont des données personnelles : voir [confidentialite.md](confidentialite.md).
4. **Clé d'envoi.** La créer, la garder hors du dépôt avec une copie de secours, accepter Play App Signing ([Google](https://support.google.com/googleplay/android-developer/answer/9842756)). Ne pas réutiliser la clé de debug.
5. **E-mail de contact dédié** (pas votre adresse personnelle).
6. **Droits.** Confirmer les conditions de chaque outil (voir [ia.md](ia.md)), et la cession écrite d'un harmoniciste si vous gardez ce projet.
7. **Nom.** Chercher « Neon Outlaw » sur Play et dans TMview. Une recherche web rapide n'a montré aucun jeu de ce nom exact ; ce n'est pas une recherche de marque.
8. Saisir les déclarations dans la Play Console, puis lancer le test.

## Étapes techniques (dans un fil, à votre demande)

- [ ] Préréglage « Play » : construction Gradle, format AAB, export *release*, signature lue hors dépôt ([Godot](https://docs.godotengine.org/en/stable/tutorials/export/android_gradle_build.html)).
- [ ] API cible 36, exigée depuis le 31 août 2026 ([Google](https://support.google.com/googleplay/android-developer/answer/11926878)). Godot 4.8 la vise par défaut ; le vérifier sur l'AAB.
- [ ] Pages mémoire de 16 Ko ([Android](https://developer.android.com/guide/practices/page-sizes)) : à vérifier sur l'AAB.
- [ ] Sur l'AAB : seule permission `VIBRATE`, `allowBackup=false`, non débogable.
- [ ] Retirer le « Terrain d'essai » de la version publique.
- [ ] Icône de lancement adaptative (aucune n'est réglée dans le préréglage).
- [ ] Publier la politique (GitHub Pages par exemple) et mettre son adresse dans la page Crédits.
- [ ] Essais : campagne complète, téléphone modeste, chauffe (#2, #39).

## Déclarations « Contenu de l'application »

| Déclaration | Réponse proposée |
| --- | --- |
| Politique de confidentialité | Adresse publique `[À REMPLIR]` |
| Publicités | Non |
| Accès à l'application | Tout est accessible sans identifiant |
| Public cible | 13 ans et plus, voir [classification-age.md](classification-age.md) |
| Sécurité des données | Aucune donnée collectée ni partagée |
| Actualités, santé, finance, application gouvernementale (si demandé) | Non |

Source : [Préparer l'application à l'examen](https://support.google.com/googleplay/android-developer/answer/9859455).
