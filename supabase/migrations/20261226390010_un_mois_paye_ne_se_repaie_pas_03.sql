DO $m$ DECLARE t text := $charge$-- ---------------------------------------------------------------------------
-- 3. Les offres : ni accumulation, ni mois deja couvert par le solde
-- ---------------------------------------------------------------------------
-- Les mois a venir deja payes ou deja factures, hors ceux que la dette compte deja.
CREATE OR REPLACE FUNCTION private.rch_mois_avance_pris(p_debut date, p_dette jsonb) RETURNS integer
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT greatest((pg_catalog.date_part('year', pg_catalog.age(p_debut, private.fac_mois_courant())) * 12
                 + pg_catalog.date_part('month', pg_catalog.age(p_debut, private.fac_mois_courant())) - 1)::integer
         - CASE WHEN (p_dette ->> 'totalMineur')::bigint > 0
                THEN (SELECT count(*)::integer FROM pg_catalog.jsonb_array_elements(p_dette -> 'mois') x
                       WHERE (x ->> 'mois')::date > private.fac_mois_courant()) ELSE 0 END, 0);
$f$;
REVOKE ALL ON FUNCTION private.rch_mois_avance_pris(date, jsonb) FROM public, anon, authenticated, service_role;

-- Le solde d'un eleve qui n'est promis ni a un mois du, ni a un mois a venir deja paye.
CREATE OR REPLACE FUNCTION private.rch_solde_libre(p_profil uuid) RETURNS bigint
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT greatest(private.fac_solde_profil(p_profil)
    - coalesce((SELECT sum((x -> 'montant' ->> 'mineur')::bigint)
                  FROM pg_catalog.jsonb_array_elements(private.rch_dette(p_profil) -> 'mois') x), 0)
    - coalesce((SELECT sum(private.fac_part_engagement(e, m::date))
                  FROM public.engagements_prepaiement e
                 CROSS JOIN LATERAL pg_catalog.generate_series(e.mois_debut::timestamp,
                   e.mois_debut + pg_catalog.make_interval(months => e.nb_mois - 1), interval '1 month') m
                 WHERE e.profile_id = p_profil AND e.annule_le IS NULL AND m::date > private.fac_mois_courant()
                   AND NOT EXISTS (SELECT 1 FROM public.factures_mensuelles f
                                    WHERE f.profile_id = p_profil AND f.mois = m::date AND f.statut <> 'annulee')), 0),
    0)::bigint;
$f$;
REVOKE ALL ON FUNCTION private.rch_solde_libre(uuid) FROM public, anon, authenticated, service_role;

SELECT pg_temp.remplacer('private.rch_options(uuid)',
$a$      FROM public.engagements_prepaiement e WHERE e.profile_id = p_profil;$a$,
$b$      FROM public.engagements_prepaiement e WHERE e.profile_id = p_profil AND e.annule_le IS NULL;$b$);
SELECT pg_temp.remplacer('private.rch_options(uuid)',
$a$    v_debut := greatest((v_m0 + interval '1 month')::date, coalesce(v_fin_eng, v_m0), coalesce(v_fin_fac, v_m0));$a$,
$b$    v_debut := greatest((v_m0 + interval '1 month')::date, coalesce(v_fin_eng, v_m0), coalesce(v_fin_fac, v_m0));
    -- S1a (directeur, 18/12/2026 : « On ne peut pas accumuler ») : le reglage borne le total paye d'avance.
    v_avance_max := v_avance_max - private.rch_mois_avance_pris(v_debut, v_dette);
    -- S1a : le solde couvre deja ce mois, il n'y a rien a payer.
    IF v_avance_max <= 0 OR private.rch_solde_libre(p_profil)
         >= (private.rch_prix_avance(p_profil, v_debut, 1) ->> 'totalMineur')::bigint THEN
      RETURN;
    END IF;$b$);
SELECT pg_temp.remplacer('private.rch_options(uuid)',
$a$    v_a := private.rch_prix_avance(p_profil, v_m0, 1);
    IF v_a IS NOT NULL THEN$a$,
$b$    v_a := private.rch_prix_avance(p_profil, v_m0, 1);
    -- S1a : deja paye (l'argent attend au solde), le premier mois n'est pas propose une seconde fois.
    IF v_a IS NOT NULL AND private.rch_solde_libre(p_profil) < (v_a ->> 'totalMineur')::bigint THEN$b$);
-- La phrase de limite compte comme les offres.
SELECT pg_temp.remplacer('private.rch_limite(uuid)',
$a$    FROM public.engagements_prepaiement e WHERE e.profile_id = p_profil;$a$,
$b$    FROM public.engagements_prepaiement e WHERE e.profile_id = p_profil AND e.annule_le IS NULL;$b$);
SELECT pg_temp.remplacer('private.rch_limite(uuid)',
$a$                               THEN pg_catalog.jsonb_array_length(v_dette -> 'mois') ELSE 0 END, 0);$a$,
$b$                               THEN pg_catalog.jsonb_array_length(v_dette -> 'mois') ELSE 0 END
                        - private.rch_mois_avance_pris(v_debut, v_dette), 0);$b$);

-- ---------------------------------------------------------------------------
-- 4. Le remboursement propose : l'argent qui ne paie aucun mois se rend en entier (la direction confirme toujours)
-- ---------------------------------------------------------------------------
-- Seulement si l'argent est encore au solde : un paiement qui a servi a un mois suit les regles ordinaires.
SELECT pg_temp.remplacer('private.fn115c_montant_propose(uuid,uuid)',
$a$  IF EXISTS (SELECT 1 FROM public.garanties_demande g$a$,
$b$  -- S1a : un paiement date qui ne porte aucun mois, et dont l'argent est encore au solde, se rend en entier.
  IF (v_a.mois_debut IS NOT NULL AND v_reste > 0
      AND NOT EXISTS (SELECT 1 FROM public.engagements_prepaiement e
                       WHERE e.commande_id = p_commande AND e.profile_id = p_profil)
      AND private.rch_solde_libre(p_profil)
          - coalesce((SELECT sum(d.montant_mineur) FROM public.remboursements_demandes d
                       WHERE d.profile_id = p_profil AND d.commande_id <> p_commande
                         AND d.etat IN ('confirmee', 'envoyee')), 0) >= v_reste)
     OR EXISTS (SELECT 1 FROM public.garanties_demande g$b$);

-- ---------------------------------------------------------------------------
-- 5. La facture : un mois paye garde son prix (contrat, article 16)
-- ---------------------------------------------------------------------------
SELECT pg_temp.remplacer('private.fac_mensualite(uuid,date,public.politiques_commerciales,integer,boolean)',
$a$              ELSE pg_catalog.jsonb_build_object('remise', v_bourse.nature) END);
  ELSE$a$,
$b$              ELSE pg_catalog.jsonb_build_object('remise', v_bourse.nature) END);
    -- S1a : deja paye, ce mois ne coute jamais plus que ce qui a ete paye pour lui ; la ligne dit l'ecart.
    SELECT e.* INTO v_eng FROM public.engagements_prepaiement e
     WHERE e.profile_id = p_profil AND e.devise = p.devise AND e.annule_le IS NULL
       AND p_mois >= e.mois_debut
       AND p_mois < (e.mois_debut + pg_catalog.make_interval(months => e.nb_mois))::date
     ORDER BY e.cree_le LIMIT 1;
    IF v_eng.id IS NOT NULL THEN
      v_part := least(private.fac_part_engagement(v_eng, p_mois), v_base);
      IF v_part <> v_base THEN
        v_lignes := v_lignes || pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object(
          'nature', 'remise_prepaiement', 'montant', private.bf1_montant(v_part - v_base, p.devise), 'rang', NULL));
      END IF;
      v_base := v_part;
    END IF;
  ELSE$b$);
SELECT pg_temp.remplacer('private.fac_mensualite(uuid,date,public.politiques_commerciales,integer,boolean)',
$a$     WHERE e.profile_id = p_profil AND e.devise = p.devise
       AND p_mois >= e.mois_debut$a$,
$b$     WHERE e.profile_id = p_profil AND e.devise = p.devise AND e.annule_le IS NULL
       AND p_mois >= e.mois_debut -- S1a$b$);

-- ---------------------------------------------------------------------------
-- 6. Controle de fin
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_f text;
BEGIN
  -- Un remboursement arrive pendant l'installation du premier morceau.
  PERFORM private.rch_accorder_mois_rendus(x.id)
     FROM (SELECT DISTINCT rp.commande_id AS id FROM public.remboursements_paiement rp) x;
  FOREACH v_f IN ARRAY ARRAY['private.rch_accorder_mois_rendus(uuid)', 'private.rch_commande_payable(uuid)',
                             'private.rch_mois_avance_pris(date,jsonb)', 'private.rch_solde_libre(uuid)',
                             'private.rch_options(uuid)', 'private.rch_limite(uuid)',
                             'private.rch_prix_avance(uuid,date,integer)',
                             'private.fac_mensualite(uuid,date,public.politiques_commerciales,integer,boolean)'] LOOP
    IF pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE') THEN
      RAISE EXCEPTION 'S1a : % executable par un client', v_f;
    END IF;
  END LOOP;
  FOREACH v_f IN ARRAY ARRAY['private.fac_rendre_commande(uuid,bigint,text,text,text,uuid)',
                             'public.remboursement_echec_stripe(text,text,text,text,text,bigint,text,text,text)',
                             'public.remboursement_evenement_stripe(text,text,text,text,bigint,text,text,text,bigint,uuid)',
                             'public.recharge_evenement_stripe(text,text,text,uuid,text,text,text,bigint,text)',
                             'public.recharge_attacher_session(uuid,uuid,text,text,text)',
                             'public.recharge_remplacer_session(uuid,uuid,text,text,text,text)',
                             'private.fn115c_montant_propose(uuid,uuid)', 'private.rch_options(uuid)',
                             'private.fac_mensualite(uuid,date,public.politiques_commerciales,integer,boolean)'] LOOP
    IF pg_catalog.strpos(pg_catalog.pg_get_functiondef(v_f::regprocedure), 'S1a') = 0 THEN
      RAISE EXCEPTION 'S1a : % non retouchee', v_f;
    END IF;
  END LOOP;
END
$postflight$;
$charge$; BEGIN IF pg_catalog.md5(t) <> 'fba67bdc0f6dbbea56cab1479de17ef4' THEN RAISE EXCEPTION 'morceau 3 : texte abime, rien n''est installe'; END IF;
IF pg_catalog.to_regprocedure('private.rch_commande_payable(uuid)') IS NULL THEN
  RAISE EXCEPTION 'morceau 3 : le morceau 2 n''est pas installe, rien n''est installe'; END IF;
IF pg_catalog.to_regprocedure('private.rch_solde_libre(uuid)') IS NOT NULL THEN
  RAISE EXCEPTION 'morceau 3 : deja installe, rien n''est refait'; END IF;
DECLARE o text := $outil$CREATE OR REPLACE FUNCTION pg_temp.remplacer(p_fonction regprocedure, p_ancre text, p_neuf text)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef(p_fonction);
  v_n integer;
  v_com text;
BEGIN
  IF pg_catalog.strpos(v_def, p_neuf) > 0 THEN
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
$outil$; BEGIN
  IF pg_catalog.md5(o) <> '886ece17e562f5db402d3568bbbdbda1' THEN RAISE EXCEPTION 'morceau 3 : outil abime, rien n''est installe'; END IF;
  EXECUTE o; END;
EXECUTE t; END $m$;
