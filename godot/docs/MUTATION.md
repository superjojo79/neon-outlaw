# Tests de mutation : essai manuel (#61)

**Décision : garder gdmutant pour les vérifications ponctuelles, hors CI.** Sur 511 mutations de règles, les commandes initiales en détectent 281 et les tests ciblés finaux 494. Le gain principal vient des ricochets et des emprises. La géométrie seule coûte environ 40 s, contre près de 30 min avec les simulations de couverts.

## Mesures

Godot 4.8 stable, Windows, Python 3.14, [gdmutant 0.1.13](https://pypi.org/project/gdmutant/0.1.13/). Départ : `b3fe516`. Les trois fichiers de règles sont identiques sur `85fd336`. Durées murales par commande, arrondies, avec plusieurs essais en parallèle. Les colonnes indiquent les mutants tués / survivants.

| Règles | Avant | Durée | Après | Durée |
|---|---:|---:|---:|---:|
| Perspective | 188 / 3 | 402 s | 191 / 0 | 303 s |
| Emprises | 64 / 71 | 1 770 s | 126 / 9 | 40 s |
| Ricochets | 29 / 156 | 116 s | 177 / 8 | 104 s |

Pour les emprises, « avant » lance les trajectoires et placements existants sans les parties longues ; « après » ne lance que les 43 nouvelles vérifications de géométrie. Les neuf survivants de ce dernier passage survivaient aussi au premier : aucun mutant auparavant détecté ne manque dans ce résultat. Le lancement ordinaire de `couverts.gd` garde les anciens tests **et** les nouveaux.

Les six mesures du tableau ne comportent ni erreur de l’outil, ni mutant invalide, ni dépassement de délai. Un essai intermédiaire des ricochets a eu huit dépassements, comptés comme tués par l’outil : ce n’est pas la mesure retenue. Le lanceur par commande reconnaît un échec de processus ou une erreur de script, pas nécessairement une assertion. Le score ne mesure ni la couverture des lignes ni la qualité générale du jeu.

## Reproduction

Depuis la racine d’une copie de travail jetable, dans un environnement Python isolé, avec l’exécutable console de Godot dans le PATH. Les workers de `--jobs` utilisent leurs propres copies. Pour l’état initial, utiliser les trois premières commandes de mutation sur `b3fe516` ; pour l’état final, les trois dernières avec les tests de cette PR. Ne pas versionner les rapports JSON.

```powershell
python -m pip install gdmutant==0.1.13
$g = 'Godot_v4.8-stable_win64_console.exe'
& $g --headless --path godot --import
function Mesure($nom, $test, $jobs, $delai, $rapport) {
    gdmutant run --project godot --runner command --command "$g --headless --path . -s tests/$test" --godot $g --jobs $jobs --timeout $delai --progress plain --json "$env:TEMP/$rapport.json" "godot/core/$nom.gd"
}
# Avant
Mesure perspective 'run.gd' 4 90 perspective-avant
Mesure footing 'couverts.gd -- 100 0' 3 90 footing-avant
Mesure ricochet 'arc3.gd' 3 90 ricochet-avant
# Après
Mesure perspective 'run.gd' 4 90 perspective-apres
Mesure footing 'couverts.gd -- geometrie' 3 15 footing-apres
Mesure ricochet 'arc3.gd' 3 15 ricochet-apres
```

## Tri des survivants

**Trous corrigés (213 détections supplémentaires).** Projection inverse au-dessus de la voie et plafond de taille des objets ; conversion en mètres, emprise des caisses, bords, glissement et sortie d’un coin ; zone tactile du verre, choix de la cible, abris, trajectoire et usure au rebond, dégâts des éclats. Les assertions utilisent des résultats attendus indépendants des constantes testées.

**Équivalents sur le domaine testé ou limites numériques.** Identifiants du JSON de chaque fichier, à opérateurs et version inchangés :

- **Emprises, 50 et 51** : trois ou cinq tours au lieu de quatre. Chaque contact annule un axe ; deux axes et un dernier passage suffisent. **58, 60, 61, 83** : sentinelles ou garde sans effet sur les segments valides. **130** : pour un point libre dans la zone, la recherche retrouve ce même point à distance nulle. Hors zone, cette équivalence n’est pas garantie.
- **Ricochets, 74** : changer l’identifiant par défaut de −1 à −2 ne désigne toujours aucun ennemi. **82 à 85** : modifier de 0,1 la prime de priorité ou son alternative ne change pas le classement sur ces terrains, bien plus courts que 100 m.
- **Frontières numériques à réexaminer en double précision** : emprises **52, 66** et ricochets **60, 143, 148**. Seule l’égalité exacte change, aux seuils de déplacement, de parallélisme, d’écart latéral ou de rayon. Les tests encadrent les limites ; aucune différence observable n’a été reproduite en précision standard. Ce n’est pas une preuve d’équivalence sur toutes les plateformes.
