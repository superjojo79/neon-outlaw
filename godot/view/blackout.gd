class_name Blackout
extends Node2D
## Arc 4 : le secteur sans courant. Un voile posé sur le décor et les personnages ; par-dessus, ce qui
## perce le noir (visières ambre, cœur de Vesper), la place où les ennemis le croient, et les
## transformateurs encore utilisables. Lit le monde à chaque image ; ne le modifie jamais.
## Les balles, anneaux de visée et éclats sont dessinés au-dessus, par Effects.

const NIGHT := Color(.015, .0, .04)
const DEPTH := .76                    # part du décor cachée
const VISOR := Color("ffb03a")
const HEART := Color("76ffd8")        # turquoise : Vesper seulement
const SPARK := Color("ffe14a")
const COLLAR := Color("ff8a1e")
const FREED := Color("d6ff8a")

var _world: World
var _clock := 0.0


func _init() -> void:
	light_mask = 0


func show_world(world: World, clock: float) -> void:
	_world = world
	_clock = clock
	queue_redraw()


func _draw() -> void:
	var world := _world
	if not world or not world.tactic:
		return
	var left := world.dark_left
	if left > 0.0:
		# La lumière clignote en partant et en revenant : le joueur sent le noir finir.
		var gone := Power.DARK - left
		var flicker := 1.0
		if gone < .25:
			flicker = .35 if int(gone * 20.0) % 2 == 1 else gone / .25
		elif left < 1.0:
			flicker = .45 if int(left * 9.0) % 2 == 0 else 1.0
		draw_rect(Rect2(-200, -900, 800, 2400), Color(NIGHT, DEPTH * flicker))
		_believed(world)
		_eyes(world)
		_heart(world)
		var at := Vector2(200.0, Yard.HORIZON - 70.0)
		var words := "SANS COURANT  %d" % ceili(left)
		var size := ThemeDB.fallback_font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
		draw_string(ThemeDB.fallback_font, at - Vector2(size.x / 2.0, 0.0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, VISOR)
		draw_rect(Rect2(at.x - 40.0, at.y + 6.0, 80.0 * left / Power.DARK, 3.0), VISOR)
	_boxes(world)
	_collars(world)


## Le boîtier des Recousus : orange tant qu'il les pilote.
func _collars(world: World) -> void:
	for foe in world.foes:
		if not foe.sewn or foe.hp <= 0.0:
			continue
		var feet := Yard.project(foe.pos).to_vector()
		var metre := Yard.height(feet.y, 1.0)
		var at := feet - Vector2(0.0, metre * 1.45 * (1.0 - .35 * foe.crouch))
		var color := FREED if foe.freed > 0.0 else COLLAR
		var r := maxf(2.0, metre * .1)
		draw_circle(at, r * 2.4, Color(color, .2 + .1 * sin(_clock * 8.0)))
		draw_rect(Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), color)
		if foe.freed > 0.0:
			var size := ThemeDB.fallback_font.get_string_size("LIBÉRÉ", HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
			draw_string(ThemeDB.fallback_font, at - Vector2(size.x / 2.0, metre * .75), "LIBÉRÉ", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, FREED)


func _believed(world: World) -> void:
	var centre := world.dark_mark
	var ring := PackedVector2Array()
	for i in 25:
		ring.append(Yard.project(Skirmish.spot(centre + Vector2.from_angle(i / 24.0 * TAU) * .55)).to_vector())
	for i in range(0, 24, 2):
		draw_line(ring[i], ring[i + 1], Color(VISOR, .55), 1.4, true)


func _eyes(world: World) -> void:
	for foe in world.foes:
		if foe.hp <= 0.0:
			continue
		var feet := Yard.project(foe.pos).to_vector()
		var metre := Yard.height(feet.y, 1.0)
		var tall := float(Yard.TALL[foe.type]) * (1.0 - .4 * foe.crouch)
		var head := feet - Vector2(0.0, metre * tall * .88)
		var gap := maxf(2.2, metre * .09)
		for side: float in [-1.0, 1.0]:
			var eye := head + Vector2(side * gap, 0.0)
			draw_circle(eye, gap * 2.2, Color(VISOR, .18))
			draw_circle(eye, maxf(1.2, gap * .65), VISOR)
		draw_circle(feet - Vector2(0.0, metre * tall * .6), maxf(1.0, gap * .5), Color(VISOR, .7))


func _heart(world: World) -> void:
	var feet := Yard.project(world.hero.pos).to_vector()
	var chest := feet - Vector2(0.0, Yard.height(feet.y, 1.15 * (1.0 - .35 * world.ducked)))
	var beat := .5 + .5 * sin(_clock * 7.0)
	for i in 3:
		draw_circle(chest, 5.0 + 9.0 * i + 2.0 * beat, Color(HEART, .14 / (i + 1.0)))
	draw_circle(chest, 2.4, HEART)


## Dessin provisoire du transformateur (le décor peint viendra avec la Citadelle).
func _boxes(world: World) -> void:
	for c in world.cover:
		if c.sort != Power.SORT or c.hp <= 0.0:
			continue
		var feet := Yard.project(c.pos).to_vector()
		var metre := Yard.height(feet.y, 1.0)
		var mid := feet - Vector2(0.0, Yard.height(feet.y, Power.HEIGHT))
		var k := metre * .24
		var pulse := .5 + .5 * sin(_clock * 4.0 + c.id)
		draw_circle(mid, k * (1.7 + .3 * pulse), Color(SPARK, .16))
		draw_line(feet - Vector2(0.0, metre), mid, Color(.18, .14, .2), maxf(2.0, metre * .09))      # le poteau
		if world.aimed_barrel() == c:
			draw_arc(mid, k * 1.9, 0.0, TAU, 28, SPARK, 2.0, true)
		draw_arc(mid, k * 1.25, 0.0, TAU, 24, Color(SPARK, .8), 1.4, true)
		draw_colored_polygon(PackedVector2Array([mid + Vector2(.15, -1.0) * k, mid + Vector2(-.6, .2) * k,
			mid + Vector2(-.05, .1) * k, mid + Vector2(-.2, 1.0) * k, mid + Vector2(.6, -.25) * k, mid + Vector2(.05, -.15) * k]), SPARK)
