#!/usr/bin/env bash
# chercher.sh : nomme chaque fonction de l'application que le defaut dart-lang/sdk 64706 touche (note : docs/current/COMPILATEUR-WEB-2026-12-23.md).
#
#   tool/compilateur_web/chercher.sh                             construit l'application comme flutter-deploy.yml, puis cherche partout (vingt minutes)
#   NOMS='_decider|_faire' tool/compilateur_web/chercher.sh      la meme construction, mais ne cherche que dans ces fonctions (cinq minutes)
#   tool/compilateur_web/chercher.sh <programme.dart>            cherche dans un petit programme sans Flutter (quelques secondes)
#
# Rend 1 quand une fonction de lib/ est touchee, 0 sinon. Tout s'ecrit dans build/compilateur_web/<date>/ ; le travail interne de l'outil passe par un
# tube, il ne prend pas de place. Il faut 5 Go de memoire libres : rien d'autre de lourd en meme temps.
set -euo pipefail
cd "$(dirname "$0")/../.."
ICI=tool/compilateur_web; D=$PWD/build/compilateur_web/$(date -u +%Y%m%d-%H%M%S); mkdir -p "$D"
if [ $# -gt 0 ]; then
  C=(dart compile js -O4 "$1"); LIB=$(dirname "$1")
else
  # Les adresses inventees suffisent : vides, l'application se reduirait a son ecran de reglage manquant.
  flutter build web -v --release --no-web-resources-cdn --no-wasm-dry-run --output="$D/web" --dart-define=SUPABASE_URL=https://exemple.invalid \
    --dart-define=SUPABASE_ANON_KEY=cle-inventee --dart-define=ENVIRONNEMENT=production --dart-define=GALERIE=false --dart-define=PLAYGROUND=false \
    --dart-define=AUTH_PAR_MOT_DE_PASSE=false > "$D/construction.txt" 2>&1 || { tail -30 "$D/construction.txt"; exit 2; }
  # La commande exacte que Flutter vient de lancer pour le JavaScript (la seconde : la premiere ne fait que lire le code).
  mapfile -t C < <(grep 'executing:' "$D/construction.txt" | grep ' compile js ' | grep -v -- '--cfe-only' | tail -1 | sed -E 's/^.*executing: (\[[^]]*\] )?//' | sed -E 's/ -o [^ ]+//' | tr ' ' '\n')
  LIB=lib
fi
[ "${#C[@]}" -gt 3 ] || { echo "commande de construction introuvable dans $D/construction.txt"; exit 2; }
mkfifo "$D/app.js.cfg"; exec 9<>"$D/app.js.cfg"   # ouvert des deux cotes : dart2js le cree d'abord en lecture
python3 -I $ICI/lire.py "$D/app.js.cfg" "$LIB" > "$D/touchees.txt" & L=$!
R=0; "${C[@]}" "--dump-ssa=${NOMS:-.}" -o "$D/app.js" > "$D/recherche.txt" 2>&1 || R=$?
echo FIN_LECTURE_SSA >&9; wait $L; exec 9>&-
[ $R -eq 0 ] || { tail -20 "$D/recherche.txt"; exit 2; }
grep -v '^   |' "$D/touchees.txt" | grep .; echo "Le code construit de chacune : $D/touchees.txt"
[ "$(grep '^TOUCHEE' "$D/touchees.txt" | grep -vc '(hors de lib)$' || true)" = 0 ]
