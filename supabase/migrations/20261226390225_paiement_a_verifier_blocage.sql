-- PAIEMENT A VERIFIER 2/4 (25/12/2026) : un paiement a verifier ne se paie pas une seconde fois.
-- Tant que le cas est ouvert : rien n'est propose a payer pour les enfants de ce paiement (page, verification, paiement,
-- ouverture du formulaire) ; ni rappel ni coupure ; un acces deja coupe est rendu. Les autres enfants du foyer paient comme
-- avant. Une fois clos, le mois redevient payable s'il reste du ; rappels et coupures attendent paiement.delai_jours.
-- Un formulaire deja ouvert chez Stripe, s'il est paye, est credite comme avant.
-- Aucune donnee de personne ecrite. Mots d'effacement : aucun. Rejouable : oui. A installer apres 20261226390220 (la sortie),
-- avec les ecrans qui disent pourquoi rien n'est propose. Must-pass : supabase/tests/scenarios_paiement_a_verifier.sql.

-- Une ressource occupee plus de 5 secondes : tout s'arrete, rien n'est installe, on relance.
SET LOCAL lock_timeout = '5s';
DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('public.paiement_a_verifier_clore(uuid,text)') IS NULL THEN
    RAISE EXCEPTION 'PAV : installer d''abord 20261226390220 (la sortie), sinon ce blocage n''en aurait pas';
  END IF;
END
$preflight$;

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

-- Le paiement a verifier de cet enfant, le plus recent.
CREATE OR REPLACE FUNCTION private.pav_ouvert(p_profil uuid) RETURNS uuid
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT v.commande_id FROM public.commandes_recharge_allocations a JOIN public.paiements_a_verifier v USING (commande_id)
   WHERE a.profile_id = p_profil AND v.clos_le IS NULL ORDER BY v.vu_le DESC, v.commande_id LIMIT 1;
$f$;
-- Ni rappel ni coupure : pendant la verification, puis le delai de paiement ordinaire.
CREATE OR REPLACE FUNCTION private.pav_protege(p_profil uuid) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT EXISTS (SELECT 1 FROM public.commandes_recharge_allocations a JOIN public.paiements_a_verifier v USING (commande_id)
    WHERE a.profile_id = p_profil AND (v.clos_le IS NULL OR v.clos_le > pg_catalog.clock_timestamp()
      - pg_catalog.make_interval(days => coalesce((SELECT (c.value #>> '{}')::integer FROM public.app_config c
                                                    WHERE c.key = 'paiement.delai_jours'), 3))));
$f$;
-- Ces frais de famille sont dans un paiement a verifier.
CREATE OR REPLACE FUNCTION private.pav_dettes(p_ids uuid[]) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT EXISTS (SELECT 1 FROM public.paiements_a_verifier v JOIN public.commandes_recharge c ON c.id = v.commande_id
                  WHERE v.clos_le IS NULL AND c.dettes_famille_ids && p_ids);
$f$;
REVOKE ALL ON FUNCTION private.pav_ouvert(uuid), private.pav_protege(uuid), private.pav_dettes(uuid[])
  FROM public, anon, authenticated, service_role;

-- 1. Rien a payer deux fois. Une seule source : tout ce qui propose, verifie ou ouvre un paiement lit rch_options.
SELECT pg_temp.remplacer('private.rch_options(uuid)',
$a$BEGIN
  v_avance_max := $a$,
$b$BEGIN
  IF private.pav_ouvert(p_profil) IS NOT NULL THEN  -- PAV
    RETURN;
  END IF;
  v_avance_max := $b$);
SELECT pg_temp.remplacer('private.dette_famille_ouvertes(uuid,text)',
$a$d.devise = p_devise;$a$,
$b$d.devise = p_devise
     AND NOT private.pav_dettes(ARRAY[d.id]);  -- PAV$b$);
SELECT pg_temp.remplacer('private.rch_commande_payable(uuid)',
$a$WHERE c.id = p_commande AND d.reglee_le IS NOT NULL);$a$,
$b$WHERE c.id = p_commande AND (d.reglee_le IS NOT NULL OR private.pav_dettes(ARRAY[d.id])));  -- PAV$b$);
SELECT pg_temp.remplacer('public.recharge_payer(uuid,uuid)',
$a$            WHERE d.household_id = v_r.household_id AND d.reglee_le IS NULL) THEN$a$,
$b$            WHERE d.household_id = v_r.household_id AND d.reglee_le IS NULL
              AND NOT private.pav_dettes(ARRAY[d.id])) THEN  -- PAV$b$);
-- Des frais en cours de verification ne sont pas une dette : dite ici, la regle vaut pour l'achat, le choix d'une classe, le
-- cours individuel, l'ajout ou le rattachement d'un enfant, et les prerequis d'un placement.
SELECT pg_temp.remplacer('private.dette_famille_ouverte(uuid)',
$a$d.reglee_le IS NULL;$a$,
$b$d.reglee_le IS NULL
     AND NOT private.pav_dettes(ARRAY[d.id]);  -- PAV$b$);
SELECT pg_temp.remplacer('public.recharge_verifier_montants(jsonb)',
$a$                             WHERE d.household_id = v_foyer AND d.reglee_le IS NULL AND d.devise <> v_devise) THEN$a$,
$b$                             WHERE d.household_id = v_foyer AND d.reglee_le IS NULL AND d.devise <> v_devise
                               AND NOT private.pav_dettes(ARRAY[d.id])) THEN  -- PAV$b$);
SELECT pg_temp.remplacer('public.recharge_verifier_montants(jsonb)',
$a$
                WHERE d.household_id = v_foyer AND d.reglee_le IS NULL AND d.devise <> v_devise) THEN$a$,
$b$
                WHERE d.household_id = v_foyer AND d.reglee_le IS NULL AND d.devise <> v_devise
                  AND NOT private.pav_dettes(ARRAY[d.id])) THEN  -- PAV$b$);
-- Les listes de la direction : la famille n'y est pas « en dette » non plus.
SELECT pg_temp.remplacer(x.f, x.a, pg_catalog.replace(x.a, 'df.reglee_le IS NULL', 'df.reglee_le IS NULL
                        AND NOT private.pav_dettes(ARRAY[df.id])'))
  FROM (VALUES ('private.ge_etat_famille(uuid,date)'::regprocedure, 'WHERE df.household_id = p_foyer AND df.reglee_le IS NULL'),
               ('private.ge_familles_etats(date)', 'WHERE df.household_id = h.id AND df.reglee_le IS NULL'),
               ('public.lister_familles(text,text,jsonb,text,integer)', 'WHERE df.household_id = x.id AND df.reglee_le IS NULL')) x(f, a);
-- Pourquoi rien n'est propose : la page le dit, elle ne dit pas « rien a payer ».
SELECT pg_temp.remplacer('private.rch_explication(uuid,text)',
$a$    'limite', private.rch_limite(p_profil),$a$,
$b$    'limite', private.rch_limite(p_profil),
    'aVerifier', (SELECT pg_catalog.jsonb_build_object('reference', c.reference, 'depuis', v.vu_le,  -- PAV
                    'demande', private.bf1_montant(c.total_mineur, c.devise),
                    'recu', CASE WHEN v.recu_mineur IS NOT NULL AND v.recu_devise IS NOT NULL
                                 THEN private.bf1_montant(v.recu_mineur, v.recu_devise) END)
                    FROM public.paiements_a_verifier v JOIN public.commandes_recharge c ON c.id = v.commande_id
                   WHERE v.commande_id = private.pav_ouvert(p_profil)),$b$);
SELECT pg_temp.remplacer('public.ma_dette_famille()',
$a$                WHERE d.household_id = v_foyer AND d.reglee_le IS NULL), '[]'::jsonb));$a$,
$b$                WHERE d.household_id = v_foyer AND d.reglee_le IS NULL
                  AND NOT private.pav_dettes(ARRAY[d.id])), '[]'::jsonb),
    'a_verifier', private.pav_dettes(ARRAY(SELECT d.id FROM public.dettes_famille d  -- PAV
                                            WHERE d.household_id = v_foyer AND d.reglee_le IS NULL)));$b$);

-- 2. Ni rappel, ni coupure, ni demande de payer.
SELECT pg_temp.remplacer('private.fac_paiement_en_attente(uuid)',
$a$                    AND c.etat IN ('confirmed', 'allocation_in_progress'));$a$,
$b$                    AND c.etat IN ('confirmed', 'allocation_in_progress'))
      OR private.pav_protege(p_profil);  -- PAV$b$);
SELECT pg_temp.remplacer('private.fac_etat_paiement(uuid)',
$a$         AND NOT private.fac_deja_paye(p_profil)
$a$,
$b$         AND NOT private.fac_deja_paye(p_profil)
         AND NOT private.pav_protege(p_profil)  -- PAV
$b$);
SELECT pg_temp.remplacer('public.demander_paiement_maintenant(uuid)',
$a$  IF v_etat IN ('a_payer', 'en_retard')
$a$,
$b$  IF v_etat IN ('a_payer', 'en_retard')
     AND private.pav_ouvert(p_profil) IS NULL  -- PAV
$b$);
SELECT pg_temp.remplacer('private.fac_premier_paiement_a_l_entree()',
$a$      IF private.fac_etat_paiement(NEW.student_id) = 'a_payer'
$a$,
$b$      IF private.fac_etat_paiement(NEW.student_id) = 'a_payer'
         AND private.pav_ouvert(NEW.student_id) IS NULL  -- PAV
$b$);

-- 3. Un acces deja coupe est rendu tout de suite, sans l'avis « le paiement est recu ».
SELECT pg_temp.remplacer('private.fac_retablir_acces(uuid,date)',
$a$  SELECT CASE WHEN f.statut <> 'a_financer' THEN f.statut$a$,
$b$  SELECT CASE WHEN f.statut <> 'a_financer' THEN f.statut
              WHEN private.pav_protege(p_profil) THEN 'a_verifier'  -- PAV$b$);
SELECT pg_temp.remplacer('private.fac_retablir_acces(uuid,date)',
$a$  v_n := private.fac_notifier_paiement(p_profil, 'acces_retabli_paiement', '{}'::jsonb);$a$,
$b$  v_n := CASE WHEN v_statut = 'a_verifier' THEN 0  -- PAV
              ELSE private.fac_notifier_paiement(p_profil, 'acces_retabli_paiement', '{}'::jsonb) END;$b$);
CREATE OR REPLACE FUNCTION private.pav_rendre_acces() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
BEGIN
  IF TG_OP = 'UPDATE' AND NEW.rouvert_le IS NOT DISTINCT FROM OLD.rouvert_le THEN
    RETURN NULL;
  END IF;
  PERFORM private.fac_retablir_acces(a.profile_id, private.fac_aujourdhui())
     FROM public.commandes_recharge_allocations a WHERE a.commande_id = NEW.commande_id;
  RETURN NULL;
EXCEPTION WHEN OTHERS THEN  -- le paiement recu est note quoi qu'il arrive ; la passe de nuit rend l'acces
  PERFORM private.push1_journaliser('pav_acces', NEW.commande_id::text, SQLSTATE);
  RETURN NULL;
END;
$f$;
REVOKE ALL ON FUNCTION private.pav_rendre_acces() FROM public, anon, authenticated, service_role;
CREATE OR REPLACE TRIGGER pav_rendre_acces AFTER INSERT OR UPDATE ON public.paiements_a_verifier
  FOR EACH ROW EXECUTE FUNCTION private.pav_rendre_acces();
