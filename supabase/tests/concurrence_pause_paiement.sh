#!/bin/bash
# UN MOIS EN PAUSE NE SE PAIE PAS (20261226400200 a 400250) : la pause, le paiement et la tache du jour en meme temps, avec de vraies
# sessions simultanees. Hors CI : supabase/tests/concurrence_pause_paiement.sh <base> [commande psql, defaut "psql"]
# La base a recu stub_auth et toutes les migrations ; les donnees d'essai y sont ECRITES (prendre une copie).
# Six cas, chacun une famille : la premiere session garde ses verrous 2 s, la seconde part 0,5 s apres.
#   1. pause puis paiement d'avance   2. paiement d'avance puis pause   3. pause puis paiement d'une facture
#   4. paiement d'une facture puis pause   5. pause puis emission   6. emission puis pause
# Chaque avis de paiement est ensuite rejoue deux fois, et la tache du jour dix fois.
set -u
DB="$1"; PSQL="${2:-psql}"; Q="$PSQL -X -q -A -t -v ON_ERROR_STOP=1 -d $DB"
ICI="$(cd "$(dirname "$0")" && pwd)"; ROUGE=0
$Q -f "$ICI/_paiement_fixtures.sql" >/dev/null || exit 1
$Q >/dev/null <<'SQL' || exit 1
CREATE FUNCTION essai.m(k int) RETURNS date LANGUAGE sql AS $$ SELECT (essai.mois() + make_interval(months => k))::date $$;
CREATE TABLE essai.conc(n int PRIMARY KEY, c uuid, cs text, p uuid);
CREATE FUNCTION essai.pause(p_n int) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM essai.qui('a0000000-0000-4000-8000-000000000001','admin');
  PERFORM public.pause_decider((SELECT p FROM essai.conc WHERE n=p_n),true,NULL);
END $$;
CREATE FUNCTION essai.paie(p_n int) RETURNS void LANGUAGE sql AS $$ SELECT essai.payer(c,cs) FROM essai.conc WHERE n=p_n $$;
CREATE FUNCTION essai.emettre(p_n int) RETURNS void LANGUAGE sql AS $$ SELECT private.fac_emettre_facture(essai.eleve(p_n),essai.m(1),NULL) $$;
DO $$
DECLARE r record; v uuid;
BEGIN
  FOR i IN 1..6 LOOP
    PERFORM essai.creer_foyer(i); PERFORM essai.creer_eleve(i,1,'a_jour','ordinaire');
    IF i IN (3,4) THEN PERFORM essai.emettre(i); END IF;
    SELECT * INTO r FROM essai.ouvrir(i,essai.recap(i,essai.choix(i)),'cs_conc'||i);
    INSERT INTO public.pauses_eleve(student_id,type,debut,fin,statut,demandee_par,repondre_avant)
    VALUES (essai.eleve(i),'mois',essai.m(1),essai.m(2)-1,'demandee',essai.titulaire(i),current_date) RETURNING id INTO v;
    INSERT INTO essai.conc VALUES (i,r.c,'cs_conc'||i,v);
  END LOOP;
END $$;
SQL
deux() { # <famille> <premier geste> <second geste>
  $Q -c "BEGIN; SELECT essai.$2($1); SELECT pg_sleep(2); COMMIT" >/dev/null & local a=$!
  sleep 0.5; $Q -c "SELECT essai.$3($1)" >/dev/null & local b=$!
  wait $a || echo "ROUGE $1 : $2 a echoue"; wait $b || echo "ROUGE $1 : $3 a echoue"
}
KO=$(deux 1 pause paie & deux 2 paie pause & deux 3 pause paie & deux 4 paie pause & deux 5 pause emettre & deux 6 emettre pause & wait)
[ -z "$KO" ] || { echo "$KO"; ROUGE=1; }
$Q >/dev/null <<'SQL' || exit 1
SELECT essai.paie(n) FROM essai.conc, generate_series(1,2) WHERE n <= 4;
SELECT private.fac_emettre_factures_du_mois(essai.m(k),NULL) FROM generate_series(1,10), generate_series(1,2) k;
SQL
LU=$($Q <<'SQL'
SELECT n || ' : pause ' || coalesce((SELECT string_agg(statut,',') FROM public.factures_mensuelles WHERE profile_id=essai.eleve(n) AND mois=essai.m(1) AND statut<>'annulee'),'aucune')
  || ' ; suivant ' || (SELECT string_agg(statut||' '||total_mineur,',') FROM public.factures_mensuelles WHERE profile_id=essai.eleve(n) AND mois=essai.m(2) AND statut<>'annulee')
  || ' ; compte ' || private.fac_solde_profil(essai.eleve(n))
  || ' ; credits ' || (SELECT count(*) FROM public.wallet_entries WHERE beneficiaire_id=essai.eleve(n) AND reference_type='credit')
  || ' ; ' || (SELECT statut FROM public.pauses_eleve WHERE id=p)
  FROM essai.conc ORDER BY n;
SQL
)
VOULU=$(for i in 1 2 3 4; do echo "$i : pause aucune ; suivant financee 5500 ; compte 0 ; credits 1 ; acceptee"; done
        for i in 5 6; do echo "$i : pause aucune ; suivant a_financer 5500 ; compte 0 ; credits 0 ; acceptee"; done)
echo "$LU"; [ "$LU" = "$VOULU" ] || { echo "ROUGE : attendu"; echo "$VOULU"; ROUGE=1; }
[ $ROUGE = 0 ] && echo "VERT : pause, paiement et tache du jour en meme temps, six cas"; exit $ROUGE
