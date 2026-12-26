#!/bin/bash
# LES DEUX AVIS D'UN MEME REMBOURSEMENT EN MEME TEMPS (20261226398997), avec deux vraies sessions, sur un paiement ordinaire.
# Hors CI : supabase/tests/concurrence_refus_soldee.sh <base> [commande psql, defaut "psql"]
# La base a recu stub_auth et toutes les migrations ; les donnees d'essai y sont ECRITES (prendre une copie).
# Seize cas : envoye par l'application, ou refuse a l'envoi puis fait depuis Stripe ; l'eleve reste ou part ; un ou deux enfants ;
# les deux ordres. La premiere session garde ses verrous 2 s, la seconde part 0,6 s apres. Les avis sont rejoues, puis la direction renvoie.
set -u
DB="$1"; PSQL="${2:-psql}"; Q="$PSQL -X -q -A -t -v ON_ERROR_STOP=1 -d $DB"
ICI="$(cd "$(dirname "$0")" && pwd)"
# Les outils (essai.*) sont ceux du scenario, jusqu'a son premier groupe.
{ echo "\\i $ICI/_paiement_fixtures.sql"; sed -n '/^CREATE FUNCTION essai.appel/,/^-- 1\. /p' "$ICI/scenarios_s2j_refus_apres_solde.sql"; } | $Q >/dev/null || exit 1
$Q >/dev/null <<'SQL' || exit 1
CREATE TABLE essai.cas AS SELECT (row_number() OVER ())::int AS n, voie, reste, enfants, ordre, NULL::uuid AS d, NULL::uuid AS bis, NULL::bigint AS somme, NULL::text AS attend,
  NULL::text AS apres, NULL::text AS rejoue, NULL::text AS fin FROM (VALUES ('application'),('Stripe')) a(voie), (VALUES (true),(false)) b(reste), (VALUES (1),(2)) c(enfants), (VALUES ('rembourse'),('refuse')) e(ordre);
CREATE FUNCTION essai.lit(p int) RETURNS text LANGUAGE sql AS $$ SELECT string_agg(split_part(essai.etat(p,i),' | dir ',1), ' // ' ORDER BY i) FROM generate_series(1,(SELECT enfants FROM essai.cas WHERE n=p)) i $$;
DO $$ DECLARE k essai.cas; BEGIN FOR k IN SELECT * FROM essai.cas ORDER BY n LOOP
  PERFORM essai.paye(k.n,'doit',k.enfants);
  -- Avec deux enfants, tout le paiement est rendu : une demande chacun, un seul remboursement chez Stripe, sauf envoi par l'application.
  k.d := essai.rend(k.n, CASE WHEN k.enfants=2 THEN 5500 ELSE 3000 END, 'autre', k.reste, 1);
  k.somme := (SELECT montant_mineur FROM public.remboursements_demandes WHERE id=k.d);
  PERFORM essai.envoi(k.d, CASE WHEN k.voie='application' THEN 'a'||k.n END);
  IF k.enfants=2 AND k.voie='Stripe' THEN k.bis := essai.rend(k.n, 5060, 'autre', k.reste, 2); PERFORM essai.envoi(k.bis, NULL); k.somme := k.somme + 5060; END IF;
  PERFORM essai.stripe(k.n,'a'||k.n,k.somme,CASE WHEN k.voie='application' THEN k.d END);
  UPDATE essai.cas SET d=k.d, bis=k.bis, somme=k.somme WHERE n=k.n; END LOOP; END $$;
CREATE FUNCTION essai.recommence(p int) RETURNS void LANGUAGE plpgsql AS $$ DECLARE v uuid; x uuid; BEGIN
  PERFORM essai.attendre(p);
  FOR x IN SELECT unnest(ARRAY[d,bis]) FROM essai.cas WHERE n=p LOOP CONTINUE WHEN x IS NULL;
    v := essai.renvoi(x); PERFORM essai.envoi(v,'b'||v); PERFORM essai.stripe(p,'b'||v,(SELECT montant_mineur FROM public.remboursements_demandes WHERE id=v),v); END LOOP;
  PERFORM essai.avis(p); END $$;
GRANT ALL ON ALL TABLES IN SCHEMA essai TO authenticated, service_role; GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA essai TO authenticated, service_role;
SQL
un() { # <cas>
  local n=$1 o r x a b w pa pb
  o=$($Q -c "SELECT ordre FROM essai.cas WHERE n=$n")
  r="essai.avis($n,'evt_r_$n')"; x="essai.refus($n,'a$n','evt_x_$n')"
  if [ "$o" = rembourse ]; then a=$r; b=$x; else a=$x; b=$r; fi
  $Q -c "BEGIN; SELECT $a; SELECT pg_sleep(2); COMMIT" >/dev/null & pa=$!
  sleep 0.6; $Q -c "SET application_name='soldee_$n'; SELECT $b" >/dev/null & pb=$!
  sleep 0.7; w=$($Q -c "SELECT count(*) > 0 FROM pg_stat_activity WHERE datname=current_database() AND application_name='soldee_$n' AND wait_event_type='Lock'")
  wait $pa || echo "ROUGE $n : le premier avis a echoue"; wait $pb || echo "ROUGE $n : le second avis a echoue"
  $Q -c "UPDATE essai.cas SET attend='$w', apres=essai.lit($n) WHERE n=$n"
  $Q -c "SELECT $r" >/dev/null & pa=$!; $Q -c "SELECT $x" >/dev/null & pb=$!
  wait $pa || echo "ROUGE $n : rejeu"; wait $pb || echo "ROUGE $n : rejeu"
  $Q -c "SELECT essai.avis($n), essai.refus($n,'a$n')" >/dev/null || echo "ROUGE $n : second avis"
  $Q -c "UPDATE essai.cas SET rejoue=essai.lit($n) WHERE n=$n"
  $Q -c "SELECT essai.recommence($n)" >/dev/null || echo "ROUGE $n : la direction recommence"
  $Q -c "UPDATE essai.cas SET fin=essai.lit($n) WHERE n=$n"
}
KO=$(for d in 1 9; do for n in $(seq $d $((d+7))); do un $n & done; wait; done)
[ -z "$KO" ] || echo "$KO"
LU=$($Q <<'SQL'
-- Un seul etat pour les deux ordres ; la demande est en echec, rien d'offert ; le mois du depart est annule et l'argent au compte ; puis le renvoi solde.
WITH v AS (SELECT k.*, count(*) OVER w AS deux, min(apres) OVER w = max(apres) OVER w AND min(fin) OVER w = max(fin) OVER w AS pareil FROM essai.cas k WINDOW w AS (PARTITION BY voie, reste, enfants)),
u AS (SELECT v.*, CASE WHEN reste THEN 'compte 0 | mois % financee 5500 | avance - | offert 0 | garde 0 | echec |%'
        ELSE 'compte '||CASE WHEN enfants=2 THEN 5500 ELSE 3000 END||' | mois % annulee 5500 | % offert 0 | % echec sorti clos |%' END AS voulu,
      CASE WHEN reste THEN 'compte 0 | mois % financee 5500 | avance - | offert '||CASE WHEN enfants=2 THEN 5500 ELSE 3000 END||' |%remboursee |%' ELSE 'compte 0 | mois % annulee 5500 | %remboursee sorti clos |%' END AS voulu_fin FROM v)
SELECT CASE WHEN attend='t' AND apres LIKE voulu AND rejoue=apres AND fin LIKE voulu_fin AND pareil THEN 'vert' ELSE 'ROUGE' END||' '||n||' '||voie||', '||CASE WHEN reste THEN 'reste' ELSE 'part' END||', '||enfants||' enfant(s), '||ordre||' d''abord'
  ||CASE WHEN attend='t' THEN '' ELSE ' | le second n''a pas attendu' END||CASE WHEN apres LIKE voulu THEN '' ELSE ' | apres : '||apres END||CASE WHEN rejoue=apres THEN '' ELSE ' | rejoue : '||rejoue END
  ||CASE WHEN fin LIKE voulu_fin THEN '' ELSE ' | recommence : '||fin END||CASE WHEN pareil THEN '' ELSE ' | l''autre ordre differe' END FROM u ORDER BY n;
SQL
)
echo "$LU"; [ -z "$KO" ] && [ "$(grep -c '^vert' <<<"$LU")" = 16 ] && { echo "VERT : seize cas, deux sessions"; exit 0; }
exit 1
