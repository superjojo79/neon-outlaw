class_name Cadence
extends RefCounted
## Demande une cadence à Android pour la surface du jeu (Surface.setFrameRate).
## Depuis Android 15, un jeu OpenGL est limité à 60 images par seconde sans cela.
## C'est un souhait : le système décide, selon la batterie, la chaleur et ses réglages.

## Réponse de la dernière demande : "", "demandé" ou la raison de l'échec.
static var answer := ""


static func ask(rate: float) -> void:
	answer = "hors Android"
	if not Engine.has_singleton("AndroidRuntime"):
		return
	var runtime := Engine.get_singleton("AndroidRuntime")
	var activity: Variant = runtime.getActivity()
	if activity == null:
		answer = "activité absente"
		return
	answer = "en cours"
	activity.runOnUiThread(runtime.createRunnableFromGodotCallable(func() -> void:
		var view: Variant = _surface(activity.getWindow().getDecorView())
		if view == null:
			answer = "surface introuvable"
			return
		var surface: Variant = view.getHolder().getSurface()
		if surface == null or not surface.isValid():
			answer = "surface fermée"
			return
		surface.setFrameRate(rate, 0)
		var error: Variant = JavaClassWrapper.get_exception()
		answer = "demandé" if error == null else "refusé"
		print("CADENCE %d : %s" % [int(rate), answer])))


static func _surface(view: Variant) -> Variant:
	if view == null:
		return null
	if view.has_java_method(&"getHolder"):
		return view
	if view.has_java_method(&"getChildCount"):
		for i in int(view.getChildCount()):
			var found: Variant = _surface(view.getChildAt(i))
			if found != null:
				return found
	return null
