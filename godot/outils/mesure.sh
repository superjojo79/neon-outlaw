#!/usr/bin/env bash
# Depuis godot/ : GODOT=… outils/mesure.sh [parties]
# Chaque arme seule (revolver en secours) contre les quatre, joueur prudent puis fonceur. Dix processus, une minute environ pour 100 parties.
n=${1:-100}
for style in ${STYLES:-place fonce}; do
  for arme in revolver dual shotgun carbine toutes; do
    [ $arme = toutes ] && plus=expert || plus=
    # shellcheck disable=SC2086
    timeout 280 "$GODOT" --headless --path . -s outils/partie.gd -- $arme "$n" next neuf $style $plus 2>&1 | grep "victoires\|CHARIOT\|SCRIPT ERR" | sed "s/^/[$style] /" &
  done
done
wait
