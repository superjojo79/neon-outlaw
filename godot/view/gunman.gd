class_name Gunman
extends Actor
## Personnage articulé à l'écran : Vesper, un bandit ou un tireur d'élite. La scène de `personnages/`
## contient le dessin et les animations, ProceduralMotion les appuis.

const SCENES := {
	&"hero": preload("res://personnages/vesper/Vesper.tscn"),
	&"bandit": preload("res://personnages/bandit/Bandit.tscn"),
	&"sniper": preload("res://personnages/sniper/face/Sniper.tscn"),
	&"robot": preload("res://personnages/robot/Robot.tscn"),
	&"enforcer": preload("res://personnages/enforcer/face/Enforcer.tscn"),
	&"marshal": preload("res://personnages/marshal/face/Marshal.tscn"),
	&"masked": preload("res://personnages/masked/face/Masked.tscn"),
	&"vane": preload("res://personnages/vane/face/Vane.tscn"),
	&"veuve": preload("res://personnages/veuve/face/Veuve.tscn"),
}
## Nouveau dessin de Vesper (art/vesper2.py), mêmes os et animations. Réglage « Nouveau Vesper ».
const NEW_HERO := preload("res://personnages/vesper2/Vesper2.tscn")
static var chosen := false
## Le panneau de défaite attend la fin de la chute, en secondes.
const FALL := 1.3

## Autres vues d'un personnage, selon le côté où il se tourne. Sans entrée : toujours de face.
const VIEWS := {
	&"bandit": {&"back": preload("res://personnages/bandit/dos/BanditDos.tscn"), &"side": preload("res://personnages/bandit/profil/BanditProfil.tscn")},
	&"sniper": {&"back": preload("res://personnages/sniper/dos/SniperDos.tscn"), &"side": preload("res://personnages/sniper/profil/SniperProfil.tscn")},
	&"enforcer": {&"back": preload("res://personnages/enforcer/dos/EnforcerDos.tscn"), &"side": preload("res://personnages/enforcer/profil/EnforcerProfil.tscn")},
	&"robot": {&"back": preload("res://personnages/robot/dos/RobotDos.tscn"), &"side": preload("res://personnages/robot/profil/RobotProfil.tscn")},
	&"marshal": {&"back": preload("res://personnages/marshal/dos/MarshalDos.tscn"), &"side": preload("res://personnages/marshal/profil/MarshalProfil.tscn")},
	&"masked": {&"back": preload("res://personnages/masked/dos/MaskedDos.tscn"), &"side": preload("res://personnages/masked/profil/MaskedProfil.tscn")},
	&"vane": {&"back": preload("res://personnages/vane/dos/VaneDos.tscn"), &"side": preload("res://personnages/vane/profil/VaneProfil.tscn")},
	&"veuve": {&"back": preload("res://personnages/veuve/dos/VeuveDos.tscn"), &"side": preload("res://personnages/veuve/profil/VeuveProfil.tscn")},
}
const TURN := 11.0          # demi-tour, en radians par seconde
const SLIM := .55           # largeur au moment de changer de vue
const KEEP := .22           # marge avant de changer de côté, en radians

var watch := Vector2.INF    # but au sol, en mètres
var yaw := 0.0              # 0 : vers l'œil, PI : vers le fond, positif vers la droite
var _goal := 0.0
var _views := {}
var _view := &"front"
var _turned := false
var motion: ProceduralMotion
var fresh := false          # Vesper : porte le nouveau dessin
var _now := NAN


func _init(kind: StringName) -> void:
	fresh = kind == &"hero" and chosen
	var figure: Node2D = (NEW_HERO if fresh else SCENES[kind]).instantiate()
	add_child(figure)
	motion = figure.get_node(^"Appuis")
	paint = (figure.get_node(^"Dessin/Pieces/torso") as Sprite2D).material
	if VIEWS.has(kind):
		_views[&"front"] = [figure, motion]
		for view: StringName in VIEWS[kind]:
			var other: Node2D = VIEWS[kind][view].instantiate()
			other.visible = false
			add_child(other)
			# Une seule matière : lumière, liseré et éclat restent communs.
			for piece: CanvasItem in other.find_children("*", "Sprite2D") + other.find_children("*", "Polygon2D"):
				if piece.name != &"Ombre":
					piece.material = paint
			_views[view] = [other, other.get_node(^"Appuis")]


## `now` : temps de l'animation ; `sim` : temps de la simulation à l'image.
func play(who: Body, alpha: float, now: float, sim: float, down: bool, armed: bool, target := Vector2.INF) -> void:
	var elapsed := now - _now
	_now = now
	if _views:
		_face(who, clampf(elapsed, 0.0, .1) if is_finite(elapsed) else 0.0, down, armed)
	motion.present(self, alpha, sim, clampf(elapsed, 0.0, .1) if is_finite(elapsed) else 0.0, who, down, armed, target)


## Se tourne vers sa marche, ou vers son but quand il s'arrête ou vise, en passant par le profil.
func _face(_who: Body, elapsed: float, down: bool, armed: bool) -> void:
	var toward := motion._heading if motion._speed > .5 and not armed else watch - motion.spot if watch.is_finite() else Vector2.DOWN
	if down:
		_goal = 0.0              # il tombe de face, comme sa pose à terre
	elif toward.length() > .05:
		var way := atan2(toward.x, toward.y)
		if absf(angle_difference(_goal, way)) > PI / 4.0 + KEEP:
			_goal = snappedf(way, PI / 2.0)
	if not _turned:
		_turned = true
		yaw = _goal
	var gap := angle_difference(yaw, _goal)
	yaw = wrapf(yaw + clampf(gap, -TURN * elapsed, TURN * elapsed), -PI, PI)
	var deep := absf(cos(yaw))
	var view := &"side" if deep < .7071 else &"front" if cos(yaw) > 0.0 else &"back"
	if view != _view:
		var old: Array = _views[_view]
		var new: Array = _views[view]
		(new[1] as ProceduralMotion).adopt(motion)
		(new[1] as ProceduralMotion).weapon = motion.weapon
		(old[0] as Node2D).visible = false
		(new[0] as Node2D).visible = true
		_view = view
		motion = new[1]
	motion.way = signf(sin(yaw)) if view == &"side" else 1.0
	var open := absf(sin(yaw)) if view == &"side" else deep
	motion.narrow = lerpf(SLIM, 1.0, smoothstep(.70, 1.0, open))


## Éclat du coup reçu, de 1 à 0 en `length` secondes.
func flare(strength: float, age: float, length: float) -> void:
	paint.set_shader_parameter(&"flash", strength * maxf(0.0, 1.0 - age / length))
