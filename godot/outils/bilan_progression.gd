extends SceneTree
## Bilan de progression : gains, catalogue et difficulté. Ne change aucune règle du jeu.
##   godot --headless --path godot -s outils/bilan_progression.gd -- [eco|combat|tout]
## eco : chaque lieu de Route.PLACES dans l'ordre (ennemis, crédits, XP des vagues, niveau cumulé
##       de Vesper par Campaign._gain), puis le catalogue et le ratio des 15 lieux principaux.
## combat : outils/partie.gd sur chaque lieu comme tests/campagne.gd, 20 parties, quatre profils :
##          nu-normal, max-normal, nu-aguerri, max-aguerri. Les profils max jouent aussi sans « maladroit ».

const GAMES := 20
const MODES: Array[String] = ["eco", "combat", "tout"]
## Profils dans l'ordre du bilan. `equipped` : maximum atteignable avant le lieu ; `veteran` : mode aguerri.
const PROFILES: Array[Dictionary] = [
	{id = "nu-normal", equipped = false, veteran = false},
	{id = "max-normal", equipped = true, veteran = false},
	{id = "nu-aguerri", equipped = false, veteran = true},
	{id = "max-aguerri", equipped = true, veteran = true},
]
## Maximum atteignable : un seul composant par emplacement (Route.SLOTS), par priorité.
## Le torse et les jambes sont toujours pris (plating, boots, vendus) devant star, ceramic, heart et spurs.
const PRIORITY := {
	&"torso": [&"plating"],
	&"legs": [&"boots"],
	&"arm": [&"trigger", &"sloane_arm"],
	&"eye": [&"scope"],
}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 1 or (args.size() == 1 and args[0] not in MODES):
		printerr("usage : godot --headless --path godot -s outils/bilan_progression.gd -- [eco|combat|tout]")
		quit(2)
		return
	var mode := args[0] if args.size() == 1 else "tout"
	# Le chemin de sauvegarde est détourné : le bilan ne lit ni n'écrit la partie du joueur.
	Campaign.path = "user://bilan-progression-%d.json" % OS.get_process_id()
	var code := 0
	if mode in ["eco", "tout"]:
		code = maxi(code, _eco())
	if mode in ["combat", "tout"]:
		code = maxi(code, _combat())
	_wipe()
	quit(code)


func _wipe() -> void:
	for tail: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(Campaign.path + tail):
			DirAccess.remove_absolute(Campaign.path + tail)


# ------------------------------------------------------------------ économie

func _eco() -> int:
	var catalogue := _catalogue()
	print("## Économie")
	print("")
	print("| Lieu | Arc | Ennemis | Crédits | XP | Crédits cumulés | Niveau | XP du niveau |")
	print("|---|---:|---:|---:|---:|---:|---:|---:|")
	var it := Campaign.new()
	it.new_game()
	var mains := {"foes": 0, "credits": 0, "raw": 0, "xp": 0}
	var quests := {"foes": 0, "credits": 0, "raw": 0, "xp": 0}
	var total := {"foes": 0, "credits": 0, "raw": 0, "xp": 0}
	var cum := 0
	var paid_at := ""
	for spot: Dictionary in Route.PLACES:
		var plan := Campaign.plan_of(spot.id)
		var row := {"foes": 0, "credits": 0, "xp": 0, "raw": 0}
		for wave: Dictionary in plan.waves:
			for type: StringName in wave.order:
				var prime := _prime(type)
				row.foes += 1
				row.credits += prime.credits
				row.xp += prime.xp
				row.raw += int(World.FOES.get(type, {}).get("credits", 0))
		it._gain(row.xp)
		cum += row.credits
		var bucket: Dictionary = quests if spot.has("after") else mains
		for key: String in ["foes", "credits", "raw", "xp"]:
			bucket[key] += row[key]
			total[key] += row[key]
		if paid_at == "" and cum >= catalogue.total:
			paid_at = spot.id
		print("| %s | %d | %s | %s | %s | %s | %d | %s/%s |" % [spot.id, int(spot.arc), _n(row.foes),
			_n(row.credits), _n(row.xp), _n(cum), it.hero.level, _n(it.hero.xp), _n(it.hero.xp_to_next)])
	print("")
	print("- 15 lieux principaux : %s ennemis, %s crédits (%s en ne comptant que World.FOES, "
		% [_n(mains.foes), _n(mains.credits), _n(mains.raw)]
		+ "%s de primes de Recousus), %s XP." % [_n(mains.credits - mains.raw), _n(mains.xp)])
	print("- 5 quêtes : %s ennemis, %s crédits, %s XP." % [_n(quests.foes), _n(quests.credits), _n(quests.xp)])
	print("- Total : %s ennemis, %s crédits, %s XP ; Vesper finit niveau %d, %s/%s XP."
		% [_n(total.foes), _n(total.credits), _n(total.xp), it.hero.level, _n(it.hero.xp), _n(it.hero.xp_to_next)])
	print("")
	print("### Catalogue")
	print("")
	print("| Poste | Articles | Crédits |")
	print("|---|---:|---:|")
	for line: Array in catalogue.rows:
		print("| %s | %d | %s |" % [line[0], line[1], _n(line[2])])
	print("| Total | %d | %s |" % [catalogue.count, _n(catalogue.total)])
	print("")
	print("- Ratio des 15 lieux principaux sur le catalogue : %s / %s = %s (cible ~60 %%)."
		% [_n(mains.credits), _n(catalogue.total), _pct(mains.credits, catalogue.total)])
	print("- Sans les primes de Recousus : %s / %s = %s." % [_n(mains.raw), _n(catalogue.total), _pct(mains.raw, catalogue.total)])
	if paid_at != "":
		print("- Le catalogue (%s crédits) est atteint après le lieu %s." % [_n(catalogue.total), paid_at])
	return 0


## Catalogue payant : ajouts d'armes, composants du corps vendus, rangs de compétence vendus.
func _catalogue() -> Dictionary:
	var upgrades := 0
	var upgrades_count := 0
	for id: StringName in Campaign.UPGRADES:
		upgrades += int(Campaign.UPGRADES[id][2])
		upgrades_count += 1
	var body := 0
	var body_count := 0
	for id: StringName in Route.ITEMS:
		if Route.ITEMS[id].has("price"):
			body += int(Route.ITEMS[id].price)
			body_count += 1
	var ranks := 0
	var ranks_count := 0
	var cost := 0
	for amount: int in Campaign.COSTS:
		cost += amount
	for id: StringName in Campaign.SKILLS:
		if id in Campaign.RETIRED:
			continue
		ranks += cost
		ranks_count += Campaign.COSTS.size()
	var rows := [
		["Ajouts d'armes (Campaign.UPGRADES)", upgrades_count, upgrades],
		["Composants du corps vendus (Route.ITEMS avec price)", body_count, body],
		["Rangs de compétence vendus (hors retirés)", ranks_count, ranks],
	]
	return {rows = rows, count = upgrades_count + body_count + ranks_count, total = upgrades + body + ranks}


## Prime d'un type d'ennemi : crédits et XP. Les Recousus et les pilleurs ne sont pas dans World.FOES.
func _prime(type: StringName) -> Dictionary:
	var body: StringName = Tomb.body(Sewn.body(type))
	var foe: Dictionary = World.FOES.get(body, {})
	var credits := int(foe.get("credits", 0))
	# Libéré dans le noir, un Recousu paie Sewn.BOUNTY fois la prime de son corps (un bandit).
	if type == Sewn.TYPE:
		credits *= Sewn.BOUNTY
	return {credits = credits, xp = int(foe.get("xp", 0))}


# ------------------------------------------------------------------ combat

func _combat() -> int:
	var failures := 0
	var passes := 0
	var runs := {}
	print("## Équipement des profils max")
	print("")
	print("| Lieu | Achats | Objets | Compétences |")
	print("|---|---|---|---|")
	for spot: Dictionary in Route.PLACES:
		var setup := _max_setup(spot.id)
		var worn: String = ",".join(setup.objets)
		if not setup.choices.is_empty():
			worn += " + " + " ou ".join(setup.choices)
		print("| %s | %s | %s | 3,3,0 |" % [spot.id, ",".join(setup.achats), worn])
	print("")
	print("## Combat")
	print("")
	for spot: Dictionary in Route.PLACES:
		var id: String = spot.id
		var setup := _max_setup(id)
		var cell := {}
		runs[id] = cell
		for profile: Dictionary in PROFILES:
			cell[profile.id] = {}
			var styles: Array[String] = ["maladroit"]
			if profile.equipped:
				styles.append("habile")
			for style: String in styles:
				var choices: Array = setup.choices if profile.equipped and not setup.choices.is_empty() else [""]
				var best := -1
				for choice: Variant in choices:
					passes += 1
					var result := _play(_gear(id, profile, style, setup, String(choice)))
					var label := "%s %s %s%s" % [id, profile.id, style, "" if String(choice) == "" else " " + String(choice)]
					print("COMBAT %s : %s (%d s)" % [label, ("%d/%d" % [result.wins, GAMES]) if result.ran else "échec", int(result.seconds)])
					if not result.ran:
						failures += 1
						print("ÉCHEC technique %s : code %d, %s" % [label, result.code, result.tail])
						continue
					best = maxi(best, result.wins)
				cell[profile.id][style] = {ran = best >= 0, wins = maxi(best, 0)}
	print("")
	for track: Array in [["Normal", ["nu-normal", "max-normal"]], ["Aguerri", ["nu-aguerri", "max-aguerri"]]]:
		print("### %s" % track[0])
		print("")
		print("| Lieu | %s (maladroit) | %s (maladroit) | %s (habile) |" % [track[1][0], track[1][1], track[1][1]])
		print("|---|---:|---:|---:|")
		for spot: Dictionary in Route.PLACES:
			var row: Dictionary = runs[spot.id]
			print("| %s | %s | %s | %s |" % [spot.id, _cell(row[track[1][0]]["maladroit"]),
				_cell(row[track[1][1]]["maladroit"]), _cell(row[track[1][1]]["habile"])])
		print("")
	print("COMBAT : %d passes, %d échecs." % [passes, failures])
	return 1 if failures else 0


func _cell(entry: Dictionary) -> String:
	return "%d/%d" % [entry.wins, GAMES] if entry.ran else "échec"


## Lieux terminés avant de jouer `id` : les principaux avant lui (ou jusqu'à son lieu d'origine
## pour une quête) et les quêtes déjà ouvertes avant.
func _done_before(id: String) -> Array[String]:
	var spot := Route.find(id)
	var mains: Array[String] = []
	for main: Dictionary in Route.mains():
		if main.id == id:
			break
		mains.append(main.id)
		if spot.has("after") and main.id == spot.after:
			break
	var done: Array[String] = mains.duplicate()
	for quest: Dictionary in Route.PLACES:
		if quest.has("after") and quest.id != id and quest.after in mains:
			done.append(quest.id)
	return done


## Maximum atteignable avant le lieu : achats vendus à ce moment, trophées des lieux précédents
## quêtes comprises et composants payants, un seul par emplacement. `choices` : trophées entre
## lesquels F.1 oblige à choisir (revolver de Jonas ou cœur débridé), essayés l'un et l'autre.
func _max_setup(id: String) -> Dictionary:
	var done := _done_before(id)
	var achats: Array[String] = []
	for upgrade: StringName in Campaign.UPGRADES:
		# Comme Campaign.shelf : les ajouts de Rivet après l'arc 1, ceux de Salomé après l'arc 2.
		if upgrade in Campaign.RIVET and "1.3" not in done:
			continue
		if upgrade in Campaign.SALOME and "2.3" not in done:
			continue
		achats.append(String(upgrade))
	var owned: Array[String] = []
	for item: StringName in Route.ITEMS:
		if Route.ITEMS[item].has("price"):
			owned.append(String(item))
	var choices: Array[String] = []
	for spot: Dictionary in Route.PLACES:
		if spot.id not in done:
			continue
		if spot.has("reward"):
			owned.append(String(spot.reward))
		if spot.has("rewards"):
			for key: String in spot.rewards:
				choices.append(String(spot.rewards[key]))
	var objets: Array[String] = []
	for slot: StringName in PRIORITY:
		for candidate: StringName in PRIORITY[slot]:
			if String(candidate) in owned:
				objets.append(String(candidate))
				break
	for item: StringName in Route.ITEMS:
		if not Route.ITEMS[item].has("slot") and String(item) in owned and String(item) not in objets:
			objets.append(String(item))
	return {achats = achats, objets = objets, choices = choices}


func _gear(id: String, profile: Dictionary, style: String, setup: Dictionary, choice: String) -> Array[String]:
	var spot := Route.find(id)
	# Même emballage que tests/campagne.gd, sans « aguerri » ni équipement.
	var gear: Array[String] = ["revolver", str(GAMES), "next", "neuf", "place"]
	if style == "maladroit":
		gear.append("maladroit")
	gear.append("lieu=" + id)
	if int(spot.arc) >= 2:
		gear[0] = "toutes"
		gear.append("expert")
		gear.append("armes=" + ",".join(["revolver"] + Campaign.GIFTS.values()))
	if id == "Q4":
		# Comme dans tests/campagne.gd : le prisonnier ne risque rien en pleine lumière.
		gear.append("sans-courant")
	if profile.veteran:
		gear.append("aguerri")
	if profile.equipped:
		var objets: Array = setup.objets.duplicate()
		if choice != "":
			objets.append(choice)
		gear.append("achats=" + ",".join(setup.achats))
		gear.append("objets=" + ",".join(objets))
		gear.append("competences=3,3,0")
	return gear


func _play(gear: Array[String]) -> Dictionary:
	var out := []
	var clock := Time.get_ticks_msec()
	var err := OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "-s", "outils/partie.gd", "--"] + gear, out, true)
	var seconds := (Time.get_ticks_msec() - clock) / 1000.0
	var text := "\n".join(out)
	var found := RegEx.create_from_string("victoires (\\d+)/%d" % GAMES).search(text)
	var wins := int(found.get_string(1)) if found else 0
	# Un lancement raté (processus tué, erreur de script) n'est pas une défaite de jeu.
	var ran := err == OK and found != null and not text.contains("SCRIPT ERROR") and not text.contains("Parse Error")
	return {ran = ran, wins = wins, code = err, seconds = seconds, tail = text.strip_edges().substr(0, 400)}


## Entier avec espaces fines pour les milliers : 3 334.
func _n(value: int) -> String:
	var digits := str(absi(value))
	var out := ""
	while digits.length() > 3:
		out = " " + digits.right(3) + out
		digits = digits.left(digits.length() - 3)
	return ("-" if value < 0 else "") + digits + out


## Pourcentage à une décimale, virgule française : 173,6 %.
func _pct(part: int, whole: int) -> String:
	return String.num(100.0 * part / whole, 1).replace(".", ",") + " %"
