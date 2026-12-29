# 0.52.0, arc 3 « Le Canyon de verre » : à essayer

Construite, pas installée. Testée par un joueur automatique, jamais au doigt.

1. 3.1 : toucher une paroi de verre quand l'ennemi est caché. Le geste se comprend-il sans explication ?
2. Drone : le cercle orange qui te suit se voit-il à temps ?
3. 3.2 : « SURCHAUFFE », vapeur, tir lointain qui détruit un abri.
4. Quête du puits : les civils (« CIVIL 3 ») se distinguent-ils ? Perdre la mission à cause d'eux paraît-il juste ?
5. 3.3 : la Veuve se voit-elle assez (flaque et chevron verts) ? Toucher une paroi quand elle est derrière son rocher se comprend-il ?
6. Difficulté : trop facile, juste, trop dure, niveau par niveau.

## Ricochet

Une balle passée par le verre frappe à x1,6 (x2 avec la Lunette de la Veuve), atteint la Veuve derrière ses rochers et lui fait perdre le tir qu'elle vise. Sans ricochet, l'expert gagne aussi souvent, mais perd plus de vie en 3.1 (88 contre 67 PV) et met plus longtemps contre la Veuve (83 s contre 74 s).

## Provisoire

- La Veuve est une image unique, sans animation (planche Gemini attendue).
- Pas de scènes d'histoire pour l'arc 3 (images Gemini attendues).

## Mesures (joueur automatique, armes offertes, sur 40 parties)

| Lieu | maladroit | expert |
| --- | --- | --- |
| 3.1 | 25 | 38 |
| 3.2 | 24 | 40 |
| Quête | 27 | 33 |
| 3.3 | 36 | 39 |

Un expert gagne presque toujours, sauf à la quête. Si c'est trop facile au doigt, monter `ennemis.degats` dans les `generateur/arc3-*.json`.
