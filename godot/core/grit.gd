class_name Grit
extends RefCounted
## Mode « Aguerri », arcs 2 et 3 : les ennemis répondent à l'équipement de Vesper. Mesuré : sans aucun achat
## ces arcs y sont durs, équipé ils ne l'étaient plus (les ennemis mouraient avant de tirer). Sans équipement,
## rien ne change. Le mode normal et les arcs 1, 4 et 5 ne sont pas touchés.

const ARCS := [2, 3]
const HP := {2: .4, 3: .8}   # part du surcroît de puissance de feu rendue en vie aux ennemis, par arc
const HASTE := .12          # visées raccourcies, par unité de surcroît
const HASTE_MAX := .12
const CROWD := .7          # à partir de ce surcroît, un ennemi de plus à la fois
const ARMOR := .025         # dégâts ennemis en plus, par point d'armure
const SHIELD := .003        # et par point de bouclier
const HARM_MAX := .2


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
	if not world.veteran or arc not in ARCS:
		return
	var more := edge(world)
	world.grit = true
	world.foe_toughness = 1.0 + float(HP[arc]) * more
	world.foe_haste = 1.0 - minf(HASTE_MAX, HASTE * more)
	world.foe_harm = 1.0 + minf(HARM_MAX, ARMOR * world.hero_armor + SHIELD * world.max_shield)
	if more >= CROWD and world.config.has("cap"):
		world.config = world.config.merged({cap = int(world.config.cap) + 1}, true)
