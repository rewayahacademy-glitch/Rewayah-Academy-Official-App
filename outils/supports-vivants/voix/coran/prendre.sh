#!/usr/bin/env bash
# Prépare un dossier de travail pour caler une récitation : les lectures, le texte, les durées connues, les sons entendus, qui parle quand.
#   bash voix/coran/prendre.sh <dossier> [sourates]          (sans sourates : Al-Fatiha et la partie 'Amma)
# Ensuite : python voix/caler_coran.py <dossier> <dossier>/texte.json <dossier>/cale.json <sourates>, puis python voix/coran/controler.py <dossier>.
# Les lectures ne vont jamais dans ce dépôt, qui est public. Droits et sources : lecons/lecteur.json.
set -euo pipefail
D="$(realpath -m "$1")"; shift; ICI="$(cd "$(dirname "$0")" && pwd)"; PY=/opt/outils-video/.venv/bin/python; L=("$@"); [ $# -gt 0 ] || L=(1 $(seq 78 114)); mkdir -p "$D/em"
for s in "${L[@]}"; do n=$(printf %03d "$s"); [ -s "$D/menshawi_$n.mp3" ] && continue
  if [ "$s" = 86 ]; then u="https://cdn.mp3quran.net/audio/muhammad-minshawi/r3/086.mp3"; else u="https://d1.islamhouse.com/data/ar/ih_quran/ar_Full_Quran_Teacher_Menshawe/ar_Quran_Teacher_Menshawe_$n.mp3"; fi
  curl -fsS -m 120 -o "$D/menshawi_$n.mp3" "$u"; sleep 1; done
node "$ICI/texte.mjs" "$D/texte.json"; python3 "$ICI/durees.py" "$D/durees.json" "${L[@]}"
"$PY" "$ICI/entendre.py" "$D" "${L[@]}" 2>/dev/null; "$PY" "$ICI/couper.py" "$D" "$D/durees.json" "$D/coupes.json" "${L[@]}"
