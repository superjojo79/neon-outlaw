extends "res://tests/sniper.gd"
## Robot articulé : mêmes contrôles et même film que le tireur d'élite. Il n'a pas de pose dessinée à terre.
##   godot --headless --path . -s tests/robot.gd


func _init() -> void:
	type = &"robot"
