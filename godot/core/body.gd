class_name Body
extends RefCounted
## Entité de simulation. Les champs d'affichage sont des dates, jamais des nœuds.

var id: int
var kind: StringName
var pos: Vec
var vel := Vec.new()
var radius: float
var hp := 1.0
var max_hp := 1.0
var impact_at := -INF
var impact_side := 0.0
var fired_at := -INF
var muzzle_at := -INF
var muzzles := PackedVector2Array()
## Où est parti le dernier tir, à l'écran : un point, ou à défaut un cap depuis la verticale.
var goal := Vector2.INF
var bearing := 0.0
var side := 1.0       # flanc tourné vers le but : 1 à droite, voir Stance
var sort := &""        # couvert : caisse ou barrière
## Silhouette d'un couvert lu dans un fichier, en mètres. Vide : Yard.CRATE.
var boxes: Array[Rect2] = []
## Son emprise au sol, en mètres : gauche, droite, profondeur. Nulle : Footing.CRATE.
var base := Vector3.ZERO


class Shot extends Body:
	var close := false      # passe tout près de Vesper
	var grazed := false
	var damage: float
	var ttl: float
	var flight: Ballistics.Flight
	# Ligne au sol et sa vitesse, voir Yard.
	var line := 0.0
	var sink := 0.0
	# Lignes au sol du tireur et du but : une caisse n'arrête la balle qu'entre les deux.
	var origin_line := 0.0
	var goal_line := 0.0
	var pierce := 0
	var pierced := -1
	var critical := false
	var weapon := &""
	var free := false              # rafale du Duel : sans limite de portée, pour les seuls marqués
	var over := -1                 # abri de Vesper, par-dessus lequel il tire
	var fuse := -1                 # transformateur visé, voir Power
	var above := -INF               # gatling : passe au-dessus des abris dont la ligne au sol est avant celle-ci
	var ghost := false             # percée du Duel : traverse les couverts
	var origin := Vector2.ZERO      # départ au sol, en mètres
	var volley := 0          # plombs d'un même tir
	var relay := -1          # paroi de verre à atteindre avant de repartir, voir Ricochet
	var relay_at := Vector2.ZERO
	var then_foe := -1       # ennemi visé après le rebond
	var then_goal := Vector2.ZERO
	var then_line := 0.0
	var bounced := false
	var over_rock := false     # après le verre, vers la Veuve : les rochers ne l’arrêtent pas


class Loot extends Body:
	var value: float
	var ttl := 6.0


class Foe extends Body:
	var type: StringName
	var speed: float
	var score: int
	var xp: int
	var age := 0.0
	var origin_x: float
	var fire_in: float
	var telegraph := 0.0
	var halted := false      # arrêté pour viser, voir aiming.gd
	var rest := 0.0          # reste de l'arrêt après le tir
	var hurt_at := -INF
	var yield_speed := 0.0
	# Couverts, voir tactics.gd.
	var sheltered := false
	var cover_id := -1
	var cover_phase := &""
	var cover_side := 0
	var crouch := 0.0
	var move: Tactics.Movement
	var mind: RefCounted      # prototype tactique, voir skirmish.gd
	var sewn := false        # Recousu, voir Sewn
	var raider := false      # pilleur de tombe, voir Tomb
	var freed := 0.0         # secondes restantes au service de Vesper
	# Baron, tireur d'élite et chargeur.
	var phase := 1
	var aim_point: Vec
	var aim_line := 0.0
	var aim_angle := 0.0
	var dash_left := 0.0
	var dash_x := 0.0
	var dash_done := false
	var charging := false
	var contact_ready := 0.0
