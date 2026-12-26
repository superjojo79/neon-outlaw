#!/usr/bin/env bash
# Depuis godot/ : GODOT=… outils/film.sh film_lunette [sortie.avi]. Ouvre une fenêtre ; ne pas prendre le focus.
trap 'rm -f override.cfg' EXIT
printf '[display]\nwindow/size/viewport_width=480\nwindow/size/viewport_height=1040\n' > override.cfg
mkdir -p build
timeout "${DUREE:-110}" "$GODOT" --audio-driver Dummy --path . --write-movie "${2:-build/$1.avi}" --fixed-fps 60 -s "outils/$1.gd" 2>&1 | grep "SCRIPT\|at:.*gd\|pv"
