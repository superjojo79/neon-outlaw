# Solo d'harmonica : essai ACE-Step 1.5 « base » 2B

Relectures de `harmonica-solo.flac` (notre rendu de banque) par `acestep-v15-base` (2B, pas XL), à comparer à
`harmonica-ace-b.ogg` (turbo, voir `README.md`). Personne ne les a écoutées : le tri repose sur des mesures.
**À valider à l'oreille.** Le jeu utilise toujours `ace-b`.

## Résultat

Les trois fichiers ci-dessous font un peu mieux que `ace-b` sur le creux de la note tenue, le fond après la
dernière note, le bruit grave et l'énergie hors harmoniques. Les écarts sont modestes, et **leur timbre reste
plus près de notre rendu de banque que celui de `ace-b`** (2,3 à 3,0 dB d'écart contre 4,4). La mesure favorise
les tirages qui transforment peu la source : si `ace-b` a été retenu parce qu'il sonne moins synthétique, ces
trois-là ne sont pas forcément meilleurs.

| Fichier | Mode | Bruit (`cover_noise_strength`) | `guidance_scale` | Graine |
|---|---|---|---|---|
| `harmonica-base-1.ogg` | `cover-nofsq` | 0,0 | 4 | 9 |
| `harmonica-base-2.ogg` | `cover-nofsq` | 0,25 | 7 | 9 |
| `harmonica-base-3.ogg` | `extract` (piste WOODWINDS) | 0,0 | 7 | 9 |

`base-1` est le meilleur à la mesure sur le fond. Son réglage est instable : à bruit 0,0, les autres graines
essayées perdent toutes la mélodie (0 à 3 notes justes sur 7). Il n'est donc pas à généraliser.

## Mesures (sur les OGG)

| | source | `ace-b` | `base-1` | `base-2` | `base-3` |
|---|---|---|---|---|---|
| Notes justes (sur 7) | 7 | 7 | 7 | 7 | 7 |
| Trames à ±50 cents | 99,8 % | 99,8 % | 99,8 % | 99,8 % | 99,8 % |
| Creux sur la note tenue (3,95–6,5 s), dB | 0,7 | 2,4 | 1,2 | 1,1 | 1,6 |
| Pire creux ajouté par rapport à la source, dB | 0 | 3,7 | 2,0 | 1,8 | 1,8 |
| Fond 7–8 s, dB RMS | -52,6 | -49,0 | -52,8 | -52,3 | -51,7 |
| Fond après 8 s, dB RMS | -79,4 | -53,6 | -58,3 | -56,9 | -55,9 |
| Bruit sous 150 Hz, dB RMS | -60,6 | -51,5 | -59,1 | -55,0 | -54,0 |
| Énergie hors harmoniques (80 Hz–8 kHz) | 0,45 % | 1,16 % | 0,40 % | 0,47 % | 0,60 % |
| Écart spectral à la source, dB | 0 | 12,3 | 12,4 | 12,2 | 12,9 |
| Écart de timbre (harmoniques 1 à 10), dB | 0 | 4,4 | 3,0 | 2,3 | 2,9 |

Écarts de hauteur, médiane par note en cents (A4 D5 F#5 E5 D5 B4 A4) :

- `base-1` : +1, +1, 0, 0, +1, -1, +1
- `base-2` : +1, 0, +1, -1, -1, -1, +1
- `base-3` : +1, -5, +1, +2, -1, -1, +1

Méthode : suivi YIN sur des fenêtres déduites de la partition (72 BPM), niveau calé sur la source avant mesure.
La méthode diffère de celle de `README.md` ; `ace-b` a été remesuré ici pour comparer à méthode égale.
Le fond après la dernière note reste environ 21 dB au-dessus de celui de la source dans le meilleur cas.
L'absence d'autre instrument n'est pas prouvée par la part hors harmoniques.

## Réglages communs

- `acestep-v15-base`, 50 pas, `ode`/`euler`, `shift` 1,0, sans ADG, `audio_cover_strength` 1,0, sans LM
  (`thinking=False`), sans quantification, déchargement CPU ; RTX 5070 portable 8 Go, pic de 5,0 Go
- Code : dépôt ACE-Step-1.5 local au commit `2e59c9d`
- 9 s, 72 BPM, ré majeur, 4 temps, `lyrics="[Instrumental]"`
- Consigne : « Solo western harmonica, completely alone and unaccompanied. Slow, expressive, lonesome phrasing
  with breath, gentle bends and vibrato, natural spacious reverb. No other instruments, no drums, no bass,
  no guitar, no strings, no voice. »
- `base-3` : instruction « Extract the WOODWINDS track from the audio: »
- Retouches : niveau ramené à celui de la source (-18,8 dB RMS), fondu de 30 ms à la fin, OGG Vorbis q6,
  aucun filtrage.

## Les tirages

49 tirages : 25 en première série, 24 en seconde. Essayés : `cover` (bruit 0 à 0,85, force 0,8 et 1,0,
`guidance` 4 et 7, ADG, `shift` 3), `cover-nofsq` (bruit 0 à 0,5), `extract` et `complete`.
Le mode `cover` à bruit 0 ou 0,25 échoue souvent (mélodie perdue ou creux de plus de 10 dB).

Le processus a planté plusieurs fois (`access violation` au transfert d'un modèle sur le GPU) ; la relance
reprend les tirages manquants.

## Modèle et licence

- `ACE-Step/acestep-v15-base` (Hugging Face, redirigé vers l'organisation `ACE-Music`), révision
  `e432212fec32b8965a14ffa57ae653438d6abd14`, 4,79 Go
- Licence : **MIT**, d'après la carte du modèle. La carte dit la musique générée utilisable à des fins
  commerciales et les données d'entraînement sous licence, libres de droits ou synthétiques : déclarations de
  l'éditeur, non vérifiées. Pour l'encodeur de texte et le VAE, voir `README.md`.
- SHA-256 `model.safetensors` : `4177f600501a6d4bd81cadaa0abac557ffd15c54e5c8cb52053cdb24a0844d6b`
- SHA-256 `silence_latent.pt` : `a778e9dd942f5e8b2c09c55370782d318834432b03dabbcdf70e6ed49ad6358b`
- Au premier chargement, ACE-Step a remplacé les trois fichiers `.py` téléchargés par ceux de son dépôt local
  (`acestep/models/`). C'est ce code qui a produit les tirages.
