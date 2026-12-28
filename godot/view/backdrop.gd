class_name Backdrop
extends Node2D
## Fond du niveau : décor assemblé par `Kit`, ou image du premier jeu. Pour ajouter
## une image, compléter PLATES avec la bande de la scène 400 x 700 qu'elle couvre.
## Une image limitée à la scène est prolongée en miroir sur les écrans allongés.

const PLATES := [
	# Images du premier jeu, en attendant leurs décors : horizon ramené à celui de Yard.
	{
		name = "saloon", image = "res://assets/fonds.webp", cell = Rect2(2, 2, 414, 623), top = -4.0, bottom = 696.0,
		sky = Color("a03345"), soil = Color("2c1521"),
	},
	{
		name = "canyon", image = "res://assets/fonds.webp", cell = Rect2(838, 2, 414, 623), top = -3.0, bottom = 697.0,
		sky = Color("9c3a65"), soil = Color("281524"),
	},
	{
		name = "citadelle", image = "res://assets/fonds.webp", cell = Rect2(2, 629, 414, 623), top = -24.0, bottom = 676.0,
		sky = Color("46322d"), soil = Color("261523"),
	},
	{
		name = "relais", image = "res://assets/fonds.webp", cell = Rect2(420, 629, 414, 623), top = -6.0, bottom = 694.0,
		sky = Color("072e35"), soil = Color("1f1420"),
	},
	{
		name = "toit", image = "res://assets/fonds.webp", cell = Rect2(838, 629, 414, 623), top = 11.0, bottom = 711.0,
		sky = Color("331839"), soil = Color("211526"),
	},
]
## Image de chaque niveau de la campagne, -1 si son décor est assemblé.
const CAMPAIGN := [-1, -1, 1, 2, 3, 4]
const LIT_LAYER := 2
const PULSE := 4.0          # secondes par respiration
const SWAP := 5.0      # secondes par visage d\'un hologramme

var index := 0
var _bounds := Vector2(0, 700)
var still := false          # mouvements réduits : rien ne bouge
var _moving: Node2D
var _rails: Array[Polygon2D] = []
var _pulses: Array[Polygon2D] = []
var built: SubViewport      # décor assemblé depuis un fichier, sinon null


func _ready() -> void:
	show_plate(0)


## Montre le décor assemblé `view` et ses éléments animés (`Kit.moving`), ou
## l'image `index` si null.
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
	var plate: Dictionary = PLATES[index]
	if built:
		plate = {top = Kit.TOP, bottom = Kit.BOTTOM, sky = built.get_meta(&"sky"), soil = Color("0d070d")}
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
			var power := lerpf(1.0, quad.get_meta(&"least"), .5 - .5 * cos(clock * TAU / PULSE))
			if quad.has_meta(&"boucle"):
				_show_loop(quad, clock)
			if quad.has_meta(&"faces"):
				power = _show_face(quad, clock) * power
			quad.material.set_shader_parameter(&"power", power)


## Film en boucle d'une pièce du décor (éolienne, feu) : vignettes d'une planche.
func _show_loop(quad: Polygon2D, clock: float) -> void:
	var film: Array = quad.get_meta(&"boucle")
	var i := int(clock * film[3]) % int(film[2])
	quad.material.set_shader_parameter(&"crop",
		Vector4(fmod(i, film[0]) / film[0], floorf(i / film[0]) / film[1], 1.0 / film[0], 1.0 / film[1]))


## Les deux visages d'un hologramme alternent : le premier joue son film en entier, le second
## reste fixe. Le changement est masqué par un bref décrochage de l'image : un seul creux, doux,
## sans clignotement rapide (photosensibilité). Rend l'opacité à appliquer.
func _show_face(quad: Polygon2D, clock: float) -> float:
	var film: Array = quad.get_meta(&"film", [])
	var first: float = film[2] / film[3] if film else SWAP
	var at := fposmod(clock, first + SWAP)
	var moving := at < first
	var since := at if moving else at - first
	var left := (first if moving else SWAP) - since
	var crop := Vector4(0, 0, 1, 1)
	if moving and film:
		var i := mini(int(since * film[3]), int(film[2]) - 1)
		crop = Vector4(fmod(i, film[0]) / film[0], floorf(i / film[0]) / film[1], 1.0 / film[0], 1.0 / film[1])
	quad.material.set_shader_parameter(&"image", quad.get_meta(&"faces")[0 if moving else 1])
	quad.material.set_shader_parameter(&"crop", crop)
	return 1.0 - .7 * maxf(0.0, 1.0 - minf(since, left) / .25)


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
