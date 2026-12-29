class_name BaronLook
extends RefCounted
## Le Baron à l'écran : une image par posture, et le mouvement fait par le code. Chaque attaque a
## sa préparation et son coup : salve (recul), frappe (il se hisse puis s'écrase), main tendue
## (il penche et tremble), coup au contact (il s'arme puis bondit), vanne (il la tourne).

const ART := "res://personnages/baron/%s.webp"
const UNIT := 512.0          # hauteur de l'image d'un Baron debout

static var _art := {}

var shot := -9.0             # horloge du dernier départ de salve, de frappe, de coup
var slammed := -9.0
var punched := -9.0
var closing := -9.0          # horloge où il a commencé à fermer la vanne
var toward := Vector2.ZERO   # écran : où part le coup au contact


static func art(name: String) -> Texture2D:
	if not _art.has(name):
		_art[name] = load(ART % name)
	return _art[name]


static func actor() -> Actor:
	var figure := Actor.new().setup(art("armure"), null, 1, 1)
	figure.set_meta(&"look", BaronLook.new())
	return figure


func draw(figure: Actor, foe: Body.Foe, world: World, alpha: float, now: float, clock: float) -> void:
	var mind := Baron.mind_of(foe)
	figure.position = figure.from.lerp(figure.to, alpha)
	figure.modulate.a = clampf(foe.age / .3, 0.0, 1.0)
	var pose := "armure" if mind.phase == 1 else "ferme" if mind.phase == 2 else "nu"
	var stretch := 1.0 + .012 * sin(clock * 2.2)
	var skew := 0.0
	var shift := Vector2.ZERO
	var grow := 1.0
	var tall := Yard.height(figure.position.y, Yard.TALL[Baron.TYPE])
	var wind := clampf(1.0 - foe.telegraph / 1.2, 0.0, 1.0) if foe.telegraph > 0.0 else 0.0
	var since := clock - shot
	if mind.action == &"salvo" or since < .3:
		pose = "vise"
		skew = -.04 * wind
		if since < .3:
			shift.y = -tall * .03 * (1.0 - since / .3)
			stretch -= .05 * (1.0 - since / .3)
	elif mind.action == &"slam":
		pose = "frappe"
		stretch += .07 * wind
		shift.y = -tall * .08 * wind
	elif clock - slammed < .4:
		pose = "frappe"
		stretch -= .2 * (1.0 - (clock - slammed) / .4)
	elif mind.action in [&"reach", &"pull"]:
		pose = "tend"
		skew = sin(clock * 38.0) * (.015 if mind.action == &"pull" else .006)
		grow = 1.04 if mind.action == &"pull" else 1.0 + .04 * wind
	elif clock - closing < 1.3:
		pose = "vanne"
		skew = sin(clock * 10.0) * .07
		shift.x = sin(clock * 10.0) * tall * .02
	elif mind.action == &"walk":
		var step := sin(Footing.metres(foe.pos).length() * 4.5 + clock * 5.0)
		shift.y = -absf(step) * tall * .025
		skew = step * .03
	elif mind.action == &"aim":
		# Il s'arme : ramassé, le buste en arrière.
		stretch -= .09 * wind
		skew = -.08 * wind
		grow = 1.0 - .03 * wind
	elif mind.action == &"dazed":
		skew = sin(clock * 3.0) * .09
		stretch -= .08 - .02 * sin(clock * 6.0)
	var lunge := clock - punched
	if lunge < .35:
		var reach := sin(PI * lunge / .35)
		shift += (toward - figure.position) * .7 * reach
		grow = 1.0 + .16 * reach
		skew = .1 * reach
	var texture := art(pose)
	(figure.body.texture as CanvasTexture).diffuse_texture = texture
	var size := texture.get_size()
	var width := tall * grow * size.x / UNIT
	figure.pose(0, width, .5 * size.y / size.x)
	figure.squash(stretch, skew)
	figure.body.position += shift
	figure.paint.set_shader_parameter(&"flash", .32 * maxf(0.0, 1.0 - (now - foe.hurt_at) / .15))
	figure.ground(Yard.height(figure.position.y, 1.3))
