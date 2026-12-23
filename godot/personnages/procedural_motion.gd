class_name ProceduralMotion
extends Node
## Ce qu'une animation ne peut pas savoir d'avance : la place des pieds au sol, la
## perspective et la visée. Tout le reste est dans l'AnimationPlayer de la scène,
## mélangé par l'AnimationTree. `step` suit la simulation, `present` l'affichage.

const METRE := 615.0           # unités de dessin par mètre
const SOLE := 1180.6           # ligne des semelles dans le dessin
const CENTRE := Vector2(626.0, SOLE)
const CONTACT := Vector2(.94, .5)   # trajet d'un pied posé, en mètres : de face, de côté
const AIM_ARC := .5

## Pilotés par les animations, de 0 à 1.
@export var recoil := 0.0
## Chute : à genoux, puis à plat ventre, chapeau perdu.
@export var kneel := 0.0
@export var prone := 0.0
@export var loose := 0.0

@export var tree: AnimationTree
@export var skeleton: Skeleton2D
@export var pelvis: Bone2D
@export var thighs: Array[Bone2D]
@export var shins: Array[Bone2D]
@export var feet: Array[Bone2D]
@export var head: Bone2D
@export var hat: Bone2D
@export var grips: Array[Grip]
## Pour chaque pied : botte à plat, puis talon levé avec sa semelle.
@export var flat: Array[CanvasItem]
@export var raised: Array[CanvasItem]
@export var toes: Array[Bone2D]
@export var shade: Sprite2D

var weapon := &"revolver"
var muzzle: Marker2D           # canon de la dernière arme montrée
var spot := Vector2.ZERO       # corps au sol, en mètres
var feet_to := [Vector3.ZERO, Vector3.ZERO]
var planted := [true, true]
var _feet_from := [Vector3.ZERO, Vector3.ZERO]
var _spot_from := Vector2.ZERO
var _toe := [0.0, 0.0]         # talon levé, de 0 à 1
var _push := [0.0, 0.0]
var _lifted := [Vector2.ZERO, Vector2.ZERO]
var _phase := Vector2.ZERO     # précédente et courante
var _heading := Vector2(0, -1)
var _speed := 0.0
var _pace := Vector2.ZERO
var _cap := Vector2(0, 1)
var _placed := false
var _aim := 0.0
var _angle := 0.0
var _fired := -INF
var _hit := -INF
var _fallen := false
var _shade := Vector2.ONE


func _ready() -> void:
	_shade = shade.scale
	# Sans état de départ, la transition ne laisse rien passer.
	tree.set(&"parameters/etat/transition_request", "debout")


# ---------------------------------------------------------------- appuis au sol

static func ground(pos: Vec) -> Vector2:
	return Vector2((pos.x - 200.0) * Yard.ACROSS / 400.0, pos.y * Yard.RUN / 700.0)


func _side(leg: int) -> float:
	return (feet[leg].rest.origin.x + shins[leg].rest.origin.x + thighs[leg].rest.origin.x + pelvis.rest.origin.x - CENTRE.x) / METRE * .85


func step(pos: Vec) -> void:
	var to := ground(pos)
	if not _placed:
		_placed = true
		spot = to
		_spot_from = to
		for leg in 2:
			feet_to[leg] = Vector3(to.x + _side(leg), to.y, 0.0)
			_feet_from[leg] = feet_to[leg]
		return
	var moved := to - spot
	_spot_from = spot
	spot = to
	var speed := moved.length() / World.STEP
	var going := speed > .3
	_speed = lerpf(_speed, speed, .25)
	_pace = Vector2(_pace.y, move_toward(_pace.y, 1.0 if going else 0.0, World.STEP / .12))
	if going:
		# Par l'angle : une moyenne de deux caps opposés ne se retournerait jamais.
		_heading = Vector2.from_angle(lerp_angle(_heading.angle(), moved.angle(), .3))
	# Plus il va vite, plus le pas s'allonge ; un pied posé ne quitte jamais sa portée.
	var stride := lerpf(1.0, .7, absf(_heading.x)) * clampf(_speed * .3, .75, 2.4)
	var duty := minf(.56, lerpf(CONTACT.x, CONTACT.y, absf(_heading.x)) / (2.0 * stride))
	_phase = Vector2(_phase.y, _phase.y + moved.length() / (2.0 * stride))
	for leg in 2:
		_feet_from[leg] = feet_to[leg]
		_swing(leg, going, stride, duty)


func _swing(leg: int, going: bool, stride: float, duty: float) -> void:
	var foot: Vector3 = feet_to[leg]
	var here := Vector2(foot.x, foot.y)
	var home := spot + Vector2(_side(leg), 0.0)
	if not going:
		# Arrêt : un pied en l'air se pose sous le corps, un pied posé ne bouge plus.
		if foot.z > 0.0:
			here = here.lerp(home, .35)
			foot = Vector3(here.x, here.y, maxf(0.0, foot.z - 2.4 * World.STEP))
			planted[leg] = foot.z == 0.0
			_push[leg] = 0.0
		elif here.distance_to(home) > .1 and planted[1 - leg]:
			foot.z = .07       # il rassemble ses pieds
			planted[leg] = false
		feet_to[leg] = foot
		return
	var turn := fposmod(_phase.y + .5 * leg, 1.0)
	if turn < duty and here.distance_to(home) < stride * duty + .35:
		foot.z = 0.0
		planted[leg] = true
		_push[leg] = 0.0
		feet_to[leg] = foot
		return
	if planted[leg]:
		planted[leg] = false
		_lifted[leg] = here
	var t := clampf((turn - duty) / (1.0 - duty), 0.0, 1.0) if turn >= duty else 1.0
	_push[leg] = clampf((.75 - t) / .25, 0.0, 1.0) * (1.0 - .8 * absf(_heading.x))
	var goal := home + _heading * ((1.0 - t) * (1.0 - duty) * 2.0 * stride + stride * duty)
	here = (_lifted[leg] as Vector2).lerp(goal, t * t * (3.0 - 2.0 * t))
	feet_to[leg] = Vector3(here.x, here.y, maxf(.001, .22 * sin(PI * t) * (1.25 - .5 * t)))


# ------------------------------------------------------------------- affichage

## `now` : temps de la simulation à l'image, `elapsed` : temps écoulé depuis la précédente.
## `target` : but à l'écran, ou l'infini. `body` porte la place et l'échelle à l'écran.
func present(body: Node2D, alpha: float, now: float, elapsed: float, hero: Body, armed: bool, target: Vector2) -> void:
	var at := _spot_from.lerp(spot, alpha)
	var line := Yard.line(at.y * 700.0 / Yard.RUN)
	var unit := Yard.METRE * (line - Yard.HORIZON)
	body.position = Vector2(Yard._axis(line) + at.x * unit, line)
	var k := unit / METRE
	body.scale = Vector2(k, k)
	_blend(alpha, now, elapsed, hero)
	if kneel > 0.0:
		_fall(at, k, body.position)
	shade.position.x = (pelvis.position.x - pelvis.rest.origin.x) * (1.0 - prone)
	shade.scale = _shade * Vector2(1.0 + .3 * prone, 1.0 + .8 * prone)
	shade.position.y = -260.0 * prone
	for leg in 2:
		_leg(leg, alpha, elapsed, at, k, body.position)
	_arm(now, elapsed, armed and not _fallen, (target - body.position) / k)


func _blend(alpha: float, now: float, elapsed: float, hero: Body) -> void:
	var down := hero.hp <= 0.0
	if down != _fallen:
		_fallen = down
		tree.set(&"parameters/etat/transition_request", "a_terre" if down else "debout")
	if now >= hero.fired_at and hero.fired_at > _fired:
		_fired = hero.fired_at
		_aim = 1.0
		tree.set(&"parameters/tir/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	if now >= hero.impact_at and hero.impact_at > _hit:
		_hit = hero.impact_at
		tree.set(&"parameters/touche/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	_cap = _cap.lerp(Vector2(_heading.x, -_heading.y), 1.0 - exp(-elapsed / .09))
	tree.set(&"parameters/cap/blend_position", _cap)
	tree.set(&"parameters/allure/blend_amount", lerpf(_pace.x, _pace.y, alpha))
	tree.set(&"parameters/phase/seek_request", fposmod(lerpf(_phase.x, _phase.y, alpha), 1.0))
	tree.advance(maxf(0.0, elapsed))


## Point du monde, en mètres, vers le dessin.
static func see(x: float, z: float, h: float, k: float, origin: Vector2) -> Vector2:
	var line := Yard.HORIZON + Yard.SIGHT / maxf(2.0, Yard.away(Yard.BACK) - z)
	var unit := Yard.METRE * (line - Yard.HORIZON)
	return (Vector2(Yard._axis(line) + x * unit, line - h * unit) - origin) / k + CENTRE


## Les os de la jambe vont d'une articulation à l'autre. Vue de dos, une jambe qui
## se plie raccourcit : chaque os est étiré dans sa longueur seulement.
func _leg(leg: int, alpha: float, elapsed: float, at: Vector2, k: float, origin: Vector2) -> void:
	var foot: Vector3 = feet_to[leg] if planted[leg] else (_feet_from[leg] as Vector3).lerp(feet_to[leg], alpha)
	var hip_rest := pelvis.rest.origin + thighs[leg].rest.origin
	var knee_rest := hip_rest + shins[leg].rest.origin
	var ankle_rest := knee_rest + feet[leg].rest.origin
	var at_hip := pelvis.transform * thighs[leg].rest.origin
	var thigh := (knee_rest.y - hip_rest.y) / METRE
	var shin := (ankle_rest.y - knee_rest.y) / METRE
	var hip_h := (SOLE - at_hip.y) / METRE
	var hip_x := at.x + (at_hip.x - CENTRE.x) / METRE
	var sole := (SOLE - ankle_rest.y) / METRE
	var ahead := foot.y - at.y
	# Hors de portée, le talon se décolle et la pointe reste au sol.
	var reach := (thigh + shin) * .995
	var heel := maxf(sole, hip_h - sqrt(maxf(0.0, reach * reach - ahead * ahead)))
	# Talon levé : la cheville monte, la pointe reste basse, la semelle se voit.
	_toe[leg] = lerpf(_toe[leg], maxf(clampf((heel - sole) / .10, 0.0, 1.0), maxf(_push[leg], kneel)), 1.0 - exp(-elapsed / .035))
	var tall := (toes[leg].get_meta(&"end") as Vector2).length() / METRE
	var ankle_h := maxf(heel, foot.z + lerpf(sole, tall, _toe[leg]))
	var gap := Vector2(ahead, hip_h - ankle_h)
	var far := clampf(gap.length(), absf(thigh - shin) + .01, thigh + shin - .001)
	var bend := acos(clampf((thigh * thigh + far * far - shin * shin) / (2.0 * thigh * far), -1.0, 1.0))
	var angle := atan2(gap.x, gap.y) - bend      # de dos, le genou plie vers le fond
	var knee := see(lerpf(hip_x, foot.x, .55), at.y + sin(angle) * thigh, hip_h - cos(angle) * thigh, k, origin)
	var ankle := see(foot.x, foot.y, ankle_h, k, origin)
	var ground_at := see(foot.x, foot.y, foot.z, k, origin)
	knee.y = clampf(knee.y, ankle.y - shin * METRE * 1.1, ankle.y - shin * METRE * .55)
	knee.y = maxf(knee.y, at_hip.y + thigh * METRE * .3)
	if kneel > 0.0:
		knee = knee.lerp(see(foot.x, foot.y - shin * .95, .08, k, origin), kneel)
	_span(thighs[leg], hip_rest, knee_rest, at_hip, knee)
	_span(shins[leg], knee_rest, ankle_rest, knee, ankle)
	var up: bool = _toe[leg] > .5
	flat[leg].visible = not up
	raised[leg].visible = up
	# Un pied ne s'étire qu'un peu ; sinon sa pointe décolle.
	var rest := toes[leg].get_meta(&"end") as Vector2 if up else Vector2(0, SOLE - ankle_rest.y)
	ground_at = ankle + (ground_at - ankle).limit_length(rest.length() * 1.25)
	if up:
		_span(toes[leg], toes[leg].rest.origin, toes[leg].rest.origin + rest, ankle, ground_at)
	else:
		_span(feet[leg], ankle_rest, ankle_rest + rest, ankle, ground_at)


## Il tombe à genoux, puis en avant, vers le fond. Vu de dos, son buste couché ne
## garde que ce que la perspective en laisse voir.
func _fall(at: Vector2, k: float, origin: Vector2) -> void:
	var thigh := .41
	var shin := .33
	var stand := (SOLE - pelvis.rest.origin.y) / METRE
	var deep := at.y - shin * kneel - thigh * prone
	var tall := lerpf(lerpf(stand, thigh + .08, kneel), .15, prone)
	var pitch := prone * PI / 2.0
	var hip := see(at.x, deep, tall, k, origin)
	var neck := see(at.x, deep - sin(pitch) * .5, tall + cos(pitch) * .5, k, origin)
	var sway := pelvis.position - pelvis.rest.origin
	pelvis.position = hip + Vector2(pelvis.rest.origin.x - CENTRE.x + sway.x, 0.0)
	var size := hip.distance_to(neck) / (.5 * METRE)
	pelvis.scale = Vector2(lerpf(1.0, .94, prone), size)
	# La tête est ronde : elle ne s'aplatit pas comme le dos.
	head.scale = Vector2(1.0, lerpf(1.0, .62 / size, prone))
	if loose > 0.0:
		var bone := hat.get_parent() as Node2D
		var on := _in_skeleton(bone) * hat.rest
		var land := see(at.x + .98, deep - .75, .10 + .55 * sin(PI * loose), k, origin)
		var there := Transform2D(TAU * .94 * loose, Vector2(.85, lerpf(1.0, .7, loose)), 0.0, on.origin.lerp(land, loose))
		hat.transform = _in_skeleton(bone).affine_inverse() * there


## Os dont le repos va de `a` à `b`, posé de `to_a` à `to_b` sans changer d'épaisseur.
func _span(bone: Bone2D, a: Vector2, b: Vector2, to_a: Vector2, to_b: Vector2) -> void:
	var rest := b - a
	var now := to_b - to_a
	var turn := Transform2D(now.angle() - rest.angle(), Vector2.ZERO)
	var along := rest.normalized()
	var stretch := maxf(.05, now.length() / rest.length())
	# Étirement suivant l'axe de l'os, puis rotation.
	var pull := Transform2D(Vector2(1.0 + (stretch - 1.0) * along.x * along.x, (stretch - 1.0) * along.x * along.y),
		Vector2((stretch - 1.0) * along.x * along.y, 1.0 + (stretch - 1.0) * along.y * along.y), Vector2.ZERO)
	var made := turn * pull
	made.origin = to_a
	bone.transform = _in_skeleton(bone.get_parent()).affine_inverse() * made


func _in_skeleton(node: Node) -> Transform2D:
	var all := Transform2D.IDENTITY
	while node != skeleton:
		all = (node as Node2D).transform * all
		node = node.get_parent()
	return all


# ----------------------------------------------------------------------- visée

func _arm(now: float, elapsed: float, armed: bool, target: Vector2) -> void:
	var wanted := 1.0 if armed or now - _fired < .6 and not _fallen else 0.0
	_aim = move_toward(_aim, wanted, elapsed / .14)
	var rested := _aim < .5 and grips.any(func(g: Grip) -> bool: return g.weapon == weapon and not g.aimed)
	for grip in grips:
		var on := grip.weapon == weapon and grip.aimed != rested
		grip.show(on)
		if not on:
			continue
		muzzle = grip.barrel
		var tip := Yard.TIPS[grip.tip] * (Yard.TALL.hero * METRE / Yard.DRAWN.hero) as Vector2
		var angle := clampf(atan2(target.x - tip.x, tip.y - target.y), -AIM_ARC, AIM_ARC) if target.is_finite() else 0.0
		_angle = lerp_angle(_angle, angle, 1.0 - exp(-elapsed / .05))
		grip.hold(_in_skeleton(grip.upper.get_parent()), tip + CENTRE, _angle, recoil, _aim)
