class_name Glow
extends RefCounted
## Textures de lueur partagées.

static var _spots := {}


## Halo rond. power règle la concentration de la lumière au centre.
static func spot(power := 2.0) -> ImageTexture:
	if not _spots.has(power):
		var image := Image.create_empty(128, 128, false, Image.FORMAT_RGBA8)
		for y in 128:
			for x in 128:
				var r := Vector2(x - 63.5, y - 63.5).length() / 63.5
				image.set_pixel(x, y, Color(1, 1, 1, pow(clampf(1.0 - r, 0.0, 1.0), power)))
		_spots[power] = ImageTexture.create_from_image(image)
	return _spots[power]


## Même halo sur fond noir opaque, pour les lumières 2D.
static func lamp() -> ImageTexture:
	if not _spots.has(&"lamp"):
		var image := Image.create_empty(128, 128, false, Image.FORMAT_RGBA8)
		for y in 128:
			for x in 128:
				var r := Vector2(x - 63.5, y - 63.5).length() / 63.5
				var v := pow(clampf(1.0 - r, 0.0, 1.0), 1.6)
				image.set_pixel(x, y, Color(v, v, v, 1))
		_spots[&"lamp"] = ImageTexture.create_from_image(image)
	return _spots[&"lamp"]


static func additive() -> CanvasItemMaterial:
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return material
