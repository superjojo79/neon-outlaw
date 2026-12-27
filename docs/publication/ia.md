# Transparence sur l'IA

## Inventaire

| Contenu | Outil | Trace au dépôt |
| --- | --- | --- |
| Prologue (11 cases), 3 scènes de l'arc 1 | Google Gemini, agrandies et retouchées | `LICENSE-CONTENUS.md`, `godot/README.md` |
| Marchands, fond de carte, planches du bandit et de la gatling | Google Gemini, détourées et retouchées | `LICENSE-CONTENUS.md` |
| Images plus anciennes (poses, chutes, personnages de l'ancien jeu) | OpenAI ImageGen | `docs/illustration-0.12.md` |
| Décors vectoriels, ciels | Code et Blender (écrits avec l'aide d'une IA), sans générateur d'images | `generateur/` |
| Musique Red Mesa, harmonica du prologue | ACE-Step (reprise d'une mélodie écrite pour le jeu pour le prologue) | `docs/musique.md`, `scripts/music/` |
| Autres musiques | Composition par code (avec aide d'une IA), rendu FluidSynth et banques MIT | `scripts/music/` |
| Code, textes | Assistants d'IA (dont Claude), sous votre direction | historique git |

**Incomplet** : je n'ai pas tracé fichier par fichier l'origine des images anciennes. À faire avant publication : un registre par fichier (outil, date, compte, retouche).

## AI Act, article 50 : obligation ou non ?

| Paragraphe | Vise | Pour ce jeu |
| --- | --- | --- |
| 50.1 | Systèmes qui dialoguent avec des personnes | Sans objet : aucun dialogue avec une IA |
| 50.2 (marquage lisible par machine) | Les **fournisseurs** de systèmes génératifs | Pas vous : Google, OpenAI et les auteurs d'ACE-Step. Le jeu n'embarque aucun modèle |
| 50.3 | Reconnaissance d'émotions, biométrie | Sans objet |
| 50.4 (hypertrucages, textes d'intérêt public) | Les **déployeurs** | Des personnages de BD fictifs ne ressemblent pas à des personnes ou lieux existants au point de passer pour authentiques : pas un hypertrucage (art. 3, 60). Aucun texte d'intérêt public |

**Conclusion (analyse, à valider)** : je n'identifie aucune obligation de l'article 50 pour ce jeu. La mention est une **bonne pratique**. Même si une image était qualifiée d'hypertrucage, le régime des œuvres artistiques et de fiction ne demande qu'une mention qui ne gêne pas l'œuvre ; la page Crédits y répondrait.

Sources : [article 50](https://ai-act-service-desk.ec.europa.eu/en/ai-act/article-50), [lignes directrices de la Commission](https://eur-lex.europa.eu/legal-content/EN/TXT/PDF/?uri=OJ%3AC_202606005) (§ 10, 12, 19 et définition de l'hypertrucage). Article 50 applicable depuis le 2 août 2026. Le [règlement 2026/1744](https://eur-lex.europa.eu/eli/reg/2026/1744/oj/fra) (« omnibus ») aménage des délais pour le 50.2 ; je n'ai pas pu ouvrir son texte, et cela ne change rien à la conclusion.

À réexaminer si le jeu génère un jour du contenu à l'exécution, ou fait ressembler un personnage à une personne réelle.

## Google Play

- La [règle « contenus générés par IA »](https://support.google.com/googleplay/android-developer/answer/14094294) vise les applications qui **génèrent** du contenu. Des images préparées à l'avance n'en relèvent pas. Je n'ai trouvé aucune déclaration obligatoire pour elles.
- Les règles générales s'appliquent : contenu approprié, propriété intellectuelle, pas de tromperie.

## Conditions des outils

- **Google (obligation contractuelle)** : ne pas faire croire qu'un contenu d'IA a été créé par un humain ; Google n'en revendique pas la propriété ([conditions](https://policies.google.com/terms)). La mention du jeu sert aussi à cela. Vérifier les conditions propres à l'application Gemini et au compte utilisé.
- **OpenAI, ACE-Step (poids « base » et « turbo »)** : conditions et licences **non revérifiées** ici.
- Ne pas chercher à retirer le filigrane invisible des images Gemini.
- La protection par le droit d'auteur d'une sortie d'IA est incertaine : « tous droits réservés » ne vaut que là où des droits existent.

## Mention dans le jeu (ajoutée, page « Crédits »)

> Une partie des images a été générée avec Google Gemini et OpenAI ImageGen, puis retouchée et animée. Une partie de la musique a été produite avec l'aide d'ACE-Step. Le code a été écrit avec l'aide d'assistants d'IA. Les personnages et les événements sont fictifs.

## Licences de tiers (obligation)

La licence MIT de Godot et celles de ses composants doivent accompagner le jeu distribué ([Godot](https://docs.godotengine.org/en/stable/about/complying_with_licenses.html)). Le jeu ne les affichait pas : ajoutées (page « Licences de tiers », lue dans le moteur).
