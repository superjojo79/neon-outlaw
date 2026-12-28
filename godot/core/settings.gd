class_name Settings
extends RefCounted
## Réglages du joueur, gardés d'une partie à l'autre. Mêmes valeurs de départ que
## le jeu d'origine : les vibrations sont à activer.

const START := {music = true, effects = true, haptics = false, shake = true, stick = false, still = false, prologue_seen = false,
	new_hero = false, veteran = false, clear_night = false}

static var path := "user://reglages.json"
var _values := START.duplicate()


func _init() -> void:
	var saved := Store.read(path)
	for key: String in START:
		if saved.get(key) is bool:
			_values[key] = saved[key]


func on(key: StringName) -> bool:
	return _values[key]


func toggle(key: StringName) -> void:
	_values[key] = not _values[key]
	Store.write(path, _values)
