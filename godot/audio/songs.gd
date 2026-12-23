class_name Songs
extends RefCounted
## Morceaux et leurs couches. Le champ `musique` d'un niveau donne la clé.
## Tempo et longueur viennent de scripts/music/compose.py, sur la branche main.

const FOLDER := "res://assets/musique/"
## Volume de chaque couche selon le palier de tension.
const LAYERS := [[1.0, 0.0, 0.0], [.9, 1.0, 0.0], [.85, 1.0, 1.0]]
## Red Mesa n'a pas de couches : la Poursuite remplace le thème.
const SWAP := [[1.0, 0.0], [0.0, 1.0], [0.0, 1.0]]

const ALL := {
	&"menu": {files = ["red-mesa.ogg"], mix = [[1.0], [1.0], [1.0]]},
	&"red-mesa": {files = ["red-mesa-original.ogg", "red-mesa-pursuit.ogg"], mix = SWAP},
	&"rails": {tempo = 126.0, beats = 96, files = ["rails-base.ogg", "rails-tension.ogg", "rails-fury.ogg"], mix = LAYERS, sting = "rails-sting.ogg"},
	&"canyon": {tempo = 104.0, beats = 72, files = ["canyon-base.ogg", "canyon-tension.ogg", "canyon-fury.ogg"], mix = LAYERS, sting = "canyon-sting.ogg"},
	&"citadel": {tempo = 96.0, beats = 64, files = ["citadel-base.ogg", "citadel-tension.ogg", "citadel-fury.ogg"], mix = LAYERS, sting = "citadel-sting.ogg"},
	&"relay": {tempo = 88.0, beats = 64, files = ["relay-base.ogg", "relay-tension.ogg", "relay-fury.ogg"], mix = LAYERS, sting = "relay-sting.ogg"},
	&"baron": {tempo = 88.0, beats = 60, files = ["baron-base.ogg", "baron-tension.ogg", "baron-fury.ogg"], mix = LAYERS, sting = "baron-sting.ogg"},
	&"shop": {tempo = 80.0, beats = 72, files = ["shop-base.ogg"], mix = [[1.0], [1.0], [1.0]]},
}


static func paths(id: StringName) -> PackedStringArray:
	var list: PackedStringArray = []
	for file: String in ALL[id].files:
		list.append(FOLDER + file)
	if ALL[id].has("sting"):
		list.append(FOLDER + ALL[id].sting)
	return list
