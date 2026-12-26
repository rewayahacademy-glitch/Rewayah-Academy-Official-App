-- PAIEMENT A VERIFIER 3/6 (25/12/2026) : un paiement a verifier ne se paie pas une seconde fois.
-- Tant que le cas est ouvert : rien n'est propose a payer pour les enfants de ce paiement (page, verification, paiement,
-- ouverture du formulaire) ; ni rappel ni coupure ; un acces deja coupe est rendu. Les autres enfants du foyer paient comme
-- avant. Une fois clos, le mois redevient payable s'il reste du ; un vrai rappel part (390237) et la coupure attend
-- paiement.delai_jours. Un argent repris par la banque (contestation) ne bloque ni ne protege plus : la regle de tout paiement
-- conteste s'applique. Un paiement d'essai n'agit jamais sur une famille.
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

-- Le paiement a verifier de cet enfant, le plus recent. En argent reel, et pas repris par la banque.
CREATE OR REPLACE FUNCTION private.pav_ouvert(p_profil uuid) RETURNS uuid
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT v.commande_id FROM public.commandes_recharge_allocations a JOIN public.paiements_a_verifier v USING (commande_id)
    JOIN public.commandes_recharge c ON c.id = v.commande_id
   WHERE a.profile_id = p_profil AND v.clos_le IS NULL AND c.environnement = 'live' AND NOT private.pav_conteste(c.id)
   ORDER BY v.vu_le DESC, v.commande_id LIMIT 1;
$f$;
-- Ces frais de famille sont dans un paiement a verifier.
CREATE OR REPLACE FUNCTION private.pav_dettes(p_ids uuid[]) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT EXISTS (SELECT 1 FROM public.paiements_a_verifier v JOIN public.commandes_recharge c ON c.id = v.commande_id
                  WHERE v.clos_le IS NULL AND c.dettes_famille_ids && p_ids AND c.environnement = 'live'
                    AND NOT private.pav_conteste(c.id));
$f$;
-- La fin d'une verification pour cette facture : quand, le premier avis de payer envoye depuis, et le dernier jour pour payer
-- (paiement.delai_jours apres la cloture et apres cet avis, jamais avant l'echeance). Une contestation gagnee compte comme une
-- cloture : l'argent est revenu, le delai repart. Une facture emise depuis suit la regle ordinaire.
CREATE OR REPLACE FUNCTION private.pav_fin(p_facture uuid, OUT clos timestamptz, OUT avis date, OUT limite date)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT x.clos, x.avis, greatest(f.mois, (x.clos AT TIME ZONE private.bf1_fuseau_comptable())::date + x.jours,
                                  x.avis + greatest(x.jours, 1) - 1)
    FROM public.factures_mensuelles f
    CROSS JOIN LATERAL (SELECT k.clos, k.jours, (SELECT pg_catalog.min(r.jour) FROM public.relances_paiement r
              WHERE r.facture_id = f.id AND r.action IN ('relance', 'rappel') AND r.cree_le >= k.clos) AS avis
      FROM (SELECT pg_catalog.max(greatest(v.clos_le, (SELECT pg_catalog.max(l.clos_le) FROM public.litiges_paiement l
                                                        WHERE l.commande_id = c.id AND l.statut = 'gagne' AND l.ouvert_le < l.clos_le))) AS clos,
                   coalesce((SELECT (g.value #>> '{}')::integer FROM public.app_config g WHERE g.key = 'paiement.delai_jours'), 3) AS jours
              FROM public.commandes_recharge_allocations a JOIN public.commandes_recharge c ON c.id = a.commande_id
              JOIN public.paiements_a_verifier v ON v.commande_id = c.id
             WHERE a.profile_id = f.profile_id AND v.clos_le IS NOT NULL AND c.environnement = 'live'
               AND NOT private.pav_conteste(c.id)) k) x
   WHERE f.id = p_facture AND f.emise_le <= x.clos;
$f$;
-- Pas de coupure pour cette facture : pendant la verification, puis jusqu'a un vrai avis de payer et la fin du delai.
CREATE OR REPLACE FUNCTION private.pav_ni_coupure(p_facture uuid, p_jour date) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT coalesce((SELECT private.pav_ouvert(f.profile_id) IS NOT NULL FROM public.factures_mensuelles f WHERE f.id = p_facture)
      OR (SELECT x.clos IS NOT NULL AND (x.avis IS NULL OR p_jour <= x.limite) FROM private.pav_fin(p_facture) x), false);
$f$;
-- Ce que ces eleves doivent encore, et jusqu'a quand : la seule source de l'avis, du dossier et de la page de resultat. Les
-- frais de famille n'ont pas de date, un eleve deja suspendu non plus ; un reste qu'une carte refuse compte pour rien.
CREATE OR REPLACE FUNCTION private.pav_bilan(p_commande uuid, p_profils uuid[]) RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT pg_catalog.jsonb_build_object('a_jour', x.reste = 0 AND x.frais = 0, 'reste_mineur', x.reste, 'frais_mineur', x.frais,
           'devise', x.devise, 'date_limite', CASE WHEN x.reste > 0 AND x.fini THEN pg_catalog.to_char(x.limite, 'YYYY-MM-DD') END)
    FROM (SELECT c.devise, v.clos_le IS NOT NULL AND NOT private.pav_conteste(c.id) AS fini,
                 (SELECT d.total FROM private.dette_famille_ouvertes(c.household_id, c.devise) d) AS frais,
                 coalesce(pg_catalog.sum(e.reste), 0)::bigint AS reste, pg_catalog.min(e.limite) AS limite
            FROM public.commandes_recharge c JOIN public.paiements_a_verifier v ON v.commande_id = c.id
            LEFT JOIN LATERAL (
              SELECT private.fac_reste_a_payer(p.id) AS reste,
                     (SELECT pg_catalog.min(coalesce((SELECT z.limite FROM private.pav_fin(f.id) z), f.mois))
                        FROM public.factures_mensuelles f
                       WHERE f.profile_id = p.id AND f.statut = 'a_financer' AND f.total_mineur > 0
                         AND NOT private.fac_eleve_suspendu(p.id)) AS limite
                FROM pg_catalog.unnest(p_profils) p(id)) e ON e.reste >= private.rch_minimum_carte()
           WHERE c.id = p_commande GROUP BY c.id, v.clos_le) x;
$f$;
REVOKE ALL ON FUNCTION private.pav_ouvert(uuid), private.pav_dettes(uuid[]), private.pav_fin(uuid),
  private.pav_ni_coupure(uuid, date), private.pav_bilan(uuid, uuid[]) FROM public, anon, authenticated, service_role;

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
-- Des frais en cours de verification ne sont pas une dette, ou qu'elle soit lue.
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
      OR private.pav_ouvert(p_profil) IS NOT NULL;  -- PAV$b$);
SELECT pg_temp.remplacer('private.fac_traiter_relances(date)',
$a$         OR (NOT private.fac_deja_paye(f.profile_id)$a$,
$b$         OR private.pav_ni_coupure(f.id, p_jour)  -- PAV
         OR (NOT private.fac_deja_paye(f.profile_id)$b$);
SELECT pg_temp.remplacer('private.fac_etat_paiement(uuid)',
$a$                        AND f.emise_le < pg_catalog.clock_timestamp()$a$,
$b$                        AND NOT private.pav_ni_coupure(f.id, private.fac_aujourdhui())  -- PAV
                        AND f.emise_le < pg_catalog.clock_timestamp()$b$);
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

-- 3. Un acces deja coupe est rendu tout de suite, sans l'avis « le paiement est recu ». Pas s'il a ete coupe apres la cloture.
SELECT pg_temp.remplacer('private.fac_retablir_acces(uuid,date)',
$a$  SELECT CASE WHEN f.statut <> 'a_financer' THEN f.statut$a$,
$b$  SELECT CASE WHEN f.statut <> 'a_financer' THEN f.statut
              WHEN private.pav_ni_coupure(f.id, p_jour) AND (private.pav_ouvert(p_profil) IS NOT NULL  -- PAV
                   OR s.suspendu_le <= (SELECT x.clos FROM private.pav_fin(f.id) x)) THEN 'a_verifier'$b$);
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
