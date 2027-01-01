class_name ProceduralMotion
extends Node
## Ce qu'une animation ne peut pas savoir d'avance : la place des pieds au sol, la
## perspective et la visée. Tout le reste est dans l'AnimationPlayer de la scène,
## mélangé par l'AnimationTree. `step` suit la simulation, `present` l'affichage.

const CONTACT := Vector2(.94, .5)   # trajet d'un pied posé, en mètres : de face, de côté
const PACE := .68                   # et de profil, où l'écart des jambes se voit en entier
const HELD := .12                   # l'arme reste sur la balle partie, en secondes
const FLIP := .12                   # demi-tour du buste, en secondes
const DRIFT := .40
const BEND := .30                   # buste tourné au-delà du dessin, en part de l'angle
const STRETCH := 1.15               # allongement permis à un bras qui suit l'arme
const TILT := Vector2(.12, .28)      # pas de côté du bassin en mètres, angle du buste

@export var kind := &"hero"          # entrée de Yard.TALL et Yard.DRAWN
@export var metre := 615.0           # unités de dessin par mètre
@export var centre := Vector2(626.0, 1180.6)   # contact au sol, dans le dessin
@export var facing := -1.0           # -1 : vu de dos, 1 : vu de face
## Vu de profil, tourné vers la droite du dessin ; `way` le retourne vers la gauche.
@export var profile := false
@export var near := .85              # écart des pieds, en part du dessin

## De côté, pas chassés : part du pas gardée ; les pieds s'écartent et ne se croisent plus. 1 : pas croisés.
@export var shuffle := 1.0

## Vu de face, arme tenue à deux mains : elle roule sur son axe pour viser de l'autre côté.
@export var rolls := false
## Bras qui suivent l'arme `carried` : bras, avant-bras et main de chacun, place de sa main sur
## elle, et de combien la main peut glisser pour ne pas étirer le bras.
@export var support: Array[Bone2D]
@export var support_at: PackedVector2Array
@export var support_slide: PackedVector2Array
@export var carried: Bone2D

## Pilotés par les animations, de 0 à 1.
@export var recoil := 0.0
## Chute : à genoux, puis à plat ventre, chapeau perdu.
@export var kneel := 0.0
@export var prone := 0.0
@export var loose := 0.0
## Chute sur le flanc.
@export var topple := 0.0

@export var tree: AnimationTree
@export var skeleton: Skeleton2D
@export var pelvis: Bone2D
@export var thighs: Array[Bone2D]
@export var shins: Array[Bone2D]
@export var feet: Array[Bone2D]
@export var head: Bone2D
@export var hat: Bone2D
@export var scarf: Bone2D
@export var grips: Array[Grip]
## Pour chaque pied : botte à plat, puis talon levé avec sa semelle.
@export var flat: Array[CanvasItem]
@export var raised: Array[CanvasItem]
@export var toes: Array[Bone2D]
@export var shade: Sprite2D
## Bras qui retombent au sol ; leur angle est dans la donnée « lay » : tombé à droite, à gauche.
@export var droop: Array[Bone2D]
## Corps entier tourné, pour l'arme tenue à deux mains ; vide pour les autres personnages.
@export var turned: Turned
## Jambes à ranger l'une devant l'autre ; vide si leur ordre est fixe.
@export var limbs: Array[Node2D]

var weapon := &"revolver":
	set(value):
		# L'arme prise se lève depuis sa pose dessinée.
		if value != weapon:
			_aim = 0.0
			_angle.clear()
		weapon = value
var way := 1.0                 # profil : -1 marche vers la gauche de l'image
var narrow := 1.0              # demi-tour : largeur montrée, de 0 à 1
var heel := 0.0                # corps entier penché autour des pieds, en radians
var _sunk := Vector2.ZERO
## Tir au revolver façon western : l'arme à la hanche, la main gauche rabat le chien.
const HIP := Vector2(-70.0, 285.0)      # descente de l'arme, en unités de dessin
const HAMMER := Vector2(-34.0, 70.0)    # main gauche, depuis le bout du canon le long de l'arme
const FANNED := .16                     # il se tasse sur ses jambes, en mètres
var fanning := false
var second := Vector2.INF               # rafale des jumeaux : but de la main gauche, à l'écran
var loading := 0.0                      # chargement du souffle, de 0 à 1
var pump_start := -INF                  # début du cycle d'armement du fusil à pompe
var pump_span := 0.0                    # durée du cycle fourni par le monde
var _fan := 0.0
var _other := Vector2.INF
@export var free_arm: Array[Bone2D]     # bras gauche du revolver : bras, avant-bras
@export var free_sleeve: CanvasItem     # sa manche, à ranger derrière le buste
var _palm: Bone2D
var rears := false             # prototype : le revolver tire aussi derrière lui
var crouch := 0.0              # accroupi derrière un couvert, en mètres
var side := 1.0                # flanc sur lequel il tombe : 1 vers la droite
var spot := Vector2.ZERO       # corps au sol, en mètres
var feet_to := [Vector3.ZERO, Vector3.ZERO]
var planted := [true, true]
var _feet_from := [Vector3.ZERO, Vector3.ZERO]
var _spot_from := Vector2.ZERO
var _toe := [0.0, 0.0]         # talon levé, de 0 à 1
var _push := [0.0, 0.0]
var _lifted := [Vector2.ZERO, Vector2.ZERO]
var _phase := Vector2.ZERO     # précédente et courante
var _heading := Vector2.ZERO
var _speed := 0.0
var _pace := Vector2.ZERO
var _cap := Vector2(0, 1)
var _placed := false
var bearing := 0.0             # cap de l'arme sans but, depuis la verticale
var _aim := 0.0
var _angle := {}               # cap affiché de chaque arme
var _snap := false
var side_to := 1.0             # flanc tourné vers le but, donné par la simulation
var _flip := 1.0               # -1 : buste en miroir
var _drift := 1.0              # l'écharpe suit le demi-tour en retard
var _turn := 0.0               # cap affiché de l'arme épaulée
var _lean := 0.0              # buste penché vers l'arme, de 0 à 1
var _fired := -INF
var _hit := -INF
var _fallen := false
var _shade := Vector2.ONE


func _ready() -> void:
	_shade = shade.scale
	_heading = Vector2(0, facing)
	# Sans état de départ, la transition ne laisse rien passer.
	tree.set(&"parameters/etat/transition_request", "debout")


# ---------------------------------------------------------------- appuis au sol

static func ground(pos: Vec) -> Vector2:
	return Vector2((pos.x - 200.0) * Yard.ACROSS / 400.0, pos.y * Yard.RUN / 700.0)


## Place d'un pied sous le corps, tourné avec lui.
func _home(leg: int) -> Vector2:
	var out := _side(leg)
	if profile:
		# Arrêté, un pied devant l'autre ; en marche, le pas s'en charge.
		return Vector2(way * (.13 if leg == 1 else -.13) * (1.0 - _pace.y), .09 if leg == 1 else -.09)
	if turned and turned.body_turned():
		return Vector2(out * cos(turned.yaw), -facing * out * sin(turned.yaw))
	return Vector2(out, 0.0)


func _side(leg: int) -> float:
	return (feet[leg].rest.origin.x + shins[leg].rest.origin.x + thighs[leg].rest.origin.x + pelvis.rest.origin.x - centre.x) / metre * near


func step(pos: Vec) -> void:
	var to := ground(pos)
	if not _placed:
		_placed = true
		spot = to
		_spot_from = to
		# Chacun entre en scène à son propre moment du cycle.
		_phase = Vector2.ONE * fposmod(to.x * 1.7, 1.0)
		for leg in 2:
			var home := _home(leg) if profile else Vector2(_side(leg), 0.0)
			feet_to[leg] = Vector3(to.x + home.x, to.y + home.y, 0.0)
			_feet_from[leg] = feet_to[leg]
			planted[leg] = true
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
	var across := 0.0 if profile else absf(_heading.x)
	var stride := lerpf(1.0, .7, across) * clampf(_speed * .3, .75, 2.4) * lerpf(1.0, shuffle, across)
	var duty := minf(.56, (PACE if profile else lerpf(CONTACT.x, CONTACT.y, across)) / (2.0 * stride))
	_phase = Vector2(_phase.y, _phase.y + moved.length() / (2.0 * stride))
	for leg in 2:
		_feet_from[leg] = feet_to[leg]
		_swing(leg, going, stride, duty)


func _swing(leg: int, going: bool, stride: float, duty: float) -> void:
	var foot: Vector3 = feet_to[leg]
	var here := Vector2(foot.x, foot.y)
	var home := spot + _home(leg)
	if going and shuffle < 1.0 and not profile:
		var wide := signf(_side(leg)) * maxf(absf(_side(leg)), stride * duty + .05)
		home.x = spot.x + lerpf(_side(leg), wide, absf(_heading.x))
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
	# De dos la semelle se voit quand le pied quitte le sol, de face quand il va s'y poser.
	_push[leg] = clampf((.75 - t if facing < 0.0 else t - .45) / .25, 0.0, 1.0) * (1.0 - .8 * absf(_heading.x))
	var goal := home + _heading * ((1.0 - t) * (1.0 - duty) * 2.0 * stride + stride * duty)
	here = (_lifted[leg] as Vector2).lerp(goal, t * t * (3.0 - 2.0 * t))
	feet_to[leg] = Vector3(here.x, here.y, maxf(.001, .22 * sin(PI * t) * (1.25 - .5 * t)))


# ------------------------------------------------------------------- affichage

## `now` : temps de la simulation à l'image, `elapsed` : temps écoulé depuis la précédente.
## `target` : but à l'écran, ou l'infini. `body` porte la place et l'échelle à l'écran.
func present(body: Node2D, alpha: float, now: float, elapsed: float, who: Body, down: bool, armed: bool, target: Vector2) -> void:
	var at := _spot_from.lerp(spot, alpha)
	var line := Yard.line(at.y * 700.0 / Yard.RUN)
	var unit := Yard.METRE * (line - Yard.HORIZON)
	body.position = Vector2(Yard._axis(line) + at.x * unit, line)
	var k := unit / metre
	body.scale = Vector2(k, k)
	if profile or narrow < 1.0:
		body.scale.x *= way * narrow
	_blend(alpha, now, elapsed, who, down)
	if now - who.fired_at < HELD and now >= who.fired_at:
		target = who.goal
		bearing = who.bearing
	# Accroupi, Vesper baisse aussi son arme : tout se calcule comme debout, puis descend.
	_fan = move_toward(_fan, 1.0 if fanning and weapon == &"revolver" and not down else 0.0, elapsed / .16)
	crouch += FANNED * _fan
	_sunk = Vector2(0.0, crouch * metre) if facing < 0.0 and kind == &"hero" else Vector2.ZERO
	_tilt(((target - body.position) / body.scale).rotated(-heel) - _sunk if target.is_finite() else target, elapsed, down)
	pelvis.position.y += crouch * metre
	if topple > 0.0 or (facing > 0.0 or kind != &"hero") and kneel > 0.0:
		_topple()
	elif kneel > 0.0:
		_fall(at, k, body.position)
	shade.position.x = (pelvis.position.x - pelvis.rest.origin.x) * (1.0 - prone)
	shade.scale = _shade * Vector2(1.0 + .3 * prone + .9 * topple, 1.0 + .8 * prone)
	shade.position.y = -260.0 * prone
	for leg in 2:
		if profile:
			_stride(leg, alpha, k, body.position)
		else:
			_leg(leg, alpha, elapsed, at, k, body.position)
	if limbs and (facing > 0.0 or not turned or turned.body_turned()):
		var front := 0 if feet_to[0].y > feet_to[1].y else 1
		if absf(feet_to[0].y - feet_to[1].y) > .08 and limbs[front].get_index() < limbs[1 - front].get_index():
			limbs[front].get_parent().move_child(limbs[front], limbs[1 - front].get_index())
	_other = ((second - body.position) / k).rotated(-heel) - _sunk if second.is_finite() else Vector2.INF
	_arm(now, elapsed, armed and not _fallen, ((target - body.position) / body.scale).rotated(-heel) - _sunk if target.is_finite() else target)


## Vesper vise loin à gauche : le bout du canon ne bouge pas, donc la main part à
## droite. Son buste l'accompagne, les pieds restent en place.
func _tilt(target: Vector2, elapsed: float, down: bool) -> void:
	if facing > 0.0:
		if rolls:
			_roll(target, elapsed, down)
		return
	if kind != &"hero":
		return
	if turned:
		head.position = head.rest.origin
		scarf.position = scarf.rest.origin
		if down or not Stance.used or not Stance.whole:
			turned.hide_pistols()
		if turned.on and not Stance.turned(weapon):
			turned.show(false)
	if facing < 0.0 and Stance.braced(weapon):
		_brace(target, elapsed, down)
		if weapon == &"revolver" and turned and Stance.whole and not down:
			_pistol_body(_turn, elapsed, _flank())
		return
	_flip = 1.0
	_drift = 1.0
	if rears and weapon == &"revolver" and not down and Yard.rear(target, Yard.TALL[kind] * metre / Yard.DRAWN[kind]):
		# Par-dessus l'épaule : la tête suit le bras, le buste et les jambes restent.
		_lean = lerpf(_lean, 0.0, 1.0 - exp(-elapsed / .06))
		head.position = head.rest.origin + Vector2(26.0, 8.0) * _aim
		head.rotation += .28 * _aim
		return
	if scarf:
		scarf.scale = Vector2.ONE
	var tip := Yard.TIPS[&"hero"] * Yard.TALL[kind] * metre / Yard.DRAWN[kind] as Vector2
	var cap := atan2(target.x - tip.x, tip.y - target.y) if target.is_finite() else bearing
	# Un pistolet dans chaque main : pencher d'un côté éloignerait l'autre.
	var wanted := 0.0 if down or weapon == &"dual" else smoothstep(.1, .9, -cap) * _aim
	_lean = lerpf(_lean, wanted, 1.0 - exp(-elapsed / .06))
	pelvis.position.x += TILT.x * metre * _lean
	var follow := clampf(cap, -.9, .9) * _aim if not down else 0.0
	if not down:
		head.rotation = lerp_angle(head.rotation, head.rest.get_rotation() + clampf(cap, -.9, .9) * .24, _aim)
	var shoulders := follow if weapon == &"dual" else maxf(0.0, follow)
	(head.get_parent() as Node2D).rotation += TILT.y * _lean + shoulders * .13
	if weapon == &"dual" and turned and Stance.used and Stance.whole and not down:
		var size: float = Yard.TALL[kind] * metre / Yard.DRAWN[kind]
		_pistol_body(Stance.cap(target, size, bearing), elapsed, 1.0)


func _pistol_body(cap: float, elapsed: float, mirror: float) -> void:
	turned.pivot_pistols(cap, elapsed, mirror)
	var lateral := sin(turned.yaw) * mirror
	head.position.x += 24.0 * lateral
	scarf.position.x += 11.0 * lateral


## Arme épaulée : le buste fait face au but, en miroir à gauche. Au tir, il y est déjà.
func _brace(target: Vector2, elapsed: float, down: bool) -> void:
	var size: float = Yard.TALL[kind] * metre / Yard.DRAWN[kind]
	var wanted := Stance.cap(target, size, bearing)
	_turn = wanted if _snap else lerpf(_turn, wanted, 1.0 - exp(-elapsed / .05))
	_flip = side_to if _snap else move_toward(_flip, side_to, elapsed * 2.0 / FLIP)
	var bust := head.get_parent() as Node2D
	var flank := _flank()
	if turned:
		turned.show(Stance.turned(weapon) and (not down or turned.on and not turned.settle(elapsed)))
		if turned.on:
			if not down:
				turned.follow(_turn, side_to, elapsed, _snap)
				bust.rotation += signf(turned.side) * clampf((_turn * flank - Stance.FULL) * BEND, -.10, .16) * _aim
			head.position.x = head.rest.origin.x + (28.0 if turned.yaw > 0.0 else -24.0) * sin(turned.yaw)
			if not down:
				head.rotation = lerp_angle(head.rotation, head.rest.get_rotation() + sin(turned.yaw) * .17, _aim)
			scarf.transform = Transform2D(0.0, Vector2.ONE, 0.0, scarf.rest.origin + Vector2(11.0 * sin(turned.yaw), 0.0))
			_drift = side_to
			return
	# De profil le temps du demi-tour, le buste paraît plus étroit.
	bust.scale.x *= flank * lerpf(.55, 1.0, absf(_flip))
	_drift = move_toward(_drift, side_to, elapsed * 2.0 / DRIFT)
	if scarf:
		scarf.transform = Transform2D(0.0, Vector2(flank * signf(_drift + .001) * lerpf(.3, 1.0, absf(_drift)), 1.0), 0.0, scarf.rest.origin)
	if not down:
		head.rotation = lerp_angle(head.rotation, head.rest.get_rotation() + clampf(_turn, -.9, .9) * flank * .22, _aim)
		var over := (_turn * flank - Stance.FULL) * BEND
		bust.rotation = bust.rotation * flank + flank * clampf(over, -.10, .16) * _aim
		pelvis.position.x += flank * TILT.x * .35 * metre * Stance.open(_turn, flank) * _aim


## Vu de face, tout le corps tourne vers le but ; il n'y a plus qu'à poser l'arme et les bras.
func _roll(target: Vector2, elapsed: float, down: bool) -> void:
	var path: Vector2 = target - (Yard.SWING[kind][0] as Vector2) * float(Yard.TALL[kind] * metre / Yard.DRAWN[kind])
	if not down and target.is_finite() and absf(path.x) > .10 * absf(path.y):
		side_to = signf(path.x)
	_flip = side_to if _snap else move_toward(_flip, side_to, elapsed * 2.0 / FLIP)


func _flank() -> float:
	return 1.0 if _flip >= 0.0 else -1.0


func _blend(alpha: float, now: float, elapsed: float, who: Body, down: bool) -> void:
	if down != _fallen:
		_fallen = down
		tree.set(&"parameters/etat/transition_request", "a_terre" if down else "debout")
	if now >= who.fired_at and who.fired_at > _fired:
		_fired = who.fired_at
		_aim = 1.0
		_snap = true
		tree.set(&"parameters/tir/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	if now >= who.impact_at and who.impact_at > _hit:
		_hit = who.impact_at
		tree.set(&"parameters/touche/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	_cap = _cap.lerp(Vector2(0.0, 1.0) if profile else Vector2(_heading.x, _heading.y * facing), 1.0 - exp(-elapsed / .09))
	tree.set(&"parameters/cap/blend_position", _cap)
	tree.set(&"parameters/allure/blend_amount", lerpf(_pace.x, _pace.y, alpha))
	tree.set(&"parameters/phase/seek_request", fposmod(lerpf(_phase.x, _phase.y, alpha), 1.0))
	tree.advance(maxf(0.0, elapsed))


## Point du monde, en mètres, vers le dessin.
func see(x: float, z: float, h: float, k: float, origin: Vector2) -> Vector2:
	var line := Yard.HORIZON + Yard.SIGHT / maxf(2.0, Yard.away(Yard.BACK) - z)
	var unit := Yard.METRE * (line - Yard.HORIZON)
	return (Vector2(Yard._axis(line) + x * unit, line - h * unit) - origin) / k + centre


## Jambe vue de profil : hanche, genou et cheville restent dans le plan de l'image.
func _stride(leg: int, alpha: float, k: float, origin: Vector2) -> void:
	var foot: Vector3 = feet_to[leg] if planted[leg] else (_feet_from[leg] as Vector3).lerp(feet_to[leg], alpha)
	var hip_rest := pelvis.rest.origin + thighs[leg].rest.origin
	var knee_rest := hip_rest + shins[leg].rest.origin
	var ankle_rest := knee_rest + feet[leg].rest.origin
	var hip := pelvis.transform * thighs[leg].rest.origin
	var sole := centre.y - ankle_rest.y
	var ground_at := see(foot.x, foot.y, foot.z, k, origin)
	# `see` donne la place à l'image ; de profil vers la gauche, le dessin est retourné.
	ground_at.x = centre.x + (ground_at.x - centre.x) * way
	var ankle := ground_at - Vector2(0.0, sole)
	var thigh := hip_rest.distance_to(knee_rest)
	var shin := knee_rest.distance_to(ankle_rest)
	# Trop loin derrière, le talon se lève ; en l'air, la pointe pend un peu.
	var full := (thigh + shin) * .99
	var pitch := clampf(foot.z * 2.2, 0.0, .45)
	if hip.distance_to(ankle) > full:
		var dx := clampf(ankle.x - hip.x, -full * .8, full * .8)
		ankle = Vector2(hip.x + dx, minf(ankle.y, hip.y + sqrt(full * full - dx * dx)))
		if dx < 0.0:
			pitch = maxf(pitch, clampf((ground_at.y - sole - ankle.y) / 90.0, 0.0, .7))
	var gap := ankle - hip
	var far := clampf(gap.length(), absf(thigh - shin) + 1.0, thigh + shin - .5)
	var bend := acos(clampf((thigh * thigh + far * far - shin * shin) / (2.0 * thigh * far), -1.0, 1.0))
	var knee := hip + Vector2.from_angle(gap.angle() - bend) * thigh
	if topple > 0.0:
		var lay := pelvis.transform * Transform2D(0.0, thighs[leg].rest.origin)
		knee = knee.lerp((lay * Transform2D(0.0, shins[leg].rest.origin)).origin, topple)
		ankle = ankle.lerp(lay * (shins[leg].rest.origin + feet[leg].rest.origin), topple)
	_span(thighs[leg], hip_rest, knee_rest, hip, knee)
	_span(shins[leg], knee_rest, ankle_rest, knee, ankle)
	var down := Vector2(0.0, sole)
	_span(feet[leg], ankle_rest, ankle_rest + down, ankle, ankle + down.rotated(pitch * (1.0 - topple)))
	flat[leg].visible = true
	raised[leg].visible = false


## Reprend le pas et la visée d'une autre vue du même personnage : le demi-tour ne saute pas.
func adopt(other: ProceduralMotion) -> void:
	for leg in 2:
		feet_to[leg] = other.feet_to[leg]
		_feet_from[leg] = other._feet_from[leg]
		planted[leg] = other.planted[leg]
		_lifted[leg] = other._lifted[leg]
	for what: StringName in [&"spot", &"_spot_from", &"_phase", &"_heading", &"_speed", &"_pace", &"_placed", &"_aim", &"_fired", &"_hit", &"crouch", &"side", &"bearing"]:
		set(what, other.get(what))
	_angle.clear()


## Les os de la jambe vont d'une articulation à l'autre. Une jambe qui
## se plie vers l'œil ou le fond raccourcit : chaque os est étiré dans sa longueur seulement.
func _leg(leg: int, alpha: float, elapsed: float, at: Vector2, k: float, origin: Vector2) -> void:
	var foot: Vector3 = feet_to[leg] if planted[leg] else (_feet_from[leg] as Vector3).lerp(feet_to[leg], alpha)
	var hip_rest := pelvis.rest.origin + thighs[leg].rest.origin
	var knee_rest := hip_rest + shins[leg].rest.origin
	var ankle_rest := knee_rest + feet[leg].rest.origin
	var at_hip := pelvis.transform * thighs[leg].rest.origin
	if turned and turned.body_turned():
		at_hip.x = pelvis.position.x + (at_hip.x - pelvis.position.x) * cos(turned.yaw)
	var thigh := (knee_rest.y - hip_rest.y) / metre
	var shin := (ankle_rest.y - knee_rest.y) / metre
	var hip_h := (centre.y - at_hip.y) / metre
	var hip_x := at.x + (at_hip.x - centre.x) / metre
	var sole := (centre.y - ankle_rest.y) / metre
	var ahead := foot.y - at.y
	# Hors de portée, le talon se décolle et la pointe reste au sol.
	var reach := (thigh + shin) * .995
	var heel_h := maxf(sole, hip_h - sqrt(maxf(0.0, reach * reach - ahead * ahead)))
	# Talon levé : la cheville monte, la pointe reste basse, la semelle se voit.
	_toe[leg] = lerpf(_toe[leg], maxf(clampf((heel_h - sole) / .10, 0.0, 1.0), maxf(_push[leg], kneel)) if facing < 0.0 else _push[leg] * (1.0 - kneel), 1.0 - exp(-elapsed / .035))
	var tall := (toes[leg].get_meta(&"end") as Vector2).length() / metre
	var ankle_h := maxf(heel_h, foot.z + lerpf(sole, tall, _toe[leg]))
	var gap := Vector2(ahead, hip_h - ankle_h)
	var far := clampf(gap.length(), absf(thigh - shin) + .01, thigh + shin - .001)
	var bend := acos(clampf((thigh * thigh + far * far - shin * shin) / (2.0 * thigh * far), -1.0, 1.0))
	var angle := atan2(gap.x, gap.y) + facing * bend      # le genou plie du côté où il regarde
	var knee := see(lerpf(hip_x, foot.x, .55), at.y + sin(angle) * thigh, hip_h - cos(angle) * thigh, k, origin)
	var ankle := see(foot.x, foot.y, ankle_h, k, origin)
	var ground_at := see(foot.x, foot.y, foot.z, k, origin)
	knee.y = clampf(knee.y, ankle.y - shin * metre * 1.1, ankle.y - shin * metre * .55)
	knee.y = maxf(knee.y, at_hip.y + thigh * metre * .3)
	if kneel > 0.0:
		knee = knee.lerp(see(foot.x, foot.y + facing * shin * .95, .08, k, origin), kneel)
	if topple > 0.0:
		# Au sol, la jambe ne porte plus : elle suit le bassin, à demi pliée.
		var above := (leg == 0) == (side > 0.0)
		var lay := pelvis.transform * Transform2D(side * (.06 if above else -.02), thighs[leg].rest.origin)
		var fold := lay * Transform2D(side * (-.26 if above else -.03), shins[leg].rest.origin)
		knee = knee.lerp(fold.origin, topple)
		ankle = ankle.lerp(fold * feet[leg].rest.origin, topple)
		ground_at = ground_at.lerp(fold * (feet[leg].rest.origin + Vector2(0, centre.y - ankle_rest.y)), topple)
	_span(thighs[leg], hip_rest, knee_rest, at_hip, knee)
	_span(shins[leg], knee_rest, ankle_rest, knee, ankle)
	var up: bool = _toe[leg] > .5
	flat[leg].visible = not up
	if turned and turned.soles:
		# De trois quarts, les deux bottes pointent du même côté.
		var other: bool = not up and turned.body_turned() and turned.yaw * (1.0 if leg == 0 else -1.0) > .42
		turned.soles[leg].visible = other
		flat[leg].visible = not up and not other
	raised[leg].visible = up
	# Un pied ne s'étire qu'un peu ; sinon sa pointe décolle.
	var rest := toes[leg].get_meta(&"end") as Vector2 if up else Vector2(0, centre.y - ankle_rest.y)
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
	var stand := (centre.y - pelvis.rest.origin.y) / metre
	var deep := at.y - shin * kneel - thigh * prone
	var tall := lerpf(lerpf(stand, thigh + .08, kneel), .15, prone)
	var pitch := prone * PI / 2.0
	var hip := see(at.x, deep, tall, k, origin)
	var neck := see(at.x, deep - sin(pitch) * .5, tall + cos(pitch) * .5, k, origin)
	var sway := pelvis.position - pelvis.rest.origin
	pelvis.position = hip + Vector2(pelvis.rest.origin.x - centre.x + sway.x, 0.0)
	var size := hip.distance_to(neck) / (.5 * metre)
	pelvis.scale = Vector2(lerpf(1.0, .94, prone), size)
	# La tête est ronde : elle ne s'aplatit pas comme le dos.
	head.scale = Vector2(1.0, lerpf(1.0, .62 / size, prone))
	if loose > 0.0:
		var bone := hat.get_parent() as Node2D
		var on := _in_skeleton(bone) * hat.rest
		var land := see(at.x + .85, deep - 1.5, .10 + .55 * sin(PI * loose), k, origin)
		var there := Transform2D(TAU * .94 * loose, Vector2(.85, lerpf(1.0, .7, loose)), 0.0, on.origin.lerp(land, loose))
		hat.transform = _in_skeleton(bone).affine_inverse() * there


## Vu de face, il plie les genoux puis bascule sur le flanc : le corps reste dans le
## plan de l'image, et se tasse un peu parce qu'il est vu d'en haut.
func _topple() -> void:
	var stand := centre.y - pelvis.rest.origin.y
	var sway := pelvis.position - pelvis.rest.origin
	var tall := lerpf(lerpf(stand, stand * .62, kneel), .33 * metre, topple)
	pelvis.position = Vector2(pelvis.rest.origin.x + sway.x + side * .30 * metre * topple, centre.y - tall + sway.y * (1.0 - topple))
	pelvis.rotation = lerpf(pelvis.rotation, side * 1.52, topple)
	pelvis.scale = Vector2(lerpf(1.0, .58, topple), 1.0)
	for bone in droop:
		var lay: Vector2 = bone.get_meta(&"lay")
		bone.rotation = lerpf(bone.rotation, lay.x if side > 0.0 else lay.y, topple)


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

## Bout du canon montré, dans le repère global.
func barrel() -> Vector2:
	for grip in grips:
		if grip.weapon == weapon and grip.aimed:
			return grip.barrel.global_position
	return Vector2.INF


func _arm(now: float, elapsed: float, armed: bool, target: Vector2) -> void:
	# Seul le revolver a un bras au repos ; les autres armes restent en joue.
	var rests := grips.any(func(g: Grip) -> bool: return g.weapon == weapon and not g.aimed)
	var wanted := 1.0 if armed or not _fallen and (not rests or now - _fired < (.6 if facing < 0.0 else .2)) else 0.0
	var swings := Yard.SWING.has(kind)
	_aim = move_toward(_aim, wanted, elapsed / (.20 if swings else .14))
	# Un bras tendu se lève avec les mêmes os que le bras au repos.
	var rested := rests and (_aim <= 0.0 if Yard.SWING.has(kind) else _aim < .5)
	for grip in grips:
		grip.show(false)
	if turned and turned.on:
		_shoulder(now, elapsed, target)
		_snap = false
		return
	var straight := target
	for grip in grips:
		if grip.weapon != weapon or grip.aimed == rested:
			continue
		grip.show(true)
		# Le premier morceau du revolver et du jumeau droit est leur ancien buste.
		if turned and turned.pistols and grip.tip in [&"hero", &"dual"]:
			grip.pieces[0].visible = false
		if grip.tip == &"left" and _other.is_finite():
			target = _other
		elif grip.tip == &"dual":
			target = straight
		var size: float = Yard.TALL[kind] * metre / Yard.DRAWN[kind]
		var tip := Yard.TIPS[grip.tip] * size as Vector2
		if rears and weapon == &"revolver" and Yard.rear(target, size):
			tip = Yard.rear_tip(target, size)
		var arm: Array = Yard.SWING.get(kind, [])
		var from := (arm[0] as Vector2) * size if arm else tip
		var braced := facing < 0.0 and kind == &"hero" and Stance.braced(weapon)
		var twin := facing < 0.0 and kind == &"hero" and Stance.used and weapon == &"dual"
		if weapon == &"dual" and turned:
			for piece in grip.pieces:
				piece.self_modulate.a = turned.twin_opacity(grip.tip)
		if braced:
			from = Stance.stock(weapon, _turn, _flank()) * size
		elif twin and not _snap:
			var cap_ := Stance.cap(target, size, bearing)
			if turned and turned.pistols and not _other.is_finite():
				cap_ = turned.yaw
			var pivot := Stance.twin_stock(cap_, grip.tip) * size
			var direction := (target - pivot).normalized() if target.is_finite() else Vector2(sin(bearing), -cos(bearing))
			var presented := pivot + direction * Stance.twin_reach(pivot, target, size)
			# Après le recul, les mains reviennent dans la pose de visée liée au buste.
			tip = tip.lerp(presented, smoothstep(0.0, .14, now - _fired))
			from = tip
		var wanted_angle := atan2(target.x - from.x, from.y - target.y) if target.is_finite() else bearing
		var angle: float = wanted_angle
		if _angle.has(grip) and not _snap:
			# Par le haut pour Vesper, par le bas pour qui lui fait face : jamais à travers le dos.
			var turn := 0.0 if facing < 0.0 else PI
			angle = turn + lerpf(wrapf(_angle[grip] - turn, -PI, PI), wrapf(wanted_angle - turn, -PI, PI), 1.0 - exp(-elapsed / .05))
		_angle[grip] = angle
		if profile:
			# De profil le bras se voit en entier : il part de sa propre épaule.
			var from_here := grip.upper.rest.origin + (grip.upper.get_parent() as Bone2D).rest.origin + pelvis.rest.origin - centre
			angle = atan2(target.x - from_here.x, from_here.y - target.y) if target.is_finite() else PI / 2.0
			tip = from_here + Vector2(sin(angle), -cos(angle)) * (grip.fore.rest.origin + grip.hand.rest.origin + grip.barrel.position).length() * .92
		elif arm:
			tip = from + Vector2(sin(angle), -cos(angle)) * float(arm[1]) * size
		var chest := _in_skeleton(grip.upper.get_parent())
		grip.braced = Stance.length(weapon, _turn, _flank()) if braced else 0.0
		if braced:
			tip = from + Vector2(sin(angle), -cos(angle)) * Stance.reach(weapon) * grip.braced * size
		if _fan > 0.0 and grip.tip == &"hero":
			tip += HIP * smoothstep(0.0, 1.0, _fan)
		grip.roll = _flip if rolls else 1.0
		if braced and _flank() < 0.0:
			# Buste en miroir : le bras se calcule comme à droite, dans l'image retournée.
			var mirror := Transform2D(Vector2(-1, 0), Vector2(0, 1), Vector2(2.0 * centre.x, 0))
			grip.hold(mirror * chest, mirror * (tip + centre + _sunk), -angle, recoil, _aim)
		else:
			# Un bras qui se lève démarre et s'arrête en douceur.
			var shoulder_span := cos(turned.yaw) if turned and turned.pistols and weapon == &"dual" else 1.0
			grip.hold(chest, tip + centre + _sunk, angle, recoil, smoothstep(0.0, 1.0, _aim) if swings else _aim, shoulder_span)
		if free_arm and weapon == &"revolver":
			_hammer(chest, tip + centre + _sunk, angle)
	for i in support_at.size():
		_support(i)
	_snap = false


## La main libre passe devant lui, donc derrière son buste, et balaie le chien à chaque coup.
func _hammer(chest: Transform2D, muzzle: Vector2, angle: float) -> void:
	var out := _fan > .5
	var torso := free_sleeve.get_parent().get_node(^"torso") as Node
	if out != (free_sleeve.get_index() < torso.get_index()):
		free_sleeve.get_parent().move_child(free_sleeve, torso.get_index() if out else torso.get_index() + 1)
	if _fan <= 0.0:
		return
	if not _palm:
		_palm = Bone2D.new()
		_palm.rest = Transform2D(0.0, Vector2(9.0, 147.0))
	var upper := free_arm[0]
	var fore := free_arm[1]
	var was := [upper.transform, fore.transform]
	Grip.bend(chest, chest * upper.rest.origin, muzzle + (HAMMER + Vector2(0.0, 46.0) * recoil).rotated(angle), upper, fore, _palm)
	upper.transform = (was[0] as Transform2D).interpolate_with(upper.transform, _fan)
	fore.transform = (was[1] as Transform2D).interpolate_with(fore.transform, _fan)


func _exit_tree() -> void:
	if _palm:
		_palm.free()


## Arme à deux mains : l'arme est posée sur la ligne de tir, les bras la rejoignent.
func _shoulder(now: float, elapsed: float, target: Vector2) -> void:
	var grip: Grip = grips.filter(func(g: Grip) -> bool: return g.weapon == weapon)[0]
	var size: float = Yard.TALL[kind] * metre / Yard.DRAWN[kind]
	# L'arme passe d'une épaule à l'autre devant lui, donc cachée ; au tir, elle y est déjà.
	var part := (1.0 if side_to > 0.0 else 0.0) if _snap else (turned.side + 1.0) / 2.0
	var from := Stance.stock(weapon, _turn, -1.0).lerp(Stance.stock(weapon, _turn, 1.0), part) * size
	var angle := atan2(target.x - from.x, from.y - target.y) if target.is_finite() else bearing
	if _angle.has(grip) and not _snap:
		angle = lerp_angle(_angle[grip], angle, 1.0 - exp(-elapsed / .05))
	_angle[grip] = angle
	var length := Stance.length(weapon, _turn, side_to)
	var tip := from + Vector2(sin(angle), -cos(angle)) * Stance.reach(weapon) * length * size
	if weapon == &"shotgun":
		var phase := (now - pump_start) / pump_span if pump_span > 0.0 else 0.0
		turned.cycle_pump(phase)
	else:
		turned.work(now, _fired)
	if loading > 0.0 and loading < 1.0:
		turned.load_up(loading)
	var bust := head.get_parent() as Bone2D
	var chest := _in_skeleton(bust) * Transform2D(0.0, -(bust.rest.origin + pelvis.rest.origin))
	var gun := turned.pose(weapon, chest, tip + centre + _sunk, angle, length, recoil)
	# Les os du bras de dos suivent l'arme : son bout sert à la lueur du tir.
	grip.hand.transform = _in_skeleton(grip.fore).affine_inverse() * gun * Transform2D(0.0, turned.muzzle - grip.barrel.position)


func _support(i: int) -> void:
	var arm: Array[Bone2D] = support.slice(i * 3, i * 3 + 3)
	for bone in arm:
		bone.transform = bone.rest
	var chest := _in_skeleton(arm[0].get_parent())
	var shoulder := chest * arm[0].position
	var gun := _in_skeleton(carried)
	var longest := STRETCH * (arm[1].position.length() + arm[2].position.length())
	var at := support_at[i]
	for n in 9:
		if (gun * at).distance_to(shoulder) <= longest:
			break
		at += support_slide[i] / 8.0
	var fore := Grip.bend(chest, shoulder, gun * at, arm[0], arm[1], arm[2])
	arm[2].transform = fore.affine_inverse() * gun * Transform2D(0.0, at)
