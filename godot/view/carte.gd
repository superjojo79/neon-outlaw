class_name Carte
extends Control
## La carte peinte : le tracé se dévoile arc par arc, chaque lieu est un bouton.

signal picked(id: String)

const PICTURE := preload("res://assets/carte.webp")
const ART := Vector2(756, 1344)      # repère des `spot` de Route
const PIN := 54.0
const TRAIL := Color("231124d0")
const WALKED := Color("2fe0bb")

var _done: Array = []


func _init(done: Array, width: float) -> void:
	_done = done
	custom_minimum_size = Vector2(width, width * ART.y / ART.x)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_PASS
	for spot in Route.PLACES:
		if Route.is_shown(spot.id, done):
			add_child(_pin(spot))


## Point d'un lieu dans ce contrôle.
func at(id: String) -> Vector2:
	return Route.find(id).spot * (size.x / ART.x)


func _draw() -> void:
	draw_texture_rect(PICTURE, Rect2(Vector2.ZERO, size), false)
	for spot in Route.PLACES:
		var from := Route.before(spot.id)
		if from and Route.is_shown(spot.id, _done):
			var walked: bool = spot.id in _done
			draw_dashed_line(at(from), at(spot.id), TRAIL, 7.0, 9.0)
			draw_dashed_line(at(from), at(spot.id), WALKED if walked else Screens.CREAM, 3.0, 9.0)


func _pin(spot: Dictionary) -> Button:
	var button := Button.new()
	button.name = spot.id.replace(".", "_")
	var later: bool = not Route.is_ready(spot.id) and spot.id not in _done
	button.text = "✓" if spot.id in _done and spot.code == "?" else spot.code
	button.tooltip_text = "À venir" if later else spot.title
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.size = Vector2(PIN, PIN)
	button.position = at(spot.id) - button.size / 2.0
	button.disabled = not Route.is_playable(spot.id, _done)
	button.add_theme_font_size_override(&"font_size", 15)
	var fill := Color("211a2bd0")
	var edge := Screens.LINE
	var ink := Screens.MUTED
	if spot.id in _done:
		fill = Color("12463c")
		edge = Screens.TEAL
		ink = Screens.CREAM
	elif not button.disabled:
		fill = Screens.AMBER
		edge = Screens.CREAM
		ink = Color("231124")
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = fill.darkened(.18) if state == &"pressed" else fill
		style.border_color = edge
		style.set_border_width_all(2)
		# Une quête est ronde, un lieu de l'histoire presque carré.
		style.set_corner_radius_all(int(PIN / 2.0) if spot.has("after") else 8)
		button.add_theme_stylebox_override(state, style)
		button.add_theme_color_override("font_%scolor" % ("" if state == &"normal" else state + "_"), ink)
	if later:
		button.modulate.a = .8
	button.pressed.connect(func() -> void: picked.emit(spot.id))
	return button
