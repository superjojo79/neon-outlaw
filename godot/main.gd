extends Control
## Scène vide du pilote : confirme le démarrage et le moteur de rendu actif.

@onready var _label: Label = $Label


func _ready() -> void:
	var info := "%s | %s | %s" % [
		Engine.get_version_info().string,
		RenderingServer.get_current_rendering_method(),
		RenderingServer.get_video_adapter_name(),
	]
	print("NEON_PILOTE pret : ", info)
	_label.text = "NEON OUTLAW\nPilote Godot\n\n" + info
