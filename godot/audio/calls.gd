class_name Calls
extends RefCounted
## Appel en cours ? Android l'annonce par une bannière sans retirer l'écran au jeu :
## on lit le mode audio du téléphone, ce qui ne demande aucune autorisation.

const EVERY := .3

var ringing := false
var _manager: Variant = null
var _wait := 0.0


func _init() -> void:
	if Engine.has_singleton("AndroidRuntime"):
		var activity: Variant = Engine.get_singleton("AndroidRuntime").getActivity()
		if activity != null:
			_manager = activity.getSystemService("audio")


## Vrai quand l'état vient de changer.
func changed(delta: float) -> bool:
	_wait -= delta
	if _manager == null or _wait > 0.0:
		return false
	_wait = EVERY
	# 0 : normal ; 1 : sonnerie ; 2 : appel ; 3 : appel par internet.
	var now := int(_manager.getMode()) in [1, 2, 3]
	if now == ringing:
		return false
	ringing = now
	return true
