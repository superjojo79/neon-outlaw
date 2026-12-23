class_name Cuts
extends RefCounted
## Produit par art/decoupe.py. Pièce : rectangle dans marcheurs.webp, puis
## position de son coin dans la case, en millièmes. Une case fait 640 pixels.

const CELL := 640.0
const PARTS := {
	&"bandit/cape": [Rect2(535, 437, 465, 305), Vector2(171.9, 401.6)],
	&"bandit/fire": [Rect2(850, 3, 406, 400), Vector2(260.9, 4.7)],
	&"bandit/fire_cape": [Rect2(3, 437, 526, 314), Vector2(64.1, 401.6)],
	&"bandit/foot_l": [Rect2(1500, 757, 100, 64), Vector2(257.8, 868.8)],
	&"bandit/foot_r": [Rect2(1606, 757, 105, 64), Vector2(556.2, 868.8)],
	&"bandit/fore_l": [Rect2(1006, 437, 121, 253), Vector2(176.6, 381.2)],
	&"bandit/fore_r": [Rect2(744, 757, 77, 138), Vector2(606.2, 396.9)],
	&"bandit/scarf": [Rect2(1798, 437, 184, 164), Vector2(587.5, 162.5)],
	&"bandit/shin_l": [Rect2(532, 757, 105, 146), Vector2(298.4, 684.4)],
	&"bandit/shin_r": [Rect2(643, 757, 95, 146), Vector2(523.4, 684.4)],
	&"bandit/thigh_l": [Rect2(3, 757, 110, 163), Vector2(342.2, 467.2)],
	&"bandit/thigh_r": [Rect2(119, 757, 97, 163), Vector2(496.9, 467.2)],
	&"bandit/torso": [Rect2(531, 3, 313, 410), Vector2(235.9, 15.6)],
	&"robot/fire": [Rect2(3, 3, 522, 428), Vector2(132.8, 0.0)],
	&"robot/foot_l": [Rect2(1176, 757, 155, 86), Vector2(185.9, 837.5)],
	&"robot/foot_r": [Rect2(1337, 757, 157, 82), Vector2(553.1, 843.8)],
	&"robot/fore_l": [Rect2(1133, 437, 139, 218), Vector2(60.9, 368.8)],
	&"robot/fore_r": [Rect2(1278, 437, 142, 212), Vector2(720.3, 382.8)],
	&"robot/head": [Rect2(1046, 757, 124, 113), Vector2(410.9, 50.0)],
	&"robot/pelvis": [Rect2(360, 757, 166, 149), Vector2(376.6, 396.9)],
	&"robot/shin_l": [Rect2(1640, 437, 152, 166), Vector2(217.2, 632.8)],
	&"robot/shin_r": [Rect2(222, 757, 132, 151), Vector2(539.1, 656.2)],
	&"robot/thigh_l": [Rect2(934, 757, 106, 129), Vector2(293.8, 492.2)],
	&"robot/thigh_r": [Rect2(827, 757, 101, 135), Vector2(551.6, 492.2)],
	&"robot/torso": [Rect2(1262, 3, 293, 318), Vector2(278.1, 18.8)],
	&"robot/upper_l": [Rect2(1529, 437, 105, 174), Vector2(151.6, 160.9)],
	&"robot/upper_r": [Rect2(1426, 437, 97, 176), Vector2(685.9, 173.4)],
}
