class_name Blackout
extends Node2D
## Arc 4 : le secteur sans courant. Un voile posé sur le décor et les personnages ; par-dessus, ce qui
## perce le noir (visières ambre, cœur de Vesper), la place où les ennemis le croient, et les
## transformateurs encore utilisables. Lit le monde à chaque image ; ne le modifie jamais.
## Les balles, anneaux de visée et éclats sont dessinés au-dessus, par Effects.

const NIGHT := Color(.015, .0, .04)
const DEPTH := .76                    # part du décor cachée
const CLEAR := .52                    # réglage « Noir clair », pour un écran au soleil
static var clear := false
const VISOR := Color("ffb03a")
const HEART := Color("76ffd8")        # turquoise : Vesper seulement
const SPARK := Color("ffe14a")
## Sorte à pointe plutôt qu’à anneau : hauteur de la pointe, en mètres.
const MARKED := {Water.SORT: 3.5, Baron.CELL: 2.5}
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
	var remparts: bool = world.config.get("place", "") == "4.1"
	if left > 0.0:
		# La lumière clignote en partant et en revenant : le joueur sent le noir finir.
		var gone := Power.DARK - left
		var flicker := 1.0
		if gone < .25:
			flicker = .35 if int(gone * 20.0) % 2 == 1 else gone / .25
		elif left < 1.0:
			flicker = .45 if int(left * 9.0) % 2 == 0 else 1.0
		draw_rect(Rect2(-200, -900, 800, 2400), Color(NIGHT, (CLEAR if clear else DEPTH) * flicker))
		_believed(world)
		_eyes(world)
		_heart(world)
		var at := Vector2(200.0, Yard.HORIZON - 70.0)
		var words := "SANS COURANT  %d" % ceili(left)
		if remparts and gone < 2.5:
			words = "BOUGE ! Ils visent ton ancienne position · %d" % ceili(left)
		var size := ThemeDB.fallback_font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
		draw_string(ThemeDB.fallback_font, at - Vector2(size.x / 2.0, 0.0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, VISOR)
		draw_rect(Rect2(at.x - 40.0, at.y + 6.0, 80.0 * left / Power.DARK, 3.0), VISOR)
	elif remparts and world.wave == 1 and world.dark_mark == Vector2.ZERO and world.foes.size() >= 2 and not world.aimed_barrel():
		var words := "Touche un cercle jaune pour couper le courant"
		draw_string(ThemeDB.fallback_font, Vector2(12, Yard.HORIZON - 70.0), words, HORIZONTAL_ALIGNMENT_CENTER, 376, 14, SPARK)
	_boxes(world)
	_collars(world)
	_duel(world)


const GLASS := Color("d9e2ea")
const DANGER := Color("ff4a3d")
const ARM := preload("res://personnages/sloane/bras.webp")
const WORDS := {&"revolver": "REVOLVER", &"shotgun": "POMPE", &"carbine": "CARABINE", &"dual": "DEUX ARMES",
	Sloane.ROLL: "ROULADE", Sloane.SPECIAL: "SPÉCIAL"}


## Le duel contre Sloane : sa vitre, les bras qui frappent, ce que sa console coupe, son coup au contact.
func _duel(world: World) -> void:
	for foe in world.foes:
		if foe.type != Sloane.TYPE or foe.hp <= 0.0 or not foe.mind is Sloane.Mind:
			continue
		var mind: Sloane.Mind = foe.mind
		if Sloane.shielded(world, foe):
			_glass(foe)
		for strike: Dictionary in mind.strikes:
			var part := 1.0 - clampf(float(strike.left) / float(Sloane.ARM.lead), 0.0, 1.0)
			_target(strike.at, Sloane.ARM.radius, part)
			# Le bras descend du rail et touche le sol quand le cercle est plein.
			var spot := Yard.project(Skirmish.spot(strike.at)).to_vector()
			var tall := Yard.height(spot.y, 2.3)
			var wide := tall * ARM.get_width() / ARM.get_height()
			var drop := smoothstep(.55, 1.0, part)
			draw_texture_rect(ARM, Rect2(spot.x - wide / 2.0, spot.y - tall - Yard.height(spot.y, 2.2) * (1.0 - drop), wide, tall), false, Color(1, 1, 1, .5 + .5 * part))
		if mind.broken and mind.state == &"aim":
			_target(mind.punch_at, Sloane.PUNCH.radius, 1.0 - clampf(foe.telegraph / float(Sloane.PUNCH.lead), 0.0, 1.0))
		if not mind.broken and not Power.dark(world) and mind.lock_state != &"rest":
			var warn := mind.lock_state == &"warn"
			if not warn or int(_clock * 6.0) % 2 == 0:
				var agree := "E" if mind.choice in [&"carbine", Sloane.ROLL] else "ES" if mind.choice == &"dual" else ""
				var words := "%s %s%s" % [WORDS.get(mind.choice, ""), "BIENTÔT COUPÉ" if warn else "COUPÉ", agree]
				var size := ThemeDB.fallback_font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
				var at := Vector2(200.0 - size.x / 2.0, Yard.HORIZON - 46.0)
				draw_rect(Rect2(at - Vector2(8.0, 15.0), size + Vector2(16.0, 4.0)), Color(NIGHT, .8))
				draw_string(ThemeDB.fallback_font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, VISOR if warn else DANGER)


func _glass(foe: Body.Foe) -> void:
	var feet := Yard.project(foe.pos).to_vector() + Vector2(0.0, 4.0)
	var metre := Yard.height(feet.y, 1.0)
	var pane := Rect2(feet.x - metre * 1.5, feet.y - metre * 2.6, metre * 3.0, metre * 2.6)
	draw_rect(pane, Color(GLASS, .14))
	draw_rect(pane, Color(GLASS, .7), false, 1.5)
	for i in 2:
		var x := pane.position.x + pane.size.x * (.18 + .1 * i)
		draw_line(Vector2(x, pane.position.y + pane.size.y * .12), Vector2(x - pane.size.x * .08, pane.position.y + pane.size.y * .6), Color(GLASS, .45), 1.6, true)


## Cercle au sol : il se remplit jusqu'à la frappe.
func _target(centre: Vector2, radius: float, part: float) -> void:
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in 28:
		var way := Vector2.from_angle(i / 28.0 * TAU)
		outer.append(Yard.project(Skirmish.spot(centre + way * radius)).to_vector())
		inner.append(Yard.project(Skirmish.spot(centre + way * radius * maxf(.05, part))).to_vector())
	draw_colored_polygon(inner, Color(DANGER, .3))
	outer.append(outer[0])
	draw_polyline(outer, Color(DANGER, .9), 1.6, true)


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


## Ce qui se touche : un anneau qui bat sur chaque boîtier encore sous tension.
func _boxes(world: World) -> void:
	for c in world.cover:
		if c.sort not in Power.PERCHED or c.hp <= 0.0 or c.sort == Baron.VALVE and not Baron.valve_live(world):
			continue
		var feet := Yard.project(c.pos).to_vector()
		var metre := Yard.height(feet.y, 1.0)
		var mid := feet - Vector2(0.0, Yard.height(feet.y, Power.HEIGHT))
		var k := metre * .24
		var pulse := .5 + .5 * sin(_clock * 4.0 + c.id)
		if c.sort in MARKED:
			# Cuves et batteries se serrent : un anneau sur chacune les cachait, une pointe au-dessus suffit.
			var tip := feet - Vector2(0.0, Yard.height(feet.y, MARKED[c.sort] + .08 * pulse))
			var w := metre * .2
			var mark := PackedVector2Array([tip + Vector2(-w, -w), tip, tip + Vector2(w, -w)])
			draw_polyline(mark, Color(SPARK, .9), 2.0, true)
			if world.aimed_barrel() == c:
				draw_arc(tip - Vector2(0.0, w * .5), w * 1.7, 0.0, TAU, 28, SPARK, 2.0, true)
			continue
		draw_circle(mid, k * (1.7 + .3 * pulse), Color(SPARK, .1))
		draw_arc(mid, k * (1.6 + .2 * pulse), 0.0, TAU, 24, Color(SPARK, .55), 1.2, true)
		if world.aimed_barrel() == c:
			draw_arc(mid, k * 2.3, 0.0, TAU, 28, SPARK, 2.0, true)
