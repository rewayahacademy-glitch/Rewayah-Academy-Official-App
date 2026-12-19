#!/bin/bash
# H29 (pilote, 19/12/2026) : rejoue les scénarios de supabase/tests/scenarios_rattrapes.txt, après ceux de ci.yml.
#
# Un nom seul : rejoué sur la base commune ($1, « postgres » en CI), à la suite des autres scénarios.
# « isole » devant le nom : rejoué seul, sur une copie neuve du modèle ($2) pris juste après les migrations, puis
# la copie est jetée (base de CI, jamais la production).
# Tous les scénarios sont rejoués même si l'un échoue ; la sortie dit lesquels, et le code de retour est 1 s'il y en a.
#
# Usage, depuis la racine du dépôt : PGHOST=... PGUSER=... bash supabase/tests/rejouer_rattrapes.sh [base] [modele]
set -u
LISTE=supabase/tests/scenarios_rattrapes.txt
BASE=${1:-postgres}
MODELE=${2:-modele_rattrapes}
PSQL="psql -h ${PGHOST:-postgres} -U ${PGUSER:-postgres} -v ON_ERROR_STOP=1 -q"
n=0
echecs=()
while read -r mode fichier _; do
  [ -z "${mode:-}" ] && continue
  case "$mode" in \#*) continue ;; esac
  if [ "$mode" != "isole" ]; then fichier=$mode; mode=suite; fi
  n=$((n + 1))
  echo "::group::$fichier ($mode)"
  if [ "$mode" = "isole" ]; then
    copie="rattrape_$n"
    if $PSQL -d template1 -c "DROP DATABASE IF EXISTS $copie" -c "CREATE DATABASE $copie TEMPLATE $MODELE"; then
      $PSQL -d "$copie" -f "supabase/tests/$fichier" || echecs+=("$fichier")
      $PSQL -d template1 -c "DROP DATABASE IF EXISTS $copie" || true
    else
      echecs+=("$fichier (copie du modèle impossible)")
    fi
  else
    $PSQL -d "$BASE" -f "supabase/tests/$fichier" || echecs+=("$fichier")
  fi
  echo "::endgroup::"
done < "$LISTE"
echo "$n scénarios rattrapés, ${#echecs[@]} échec(s)"
for e in "${echecs[@]}"; do echo "::error::ÉCHEC $e"; done
[ ${#echecs[@]} -eq 0 ]
