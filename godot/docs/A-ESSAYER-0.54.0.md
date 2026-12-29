# À essayer sur la 0.54.0 (arc 4, La Citadelle)

Cette version contient aussi la 0.53.0 (scènes de l'arc 3, Veuve articulée).

1. Le noir : touche un transformateur au 4.1. Lit-on encore les ennemis sur le téléphone, au soleil ?
2. Les Recousus : comprend-on qu'il faut les toucher dans le noir ?
3. Sloane (4.3) : vitre, cercles rouges, capacité coupée. Trop petit à l'écran ? Trop dur, trop facile ?
4. Le prisonnier 7 (quête après le 4.1) : comprend-on qu'il ne risque rien tant que le courant est là ?
5. Les trois scènes (avant 4.1, avant 4.2, après 4.3), le choix sur Jonas, le marchand Docteur Abel.
6. Les trophées : Bras de Sloane (un tiers de jauge gardé), Détente réflexe (recharge plus rapide).

Non fait : l'arc 5, donc le choix sur Jonas n'a pas encore d'effet. Sons du duel empruntés.
Les Recousus reprennent la silhouette du bandit avec un boîtier : pas de dessin propre.

## Observation sur téléphone à faire (#56)

Sur une version contenant les correctifs, laisser un nouveau joueur agir sans souffler la réponse. Relever le modèle, la luminosité, le mode de commande et les actions avant de demander une explication.

- **4.1** : à la première vague, repère-t-il les cercles jaunes ? Noter le premier appui, le boîtier effectivement sélectionné et s’il quitte sa position après la coupure. Demander où tirent les gardes.
- **4.2 ou Q4** : il n’y a pas de Recousu au 4.1. Vérifier si le joueur vise le boîtier orange dans le noir, repère « LIBÉRÉ » et comprend le changement de camp.
- **4.3** : après une première défaite, demander comment ouvrir la vitre, puis observer une nouvelle tentative sans aide. Distinguer une mauvaise sélection tactile d’un problème de stratégie.

Le bot de `outils/partie.gd` désigne directement les transformateurs : il ne mesure pas si l’appui sur le cercle fonctionne. Le test `tests/courant.gd` contrôle les coordonnées des cercles et `tests/pages.gd` le conseil après défaite, sans prouver que le joueur les comprend.

### Comparaison automatique, sans achat

Depuis `godot/`, remplacer le lieu, puis répéter avec `sans-courant` en fin de ligne. Pour le second profil, retirer `maladroit`. Chaque cellule indique les victoires sur les mêmes 20 graines (5000 à 5019).

```sh
godot --headless --path . -s outils/partie.gd -- toutes 20 next neuf place maladroit lieu=4.1 expert armes=revolver,dual,shotgun,carbine
```

| Lieu | Maladroit, coupure contextuelle | Maladroit, jamais | Standard, coupure contextuelle | Standard, jamais |
|---|---:|---:|---:|---:|
| 4.1 | 16 | 20 | 20 | 20 |
| 4.2 | 15 | 12 | 18 | 18 |
| 4.3 | 16 | 0 | 17 | 0 |

Le bot coupe quand les gardes sont nombreux ou quand la vitre protège Sloane. Sans coupure au 4.3, 6 parties du profil maladroit et 7 du profil standard atteignent 240 s. Au 4.1, le bot ne gagne pas davantage en coupant : le conseil invite à essayer la manœuvre, sans modifier dégâts ni vagues. Dans Q4, le profil maladroit gagne 11 fois avec la coupure contextuelle et 16 fois sans couper. Ces mesures ne sont pas des résultats d’essais humains.
