class_name Controls
extends Control
## Boutons ronds du Duel et de l'impulsion. Main lit les doigts : un deuxième
## doigt doit pouvoir les toucher pendant que le premier déplace Vesper.

const REACH := 30.0
const DUEL := Color("ffcc66")
const PULSE := Color("76ffd8")
var _duel := 1.0         # part de recharge, 1 : prêt
var _pulse := 1.0
var _active := 0.0       # part de Duel restante
var _seconds := [0, 0]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _spot(which: StringName) -> Vector2:
	return Vector2(44.0 if which == &"duel" else size.x - 44.0, size.y - 58.0)


## Bouton sous le doigt, dans le repère de l'écran, sinon vide.
func under(at: Vector2) -> StringName:
	at -= global_position
	for which: StringName in [&"duel", &"special"]:
		if at.distance_to(_spot(which)) < REACH + 8.0:
			return which
	return &""


func show_state(world: World) -> void:
	_duel = 1.0 - world.duel_cooldown / world.duel_cooldown_max
	_pulse = 1.0 - world.special_cooldown / World.SPECIAL_COOLDOWN
	_active = world.duel_left / world.duel_duration
	_seconds = [ceili(world.duel_cooldown), ceili(world.special_cooldown)]
	queue_redraw()


func _draw() -> void:
	_button(_spot(&"duel"), "DUEL", DUEL, _active if _active > 0.0 else _duel, _active > 0.0, _seconds[0])
	_button(_spot(&"special"), "ONDE", PULSE, _pulse, false, _seconds[1])


func _button(at: Vector2, label: String, color: Color, part: float, active: bool, left: int) -> void:
	var ready := part >= 1.0
	draw_circle(at, REACH, Color(.06, .08, .12, .62))
	draw_arc(at, REACH, 0.0, TAU, 48, Color(color, .25), 2.0, true)
	draw_arc(at, REACH, -PI / 2.0, -PI / 2.0 + TAU * clampf(part, 0.0, 1.0), 48, Color(color, 1.0 if ready or active else .6), 3.0, true)
	var font := get_theme_default_font()
	var text := label if ready or active else str(left)
	var points := 12 if ready or active else 16
	var span := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points)
	draw_string(font, at + Vector2(-span.x / 2.0, points * .36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, color if ready or active else Color(.8, .85, .85, .8))
