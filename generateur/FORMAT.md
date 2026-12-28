# Format de niveau, version 1

Repère en mètres : `x` depuis l'axe de la voie (négatif à gauche), `z` depuis la caméra. La zone jouable fait 5,74 m de large.
Contrôle et aperçu : `python assembler.py gare-triage.json apercu.png [dossier des planches de personnages]`.

| Champ | Contenu |
| --- | --- |
| `format` | 1 |
| `id`, `titre`, `acte`, `description`, `musique` | Identité ; `musique` reprend les noms existants (`rails`, `canyon`…) |
| `graine` | Entier, pour un tirage identique à chaque partie |
| `kit`, `ambiance` | Dossier `kit-<nom>` et une ambiance déclarée dans son `kit.json` |
| `zone` | `avant` : bord proche (10,5) ; `apparition` : entrée des ennemis (37,8) |
| `sol` | `matiere`, et `voies` : liste des `x` des voies ; `eteintes` (facultatif) : rails sans reflet |
| `decor` | `piece`, `x`, `z`. Pour un volume, `z` vaut `[début, fin]`, multiple de la longueur du module. `x` est la face côté voie si l'ancre est `face`, sinon le centre |
| `couverts` | Comme `decor`, plus `contact` : `caisse` ou `barriere` |
| `ennemis` | `pv`, `degats`, `vitesse` (m/s), `dernier` : `null`, `marshal` ou `boss`. Facultatif : `max_presents`, nombre d'ennemis présents en même temps |
| `vagues` | Compositions fixes : `composition`, `formation`, `cadence` (ennemis par seconde) |
| `tirage` | Au lieu de `vagues` : `types` (un type répété sort plus souvent), `ouverture` (première vague), `total`, `taille_vague`, `formation`, `cadence` |

Deux couverts séparés de moins de 0,6 m doivent avoir le même `z`, sinon un ennemi peut rester coincé dans le recoin. Le contrôle le refuse.

Formations : `libre` (position tirée au hasard, comme au niveau 1), `line`, `flanks`, `wedge`. Il faut `vagues` ou `tirage`, jamais les deux.

Prévu mais absent : phases à couvert, boutique. Un nouveau champ de ce type passera par un nouveau numéro de format.

## Kit

Champs facultatifs d'une pièce : `base` (hauteur du bas, pour une enseigne suspendue), `hauteur_bout`, `toit`, `plancher`, `dessus`, `lampes`, `lueur`. Une ambiance avec `cible: tout` teinte toutes les couleurs sombres ; sinon, seulement les tons froids. À profondeur égale, dessiner d'abord la pièce la plus éloignée de l'axe.

`kit.json` donne la caméra, les ambiances, les sols et les pièces. Une pièce est un `volume` (côté répété en perspective, bout, dessus, plancher) ou un objet `dresse` (image de face). `kit-gare/dessiner.py` produit les SVG, `rendre.js` les PNG. Les SVG se modifient dans Inkscape ; relancer `dessiner.py` écrase ces retouches.

`etats` d'une pièce destructible : `abime` remplace l'image (côté, bout et dessus pour un volume) sous la moitié de la résistance ; `debris` est un objet dressé, posé au même endroit après la destruction, sans contact.

`reflet` de la voie (facultatif) : second calque posé exactement comme la voie, avec sa propre `longueur`, jamais teinté par l'ambiance. Il porte la bande lumineuse iridescente. `glisse` (m/s) : vitesse conseillée pour le faire défiler dans le sens de la marche ; l'image est uniforme dans ce sens, donc seules les teintes bougent.

Gare : la `motrice` se place sur l'axe, suivie d'une `rame` qui commence 0,5 m derrière elle. Un `wagon` au bord demande une voie sous lui, à 1,45 m de sa face (face à 7, voie à 8,45).
