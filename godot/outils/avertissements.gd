extends SceneTree
## Charge tous les scripts, pour que les avertissements promus en erreurs sortent.
## Lancé par outils/avertissements.sh, qui écrit la liste des règles.

func _initialize() -> void:
	var folders := ["res://"]
	var seen := 0
	var bad := 0
	while not folders.is_empty():
		var folder: String = folders.pop_back()
		for sub in DirAccess.get_directories_at(folder):
			if not sub.begins_with(".") and sub != "build":
				folders.append(folder.path_join(sub))
		for file in DirAccess.get_files_at(folder):
			if file.ends_with(".gd"):
				seen += 1
				var script := load(folder.path_join(file)) as GDScript
				if script == null or not script.can_instantiate():
					bad += 1
					print("ÉCHEC ", folder.path_join(file))
	print("AVERTISSEMENTS %d scripts, %d en échec" % [seen, bad])
	quit(1 if bad or seen == 0 else 0)
