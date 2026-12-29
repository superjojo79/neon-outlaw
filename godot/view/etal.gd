class_name Stall
extends Control
## Étal d'un marchand : son décor ou celui du lieu, le portrait derrière son comptoir, son nom
## et son mot sur la façade. Les images et les styles se règlent dans `etal.tscn`.

## Portrait, et hauteur (de 0 à 1) où le dessin pose ses mains sur le comptoir.
## Un marchand absent d'ici n'a que son comptoir et son nom.
const PORTRAITS := {
	"Jonas": preload("res://assets/marchands/jonas.webp"),
	"Odile": preload("res://assets/marchands/odile.webp"),
	"Rivet": preload("res://assets/marchands/rivet.webp"),
	"Salomé": preload("res://assets/marchands/salome.webp"),
	"Docteur Abel": preload("res://assets/marchands/abel.webp"),
	"Nine": preload("res://assets/marchands/nine.webp"),
}
## Fond propre à un marchand. Les autres se tiennent devant le décor du lieu.
const DECORS := {
	"Odile": preload("res://assets/marchands/saloon-odile.webp"),
}
const COUNTER := 150.0       # hauteur du comptoir à l'écran
const FRONT := 86.0          # dont la façade
const TALLEST := 276.0       # au-delà, les mains quittent le plateau


## `size` doit être fixée avant ; `inset` : encoche en haut.
func present(seller: String, words: String, scenery: Texture2D, inset := 0.0) -> void:
	$Decor.texture = DECORS.get(seller, scenery)
	$Counter.position = Vector2(0, size.y - COUNTER)
	$Counter.size = Vector2(size.x, COUNTER)
	var face: TextureRect = $Portrait
	face.texture = PORTRAITS.get(seller)
	var bottom := size.y - FRONT + 4.0
	var tall := minf(bottom - inset - 6.0, TALLEST)
	face.position = Vector2(0, bottom - tall)
	face.size = Vector2(size.x, tall)
	$Name.text = seller.to_upper()
	$Name.position = Vector2(12, size.y - FRONT + 20.0)
	$Name.size = Vector2(size.x - 24.0, 24)
	$Words.text = words
	$Words.position = Vector2(12, size.y - FRONT + 44.0)
	$Words.size = Vector2(size.x - 24.0, FRONT - 46.0)
