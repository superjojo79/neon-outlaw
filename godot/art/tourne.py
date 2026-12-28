"""Découpe le sniper, l'enforcer, le robot, le bandit au masque, le marshal Cole et Vane d'après leurs planches.

    python art/tourne.py [sniper enforcer robot masked marshal vane]        (depuis godot/)

Au lieu de contours tracés à la main, chaque pixel du corps revient à l'os le plus proche :
il suffit de placer les articulations, en pixels de la planche. Écrit pour chaque vue
pieces.webp, pieces_n.webp, pieces.json et scene.json, lu par art/tourne_scene.gd.
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

from pieces import N, U, mask, pack, tidy
from teinte import hsv, keyed

K = U / N                                  # unités du dessin par pixel du canevas
DRAWN = {'sniper': .952, 'enforcer': .943, 'robot': .944, 'masked': .941, 'marshal': .952, 'vane': .952, 'veuve': .952}
TALL = {'sniper': 1.85, 'enforcer': 2.15, 'robot': 2.2, 'masked': 1.8, 'marshal': 2.1, 'vane': 1.85, 'veuve': 2.4}
FEET = np.array([313.0, 606.0])            # contact au sol, dans le canevas
OLIVE = (112, 122, 58)


def disc(x, y, r):
    return [(x + r * np.cos(a), y + r * np.sin(a)) for a in np.linspace(0, 2 * np.pi, 24)]


def box(x0, y0, x1, y1):
    return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]


# Une vue : feet (x, y des semelles), top (haut du chapeau), body (un point du corps), joints.
# g : membre à gauche de l'image dans la scène, d : à droite ; g est le bras armé.
# De dos le dessin est retourné, comme pour le bandit : l'arme reste à gauche de l'image.
KINDS = {
    'sniper': {
        'face': {'feet': (153, 671), 'top': 115, 'body': (153, 300),
                 'joints': {'bassin': (153, 385), 'torse': (153, 355), 'tete': (153, 200), 'epaule_g': (98, 232), 'coude_g': (70, 318), 'main_g': (52, 400), 'epaule_d': (208, 232), 'coude_d': (236, 318), 'main_d': (254, 400),
                            'hanche_g': (126, 395), 'genou_g': (101, 508), 'cheville_g': (86, 622), 'hanche_d': (182, 395), 'genou_d': (206, 508), 'cheville_d': (218, 622)}},
        'dos': {'feet': (401, 671), 'top': 115, 'body': (401, 300), 'flip': True,
                'joints': {'bassin': (401, 385), 'torse': (401, 355), 'tete': (401, 195), 'epaule_g': (458, 232), 'coude_g': (486, 318), 'main_g': (498, 400), 'epaule_d': (345, 232), 'coude_d': (318, 318), 'main_d': (308, 400),
                           'hanche_g': (431, 395), 'genou_g': (447, 508), 'cheville_g': (458, 622), 'hanche_d': (371, 395), 'genou_d': (357, 508), 'cheville_d': (346, 622)}},
        'profil': {'feet': (672, 670), 'top': 120, 'body': (650, 320),
                   'joints': {'bassin': (655, 385), 'torse': (652, 355), 'tete': (665, 200), 'epaule_g': (652, 236), 'coude_g': (640, 322), 'main_g': (662, 395), 'epaule_d': (640, 236), 'coude_d': (622, 318), 'main_d': (636, 395),
                              'hanche_g': (645, 395), 'genou_g': (624, 505), 'cheville_g': (586, 622), 'hanche_d': (682, 395), 'genou_d': (728, 505), 'cheville_d': (732, 622)},
                   # Les bras dessinés en visée sont retirés et la veste rebouchée ; ceux de dos les remplacent.
                   'erase': [[(588, 222), (628, 215), (660, 232), (712, 205), (760, 218), (772, 250), (802, 222), (850, 195), (850, 262), (782, 306), (742, 312), (712, 298), (690, 280), (672, 300), (640, 292), (606, 298), (590, 270)]],
                   'mend': [[(604, 215), (668, 210), (700, 240), (696, 345), (608, 345), (598, 260)]],
                   'borrow': ('dos', ['upper_g', 'fore_g', 'upper_d', 'fore_d'])},
    },
    'enforcer': {
        'face': {'feet': (168, 607), 'top': 185, 'body': (168, 320),
                 'joints': {'bassin': (168, 378), 'torse': (168, 345), 'tete': (168, 240), 'epaule_g': (104, 270), 'coude_g': (84, 332), 'main_g': (62, 408), 'epaule_d': (232, 270), 'coude_d': (254, 332), 'main_d': (276, 408),
                            'hanche_g': (138, 392), 'genou_g': (114, 482), 'cheville_g': (108, 565), 'hanche_d': (198, 392), 'genou_d': (222, 482), 'cheville_d': (230, 565)},
                 'weapon': box(36, 418, 76, 520)},
        'dos': {'feet': (442, 607), 'top': 185, 'body': (442, 320), 'flip': True,
                'joints': {'bassin': (442, 378), 'torse': (442, 345), 'tete': (442, 225), 'epaule_g': (510, 270), 'coude_g': (532, 334), 'main_g': (545, 410), 'epaule_d': (374, 270), 'coude_d': (352, 334), 'main_d': (338, 410),
                           'hanche_g': (472, 392), 'genou_g': (492, 482), 'cheville_g': (500, 565), 'hanche_d': (412, 392), 'genou_d': (392, 482), 'cheville_d': (384, 565)},
                'weapon': box(536, 420, 580, 518)},
        'profil': {'feet': (722, 608), 'top': 187, 'body': (710, 340),
                   'joints': {'bassin': (715, 380), 'torse': (712, 345), 'tete': (722, 225), 'epaule_g': (690, 272), 'coude_g': (756, 283), 'main_g': (830, 272), 'epaule_d': (688, 272), 'coude_d': (690, 330), 'main_d': (700, 385),
                              'hanche_g': (692, 392), 'genou_g': (678, 480), 'cheville_g': (642, 565), 'hanche_d': (738, 392), 'genou_d': (778, 488), 'cheville_d': (786, 568)},
                   'arm': box(728, 232, 930, 318), 'mend': [[(668, 255), (750, 258), (752, 330), (668, 335)]], 'weapon': box(812, 232, 935, 290)},
    },
    'robot': {
        'dos': {'feet': (671, 668), 'top': 108, 'body': (671, 300), 'flip': True,
                'joints': {'bassin': (671, 385), 'torse': (671, 345), 'tete': (671, 190), 'epaule_g': (782, 240), 'coude_g': (812, 325), 'main_g': (830, 425), 'epaule_d': (560, 240), 'coude_d': (528, 325), 'main_d': (515, 425),
                           'hanche_g': (732, 405), 'genou_g': (746, 492), 'cheville_g': (752, 612), 'hanche_d': (610, 405), 'genou_d': (600, 492), 'cheville_d': (590, 612)},
                'weapon': box(795, 440, 885, 590)},
        'profil': {'feet': (1085, 666), 'top': 112, 'body': (1060, 330),
                   'joints': {'bassin': (1085, 380), 'torse': (1075, 345), 'tete': (1092, 195), 'epaule_g': (1030, 252), 'coude_g': (1100, 260), 'main_g': (1180, 258), 'epaule_d': (1105, 315), 'coude_d': (1158, 362), 'main_d': (1212, 415),
                              'hanche_g': (1045, 402), 'genou_g': (996, 495), 'cheville_g': (958, 610), 'hanche_d': (1128, 402), 'genou_d': (1150, 495), 'cheville_d': (1160, 612)},
                   # Le revolver tenu en main disparaît : le canon d'avant-bras de la face le remplace.
                   'erase': [[(1150, 222), (1170, 172), (1330, 165), (1330, 238), (1236, 248), (1206, 300), (1150, 305)]],
                   'mend': [[(1040, 215), (1100, 222), (1120, 300), (1040, 318)]],
                   'cannon': {'cut': [(38, 322), (132, 316), (124, 430), (104, 470), (100, 602), (18, 602), (18, 380)], 'elbow': (94, 345), 'muzzle': (62, 580)}},
    },
    'masked': {
        'face': {'feet': (165, 612), 'top': 155, 'body': (165, 320),
                 'joints': {'bassin': (165, 385), 'torse': (165, 352), 'tete': (165, 232), 'epaule_g': (112, 262), 'coude_g': (84, 334), 'main_g': (64, 405), 'epaule_d': (218, 262), 'coude_d': (246, 334), 'main_d': (260, 405),
                            'hanche_g': (138, 398), 'genou_g': (120, 492), 'cheville_g': (104, 575), 'hanche_d': (192, 398), 'genou_d': (208, 492), 'cheville_d': (224, 575)},
                 'weapon': box(24, 415, 80, 502)},
        'dos': {'feet': (415, 612), 'top': 155, 'body': (415, 320), 'flip': True,
                'joints': {'bassin': (415, 385), 'torse': (415, 352), 'tete': (415, 222), 'epaule_g': (472, 262), 'coude_g': (498, 334), 'main_g': (515, 405), 'epaule_d': (358, 262), 'coude_d': (332, 334), 'main_d': (320, 405),
                           'hanche_g': (444, 398), 'genou_g': (462, 492), 'cheville_g': (476, 575), 'hanche_d': (386, 398), 'genou_d': (370, 492), 'cheville_d': (352, 575)},
                'weapon': box(508, 418, 558, 500)},
        'profil': {'feet': (668, 612), 'top': 155, 'body': (660, 330), 'shift': 36,
                   'joints': {'bassin': (662, 388), 'torse': (660, 355), 'tete': (668, 228), 'epaule_g': (652, 262), 'coude_g': (728, 272), 'main_g': (806, 258), 'epaule_d': (622, 262), 'coude_d': (592, 325), 'main_d': (580, 395),
                              'hanche_g': (645, 402), 'genou_g': (618, 498), 'cheville_g': (582, 578), 'hanche_d': (680, 402), 'genou_d': (716, 495), 'cheville_d': (734, 578)},
                   'arm': box(690, 222, 930, 305), 'mend': [[(618, 250), (712, 258), (718, 320), (618, 320)]], 'weapon': box(808, 212, 930, 292)},
    },
    'marshal': {
        'face': {'feet': (160, 682), 'top': 88, 'body': (160, 320),
                 'joints': {'bassin': (159, 385), 'torse': (159, 348), 'tete': (158, 178), 'epaule_g': (92, 222), 'coude_g': (70, 300), 'main_g': (52, 400), 'epaule_d': (222, 222), 'coude_d': (245, 312), 'main_d': (262, 400),
                            'hanche_g': (132, 390), 'genou_g': (112, 510), 'cheville_g': (100, 626), 'hanche_d': (188, 390), 'genou_d': (204, 510), 'cheville_d': (219, 626)}},
        'dos': {'feet': (415, 682), 'top': 88, 'body': (415, 320), 'flip': True,
                'joints': {'bassin': (415, 385), 'torse': (415, 348), 'tete': (415, 172), 'epaule_g': (482, 222), 'coude_g': (503, 302), 'main_g': (522, 400), 'epaule_d': (350, 222), 'coude_d': (327, 312), 'main_d': (310, 400),
                           'hanche_g': (444, 390), 'genou_g': (462, 510), 'cheville_g': (477, 626), 'hanche_d': (388, 390), 'genou_d': (368, 510), 'cheville_d': (354, 626)}},
        'profil': {'feet': (668, 680), 'top': 108, 'body': (660, 330),
                   'joints': {'bassin': (668, 385), 'torse': (668, 348), 'tete': (692, 182), 'epaule_g': (655, 225), 'coude_g': (645, 310), 'main_g': (668, 398), 'epaule_d': (645, 225), 'coude_d': (628, 310), 'main_d': (642, 398),
                              'hanche_g': (650, 390), 'genou_g': (614, 515), 'cheville_g': (580, 626), 'hanche_d': (690, 390), 'genou_d': (724, 508), 'cheville_d': (722, 622)},
                   # Le bras mécanique dessiné devant le torse est retiré, le gilet rebouché ; ceux de dos le remplacent.
                   'erase': [[(590, 194), (615, 185), (648, 194), (668, 222), (688, 224), (702, 212), (716, 190), (740, 185), (772, 202), (764, 218), (748, 232), (762, 242), (792, 224), (830, 176), (874, 176), (874, 218), (815, 288), (776, 294), (732, 280), (712, 268), (700, 250), (692, 272), (660, 292), (625, 290), (598, 245)]],
                   'mend': [[(630, 224), (652, 200), (690, 214), (708, 246), (710, 290), (622, 290), (624, 256)]],
                   'borrow': ('dos', ['upper_g', 'fore_g', 'upper_d', 'fore_d'])},
    },
    # La Veuve : planche Gamma préparée par veuve_planche.py. De profil, seul le bras tendu est dessiné.
    'veuve': {
        'face': {'feet': (196, 745), 'top': 30, 'body': (196, 260),
                 'joints': {'bassin': (196, 352), 'torse': (197, 305), 'tete': (196, 92), 'epaule_g': (140, 182), 'coude_g': (110, 268), 'main_g': (80, 388), 'epaule_d': (256, 182), 'coude_d': (286, 268), 'main_d': (314, 388),
                            'hanche_g': (164, 372), 'genou_g': (150, 522), 'cheville_g': (130, 684), 'hanche_d': (230, 372), 'genou_d': (244, 522), 'cheville_d': (270, 684)}},
        'dos': {'feet': (527, 745), 'top': 30, 'body': (527, 260), 'flip': True,
                'joints': {'bassin': (527, 352), 'torse': (527, 305), 'tete': (527, 92), 'epaule_g': (584, 182), 'coude_g': (614, 268), 'main_g': (645, 388), 'epaule_d': (470, 182), 'coude_d': (440, 268), 'main_d': (410, 388),
                           'hanche_g': (560, 374), 'genou_g': (580, 522), 'cheville_g': (592, 684), 'hanche_d': (492, 374), 'genou_d': (466, 522), 'cheville_d': (458, 684)}},
        'profil': {'feet': (772, 742), 'top': 35, 'body': (775, 300),
                   'joints': {'bassin': (767, 362), 'torse': (770, 310), 'tete': (772, 100), 'epaule_g': (758, 182), 'coude_g': (850, 182), 'main_g': (945, 178), 'epaule_d': (748, 190), 'coude_d': (732, 275), 'main_d': (742, 362),
                              'hanche_g': (752, 372), 'genou_g': (744, 530), 'cheville_g': (748, 690), 'hanche_d': (780, 372), 'genou_d': (772, 530), 'cheville_d': (776, 690)},
                   'erase': [[(742, 160), (775, 150), (800, 158), (860, 162), (940, 160), (1000, 152), (1032, 165), (1032, 200), (940, 200), (860, 208), (800, 212), (770, 225), (745, 205)]],
                   'mend': [[(745, 165), (795, 162), (818, 215), (828, 300), (738, 300), (736, 200)]],
                   'borrow': ('dos', ['upper_g', 'fore_g', 'upper_d', 'fore_d'])},
    },
    # Vane : de profil, le bras tendu est le bras arrière (g), celui qui pend au premier plan est d.
    # La planche la montre les mains vides : son pistolet y est posé à part (HANDGUN).
    'vane': {
        'face': {'feet': (159, 682), 'top': 88, 'body': (159, 300),
                 'joints': {'bassin': (159, 372), 'torse': (159, 332), 'tete': (159, 172), 'epaule_g': (100, 225), 'coude_g': (72, 312), 'main_g': (54, 398), 'epaule_d': (218, 225), 'coude_d': (246, 312), 'main_d': (262, 398),
                            'hanche_g': (131, 392), 'genou_g': (108, 515), 'cheville_g': (97, 630), 'hanche_d': (189, 392), 'genou_d': (209, 515), 'cheville_d': (224, 630)}},
        'dos': {'feet': (415, 682), 'top': 88, 'body': (415, 300), 'flip': True,
                'joints': {'bassin': (415, 372), 'torse': (415, 332), 'tete': (415, 165), 'epaule_g': (476, 225), 'coude_g': (504, 312), 'main_g': (522, 398), 'epaule_d': (354, 225), 'coude_d': (326, 312), 'main_d': (308, 398),
                           'hanche_g': (443, 392), 'genou_g': (464, 515), 'cheville_g': (475, 630), 'hanche_d': (387, 392), 'genou_d': (367, 515), 'cheville_d': (355, 630)}},
        'profil': {'feet': (668, 680), 'top': 103, 'body': (660, 320), 'shift': 24,
                   'joints': {'bassin': (668, 380), 'torse': (666, 335), 'tete': (686, 175), 'epaule_g': (722, 232), 'coude_g': (782, 222), 'main_g': (846, 208), 'epaule_d': (628, 238), 'coude_d': (592, 322), 'main_d': (578, 395),
                              'hanche_g': (645, 392), 'genou_g': (612, 520), 'cheville_g': (578, 628), 'hanche_d': (692, 392), 'genou_d': (722, 515), 'cheville_d': (723, 620)},
                   'arm': box(728, 185, 895, 252)},
    },
}

# Pistolet dessiné à part sur la planche : contour, poignée et bouche, taille par rapport au corps.
HANDGUN = {'vane': {'cut': box(975, 572, 1262, 692), 'grip': (1024, 654), 'muzzle': (1250, 590), 'size': .46}}

# Capes et ponchos : un point de la planche (le col) posé sur le col du corps ; `hole` : la doublure
# ouverte, rendue transparente.
CLOTH = {
    'sniper': {'face': {'from': (967, 130), 'to': (153, 205), 'size': .96, 'hole': [(962, 140), (978, 140), (1030, 372), (905, 372)]},
               'dos': {'from': (1206, 128), 'to': (401, 200), 'size': .96},
               'profil': {'from': (968, 432), 'to': (650, 208), 'size': 1.0}},
    'masked': {'face': {'from': (1022, 170), 'to': (165, 250), 'size': .84},
               'dos': {'from': (1218, 170), 'to': (415, 245), 'size': .84},
               'profil': {'from': (1122, 398), 'to': (652, 242), 'size': .80}},
    # Manteau long de Cole : manches retirées (le bras mécanique reste nu), ouvert devant, l'étoile au revers.
    'marshal': {'face': {'from': (995, 100), 'to': (159, 192), 'size': 1.12,
                         'hole': [(975, 92), (1014, 92), (1024, 112), (1012, 170), (1010, 200), (1013, 245), (1028, 430), (1029, 458), (960, 458), (961, 428), (972, 245), (975, 200), (961, 137), (971, 103)],
                         'cut': [[(912, 172), (945, 176), (940, 230), (932, 275), (925, 310), (885, 308), (896, 230)], [(1045, 175), (1078, 172), (1088, 230), (1100, 302), (1064, 309), (1060, 265), (1050, 220)]]},
                'dos': {'from': (1215, 100), 'to': (415, 192), 'size': 1.12,
                        'cut': [[(1134, 174), (1161, 175), (1158, 230), (1150, 308), (1114, 305), (1120, 230)], [(1269, 174), (1298, 174), (1308, 230), (1319, 305), (1283, 308), (1273, 255)]]},
                'profil': {'from': (858, 352), 'to': (662, 194), 'size': 1.18,
                           'patch': [(822, 425), (855, 427), (857, 470), (866, 520), (874, 548), (840, 553), (825, 510), (820, 460)]}},
}
# Manche droite du manteau de face, reportée sur le bras de chair : épaule, coude, poignet sur la planche.
SLEEVE = {'marshal': {'cut': [(1042, 150), (1080, 165), (1089, 230), (1101, 302), (1063, 310), (1059, 265), (1048, 215), (1040, 180)],
                      'at': [(1060, 168), (1072, 232), (1083, 303)]}}
CLOTH['veuve'] = {
    'face': {'from': (975, 420), 'to': (196, 148), 'size': 1.34,
             'hole': [(961, 405), (1004, 405), (1003, 470), (1012, 560), (1030, 692), (934, 692), (950, 560), (962, 470)],
             'cut': [[(892, 492), (938, 492), (932, 596), (892, 596)], [(1038, 492), (1074, 492), (1074, 596), (1038, 596)]]},
    'dos': {'from': (985, 820), 'to': (527, 146), 'size': 1.34,
            'cut': [[(894, 892), (940, 892), (934, 996), (894, 996)], [(1040, 892), (1078, 892), (1078, 996), (1040, 996)]]},
    'profil': {'from': (1122, 432), 'to': (762, 150), 'size': 1.34}}

# Fusil du sniper : sa crosse (grip) et son bout ; `rest` : place de la crosse, `angle` : pente du canon au repos.
RIFLE = {'cut': box(992, 500, 1322, 605), 'grip': (1045, 565), 'fore': (1150, 556), 'muzzle': (1316, 540),
         'face': {'at': (112, 318), 'angle': 16}, 'dos': {'at': (342, 318), 'angle': 16}, 'profil': {'at': (640, 322), 'angle': 14}}
RIFLES = {'sniper': RIFLE,
          'veuve': {'cut': box(30, 1070, 606, 1176), 'grip': (168, 1136), 'fore': (400, 1127), 'muzzle': (597, 1120), 'size': .70,
                    'face': {'at': (146, 370), 'angle': 24}, 'dos': {'at': (478, 370), 'angle': 24}, 'profil': {'at': (762, 312), 'angle': 16}},
          'marshal': {'cut': box(934, 542, 1314, 632), 'grip': (1068, 590), 'fore': (1178, 573), 'muzzle': (1306, 556), 'size': .86,
                      'face': {'at': (119, 318), 'angle': 20}, 'dos': {'at': (356, 318), 'angle': 20}, 'profil': {'at': (662, 322), 'angle': 18}}}
SHIELD = {'face': {'cut': box(950, 92, 1120, 385), 'from': (1033, 235), 'at': (256, 392), 'size': (.62, .62)},
          'dos': {'cut': box(1140, 92, 1312, 385), 'from': (1227, 235), 'at': (340, 392), 'size': (.62, .62)},
          'profil': {'cut': box(1088, 402, 1200, 705), 'from': (1140, 550), 'at': (768, 392), 'size': (.66, .66)}}


def sheet(kind):
    name = 'bandit-masque' if kind == 'masked' else kind
    rgb, alpha = keyed(f'art/sources/{name}-planche.png')
    if kind == 'veuve':
        # Son optique est vert acide : seul le vert franc du fond est retiré.
        raw = np.asarray(Image.open(f'art/sources/{name}-planche.png').convert('RGB')).astype(float) / 255
        flat = raw[..., 1] - np.maximum(raw[..., 0], raw[..., 2])
        ground = ndimage.binary_dilation(flat > .6, iterations=2)
        alpha = np.where(ground, alpha, 1.0)
        rgb = np.where(ground[..., None], rgb, raw)
    # Liseré jaune orangé des pièces et des trous : hors du trait noir, donc retiré.
    near = ndimage.distance_transform_edt(alpha > .5) <= (2.0 if kind == 'veuve' else 5.5)
    hue, sat, light = hsv(rgb)
    rim = near & (hue > 12) & (hue < 75) & (sat > .28) & (light > .34)
    rim = ndimage.binary_dilation(rim) & near
    if kind == 'marshal':
        # Planche plus chargée : le liseré vire au jaune vert dans les creux étroits (fentes du manteau, aisselles).
        wide = ndimage.distance_transform_edt(alpha > .5) <= 8.0
        rim = rim | (wide & (hue > 40) & (hue < 100) & (sat > .45) & (light > .45))
        # Creux trop fins pour être détourés : il y reste du jaune vert franc, absent du dessin (l'étoile exceptée).
        stray = (hue > 46) & (hue < 110) & (sat > .5) & (light > .45)
        coats = np.zeros_like(stray)
        coats[:540, 850:] = True
        coats[330:, 790:930] = True
        stray |= coats & (hue > 28) & (hue < 65) & (sat > .4) & (light > .82)      # cuir sombre : rien d'aussi clair
        stray[135:172, 1008:1044] = False
        stray[540:, 930:] = False      # la carabine garde ses cuivres
        alpha = np.where(stray, 0, alpha)
    alpha = alpha * (1 - ndimage.gaussian_filter(rim.astype(float), .6))
    return rgb, alpha


def paint(kind, rgb, alpha):
    """Retouches de couleur, faites sur toute la planche."""
    hue, sat, light = hsv(rgb)
    if kind == 'sniper':
        cloth = np.zeros_like(alpha)
        cloth[:, 830:] = 1
        cloth[490:620, 985:] = 0
        body = (1 - cloth) * (alpha > .3)
        # Corps relevé pour la nuit ; cape écrue un peu baissée pour ne pas voler l'œil à Vesper.
        rgb = np.where(body[..., None] > 0, np.clip(rgb ** .82 * 1.04, 0, 1), rgb)
        rgb = np.where(cloth[..., None] > 0, rgb * .86, rgb)
    if kind == 'veuve':
        # Habits noirs relevés pour se détacher des rochers au crépuscule.
        rgb = np.clip(rgb ** .92 * 1.02, 0, 1)
    if kind == 'marshal':
        coat = np.zeros_like(alpha)
        coat[:540, 850:] = 1
        coat[330:, 790:930] = 1
        # Manteau noir relevé pour rester lisible la nuit.
        rgb = np.where(coat[..., None] > 0, np.clip(rgb ** .95 * .96, 0, 1), rgb)
    if kind == 'enforcer':
        shield = np.zeros_like(alpha)
        shield[:, 940:] = 1
        grey = (rgb @ [.3, .55, .15])[..., None]
        olive = np.clip(grey * 1.75 * np.array(OLIVE) / 255, 0, 1)
        rgb = np.where(shield[..., None] > 0, olive, rgb * .74)
        visor = (hue > 10) & (hue < 55) & (sat > .7) & (light > .75) & (shield == 0)
        rgb[visor] = np.clip(rgb[visor] / .74, 0, 1)
    return rgb


class View:
    def __init__(self, kind, name, spec, art):
        self.kind, self.name, self.spec = kind, name, spec
        self.rgb, self.alpha = art
        self.flip = spec.get('flip', False)
        self.scale = DRAWN[kind] * N / (spec['feet'][1] - spec['top'])
        self.feet = FEET - [spec.get('shift', 0), 0]      # vue décalée pour que l'arme tendue tienne dans la case
        marks, _ = ndimage.label(ndimage.binary_dilation(self.alpha > .4, iterations=2))
        x, y = spec['body']
        self.marks, self.mine = marks, marks[y, x]
        assert self.mine, (kind, name, 'point du corps sur le vert')

    def to(self, p):
        """Point de la planche vers le canevas."""
        sx = -self.scale if self.flip else self.scale
        return np.array([self.feet[0] + (p[0] - self.spec['feet'][0]) * sx, self.feet[1] + (p[1] - self.spec['feet'][1]) * self.scale])

    def units(self, p):
        return [round(float(v) * K, 1) for v in self.to(p)]


def warp(rgb, alpha, src, dst, sx, sy, angle=0.0, flip=False):
    """Élément de la planche posé sur le canevas : le point `src` va en `dst`."""
    c, s = np.cos(np.radians(angle)), np.sin(np.radians(angle))
    forward = np.array([[c, -s], [s, c]]) @ np.diag([-sx if flip else sx, sy])      # (x, y)
    back = np.linalg.inv(forward)
    matrix = back[::-1, ::-1]                                                       # (y, x)
    offset = np.array(src[::-1], float) - matrix @ np.array(dst[::-1], float)
    pull = lambda ch: ndimage.affine_transform(ch.astype(np.float32), matrix, offset, output_shape=(N, N), order=1)
    premul = [pull(rgb[..., i] * alpha) for i in range(3)]
    a = pull(alpha)
    colour = np.stack(premul, -1) / np.maximum(a, 1e-4)[..., None]
    return np.clip(colour, 0, 1).astype(np.float32), np.clip(a, 0, 1)


def on_sheet(shape, alpha):
    """Masque d'un contour donné en pixels de la planche."""
    from PIL import ImageDraw
    im = Image.new('L', (alpha.shape[1], alpha.shape[0]))
    for poly in shape if isinstance(shape[0], list) else [shape]:
        ImageDraw.Draw(im).polygon([tuple(map(float, p)) for p in poly], fill=255)
    return np.asarray(im) > 0


def relief(rgb, alpha):
    """Relief tiré du dessin : bords arrondis, traits en creux."""
    high = 14 * ndimage.gaussian_filter(alpha, 7) + 3.0 * ndimage.gaussian_filter(rgb.mean(-1) * alpha, 1.6)
    down, across = np.gradient(high)
    normal = np.dstack([-across, down, np.ones_like(high)])
    return ((normal / np.linalg.norm(normal, axis=-1, keepdims=True) * .5 + .5) * 255).astype(np.float32)


def finish(rgb, alpha):
    ink = rgb * 255
    return ink.astype(np.float32), alpha.astype(np.float32), relief(rgb, alpha)


def fill(rgb, known):
    near = ndimage.distance_transform_edt(~known, return_distances=False, return_indices=True)
    full = rgb[near[0], near[1]]
    return np.stack([ndimage.gaussian_filter(full[..., i], 3) for i in range(3)], -1)


def segment(a, b, rows, cols):
    d = b - a
    t = np.clip(((cols - a[0]) * d[0] + (rows - a[1]) * d[1]) / max(d @ d, 1e-6), 0, 1)
    return np.hypot(cols - a[0] - t * d[0], rows - a[1] - t * d[1])


def body_parts(view, rgb, alpha):
    """Répartit les pixels du corps entre les os. Rend {pièce: (couleur, opacité)}."""
    j = {k: view.to(p) for k, p in view.spec['joints'].items()}
    wide = {'veuve': 1.3, 'marshal': 1.22, 'sniper': 1.0, 'enforcer': 1.45, 'robot': 1.5, 'masked': 1.12, 'vane': 1.1}[view.kind]
    rows, cols = np.mgrid[0:N, 0:N].astype(float)
    ankle = lambda s: j['cheville_' + s]
    ground = lambda s: np.array([ankle(s)[0], FEET[1]])
    neck = j['tete'] + np.array([0, 16.0])
    # pièce : (os de a à b, demi-largeur, jointures qui débordent avec leur rayon)
    parts = {'head': (j['tete'] + [0, -40], j['tete'] + [0, -4], 26, [(neck, 14)]),
             'torso': (j['torse'] + [0, -80], j['bassin'], 40, [(j['bassin'], 30)])}
    for s in 'gd':
        parts['upper_' + s] = (j['epaule_' + s], j['coude_' + s], 17, [(j['epaule_' + s], 20), (j['coude_' + s], 14)])
        parts['fore_' + s] = (j['coude_' + s], j['main_' + s] + (j['main_' + s] - j['coude_' + s]) * .18, 16, [(j['coude_' + s], 15)])
        parts['thigh_' + s] = (j['hanche_' + s] + [0, 12], j['genou_' + s], 24, [(j['hanche_' + s] + [0, 12], 22), (j['genou_' + s], 19)])
        parts['shin_' + s] = (j['genou_' + s], ankle(s) + [0, -8], 20, [(j['genou_' + s], 18), (ankle(s), 14)])
        parts['foot_' + s] = (ankle(s) + [0, 8], ground(s) + [0, -10], 22, [(ankle(s), 15)])
    names = list(parts)
    far = np.stack([segment(a, b, rows, cols) / (w * wide * view.scale / 1.07) for a, b, w, _ in (parts[n] for n in names)])
    # La tête s'arrête au cou, les pieds commencent à la cheville, les jambes sous la ceinture.
    far[names.index('head')][rows > neck[1]] = 1e9
    for s in 'gd':
        far[names.index('foot_' + s)][rows < ankle(s)[1] - 6] = 1e9
        for n in ('thigh_', 'shin_'):
            far[names.index(n + s)][rows < j['bassin'][1] + 4] = 1e9
            far[names.index(n + s)][rows > ankle(s)[1] + 4] = 1e9
    label = np.argmin(far, 0)
    done = {}
    for i, n in enumerate(names):
        a, b, w, joints = parts[n]
        own = label == i
        for at, r in joints:
            near = np.hypot(cols - at[0], rows - at[1]) < r * wide * .8
            # Le débord d'une jambe ne prend pas la main qui pend à côté d'elle.
            own |= near & ~np.isin(label, [names.index(x) for x in ('fore_g', 'fore_d') if x != n])
        done[n] = (rgb, alpha * ndimage.gaussian_filter(own.astype(float), .7).clip(0, 1))
    return done, j


def build(kind, name, views, arts):
    view = views[name]
    spec = view.spec
    rgb, alpha = arts
    own = alpha * (view.marks == view.mine)
    s = view.scale
    taken = np.zeros_like(own, bool)
    weapon = None
    if 'weapon' in spec:
        weapon = on_sheet(spec['weapon'], own)
        if 'arm' not in spec:
            # Arme qui pend : tout ce qui est dans son cadre part avec la main.
            taken |= weapon
    for what in ('erase', 'arm'):
        if what in spec:
            taken |= on_sheet(spec[what], own)
    body_rgb, body_alpha = warp(rgb, np.where(taken, 0, own), spec['feet'], view.feet, s, s, flip=view.flip)
    done, j = body_parts(view, body_rgb, body_alpha)

    if 'mend' in spec:                      # veste rebouchée là où passait un bras
        hole = warp(rgb, on_sheet(spec['mend'], own).astype(float), spec['feet'], view.feet, s, s, flip=view.flip)[1]
        dirty = warp(rgb, taken.astype(float), spec['feet'], view.feet, s, s, flip=view.flip)[1]
        known = (body_alpha > .97) & (ndimage.maximum_filter(dirty, 9) < .05) & (body_rgb.sum(-1) > .25)
        patch = fill(body_rgb, known) * .92
        where = np.clip(hole * ((body_alpha < .9) | (dirty > .05)), 0, 1)
        c, a = done['torso']
        done['torso'] = (c * (1 - where[..., None]) + patch * where[..., None], np.maximum(a, where))

    if 'arm' in spec:                       # bras armé tendu, découpé à part
        arm_rgb, arm_alpha = warp(rgb, np.where(on_sheet(spec['arm'], own) | ((weapon if weapon is not None else taken & False) & (own > 0)), own, 0), spec['feet'], view.feet, s, s, flip=view.flip)
        cols = np.mgrid[0:N, 0:N][1]
        # Ce que le partage avait donné aux bras n'est pas dans le cadre du bras armé : c'est le torse.
        c, a = done['torso']
        done['torso'] = (c, np.maximum.reduce([a, done['upper_g'][1], done['fore_g'][1]]))
        elbow, shoulder = j['coude_g'][0], j['epaule_g'][0]
        done['upper_g'] = (arm_rgb, arm_alpha * (cols < elbow + 10))
        # Le moignon sous l'épaulière vient du torse rebouché.
        stub = np.hypot(cols - shoulder - 18, np.mgrid[0:N, 0:N][0] - j['epaule_g'][1]) < 13
        done['upper_g'] = (np.where(stub[..., None] & (arm_alpha[..., None] < .5), done['torso'][0], arm_rgb), np.maximum(done['upper_g'][1], done['torso'][1] * stub))
        done['fore_g'] = (arm_rgb, arm_alpha * (cols > elbow - 8))
    elif weapon is not None:
        w_rgb, w_alpha = warp(rgb, np.where(weapon, own, 0), spec['feet'], view.feet, s, s, flip=view.flip)
        c, a = done['fore_g']
        done['fore_g'] = (np.where(w_alpha[..., None] > a[..., None] * .5, w_rgb, c), np.maximum(a, w_alpha))
        for n, (c, a) in done.items():
            if n != 'fore_g':
                done[n] = (c, a * (1 - ndimage.maximum_filter(w_alpha, 3)))

    if 'cannon' in spec:                    # canon d'avant-bras de la face, couché vers l'avant
        made = spec['cannon']
        cut_ = np.where(on_sheet(made['cut'], alpha), alpha, 0)
        way = np.subtract(made['muzzle'], made['elbow'])
        angle = -np.degrees(np.arctan2(way[1], way[0]))
        elbow = j['coude_g'] + [-4, 0]
        c, a = warp(rgb, cut_, made['elbow'], elbow, s, s, angle=angle)
        done['fore_g'] = (c, a)

    if 'borrow' in spec:                    # pièces prises à une autre vue, à la même place par rapport à l'épaule
        other_name, names = spec['borrow']
        other = views[other_name]
        theirs = other.to
        o_rgb, o_alpha = warp(rgb, alpha * (other.marks == other.mine), other.spec['feet'], other.feet, other.scale, other.scale, flip=other.flip)
        parts, oj = body_parts(other, o_rgb, o_alpha)
        for n in names:
            side = n[-1]
            move = j['epaule_' + side] - oj['epaule_' + side]
            c, a = parts[n]
            done[n] = (ndimage.shift(c, (move[1], move[0], 0), order=1), ndimage.shift(a, (move[1], move[0]), order=1))
        for joint in ('coude_', 'main_'):
            for side in 'gd':
                j[joint + side] = oj[joint + side] + j['epaule_' + side] - oj['epaule_' + side]

    extra = {}
    if kind in CLOTH:
        made = CLOTH[kind][name]
        flat = view.to(made['to'])
        piece = np.where(marks_at(view, made['from']), alpha, 0)
        if 'hole' in made:
            piece = piece * ~on_sheet(made['hole'], alpha)
        if 'cut' in made:
            piece = piece * ~on_sheet(made['cut'], alpha)
        cloth = rgb
        if 'patch' in made:                 # manche peinte sur le pan : recouverte du cuir voisin
            over = ndimage.binary_dilation(on_sheet(made['patch'], alpha), iterations=2)
            cloth = np.where(over[..., None], np.roll(rgb, -96, 0) * .96, rgb)
        c, a = warp(cloth, piece, made['from'], flat, s * made['size'], s * made['size'], flip=view.flip)
        done['cape'] = (c, a)
    if kind in SLEEVE:
        dress(kind, rgb, alpha, s, done, j)
    if kind in RIFLES:
        rifle = RIFLES[kind]
        made = rifle[name]
        at = view.to(made['at'])
        cut_ = np.where(on_sheet(rifle['cut'], alpha), alpha, 0)
        big = s * rifle.get('size', 1.05)
        # De dos le canon reste vers la droite de l'image, comme de face.
        angle = made['angle']
        c, a = warp(rgb, cut_, rifle['grip'], at, big, big, angle=angle)
        done['gun'] = (c, a)
        turn = np.array([[np.cos(np.radians(angle)), -np.sin(np.radians(angle))], [np.sin(np.radians(angle)), np.cos(np.radians(angle))]])
        spot = lambda p: at + turn @ (np.subtract(p, rifle['grip']) * big)
        rise = np.degrees(np.arctan2(rifle['muzzle'][1] - rifle['grip'][1], rifle['muzzle'][0] - rifle['grip'][0]))
        extra = {'grip': at, 'fore': spot(rifle['fore']), 'muzzle': spot(rifle['muzzle']), 'axis': 90 + angle + (0 if kind == 'sniper' else round(float(rise), 1))}
    elif kind == 'enforcer':
        made = SHIELD[name]
        cut_ = np.where(on_sheet(made['cut'], alpha), alpha, 0)
        at = view.to(made['at'])
        done['shield'] = warp(rgb, cut_, made['from'], at, s * made['size'][0], s * made['size'][1])
        extra = {'shield': at}
    if kind in HANDGUN:                     # pistolet posé dans la main armée : à l'horizontale de profil, pendant sinon
        made = HANDGUN[kind]
        big = s * made['size']
        angle = 0.0 if name == 'profil' else 90.0
        at = j['main_g']
        g_rgb, g_alpha = warp(rgb, np.where(on_sheet(made['cut'], alpha), alpha, 0), made['grip'], at, big, big, angle=angle)
        c, a = done['fore_g']
        done['fore_g'] = (np.where(g_alpha[..., None] > .5, g_rgb, c), np.maximum(a, g_alpha))
        turn = np.array([[np.cos(np.radians(angle)), -np.sin(np.radians(angle))], [np.sin(np.radians(angle)), np.cos(np.radians(angle))]])
        extra['muzzle'] = at + turn @ (np.subtract(made['muzzle'], made['grip']) * big)
    if 'muzzle' not in extra:
        if 'cannon' in spec:
            made = spec['cannon']
            extra['muzzle'] = j['coude_g'] + [-4 + np.linalg.norm(np.subtract(made['muzzle'], made['elbow'])) * s, 0]
        elif weapon is not None:
            a = done['fore_g'][1]
            ys, xs = np.where(a > .5)
            if 'arm' in spec:
                tip = xs.max()
                extra['muzzle'] = np.array([tip, np.median(ys[xs > tip - 4])])
            else:
                tip = ys.max()
                extra['muzzle'] = np.array([np.median(xs[ys > tip - 4]), tip])
        else:
            extra['muzzle'] = j['main_g']

    out = Path('personnages') / kind / name
    out.mkdir(parents=True, exist_ok=True)
    pieces = {n: tidy(finish(c, a)) for n, (c, a) in done.items() if (a > .2).sum() > 40}
    pack(pieces, list(pieces), dict.fromkeys(pieces, (0, 0)), out, 1000)
    u = lambda p: [round(float(v) * K, 1) for v in p]
    scene = {'kind': kind, 'view': name, 'metre': round(DRAWN[kind] * U / TALL[kind], 1), 'centre': u(view.feet),
             'joints': {k: u(p) for k, p in j.items()}, 'sole': u((0, view.feet[1]))[1]}
    for k, v in extra.items():
        scene[k] = v if k == 'axis' else u(v)
    if 'cape' in pieces:
        ys, xs = np.where(pieces['cape'][1] > .2)
        scene['cape'] = [round(float(v) * K, 1) for v in (xs.min(), ys.min(), xs.max(), ys.max())]
    (out / 'scene.json').write_text(json.dumps(scene, indent=1), 'utf8')


def dress(kind, rgb, alpha, s, done, j):
    """Enfile la manche du manteau sur le bras de chair (d) : la main reste nue."""
    made = SLEEVE[kind]
    cloth = np.where(on_sheet(made['cut'], alpha), alpha, 0)
    at = np.array(made['at'], float)
    rows = np.mgrid[0:alpha.shape[0], 0:alpha.shape[1]][0]
    for piece, a, b, keep, joint in (('upper_d', 'epaule_d', 'coude_d', (rows < at[1][1] + 8) & (rows > at[0][1] - 4), 0), ('fore_d', 'coude_d', 'main_d', rows > at[1][1] - 8, 1)):
        source, goal = at[joint + 1] - at[joint], j[b] - j[a]
        turn = np.degrees(np.arctan2(goal[1], goal[0]) - np.arctan2(source[1], source[0]))
        length = np.linalg.norm(goal) / np.linalg.norm(source) * (.96 if joint else 1.06)
        c, w = warp(rgb, cloth * keep, at[joint], j[a], s * .96, length, angle=turn)
        under, a0 = done[piece]
        done[piece] = (under * (1 - w[..., None]) + c * w[..., None], np.maximum(a0, w) if joint else w)


def marks_at(view, p):
    """L'élément de la planche qui contient ce point (le col d'une cape, ses trous compris)."""
    x, y = p
    around = view.marks[y - 14:y + 40, x - 20:x + 20]
    mark = np.bincount(around[around > 0].ravel()).argmax()
    return view.marks == mark


# Poses à terre (art/sources/chutes.webp), x en pixels de cette planche,
# y compté depuis la rangée du sniper : ses chapeaux et ses jambes, puis les boucliers de l'enforcer.
HATS = [[(92, 16), (162, 14), (166, 62), (92, 66)], [(392, 60), (474, 60), (474, 110), (394, 112)], [(658, 112), (744, 114), (742, 170), (660, 172)], [(1176, 186), (1240, 190), (1236, 252), (1180, 250)]]
PANTS = [[(96, 128), (196, 122), (206, 214), (118, 222)], [(392, 212), (496, 214), (500, 282), (396, 280)], [(806, 196), (892, 204), (900, 262), (808, 250)], [(985, 244), (1048, 238), (1052, 272), (985, 274)]]
SHIELDS = [[(180, 340), (232, 342), (295, 505), (240, 520)], [(494, 404), (556, 400), (602, 578), (542, 588)], [(748, 470), (806, 450), (872, 570), (816, 586)], [(1046, 576), (1070, 520), (1188, 528), (1196, 580)]]


def falls():
    """Reteint les deux rangées de poses à terre comme les corps debout."""
    old = np.asarray(Image.open('art/sources/chutes.webp').convert('RGBA')).astype(float) / 255
    out = np.asarray(Image.open('assets/falls.webp').convert('RGBA')).astype(float) / 255
    out = out.copy()
    tile = old.shape[1] // 4
    hue, sat, _ = hsv(old[..., :3])
    purple = np.clip((sat - .2) / .12, 0, 1) * np.clip((48 - np.abs(hue + 40)) / 8, 0, 1)
    grey = (old[..., :3] @ [.4, .4, .2])[..., None]
    y, x = np.mgrid[0:old.shape[0], 0:old.shape[1]]
    low = lambda shapes: on_sheet([[(px, py + tile) for px, py in shape] for shape in shapes], old[..., 3])
    pants, hats, shields = low(PANTS), low(HATS), low(SHIELDS)
    eyes = ((np.abs(np.abs(hue) - 180) < 40) & (sat > .3) & (old[..., :3].max(-1) > .5)).astype(float)
    tone = lambda colour, gain: np.clip(grey * gain * np.array(colour) / 255, 0, 1)
    for row, parts in ((1, [(purple * ~(pants | hats), tone((226, 214, 184), 2.3)), (purple * pants, tone((96, 84, 72), 1.7)),
                              (purple * hats, tone((118, 82, 58), 1.8)), (eyes, tone((255, 170, 40), 2.6))]),
                       (2, [(purple * ~shields, tone((168, 172, 178), 2.0)), (shields.astype(float), tone(OLIVE, 2.1))])):
        band = slice(row * tile, (row + 1) * tile)
        rgb = old[band, :, :3].copy()
        for weight, colour in parts:
            w = ndimage.gaussian_filter(weight[band].astype(float), .6)[..., None]
            rgb = rgb * (1 - w) + colour[band] * w
        out[band, :, :3], out[band, :, 3] = rgb, old[band, :, 3]
    Image.fromarray((out * 255).round().astype('uint8')).save('assets/falls.webp', lossless=True, exact=True)


def main():
    if len(sys.argv) == 1:
        falls()
    for kind in sys.argv[1:] or list(KINDS):
        rgb, alpha = sheet(kind)
        art = (paint(kind, rgb, alpha), alpha)
        views = {name: View(kind, name, spec, art) for name, spec in KINDS[kind].items()}
        for name in views:
            build(kind, name, views, art)
            print(kind, name)


if __name__ == "__main__":
    main()
