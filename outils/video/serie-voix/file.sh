# File unique de voix : deux phrases à la fois au plus ; une phrase déjà faite (son .wav existe) est sautée.
case "${REF:-}" in ""|*jessica*|*ref_b*|*siwis*) echo "Voix abandonnées le 23/12/2026 (droits : outils/video/README.md). Donner REF=<une voix permise>."; exit 2;; esac
export HF_TOKEN=hf_proxyinjectedplaceholder000000000 LEGER=1 EXAG=0.65 CFG=0.35
gen() { /opt/outils-video/.venv/bin/python voix3.py "$2" "$3/$1.tmp.wav" "$REF" fr < /dev/null > "$3/$1.log" 2>&1 && mv "$3/$1.tmp.wav" "$3/$1.wav" && echo "$3/$1 fait" || echo "$3/$1 ECHEC"; }
for paire in "$@"; do
  f="${paire%%:*}"; d="${paire##*:}"; mkdir -p "$d"
  while IFS='|' read -r id txt; do
    [ -z "$id" ] && continue
    [ -f "$d/$id.wav" ] && continue
    gen "$id" "$txt" "$d" &
    while [ "$(jobs -r | wc -l)" -ge 2 ]; do sleep 3; done
  done < "$f"
  wait
  echo "FINI $d"
done
echo TOUT_OK
