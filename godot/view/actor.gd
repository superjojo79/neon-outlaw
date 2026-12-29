class_name Actor
extends Node2D
## Personnage ou caisse. L'origine du nœud est au contact du sol, pour le tri.

const SHADER := preload("res://view/actor.gdshader")
const TEAL := Color("72ffe4")
const EMBER := Color("ffab77")

## Créés seulement par `setup()` ou `_shade()` : un personnage qui ne s'en sert pas
## (Gunman, Cart) n'en laisse aucun derrière lui à sa destruction.
var body: Sprite2D
var shadow: Sprite2D
var paint := ShaderMaterial.new()
var from := Vector2.ZERO
var to := Vector2.ZERO
var born := 0.0
var walked := 0.0      # mètres au sol
var pace := 0.0        # 0 à l'arrêt, 1 en marche
var place: Vec
var lean := 0.0
var _columns := 4
var _rows := 4


func setup(sheet: Texture2D, normal: Texture2D, columns := 4, rows := 4) -> Actor:
	_columns = columns
	_rows = rows
	_shade()
	var canvas := CanvasTexture.new()
	canvas.diffuse_texture = sheet
	canvas.normal_texture = normal
	body = Sprite2D.new()
	body.texture = canvas
	body.region_enabled = true
	paint.shader = SHADER
	body.material = paint
	add_child(body)
	return self


## Ombre portée au sol, commune aux dessins et au marcheur.
func _shade() -> void:
	shadow = Sprite2D.new()
	shadow.texture = Glow.spot(1.1)
	shadow.modulate = Color(.02, .01, .04, .8)
	shadow.light_mask = 0
	add_child(shadow)


## Case de la planche, largeur à l'écran et hauteur des pieds dans la case.
func pose(frame: int, width: float, feet: float) -> void:
	var size := body.texture.get_size() / Vector2(_columns, _rows)
	@warning_ignore("integer_division")
	var corner := Vector2(frame % _columns, frame / _columns)
	body.region_rect = Rect2(corner * size, size)
	paint.set_shader_parameter(&"cell", Vector4(corner.x / _columns, corner.y / _rows, 1.0 / _columns, 1.0 / _rows))
	var k := width / size.x
	body.scale = Vector2(k, k)
	body.position.y = -feet * width


## Penche ou tasse la silhouette autour de ses appuis, sans déplacer le sol.
func squash(amount: float, tilt: float) -> void:
	body.scale.y *= amount
	body.position.y *= amount
	body.skew = tilt
	body.position.x = -tan(tilt) * body.position.y


func ground(width: float, flatness := .32) -> void:
	shadow.scale = Vector2(width, width * flatness) / 64.0
