extends "res://tests/sniper.gd"
## Bandit au masque : mêmes contrôles et même film que le tireur d’élite.
##   godot --headless --path . -s tests/masque.gd


func _init() -> void:
	type = &"masked"
