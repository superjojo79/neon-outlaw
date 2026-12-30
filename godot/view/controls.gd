class_name Controls
extends Control
## Boutons ronds du Duel, de l'impulsion et de l'arme. Main lit les doigts : un deuxième
## doigt doit pouvoir les toucher pendant que le premier déplace Vesper.

const REACH := 30.0
const DUEL := Color("ffcc66")
const PULSE := Color("76ffd8")
const GUN := Color("ffb0a0")
var _duel := 1.0         # part de recharge, 1 : prêt
var _pulse := 1.0
var _active := 0.0       # part de Duel restante
var _seconds := [0, 0]
## Dessin de chaque arme dans la planche de Vesper.
const GUNS := {&"revolver": "gun", &"dual": "dual_gun_l", &"shotgun": "shot_gun", &"carbine": "carb_gun"}
const SHEET := preload("res://personnages/vesper/pieces.webp")
var _icons := {}
var _weapon := &""
var _carried := []
var _swap := 1.0
var _dry := {}           # armes sans aucune cartouche
var _rounds := ""        # chargeur et réserve, prototype tactique seulement
var hint := Vector3.ZERO  # cible : place à l'écran, puis 1 bonne arme, .5 une autre serait meilleure, -1 mauvaise
var hint_gun := &""
var lens := Vector3.ZERO  # lunette : place à l'écran, ouverture
var lens_word := ""      # résultat du coup, une fois parti
var lens_state := &""     # ce que la croix touche
var _stock := ""
var _gauge := 0.0        # attaque spéciale du prototype
var _few := false        # il en reste peu
var _slow := false       # à vide : rechargement lent
var _risky := false      # recharger encore enrayerait l'arme
var _jam := 0.0          # part d'enrayage restante
var _loading := 0.0

const STICK := 56.0       # rayon du joystick de visée
const DEAD := .28
var stick := false
var finger := -1
var _pull := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var pieces: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://personnages/vesper/pieces.json")).pieces
	for id: StringName in GUNS:
		var box: Array = pieces[GUNS[id]].region
		_icons[id] = Rect2(box[0], box[1], box[2], box[3])


func _spot(which: StringName) -> Vector2:
	if which == &"weapon":
		# Au-dessus de l'onde, sous le pouce ; à gauche quand le joystick prend sa place.
		return Vector2(44.0 if stick else size.x - 44.0, size.y - 134.0)
	if which == &"reload":
		return Vector2(44.0 if stick else size.x - 44.0, size.y - 210.0)
	return Vector2(44.0 if which == &"duel" else size.x - 44.0, size.y - 58.0)


## Bouton sous le doigt, dans le repère de l'écran, sinon vide.
func under(at: Vector2) -> StringName:
	at -= global_position
	for which: StringName in ([&"special"] if _rounds else [&"duel", &"special"]) + ([&"weapon"] if _carried.size() > 1 else []) + ([&"reload"] if _rounds else []):
		if at.distance_to(_spot(which)) < REACH + 8.0:
			return which
	return &""


const FAN := [120.0, 153.0, 187.0, 220.0]    # places de l'éventail, en degrés autour du bouton d'arme
const FAN_FAR := 110.0
const FAN_SIZE := 28.0
const SHORT := {&"revolver": "Revolver", &"dual": "Jumeaux", &"shotgun": "Pompe", &"carbine": "Carabine"}
var fan := false          # éventail ouvert
var fan_over := &""       # arme sous le doigt qui glisse
var fan_best := &""       # arme conseillée
var _open := 0.0
var _rows := {}           # arme : [chargeur, réserve, vide]


func _leaf(i: int) -> Vector2:
	var way := Vector2.from_angle(-deg_to_rad(FAN[i]))
	return _spot(&"weapon") + Vector2(-way.x if stick else way.x, way.y) * FAN_FAR


## Arme de l'éventail sous le doigt, sinon vide.
func leaf(at: Vector2) -> StringName:
	at -= global_position
	var best := &""
	var least := FAN_SIZE + 9.0
	for i in mini(_carried.size(), FAN.size()):
		if at.distance_to(_leaf(i)) < least:
			least = at.distance_to(_leaf(i))
			best = _carried[i]
	return best


## Un trajet qui dépasse l'éventail n'en choisit rien : c'est une esquive.
func beyond(at: Vector2) -> bool:
	return (at - global_position).distance_to(_spot(&"weapon")) > FAN_FAR + FAN_SIZE + 14.0


func _draw_fan() -> void:
	var from := _spot(&"weapon")
	var font := get_theme_default_font()
	for i in mini(_carried.size(), FAN.size()):
		var id: StringName = _carried[i]
		var row: Array = _rows[id]
		var at := from.lerp(_leaf(i), _open)
		var held := id == _weapon
		var over := id == fan_over
		var radius := FAN_SIZE * (1.14 if over else 1.0)
		var tint := Color("ff5a3c") if row[2] else DUEL if id == fan_best else GUN if held else Color(.75, .82, .86)
		draw_circle(at, radius, Color(.22, .2, .16, .95) if over else Color(.05, .07, .11, .92))
		draw_arc(at, radius, 0.0, TAU, 48, Color(tint, 1.0 if over or held or id == fan_best else .55), 3.0 if over or id == fan_best else 1.8, true)
		var box: Rect2 = _icons[id]
		var fit := box.size * (34.0 / maxf(box.size.x, box.size.y))
		for shift: float in ([-6.0, 6.0] if id == &"dual" else [0.0]):
			draw_texture_rect_region(SHEET, Rect2(at - fit / 2.0 + Vector2(shift, -5.0), fit), box, Color(1.35, 1.35, 1.35, .35 if row[2] else 1.0))
		draw_string(font, at + Vector2(-30.0, 22.0), "vide" if row[2] else "%d / %s" % [row[0], row[1]], HORIZONTAL_ALIGNMENT_CENTER, 60.0, 10, tint if row[2] else Color(.93, .9, .82))
		var label: String = SHORT[id]
		# Nom vers l'extérieur de l'éventail : au-dessus de la première arme, à côté des autres.
		var put := at + Vector2(-40.0, -radius - 5.0)
		var side := HORIZONTAL_ALIGNMENT_CENTER
		if i > 0:
			side = HORIZONTAL_ALIGNMENT_LEFT if stick else HORIZONTAL_ALIGNMENT_RIGHT
			put = at + Vector2(radius + 6.0 if stick else -radius - 86.0, 4.0)
		draw_string_outline(font, put, label, side, 80.0, 11, 5, Color(.04, .05, .08))
		draw_string(font, put, label, side, 80.0, 11, tint)
		if id == fan_best and not row[2]:
			for k in 2:
				var top := at + Vector2(radius * .72, -radius * .72 - k * 5.0)
				draw_polyline(PackedVector2Array([top + Vector2(-5, 3), top + Vector2(0, -2), top + Vector2(5, 3)]), DUEL, 2.0, true)


func _centre() -> Vector2:
	return Vector2(size.x - 66.0, size.y - 164.0)


## Prend le joystick si le doigt se pose dessus.
func grab(index: int, at: Vector2) -> bool:
	if not stick or finger >= 0 or (at - global_position).distance_to(_centre()) > STICK + 4.0:
		return false
	finger = index
	pull(at)
	return true


func pull(at: Vector2) -> void:
	_pull = ((at - global_position - _centre()) / STICK).limit_length()


func release() -> void:
	finger = -1
	_pull = Vector2.ZERO


## Direction visée ; NAN au repos, la cible déjà choisie est gardée.
func aim() -> Vector2:
	return _pull if finger >= 0 and _pull.length() >= DEAD else Vector2(NAN, NAN)


func show_state(world: World) -> void:
	_duel = 1.0 - world.duel_cooldown / world.duel_cooldown_max
	_pulse = 1.0 - world.special_cooldown / World.SPECIAL_COOLDOWN
	_active = world.duel_left / world.duel_duration
	_seconds = [ceili(world.duel_cooldown), ceili(world.special_cooldown)]
	_weapon = world.weapon
	_carried = world.carried
	_swap = 1.0 - world.swap_left / World.SWAP
	_rounds = ""
	_gauge = world.finish.gauge
	_loading = 0.0
	if world.tactic:
		var stock: int = world.ammo.stock[_weapon]
		_rounds = str(world.ammo.clip[_weapon])
		for id: StringName in _carried:
			_dry[id] = world.ammo.dry(id)
			_rows[id] = [world.ammo.clip[id], "∞" if world.ammo.stock[id] < 0 else str(world.ammo.stock[id]), _dry[id]]
		_stock = "∞" if stock < 0 else str(stock)
		_loading = world.ammo.left / world.ammo.span
		_few = world.ammo.clip[_weapon] <= world.ammo.size[_weapon] * Skirmish.FEW
		_slow = world.ammo.clip[_weapon] == 0
		_risky = world.ammo.risky(_weapon)
		_jam = clampf((world.ammo.jammed.get(_weapon, -INF) - world.time) / Skirmish.HASTE.jam, 0.0, 1.0)
	_open = move_toward(_open, 1.0 if fan and world.tactic else 0.0, get_process_delta_time() / .09)
	queue_redraw()


## Près de la cible : chevron doré, l'arme convient ; sinon l'arme conseillée, barrée de rouge si celle en main est mauvaise.
func _advice() -> void:
	var at := Vector2(hint.x, hint.y)
	if hint.z >= 1.0:
		# Blanc cerné de noir : le doré se perdait à côté de la cape moutarde.
		for ink: Array in [[Color(.03, .04, .07, .9), 5.5], [Color("fff6dc"), 2.4]]:
			for i in 2:
				draw_polyline(PackedVector2Array([at + Vector2(-6, 4 - i * 6), at + Vector2(0, -2 - i * 6), at + Vector2(6, 4 - i * 6)]), ink[0], ink[1], true)
		return
	var poor := hint.z < 0.0
	var box: Rect2 = _icons[hint_gun]
	var fit := box.size * (26.0 / maxf(box.size.x, box.size.y))
	draw_circle(at, 16.0, Color(.05, .07, .11, .72))
	draw_arc(at, 16.0, 0.0, TAU, 32, Color("ff6a4d") if poor else Color(.75, .82, .86, .55), 2.0 if poor else 1.2, true)
	for shift: float in ([-4.0, 4.0] if hint_gun == &"dual" else [0.0]):
		draw_texture_rect_region(SHEET, Rect2(at - fit / 2.0 + Vector2(shift, 0.0), fit), box, Color(1.5, 1.5, 1.5, 1.0 if poor else .75))


## Verre de la lunette : tout le reste est noir ; la croix rougit sur une tête.
func _lens() -> void:
	var at := Vector2(lens.x, lens.y)
	var radius := lerpf(420.0, 150.0, lens.z)
	draw_arc(at, radius + 700.0, 0.0, TAU, 96, Color(.01, .015, .03, lens.z * .97), 1400.0)
	draw_arc(at, radius, 0.0, TAU, 96, Color(.35, .42, .5, lens.z), 5.0, true)
	draw_arc(at, radius - 5.0, 0.0, TAU, 96, Color(0, 0, 0, .55 * lens.z), 8.0, true)
	var color: Color = {&"head": Color("ff3b30"), &"body": Color("ffb03c"), &"steel": Color("8fa3b8"), &"miss": Color("e8eef2")}.get(lens_state, Color(PULSE, .8))
	for way: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		draw_line(at + way * 10.0, at + way * (radius - 10.0), Color(color, .8 * lens.z), 1.2, true)
		draw_line(at + way * 60.0, at + way * (radius - 10.0), Color(color, .8 * lens.z), 3.0, true)
	draw_circle(at, 2.2, color)
	if lens_word:
		_verdict(at, radius, color)
		return
	draw_arc(at, radius + 9.0, -PI / 2.0, -PI / 2.0 + TAU * _active, 96, Color(DUEL, lens.z), 4.0, true)
	var font := get_theme_default_font()
	var text: String = {&"head": "TÊTE", &"body": "corps", &"steel": "acier"}.get(lens_state, "")
	draw_string(font, at + Vector2(-60.0, radius - 26.0), text, HORIZONTAL_ALIGNMENT_CENTER, 120.0, 15, color)
	var ink := Color(.85, .9, .92, lens.z)
	draw_string(font, at + Vector2(-150.0, radius + 34.0), "Monte jusqu’à la tête, lève le doigt", HORIZONTAL_ALIGNMENT_CENTER, 300.0, 13, ink)
	draw_string(font, at + Vector2(-150.0, radius + 52.0), "Touche : cible suivante", HORIZONTAL_ALIGNMENT_CENTER, 300.0, 13, ink)


## Résultat du coup : la marque de l'impact au centre, et un mot sous le verre.
func _verdict(at: Vector2, radius: float, color: Color) -> void:
	var ink := Color(color, lens.z)
	if lens_state == &"miss":
		draw_arc(at, 9.0, 0.0, TAU, 32, ink, 2.0, true)
	else:
		draw_arc(at, 15.0, 0.0, TAU, 32, ink, 4.0, true)
		for i in 4:
			var way := Vector2.from_angle(PI / 4.0 + i * PI / 2.0)
			draw_line(at + way * 15.0, at + way * 27.0, ink, 4.0, true)
	draw_arc(at, radius + 9.0, 0.0, TAU, 96, ink, 5.0, true)
	draw_string(get_theme_default_font(), at + Vector2(-200.0, radius + 46.0), lens_word, HORIZONTAL_ALIGNMENT_CENTER, 400.0, 22, ink)


func _draw() -> void:
	if lens.z > 0.0:
		_lens()
		return
	if hint.z != 0.0:
		_advice()
	if _rounds:
		# Prototype : un seul bouton, son nom suit l'arme en main ; il bat quand il est prêt.
		var made := _weapon in Finisher.MADE
		var beat := REACH + 4.0 + 3.0 * sin(Time.get_ticks_msec() * .008)
		if _gauge >= 1.0 and made:
			draw_arc(_spot(&"special"), beat, 0.0, TAU, 48, Color(DUEL, .7), 2.0, true)
		_button(_spot(&"special"), Finisher.NAMES[_weapon] if made else "BIENTÔT", DUEL if made else Color(.6, .62, .68), _active if _active > 0.0 else _gauge, _active > 0.0, int(_gauge * 100.0))
	else:
		_button(_spot(&"duel"), "DUEL", DUEL, _active if _active > 0.0 else _duel, _active > 0.0, _seconds[0])
		_button(_spot(&"special"), "ONDE", PULSE, _pulse, false, _seconds[1])
	if _carried.size() > 1:
		_arsenal(_spot(&"weapon"))
	if _rounds:
		_magazine(_spot(&"reload"))
	if stick:
		draw_circle(_centre(), STICK, Color(.06, .08, .12, .38))
		draw_arc(_centre(), STICK, 0.0, TAU, 48, Color(PULSE, .45), 2.0, true)
		draw_circle(_centre() + _pull * (STICK - 20.0), 20.0, Color(PULSE, .75 if finger >= 0 else .4))
	if _open > 0.0 and _rows:
		_draw_fan()


## Bouton Recharger : balles du chargeur en grand, réserve dessous. Il rougit quand elles manquent.
func _magazine(at: Vector2) -> void:
	var beat := .5 + .5 * sin(Time.get_ticks_msec() * .012)
	var color := Color("ff5a3c") if _slow or _jam > 0.0 or _risky else Color("ffb03c") if _few else Color("e8e2d0")
	draw_circle(at, REACH, Color(.06, .08, .12, .62).lerp(Color(.5, .12, .05, .75), beat * .7 if _few and _loading <= 0.0 else 0.0))
	draw_arc(at, REACH, 0.0, TAU, 48, Color(color, .3 if _loading > 0.0 else .9), 2.0, true)
	if _loading > 0.0 or _jam > 0.0:
		draw_arc(at, REACH, -PI / 2.0, -PI / 2.0 + TAU * (1.0 - maxf(_loading, _jam)), 48, color, 4.0, true)
	var font := get_theme_default_font()
	draw_string(font, at + Vector2(-REACH, 4.0), "×" if _jam > 0.0 else "…" if _loading > 0.0 else _rounds, HORIZONTAL_ALIGNMENT_CENTER, REACH * 2.0, 21, color)
	draw_string(font, at + Vector2(-REACH, 17.0), _stock, HORIZONTAL_ALIGNMENT_CENTER, REACH * 2.0, 10, Color(color, .8))
	var label := "ENRAYÉE" if _jam > 0.0 else "TROP TÔT !" if _risky else "RECHARGER"
	draw_string_outline(font, at + Vector2(-50.0, -REACH - 6.0), label, HORIZONTAL_ALIGNMENT_CENTER, 100.0, 9, 4, Color(.04, .05, .08))
	draw_string(font, at + Vector2(-50.0, -REACH - 6.0), label, HORIZONTAL_ALIGNMENT_CENTER, 100.0, 9, color)


## L'arme en main, et un point par arme emportée.
func _arsenal(at: Vector2) -> void:
	draw_circle(at, REACH, Color(.06, .08, .12, .62))
	draw_arc(at, REACH, 0.0, TAU, 48, Color(GUN, .25), 2.0, true)
	draw_arc(at, REACH, -PI / 2.0, -PI / 2.0 + TAU * clampf(_swap, 0.0, 1.0), 48, Color(GUN, 1.0 if _swap >= 1.0 else .6), 3.0, true)
	var box: Rect2 = _icons[_weapon]
	var fit := box.size * (40.0 / maxf(box.size.x, box.size.y))
	for shift: float in ([-8.0, 8.0] if _weapon == &"dual" else [0.0]):
		draw_texture_rect_region(SHEET, Rect2(at - fit / 2.0 + Vector2(shift, -4.0), fit), box, Color(1.35, 1.35, 1.35, 1.0 if _swap >= 1.0 else .5))
	for i in _carried.size():
		draw_circle(at + Vector2((i - (_carried.size() - 1) / 2.0) * 7.0, 22.0), 2.2, Color("ff5a3c") if _rounds and _dry.get(_carried[i], false) else Color(GUN, 1.0 if _carried[i] == _weapon else .3))


func _button(at: Vector2, label: String, color: Color, part: float, active: bool, left: int) -> void:
	var done := part >= 1.0
	draw_circle(at, REACH, Color(.06, .08, .12, .62))
	draw_arc(at, REACH, 0.0, TAU, 48, Color(color, .25), 2.0, true)
	draw_arc(at, REACH, -PI / 2.0, -PI / 2.0 + TAU * clampf(part, 0.0, 1.0), 48, Color(color, 1.0 if done or active else .6), 3.0, true)
	var font := get_theme_default_font()
	var text := label if done or active else str(left)
	var points := (10 if label.length() > 5 else 12) if done or active else 16
	var span := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points)
	draw_string(font, at + Vector2(-span.x / 2.0, points * .36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, color if done or active else Color(.8, .85, .85, .8))
