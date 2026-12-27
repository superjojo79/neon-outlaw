# Solo d'harmonica : essai ACE-Step 1.5 en local

Deux relectures de `harmonica-solo.flac` (notre rendu de banque) par ACE-Step 1.5 turbo, en mode cover.
Elles n'ont pas été écoutées par leur auteur : le tri repose sur des mesures. **À valider à l'oreille.**

| Fichier | Mode | `audio_cover_strength` | `cover_noise_strength` | Graine | Notes justes | Trames à ±50 cents | Écart spectral à la source |
|---|---|---|---|---|---|---|---|
| `harmonica-ace-a.ogg` | `cover` | 0,8 | 0,25 | 9 | 7/7 | 94 % | 14,6 dB (la plus transformée) |
| `harmonica-ace-b.ogg` | `cover` | 1,0 | 0,5 | 88 | 7/7 | 98 % | 12,5 dB (plus proche de la source) |

## Réglages communs

- `acestep-v15-turbo`, 8 pas, int8, déchargement CPU, sans LM (`thinking=False`)
- 9 s, 72 BPM, ré majeur, `lyrics="[Instrumental]"`
- Consigne : « Solo western harmonica, completely alone and unaccompanied. Slow, expressive, lonesome phrasing
  with breath, gentle bends and vibrato, natural spacious reverb. No other instruments, no drums, no bass,
  no guitar, no strings, no voice. »
- Retouches : niveau ramené à celui de la source (-18,9 dB RMS), fondu de 30 ms à la fin, OGG Vorbis q6.

## Écarts de hauteur mesurés sur les OGG (médiane par note, en cents)

Suivi YIN, fenêtres prises sur la source ; la part entre parenthèses est celle des trames à ±50 cents.

| Note | A4 | D5 | F#5 | E5 | D5 | B4 | A4 |
|---|---|---|---|---|---|---|---|
| a | +1 (95 %) | +1 (100 %) | 0 (94 %) | +3 (69 %) | +2 (100 %) | 0 (100 %) | +2 (100 %) |
| b | +1 (100 %) | 0 (100 %) | 0 (100 %) | 0 (86 %) | +3 (100 %) | -1 (100 %) | +2 (100 %) |

## Les douze tirages

- Suivent la mélodie (7/7) : 6, dont trois en `cover-nofsq` très proches de la source.
- Écartés pour la mélodie : 6 (de 1/7 à 6/7 ; surtout `cover_noise_strength` à 0 ou 0,15, ou des notes sautant à l'octave supérieure ou au-delà).
- Un tirage à 7/7 et 98 % (`cover`, 1,0 / 0,25, graine 1207) écarté pour un creux au milieu de la première note.

## Limites

- Le bruit sous 150 Hz (-29 dB pour a, -32 dB pour b, contre -42 dB dans la source) et la queue après 8 s
  (vers -53 dB contre -85 dB) sont plus forts que dans la source. Non filtrés.
- L'attaque arrive 15 à 24 ms après celle de la source.
- L'absence d'autre instrument n'est pas prouvée : moins de 2 % de l'énergie (80 Hz – 8 kHz) tombe hors des
  harmoniques de la note jouée.

## Licence

Lu dans l'installation locale : `LICENSE` du dépôt ACE-Step-1.5 (MIT) et `checkpoints/README.md`, la carte du
modèle (`license: mit`). La carte dit que la musique générée peut servir à des fins commerciales et décrit des
données d'entraînement sous licence, libres de droits ou synthétiques ; ce sont les déclarations de l'éditeur,
non vérifiées. Le dossier `acestep-v15-turbo` n'a pas de licence séparée. L'encodeur de texte
`Qwen3-Embedding-0.6B` n'a ni fichier de licence ni carte en local. La carte officielle
(huggingface.co/Qwen/Qwen3-Embedding-0.6B, consultée le 2026-12-26, révision `97b0c61`) indique
`apache-2.0`, qui permet l'usage commercial. L'identité des poids locaux avec cette révision n'a pas été comparée.
