class_name Cole
extends RefCounted
## Cole, marshal corrompu et maître de l'arc 1. Il se bat comme un tireur en duel, avec trois gestes,
## tous annoncés : le tir ajusté (un trait rouge, figé), l'éventail (trois traits, quand Vesper est près)
## et la recharge. Après `after` salves il recharge sur place, à découvert : c'est le moment de le frapper.
## Le reste du temps son manteau et son bras amortissent les coups. À mi-vie, le tir ajusté double.
## Aucune arme n'est exigée, aucun bouton ajouté. Distances en mètres, durées en secondes.

## Tir ajusté : visée, dégâts en part d'un tir ordinaire, vitesse de la balle.
const AIMED := {lead = 1.05, harm = 2.0, speed = 420.0}
const AGAIN := .60                 # visée du second tir ajusté, à mi-vie
## Éventail : sous `near` mètres. Il punit la charge : trois balles, plus fortes de près.
const FAN := {near = 7.5, lead = .65, harm = 1.3, spread = .2}
const AFTER := 2                   # salves avant de recharger
const RELOAD := 2.6
const HEALTH := 3.1                # vie, en multiple de celle d'un marshal ordinaire : un duel, pas une formalité
## Part des dégâts reçus : en garde, et pendant la recharge.
const GUARD := .65
const OPEN := 1.8
const RAGE := .5                   # part de sa vie sous laquelle le tir ajusté double


static func factor(foe: Body.Foe) -> float:
	if foe.type != &"marshal" or not foe.mind:
		return 1.0
	return OPEN if reloading(foe) else GUARD


static func reloading(foe: Body.Foe) -> bool:
	return foe.mind != null and (foe.mind as Skirmish.Mind).state == &"reload"


static func raging(foe: Body.Foe) -> bool:
	return foe.hp <= foe.max_hp * RAGE


## Commence à viser : éventail si Vesper est près, tir ajusté sinon.
static func ready(world: World, foe: Body.Foe, mind: Skirmish.Mind) -> void:
	mind.heavy = Footing.metres(foe.pos).distance_to(Footing.metres(world.hero.pos)) >= FAN.near
	if mind.heavy:
		_lock(world, foe, AIMED.lead)
	else:
		foe.telegraph = Skirmish.lead(world, FAN.lead)
		foe.aim_point = null


## Le point visé est figé au début du geste : le quitter suffit.
static func _lock(world: World, foe: Body.Foe, lead: float) -> void:
	var at := Yard.project(world.hero.pos)
	foe.telegraph = Skirmish.lead(world, lead)
	foe.aim_line = at.y
	foe.aim_point = Vec.new(at.x, world.hero_chest().y)


## La salve vient de partir.
static func fired(world: World, foe: Body.Foe, mind: Skirmish.Mind) -> void:
	if mind.heavy and not mind.again and raging(foe):
		mind.again = true
		_lock(world, foe, AGAIN)
		return
	mind.again = false
	mind.salvos += 1
	if mind.salvos >= AFTER:
		mind.salvos = 0
		mind.snap = false
		mind.state = &"reload"
		mind.left = RELOAD
		world.events.append({type = &"cole", what = &"reload", foe = foe})


## Angles de la salve autour du cap, et [vitesse, rayon, dégâts] de chaque balle.
static func fan(mind: Skirmish.Mind) -> Array:
	return [0.0] if mind.heavy else [-FAN.spread, 0.0, FAN.spread]


static func shot(world: World, mind: Skirmish.Mind) -> Array:
	var damage := float(world.config.enemy_damage)
	return [AIMED.speed, 7.0, roundf(damage * AIMED.harm)] if mind.heavy else [245.0, 6.0, roundf(damage * FAN.harm)]
