class_name Level
extends RefCounted
## LEVELS[1] de src/game/levels.ts, réduit au bandit et au robot.

const NEON_LINE := {
	title = "La Ligne des néons", width = 400.0, height = 700.0,
	spawn_rate = 2.0, total = 30, wave_size = 8,
	enemy_speed = 100.0, enemy_hp = 40.0, enemy_damage = 12.0,
	# Même proportion de deux bandits pour un robot que dans le niveau complet.
	types = [&"bandit", &"bandit", &"robot"],
	cover = [[118.0, 440.0], [298.0, 520.0]],
}
## La campagne sème le générateur avec le numéro du niveau.
const SEED := 2
