#!/bin/bash
# PERF-S : preuve "memes reponses, moins de travail" sur une base LOCALE jetable.
#
#   perf_s_avant_apres.sh <base_modele>
#
# <base_modele> : une base locale a l'etat de main SANS les migrations 20261210199500, 20261210199600 et
# 20261210199700 (stub_auth.sql puis toutes les migrations precedentes). Le script cree deux copies jetables
# (ps_avant, ps_apres), y charge les donnees fictives au volume d'ouverture (supabase/tests/fixtures/perf_s_volume.sql),
# installe les trois migrations dans ps_apres seulement, puis :
#   1. rejoue la batterie (perf_s_batterie.sql) dans les deux et compare les empreintes des reponses : identiques ;
#   2. chronometre les appels mesures (8 appels chacun, meme connexion, le premier ecarte ; minimum et mediane).
# Il ne touche jamais une base distante : PGHOST doit etre une socket ou localhost. Il supprime ses copies a la fin.
set -euo pipefail
ICI="$(cd "$(dirname "$0")" && pwd)"
RACINE="$(cd "$ICI/../.." && pwd)"
MODELE="${1:?base modele locale attendue}"
case "${PGHOST:-/var/run/postgresql}" in
  /*|localhost|127.0.0.1) ;;
  *) echo "PGHOST n'est pas local : refuse" >&2; exit 2 ;;
esac
psql -qc "drop database if exists ps_avant"
psql -qc "drop database if exists ps_apres"
psql -qc "create database ps_avant template $MODELE"
psql -q -d ps_avant -f "$RACINE/tests/fixtures/perf_s_volume.sql" >/dev/null
psql -qc "create database ps_apres template ps_avant"
for m in 20261210199500_perf_s_messagerie 20261210199600_perf_s_listes 20261210199700_perf_s_moteurs; do
  psql -q -v ON_ERROR_STOP=1 -1 -d ps_apres -f "$RACINE/migrations/$m.sql" >/dev/null
done
psql -qc "analyze" -d ps_apres
TMP="$(mktemp -d)"
psql -d ps_avant -f "$ICI/perf_s_batterie.sql" > "$TMP/avant.txt" 2>&1
psql -d ps_apres -f "$ICI/perf_s_batterie.sql" > "$TMP/apres.txt" 2>&1
if diff "$TMP/avant.txt" "$TMP/apres.txt"; then
  echo "REPONSES IDENTIQUES : $(wc -l < "$TMP/avant.txt") empreintes comparees, $(grep -c ERREUR "$TMP/apres.txt" || true) erreur(s)"
else
  echo "REPONSES DIFFERENTES" >&2; exit 1
fi
chrono() { # base id role appel
  local qui="SET ROLE authenticated; SELECT set_config('request.jwt.claims', '{\"sub\":\"$2\",\"role\":\"authenticated\",\"aal\":\"aal2\",\"app_metadata\":{\"role\":\"$3\"}}', false); SELECT set_config('request.jwt.claim.sub', '$2', false); SELECT set_config('test.uid', '$2', false);"
  { echo "$qui"; echo "select length(($4)::text);"; echo '\timing on'; for _ in 1 2 3 4 5 6 7 8; do echo "select length(($4)::text);"; done; } \
    | psql -d "$1" -Atq 2>&1 | grep '^Time' | sed 's/Time: //; s/ ms.*//' | sort -n \
    | awk '{a[NR]=$1} END{printf "min %.0f med %.0f", a[1], a[int((NR+1)/2)]}'
}
D1=af000000-0000-4000-8000-0000000000d1
while IFS='|' read -r nom id role appel; do
  printf '%-44s avant %-18s apres %s\n' "$nom" "$(chrono ps_avant "$id" "$role" "$appel")" "$(chrono ps_apres "$id" "$role" "$appel")"
done <<EOF
com_lister_fils (direction)|$D1|admin|public.com_lister_fils()
com_lister_fils (enseignant)|a1000000-0000-4000-8000-000000000005|teacher|public.com_lister_fils()
com_lister_fils (candidat)|a1000000-0000-4000-8000-000000001502|teacher|public.com_lister_fils()
com_non_lus_par_objet (direction)|$D1|admin|public.com_non_lus_par_objet()
com_non_lus_par_objet (tuteur)|a4000000-0000-4000-8000-000000000007|guardian|public.com_non_lus_par_objet()
com_conversations_pour_objet (candidature)|$D1|admin|public.com_conversations_pour_objet('candidature', 'a2000000-0000-4000-8000-000000001502')
comptes_admin_par_role|$D1|admin|(SELECT jsonb_agg(x) FROM public.comptes_admin_par_role() x)
dossiers_en_attente|$D1|admin|(SELECT jsonb_agg(x) FROM public.dossiers_en_attente() x)
indicateurs_admin|$D1|admin|(SELECT jsonb_agg(x) FROM public.indicateurs_admin() x)
lister_enseignants|$D1|admin|public.lister_enseignants('{}', 'activite', 1)
lister_eleves (photo manquante)|$D1|admin|public.lister_eleves('tous', NULL, '{"signal":"photo_manquante"}')
enseignants_conseilles|$D1|admin|public.enseignants_conseilles(p_classe_id => 'a7000000-0000-4000-8000-000000000007')
EOF
echo "com_lister_fils_resume(50) (direction, apres seulement) : $(chrono ps_apres $D1 admin 'public.com_lister_fils_resume(50)')"
psql -qc "drop database ps_avant"
psql -qc "drop database ps_apres"
rm -rf "$TMP"
