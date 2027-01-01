#!/usr/bin/env bash
# refaire.sh <copie de l'application> <dossier de la page d'essai> <port libre> [étape] : refait « Apprendre à lire » en entier après une correction, dans l'ordre de LISEZ-MOI.md.
#
# Chaque étape dit son temps ; la première qui refuse arrête tout et montre pourquoi. [étape] : reprendre à ce numéro. Dix minutes en tout, dont huit d'essais (répétition du 25/12/2026).
# Sans rien changer, tout revient au même octet : c'est la preuve que rien d'autre n'a bougé.
#
#   EDITION1=1            une ligne enlevée ou ajoutée AVANT la mise en ligne : la première édition des repères se refait. Après, jamais : une édition nouvelle (reperes.js --nouvelle-edition).
#   PYTHON_IMAGES         un Python avec Pillow, numpy et scipy (/opt/outils-video/.venv/bin/python)
#   MODULES               les modules de outils/supports-vivants (npm ci) ; NAVIGATEUR : ceux de Playwright (/opt/node22/lib/node_modules)
#
# Quoi changer, et où : docs/current/BIBLIOTHEQUE-VIVANTE/CORRIGER-UN-MOT-DU-LIVRE.md
C=$1; PAGE=$2; PORT=$3; DEPUIS=${4:-1}
case "$C" in /*) ;; *) echo "donner la copie de l'application en entier"; exit 1;; esac
[ -n "$PAGE" ] && [ -n "$PORT" ] || { sed -n 2,11p "$0"; exit 1; }
P=${PYTHON_IMAGES:-/opt/outils-video/.venv/bin/python}; M=${MODULES:-$C/outils/supports-vivants/node_modules}; N=${NAVIGATEUR:-/opt/node22/lib/node_modules}
SC=$C/outils/supports-classe; SV=$C/outils/supports-vivants; AD=http://127.0.0.1:$PORT; SUP=$C/docs/current/SUPPORTS-BIBLIOTHEQUE; OUT=$PAGE.journal; K=0; T0=$(date +%s)
etape() {
  K=$((K + 1)); [ "$K" -lt "$DEPUIS" ] && return
  local t; t=$(date +%s); bash -c "$2" > "$OUT" 2>&1; local r=$?
  printf '%s  %2d. %s : %d s   %s\n' "$([ $r = 0 ] && echo OUI || echo NON)" "$K" "$1" "$(($(date +%s) - t))" "$(grep -v '^ *$' "$OUT" | tail -1 | cut -c1-190)"
  [ $r = 0 ] || { tail -40 "$OUT" | cut -c1-400; exit 1; }
}
etape "le contenu" "cd $SC && python3 progression.py && python3 noms_regles.py source && python3 echos.py && python3 versets.py controler"
etape "les sourates, copiées du Mushaf" "cd $SC && python3 sourates.py ecrire && python3 couts.py ../.. couts.json && python3 sourates.py marques livres/marques.json"
etape "la mise en page des trois âges" "cd $SV && NODE_PATH=$M node page/composer.mjs"
etape "la place des points" "cd $SC && $P points.py ../../assets/fonts/UthmanicHafs-v-3.0.ttf points.json lettres.json voyelles.json lecture.json sourates.json"
etape "les contrôles du contenu" "cd $SC && python3 grands_mots.py ../.. livres && python3 lettres.py controler lettres.json points.json && python3 voyelles.py controler voyelles.json points.json && python3 lecture.py controler lecture.json points.json && python3 sourates.py controler points.json && python3 versets.py controler"
etape "les traits" "cd $SV && NODE_PATH=$M node essais/traits.mjs"
etape "la page d'essai" "cd $SV && NODE_PATH=$M node page/construire.mjs $PAGE"
# La page se sert en UTF-8 : sans cela, le navigateur lit mal l'arabe de son programme, et la relecture attend pour rien. Le serveur s'arrête avec ce programme.
curl -s -m 3 -o /dev/null "$AD/" && { echo "le port $PORT sert déjà autre chose : en donner un libre"; exit 1; }
python3 -I -c "
import functools, http.server, sys
class H(http.server.SimpleHTTPRequestHandler):
    def guess_type(self, p):
        t = super().guess_type(p); return t + '; charset=utf-8' if t.startswith('text/') or 'javascript' in t or 'json' in t else t
    def log_message(self, *a): pass
http.server.ThreadingHTTPServer(('127.0.0.1', int(sys.argv[2])), functools.partial(H, directory=sys.argv[1])).serve_forever()" "$PAGE" "$PORT" > /dev/null 2>&1 &
SERVEUR=$!; trap 'kill $SERVEUR 2>/dev/null' EXIT; sleep 1
etape "chaque page, relue telle qu'elle est dessinée" "cd $SV && TOUT=1 NODE_PATH=$N node essais/classe.js $AD/index.html"
etape "les pages de l'application" "cd $SC && NODE_PATH=$N node livres-application.js $AD/ $C/web/livres --livre lettres,voyelles,lecture,sourates --catalogue $C/lib/core/livres_classe/catalogue_classe.g.dart"
etape "la feuille de l'enseignant" "cd $SC && python3 -I a-dire.py $SUP/A-DIRE-PAR-L-ENSEIGNANT.md $C"
etape "la liste à relire" "cd $SC && python3 -I a_relire.py $C $SUP/A-RELIRE-APPRENDRE-A-LIRE-2026-12-24.md"
etape "la mise en forme" "cd $C && dart format lib/core/livres_classe/catalogue_classe.g.dart lib/core/livres_classe/feuille_enseignant_donnees.g.dart"
if [ -f "$SC/reperes.js" ]; then
  [ -n "$EDITION1" ] && python3 -I -c "
import json; p='$SC/reperes.json'; d=json.load(open(p, encoding='utf8')); assert len(d['apprendre']) == 1, 'une deuxième édition existe déjà'
json.dump({**d, 'apprendre': []}, open(p, 'w', encoding='utf8'), ensure_ascii=False)"
  etape "les repères du cahier" "cd $SC && NODE_PATH=$N node reperes.js $AD/ $C && cd $C && dart format lib/core/passage/reperes_livres.g.dart"
fi
etape "les essais du livre" "cd $C && flutter test --no-pub -r compact test/core/livres_classe test/features/livres_classe \$(ls -d test/core/passage test/features/passage 2>/dev/null)"
echo "en tout : $(($(date +%s) - T0)) s"; cd "$C" && git status --short | head -60
