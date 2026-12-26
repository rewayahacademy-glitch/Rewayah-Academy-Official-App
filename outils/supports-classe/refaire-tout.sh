#!/usr/bin/env bash
# refaire-tout.sh <copie de l'application> <dossier de la page d'essai> <port libre> [etape] : tous les livres de classe, dans l'ordre de LISEZ-MOI.md (refaire.sh ne fait que « Apprendre a lire »).
C=$1; PAGE=$2; PORT=$3; DEPUIS=${4:-1}; JUSQUA=${5:-99}
P=/opt/outils-video/.venv/bin/python; N=/opt/node22/lib/node_modules
SC=$C/outils/supports-classe; SV=$C/outils/supports-vivants; AD=http://127.0.0.1:$PORT; SUP=$C/docs/current/SUPPORTS-BIBLIOTHEQUE; OUT=$PAGE.journal; K=0; T0=$(date +%s)
etape() { K=$((K + 1)); [ "$K" -lt "$DEPUIS" ] && return; [ "$K" -gt "$JUSQUA" ] && return; local t; t=$(date +%s); bash -c "$2" > "$OUT" 2>&1; local r=$?; printf '%s  %2d. %s : %d s   %s\n' "$([ $r = 0 ] && echo OUI || echo NON)" "$K" "$1" "$(($(date +%s) - t))" "$(grep -v '^ *$' "$OUT" | tail -1 | cut -c1-230)"; [ $r = 0 ] || { tail -40 "$OUT" | cut -c1-500; exit 1; }; }
etape "le contenu" "cd $SC && python3 progression.py && python3 noms_regles.py source && python3 echos.py && python3 versets.py controler"
etape "les sourates, copiees du Mushaf ; les couts" "cd $SC && python3 sourates.py ecrire && python3 couts.py ../.. couts.json && python3 sourates.py marques livres/marques.json"
etape "la mise en page des trois ages" "cd $SV && node page/composer.mjs"
etape "la place des points" "cd $SC && $P points.py ../../assets/fonts/UthmanicHafs-v-3.0.ttf points.json lettres.json voyelles.json lecture.json sourates.json"
etape "les controles du contenu" "cd $SC && python3 grands_mots.py ../.. livres && python3 lettres.py controler lettres.json points.json && python3 voyelles.py controler voyelles.json points.json && python3 lecture.py controler lecture.json points.json && python3 sourates.py controler points.json && python3 versets.py controler"
etape "les traits" "cd $SV && node essais/traits.mjs"
etape "la page d'essai" "cd $SV && node page/construire.mjs $PAGE"
if [ "$JUSQUA" -ge 8 ]; then curl -s -m 3 -o /dev/null "$AD/" && { echo "le port $PORT sert deja autre chose"; exit 1; }
python3 -I -c "
import functools, http.server, sys
class H(http.server.SimpleHTTPRequestHandler):
    def guess_type(self, p):
        t = super().guess_type(p); return t + '; charset=utf-8' if t.startswith('text/') or 'javascript' in t or 'json' in t else t
    def log_message(self, *a): pass
http.server.ThreadingHTTPServer(('127.0.0.1', int(sys.argv[2])), functools.partial(H, directory=sys.argv[1])).serve_forever()" "$PAGE" "$PORT" > /dev/null 2>&1 &
SERVEUR=$!; trap 'kill $SERVEUR 2>/dev/null' EXIT; sleep 1; fi
etape "chaque page, relue telle qu'elle est dessinee" "cd $SV && TOUT=1 NODE_PATH=$N node essais/classe.js $AD/index.html"
etape "les pages ajoutees aux livres illustres" "cd $SV && NODE_PATH=$N node essais/structure.js $AD/index.html"
etape "les pages de l'application" "cd $SC && NODE_PATH=$N node livres-application.js $AD/ $C/web/livres --catalogue $C/lib/core/livres_classe/catalogue_classe.g.dart"
etape "ou se lit chaque page d'avant" "cd $SC && node pages-davant.js $C/lib/core/livres_classe/catalogue_classe.g.dart"
etape "la feuille de l'enseignant" "cd $SC && python3 -I a-dire.py $SUP/A-DIRE-PAR-L-ENSEIGNANT.md $C"
etape "la liste a relire" "cd $SC && python3 -I a_relire.py $C $SUP/A-RELIRE-APPRENDRE-A-LIRE-2026-12-24.md"
etape "la mise en forme" "cd $C && dart format lib/core/livres_classe/catalogue_classe.g.dart lib/core/livres_classe/feuille_enseignant_donnees.g.dart"
etape "les reperes du cahier" "cd $SC && NODE_PATH=$N node reperes.js $AD/ $C && cd $C && dart format lib/core/passage/reperes_livres.g.dart"
echo "en tout : $(($(date +%s) - T0)) s"; cd "$C" && git status --short | head -60
