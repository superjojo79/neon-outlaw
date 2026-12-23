class_name Store
extends RefCounted
## Fichiers du joueur. On écrit à côté, on relit, puis on remplace : une coupure
## laisse toujours une version entière, l'ancienne ou la nouvelle.

static func write(path: String, data: Dictionary) -> bool:
	var text := JSON.stringify(data, "\t")
	var fresh := path + ".tmp"
	var file := FileAccess.open(fresh, FileAccess.WRITE)
	if not file:
		return false
	file.store_string(text)
	file.flush()
	var clean := file.get_error() == OK
	file.close()
	if not clean or FileAccess.get_file_as_string(fresh) != text:
		return false
	if FileAccess.file_exists(path) and not read_one(path).is_empty():
		DirAccess.copy_absolute(path, path + ".bak")
	return DirAccess.rename_absolute(fresh, path) == OK


## Le fichier, sinon sa copie précédente, sinon rien.
static func read(path: String) -> Dictionary:
	var data := read_one(path)
	return data if data else read_one(path + ".bak")


static func read_one(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path)) != OK or not parser.data is Dictionary:
		return {}
	return parser.data
