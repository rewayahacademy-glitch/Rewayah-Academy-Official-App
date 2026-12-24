-- PAIEMENT S1b (24/12/2026) : « la somme annoncee est la somme due et la somme debitee ».
--
--   1. Une seule formule du prix accorde : private.fac_prix_accorde (20261226370800), lue par la facture et par l'offre.
--   2. L'argent deja verse se deduit du mois propose ; le mois est note a son prix entier.
--   3. Un reste plus petit que ce qu'une carte accepte (0,50 $) ne se propose pas seul : il s'ajoute au mois suivant.
--   4. Un retour apres un depart compte comme une premiere entree (GESTION-ELEVES, A7) ; un transfert n'en est pas un (A3).
--   5. La page Finances lit la meme somme que la page Paiement, et le rang attendu du mois suivant.
--
-- Fonctions retouchees par ancre exacte ; une ancre absente ou en double arrete tout.
-- Aucune donnee de personne ecrite, aucune facture recalculee. Rejouable : oui.
-- A installer apres 20261226370800 et 20261226390000. Must-pass : supabase/tests/scenarios_s1b_bonne_somme.sql.

-- Une ressource occupee plus de 5 secondes : tout s'arrete, rien n'est installe, on relance.
SET LOCAL lock_timeout = '5s';
DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.rch_solde_libre(uuid)') IS NULL THEN
    RAISE EXCEPTION 'S1b : installer d''abord 20261226390000 (un mois paye ne se repaie pas)';
  END IF;
  IF pg_catalog.to_regprocedure('private.fac_prix_accorde(uuid,date,text,bigint)') IS NULL THEN
    RAISE EXCEPTION 'S1b : installer d''abord 20261226370800 (le prix accorde)';
  END IF;
END
$preflight$;

-- Outil de la migration (le temps de la session), le meme que 20261203000000.
CREATE OR REPLACE FUNCTION pg_temp.remplacer(p_fonction regprocedure, p_ancre text, p_neuf text)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef(p_fonction);
  v_n integer;
  v_com text;
BEGIN
  IF pg_catalog.strpos(v_def, p_neuf) > 0
     AND (pg_catalog.strpos(p_neuf, p_ancre) > 0 OR pg_catalog.strpos(v_def, p_ancre) = 0) THEN
    RETURN;  -- deja remplace : rejeu sans effet
  END IF;
  v_n := (pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, p_ancre, '')))
         / pg_catalog.length(p_ancre);
  IF v_n <> 1 THEN
    RAISE EXCEPTION 'PAIEMENT S1 : ancre trouvee % fois dans % : %', v_n, p_fonction, pg_catalog.left(p_ancre, 120);
  END IF;
  EXECUTE pg_catalog.replace(v_def, p_ancre, p_neuf);
  v_com := pg_catalog.obj_description(p_fonction, 'pg_proc');
  IF v_com LIKE '%md5_functiondef=%' THEN
    v_com := pg_catalog.regexp_replace(v_com, 'md5_functiondef=[0-9A-Za-z_]+',
      'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(p_fonction)));
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', p_fonction, v_com);
  END IF;
END;
$$;

-- 1. Une seule formule du prix accorde
SELECT pg_temp.remplacer('private.fac_mensualite(uuid,date,public.politiques_commerciales,integer,boolean)',
$a$    IF v_bourse.montant_mineur IS NOT NULL THEN
      -- Lot A, 02/11/2026 : prix special en montant mensuel hors taxes.
      v_base := CASE WHEN v_bourse.devise = p.devise
                     THEN least(v_bourse.montant_mineur, v_tarif) ELSE v_tarif END;
    ELSE
      v_remise := -((v_tarif * v_bourse.pour_mille + 500) / 1000);
      v_base := greatest(v_tarif + v_remise, 0);
    END IF;$a$,
$b$    -- S1b : la formule du prix accorde n'est ecrite qu'une fois.
    v_base := private.fac_prix_accorde(p_profil, p_mois, p.devise, v_tarif);$b$);
SELECT pg_temp.remplacer('private.rch_prix_avance(uuid,date,integer)',
$a$    v_unite := CASE WHEN b.montant_mineur IS NOT NULL
                    THEN CASE WHEN b.devise = p.devise THEN least(b.montant_mineur, v_tarif) ELSE v_tarif END
                    ELSE greatest(v_tarif - ((v_tarif * b.pour_mille + 500) / 1000), 0) END;$a$,
$b$    -- S1b : la meme formule que la facture.
    v_unite := private.fac_prix_accorde(p_profil, p_debut, p.devise, v_tarif);$b$);

-- 2 et 3. Le mois propose : solde deduit, jamais une somme qu'une carte refuse
-- La plus petite somme qu'une carte accepte (Stripe : 0,50 $ US). Une limite du prestataire, pas un reglage.
CREATE OR REPLACE FUNCTION private.rch_minimum_carte() RETURNS bigint
LANGUAGE sql IMMUTABLE SET search_path = '' AS $f$ SELECT 50::bigint $f$;
REVOKE ALL ON FUNCTION private.rch_minimum_carte() FROM public, anon, authenticated, service_role;

-- Le detail d'une offre dit la part deja au solde : la somme des lignes reste la somme a payer.
CREATE OR REPLACE FUNCTION private.rch_detail_solde(p_detail jsonb, p_deduit bigint) RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT CASE WHEN p_deduit <= 0 THEN p_detail
              ELSE pg_catalog.jsonb_set(p_detail, '{lignes}', coalesce(p_detail -> 'lignes', '[]'::jsonb)
                || pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object(
                     'code', 'solde', 'montant', private.bf1_montant(-p_deduit, p_detail ->> 'devise')))) END
$f$;
REVOKE ALL ON FUNCTION private.rch_detail_solde(jsonb, bigint) FROM public, anon, authenticated, service_role;

SELECT pg_temp.remplacer('private.rch_options(uuid)',
$a$  v_a jsonb;
  n integer;$a$,
$b$  v_a jsonb;
  v_libre bigint := private.rch_solde_libre(p_profil);  -- S1b : l'argent deja verse, a deduire d'un mois
  n integer;$b$);
SELECT pg_temp.remplacer('private.rch_options(uuid)',
$a$  v_avance_max := greatest(v_mois_max - CASE WHEN v_d > 0$a$,
$b$  v_avance_max := greatest(v_mois_max - CASE WHEN v_d >= private.rch_minimum_carte()$b$);
SELECT pg_temp.remplacer('private.rch_options(uuid)',
$a$  IF v_d > 0 THEN
    RETURN QUERY SELECT 0,$a$,
$b$  -- S1b : un reste qu'une carte refuse ne se propose pas seul, il s'ajoute au mois suivant.
  IF v_d >= private.rch_minimum_carte() THEN
    RETURN QUERY SELECT 0,$b$);
SELECT pg_temp.remplacer('private.rch_options(uuid)',
$a$      RETURN QUERY SELECT n, v_a ->> 'formule', v_d + (v_a ->> 'totalMineur')::bigint, v_d,
                          (v_a ->> 'totalMineur')::bigint, v_debut, private.rch_sans_remise_avance(v_a, v_mois_max);$a$,
$b$      -- S1b : le solde libre se deduit de l'offre d'un mois.
      CONTINUE WHEN n = 1 AND v_d + (v_a ->> 'totalMineur')::bigint - v_libre < private.rch_minimum_carte();
      RETURN QUERY SELECT n, v_a ->> 'formule',
                          v_d + (v_a ->> 'totalMineur')::bigint - CASE WHEN n = 1 THEN v_libre ELSE 0 END, v_d,
                          (v_a ->> 'totalMineur')::bigint - CASE WHEN n = 1 THEN v_libre ELSE 0 END, v_debut,
                          private.rch_detail_solde(private.rch_sans_remise_avance(v_a, v_mois_max),
                                                   CASE WHEN n = 1 THEN v_libre ELSE 0 END);$b$);
SELECT pg_temp.remplacer('private.rch_options(uuid)',
$a$    IF v_a IS NOT NULL AND private.rch_solde_libre(p_profil) < (v_a ->> 'totalMineur')::bigint THEN
      RETURN QUERY SELECT 1, 'mois'::text, v_d + (v_a ->> 'totalMineur')::bigint, v_d, (v_a ->> 'totalMineur')::bigint,
                          NULL::date, private.rch_sans_remise_avance(v_a - 'debut' - 'fin', v_mois_max);$a$,
$b$    IF v_a IS NOT NULL AND v_libre < (v_a ->> 'totalMineur')::bigint
       AND v_d + (v_a ->> 'totalMineur')::bigint - v_libre >= private.rch_minimum_carte() THEN
      RETURN QUERY SELECT 1, 'mois'::text, v_d + (v_a ->> 'totalMineur')::bigint - v_libre, v_d,
                          (v_a ->> 'totalMineur')::bigint - v_libre, NULL::date,
                          private.rch_detail_solde(private.rch_sans_remise_avance(v_a - 'debut' - 'fin', v_mois_max), v_libre);$b$);
-- Un petit reste ne prend pas la place d'un mois, et un mois deja facture auquel il ne manque que ce reste est pris.
SELECT pg_temp.remplacer('private.rch_mois_avance_pris(date,jsonb)',
$a$CASE WHEN (p_dette ->> 'totalMineur')::bigint > 0$a$,
$b$CASE WHEN (p_dette ->> 'totalMineur')::bigint >= private.rch_minimum_carte()$b$);
SELECT pg_temp.remplacer('private.rch_limite(uuid)',
$a$CASE WHEN (v_dette ->> 'totalMineur')::bigint > 0$a$,
$b$CASE WHEN (v_dette ->> 'totalMineur')::bigint >= private.rch_minimum_carte()$b$);
SELECT pg_temp.remplacer('public.recharge_beneficiaires()',
$a$CASE WHEN (private.rch_dette(x.id) ->> 'totalMineur')::bigint > 0$a$,
$b$CASE WHEN (private.rch_dette(x.id) ->> 'totalMineur')::bigint >= private.rch_minimum_carte()$b$);

-- Le mois paye se note a son prix entier, meme quand une part venait du solde : la facture le prend en entier.
SELECT pg_temp.remplacer('public.recharge_evenement_stripe(text,text,text,uuid,text,text,text,bigint,text)',
$a$a.mois_debut, a.nb_mois, a.montant_mineur - a.dette_mineur, v_c.devise, v_c.id,$a$,
$b$a.mois_debut, a.nb_mois,
                  -- S1b : le prix entier du mois, solde deduit compris.
                  CASE WHEN a.nb_mois = 1 THEN greatest(coalesce(a.prix_mensuel_mineur, 0), a.montant_mineur - a.dette_mineur)
                       ELSE a.montant_mineur - a.dette_mineur END, v_c.devise, v_c.id,$b$);
-- Rendu puis refuse par la banque : le mois revient a ce prix entier, pas a la part payee par carte.
SELECT pg_temp.remplacer('private.rch_accorder_mois_rendus(uuid)',
$a$total_mineur = CASE WHEN v_n = r.nb THEN r.total$a$,
$b$total_mineur = CASE WHEN r.nb = 1 THEN total_mineur  -- S1b
                                   WHEN v_n = r.nb THEN r.total$b$);

-- 4. Un retour apres un depart : une premiere entree. Un transfert : rien ne change.
-- Le mois ou commence la presence sans interruption de l'eleve : passer d'une classe a l'autre ne l'interrompt pas.
CREATE OR REPLACE FUNCTION private.fac_mois_entree(p_profil uuid, p_mois date) RETURNS date
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  WITH presences AS (
    SELECT m.id, m.joined_at, least(coalesce(m.left_at, 'infinity'::timestamptz),
                                    coalesce(g.ended_at, 'infinity'::timestamptz)) AS fin
      FROM public.groupe_membres m JOIN public.groupes g ON g.id = m.groupe_id
     WHERE m.student_id = p_profil)
  SELECT pg_catalog.date_trunc('month', max(x.joined_at) AT TIME ZONE private.bf1_fuseau_comptable())::date
    FROM presences x
   WHERE x.joined_at <= (private.fac_adhesion(p_profil, p_mois)).joined_at
     AND NOT EXISTS (SELECT 1 FROM presences y
                      WHERE y.id <> x.id AND y.joined_at < x.joined_at AND y.fin >= x.joined_at)
$f$;
REVOKE ALL ON FUNCTION private.fac_mois_entree(uuid, date) FROM public, anon, authenticated, service_role;

SELECT pg_temp.remplacer('private.fac_emettre_facture(uuid,date,uuid)',
$a$                            WHERE f.profile_id = p_profil AND f.statut <> 'annulee');
  v_calcul$a$,
$b$                            WHERE f.profile_id = p_profil AND f.statut <> 'annulee'
                              -- S1b : depuis l'entree ; un retour apres un depart est une premiere entree.
                              AND f.mois >= private.fac_mois_entree(p_profil, p_mois));
  v_calcul$b$);
SELECT pg_temp.remplacer('private.rch_dette(uuid)',
$a$      NOT EXISTS (SELECT 1 FROM public.factures_mensuelles x WHERE x.profile_id = p_profil AND x.statut <> 'annulee'));$a$,
$b$      -- S1b : depuis l'entree, comme la facture.
      NOT EXISTS (SELECT 1 FROM public.factures_mensuelles x WHERE x.profile_id = p_profil AND x.statut <> 'annulee'
                     AND x.mois >= private.fac_mois_entree(p_profil, v_m0)));$b$);

-- 5. Finances lit la somme de Paiement
SELECT pg_temp.remplacer('private.bf1_finance_profil(uuid)',
$a$          coalesce(private.fac_politique_au(v_suivant), v_pol), v_cur.rang_familial, false);$a$,
$b$          coalesce(private.fac_politique_au(v_suivant), v_pol), private.fac_rang_attendu(p_profil, v_suivant), false);$b$);
SELECT pg_temp.remplacer('private.bf1_finance_profil(uuid)',
$a$  IF v_attente > 0 THEN
    v_etat := 'en_confirmation';$a$,
$b$  -- S1b : ce qui manque est ce que la page Paiement demande ; un reste qu'une carte refuse n'est pas un impaye.
  IF v_etat <> 'essai' THEN
    v_manque := (private.rch_dette(p_profil) ->> 'totalMineur')::bigint;
    IF v_manque < private.rch_minimum_carte() THEN
      v_manque := NULL;
      IF v_cur.id IS NOT NULL THEN
        v_etat := 'finance';
      END IF;
    ELSIF v_etat = 'finance' THEN
      v_etat := 'manque';
    END IF;
  END IF;
  IF v_attente > 0 THEN
    v_etat := 'en_confirmation';$b$);

-- Ce qu'il manque a un eleve pour regler ses factures jusqu'a ce mois, solde deduit.
CREATE OR REPLACE FUNCTION private.fac_manque_jusqu_a(p_profil uuid, p_mois date) RETURNS bigint
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT greatest(coalesce((SELECT sum(f.total_mineur) FROM public.factures_mensuelles f
                             WHERE f.profile_id = p_profil AND f.statut = 'a_financer' AND f.mois <= p_mois), 0)
                  - private.fac_solde_profil(p_profil), 0)::bigint
$f$;
REVOKE ALL ON FUNCTION private.fac_manque_jusqu_a(uuid, date) FROM public, anon, authenticated, service_role;
-- L'etat suit : ce reste-la ne se dit pas « a payer ». Premier paiement : seul un vrai reste d'un mois commence ferme l'acces.
SELECT pg_temp.remplacer('private.fac_etat_paiement(uuid)',
$a$                        AND f.emise_le < pg_catalog.clock_timestamp()
$a$,
$b$                        AND f.mois <= private.fac_mois_courant()  -- S1b : premier paiement
                        AND private.fac_manque_jusqu_a(p_profil, f.mois) >= private.rch_minimum_carte()
                        AND f.emise_le < pg_catalog.clock_timestamp()
$b$);
SELECT pg_temp.remplacer('private.fac_etat_paiement(uuid)',
$a$                  WHERE f.profile_id = p_profil AND f.statut = 'a_financer' AND f.total_mineur > 0)
      THEN 'a_payer'$a$,
$b$                  WHERE f.profile_id = p_profil AND f.statut = 'a_financer' AND f.total_mineur > 0)
         AND private.fac_reste_a_payer(p_profil) >= private.rch_minimum_carte()  -- S1b
      THEN 'a_payer'$b$);

-- 6. Controle de fin
DO $postflight$
DECLARE
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY['private.rch_minimum_carte()', 'private.fac_manque_jusqu_a(uuid,date)', 'private.rch_detail_solde(jsonb,bigint)',
                             'private.fac_mois_entree(uuid,date)', 'private.rch_options(uuid)', 'private.rch_dette(uuid)',
                             'private.bf1_finance_profil(uuid)', 'private.rch_mois_avance_pris(date,jsonb)'] LOOP
    IF pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE') THEN
      RAISE EXCEPTION 'S1b : % executable par un client', v_f;
    END IF;
  END LOOP;
  FOREACH v_f IN ARRAY ARRAY['private.rch_options(uuid)', 'private.rch_dette(uuid)', 'private.bf1_finance_profil(uuid)',
                             'private.fac_emettre_facture(uuid,date,uuid)', 'private.rch_prix_avance(uuid,date,integer)',
                             'private.rch_accorder_mois_rendus(uuid)', 'private.fac_etat_paiement(uuid)',
                             'public.recharge_evenement_stripe(text,text,text,uuid,text,text,text,bigint,text)',
                             'private.fac_mensualite(uuid,date,public.politiques_commerciales,integer,boolean)'] LOOP
    IF pg_catalog.strpos(pg_catalog.pg_get_functiondef(v_f::regprocedure), 'S1b') = 0 THEN
      RAISE EXCEPTION 'S1b : % non retouchee', v_f;
    END IF;
  END LOOP;
END
$postflight$;
