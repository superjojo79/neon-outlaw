class_name Walker
extends Actor
## Marcheur articulé : bandit, robot, enforcer, marshal ou Baron. Tout se calcule en mètres : `x` en travers, `z` vers
## l'avant, `h` en hauteur. Un pied posé garde sa place au sol jusqu'à son lever,
## le genou s'en déduit, puis la perspective de la gare projette le tout.

const SHEET := preload("res://assets/marcheurs.webp")
const SHEET_N := preload("res://assets/marcheurs_n.webp")
const GIANTS := preload("res://assets/colosses.webp")
const GIANTS_N := preload("res://assets/colosses_n.webp")
## step : longueur d'un pas. duty : part du cycle où un pied porte. low : flexion
## en marche. bob : débattement du bassin. lift : levée du pied. swing : bras.
## near : écart des pieds, en part du dessin. sole : bas des semelles. flap : manteau.
## side : longueur du pas de côté, en part du pas vers l'avant.
const GAITS := {
	&"robot": {metre = 429.0, step = .95, duty = .54, low = .10, bob = .045, lift = .15, swing = .38, sway = .07, roll = .05, elbow = .45},
	&"bandit": {metre = 523.0, step = 1.3, duty = .36, low = .10, bob = .045, lift = .24, swing = .75, sway = .025, roll = .035, elbow = .7, near = .6},
	&"enforcer": {metre = 438.6, step = .92, duty = .54, low = .09, bob = .04, lift = .15, swing = .42, sway = .05, roll = .035, elbow = .5, near = .85, sole = 963.0, aside = -25.0, side = .5},
	&"marshal": {metre = 463.8, step = .92, duty = .52, low = .09, bob = .04, lift = .16, swing = .0, sway = .045, roll = .03, elbow = .0, near = .9, sole = 975.0, flap = .5, side = .5},
	&"boss": {metre = 407.1, step = 1.0, duty = .54, low = .09, bob = .045, lift = .16, swing = .34, sway = .05, roll = .035, elbow = .4, near = 1.0, sole = 978.0, flap = .5, side = .5},
}
## Articulations au repos, en millièmes de case.
const JOINTS := {
	&"robot": {hip = [Vector2(395, 520), Vector2(605, 520)], knee = [Vector2(355, 665), Vector2(645, 675)],
		ankle = [Vector2(320, 870), Vector2(670, 870)], shoulder = [Vector2(255, 235), Vector2(750, 240)],
		elbow = [Vector2(215, 410), Vector2(785, 430)], hand = [Vector2(175, 640), Vector2(830, 650)], neck = Vector2(507, 205), waist = Vector2(505, 470)},
	&"bandit": {hip = [Vector2(445, 510), Vector2(565, 510)], knee = [Vector2(400, 695), Vector2(597, 695)],
		ankle = [Vector2(355, 885), Vector2(610, 885)], shoulder = [], elbow = [Vector2(305, 395), Vector2(665, 415)],
		hand = [Vector2(260, 600), Vector2(675, 580)], neck = Vector2(610, 200), waist = Vector2(510, 450)},
	&"enforcer": {hip = [Vector2(395, 500), Vector2(625, 500)], knee = [Vector2(355, 655), Vector2(665, 655)],
		ankle = [Vector2(318, 872), Vector2(702, 872)], shoulder = [], elbow = [Vector2(215, 350)], hand = [Vector2(172, 600)], waist = Vector2(500, 440)},
	&"marshal": {hip = [Vector2(400, 550), Vector2(608, 550)], knee = [Vector2(378, 742), Vector2(604, 735)],
		ankle = [Vector2(368, 890), Vector2(602, 886)], shoulder = [], elbow = [], hand = [], waist = Vector2(500, 500)},
	&"boss": {hip = [Vector2(455, 505), Vector2(555, 505)], knee = [Vector2(450, 712), Vector2(560, 712)],
		ankle = [Vector2(424, 882), Vector2(586, 882)], shoulder = [], elbow = [Vector2(185, 385), Vector2(815, 385)],
		hand = [Vector2(165, 610), Vector2(835, 610)], waist = Vector2(505, 460)},
}
const ORDER := {
	&"robot": ["thigh_l", "shin_l", "foot_l", "thigh_r", "shin_r", "foot_r", "pelvis", "upper_l", "upper_r", "torso", "head", "fore_l", "fore_r", "fire"],
	&"bandit": ["cape", "fire_cape", "scarf", "thigh_l", "shin_l", "foot_l", "thigh_r", "shin_r", "foot_r", "torso", "fore_l", "fore_r", "fire"],
	&"enforcer": ["pelvis", "thigh_l", "shin_l", "foot_l", "thigh_r", "shin_r", "foot_r", "torso", "fore_l", "fire"],
	&"marshal": ["cape", "pelvis", "thigh_l", "shin_l", "foot_l", "thigh_r", "shin_r", "foot_r", "torso"],
	&"boss": ["cape", "thigh_l", "shin_l", "foot_l", "thigh_r", "shin_r", "foot_r", "skirt", "torso", "fore_l", "fore_r"],
}

## Pieds : [abscisse, avancée, hauteur], au pas précédent et au dernier.
var feet_from := [Vector3.ZERO, Vector3.ZERO]
var feet_to := [Vector3.ZERO, Vector3.ZERO]
var planted := [true, true]
var landed := -1
var _type: StringName
var _look: StringName      # planche : le type, ou la phase du Baron
var _sole := 962.0
var _cuts := Cuts.PARTS
var _grain := 1000.0 / Cuts.CELL
var _gait: Dictionary
var _joints: Dictionary
var _parts := {}
var _spot_from := Vector2.ZERO
var _spot_to := Vector2.ZERO
var _phase_from := 0.0
var _phase_to := 0.0
var _heading := Vector2(0, 1)
var _lifted := [Vector2.ZERO, Vector2.ZERO]


func raise(type: StringName) -> Walker:
	_type = type
	_gait = GAITS[type]
	_joints = JOINTS[type]
	_look = type
	_sole = _gait.get("sole", 962.0)
	var giant := type not in [&"bandit", &"robot"]
	if giant:
		_cuts = Cuts.GIANTS
		_grain = 1000.0 / Cuts.GIANT_CELL
	shadow.texture = Glow.spot(1.1)
	shadow.modulate = Color(.02, .01, .04, .8)
	shadow.light_mask = 0
	add_child(shadow)
	paint.shader = SHADER
	var canvas := CanvasTexture.new()
	canvas.diffuse_texture = GIANTS if giant else SHEET
	canvas.normal_texture = GIANTS_N if giant else SHEET_N
	for part: String in ORDER[type]:
		var sprite := Sprite2D.new()
		sprite.texture = canvas
		sprite.centered = false
		sprite.region_enabled = true
		sprite.material = paint
		add_child(sprite)
		_parts[part] = sprite
	wear(&"boss1" if type == &"boss" else type)
	return self


## Change de dessin sans changer de marche : les trois phases du Baron.
func wear(look: StringName) -> void:
	_look = look
	for part: String in _parts:
		_parts[part].region_rect = _cuts[StringName("%s/%s" % [look, part])][0]


## Longueur du pas : plus court de côté, pour que les jambes ne se croisent pas.
func _step() -> float:
	return float(_gait.step) * lerpf(1.0, _gait.get("side", 1.0), absf(_heading.x))


static func _ground(pos: Vec) -> Vector2:
	return Vector2((pos.x - 200.0) * Yard.ACROSS / 400.0, pos.y * Yard.RUN / 700.0)


func _side(leg: int) -> float:
	return (_joints.ankle[leg].x - 500.0) / float(_gait.metre) * float(_gait.get("near", 1.0))


## Avance la marche d'un pas de simulation. À appeler une fois par pas.
func advance(pos: Vec) -> void:
	var spot := _ground(pos)
	landed = -1
	if not place:
		place = pos.copy()
		_spot_from = spot
		_spot_to = spot
		# Chacun entre en scène à son propre moment du cycle.
		_phase_to = fposmod(spot.x * 1.7, 1.0)
		for leg in 2:
			var ahead := _gait.step * _gait.duty * (1.0 - 2.0 * minf(1.0, _turn(_phase_to, leg) / _gait.duty)) as float
			feet_to[leg] = Vector3(spot.x + _side(leg), spot.y + ahead, 0)
			feet_from[leg] = feet_to[leg]
			_lifted[leg] = Vector2(feet_to[leg].x, feet_to[leg].y)
			planted[leg] = _turn(_phase_to, leg) < _gait.duty
		return
	place = pos.copy()
	var moved := spot - _spot_to
	_spot_from = _spot_to
	_spot_to = spot
	walked += moved.length()
	_phase_from = _phase_to
	var going := moved.length() > .3 * World.STEP
	pace = move_toward(pace, 1.0 if going else 0.0, World.STEP / .12)
	if going:
		_heading = _heading.lerp(moved.normalized(), .25).normalized()
	_phase_to += moved.length() / (2.0 * _step())
	for leg in 2:
		feet_from[leg] = feet_to[leg]
		_swing(leg, going)


## Avancement du cycle d'une jambe : elle porte de 0 à duty, puis passe.
func _turn(phase: float, leg: int) -> float:
	return fposmod(phase + .5 * leg, 1.0)


func _swing(leg: int, going: bool) -> void:
	var turn := _turn(_phase_to, leg)
	var home := _spot_to + Vector2(_side(leg), 0)
	var foot: Vector3 = feet_to[leg]
	var here := Vector2(foot.x, foot.y)
	if not going:
		# Arrêt : un pied en l'air se pose sous le corps, un pied posé ne bouge plus.
		if foot.z > 0.0:
			here = here.lerp(home, .3)
			foot = Vector3(here.x, here.y, maxf(0.0, foot.z - 2.4 * World.STEP))
			if foot.z == 0.0:
				_land(leg)
		feet_to[leg] = foot
		return
	if turn < _gait.duty:
		if not planted[leg]:
			foot.z = 0.0
			_land(leg)
		# Un pied resté trop loin derrière, après une poussée, se relève.
		if here.distance_to(home) < _step() * .75:
			feet_to[leg] = foot
			return
	if planted[leg]:
		planted[leg] = false
		_lifted[leg] = here
	var t := clampf((turn - _gait.duty) / (1.0 - _gait.duty), 0.0, 1.0) if turn >= _gait.duty else 1.0
	# Le pied vise l'endroit où le corps le rattrapera à mi-appui.
	var left: float = (1.0 - t) * (1.0 - _gait.duty) * 2.0 * _step()
	var goal: Vector2 = home + _heading * (left + _step() * float(_gait.duty))
	here = (_lifted[leg] as Vector2).lerp(goal, t * t * (3.0 - 2.0 * t))
	feet_to[leg] = Vector3(here.x, here.y, maxf(.001, _gait.lift * sin(PI * t) * (1.25 - .5 * t)))


func _land(leg: int) -> void:
	planted[leg] = true
	landed = leg


## Point du monde vers le repère du nœud.
func _see(x: float, z: float, h: float) -> Vector2:
	var line := Yard.HORIZON + Yard.SIGHT / maxf(2.0, Yard.away(Yard.BACK) - z)
	var unit := Yard.METRE * (line - Yard.HORIZON)
	return Vector2(Yard._axis(line) + x * unit, line - h * unit) - position


## Pose une pièce : `a` et `b` au repos vont en `to_a` et `to_b`.
func _bone(part: String, a: Vector2, b: Vector2, to_a: Vector2, to_b: Vector2, wide: float) -> void:
	var rest := b - a
	var across := Vector2(wide, 0)
	var down := (to_b - to_a - across * rest.x) / rest.y
	_lay(part, a, to_a, across, down)


func _lay(part: String, pivot: Vector2, at: Vector2, across: Vector2, down: Vector2) -> void:
	var corner: Vector2 = _cuts[StringName("%s/%s" % [_look, part])][1] - pivot
	var grain := _grain
	_parts[part].transform = Transform2D(across * grain, down * grain, at + across * corner.x + down * corner.y)


func _turned(part: String, pivot: Vector2, at: Vector2, angle: float, k: float, stretch := 1.0) -> void:
	_lay(part, pivot, at, Vector2.from_angle(angle) * k, Vector2.from_angle(angle + PI / 2.0) * k * stretch)


## Dessine entre deux pas de simulation. `crouch` et `hurt` vont de 0 à 1.
func draw_walk(alpha: float, clock: float, crouch: float, hurt: float, shove: float, firing: bool) -> void:
	var spot := _spot_from.lerp(_spot_to, alpha)
	var phase := lerpf(_phase_from, _phase_to, alpha)
	var metre: float = _gait.metre
	var line := Yard.HORIZON + Yard.SIGHT / (Yard.away(Yard.BACK) - spot.y)
	var unit := Yard.METRE * (line - Yard.HORIZON)
	position = Vector2(Yard._axis(line) + spot.x * unit, line)
	var k := unit / metre
	var beat := phase * TAU
	# Le bassin s'enfonce juste après chaque pose du pied, et passe sur l'appui.
	var bob: float = _gait.bob * cos(2.0 * beat - .9) * pace * (0.0 if firing else 1.0)
	var idle := .006 * sin(clock * 2.2 + spot.x * 5.0) * (1.0 - pace)
	var drop: float = (_gait.low if firing else lerpf(.03, _gait.low, pace)) + bob + idle + crouch * .26 * float(Yard.TALL[_type])
	var sway: float = -_gait.sway * sin(beat + .5) * pace * (0.0 if firing else 1.0)
	for leg in 2:
		_draw_leg(leg, alpha, spot, sway, drop, k)
	var roll: float = _gait.roll * sin(beat + .1) * pace + shove * hurt * .16
	_draw_top(spot, sway, drop, roll, beat, k, clock, firing)


func _draw_leg(leg: int, alpha: float, spot: Vector2, sway: float, drop: float, k: float) -> void:
	var tag := "_l" if leg == 0 else "_r"
	var metre: float = _gait.metre
	var hip: Vector2 = _joints.hip[leg]
	var knee: Vector2 = _joints.knee[leg]
	var ankle: Vector2 = _joints.ankle[leg]
	var foot: Vector3 = (feet_from[leg] as Vector3).lerp(feet_to[leg], alpha)
	if planted[leg]:
		foot = feet_to[leg]
	var hip_x := spot.x + sway + (hip.x - 500.0) / metre
	var hip_h := (_sole - hip.y) / metre - drop
	var sole := (_sole - ankle.y) / metre
	var thigh := (knee.y - hip.y) / metre
	var shin := (ankle.y - knee.y) / metre
	var ahead := foot.y - spot.y
	# Hors de portée, le talon se décolle et la pointe reste au sol.
	var reach := (thigh + shin) * .995
	var heel := maxf(sole, hip_h - sqrt(maxf(0.0, reach * reach - ahead * ahead)))
	var ankle_h := maxf(heel, foot.z + sole)
	var gap := Vector2(ahead, hip_h - ankle_h)
	var far := clampf(gap.length(), absf(thigh - shin) + .01, thigh + shin - .001)
	var bend := acos(clampf((thigh * thigh + far * far - shin * shin) / (2.0 * thigh * far), -1.0, 1.0))
	var angle := atan2(gap.x, gap.y) + bend
	var knee_z := spot.y + sin(angle) * thigh
	var knee_h := hip_h - cos(angle) * thigh
	var knee_x := lerpf(hip_x, foot.x, (knee.x - hip.x) / (ankle.x - hip.x))
	var at_hip := _see(hip_x, spot.y, hip_h)
	var at_knee := _see(knee_x, knee_z, knee_h)
	var at_ankle := _see(foot.x, foot.y, ankle_h)
	# Un dessin de face ne sait pas montrer un tibia vu de bout : le genou se place
	# pour garder à chaque segment une longueur lisible.
	var least := (ankle.y - knee.y) * k * .62
	var most := (ankle.y - knee.y) * k * 1.08
	at_knee.y = clampf(at_knee.y, at_ankle.y - most, at_ankle.y - least)
	at_knee.y = maxf(at_knee.y, at_hip.y + (knee.y - hip.y) * k * .3)
	var at_sole := _see(foot.x, foot.y, foot.z)
	var near := k * (Yard.away(Yard.BACK) - spot.y) / (Yard.away(Yard.BACK) - foot.y)
	_bone("thigh" + tag, hip, knee, at_hip, at_knee, k)
	_bone("shin" + tag, knee, ankle, at_knee, at_ankle, lerpf(k, near, .5))
	_bone("foot" + tag, Vector2(ankle.x, _sole), Vector2(ankle.x, ankle.y), at_sole, at_ankle, near)


func _draw_top(spot: Vector2, sway: float, drop: float, roll: float, beat: float, k: float, clock: float, firing: bool) -> void:
	var armed := _parts.has("fire")
	var loose: float = _gait.get("flap", 1.0)
	var metre: float = _gait.metre
	for part: String in _parts:
		_parts[part].visible = firing if part.begins_with("fire") else not (firing and armed) or part.begins_with("thigh") or part.begins_with("shin") or part.begins_with("foot") or part == "pelvis"
	var waist: Vector2 = _joints.waist
	var seat := _see(spot.x + sway, spot.y, (_sole - waist.y) / metre - drop) + Vector2((waist.x - 500.0) * k, 0)
	if _parts.has("pelvis"):
		_turned("pelvis", waist, seat, -roll * .5, k)
	var flap := sin(clock * 5.3 + spot.x * 4.0)
	if firing and armed:
		# Le canon dessiné reste exactement au départ des balles.
		var fixed := Vector2(-500.0 + float(_gait.get("aside", -45.0 if _type == &"robot" else 0.0)), -_sole + float(_gait.low) * metre) * k
		_turned("fire", Vector2.ZERO, fixed, 0.0, k)
		if _parts.has("fire_cape"):
			_turned("fire_cape", waist, fixed + waist * k, flap * .02, k, 1.0 + .03 * flap)
		return
	# Le torse suit le bassin avec un léger retard.
	var late := 0.0 if firing else roll + float(_gait.roll) * .5 * sin(beat - .7) * pace
	_turned("torso", waist, seat, late, k)
	var frame := Transform2D(late, seat)
	if _parts.has("head"):
		_turned("head", _joints.neck, frame * ((_joints.neck - waist) * k), late * .3, k)
	if _parts.has("cape"):
		_turned("cape", waist, seat, late + (flap * .025 - _heading.x * .12 * pace) * loose, k, 1.0 + (.03 * flap + .05 * cos(2.0 * beat)) * pace * loose)
	if _parts.has("skirt"):
		_turned("skirt", waist, seat, late + sin(beat - 1.1) * .03 * pace, k, 1.0 + .02 * cos(2.0 * beat) * pace)
	if _parts.has("scarf"):
		_turned("scarf", _joints.neck, frame * ((_joints.neck - waist) * k), late + flap * .10 + .06 * sin(2.0 * beat) * pace, k)
	for arm in (_joints.elbow as Array).size():
		_draw_arm(arm, spot, frame, beat, k)


## Le bras avance quand la jambe du même côté recule.
func _draw_arm(arm: int, spot: Vector2, frame: Transform2D, beat: float, k: float) -> void:
	var tag := "_l" if arm == 0 else "_r"
	var metre: float = _gait.metre
	var waist: Vector2 = _joints.waist
	var elbow: Vector2 = _joints.elbow[arm]
	var hand: Vector2 = _joints.hand[arm]
	var swing: float = -_gait.swing * cos(beat + PI * arm - .35) * pace
	var at_elbow := frame * ((elbow - waist) * k)
	var forward := 0.0
	if not (_joints.shoulder as Array).is_empty():
		var shoulder: Vector2 = _joints.shoulder[arm]
		var at_shoulder := frame * ((shoulder - waist) * k)
		var upper := (elbow.y - shoulder.y) / metre
		forward = sin(swing) * upper
		at_elbow = at_shoulder + _lean(shoulder, elbow, swing, spot, k)
		_bone("upper" + tag, shoulder, elbow, at_shoulder, at_elbow, k)
	var fold := swing + float(_gait.elbow) * pace * (.6 + .4 * sin(swing))
	var at_hand := at_elbow + _lean(elbow, hand, fold, spot, k, forward)
	_bone("fore" + tag, elbow, hand, at_elbow, at_hand, k * (1.0 + .06 * sin(fold)))


## Segment pendant, penché vers l'avant de `angle`, vu par la perspective.
func _lean(a: Vector2, b: Vector2, angle: float, spot: Vector2, k: float, start := 0.0) -> Vector2:
	var size := (b.y - a.y) / float(_gait.metre)
	var top := _see(spot.x, spot.y + start, 1.0)
	var end := _see(spot.x, spot.y + start + sin(angle) * size, 1.0 - cos(angle) * size)
	return Vector2((b.x - a.x) * k, end.y - top.y)
