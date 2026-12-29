class_name Blueprint
extends RefCounted
## Lit un niveau au format 1 (voir generateur/FORMAT.md) et le contrôle.
## `level` nourrit World, `plan` et `kit` servent à dessiner le décor.
## Repère du fichier en mètres : x depuis l'axe, z depuis la caméra.

const TYPES := [&"bandit", &"robot", &"drone", &"enforcer", &"sniper", &"charger", &"explosive", &"rider", &"gatling", &"masked", &"cavalier", &"veuve", &"sewn", &"sloane", &"baron", &"raider"]
const FORMS := [&"libre", &"line", &"flanks", &"wedge"]
const HALF := 2.87       # demi-largeur de la zone jouable
const NEEDED := ["id", "titre", "acte", "description", "graine", "musique", "kit", "ambiance", "zone", "sol", "decor", "couverts", "ennemis"]

var errors: PackedStringArray = []
var plan := {}
var kit := {}
var folder := ""
var level := {}
var pieces: Array[Dictionary] = []


static func open(path: String, kits := "res://kits") -> Blueprint:
	var it := Blueprint.new()
	it.plan = it._json(path)
	if it.errors.is_empty():
		it.read(kits)
	return it


func _json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		errors.append("fichier absent : " + path)
		return {}
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path)) != OK:
		errors.append("%s, ligne %d : %s" % [path.get_file(), parser.get_error_line() + 1, parser.get_error_message()])
		return {}
	if not parser.data is Dictionary:
		errors.append(path.get_file() + " : un objet est attendu")
		return {}
	return parser.data


func read(kits := "res://kits") -> void:
	if plan.get("format") != 1.0:
		errors.append("format : 1 attendu, « %s » trouvé" % plan.get("format"))
		return
	for key: String in NEEDED:
		if not plan.has(key):
			errors.append("champ manquant : " + key)
	if not errors.is_empty():
		return
	for key: String in ["zone", "sol", "ennemis"]:
		_expect(plan[key] is Dictionary, key + " : un objet est attendu")
	for key: String in ["decor", "couverts"]:
		_expect(plan[key] is Array, key + " : une liste est attendue")
	_expect(plan.musique is String and plan.musique not in ["menu", "shop"] and Songs.ALL.has(StringName(plan.musique)), "musique inconnue : %s" % plan.musique)
	_expect(_number(plan.graine) and _whole(plan.graine), "graine : un entier est attendu")
	folder = kits.path_join(str(plan.kit))
	if not FileAccess.file_exists(folder.path_join("kit.json")):
		errors.append("kit inconnu : %s" % plan.kit)
	if not errors.is_empty():
		return
	kit = _json(folder.path_join("kit.json"))
	if not errors.is_empty():
		return
	_scene()
	_enemies()
	if errors.is_empty():
		_build()


func _expect(right: bool, message: String) -> bool:
	if not right:
		errors.append(message)
	return right


static func _number(value: Variant) -> bool:
	return value is float or value is int


static func _whole(value: Variant) -> bool:
	return _number(value) and is_equal_approx(value, roundf(value))


# --------------------------------------------------------------------- décor

func _scene() -> void:
	var camera: Dictionary = kit.camera
	_expect(absf(camera.hauteur * camera.focale - Yard.SIGHT) < 1.0 and camera.horizon == Yard.HORIZON, "kit : caméra différente de celle du jeu")
	_expect(kit.ambiances.has(plan.ambiance), "ambiance inconnue : %s" % plan.ambiance)
	# La profondeur jouable est celle de Yard, fixée par la caméra.
	var near: Variant = plan.zone.get("avant")
	var far: Variant = plan.zone.get("apparition")
	if _expect(_number(near) and _number(far), "zone : avant et apparition doivent être des nombres"):
		_expect(absf(near - Yard.away(Yard.FRONT)) < .1 and absf(far - Yard.away(Yard.BACK)) < .1,
			"zone : seule la zone 10,5 à 37,8 m est jouable pour l'instant")
	var tracks: Variant = plan.sol.get("voies", [])
	_expect(kit.sols.has(plan.sol.get("matiere")), "sol : matière inconnue : %s" % plan.sol.get("matiere"))
	if _expect(tracks is Array and tracks.all(_number), "sol : voies doit être une liste de nombres"):
		_expect(tracks.is_empty() or kit.sols.has("voie"), "sol : ce kit n'a pas de voie")
	for i: int in plan.decor.size():
		_piece(plan.decor[i], "decor[%d]" % i, false)
	for i: int in plan.couverts.size():
		_piece(plan.couverts[i], "couverts[%d]" % i, true)
	if errors.is_empty():
		_passages()


func _piece(entry: Variant, where: String, cover: bool) -> void:
	if not _expect(entry is Dictionary and entry.has("piece") and entry.has("x") and entry.has("z"), where + " : piece, x et z sont attendus"):
		return
	var name := "%s, %s" % [where, entry.piece]
	if not _expect(kit.pieces.has(entry.piece), name + " : pièce inconnue"):
		return
	var p: Dictionary = kit.pieces[entry.piece]
	var states: Dictionary = p.get("etats", {})
	for ref: Variant in [p.get("image"), p.get("alterne"), p.get("cote"), p.get("bout"), p.get("dessus"), states.get("abime"), states.get("debris", {}).get("image")]:
		var file: Variant = ref[0] if ref is Array else ref
		_expect(file == null or ResourceLoader.exists(folder.path_join(str(file))), "%s : image absente : %s" % [name, file])
	var z: Variant = entry.z
	var span: bool = z is Array and z.size() == 2 and z.all(_number)
	if not _expect(_number(entry.x), name + " : x doit être un nombre") or not _expect(_number(z) or span, name + " : z doit être un nombre ou [début, fin]"):
		return
	if span:
		var count: float = (z[1] - z[0]) / p.get("module", 1.0)
		_expect(p.type == "volume" and count > .99 and absf(count - roundf(count)) < .01, "%s : longueur non multiple de %s m" % [name, p.get("module")])
	var start: float = z[0] if span else z
	var wide: float = p.largeur
	var x: float = entry.x
	if cover:
		_expect(not span and start > Yard.away(Yard.FRONT) + 3.0 and start < Yard.away(Yard.BACK) - 3.0 and absf(x) + wide / 2.0 <= HALF + .05,
			"%s : hors de la zone, x=%s z=%s" % [name, x, z])
		_expect(entry.get("contact") in ["caisse", "barriere", "explosif", "acier", "verre", "civil", "courant", "enchaine", "citerne", "batterie", "vanne", "tombe"], name + " : contact absent ou inconnu")
	elif p.type != "plat":   # à plat au sol : ne gêne pas le jeu
		var edge := absf(x) - (0.0 if p.get("ancre") == "face" else wide / 2.0)
		_expect(edge >= HALF or start >= Yard.away(Yard.BACK) + 2.0, "%s : empiète sur la zone de jeu, x=%s" % [name, x])
	var left := x - wide / 2.0
	if p.get("ancre") == "face":
		left = x if x > 0.0 else x - wide
	var finish: float = z[1] if span else start + (p.module if p.type == "volume" else p.get("profondeur", 0.0))
	pieces.append({name = entry.piece, look = p, x = x, x0 = left, x1 = left + wide, z0 = start, z1 = finish, cover = cover, contact = entry.get("contact", "")})


## Il faut 1,2 m de libre à chaque rangée de couverts.
func _passages() -> void:
	var covers := pieces.filter(func(p: Dictionary) -> bool: return p.cover)
	for row: Dictionary in covers:
		var near := covers.filter(func(p: Dictionary) -> bool: return absf(p.z0 - row.z0) < 1.5)
		near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.x0 < b.x0)
		var free := 0.0
		var x := -HALF
		for p: Dictionary in near:
			free = maxf(free, p.x0 - x)
			x = maxf(x, p.x1)
		if not _expect(maxf(free, HALF - x) >= 1.2, "couverts : passage bloqué vers z=%s" % row.z0):
			return


# ------------------------------------------------------------------- ennemis

func _enemies() -> void:
	var foes: Dictionary = plan.ennemis
	for key: String in ["pv", "degats", "vitesse"]:
		_expect(_number(foes.get(key)) and foes[key] > 0.0, "ennemis : %s doit être un nombre positif" % key)
	_expect(foes.get("dernier") in [null, "marshal", "boss"], "ennemis : dernier inconnu : %s" % foes.get("dernier"))
	_expect(_whole(foes.get("max_presents", 1)) and foes.get("max_presents", 1) >= 1, "ennemis : max_presents doit être un entier positif")
	if not _expect(plan.has("vagues") != plan.has("tirage"), "il faut « vagues » ou « tirage », pas les deux"):
		return
	var used := {}
	if plan.has("vagues"):
		if not _expect(plan.vagues is Array and not plan.vagues.is_empty(), "vagues : une liste non vide est attendue"):
			return
		for i: int in plan.vagues.size():
			var wave: Variant = plan.vagues[i]
			var where := "vagues[%d]" % i
			if not _expect(wave is Dictionary and wave.get("composition") is Dictionary and not wave.composition.is_empty(), where + " : composition attendue"):
				continue
			for type: String in wave.composition:
				used[type] = true
				_expect(_whole(wave.composition[type]) and wave.composition[type] >= 1, "%s : nombre de %s invalide" % [where, type])
			_pace(wave, where)
	else:
		var draw: Variant = plan.tirage
		if not _expect(draw is Dictionary and draw.get("types") is Array and not draw.types.is_empty(), "tirage : types attendus"):
			return
		if not _expect(draw.get("ouverture", []) is Array, "tirage : ouverture doit être une liste"):
			return
		for type: Variant in draw.types + draw.get("ouverture", []):
			used[str(type)] = true
		for key: String in ["total", "taille_vague"]:
			_expect(_whole(draw.get(key)) and draw[key] >= 1, "tirage : %s doit être un entier positif" % key)
		_pace(draw, "tirage")
	if foes.get("dernier"):
		used[foes.dernier] = true
	for type: String in used:
		if _expect(StringName(type) in TYPES or type in ["marshal", "boss"], "ennemi inconnu : " + type):
			_expect(Yard.TALL.has(Tomb.body(Sewn.body(StringName(type)))), "ennemi pas encore porté dans Godot : " + type)


func _pace(entry: Dictionary, where: String) -> void:
	_expect(StringName(str(entry.get("formation"))) in FORMS, "%s : formation inconnue : %s" % [where, entry.get("formation")])
	_expect(_number(entry.get("cadence")) and entry.cadence > 0.0, where + " : cadence doit être un nombre positif")


# -------------------------------------------------------------------- niveau

func _build() -> void:
	var foes: Dictionary = plan.ennemis
	level = {id = StringName(plan.id), title = plan.titre, act = int(plan.acte), description = plan.description, music = StringName(plan.musique),
		width = 400.0, height = 700.0, seed = int(plan.graine),
		enemy_hp = float(foes.pv), enemy_damage = float(foes.degats), enemy_speed = foes.vitesse * 700.0 / Yard.RUN,
		marshal = foes.get("dernier") == "marshal", boss = foes.get("dernier") == "boss", cover = _covers()}
	if plan.get("tactique", false):
		level.tactic = true
		level.entries = _entries()
	if plan.has("calme"):
		level.calm = float(plan.calme)
	# Arc 3 : chaleur et vapeur de la mine, tirs de loin, rochers de la Veuve (rangs des couverts).
	level.heat = plan.get("chaleur", false)
	level.ally = plan.get("jonas", false)
	level.distant = plan.get("lointain", false)
	level.perches = plan.get("perchoirs", []).map(func(i: Variant) -> int: return int(i))
	level.steam = []
	for s: Dictionary in plan.get("vapeur", []):
		var at := Footing.metres(Yard.inverse(Vec.new(0.0, Yard.HORIZON + Yard.SIGHT / float(s.z))))
		level.steam.append(Vector3(200.0 * Footing.X + float(s.x), at.y, float(s.r)))
	if foes.has("max_presents"):
		level.cap = int(foes.max_presents)
	if plan.has("tirage"):
		var draw: Dictionary = plan.tirage
		level.merge({total = int(draw.total), wave_size = int(draw.taille_vague), spawn_rate = float(draw.cadence),
			formation = StringName(draw.formation), types = draw.types.map(_name)})
		if draw.has("ouverture"):
			level.opening = draw.ouverture.map(_name)
		return
	var rng := Rng.new(level.seed)
	var waves: Array[Dictionary] = []
	var total := 0
	for wave: Dictionary in plan.vagues:
		var order: Array[StringName] = []
		for type: String in wave.composition:
			for i in int(wave.composition[type]):
				order.append(StringName(type))
		for i in range(order.size() - 1, 0, -1):
			var j := mini(i, int(rng.between(0.0, i + 1.0)))
			var kept := order[i]
			order[i] = order[j]
			order[j] = kept
		waves.append({order = order, formation = StringName(wave.formation), rate = float(wave.cadence)})
		total += order.size()
	if foes.get("dernier"):
		waves[-1].order.append(StringName(foes.dernier))
		total += 1
	level.merge({waves = waves, total = total})


static func _name(type: String) -> StringName:
	return StringName(type)


## Points d'entrée des ennemis : porte dans le décor, arrière d'un abri, ou téléportation.
func _entries() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for e: Dictionary in plan.get("entrees", []):
		var kind: StringName = {"porte": &"door", "flanc": &"flank", "abri": &"cover", "teleportation": &"teleport"}.get(e.get("sorte"), &"")
		var entry := {kind = kind, tall = float(e.get("taille", 0.0))}
		_expect(kind != &"" and entry.tall > 0.0, "entrees : sorte inconnue ou taille absente : %s" % e)
		if kind in [&"door", &"flank"]:
			entry.x = float(e.x)
			entry.y = Yard.inverse(Vec.new(0.0, Yard.HORIZON + Yard.SIGHT / float(e.z))).y
		elif kind == &"cover":
			entry.cover = int(e.couvert)
			_expect(entry.cover < plan.couverts.size(), "entrees : couvert %d absent" % entry.cover)
		list.append(entry)
	_expect(not list.is_empty(), "tactique : au moins une entrée est attendue")
	return list


func _covers() -> Array:
	var list := []
	for p in pieces:
		if p.cover:
			var pos := Yard.inverse(Vec.new(0.0, Yard.HORIZON + Yard.SIGHT / p.z0))
			list.append({x = 200.0 + p.x * 400.0 / Yard.ACROSS, y = pos.y, sort = &"glass" if p.contact == "verre" else &"civil" if p.contact == "civil" else &"chained" if p.contact == "enchaine" else &"fuse" if p.contact == "courant" else &"tank" if p.contact == "citerne" else &"cell" if p.contact == "batterie" else &"valve" if p.contact == "vanne" else &"grave" if p.contact == "tombe" else &"barrier" if p.contact == "barriere" else &"barrel" if p.contact == "explosif" else &"steel" if p.contact == "acier" else &"crate", boxes = _slices(p) if p.look.type == "dresse" else _boxes(p),
				# Un objet de face, comme le baril, est aussi profond que large.
				base = Vector3(p.x0 - p.x, p.x1 - p.x, maxf(p.z1 - p.z0, p.x1 - p.x0 if p.look.type == "dresse" else 0.0))})
	return list


## Silhouette d'un objet de face : bandes tirées des pixels opaques de son image.
func _slices(p: Dictionary) -> Array[Rect2]:
	var ink: Image = load(folder.path_join(p.look.image)).get_image()
	if ink.is_compressed():
		ink.decompress()
	ink.clear_mipmaps()
	var metre := Vector2(p.look.largeur / ink.get_width(), p.look.hauteur / ink.get_height())
	var base: float = p.look.get("base", 0.0) + p.look.hauteur
	var boxes: Array[Rect2] = []
	for i in 8:
		@warning_ignore("integer_division")
		var top := ink.get_height() * i / 8
		@warning_ignore("integer_division")
		var band := ink.get_region(Rect2i(0, top, ink.get_width(), ink.get_height() * (i + 1) / 8 - top))
		var used := Rect2(band.get_used_rect())
		if used.has_area():
			boxes.append(Rect2(used.position.x * metre.x - p.look.largeur / 2.0, (used.position.y + top) * metre.y - base, used.size.x * metre.x, used.size.y * metre.y))
	return boxes


## Silhouette d'un volume, en mètres à la distance de la face avant, pieds à
## l'origine : la face, puis les tranches plus lointaines.
static func _boxes(p: Dictionary) -> Array[Rect2]:
	var tall: float = p.look.hauteur
	var boxes: Array[Rect2] = []
	var eye := Yard.SIGHT / 730.0
	var x: float = p.x - Yard.DRIFT
	for i in 5:
		var s: float = p.z0 / lerpf(p.z0, p.z1, i / 4.0)
		var top := -eye + (eye - tall) * s
		boxes.append(Rect2((p.x0 - Yard.DRIFT) * s - x, top, (p.x1 - p.x0) * s, tall * s))
	return boxes
