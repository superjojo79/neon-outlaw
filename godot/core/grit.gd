class_name Grit
extends RefCounted
## Mode « Aguerri », arcs 2 à 5 : les ennemis répondent à l'équipement de Vesper. Mesuré : sans aucun achat
## ces arcs y sont durs, équipé ils ne l'étaient plus (les ennemis mouraient avant de tirer). Sans équipement,
## rien ne change. Le mode normal et l'arc 1 ne sont pas touchés.

## Par arc. `hp` : part du surcroît de puissance de feu rendue en vie aux ennemis ; `boss` : vie des chefs en
## plus, en multiple ; `harm` : dégâts en plus ; `crowd` : ennemis de plus à la fois. La montée est voulue.
const ARCS := {
	2: {hp = .45, boss = 1.3, harm = 1.1, crowd = 1},
	3: {hp = .7, boss = 1.8, harm = 1.0, crowd = 1},
	4: {hp = .9, boss = 2.1, harm = 1.5, crowd = 2},
	5: {hp = .75, boss = 2.0, harm = 1.5, crowd = 1},
}
const HASTE := .12          # visées raccourcies, par unité de surcroît
const HASTE_MAX := .2
const CROWD := .7           # surcroît à partir duquel `crowd` s'applique
const ARMOR := .025         # dégâts ennemis en plus, par point d'armure
const SHIELD := .003        # et par point de bouclier
const DEFENCE_MAX := .2


## Surcroît de puissance de feu sur un Vesper sans rien : 0 = celui du départ.
static func edge(world: World) -> float:
	var fire := (world.hero_damage + (3.0 if world._gunslinger >= 1 else 0.0)) / 12.0
	fire *= (world.hero_rate + (.7 if world._gunslinger >= 2 else 0.0)) / 4.0
	if world._gunslinger >= 3:
		fire *= 1.16                  # un tir sur quatre frappe à 1,65
	fire *= 1.0 + .25 * (world.hero_volley - 1)      # ne sert qu'au revolver
	for bonus: float in world.hero_power.values():
		fire *= 1.0 + bonus * .25     # chaque ajout ne sert qu'à une arme
	return maxf(0.0, fire - 1.0)


static func harden(world: World, arc: int) -> void:
	if not world.veteran or not ARCS.has(arc):
		return
	var plan: Dictionary = ARCS[arc]
	var more := edge(world)
	var geared := minf(1.0, more)      # les suppléments propres à l'arc viennent avec l'équipement
	world.grit = true
	world.grit_gear = geared
	world.foe_toughness = 1.0 + float(plan.hp) * more
	world.boss_toughness = lerpf(1.0, plan.boss, geared)
	world.foe_haste = 1.0 - minf(HASTE_MAX, HASTE * more)
	world.foe_harm = lerpf(1.0, plan.harm, geared) * (1.0 + minf(DEFENCE_MAX, ARMOR * world.hero_armor + SHIELD * world.max_shield))
	if more >= CROWD and world.config.has("cap"):
		world.config = world.config.merged({cap = int(world.config.cap) + int(plan.crowd)}, true)
