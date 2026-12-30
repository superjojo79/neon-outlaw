class_name BaronCuts
extends RefCounted
## Produit par art/baron_rig.py. Pièce : rectangle dans la planche, puis son coin en millièmes
## de la hauteur du Baron debout (x compté autour de 500).

const JOINTS := {hip = [Vector2(441.4, 511.7), Vector2(558.6, 511.7)], knee = [Vector2(414.1, 710.9), Vector2(585.9, 710.9)], ankle = [Vector2(390.6, 902.3), Vector2(609.4, 902.3)]}
const PARTS := {
	&"armure/torso": [Rect2(2, 2, 300, 336), Vector2(254.6, 0.0)],
	&"ferme/torso": [Rect2(306, 2, 249, 304), Vector2(256.3, 0.0)],
	&"ouvert/torso": [Rect2(559, 2, 249, 304), Vector2(256.3, 0.0)],
	&"nu/torso": [Rect2(812, 2, 303, 349), Vector2(207.4, -2.0)],
	&"vise/torso": [Rect2(1119, 2, 217, 304), Vector2(288.8, 0.0)],
	&"frappe/torso": [Rect2(1340, 2, 259, 341), Vector2(247.1, -76.2)],
	&"tend/torso": [Rect2(1603, 2, 238, 302), Vector2(267.1, 0.0)],
	&"vanne/torso": [Rect2(2, 355, 235, 352), Vector2(269.6, 3.9)],
	&"arme/thigh_l": [Rect2(241, 355, 79, 127), Vector2(350.1, 496.1)],
	&"arme/shin_l": [Rect2(324, 355, 59, 125), Vector2(346.2, 679.7)],
	&"arme/foot_l": [Rect2(387, 355, 61, 62), Vector2(303.2, 878.9)],
	&"arme/thigh_r": [Rect2(452, 355, 76, 127), Vector2(494.6, 496.1)],
	&"arme/shin_r": [Rect2(532, 355, 59, 125), Vector2(539.5, 679.7)],
	&"arme/foot_r": [Rect2(595, 355, 62, 62), Vector2(578.6, 878.9)],
	&"nu/thigh_l": [Rect2(661, 355, 105, 127), Vector2(299.2, 496.1)],
	&"nu/shin_l": [Rect2(770, 355, 55, 125), Vector2(338.2, 679.7)],
	&"nu/foot_l": [Rect2(829, 355, 57, 62), Vector2(295.3, 878.9)],
	&"nu/thigh_r": [Rect2(890, 355, 105, 127), Vector2(494.5, 496.1)],
	&"nu/shin_r": [Rect2(999, 355, 54, 125), Vector2(557.0, 679.7)],
	&"nu/foot_r": [Rect2(1057, 355, 57, 62), Vector2(596.1, 878.9)],
}
