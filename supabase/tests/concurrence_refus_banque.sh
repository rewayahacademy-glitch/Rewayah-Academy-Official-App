#!/bin/bash
# L'AVIS « REMBOURSE » ET L'AVIS « REFUSE » DU MEME REMBOURSEMENT, EN MEME TEMPS (20261226398995), avec deux vraies sessions.
# Hors CI : supabase/tests/concurrence_refus_banque.sh <base> [commande psql, defaut "psql"]
# La base a recu stub_auth et toutes les migrations ; les donnees d'essai y sont ECRITES (prendre une copie).
# Dix-huit cas : paiement ordinaire ou « a verifier » ; l'eleve garde sa classe (reste), la quitte (part), ou remboursement fait
# chez Stripe seul (seul) ; les deux ordres, avec la liste de Stripe lue avant le refus (vieille) ou apres (relue).
# La premiere session garde ses verrous 2 s, la seconde part 0,6 s apres. Chaque avis est ensuite rejoue, puis la direction
# recommence. L'argent se compte au centime : le compte de l'eleve et ses mois payes.
set -u
DB="$1"; PSQL="${2:-psql}"; Q="$PSQL -X -q -A -t -v ON_ERROR_STOP=1 -d $DB"
ICI="$(cd "$(dirname "$0")" && pwd)"
$Q -f "$ICI/_paiement_fixtures.sql" >/dev/null || exit 1
$Q >/dev/null <<'SQL' || exit 1
CREATE TABLE essai.cas(n int PRIMARY KEY, genre text, suite text, ordre text, liste text, c uuid, entry bigint, somme bigint, demande uuid,
  attend boolean, apres text, rejoue text);
CREATE FUNCTION essai.appel(p_qui uuid, p_role text, p_foyer uuid, p_sql text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN PERFORM essai.qui(p_qui, p_role, p_foyer); EXECUTE 'SET LOCAL ROLE authenticated'; EXECUTE p_sql INTO v; EXECUTE 'RESET ROLE'; RETURN v; END $$;
CREATE FUNCTION essai.direction(p_sql text) RETURNS jsonb LANGUAGE sql AS $$ SELECT essai.appel('a0000000-0000-4000-8000-000000000001','admin',NULL,p_sql) $$;
-- Ce que chacun lit : l'argent de l'eleve, ce qui peut se rendre, les demandes vues par la famille (la plus recente d'abord), les avis.
CREATE FUNCTION essai.lit(p int) RETURNS text LANGUAGE sql AS $$
  SELECT 'argent '||(private.fac_solde_profil(essai.eleve(p)) + coalesce((SELECT sum(total_mineur) FROM public.factures_mensuelles
           WHERE profile_id = essai.eleve(p) AND statut = 'financee'), 0))
    ||', a rendre '||private.remb_reste(k.entry)
    ||', famille '||coalesce((SELECT string_agg(e ->> 'etat', '+' ORDER BY o) FROM jsonb_array_elements(
         essai.appel(essai.titulaire(p),'guardian',essai.foyer(p),'SELECT public.mes_demandes_remboursement()')) WITH ORDINALITY x(e, o)), 'rien')
    ||', refus dit '||(SELECT count(*) FROM public.notifications WHERE destinataire = essai.titulaire(p) AND evenement = 'remboursement_demande'
         AND params ->> 'etat' = 'echec' AND (params ->> 'montant_mineur')::bigint = k.somme AND destination = '/tuteur/compte/paiements')
    ||', direction '||(SELECT count(*) FROM public.notifications WHERE destinataire = 'a0000000-0000-4000-8000-000000000001'
         AND evenement = 'remboursement_echec' AND params ->> 'commande_id' = k.c::text)
    ||', en cours '||(SELECT count(*) FROM public.paiement_webhooks WHERE commande_id = k.c AND issue = 'en_cours')
    FROM essai.cas k WHERE k.n = p $$;
CREATE FUNCTION essai.rembourse(p int, p_evt text, p_statut text, p_bis uuid DEFAULT NULL, p_deux boolean DEFAULT false) RETURNS text LANGUAGE plpgsql AS $$
DECLARE k essai.cas; x public.commandes_recharge; v jsonb; t text;
BEGIN
  SELECT * INTO k FROM essai.cas WHERE n = p; SELECT * INTO x FROM public.commandes_recharge WHERE id = k.c;
  v := jsonb_build_array(jsonb_build_object('id','re_'||p,'montant',k.somme,'statut',p_statut,'demande',k.demande,'cause',NULL));
  IF p_deux THEN v := v || jsonb_build_object('id','rebis_'||p,'montant',k.somme,'statut','succeeded','demande',p_bis,'cause',NULL); END IF;
  EXECUTE 'SET LOCAL ROLE service_role';
  t := public.remboursement_charge_stripe(p_evt, x.environnement, x.paiement_prestataire, 'usd', v);
  EXECUTE 'RESET ROLE'; RETURN t;
END $$;
CREATE FUNCTION essai.refuse(p int, p_evt text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE k essai.cas; x public.commandes_recharge; t text;
BEGIN
  SELECT * INTO k FROM essai.cas WHERE n = p; SELECT * INTO x FROM public.commandes_recharge WHERE id = k.c;
  EXECUTE 'SET LOCAL ROLE service_role';
  t := public.remboursement_echec_stripe(p_evt,'refund.failed',x.environnement,'re_'||p,x.paiement_prestataire,k.somme,'usd','failed','declined');
  EXECUTE 'RESET ROLE'; RETURN t;
END $$;
-- La direction rend : dans l'application pour une carte, chez Stripe puis note pour un paiement a verifier.
CREATE FUNCTION essai.rendre(p int) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE k essai.cas; v jsonb;
BEGIN
  SELECT * INTO k FROM essai.cas WHERE n = p;
  v := essai.direction(format('SELECT public.remboursement_rendre(%s,%L,''autre'',''essai'',%L,%L,gen_random_uuid())', k.entry, k.somme,
    k.suite = 'reste', CASE WHEN k.genre = 'a_verifier' THEN 'rendu chez Stripe' END));
  RETURN (v #>> '{remboursement,remboursementId}')::uuid;
END $$;
CREATE FUNCTION essai.recommence(p int) RETURNS void LANGUAGE plpgsql AS $$
DECLARE k essai.cas; v uuid;
BEGIN
  SELECT * INTO k FROM essai.cas WHERE n = p;
  UPDATE public.demandes_remboursement SET decide_le = decide_le - interval '11 minutes' WHERE entry_id = k.entry;
  UPDATE public.remboursements_paiement SET cree_le = cree_le - interval '11 minutes' WHERE commande_id = k.c;
  IF k.genre = 'ordinaire' THEN
    v := (essai.direction(format('SELECT public.remboursement_demande_decider(%L,''accepter'',NULL,NULL,NULL,NULL,gen_random_uuid())',
      (SELECT id FROM public.demandes_remboursement WHERE entry_id = k.entry))) #>> '{remboursement,remboursementId}')::uuid;
    PERFORM public.remboursement_envoi_commencer(v); PERFORM public.remboursement_resultat_stripe(v, 'rebis_'||p, NULL);
  ELSE v := essai.rendre(p); END IF;
  PERFORM essai.rembourse(p, 'evt_bis_'||p, 'failed', v, true);
END $$;
GRANT USAGE ON SCHEMA essai TO authenticated, service_role;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA essai TO authenticated, service_role;
INSERT INTO essai.cas(n, genre, suite, ordre, liste)
SELECT row_number() OVER (ORDER BY g, o, l, s), g, s, o, l FROM (VALUES ('ordinaire'),('a_verifier')) a(g), (VALUES ('reste'),('part'),('seul')) b(s),
  (VALUES ('rembourse','vieille'),('refuse','vieille'),('refuse','relue')) d(o, l);
DO $$
DECLARE k essai.cas; a record; p int;
BEGIN
  FOR k IN SELECT * FROM essai.cas ORDER BY n LOOP p := k.n;
    PERFORM essai.creer_foyer(p); PERFORM essai.creer_eleve(p,1,'doit','ordinaire');
    SELECT * INTO a FROM essai.ouvrir(p, essai.recap(p, essai.choix(p,1)), 'cs_rb_'||p);
    IF k.genre = 'ordinaire' THEN
      PERFORM essai.payer(a.c, 'cs_rb_'||p);
      UPDATE essai.cas SET c = a.c, entry = l.entry_id, somme = l.montant_mineur FROM public.commandes_recharge_allocations l WHERE l.commande_id = a.c AND n = p;
    ELSE
      UPDATE public.commandes_recharge SET environnement = 'live' WHERE id = a.c;
      PERFORM public.recharge_evenement_stripe('evt_rb_'||p,'checkout.session.completed','live',a.c,'cs_rb_'||p,'pi_rb_'||p,'paid',10000,'usd');
      PERFORM essai.direction(format('SELECT to_jsonb(public.enregistrer_paiement(%L,10000,''USD'',%L,gen_random_uuid()))', essai.eleve(p),
        (SELECT reference FROM public.commandes_recharge WHERE id = a.c)));
      UPDATE essai.cas SET c = a.c, somme = 10000, entry = (SELECT max(entry_id) FROM public.paiements_saisis WHERE profile_id = essai.eleve(p)) WHERE n = p;
    END IF;
    IF k.suite <> 'seul' THEN
      UPDATE essai.cas SET demande = essai.rendre(p) WHERE n = p RETURNING * INTO k;
      IF k.demande IS NOT NULL THEN
        PERFORM public.remboursement_envoi_commencer(k.demande); PERFORM public.remboursement_resultat_stripe(k.demande, 're_'||p, NULL);
      END IF;
    END IF;
  END LOOP;
END $$;
SQL
un() { # <cas>
  local n=$1 o l st r x a b w
  IFS='|' read -r o l <<<"$($Q -c "SELECT ordre, liste FROM essai.cas WHERE n=$n")"
  st=succeeded; [ "$l" = relue ] && st=failed
  r="essai.rembourse($n,'evt_r_$n','$st')"; x="essai.refuse($n,'evt_x_$n')"
  if [ "$o" = rembourse ]; then a=$r; b=$x; else a=$x; b=$r; fi
  $Q -c "BEGIN; SELECT $a; SELECT pg_sleep(2); COMMIT" >/dev/null & local pa=$!
  sleep 0.6; $Q -c "SET application_name='refus_$n'; SELECT $b" >/dev/null & local pb=$!
  sleep 0.7; w=$($Q -c "SELECT count(*) > 0 FROM pg_stat_activity WHERE datname=current_database() AND application_name='refus_$n' AND wait_event_type='Lock'")
  wait $pa || echo "ROUGE $n : le premier avis a echoue"; wait $pb || echo "ROUGE $n : le second avis a echoue"
  $Q -c "UPDATE essai.cas SET attend='$w', apres=essai.lit($n) WHERE n=$n"
  # Chacun rejoue, en meme temps ; puis un avis neuf avec la vieille liste, et un second avis du refus.
  $Q -c "SELECT $r" >/dev/null & local p1=$!; $Q -c "SELECT $x" >/dev/null & local p2=$!
  wait $p1 || echo "ROUGE $n : rejeu"; wait $p2 || echo "ROUGE $n : rejeu"
  $Q -c "SELECT essai.rembourse($n,'evt_rr_$n','succeeded'), essai.refuse($n,'evt_xx_$n')" >/dev/null || echo "ROUGE $n : second avis"
  $Q -c "UPDATE essai.cas SET rejoue=essai.lit($n) WHERE n=$n"
  $Q -c "SELECT essai.recommence($n) FROM essai.cas WHERE n=$n AND suite<>'seul'" >/dev/null || echo "ROUGE $n : la direction recommence"
}
KO=$(for d in 1 7 13; do for n in $(seq $d $((d+5))); do un $n & done; wait; done)
[ -z "$KO" ] || echo "$KO"
LU=$($Q <<'SQL'
WITH v AS (SELECT k.*, essai.lit(n) AS fin,
    'argent '||somme||', a rendre '||somme||', famille '||CASE WHEN suite='seul' THEN 'rien' ELSE 'echec' END
      ||', refus dit '||CASE WHEN suite='seul' AND ordre='refuse' THEN 0 ELSE 1 END||', direction 1, en cours 0' AS voulu,
    CASE WHEN suite <> 'seul' THEN 'argent '||CASE WHEN suite='reste' THEN 5500 ELSE 0 END||', a rendre 0, famille '
      ||CASE WHEN genre='ordinaire' THEN 'remboursee' ELSE 'remboursee+echec' END||', refus dit 1, direction 1, en cours 0' END AS voulu_fin
  FROM essai.cas k)
SELECT CASE WHEN attend AND apres=voulu AND rejoue=voulu AND coalesce(fin=voulu_fin, true) THEN 'vert' ELSE 'ROUGE' END||' '||n||' '||genre||' '||suite||', '||ordre||' d''abord, liste '||liste
  ||CASE WHEN attend THEN '' ELSE ' | le second n''a pas attendu' END
  ||CASE WHEN apres=voulu THEN '' ELSE ' | apres : '||apres END||CASE WHEN rejoue=voulu THEN '' ELSE ' | rejoue : '||rejoue END
  ||CASE WHEN coalesce(fin=voulu_fin, true) THEN '' ELSE ' | recommence : '||fin END FROM v ORDER BY n;
SQL
)
echo "$LU"; [ -z "$KO" ] && [ "$(grep -c '^vert' <<<"$LU")" = 18 ] && { echo "VERT : dix-huit cas, deux sessions"; exit 0; }
exit 1
