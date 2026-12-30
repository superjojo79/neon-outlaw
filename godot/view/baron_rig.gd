class_name BaronRig
extends Walker
## Le Baron à l'écran : des jambes articulées dont les pieds tiennent le sol (la marche de Walker), et
## un haut du corps par posture, mû par le code. Chaque attaque a sa préparation et son coup, chaque
## posture s'enchaîne en fondu, il tombe du ciel à l'entrée et s'affaisse à la fin.

const PLANCHE := preload("res://personnages/baron/rig.webp")
const ENTRY := .75           # secondes de chute à l'entrée
const BLEND := .14           # fondu d'une posture à la suivante
const WAIST := Vector2(500, 530)

var shot := -9.0             # horloge du dernier départ de salve, de frappe, de coup
var slammed := -9.0
var punched := -9.0
var closing := -9.0          # horloge où il a commencé à fermer la vanne
var toward := Vector2.ZERO   # écran : où part le coup au contact
var thud := false            # il vient de toucher le sol : la scène y met la poussière
var burst := false           # l'armure vient d'éclater

var _torso: Sprite2D
var _ghost: Sprite2D
var _pose := &""
var _since := -9.0
var _fell := false
var _bare := false
var _chest := {}             # la dernière façon de poser le haut, pour le fondu et la chute


func raise(type: StringName) -> Walker:
	_type = type
	_gait = {metre = 1000.0 / float(Yard.TALL[type]), step = .72, duty = .63, low = .045, bob = .05,
		lift = .2, swing = 0.0, sway = .08, roll = .035, sole = 1000.0, near = 1.0, side = .55}
	_joints = BaronCuts.JOINTS
	_cuts = BaronCuts.PARTS
	_grain = 1000.0 / 512.0
	_sole = 1000.0
	_look = &"arme"
	_shade()
	paint.shader = SHADER
	var canvas := CanvasTexture.new()
	canvas.diffuse_texture = PLANCHE
	for part: String in ["thigh_l", "shin_l", "foot_l", "thigh_r", "shin_r", "foot_r", "ghost", "torso"]:
		var sprite := Sprite2D.new()
		sprite.texture = canvas
		sprite.centered = false
		sprite.region_enabled = true
		sprite.material = paint
		add_child(sprite)
		if part == "torso":
			_torso = sprite
		elif part == "ghost":
			_ghost = sprite
		else:
			_parts[part] = sprite
	_legs(&"arme")
	return self


func _legs(outfit: StringName) -> void:
	_look = outfit
	for part: String in _parts:
		_parts[part].region_rect = _cuts[StringName("%s/%s" % [outfit, part])][0]


func draw(foe: Body.Foe, alpha: float, now: float, clock: float) -> void:
	var mind := Baron.mind_of(foe)
	var wind := clampf(1.0 - foe.telegraph / 1.2, 0.0, 1.0) if foe.telegraph > 0.0 else 0.0
	var since := clock - shot
	# Pendant qu'il ferme la vanne il a encore son armure : elle éclate ensuite.
	var turning := clock - closing < 1.3
	var stance := &"armure" if mind.phase == 1 else &"ferme" if mind.phase == 2 else &"nu"
	var crouch := .004 * sin(clock * 2.2)
	var lean_by := 0.0       # inclinaison du buste
	var shift := Vector2.ZERO    # buste, en hauteurs du Baron
	var squeeze := Vector2.ONE
	var leap := Vector2.ZERO     # tout le corps, pieds compris
	var bare := mind.phase == 3
	if turning:
		stance = &"vanne"
		bare = false
		lean_by = sin(clock * 10.0) * .09
		shift.x = sin(clock * 10.0) * .025
		crouch = .22 + .05 * sin(clock * 20.0)
	elif (mind.action == &"salvo" or since < .35) and mind.phase < 3:
		stance = &"vise"
		lean_by = -.07 * wind
		crouch = .14 * wind
		if since < .35:
			var kick := 1.0 - since / .35
			shift.y = -.035 * kick
			squeeze.y = 1.0 - .06 * kick
			lean_by = -.1 * kick
	elif mind.action == &"slam":
		stance = &"frappe"
		# Il se hisse sur la pointe des pieds, les poings au plus haut.
		crouch = .2 * (1.0 - wind) - .1 * wind
		squeeze.y = 1.0 + .08 * wind
		shift.x = .006 * sin(clock * 45.0) * wind
	elif clock - slammed < .5:
		stance = &"frappe"
		var hit := 1.0 - (clock - slammed) / .5
		crouch = .75 * hit
		squeeze = Vector2(1.0 + .08 * hit, 1.0 - .18 * hit)
	elif mind.action in [&"reach", &"pull"]:
		stance = &"tend"
		var tugging := mind.action == &"pull"
		lean_by = sin(clock * 38.0) * (.016 if tugging else .006) + (-.08 if tugging else .05 * wind)
		crouch = .24 if tugging else .12 * wind
		squeeze = Vector2.ONE * (1.05 if tugging else 1.0 + .04 * wind)
	elif mind.action == &"aim":
		# Il s'arme : ramassé sur ses jambes, le buste en arrière.
		crouch = .5 * wind
		lean_by = -.14 * wind
	elif mind.action == &"dazed":
		crouch = .35
		lean_by = sin(clock * 3.0) * .13
		shift.x = sin(clock * 3.0) * .02
	elif mind.action == &"walk":
		lean_by = _heading.x * .09 * pace
		squeeze.y = 1.0 - .012 * pace
	var lunge := clock - punched
	if lunge >= 0.0 and lunge < .42:
		var reach := sin(PI * lunge / .42)
		leap = (toward - position) * .6 * reach - Vector2(0.0, Yard.height(position.y, .35) * reach)
		squeeze = Vector2.ONE * (1.0 + .14 * reach)
		lean_by = .22 * reach
		crouch = .3
	# L'entrée : il tombe, plie sous le choc, se redresse.
	if foe.age < ENTRY + .45:
		if foe.age < ENTRY:
			var down := foe.age / ENTRY
			leap.y -= Yard.height(position.y, 5.0) * (1.0 - down * down)
			crouch = -.06
			squeeze = Vector2(.94, 1.08)
		else:
			if not _fell:
				thud = true
			crouch = .8 * (1.0 - (foe.age - ENTRY) / .45)
	_fell = foe.age >= ENTRY
	if bare != _bare:
		_bare = bare
		burst = bare
		_legs(&"nu" if bare else &"arme")
	modulate.a = clampf(foe.age / .2, 0.0, 1.0)
	_wear(stance, clock)
	_chest = {lean = lean_by, shift = shift, squash = squeeze, clock = clock}
	draw_walk(alpha, clock, crouch, maxf(0.0, 1.0 - (now - foe.hurt_at) / .15), foe.impact_side, false)
	position += leap
	shadow.position = -leap
	paint.set_shader_parameter(&"flash", .32 * maxf(0.0, 1.0 - (now - foe.hurt_at) / .15))
	ground(Yard.height(position.y - leap.y, 1.3))


func _wear(stance: StringName, clock: float) -> void:
	if stance == _pose:
		return
	if _pose != &"":
		_ghost.region_rect = _torso.region_rect
		_ghost.set_meta(&"pose", _pose)
		_since = clock
	_pose = stance
	_torso.region_rect = _cuts[StringName("%s/torso" % stance)][0]


## Le haut du corps, assis sur le bassin : il suit l'appui et le rebond de la marche.
func _draw_top(spot: Vector2, sway: float, drop: float, roll: float, beat: float, k: float, clock: float, _firing: bool) -> void:
	var late := roll + float(_gait.roll) * .5 * sin(beat - .7) * pace + float(_chest.lean)
	var tall := float(Yard.TALL[_type])
	var shift: Vector2 = _chest.shift
	var squeeze: Vector2 = _chest.squash
	var seat := _see(spot.x + sway + shift.x * tall, spot.y, (_sole - WAIST.y) / float(_gait.metre) - drop + shift.y * tall)
	var across := Vector2.from_angle(late) * k * squeeze.x
	var down := Vector2.from_angle(late + PI / 2.0) * k * squeeze.y
	_place(_torso, _pose, seat, across, down)
	var fade := 1.0 - (clock - _since) / BLEND
	_ghost.visible = fade > 0.0 and _ghost.has_meta(&"pose")
	if _ghost.visible:
		_ghost.self_modulate.a = fade
		_place(_ghost, _ghost.get_meta(&"pose"), seat, across, down)


func _place(sprite: Sprite2D, stance: StringName, at: Vector2, across: Vector2, down: Vector2) -> void:
	var corner: Vector2 = _cuts[StringName("%s/torso" % stance)][1] - WAIST
	sprite.transform = Transform2D(across * _grain, down * _grain, at + across * corner.x + down * corner.y)


## La fin : les genoux lâchent, le buste bascule, puis il s'efface.
func collapse() -> void:
	_ghost.visible = false
	_pose = &"nu" if _bare else _pose
	_torso.region_rect = _cuts[StringName("%s/torso" % _pose)][0]
	var clock: float = _chest.get("clock", 0.0)
	var fall := create_tween()
	fall.tween_method(func(t: float) -> void:
		var jolt := sin(t * 40.0) * .05 * (1.0 - t)
		_chest = {lean = jolt + .5 * t * t, shift = Vector2(.06 * t * t, -.1 * t * t * t), squash = Vector2(1.0, 1.0 - .1 * t), clock = clock + 9.0}
		draw_walk(1.0, clock, 1.25 * sqrt(t), 0.0, 0.0, false)
		ground(Yard.height(position.y, 1.3 + .6 * t))
		paint.set_shader_parameter(&"flash", .45 * absf(sin(t * 22.0)) * (1.0 - t)), 0.0, 1.0, 1.3)
	fall.tween_property(self, "modulate:a", 0.0, .7).set_delay(.5)
