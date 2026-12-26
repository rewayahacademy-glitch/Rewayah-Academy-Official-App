#!/usr/bin/env bash
# rejouer.sh <port> <dossier des resultats> [combien a la fois] : tous les gestes, un livre et le Coran, aux quatre tailles de l'iPad et au telephone debout et couche. Environ douze minutes.
cd "$(dirname "$0")" || exit 1; export NODE_PATH=/opt/node22/lib/node_modules P=$1 R; R=$(cd "$2" && pwd)
g() { node gestes.js "$P" "$1" "$2" > "$R/gestes-$1-$2.txt" 2>&1; }; d() { node doubles.js "$P" "$1" "$2" > "$R/doubles-$1-$2.txt" 2>&1; }; p() { node pouce.js "$P" "$1" "$2" > "$R/pouce-$1-$2.txt" 2>&1; }
export -f g d p
{ for t in 820x1180 1180x820 1366x1024 1024x1366 390x844 844x390; do echo "g coran $t"; echo "g mushaf $t"; done; for t in 820x1180 1180x820 390x844; do for q in d p; do echo "$q coran $t"; echo "$q mushaf $t"; done; done; } | xargs -P "${3:-4}" -I{} bash -c '{}'
