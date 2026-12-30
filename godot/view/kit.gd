class_name Kit
extends RefCounted
## Assemble une fois le décor d'un Blueprint, avec la composition de
## generateur/assembler.py : `scenery` rend le fond, `cover` un couvert détaché.

enum {GROUND, TRACK, SIDE, FRONT, FLAT, SHADE, POOL, HALO, SPILL}
const SHADER := preload("res://view/kit.gdshader")
const EYE := 5.85
const FOCAL := 730.0
const TOP := -188.0
const BOTTOM := 772.0
## Pièces dont l'opacité respire, et leur minimum.
const PULSES := {"avis-holo": .85, "carte-holo": .85, "borne-avis": .85, "borne-avis-basse": .85}

static var _shaders := {}
var axis := Vector2(205.0, Yard.DRIFT)
var grain := 2.7
var _it: Blueprint
var _mood: Dictionary
var _canvas: Node2D
var _veil := false      # calque transparent en cours


func _init(blueprint: Blueprint, detail := 2.7) -> void:
	_it = blueprint
	_mood = blueprint.kit.ambiances[blueprint.plan.ambiance]
	grain = detail


static func _shader(blend: StringName) -> Shader:
	if not _shaders.has(blend):
		var made := Shader.new()
		# Un élément animé reçoit les éclairs des tirs, comme le fond qui l'entoure.
		made.code = SHADER.code.replace(", unshaded", "") if blend == &"live" else SHADER.code.replace("blend_premul_alpha", blend)
		_shaders[blend] = made
	return _shaders[blend]


## Un seul matériau, jamais libéré : sinon Godot oublie son shader et le recompile
## à la première caisse détruite.
static func premultiplied() -> CanvasItemMaterial:
	if not _premultiplied:
		_premultiplied = CanvasItemMaterial.new()
		_premultiplied.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	return _premultiplied


static var _premultiplied: CanvasItemMaterial


func _open(region: Rect2, clear: bool) -> SubViewport:
	var view := SubViewport.new()
	view.size = Vector2i((region.size * grain).ceil())
	view.transparent_bg = clear
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	_canvas = Node2D.new()
	_canvas.scale = Vector2.ONE * grain
	_canvas.position = -region.position * grain
	view.add_child(_canvas)
	return view


func _texture(file: String) -> Texture2D:
	return load(_it.folder.path_join(file))


static func _rgb(values: Array) -> Color:
	return Color(values[0] / 255.0, values[1] / 255.0, values[2] / 255.0)


## Rectangle d'écran qui contient un volume donné en mètres.
func _around(x0: float, x1: float, z0: float, z1: float, low: float, high: float) -> Rect2:
	var box := Rect2()
	for i in 8:
		var k := FOCAL / maxf(4.0, z1 if i & 1 else z0)
		var at := Vector2(axis.x + ((x1 if i & 2 else x0) - axis.y) * k, Yard.HORIZON + (EYE - (high if i & 4 else low)) * k)
		box = Rect2(at, Vector2.ZERO) if i == 0 else box.expand(at)
	return box.grow(2.0)


func _put(mode: int, box: Rect2, values: Dictionary, blend := &"blend_premul_alpha") -> Polygon2D:
	var quad := Polygon2D.new()
	box = box.intersection(Rect2(-10.0, TOP - 10.0, 420.0, BOTTOM - TOP + 20.0))
	quad.polygon = [box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]
	var paint := ShaderMaterial.new()
	if _veil:
		blend = &"blend_premul_alpha"
		paint.set_shader_parameter(&"veil", true)
	paint.shader = _shader(blend)
	var tone: Array = _mood.teinte
	paint.set_shader_parameter(&"mode", mode)
	paint.set_shader_parameter(&"grain", grain)
	paint.set_shader_parameter(&"axis", axis)
	paint.set_shader_parameter(&"mist", Vector3(_mood.brume[0], _mood.brume[1], _mood.brume[2]) / 255.0)
	paint.set_shader_parameter(&"tint", Vector4(tone[0], tone[1], tone[2], _mood.force))
	paint.set_shader_parameter(&"tint_all", _mood.get("cible") == "tout")
	for key: StringName in values:
		paint.set_shader_parameter(key, values[key])
	quad.material = paint
	if _canvas:
		_canvas.add_child(quad)
	return quad


## Image entière, ou [fichier, gauche, haut, droite, bas] en parts de l'image.
func _image(ref: Variant) -> Dictionary:
	if ref is Array:
		return {image = _texture(ref[0]), crop = Vector4(ref[1], ref[2], ref[3] - ref[1], ref[4] - ref[2])}
	return {image = _texture(ref)}


# ---------------------------------------------------------------------- fond

func scenery() -> SubViewport:
	var view := _open(Rect2(0.0, TOP, 400.0, BOTTOM - TOP), false)
	# Teinte du ciel au-dessus de l'image, pour les écrans très allongés.
	var sky := Sprite2D.new()
	sky.texture = _texture(_mood.ciel)
	view.set_meta(&"sky", _top(sky.texture))
	sky.centered = false
	sky.scale = Vector2.ONE * 400.0 / sky.texture.get_width()
	sky.position.y = Yard.HORIZON + 2.0 / 2.7 - sky.texture.get_height() * sky.scale.y
	_canvas.add_child(sky)
	var all := Rect2(-10.0, Yard.HORIZON - 1.0, 420.0, BOTTOM - Yard.HORIZON + 5.0)
	var soil: Dictionary = _it.kit.sols[_it.plan.sol.matiere]
	_put(GROUND, all, {image = _texture(soil.image), extra = Vector4(soil.metres, 0, 0, 0)})
	for x: float in _it.plan.sol.get("voies", []):
		var rail: Dictionary = _it.kit.sols.voie
		_put(TRACK, _around(x - rail.largeur / 2.0, x + rail.largeur / 2.0, 4.0, 900.0, 0.0, 0.0),
			{image = _texture(rail.image), span = Vector4(x, 0, 0, 0), extra = Vector4(rail.largeur, rail.longueur, 0, 0)})
	_dress(all)
	return view


static func _top(texture: Texture2D) -> Color:
	var image := texture.get_image()
	if image.is_compressed():
		image.decompress()
	var row := image.get_region(Rect2i(0, 0, image.get_width(), 1))
	row.resize(1, 1, Image.INTERPOLATE_TRILINEAR)
	return Color(row.get_pixel(0, 0), 1.0)


## Ombres et lumières au sol, puis pièces fixes de la plus lointaine à la plus proche.
func _dress(all: Rect2) -> void:
	for p in _it.pieces:      # le sol d'abord : les ombres le recouvrent
		if p.look.type == "plat":
			_flat(p, 0.0, _image(p.look.image).merged({span = Vector4(p.x0, p.x1, p.z0, p.z1), extra = Vector4(0, 0, 0, 1)}))
	for p in _it.pieces:      # dans l'ordre du niveau, comme assembler.py
		if not p.cover and p.look.type != "plat":
			_grounded(p, all)
	for p in _decor():
		if not lively(p) and p.look.type != "plat":
			_raise(p)


func _decor() -> Array[Dictionary]:
	var decor := _it.pieces.filter(func(p: Dictionary) -> bool: return not p.cover)
	decor.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.z0 > b.z0 if a.z0 != b.z0 else minf(absf(a.x0), absf(a.x1)) > minf(absf(b.x0), absf(b.x1)))
	return decor


# ------------------------------------------------------------ éléments animés

## Reflet des voies et pièces qui respirent. `rails` et `pulses` se posent sur le
## fond ; `views` contient ce qui les recouvre, à garder dans l'arbre.
func moving() -> Dictionary:
	var made := {rails = [] as Array[Polygon2D], pulses = [] as Array[Polygon2D], views = [] as Array[SubViewport]}
	var screen := Rect2(0.0, TOP, 400.0, BOTTOM - TOP)
	var shine: Dictionary = _it.kit.sols.get("voie", {}).get("reflet", {})
	var tracks: Array = _it.plan.sol.get("voies", []) if shine and not _it.plan.sol.get("eteintes", false) else []
	if tracks:
		var half: float = _it.kit.sols.voie.largeur / 2.0
		var box := Rect2()
		for x: float in tracks:
			var one := _around(x - half, x + half, 4.0, 900.0, 0.0, 0.0).intersection(screen)
			box = one if box.size == Vector2.ZERO else box.merge(one)
		var over := _open(box, true)
		_veil = true
		_dress(Rect2(-10.0, Yard.HORIZON - 1.0, 420.0, BOTTOM - Yard.HORIZON + 5.0))
		_veil = false
		_canvas = null
		made.views.append(over)
		for x: float in tracks:
			var quad := _live(TRACK, box, over, {image = _texture(shine.image), span = Vector4(x, 0, 0, 0),
				extra = Vector4(half * 2.0, shine.longueur, 0, 0), tint = Vector4(1, 1, 1, 0)})
			var far := 5.0 / EYE
			var near := (BOTTOM - Yard.HORIZON) / EYE
			var left := x - half - axis.y
			quad.polygon = [Vector2(axis.x + left * far - 1.0, Yard.HORIZON + 5.0), Vector2(axis.x + (left + half * 2.0) * far + 1.0, Yard.HORIZON + 5.0),
				Vector2(axis.x + (left + half * 2.0) * near + 1.0, BOTTOM), Vector2(axis.x + left * near - 1.0, BOTTOM)]
			quad.set_meta(&"speed", float(shine.get("glisse", 0.0)))
			quad.set_meta(&"extra", Vector4(half * 2.0, shine.longueur, 0, 0))
			made.rails.append(quad)
	var decor := _decor()
	for i in decor.size():
		var p := decor[i]
		if not lively(p):
			continue
		var low: float = p.look.get("base", 0.0)
		var box := _around(p.x0, p.x1, p.z0, p.z0, low, low + p.look.hauteur).intersection(screen)
		var over := _open(box, true)
		_veil = true
		for q: Dictionary in decor.slice(i + 1):
			if q.look.type != "plat":
				_raise(q)
		_veil = false
		_canvas = null
		made.views.append(over)
		var quad := _live(FRONT, box, over, _image(p.look.image).merged(
			{span = Vector4(p.x0, p.x1, p.z0, 0), rise = Vector2(low, low + p.look.hauteur), extra = Vector4(1, 0, 0, 0)}))
		quad.set_meta(&"least", PULSES.get(p.name, 1.0))
		if p.look.has("boucle"):   # colonnes, rangs, vignettes, images par seconde
			quad.set_meta(&"boucle", p.look.boucle)
		if p.look.has("alterne"):   # deux visages de même taille, que le décor fait alterner
			var first: Dictionary = _image(p.look.image)
			quad.set_meta(&"faces", [first.image, _texture(p.look.alterne)])
			if p.look.has("film"):   # colonnes, rangs, vignettes, images par seconde
				quad.set_meta(&"film", p.look.film)
		made.pulses.append(quad)
	return made


## Pièce redessinée à chaque image : hologramme qui respire ou film en boucle (`boucle`).
static func lively(p: Dictionary) -> bool:
	return PULSES.has(p.name) or p.look.has("boucle")


func _live(mode: int, box: Rect2, over: SubViewport, values: Dictionary) -> Polygon2D:
	var quad := _put(mode, box, values.merged({live = true, cover = over.get_texture(),
		frame = Vector4(box.position.x, box.position.y, over.size.x / grain, over.size.y / grain)}), &"live")
	quad.light_mask = Backdrop.LIT_LAYER
	return quad


## Ombre et lumières au sol.
func _grounded(p: Dictionary, all: Rect2) -> void:
	if p.z0 < 80.0 and not p.look.has("base"):
		_shade(p)
	var glow := Vector4(_mood.lampes, _mood.lampes, _mood.lampes, 0.0)
	if p.look.has("lueur"):
		var c := _rgb(p.look.lueur)
		_put(SPILL, all, {span = Vector4(p.x1 if p.x1 < 0.0 else p.x0, 0, p.z0, p.z1), extra = Vector4(c.r, c.g, c.b, 0) * glow}, &"blend_add")
	if p.look.has("foyer"):   # nappe chaude, jusqu'au milieu de la voie
		_put(POOL, all, {span = Vector4(p.x, 0, p.z0, 0), rise = Vector2(0, 3.6), extra = Vector4(58, 26, 2, 0) / 255.0 * glow}, &"blend_add")
	if p.look.type == "dresse":
		for lamp: Array in p.look.get("lampes", []):
			_put(POOL, _around(p.x + lamp[0] - 5.7, p.x + lamp[0] + 5.7, p.z0 - 5.7, p.z0 + 5.7, 0.0, 0.0),
				{span = Vector4(p.x + lamp[0], 0, p.z0, 0), rise = Vector2(0, 1.9), extra = Vector4(52, 31, 12, 0) / 255.0 * glow}, &"blend_add")


func _shade(p: Dictionary) -> Polygon2D:
	var soft := .28 if p.x1 - p.x0 < 1.5 else .55
	var end := maxf(p.z1, p.z0 + .15)
	return _put(SHADE, _around(p.x0 - soft * 3.0, p.x1 + soft * 3.0, p.z0 - soft * 5.0, end + soft * 5.0, 0.0, 0.0),
		{span = Vector4(p.x0, p.x1, p.z0, end), extra = Vector4(.75, soft, 0, 0)}, &"blend_mul")


func _raise(p: Dictionary) -> void:
	var look: Dictionary = p.look
	var span := Vector4(p.x0, p.x1, p.z0, p.z1)
	var tall: float = look.hauteur
	if look.type == "dresse":
		var low: float = look.get("base", 0.0)
		_front(p, look.image, low, low + tall, 1.0)
	else:
		if look.has("plancher"):
			var c := _rgb(look.plancher.slice(1))
			_flat(p, look.plancher[0], {span = span, extra = Vector4(c.r, c.g, c.b, 0)})
		if look.has("dessus"):
			_flat(p, tall, _image(look.dessus).merged({span = span, extra = Vector4(0, 0, 0, 1)}))
		if look.has("toit"):
			var c := _rgb(look.toit)
			_flat(p, tall, {span = span, extra = Vector4(c.r, c.g, c.b, 0)})
		if p.x1 <= 0.0 or p.x0 >= 0.0:
			var wall: float = p.x1 if p.x1 <= 0.0 else p.x0
			_put(SIDE, _around(wall, wall, p.z0, p.z1, 0.0, tall), _image(look.cote).merged(
				{span = Vector4(wall, 0, p.z0, p.z1), rise = Vector2(0, tall), extra = Vector4(look.module, 0, 0, 0)}))
		if look.has("bout"):
			_front(p, look.bout, 0.0, look.get("hauteur_bout", tall), .82)
	for spot in lamps(p):
		var k: float = FOCAL / spot.z
		var at := Vector2(axis.x + (spot.x - axis.y) * k, Yard.HORIZON + (EYE - spot.y) * k)
		var reach := k * 1.1
		_put(HALO, Rect2(at, Vector2.ZERO).grow(reach), {span = Vector4(at.x, at.y, 0, 0), rise = Vector2(0, reach),
			extra = Vector4(120, 72, 24, 0) / 255.0 * float(_mood.lampes) * spot.power}, &"blend_add")


func _front(p: Dictionary, ref: Variant, low: float, high: float, shade: float) -> void:
	_put(FRONT, _around(p.x0, p.x1, p.z0, p.z0, low, high), _image(ref).merged(
		{span = Vector4(p.x0, p.x1, p.z0, 0), rise = Vector2(low, high), extra = Vector4(shade, 0, 0, 0)}))


func _flat(p: Dictionary, height: float, values: Dictionary) -> void:
	if height < EYE:
		values.rise = Vector2(0, height)
		_put(FLAT, _around(p.x0, p.x1, p.z0, p.z1, height, height), values)


## Lampes d'une pièce, en mètres.
static func lamps(p: Dictionary) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for lamp: Array in p.look.get("lampes", []):
		if p.look.type == "dresse":
			list.append({x = p.x + lamp[0], y = lamp[1], z = p.z0, power = 1.0})
			continue
		var long: float = p.look.module
		var wall: float = p.x1 if p.x1 <= 0.0 else p.x0
		for i in roundi((p.z1 - p.z0) / long):
			var near: float = p.z0 + i * long
			list.append({x = wall, y = lamp[1], z = near + (lamp[0] if p.x1 <= 0.0 else long - lamp[0]), power = minf(1.0, .75 * absf(wall) * 2.5 / (1.1 * near))})
	return list


# ------------------------------------------------------------------- couverts

## Le couvert et ses états : `hurt` sous la moitié de sa résistance, `debris` une
## fois détruit. Ces deux-là manquent si le kit ne les donne pas.
func states(p: Dictionary) -> Dictionary:
	var all := cover(p)
	var given: Dictionary = p.look.get("etats", {})
	if given.has("abime"):
		var look: Dictionary = p.look.duplicate()
		for key: String in ["image", "cote", "bout", "dessus"]:
			if look.has(key):
				look[key] = given.abime
		all.hurt = _detach(p.merged({look = look}, true)).view
	if given.has("debris"):
		var look: Dictionary = {type = "dresse"}.merged(given.debris)
		var half: float = look.largeur / 2.0
		all.debris = _detach(p.merged({look = look, x0 = p.x - half, x1 = p.x + half, z1 = p.z0}, true))
	return all


## Couvert détaché : `view` à garder dans l'arbre, `box` sa place à l'écran et
## `shade` son ombre, en unités de scène autour de ses pieds.
func cover(p: Dictionary) -> Dictionary:
	var made := _detach(p)
	made.shade = _shade(p)
	made.shade.position = -made.feet
	return made


func _detach(p: Dictionary) -> Dictionary:
	var feet := Vector2(axis.x + (p.x - axis.y) * FOCAL / p.z0, Yard.HORIZON + EYE * FOCAL / p.z0)
	var box := _around(p.x0, p.x1, p.z0, p.z1, 0.0, p.look.get("base", 0.0) + p.look.hauteur)
	var view := _open(box, true)
	box.size = Vector2(view.size) / grain
	_raise(p)
	_canvas = null
	return {view = view, box = Rect2(box.position - feet, box.size), feet = feet}
