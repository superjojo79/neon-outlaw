class_name Turned
extends Node
## Le buste et le manteau tournent selon des vues peintes fondues entre elles.
## Pour le pompe et la carabine, les bras vont jusqu'à l'arme placée par Stance.
## Le revolver et les jumeaux gardent leurs propres bras et canons.
## Longueurs en unités du dessin.

const EASE := .07                      # retard du corps sur l'arme, en secondes
const CROSS := .16                     # l'arme passe d'une épaule à l'autre, en secondes
const REST := 14.0                     # corps tourné, en degrés, quand il vise tout au fond
const FOLLOW := .78                    # part du cap que le corps suit
const FRONT := 25.0                    # au-delà, à droite, l'arme passe devant lui
const SPINE := 654.0
const SHOULDER := Vector2(134, 352)    # demi-largeur et hauteur des épaules
const AXIS := deg_to_rad(62.0)         # cap du canon dessiné
const BACK := 26.0                     # recul de l'arme
const RISE := .09
const REACH := 225.0                   # avant-bras le plus long, quand l'arme change d'épaule
const LEVER := Vector2(.08, .50)       # levier ou pompe : départ après le tir, durée
## Manche et avant-bras dessinés, du haut vers le bas.
const SLEEVE: Array[Vector2] = [Vector2(482, 392), Vector2(448, 556)]
const FORE: Array[Vector2] = [Vector2(452, 548), Vector2(420, 715)]

@export var step := 5.0
@export var last := 60.0
@export var coats: Array[Polygon2D]
@export var chests: Array[Sprite2D]
@export var coat_at: PackedVector2Array      # coin de chaque vue sur la planche
@export var chest_at: PackedVector2Array
@export var gun_back: Sprite2D
@export var gun_front: Sprite2D
## Par arme : case de la planche, coin et bout du canon sur le dessin, longueur depuis la crosse.
@export var guns := {}
@export var sleeves: Array[Sprite2D]         # derrière, entre buste et tête, devant
@export var fores: Array[Sprite2D]           # derrière sur l'arme, devant, derrière sous l'arme
@export var soles: Array[Sprite2D]           # bottes de l'autre côté, une par pied
@export var hidden: Array[CanvasItem]        # pièces du buste de dos
@export var arts := {}                       # bras droit distinct du gauche : case et coin, par nom

var on := false
var pistols := false
var weapon := &""
var muzzle := Vector2.ZERO
var yaw := 0.0                               # cap du corps, en radians
var side := 1.0                              # épaule qui porte l'arme, en passant par 0
var lever := 0.0
var hands: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]   # gauche, droite
var line: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]    # crosse et bout du canon
var port := Vector2.ZERO                         # fenêtre d'éjection, dans les coordonnées du squelette
var _pump_back := 0.0
var stretch := 1.0                           # plus long des bras montrés, en part du dessin
var _fired := -INF
var _pause := .8


func show(value: bool) -> void:
	on = value
	if on:
		pistols = false
	_show_body(body_turned())
	for item: CanvasItem in sleeves + fores + [gun_back, gun_front]:
		item.visible = on
	if on:
		for item: CanvasItem in hidden.slice(3):
			item.visible = false


func body_turned() -> bool:
	return on or pistols


func _show_body(value: bool) -> void:
	for item: CanvasItem in coats + chests:
		item.visible = value
	for item: CanvasItem in hidden.slice(0, 3):
		item.visible = not value


func pivot_pistols(cap: float, elapsed: float, mirror: float) -> void:
	pistols = true
	_show_body(true)
	var limit := deg_to_rad(last)
	yaw = lerpf(yaw, clampf(cap, -limit, limit), 1.0 - exp(-elapsed / EASE))
	_view(coats, coat_at, yaw)
	# Le revolver miroir retourne déjà l'os du torse ; choisir la vue inverse localement.
	_view(chests, chest_at, yaw * mirror)


## Le bras et le pistolet du côté opposé disparaissent derrière la silhouette en pivotant.
func twin_opacity(barrel: StringName) -> float:
	var far := yaw if barrel == &"left" else -yaw
	return 1.0 - smoothstep(deg_to_rad(15.0), deg_to_rad(42.0), far) if pistols else 1.0


func hide_pistols() -> void:
	if pistols:
		pistols = false
		_show_body(on)


## Retour au dessin de dos pour la chute.
func settle(elapsed: float) -> bool:
	yaw = move_toward(yaw, 0.0, elapsed * 9.0)
	return yaw == 0.0


func follow(cap: float, flank: float, elapsed: float, snap: bool) -> void:
	side = flank if snap and signf(side) == flank else move_toward(side, flank, elapsed * 2.0 / CROSS)
	var wanted := deg_to_rad(clampf(REST + rad_to_deg(maxf(0.0, cap * flank)) * FOLLOW, 0.0, last)) * flank
	yaw = lerpf(yaw, wanted, 1.0 - exp(-elapsed / EASE))


## Levier d'armement entre deux coups. Il ne retient jamais le tir suivant, qui le coupe.
func work(now: float, fired: float) -> void:
	if fired > _fired:
		_pause = clampf(fired - _fired, .2, .9)
		_fired = fired
	var long := minf(LEVER.y, _pause - LEVER.x - .06)
	# Le geste marque un temps au plus loin, pour se lire.
	lever = smoothstep(0.0, .8, sin(PI * clampf((now - _fired - LEVER.x) / maxf(long, .05), 0.0, 1.0)))


## Attaque spéciale : deux grands coups de pompe, bien lisibles.
func load_up(part: float) -> void:
	lever = smoothstep(0.0, .7, sin(PI * fposmod(part * 2.0, 1.0)))


## `chest` : buste, `hips` : bassin, écartés de leur repos. `tip` : bout du canon. Rend la place de l'arme.
func pose(held: StringName, chest: Transform2D, tip: Vector2, cap: float, length: float, recoil: float) -> Transform2D:
	var made: Array = guns[held]
	if held != weapon:
		weapon = held
		muzzle = made[2]
		gun_back.region_rect = made[0]
		gun_front.region_rect = made[0]
	var pump := lever if held == &"shotgun" else 0.0
	var crank := maxf(0.0, lever - pump)
	var cs := cos(yaw)
	var sn := sin(yaw)
	_view(coats, coat_at, yaw)
	_view(chests, chest_at, yaw)
	var left := clampf(.5 - side, 0.0, 1.0)
	var right := clampf((rad_to_deg(yaw) - 14.0) / 14.0, 0.0, 1.0)
	var over := rad_to_deg(yaw) > FRONT and side > 0.0
	# L'arme : son bout reste sur la ligne de tir ; le recul et le levier la font céder ensuite.
	cap -= signf(side) * (RISE * recoil - .26 * pump) + .42 * crank
	var d := Vector2(sin(cap), -cos(cap))
	tip -= d * (BACK * recoil + 26.0 * lever)
	var full: float = made[3] * length
	var pump_back := _pump_back if held == &"shotgun" else 0.0
	var stock := tip - d * full
	# Le fût coulisse franchement vers la crosse, puis marque un temps avant de revenir.
	port = stock.lerp(tip, .38) + Vector2(d.y, -d.x) * 13.0 * signf(side)
	var away := Vector2(sin(AXIS), -cos(AXIS))
	var gun := limb(muzzle - away * float(made[3]), muzzle, stock, tip - d * full * .075 * pump_back, 1.0, side < 0.0)
	gun_front.visible = over
	gun_back.visible = not over
	for sprite: Sprite2D in [gun_back, gun_front]:
		sprite.transform = gun * Transform2D(0.0, Vector2(2, 2), 0.0, made[1])
	var at_r := chest * Vector2(SPINE + SHOULDER.x * cs, SHOULDER.y + 8.0 * maxf(0.0, sn))
	var at_l := chest * Vector2(SPINE - SHOULDER.x * cs, SHOULDER.y + 8.0 * maxf(0.0, -sn))
	# Main droite au pontet. À gauche, il la porte plus en avant : elle dépasse du menton.
	var flat := absf(d.x)
	var grip := stock + d * full * lerpf(lerpf(.04, .20, right), lerpf(.56, .42, minf(1.0, absf(d.x) * 1.6)), left) + Vector2(38.0 * left * (1.0 - minf(1.0, absf(d.x) * 1.6)), 14)
	grip += Vector2(-d.x * 24.0, 46.0) * crank
	# Main gauche sous le fût.
	var hold := stock + d * full * lerpf(lerpf(.42, .50, right), lerpf(.64, .70, flat), left) + Vector2(4, 14)
	# La pompe : la main gauche tire le fût vers elle, puis le renvoie.
	hold -= d * full * (.30 + .16 * pump_back) * pump
	var elbow_r := (at_r + Vector2(70, 80)).lerp(grip + Vector2(26, 96), left) + Vector2(4, 12) * lever
	var elbow_l := (hold + Vector2(-60, 110)).lerp(hold + Vector2(-28, 124), right).lerp(hold + Vector2(lerpf(-58.0, 34.0, flat), lerpf(112.0, 136.0, flat)), left)
	var facing_left := left > .5
	elbow_r = grip + (elbow_r - grip).limit_length(REACH)
	elbow_l = hold + (elbow_l - hold).limit_length(REACH)
	hands = [hold, grip]
	line = [stock, tip]
	stretch = 0.0
	fores[0].visible = facing_left
	fores[2].visible = not facing_left
	sleeves[1].visible = facing_left
	sleeves[2].visible = not facing_left
	# Le bras droit est celui de la crosse : au fond et en appui quand il vise à gauche.
	if facing_left:
		_dress(sleeves[0], "sleeve_far", true)
		_dress(fores[0], "fore_far", true)
		_dress(sleeves[1], "sleeve", false)
		_dress(fores[1], "fore", false)
	else:
		_dress(sleeves[0], "sleeve_far", false)
		_dress(fores[2], "fore_far", false)
		_dress(sleeves[2], "sleeve", true)
		_dress(fores[1], "fore", true)
	if facing_left:
		_arm(sleeves[0], SLEEVE, _near(at_r + Vector2(-8, 12), elbow_r), elbow_r, 1.0, true)
		_arm(fores[0], FORE, elbow_r, grip, 1.0, true)
		_arm(sleeves[1], SLEEVE, _near(at_l + Vector2(24, -8), elbow_l, 225.0), elbow_l, 1.35, false)
		_arm(fores[1], FORE, elbow_l + Vector2(6, 4), hold, .95, false)
	else:
		_arm(sleeves[0], SLEEVE, _near(at_l.lerp(Vector2(SPINE + 40.0, at_l.y + 44.0), right), elbow_l), elbow_l, 1.0, false)
		_arm(fores[2], FORE, elbow_l, hold, 1.0, false)
		_arm(sleeves[2], SLEEVE, _near(at_r + Vector2(-24, -2), elbow_r, 225.0), elbow_r, 1.12, true)
		_arm(fores[1], FORE, elbow_r, grip, 1.0, true)
	return gun


## Course du cycle : recul, arrêt d'éjection, puis retour.
func cycle_pump(part: float) -> void:
	_pump_back = _pump(part)
	lever = _pump_back


func _pump(part: float) -> float:
	if part < .15 or part > 1.0:
		return 0.0
	if part < World.PUMP_OPEN:
		return smoothstep(.15, World.PUMP_OPEN, part)
	if part <= .65:
		return 1.0
	return 1.0 - smoothstep(.65, 1.0, part)


func _view(pair: Array, at: PackedVector2Array, cap: float) -> void:
	var where := clampf((rad_to_deg(cap) + last) / step, 0.0, at.size() - 1.001)
	var first := int(where)
	for i in 2:
		var spot := at[first + i]
		if pair[i] is Polygon2D:
			(pair[i] as Polygon2D).texture_offset = spot
		else:
			(pair[i] as Sprite2D).region_rect.position = spot
	(pair[1] as CanvasItem).self_modulate.a = where - first
	(pair[1] as CanvasItem).visible = where - first > .02


func _dress(sprite: Sprite2D, part: String, right: bool) -> void:
	if arts.is_empty():
		return
	var art: Array = arts[StringName(part + ("_r" if right else ""))]
	sprite.region_rect = art[0]
	sprite.set_meta(&"corner", art[1])


## Le haut du bras est caché par le buste ou l'écharpe : il part d'où il peut sans s'étirer.
func _near(shoulder: Vector2, elbow: Vector2, most := 200.0) -> Vector2:
	return elbow + (shoulder - elbow).limit_length(most)


func _arm(sprite: Sprite2D, drawn: Array[Vector2], a: Vector2, b: Vector2, wide: float, flip: bool) -> void:
	stretch = maxf(stretch, a.distance_to(b) / drawn[0].distance_to(drawn[1]))
	sprite.transform = limb(drawn[0], drawn[1], a, b, wide, flip) * Transform2D(0.0, Vector2(2, 2), 0.0, sprite.get_meta(&"corner"))


## Pose un dessin dont l'axe va de `a` à `b` sur `to_a`, `to_b` ; `wide` : largeur, `flip` : retourné autour de l'axe.
static func limb(a: Vector2, b: Vector2, to_a: Vector2, to_b: Vector2, wide: float, flip: bool) -> Transform2D:
	var u := (b - a).normalized()
	var q := (to_b - to_a).normalized() * to_a.distance_to(to_b) / a.distance_to(b)
	var v := u.orthogonal()
	var r := (to_b - to_a).normalized().orthogonal() * (-wide if flip else wide)
	var made := Transform2D(q * u.x + r * v.x, q * u.y + r * v.y, Vector2.ZERO)
	made.origin = to_a - made * a
	return made
