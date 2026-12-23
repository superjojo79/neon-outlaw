class_name Backdrop
extends Node2D
## Fond interchangeable. Pour en ajouter un, compléter PLATES : l'image, la
## bande de la scène 400 x 700 qu'elle couvre et la place des lanternes peintes.
## Une image limitée à la scène est prolongée en miroir sur les écrans allongés.

const PLATES := [
	{
		name = "peint", image = "res://assets/gare-peinte.webp", top = -205.0, bottom = 772.0,
		sky = Color("04161b"), soil = Color("0d070d"),
		lamps = [[34, 228.5, 1.0], [379, 231, 1.0], [76, 240.5, .7], [345, 240.5, .7], [102, 247.4, .45], [322, 247.4, .45]],
		window = Vector2(206, 220.7), engine = Vector2(206, 248.2),
	},
	{
		name = "Blender", image = "res://assets/station.webp", top = -240.0, bottom = 780.0,
		sky = Color("04161b"), soil = Color("0d070d"),
		lamps = [[20.7, 230, 1.0], [389, 230, 1.0], [54, 235, .8], [356, 235, .8], [77, 239, .6], [333, 239, .6], [94, 241, .45], [316, 241, .45]],
		window = Vector2(205, 221), engine = Vector2(205, 243),
	},
	# Images du premier jeu, en attendant leurs décors : horizon ramené à celui de Yard.
	{
		name = "saloon", image = "res://assets/fonds.webp", cell = Rect2(2, 2, 414, 623), top = -4.0, bottom = 696.0,
		sky = Color("a03345"), soil = Color("2c1521"), lamps = [],
	},
	{
		name = "canyon", image = "res://assets/fonds.webp", cell = Rect2(838, 2, 414, 623), top = -3.0, bottom = 697.0,
		sky = Color("9c3a65"), soil = Color("281524"), lamps = [],
	},
	{
		name = "citadelle", image = "res://assets/fonds.webp", cell = Rect2(2, 629, 414, 623), top = -24.0, bottom = 676.0,
		sky = Color("46322d"), soil = Color("261523"), lamps = [],
	},
	{
		name = "relais", image = "res://assets/fonds.webp", cell = Rect2(420, 629, 414, 623), top = -6.0, bottom = 694.0,
		sky = Color("072e35"), soil = Color("1f1420"), lamps = [],
	},
	{
		name = "toit", image = "res://assets/fonds.webp", cell = Rect2(838, 629, 414, 623), top = 11.0, bottom = 711.0,
		sky = Color("331839"), soil = Color("211526"), lamps = [],
	},
]
## Planche de chaque niveau de la campagne.
const CAMPAIGN := [2, 0, 3, 4, 5, 6]
const LIT_LAYER := 2
const PULSE := 4.0          # secondes par respiration

var index := 0
var _lamps: Array[Sprite2D] = []
var _bounds := Vector2(0, 700)
var still := false          # mouvements réduits : rien ne bouge
var _moving: Node2D
var _rails: Array[Polygon2D] = []
var _pulses: Array[Polygon2D] = []
var built: SubViewport      # décor assemblé depuis un fichier, sinon null


func _ready() -> void:
	show_plate(0)


## Montre le décor assemblé `view` et ses éléments animés (`Kit.moving`), ou les
## planches de la gare si null.
func build(view: SubViewport, moving := {}) -> void:
	if built:
		built.queue_free()
	if _moving:
		_moving.free()
		_moving = null
	_rails.clear()
	_pulses.clear()
	built = view
	if view:
		add_sibling(view)
	if moving:
		_moving = Node2D.new()
		add_child(_moving)
		_rails = moving.rails
		_pulses = moving.pulses
		for over: SubViewport in moving.views:
			_moving.add_child(over)
		for quad: Polygon2D in _rails + _pulses:
			_moving.add_child(quad)
		still = Calm.wanted()
	show_plate(index)


func fit(top: float, bottom: float) -> void:
	_bounds = Vector2(top, bottom)
	show_plate(index)


func show_plate(which: int) -> void:
	index = which % PLATES.size()
	for child in get_children():
		if child != _moving:
			child.queue_free()
	_lamps.clear()
	var plate: Dictionary = PLATES[index]
	if built:
		plate = {top = Kit.TOP, bottom = Kit.BOTTOM, sky = built.get_meta(&"sky"), soil = Color("0d070d"), lamps = []}
	var texture: Texture2D = built.get_texture() if built else load(plate.image)
	var height: float = plate.bottom - plate.top
	if plate.has("cell"):
		var cut := AtlasTexture.new()
		cut.atlas = texture
		cut.region = plate.cell
		texture = cut
	var scaling := Vector2(400.0 / texture.get_width(), height / texture.get_height())
	_plate(texture, plate.top, scaling, false)
	if _moving:
		move_child(_moving, -1)
	if _bounds.x < plate.top:
		_plate(texture, plate.top - height, scaling, true)
		_veil(plate.top - 20.0, plate.top + 34.0, plate.sky, true)
		_block(minf(_bounds.x, plate.top - 20.0) - 400.0, plate.top - 20.0, plate.sky)
	if _bounds.y > plate.bottom:
		_plate(texture, plate.bottom, scaling, true)
		if _rails:
			_reflect(plate.bottom)
		_veil(plate.bottom - 30.0, plate.bottom + 90.0, plate.soil, false)
	for spot: Array in plate.lamps:
		_lamps.append(_glow(Vector2(spot[0], spot[1]), 58.0 * spot[2], Color(1, .56, .18), .62))
	if not plate.has("window"):
		return
	_lamps.append(_glow(plate.window, 150.0, Color(1, .58, .2), .16))
	_lamps.append(_glow(plate.engine, 34.0, Color(1, .8, .5), .6))


## Le reflet suit le bas de l'image, prolongé en miroir.
func _reflect(edge: float) -> void:
	var turned := Node2D.new()
	turned.position.y = edge * 2.0
	turned.scale.y = -1.0
	add_child(turned)
	for quad in _rails:
		var copy := Polygon2D.new()
		copy.polygon = quad.polygon
		copy.material = quad.material
		copy.light_mask = LIT_LAYER
		turned.add_child(copy)


func animate(clock: float) -> void:
	if not still:
		for quad in _rails:
			var extra: Vector4 = quad.get_meta(&"extra")
			extra.z = fposmod(clock * float(quad.get_meta(&"speed")), extra.y)
			quad.material.set_shader_parameter(&"extra", extra)
		for quad in _pulses:
			quad.material.set_shader_parameter(&"power", lerpf(1.0, quad.get_meta(&"least"), .5 - .5 * cos(clock * TAU / PULSE)))
	for i in _lamps.size():
		# Flamme vive, avec de rares baisses de tension.
		var beat := .9 + .07 * sin(clock * (6.1 + i)) + .05 * sin(clock * 17.3 + i * 2.1)
		if sin(clock * .7 + i * 4.7) > .985:
			beat *= .55
		_lamps[i].self_modulate.a = beat * float(_lamps[i].get_meta(&"power"))


func _plate(texture: Texture2D, top: float, scaling: Vector2, mirrored: bool) -> void:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.centered = false
	sprite.flip_v = mirrored
	sprite.position = Vector2(0, top)
	sprite.scale = scaling
	sprite.light_mask = LIT_LAYER
	add_child(sprite)


func _block(top: float, bottom: float, color: Color) -> void:
	var fill := Polygon2D.new()
	fill.polygon = [Vector2(0, top), Vector2(400, top), Vector2(400, bottom), Vector2(0, bottom)]
	fill.color = color
	fill.light_mask = 0
	add_child(fill)


func _veil(top: float, bottom: float, color: Color, up: bool) -> void:
	var fill := Polygon2D.new()
	var clear := Color(color, 0)
	fill.polygon = [Vector2(0, top), Vector2(400, top), Vector2(400, bottom), Vector2(0, bottom)]
	fill.vertex_colors = [color, color, clear, clear] if up else [clear, clear, color, color]
	fill.light_mask = 0
	add_child(fill)


func _glow(at: Vector2, size: float, color: Color, power: float) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = Glow.spot(2.6)
	sprite.material = Glow.additive()
	sprite.position = at
	sprite.scale = Vector2.ONE * size / 64.0
	sprite.modulate = color
	sprite.set_meta(&"power", power)
	add_child(sprite)
	return sprite
