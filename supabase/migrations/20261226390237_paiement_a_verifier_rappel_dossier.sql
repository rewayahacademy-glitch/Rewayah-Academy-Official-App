-- PAIEMENT A VERIFIER 6/6 (25/12/2026) : le rappel qui suit une cloture, le dossier, la page de resultat et les listes.
-- Une facture deja relancee avant la verification n'etait plus jamais relancee : l'acces etait coupe sans rappel. Desormais, le
-- lendemain de la cloture, s'il reste a payer, un vrai rappel part (« paiement_relance ») ; la coupure attend ce rappel et
-- paiement.delai_jours. Le rappel est journalise a part (« rappel »), une fois par facture et par cloture.
-- Le dossier, l'avis et la page de resultat disent la meme chose, lue par private.pav_bilan.
-- Aucune donnee de personne ecrite. Un seul mot d'effacement : la liste des actions du journal est remplacee par la meme, plus
-- large. Rejouable : oui. A installer apres 20261226390235.
-- Must-pass : supabase/tests/scenarios_paiement_a_verifier_verite.sql, scenarios_paiement_a_verifier_suites.sql.

-- Une ressource occupee plus de 5 secondes : tout s'arrete, rien n'est installe, on relance.
SET LOCAL lock_timeout = '5s';
DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.fac_couper(uuid,text)') IS NULL THEN
    RAISE EXCEPTION 'PAV : installer d''abord 20261226390235 (les suites)';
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

-- 1. Le rappel.
DO $actions$
BEGIN
  IF pg_catalog.strpos((SELECT pg_catalog.pg_get_constraintdef(k.oid) FROM pg_catalog.pg_constraint k
        WHERE k.conrelid = 'public.relances_paiement'::pg_catalog.regclass AND k.conname = 'relances_paiement_action_check'),
      '''rappel''') = 0 THEN
    ALTER TABLE public.relances_paiement DROP CONSTRAINT relances_paiement_action_check,
      ADD CONSTRAINT relances_paiement_action_check CHECK (action IN ('relance', 'suspension', 'retablissement', 'rappel'));
  END IF;
END
$actions$;
CREATE OR REPLACE FUNCTION private.pav_rappeler(p_jour date) RETURNS integer
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  r record;
  v_dest integer;
  v_n integer := 0;
BEGIN
  FOR r IN SELECT f.profile_id, pg_catalog.array_agg(f.id ORDER BY f.mois) AS factures
             FROM public.factures_mensuelles f JOIN public.politiques_commerciales p ON p.version = f.politique_version
             CROSS JOIN LATERAL private.pav_fin(f.id) x
            WHERE f.statut = 'a_financer' AND f.total_mineur > 0 AND f.mois <= p_jour AND p.jour_suspension IS NOT NULL
              AND x.clos IS NOT NULL AND x.avis IS NULL
              AND p_jour > (x.clos AT TIME ZONE private.bf1_fuseau_comptable())::date
              AND NOT private.fac_paiement_en_attente(f.profile_id) AND NOT private.fac_eleve_suspendu(f.profile_id)
              AND NOT private.fac_bourse_couvre(f.profile_id, f.mois) AND (private.fac_adhesion(f.profile_id, f.mois)).id IS NOT NULL
              AND private.fac_manque_jusqu_a(f.profile_id, f.mois) >= private.rch_minimum_carte()
            GROUP BY f.profile_id ORDER BY f.profile_id LOOP
    INSERT INTO public.relances_paiement (facture_id, profile_id, action, jour)
    SELECT u.id, r.profile_id, 'rappel', p_jour FROM pg_catalog.unnest(r.factures) u(id);
    v_dest := private.fac_notifier_paiement(r.profile_id, 'paiement_relance', pg_catalog.jsonb_build_object('jours_avant',
      greatest((SELECT x.limite FROM private.pav_fin(r.factures[1]) x) - p_jour, 0)));
    UPDATE public.relances_paiement SET destinataires = v_dest
     WHERE facture_id = ANY (r.factures) AND action = 'rappel' AND jour = p_jour;
    PERFORM public.log_sensitive_access('paiement_relance', 'factures_mensuelles', r.factures[1]::text,
      pg_catalog.jsonb_build_object('profile_id', r.profile_id, 'destinataires', v_dest, 'apres_verification', true));
    v_n := v_n + 1;
  END LOOP;
  RETURN v_n;
END;
$f$;
SELECT pg_temp.remplacer('private.fac_traiter_relances(date)',
$a$  RETURN pg_catalog.jsonb_build_object('jour', p_jour,$a$,
$b$  v_relances := v_relances + private.pav_rappeler(p_jour);  -- PAV
  RETURN pg_catalog.jsonb_build_object('jour', p_jour,$b$);

-- L'issue, et ce que ces eleves doivent encore : pour le dossier et pour la page de resultat. Vide : le paiement est a verifier
-- et rien n'est propose a payer. Une contestation ouverte ou perdue passe avant tout : la banque a repris l'argent.
CREATE OR REPLACE FUNCTION private.pav_etat(p_commande uuid, p_profils uuid[]) RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT pg_catalog.jsonb_build_object('a_jour', b.j -> 'a_jour', 'reste_a_payer_mineur', b.j -> 'reste_mineur',
           'reste_a_payer_devise', b.j -> 'devise', 'frais_mineur', b.j -> 'frais_mineur', 'date_limite', b.j -> 'date_limite',
           'issue', CASE WHEN private.pav_conteste(p_commande, '{ouvert}') THEN 'contestation'
                         WHEN private.pav_conteste(p_commande, '{perdu}') THEN 'contestation_perdue'
                         WHEN v.clos_comment = 'compte' AND v.compte_mineur = 0 THEN 'rendu'  -- compte, puis tout rendu
                         ELSE v.clos_comment END)
    FROM public.paiements_a_verifier v CROSS JOIN LATERAL (SELECT private.pav_bilan(p_commande, p_profils) AS j) b
   WHERE v.commande_id = p_commande;
$f$;

-- 2. Le dossier de l'enfant : ce qui est demande, recu, rendu, compte, ce qui reste, et qui a clos, quand, comment. Et ce que
-- l'eleve doit encore, si ce paiement peut etre compte, sinon pourquoi.
CREATE OR REPLACE FUNCTION private.pav_dossier(p_profil uuid, p_masque boolean) RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT coalesce(pg_catalog.jsonb_agg(x.j ORDER BY x.ouvert DESC, x.vu_le DESC), '[]'::jsonb) FROM (
    SELECT v.clos_le IS NULL AS ouvert, v.vu_le, private.pav_etat(c.id, ARRAY[p_profil]) || pg_catalog.jsonb_build_object(
             'commande_id', c.id, 'reference', c.reference, 'depuis', v.vu_le, 'essai', c.environnement IS DISTINCT FROM 'live',
             'demande_mineur', c.total_mineur, 'devise', c.devise,
             'recu_mineur', v.recu_mineur, 'recu_devise', v.recu_devise,
             'rendu_mineur', v.rendu_mineur, 'compte_mineur', v.compte_mineur,
             'reste_mineur', CASE WHEN v.recu_mineur IS NOT NULL THEN greatest(private.pav_reste(v), 0) END,
             'double_possible_mineur', private.pav_double_possible(v), 'rouvert_le', v.rouvert_le,
             'contestation', (SELECT pg_catalog.jsonb_build_object('statut', l.statut, 'montant_mineur', l.montant_mineur,
                                'devise', l.devise, 'ouvert_le', l.ouvert_le, 'clos_le', l.clos_le)
                                FROM public.litiges_paiement l WHERE l.commande_id = c.id ORDER BY l.ouvert_le DESC, l.id LIMIT 1),
             'peut_etre_compte', r.refus IS NULL, 'refus_compte', r.refus,
             'sans_garantie', v.clos_le IS NULL AND d.sans_garantie,
             'clos_le', v.clos_le, 'clos_comment', v.clos_comment,
             'clos_par', CASE WHEN NOT p_masque THEN (SELECT nullif(pg_catalog.concat_ws(' ', p.first_name, p.last_name), '')
                                                        FROM public.profiles p WHERE p.id = v.clos_par) END,
             'clos_motif', v.clos_motif) AS j
      FROM public.paiements_a_verifier v JOIN public.commandes_recharge c ON c.id = v.commande_id
      CROSS JOIN LATERAL (SELECT CASE WHEN private.pav_conteste(c.id) THEN 'contestation' WHEN v.clos_le IS NOT NULL THEN 'clos'
                                      WHEN c.environnement IS DISTINCT FROM 'live' THEN 'essai'
                                      WHEN v.recu_mineur IS NULL OR v.recu_devise IS NULL THEN 'somme_inconnue'
                                      WHEN v.recu_devise <> c.devise THEN 'devise' END AS refus) r
      -- Les conditions de la garantie de demande d'un paiement ordinaire (vt_paiement_confirme) : sans classe, demande envoyee.
      CROSS JOIN LATERAL (SELECT private.vt_en_classe(p_profil) IS NULL AND EXISTS (SELECT 1 FROM public.demandes_horaires_famille q
                                   WHERE q.eleve_id = p_profil AND q.etat = 'envoyee') AS sans_garantie) d
     WHERE EXISTS (SELECT 1 FROM public.commandes_recharge_allocations a WHERE a.commande_id = c.id AND a.profile_id = p_profil)
        OR (c.household_id = (SELECT p.household_id FROM public.profiles p WHERE p.id = p_profil)
            AND NOT EXISTS (SELECT 1 FROM public.commandes_recharge_allocations a WHERE a.commande_id = c.id))) x;
$f$;
SELECT pg_temp.remplacer('public.fiche_eleve_direction(uuid)',
$a$      'deja_paye', private.fac_deja_paye(p_eleve_id),$a$,
$b$      'deja_paye', private.fac_deja_paye(p_eleve_id),
      'a_verifier', private.pav_dossier(p_eleve_id, v_masque),  -- PAV$b$);
-- La page de resultat : presente seulement pour un paiement a verifier, en argent reel. Vide tant qu'il n'a pas
-- d'issue. Pendant une contestation : ce qui reste, sans date (l'acces est deja suspendu).
CREATE OR REPLACE FUNCTION private.pav_verification(p_commande uuid) RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT coalesce((SELECT pg_catalog.jsonb_build_object('verification', CASE WHEN e.j ->> 'issue' IS NOT NULL THEN e.j
             ELSE (SELECT pg_catalog.jsonb_object_agg(k.k, NULL) FROM pg_catalog.jsonb_object_keys(e.j) k(k)) END)
      FROM public.paiements_a_verifier v JOIN public.commandes_recharge c ON c.id = v.commande_id
      CROSS JOIN LATERAL (SELECT private.pav_etat(c.id, ARRAY(SELECT a.profile_id FROM public.commandes_recharge_allocations a
                                                               WHERE a.commande_id = c.id)) AS j) e
     WHERE c.id = p_commande AND c.environnement = 'live'), '{}'::jsonb);
$f$;
SELECT pg_temp.remplacer('public.recharge_suivre(uuid)', $a$  RETURN private.rch_suivi_json(p_commande);$a$,
$b$  RETURN private.rch_suivi_json(p_commande) || private.pav_verification(p_commande);  -- PAV$b$);

-- 3. Les listes : un eleve en verification est marque (lu en une fois), et la famille ne lit pas « a payer » pour lui.
SELECT pg_temp.remplacer('public.eleves_pour_paiement()', $a$'foyerId', x.household_id,$a$,
$b$'foyerId', x.household_id, 'aVerifier', x.id = ANY (v_verif),  -- PAV$b$);
SELECT pg_temp.remplacer('public.eleves_pour_paiement()', $a$  v_pol public.politiques_commerciales := private.fac_politique_au(private.fac_aujourdhui());
$a$, $b$  v_pol public.politiques_commerciales := private.fac_politique_au(private.fac_aujourdhui());
  v_verif uuid[] := ARRAY(SELECT DISTINCT a.profile_id FROM public.paiements_a_verifier v  -- PAV
                            JOIN public.commandes_recharge_allocations a ON a.commande_id = v.commande_id
                           WHERE v.clos_le IS NULL AND private.pav_ouvert(a.profile_id) IS NOT NULL);
$b$);
SELECT pg_temp.remplacer('private.bf1_finance_profil(uuid)', $a$  IF v_attente > 0 THEN$a$,
$b$  IF v_attente > 0 OR private.pav_ouvert(p_profil) IS NOT NULL THEN  -- PAV$b$);
REVOKE ALL ON FUNCTION private.pav_rappeler(date), private.pav_etat(uuid, uuid[]), private.pav_dossier(uuid, boolean),
  private.pav_verification(uuid) FROM public, anon, authenticated, service_role;
