-- PAIEMENT A VERIFIER 3/4 (25/12/2026) : qui est prevenu, et ce que la direction lit dans le dossier.
-- La famille : un avis quand la verification commence ou reprend, un quand elle se termine sans remboursement (un
-- remboursement a deja son avis). La direction : une alerte par paiement et par jour tant que ce n'est pas regle, qui mene
-- au dossier de l'enfant. La comptabilite, qui n'ouvre pas ce dossier : l'alerte du premier jour seulement, vers sa page.
-- Ni nom ni montant dans ces avis. Un paiement d'essai n'alerte pas.
-- Les avis partent de la table : un paiement d'abord refuse, puis encaisse pour une autre somme, previent aussi.
-- Deux evenements neufs, paiement_a_verifier et paiement_verifie : une application d'avant ne les connait pas et dit de
-- recharger la page, jamais « le solde est a jour ». Les textes du push et du courriel, et les ecrans, sont a mettre en ligne
-- avant cette migration.
-- Aucune donnee de personne ecrite. Un seul mot d'effacement : la contrainte des evenements est remplacee par la meme,
-- plus large. Rejouable : oui. A installer apres 20261226390225.
-- Must-pass : supabase/tests/scenarios_paiement_a_verifier.sql, scenarios_paiement_a_verifier_avis.sql.

-- Une ressource occupee plus de 5 secondes : tout s'arrete, rien n'est installe, on relance.
SET LOCAL lock_timeout = '5s';
DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.pav_ouvert(uuid)') IS NULL THEN
    RAISE EXCEPTION 'PAV : installer d''abord 20261226390225 (le blocage)';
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

-- 0. Les deux evenements : admis, par courriel et par push, au rayon des paiements.
DO $evenements$
DECLARE
  v_def text := (SELECT pg_catalog.pg_get_constraintdef(k.oid) FROM pg_catalog.pg_constraint k
                  WHERE k.conrelid = 'public.notifications'::pg_catalog.regclass AND k.conname = 'notifications_evenement_check');
BEGIN
  IF v_def IS NULL OR v_def !~ '^CHECK \(.*\)$' THEN
    RAISE EXCEPTION 'PAV : forme inattendue de la contrainte des evenements';
  ELSIF pg_catalog.strpos(v_def, '''paiement_a_verifier''') = 0 THEN
    EXECUTE pg_catalog.format('ALTER TABLE public.notifications DROP CONSTRAINT notifications_evenement_check, '
      'ADD CONSTRAINT notifications_evenement_check CHECK (%s OR %s) NOT VALID', pg_catalog.substr(v_def, 7),
      '(evenement IN (''paiement_a_verifier'', ''paiement_verifie''))');
    ALTER TABLE public.notifications VALIDATE CONSTRAINT notifications_evenement_check;
  END IF;
END
$evenements$;
INSERT INTO private.notification_courriel (evenement, portee, courriel) VALUES
  ('paiement_a_verifier', '*', true), ('paiement_verifie', '*', true) ON CONFLICT (evenement, portee) DO NOTHING;
INSERT INTO private.push_evenements (evenement, categorie) VALUES
  ('paiement_a_verifier', 'paiements'), ('paiement_verifie', 'paiements') ON CONFLICT (evenement) DO NOTHING;
SELECT pg_temp.remplacer('public.courriel_depuis_notification()',
$a$'paiement_echoue', 'remboursement_demande', 'remboursement_echec')$a$,
$b$'paiement_echoue', 'remboursement_demande', 'remboursement_echec',
                             'paiement_a_verifier', 'paiement_verifie')$b$);
-- Un « reglez le mois » d'avant n'est plus a faire.
SELECT pg_temp.remplacer('private.notifications_clore_gestes()',
$a$NEW.evenement IN ('paiement_recu', 'acces_retabli_paiement') THEN$a$,
$b$NEW.evenement IN ('paiement_recu', 'acces_retabli_paiement', 'paiement_a_verifier') THEN$b$);

-- A la direction qui peut ouvrir le dossier, et a la comptabilite si on le demande.
CREATE OR REPLACE FUNCTION private.pav_dire(p_commande uuid, p_evenement text, p_params jsonb, p_cle text, p_comptable boolean)
RETURNS void LANGUAGE sql SECURITY DEFINER SET search_path = '' AS $f$
  SELECT private.push1_ajouter(p.id, p_evenement, p_params || pg_catalog.jsonb_build_object('commande_id', c.id,
             'portee', CASE WHEN p.role = 'admin' THEN 'direction' ELSE 'comptable' END),
           CASE WHEN p.role = 'accountant' THEN '/comptable/tresorerie/paiements-familles'
                ELSE coalesce((SELECT '/admin/eleves/' || a.profile_id::text FROM public.commandes_recharge_allocations a
                                WHERE a.commande_id = c.id ORDER BY a.rang LIMIT 1),
                              '/admin/familles/' || c.household_id::text) END, p_cle)
    FROM public.commandes_recharge c CROSS JOIN public.profiles p
   WHERE c.id = p_commande AND p.account_status = 'active' AND p.deleted_at IS NULL
     AND (p.access_until IS NULL OR p.access_until > pg_catalog.now())
     AND (p.role = 'admin' AND private.ge_equipe_a_capacite(p.id, 'eleves.voir') OR p.role = 'accountant' AND p_comptable);
$f$;

-- 1. L'alerte. Au plus une par paiement et par jour ; un cas qui se rouvre previent tout de suite.
CREATE OR REPLACE FUNCTION private.pav_alerter(p_maintenant timestamptz DEFAULT pg_catalog.now(), p_commande uuid DEFAULT NULL)
RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  r record;
  v_cle text;
  v_n integer := 0;
BEGIN
  FOR r IN SELECT v.commande_id, v.clos_le IS NOT NULL AS double, private.pav_exces(v) > 0 AS sur,
                  coalesce(':' || pg_catalog.to_char(v.rouvert_le, 'YYYYMMDDHH24MISSUS'), '') AS suite
             FROM public.paiements_a_verifier v JOIN public.commandes_recharge c ON c.id = v.commande_id
            WHERE c.environnement = 'live' AND (p_commande IS NULL OR v.commande_id = p_commande)
              AND (v.clos_le IS NULL OR private.pav_exces(v) > 0 OR private.pav_double_possible(v) > 0)
            ORDER BY v.vu_le, v.commande_id LOOP
    v_cle := 'pav:' || r.commande_id::text || ':' || CASE WHEN r.double THEN 'double:' ELSE '' END;
    CONTINUE WHEN EXISTS (SELECT 1 FROM public.alertes_direction_envoyees e
                           WHERE e.cle LIKE v_cle || '2%' || r.suite AND e.cree_le > p_maintenant - interval '23 hours');
    v_cle := v_cle || pg_catalog.to_char(p_maintenant AT TIME ZONE 'UTC', 'YYYY-MM-DD') || r.suite;
    INSERT INTO public.alertes_direction_envoyees (cle, evenement, cree_le)
    VALUES (v_cle, 'application_souci', p_maintenant) ON CONFLICT (cle) DO NOTHING;
    CONTINUE WHEN NOT FOUND;
    PERFORM private.pav_dire(r.commande_id, 'application_souci', pg_catalog.jsonb_build_object('sujet',
        CASE WHEN NOT r.double THEN 'paiement_a_verifier' WHEN r.sur THEN 'paiement_rendu_et_compte'
             ELSE 'paiement_rendu_peut_etre_compte' END), v_cle, p_commande IS NOT NULL);
    v_n := v_n + 1;
  END LOOP;
  RETURN v_n;
END;
$f$;

-- 2. Les avis a la famille et l'alerte du jour meme.
CREATE OR REPLACE FUNCTION private.pav_prevenir() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  v_avis text := CASE WHEN TG_OP = 'INSERT' THEN 'paiement_a_verifier'
                      WHEN OLD.clos_le IS NOT NULL AND NEW.clos_le IS NULL THEN 'paiement_a_verifier'  -- rouvert
                      WHEN OLD.clos_le IS NULL AND NEW.clos_le IS NOT NULL AND NEW.clos_comment <> 'rendu' THEN 'paiement_verifie' END;
BEGIN
  IF TG_OP = 'INSERT' THEN  -- « votre paiement n'a pas abouti », dit avant l'encaissement, n'est plus a traiter
    UPDATE public.notifications SET geste_fait_le = pg_catalog.now()
     WHERE evenement = 'paiement_echoue' AND params ->> 'commande_id' = NEW.commande_id::text AND geste_fait_le IS NULL;
  END IF;
  IF v_avis IS NOT NULL THEN
    INSERT INTO public.notifications (destinataire, foyer_id, evenement, params, destination)
    SELECT d.destinataire, c.household_id, v_avis,
           pg_catalog.jsonb_build_object('portee', 'foyer', 'commande_id', c.id), '/tuteur/foyer/recharge'
      FROM public.commandes_recharge c
      CROSS JOIN LATERAL (SELECT f.destinataire FROM public.commandes_recharge_allocations a
                            CROSS JOIN LATERAL private.fac_destinataires_paiement(a.profile_id) f WHERE a.commande_id = c.id
                          UNION SELECT c.titulaire) d
     WHERE c.id = NEW.commande_id AND d.destinataire IS NOT NULL;
  END IF;
  PERFORM private.pav_alerter(pg_catalog.now(), NEW.commande_id);
  RETURN NULL;
EXCEPTION WHEN OTHERS THEN  -- le paiement est note quoi qu'il arrive ; l'alerte repart a l'heure suivante
  PERFORM private.push1_journaliser('paiement_a_verifier', NEW.commande_id::text, SQLSTATE);
  RETURN NULL;
END;
$f$;
CREATE OR REPLACE TRIGGER pav_prevenir AFTER INSERT OR UPDATE ON public.paiements_a_verifier
  FOR EACH ROW EXECUTE FUNCTION private.pav_prevenir();
-- « Un paiement a echoue » n'est plus dit pour un paiement encaisse.
SELECT pg_temp.remplacer('private.push1_depuis_commande()',
$a$    IF NEW.etat = 'failed' AND OLD.etat IS DISTINCT FROM 'failed' THEN$a$,
$b$    IF NEW.etat = 'failed' AND OLD.etat IS DISTINCT FROM 'failed'
       AND NEW.motif IS DISTINCT FROM 'montant_incoherent' THEN  -- PAV$b$);

-- 3. Chaque heure : l'alerte du jour ; le compteur general ne redit pas ces paiements.
SELECT pg_temp.remplacer('private.sante_passer(timestamptz)',
$a$  RETURN v_n;$a$,
$b$  PERFORM private.pav_alerter(p_maintenant);  -- PAV
  RETURN v_n;$b$);
SELECT pg_temp.remplacer('private.sante_constats(timestamptz)',
$a$     AND w.type <> 'checkout.session.expired'$a$,
$b$     AND w.type <> 'checkout.session.expired'
     AND NOT EXISTS (SELECT 1 FROM public.paiements_a_verifier v  -- PAV
                      WHERE v.commande_id = w.commande_id AND w.issue = 'montant_incoherent')$b$);

-- 4. Le dossier de l'enfant : ce qui est demande, recu, rendu, compte, ce qui reste, et qui a clos, quand, comment.
CREATE OR REPLACE FUNCTION private.pav_dossier(p_profil uuid, p_masque boolean) RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT coalesce(pg_catalog.jsonb_agg(x.j ORDER BY x.ouvert DESC, x.vu_le DESC), '[]'::jsonb) FROM (
    SELECT v.clos_le IS NULL AS ouvert, v.vu_le, pg_catalog.jsonb_build_object(
             'commande_id', c.id, 'reference', c.reference, 'depuis', v.vu_le, 'essai', c.environnement IS DISTINCT FROM 'live',
             'demande_mineur', c.total_mineur, 'devise', c.devise,
             'recu_mineur', v.recu_mineur, 'recu_devise', v.recu_devise,
             'rendu_mineur', v.rendu_mineur, 'compte_mineur', v.compte_mineur,
             'reste_mineur', CASE WHEN v.recu_mineur IS NOT NULL THEN greatest(private.pav_reste(v), 0) END,
             'double_mineur', private.pav_exces(v),
             'double_possible_mineur', private.pav_double_possible(v), 'rouvert_le', v.rouvert_le,
             'contestation', (SELECT pg_catalog.jsonb_build_object('statut', l.statut, 'montant_mineur', l.montant_mineur,
                                'devise', l.devise, 'ouvert_le', l.ouvert_le, 'clos_le', l.clos_le)
                                FROM public.litiges_paiement l WHERE l.commande_id = c.id ORDER BY l.ouvert_le DESC, l.id LIMIT 1),
             'clos_le', v.clos_le, 'clos_comment', v.clos_comment,
             'clos_par', CASE WHEN NOT p_masque THEN (SELECT nullif(pg_catalog.concat_ws(' ', p.first_name, p.last_name), '')
                                                        FROM public.profiles p WHERE p.id = v.clos_par) END,
             'clos_motif', v.clos_motif) AS j
      FROM public.paiements_a_verifier v JOIN public.commandes_recharge c ON c.id = v.commande_id
     WHERE EXISTS (SELECT 1 FROM public.commandes_recharge_allocations a WHERE a.commande_id = c.id AND a.profile_id = p_profil)
        OR (c.household_id = (SELECT p.household_id FROM public.profiles p WHERE p.id = p_profil)
            AND NOT EXISTS (SELECT 1 FROM public.commandes_recharge_allocations a WHERE a.commande_id = c.id))) x;
$f$;
SELECT pg_temp.remplacer('public.fiche_eleve_direction(uuid)',
$a$      'deja_paye', private.fac_deja_paye(p_eleve_id),$a$,
$b$      'deja_paye', private.fac_deja_paye(p_eleve_id),
      'a_verifier', private.pav_dossier(p_eleve_id, v_masque),  -- PAV$b$);
REVOKE ALL ON FUNCTION private.pav_dire(uuid, text, jsonb, text, boolean), private.pav_alerter(timestamptz, uuid),
  private.pav_prevenir(), private.pav_dossier(uuid, boolean)
  FROM public, anon, authenticated, service_role;
