class_name Calm
extends RefCounted
## Le joueur a-t-il demandé moins d'animations au système ? Godot ne répond pas
## partout (-1) : sur Android, on lit alors « Supprimer les animations ».

static func wanted() -> bool:
	var answer := DisplayServer.accessibility_should_reduce_animation()
	if answer >= 0 or not Engine.has_singleton("AndroidRuntime"):
		return answer == 1
	var context: Variant = Engine.get_singleton("AndroidRuntime").getApplicationContext()
	var global: Variant = JavaClassWrapper.wrap("android.provider.Settings$Global")
	if context == null or global == null:
		return false
	return float(global.getFloat(context.getContentResolver(), "animator_duration_scale", 1.0)) == 0.0
