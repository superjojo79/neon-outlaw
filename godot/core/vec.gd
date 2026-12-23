class_name Vec
extends RefCounted
## Point en double précision. Vector2 est en simple précision et ferait
## diverger la simulation de la version TypeScript.

var x: float
var y: float


func _init(px := 0.0, py := 0.0) -> void:
	x = px
	y = py


func copy() -> Vec:
	return Vec.new(x, y)


func to_vector() -> Vector2:
	return Vector2(x, y)


static func span(dx: float, dy: float) -> float:
	return sqrt(dx * dx + dy * dy)


static func overlap(a: Vec, ra: float, b: Vec, rb: float) -> bool:
	var dx := a.x - b.x
	var dy := a.y - b.y
	var r := ra + rb
	return dx * dx + dy * dy <= r * r
