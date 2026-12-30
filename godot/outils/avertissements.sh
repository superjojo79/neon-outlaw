#!/usr/bin/env bash
# Traite une liste d'avertissements GDScript en erreurs, sans toucher au réglage du
# jeu : override.cfg n'existe que le temps du contrôle. Lancer après « --import ».
# GODOT : chemin de l'exécutable. Les règles absentes de la liste restent de la dette.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT=${GODOT:-godot}
if [ -e override.cfg ]; then echo "override.cfg existe déjà" >&2; exit 2; fi
trap 'rm -f override.cfg' EXIT
{
  echo '[debug]'
  for regle in confusable_identifier incompatible_ternary int_as_enum_without_cast \
      integer_division narrowing_conversion shadowed_global_identifier shadowed_variable \
      shadowed_variable_base_class standalone_expression \
      unassigned_variable unreachable_code unreachable_pattern unused_local_constant \
      unused_parameter unused_private_class_variable unused_signal unused_variable \
      untyped_declaration; do
    echo "gdscript/warnings/$regle=2"
  done
} > override.cfg
"$GODOT" --headless --path . -s outils/avertissements.gd 2>&1
