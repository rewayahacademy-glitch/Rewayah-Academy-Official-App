#!/usr/bin/env bash
# Le robot joue tout, en même temps, par tranches d'étapes : une minute environ.   bash essais/tous.sh <adresse> <dossier des comptes rendus> [filtre]
U="$1"; O="$2"; F="${3:-.}"; R="$(cd "$(dirname "$0")" && pwd)/robot.js"; mkdir -p "$O"; cd "$O"; rm -f *.txt
L=(); for t in enfant adolescent adulte; do
  L+=("lettres $t rattraper:0-1" "lettres $t rattraper:2-3" "lettres $t rattraper:4-5" "lettres $t rattraper:6-8" "lettres $t reviser:1-4"); L+=("ablutions $t rattraper:0-2" "ablutions $t rattraper:3-4" "ablutions $t rattraper:5-8"); L+=("priere $t rattraper:0-2" "priere $t rattraper:3-6"); done
L+=("coran enfant rattraper:0-2" "coran adolescent reviser:0-1")
printf '%s\n' "${L[@]}" | grep -E "$F" | xargs -P "${P:-6}" -I{} bash -c 'set -- {}; timeout "${T:-170}" node "'"$R"'" "'"$U"'" $1 $2 $3 > "$1-$2-${3//:/_}.txt" 2>&1'
grep -h -E "FINI|SONS|BLOQU|ECHEC|ERREUR|error|warning" *.txt | sort | uniq -c | sort -rn
