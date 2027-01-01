#!/usr/bin/env bash
# Lance les tests depuis godot/. GODOT : chemin de l'exécutable. Ajouter « ecran »
# pour les tests qui dessinent (Xvfb suffit).
set -uo pipefail
cd "$(dirname "$0")/.."
GODOT=${GODOT:-godot}
mkdir -p build/tests
echec=0

# Toute ligne « ERROR: » fait échouer un test, sauf les fuites que le moteur
# signale à sa fermeture. Elles restent à corriger : l'issue 54, fermée, ne
# traitait que les Sprite2D orphelins. Motifs de ligne entière, types relevés
# un à un : en ajouter un seulement après examen.
rid='(N13RendererDummy15MaterialStorage(13DummyMaterial|11DummyShader)E'
rid+='|N13RendererDummy9DummyMeshE|PN13RendererDummy14TextureStorage12DummyTextureE'   # sans affichage
rid+='|N5GLES3(4Mesh|8Material|6Shader|7Texture)E'                                     # avec affichage
rid+='|PN18TextServerAdvanced(22ShapedTextDataAdvanced|12FontAdvanced)E)'              # polices et textes
fuites="^ERROR: [0-9]+ RID allocations of type '$rid' were leaked at exit\.\$"
fuites+='|^ERROR: [0-9]+ resources still in use at exit \(run with --verbose for details\)\.$'
fuites+='|^ERROR: [0-9]+ shaders of type CanvasShaderGLES3 were never freed$'
fuites+='|^ERROR: Texture with GL ID of [0-9]+: leaked [0-9]+ bytes\.$'

lance() { # nom, options du moteur, puis « -- » et options du test ; JOURNAL pour un nom propre
  local nom=$1 options=$2; shift 2
  local journal=${JOURNAL:-build/tests/$nom.log} code erreurs
  # shellcheck disable=SC2086
  timeout 600 "$GODOT" $options --audio-driver Dummy --path . -s "tests/$nom.gd" "$@" >"$journal" 2>&1
  code=$?
  erreurs=$(grep -a '^ERROR:' "$journal" | grep -avE "$fuites")
  if [ $code -ne 0 ] || [ -n "$erreurs" ] || grep -qE 'SCRIPT ERROR|Parse Error|Failed to load' "$journal"; then
    echec=1; echo "ÉCHEC $nom (code $code)"; tail -40 "$journal"
    if [ -n "$erreurs" ]; then echo "Erreurs inattendues de $nom :"; head -20 <<<"$erreurs"; fi
  else
    if [ "$nom" = campagne ]; then grep '^JOUABLE ' "$journal" || true; fi
    echo "ok    $nom : $(grep -E '^[^[:space:]]' "$journal" | grep -vE '^(ERROR|WARNING|Godot)' | tail -1)"
  fi
}

lance run --headless
lance vue --headless
lance contact --headless -- 100 6
lance rejeu_contact --headless
lance caisses --headless -- 100 5
lance couverts --headless -- 100 4
lance niveau --headless
# Campagne : « coeur » couvre règles, livraison, atelier et sauvegardes ; la
# simulation de victoire sans achat est découpée par arcs, un journal et un délai
# par tranche. Sans argument, tests/campagne.gd exécute tout d'un bloc.
JOURNAL=build/tests/campagne-coeur.log lance campagne --headless -- coeur
JOURNAL=build/tests/campagne-arc1.log lance campagne --headless -- jouable 0 1
JOURNAL=build/tests/campagne-arc2.log lance campagne --headless -- jouable 2 2
JOURNAL=build/tests/campagne-arc3.log lance campagne --headless -- jouable 3 3
JOURNAL=build/tests/campagne-arc4.log lance campagne --headless -- jouable 4 4
JOURNAL=build/tests/campagne-arc5.log lance campagne --headless -- jouable 5 5
lance son --headless
lance prologue --headless
lance scenes --headless
lance transitions --headless
lance marche --headless
lance vesper --headless
lance bandit --headless
lance tactique --headless
lance sniper --headless
lance marshal --headless
lance cole --headless
lance vane --headless
lance arc3 --headless
lance courant --headless
lance toucher --headless
lance sloane --headless
lance arc5 --headless
lance frisson --headless
lance enforcer --headless
lance robot --headless
lance masque --headless
lance gaz --headless
lance debusquer --headless
lance visee --headless
lance carabine --headless
lance pompe --headless
lance arrets --headless
lance arsenal --headless
lance duel --headless
for cadence in 30 60 120; do lance voile "--headless --fixed-fps $cadence" -- $cadence; done
if [ "${1:-}" = ecran ]; then
  lance niveau '--resolution 480x1000'
  lance niveaux '--resolution 480x1000'
  lance essai '--resolution 480x1000'
  lance joystick '--resolution 480x1000 --fixed-fps 60'
  lance panneau '--resolution 360x640'
  lance gestes '--resolution 480x1000'
  lance reflet '--resolution 720x1260'
  lance pages '--resolution 432x936' -- encoche
fi
exit $echec
