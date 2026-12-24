DO $m$ DECLARE t text := $charge$SET LOCAL lock_timeout = '5s';

-- ---------------------------------------------------------------------------
-- 11. Ce qui agit : les fonctions deja en service, les declencheurs, les droits
-- ---------------------------------------------------------------------------
-- Outil de la migration (ne vit que le temps de la session), le meme que 20261203000000.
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
    RAISE EXCEPTION 'PAIEMENT S2 : ancre trouvee % fois dans % : %', v_n, p_fonction, pg_catalog.left(p_ancre, 120);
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

SELECT pg_temp.remplacer('private.fn115c_montant_propose(uuid,uuid)',
$a$  IF pg_catalog.now()::date - coalesce(v_premier_le, (coalesce(v_c.confirme_le, v_c.cree_le))::date)
       <= v_p.remboursement_delai_jours THEN$a$,
$b$  IF private.remb_dans_delai(p_profil, coalesce(v_c.confirme_le, v_c.cree_le), v_p.remboursement_delai_jours) THEN$b$);

-- L'avis partait a la direction apres sa propre decision : il part maintenant a la demande.
SELECT pg_temp.remplacer('private.push1_depuis_remboursement()',
$a$      PERFORM private.notifier_direction('remboursement_demande',
        pg_catalog.jsonb_build_object('remboursement_id', NEW.id, 'commande_id', NEW.commande_id),
        '/admin/finance/paiements' /* H19-D */, '/comptable/tresorerie/paiements-familles', NEW.id::text);$a$,
$b$      NULL;  -- S2b : la direction est prevenue a la demande$b$);

-- Le push dit la decision, jamais la somme ni la raison ; un mois rembourse n'est pas un paiement oublie.
SELECT pg_temp.remplacer('public.push_reserver(integer)',
$a$                        CASE WHEN n0.params ? 'motif_annulation' THEN 'libre' END) END,$a$,
$b$                        CASE WHEN n0.params ? 'motif_annulation' THEN 'libre' END)
               WHEN s.evenement = 'acces_suspendu_paiement' THEN n0.params ->> 'cause'  -- S2b
               WHEN s.evenement = 'remboursement_demande' THEN n0.params ->> 'etat' END,$b$);

CREATE OR REPLACE TRIGGER s2b_remb_geste AFTER UPDATE OF etat ON public.remboursements_demandes
  FOR EACH ROW WHEN (NEW.etat = 'echec' AND OLD.etat = 'remboursee') EXECUTE FUNCTION private.remb_suivre_argent();

SELECT pg_temp.remplacer('private.rch_accorder_mois_rendus(uuid)',
$a$    v_n := CASE WHEN r.garde <= 0 THEN 0$a$,
$b$    v_n := CASE WHEN r.garde <= 0 OR private.remb_avance_close(r.id) THEN 0  -- S2b$b$);

-- Eleve parti : l'argent de cette avance reste a lui rendre.
SELECT pg_temp.remplacer('private.rch_accorder_mois_rendus(uuid)',
$a$       AND -private.rch_argent_libre(e.profile_id) >= private.fac_part_engagement(e, d.mois)$a$,
$b$       AND NOT private.remb_parti(e.profile_id, d.mois)  -- S2b
       AND -private.rch_argent_libre(e.profile_id) >= private.fac_part_engagement(e, d.mois)$b$);

SELECT pg_temp.remplacer('private.fac_rouvrir_si_negatif(uuid,text)',
$a$  IF private.fac_solde_profil(p_profil) >= 0 THEN
    RETURN 0;$a$,
$b$  -- S2b : un mois offert n'est pas un mois a repayer.
  IF p_cause = 'remboursement' THEN
    PERFORM private.remb_solder(p_profil);
  END IF;
  PERFORM private.remb_gestes(p_profil);
  IF private.fac_solde_profil(p_profil) >= 0 THEN
    PERFORM private.remb_clore(p_profil);  -- S2b
    RETURN 0;$b$);

SELECT pg_temp.remplacer('private.fac_rouvrir_si_negatif(uuid,text)',
$a$  -- S1c : on ne coupe que pour un mois commence$a$,
$b$  -- S2b : un eleve sorti ou parti ne doit rien pour les mois rendus.
  PERFORM private.remb_clore(p_profil);
  -- S1c : on ne coupe que pour un mois commence$b$);

SELECT pg_temp.remplacer('private.fac_emettre_facture(uuid,date,uuid)',
$a$     OR private.fac_en_essai(p_profil, v_p)$a$,
$b$     OR private.remb_parti(p_profil, p_mois)  -- S2b : parti avant ce mois, ou sorti et rembourse
     OR private.fac_en_essai(p_profil, v_p)$b$);

SELECT pg_temp.remplacer('private.fac_traiter_relances(date)',
$a$         OR private.fac_bourse_couvre(f.profile_id, f.mois)
         -- S1c : un reste qu'une carte refuse ne se relance pas.$a$,
$b$         OR private.fac_bourse_couvre(f.profile_id, f.mois)
         -- S2b : plus dans une classe ce mois-la, ou parti avant lui.
         OR (private.fac_adhesion(f.profile_id, f.mois)).id IS NULL OR private.remb_parti(f.profile_id, f.mois)
         -- S1c : un reste qu'une carte refuse ne se relance pas.$b$);

SELECT pg_temp.remplacer('private.bf1_valider_beneficiaire()',
$a$       AND p.deleted_at IS NULL AND sp.deleted_at IS NULL$a$,
$b$       -- S2b : l'argent d'un eleve supprime se rend encore ; aucun nouveau credit, sauf un remboursement revenu.
       AND ((p.deleted_at IS NULL AND sp.deleted_at IS NULL)
            OR NEW.reference_type IN ('refund', 'adjustment', 'debit')
            OR EXISTS (SELECT 1 FROM public.wallet_entries o
                        WHERE o.beneficiaire_id = NEW.beneficiaire_id AND o.reference_type = 'refund'
                          AND o.reference_id = NEW.reference_id))$b$);

SELECT pg_temp.remplacer('private.bf1_mouvement_json(public.wallet_entries)',
$a$    'recu', NULL)$a$,
$b$    'recu', NULL)
  || private.remb_geste_json(e.reference_type, e.reference_id) || private.fac_debit_mois_json(e.reference_type, e.reference_id)  -- S2b$b$);

SELECT pg_temp.remplacer('public.remboursement_confirmer(uuid,uuid,bigint,uuid)',
$a$  v_propose := (v_d ->> 'montant_mineur')::bigint;$a$,
$b$  v_d := private.remb_calcul(v_d, p_commande, p_profil, p_cle);  -- S2b
  v_propose := (v_d ->> 'montant_mineur')::bigint;$b$);

CREATE OR REPLACE TRIGGER s2b_remb_lier AFTER INSERT ON public.remboursements_demandes
  FOR EACH ROW EXECUTE FUNCTION private.remb_lier();

SELECT pg_temp.remplacer('public.finance_validations_lister(text,text,uuid)',
$a$  RETURN coalesce(($a$,
$b$  -- S2b : celles qui attendent en tete.
  RETURN private.remb_lister(p_etat, p_nature, p_objet, true) || coalesce(($b$);

SELECT pg_temp.remplacer('public.finance_validations_lister(text,text,uuid)',
$a$       AND (p_objet IS NULL OR v.objet_id = p_objet)), '[]'::jsonb);$a$,
$b$       AND (p_objet IS NULL OR v.objet_id = p_objet)), '[]'::jsonb) || private.remb_lister(p_etat, p_nature, p_objet, false);$b$);

SELECT pg_temp.remplacer('public.finance_validation_decider(uuid,text,text,uuid)',
$a$  SELECT * INTO v FROM public.finance_validations WHERE id = p_demande FOR UPDATE;
$a$,
$b$  SELECT * INTO v FROM public.finance_validations WHERE id = p_demande FOR UPDATE;
  IF v.id IS NULL AND EXISTS (SELECT 1 FROM public.demandes_remboursement r WHERE r.id = p_demande) THEN
    RETURN public.remboursement_demande_decider(p_demande, CASE p_decision WHEN 'valider' THEN 'accepter' ELSE 'refuser' END,
      NULL, NULL, p_motif, NULL, p_cle);  -- S2b
  END IF;
$b$);

SELECT pg_temp.remplacer('public.finance_validation_journal(uuid)',
$a$  SELECT * INTO v FROM public.finance_validations WHERE id = p_demande;
$a$,
$b$  SELECT * INTO v FROM public.finance_validations WHERE id = p_demande;
  IF v.id IS NULL AND private.fn115c_direction()
     AND EXISTS (SELECT 1 FROM public.demandes_remboursement r WHERE r.id = p_demande) THEN
    RETURN private.remb_journal(p_demande);  -- S2b
  END IF;
$b$);

CREATE OR REPLACE TRIGGER s2b_remb_depart AFTER INSERT OR UPDATE OF annule_le, reinscrit_le ON public.eleve_departs
  FOR EACH ROW EXECUTE FUNCTION private.remb_sur_depart();

SELECT pg_temp.remplacer('private.ge_departs_echus()',
$a$      PERFORM private.ge_sortir_de_classe(v_d.eleve_id, v_d.motif, v_d.enregistre_par);
$a$,
$b$      PERFORM private.ge_sortir_de_classe(v_d.eleve_id, v_d.motif, v_d.enregistre_par);
      PERFORM private.remb_depart(v_d.eleve_id);  -- S2b
$b$);

SELECT pg_temp.remplacer('private.ge_departs_echus()',
$a$  RETURN v_n;$a$,
$b$  PERFORM private.remb_departs_sans_classe(v_jour);  -- S2b
  RETURN v_n;$b$);

CREATE OR REPLACE TRIGGER s2b_remb_retrait AFTER INSERT OR UPDATE OF retire_le, restaure_le ON private.retraits_comptes
  FOR EACH ROW EXECUTE FUNCTION private.remb_sur_retrait();

SELECT pg_temp.remplacer('private.vt_remboursement_fait()',
$a$  IF v_rendu >= v_g.montant_mineur THEN$a$,
$b$  -- S2b : et ce qui a ete rendu sans l'application, moins ce qui est revenu.
  v_rendu := greatest(v_rendu,
    coalesce((SELECT sum(rp.montant_mineur) FROM public.remboursements_paiement rp
               WHERE rp.commande_id = NEW.commande_id AND rp.profile_id = NEW.profile_id AND rp.origine = 'remboursement'), 0)
    - coalesce((SELECT sum(x.montant_repris_mineur) FROM public.remboursements_echecs x
                 WHERE x.commande_id = NEW.commande_id AND x.profile_id = NEW.profile_id), 0));
  IF v_rendu >= v_g.montant_mineur THEN$b$);

CREATE OR REPLACE TRIGGER s2b_garantie_rendue AFTER INSERT ON public.remboursements_paiement
  FOR EACH ROW WHEN (NEW.origine = 'remboursement') EXECUTE FUNCTION private.vt_remboursement_fait();

-- L'application d'avant ne sait rendre que par carte : ses deux lectures ne changent pas, sauf l'identifiant du paiement.
-- La nouvelle demande p_tout : tout paiement, carte ou note a la main, dont il reste quelque chose a rendre.
SELECT pg_temp.remplacer('public.remboursement_paiements_eleve(uuid)',
$a$         (x.d ->> 'montant_mineur')::bigint, x.d
$a$,
$b$         (x.d ->> 'montant_mineur')::bigint, x.d || pg_catalog.jsonb_build_object('paiement_id', a.entry_id::text)  -- S2b
$b$);

CREATE OR REPLACE FUNCTION public.remboursement_eleves_remboursables(p_tout boolean) RETURNS SETOF uuid
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $f$
BEGIN
  IF NOT private.fn115c_direction() THEN
    RAISE EXCEPTION 'reserve a la direction' USING ERRCODE = '42501';
  ELSIF NOT coalesce(p_tout, false) THEN
    RETURN QUERY SELECT x.v FROM public.remboursement_eleves_remboursables() x(v);
    RETURN;
  END IF;
  RETURN QUERY
  SELECT DISTINCT p.profile_id FROM (
    SELECT a.entry_id FROM public.commandes_recharge_allocations a WHERE a.entry_id IS NOT NULL
    UNION ALL SELECT s.entry_id FROM public.paiements_saisis s) e
   CROSS JOIN LATERAL private.remb_paiement(e.entry_id) p
   WHERE private.remb_reste(p.entry_id) > 0;
END;
$f$;

CREATE OR REPLACE FUNCTION public.remboursement_paiements_eleve(p_profil uuid, p_tout boolean)
RETURNS TABLE(commande_id uuid, reference text, paye_le timestamptz, devise text, paye_mineur bigint,
  montant_propose_mineur bigint, detail jsonb)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $f$
BEGIN
  IF NOT private.fn115c_direction() THEN
    RAISE EXCEPTION 'reserve a la direction' USING ERRCODE = '42501';
  ELSIF NOT coalesce(p_tout, false) THEN
    RETURN QUERY SELECT * FROM public.remboursement_paiements_eleve(p_profil);
    RETURN;
  END IF;
  RETURN QUERY
  SELECT p.commande_id, p.reference, p.paye_le, p.devise, p.paye, (x.d ->> 'montant_mineur')::bigint,
         x.d || pg_catalog.jsonb_build_object('paiement_id', p.entry_id::text,
           'moyen', CASE WHEN p.commande_id IS NULL THEN 'autrement' ELSE 'carte' END,
           'reste_mineur', private.remb_reste(p.entry_id))
    FROM public.wallet_entries e
   CROSS JOIN LATERAL private.remb_paiement(e.id) p
   CROSS JOIN LATERAL (SELECT CASE WHEN p.commande_id IS NULL THEN private.remb_saisi_propose(p.entry_id)
                                   ELSE private.fn115c_montant_propose(p.commande_id, p.profile_id) END AS d) x
   WHERE e.beneficiaire_id = p_profil AND e.reference_type = 'credit'
   ORDER BY p.paye_le DESC, p.entry_id DESC;
END;
$f$;

REVOKE ALL ON FUNCTION public.remboursement_eleves_remboursables(boolean) FROM public, anon, authenticated, service_role;
REVOKE ALL ON FUNCTION public.remboursement_paiements_eleve(uuid, boolean) FROM public, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.remboursement_eleves_remboursables(boolean) TO authenticated;
GRANT EXECUTE ON FUNCTION public.remboursement_paiements_eleve(uuid, boolean) TO authenticated;
GRANT EXECUTE ON FUNCTION public.remboursement_prevoir(bigint) TO authenticated;
GRANT EXECUTE ON FUNCTION public.remboursement_demander(bigint, text, text, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.mes_demandes_remboursement() TO authenticated;
GRANT EXECUTE ON FUNCTION public.remboursement_demande_decider(uuid, text, bigint, boolean, text, text, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.remboursement_rendre(bigint, bigint, text, text, boolean, text, uuid) TO authenticated;

DO $postflight$
DECLARE
  r record;
BEGIN
  FOR r IN SELECT p.oid::pg_catalog.regprocedure AS f, n.nspname FROM pg_catalog.pg_proc p
             JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
            WHERE (n.nspname = 'private' AND (p.proname LIKE 'remb\_%' OR p.proname = 'fac_debit_mois_json'))
               OR (n.nspname = 'public' AND p.proname IN ('remboursement_prevoir', 'remboursement_demander',
                     'mes_demandes_remboursement', 'remboursement_demande_decider', 'remboursement_rendre',
                     'remboursement_eleves_remboursables', 'remboursement_paiements_eleve')) LOOP
    IF pg_catalog.has_function_privilege('anon', r.f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('authenticated', r.f, 'EXECUTE') <> (r.nspname = 'public') THEN
      RAISE EXCEPTION 'S2b : droits inattendus sur %', r.f;
    END IF;
  END LOOP;
  IF pg_catalog.has_table_privilege('authenticated', 'public.demandes_remboursement', 'SELECT')
     OR pg_catalog.has_table_privilege('anon', 'public.demandes_remboursement', 'SELECT') THEN
    RAISE EXCEPTION 'S2b : table des demandes lisible par un client';
  END IF;
END
$postflight$;
$charge$; BEGIN IF pg_catalog.md5(t) <> '3ab31a1d1ff2833145645a1f5d3ab4ef' THEN RAISE EXCEPTION 'morceau 8 : texte abime, rien n''est installe'; END IF;
IF pg_catalog.to_regprocedure('private.remb_sur_retrait()') IS NULL THEN
  RAISE EXCEPTION 'morceau 8 : le morceau 7 n''est pas installe, rien n''est installe'; END IF;
IF pg_catalog.to_regprocedure('public.remboursement_paiements_eleve(uuid,boolean)') IS NOT NULL THEN
  RAISE EXCEPTION 'morceau 8 : deja installe, rien n''est refait'; END IF;
EXECUTE t; END $m$;
