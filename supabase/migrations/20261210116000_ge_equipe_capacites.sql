-- GE-EQUIPE 1/3 (V1-S-EQUIPE, 29/11/2026) : les capacites des collaborateurs.
-- Source : docs/current/GESTION-ELEVES/CONTRAT-V1.md 3.5 (qui prevaut), 1.2 a 1.10 et 2.2 ; DECISIONS C5.
--
-- Ce que fait ce fichier (additif) :
--   1. la liste des evenements de `notifications` gagne quatre mots (`capacites_changees`, `dossier_attribue`,
--      `fuite_signalee`, `depart_enregistre_equipe`) : lue dans la contrainte EN PLACE, jamais recopiee, donc
--      sans danger si un autre lot l'a deja allongee ;
--   2. la table `private.invitations_capacites` et son declencheur : les capacites prevues a l'invitation sont
--      posees quand l'associe s'inscrit, SANS toucher `inscrire_associe_invite` (qui reste celle de #727) ;
--   3. des aides privees (capacites effectives d'une personne, validite d'un collaborateur, ecriture d'une decision) ;
--   4. sept fonctions publiques : catalogue_capacites, lister_collaborateurs, lire_collaborateur,
--      inviter_collaborateur, donner_capacite, retirer_capacite, regler_capacites ;
--   5. leurs lignes dans `private.gestes_catalogue`.
-- `inviter_collaborateur` appelle `public.inviter_associe` TELLE QUELLE (version de 20261210110000, PR #727) ;
-- elle n'est ni reecrite ni dupliquee ici.
--
-- DEUX MOTS D'EFFACEMENT DANS CE FICHIER, tous deux la reecriture d'un CHECK (seule exception admise,
-- supabase/CLAUDE.md) : `notifications_evenement_check` (section 1, memes valeurs plus quatre) et
-- `notifications_destination_check` (section 1 bis, memes destinations plus trois).
-- Aucune donnee n'est supprimee. Sans BEGIN ni COMMIT de premier niveau.

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.ge_ouvrir(text,uuid,jsonb,text,boolean)') IS NULL
     OR pg_catalog.to_regclass('private.capacites_catalogue') IS NULL
     OR pg_catalog.to_regclass('private.capacites_accordees') IS NULL
     OR pg_catalog.to_regclass('private.gestes_catalogue') IS NULL
     OR pg_catalog.to_regclass('private.foyer_responsables') IS NULL THEN
    RAISE EXCEPTION 'GE-EQUIPE : installer d''abord le socle 20261210115000_ge_socle.sql';
  END IF;
  IF pg_catalog.to_regclass('public.invitations_associe') IS NULL THEN
    RAISE EXCEPTION 'GE-EQUIPE : installer d''abord 20261129780000_be2a2_associe.sql';
  END IF;
  IF pg_catalog.to_regprocedure('app_private.enfiler_invitation_associe(uuid)') IS NULL THEN
    RAISE EXCEPTION 'GE-EQUIPE : installer d''abord 20261210110000_equipe_invitation_associe.sql (PR #727)';
  END IF;
  IF pg_catalog.to_regclass('private.invitations_capacites') IS NOT NULL THEN
    RAISE EXCEPTION 'GE-EQUIPE : deja installe';
  END IF;
END
$preflight$;

-- ============================================================
-- 1. Les evenements des notifications : quatre mots de plus, jamais un de moins
-- ============================================================
DO $evenements$
DECLARE
  v_def text;
  v_en_place text[];
  v_mine constant text[] := ARRAY['capacites_changees', 'dossier_attribue', 'fuite_signalee',
                                  'depart_enregistre_equipe'];
  v_nouvelle text[];
BEGIN
  SELECT pg_catalog.pg_get_constraintdef(c.oid) INTO v_def
    FROM pg_catalog.pg_constraint c
   WHERE c.conrelid = 'public.notifications'::regclass AND c.conname = 'notifications_evenement_check';
  IF v_def IS NULL THEN
    RAISE EXCEPTION 'GE-EQUIPE : la contrainte notifications_evenement_check est absente';
  END IF;
  -- Les valeurs en place : ARRAY['x'::text, ...] ou '{x,y}'::text[], selon le fichier qui a pose la contrainte.
  SELECT pg_catalog.array_agg(m[1] ORDER BY ord) INTO v_en_place
    FROM pg_catalog.regexp_matches(v_def, '''([a-z_]+)''::text', 'g') WITH ORDINALITY AS r(m, ord);
  IF v_en_place IS NULL THEN
    SELECT pg_catalog.string_to_array(m[1], ',') INTO v_en_place
      FROM pg_catalog.regexp_matches(v_def, '''\{([a-z_,]+)\}''::text\[\]') AS r(m);
  END IF;
  IF v_en_place IS NULL OR pg_catalog.cardinality(v_en_place) < 10 OR NOT ('demande_recue' = ANY (v_en_place)) THEN
    RAISE EXCEPTION 'GE-EQUIPE : liste des evenements illisible dans %', v_def;
  END IF;
  v_nouvelle := v_en_place || ARRAY(SELECT e FROM pg_catalog.unnest(v_mine) AS e WHERE NOT (e = ANY (v_en_place)));
  IF pg_catalog.cardinality(v_nouvelle) = pg_catalog.cardinality(v_en_place) THEN
    RAISE NOTICE 'GE-EQUIPE : les quatre evenements sont deja dans la contrainte, rien ne change';
    RETURN;
  END IF;
  ALTER TABLE public.notifications DROP CONSTRAINT notifications_evenement_check;
  EXECUTE pg_catalog.format(
    'ALTER TABLE public.notifications ADD CONSTRAINT notifications_evenement_check CHECK (evenement IN (%s))',
    (SELECT pg_catalog.string_agg(pg_catalog.quote_literal(e), ', ' ORDER BY ord)
       FROM pg_catalog.unnest(v_nouvelle) WITH ORDINALITY AS u(e, ord)));
  SELECT pg_catalog.pg_get_constraintdef(c.oid) INTO v_def
    FROM pg_catalog.pg_constraint c
   WHERE c.conrelid = 'public.notifications'::regclass AND c.conname = 'notifications_evenement_check';
  IF v_def IS NULL
     OR EXISTS (SELECT 1 FROM pg_catalog.unnest(v_nouvelle) AS e WHERE v_def NOT LIKE '%''' || e || '''%') THEN
    RAISE EXCEPTION 'GE-EQUIPE : la contrainte n''est pas celle attendue : %', v_def;
  END IF;
END
$evenements$;

-- 1 bis. Les destinations des notifications : `/admin`, `/admin/equipe/signalements-contact` et
-- `/admin/familles/<foyer>` (contrat 1.8) ne sont pas dans notifications_destination_check (chemins fixes). La
-- contrainte en place est lue puis ELARGIE de trois alternatives ; aucune destination existante n'est retiree.
DO $destinations$
DECLARE
  v_def text;
BEGIN
  SELECT pg_catalog.pg_get_constraintdef(c.oid) INTO v_def
    FROM pg_catalog.pg_constraint c
   WHERE c.conrelid = 'public.notifications'::regclass AND c.conname = 'notifications_destination_check';
  IF v_def IS NULL OR v_def NOT LIKE 'CHECK (%)' OR v_def LIKE '%NOT VALID' THEN
    RAISE EXCEPTION 'GE-EQUIPE : notifications_destination_check illisible ou absente : %', v_def;
  END IF;
  IF pg_catalog.strpos(v_def, '/admin/familles/') > 0 THEN
    RAISE NOTICE 'GE-EQUIPE : destinations deja elargies, rien ne change';
    RETURN;
  END IF;
  ALTER TABLE public.notifications DROP CONSTRAINT notifications_destination_check;
  EXECUTE pg_catalog.format('ALTER TABLE public.notifications ADD CONSTRAINT notifications_destination_check %s',
    pg_catalog.left(v_def, pg_catalog.length(v_def) - 1)
    || ' OR (destination = ''/admin''::text) OR (destination = ''/admin/equipe/signalements-contact''::text)'
    || ' OR (destination ~ ''^/admin/familles/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$''::text))');
  SELECT pg_catalog.pg_get_constraintdef(c.oid) INTO v_def
    FROM pg_catalog.pg_constraint c
   WHERE c.conrelid = 'public.notifications'::regclass AND c.conname = 'notifications_destination_check';
  IF v_def IS NULL OR pg_catalog.strpos(v_def, '/admin/familles/') = 0 OR pg_catalog.strpos(v_def, '/tuteur/demandes') = 0 THEN
    RAISE EXCEPTION 'GE-EQUIPE : la contrainte des destinations n''est pas celle attendue : %', v_def;
  END IF;
END
$destinations$;

-- ============================================================
-- 2. Les capacites prevues a l'invitation, posees a l'inscription de l'associe
-- ============================================================
CREATE TABLE private.invitations_capacites (
  invitation_id uuid PRIMARY KEY REFERENCES public.invitations_associe (id),
  capacites text[],                                  -- NULL = les valeurs par defaut du catalogue
  decide_par uuid NOT NULL REFERENCES public.profiles (id),
  motif text NOT NULL CHECK (pg_catalog.length(pg_catalog.btrim(motif)) BETWEEN 3 AND 500),
  cree_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp()
);
ALTER TABLE private.invitations_capacites ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.invitations_capacites FROM PUBLIC, anon, authenticated, service_role, agent_ro;

-- Declencheur : l'invitation devient « utilisee » (inscrire_associe_invite pose utilisee_par APRES avoir cree le
-- profil). Les capacites prevues deviennent des lignes `accordee` ; les capacites par defaut absentes de la liste
-- deviennent des lignes `retiree`. Une liste NULL ne pose rien (valeurs par defaut). Une erreur ici annule
-- l'inscription (fermeture par defaut : jamais un associe plus large que prevu).
CREATE FUNCTION private.ge_equipe_invitation_appliquer()
RETURNS trigger
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_c private.invitations_capacites;
  v_acc integer;
  v_ret integer;
BEGIN
  SELECT c.* INTO v_c FROM private.invitations_capacites c WHERE c.invitation_id = NEW.id;
  IF NOT FOUND OR v_c.capacites IS NULL THEN
    RETURN NULL;
  END IF;
  INSERT INTO private.capacites_accordees (profile_id, capacite, effet, decide_par, motif, cle)
  SELECT NEW.utilisee_par, k.code, 'accordee', v_c.decide_par, v_c.motif, pg_catalog.gen_random_uuid()
    FROM private.capacites_catalogue k
   WHERE k.code = ANY (v_c.capacites) AND k.delegable
  ON CONFLICT DO NOTHING;
  GET DIAGNOSTICS v_acc = ROW_COUNT;
  INSERT INTO private.capacites_accordees (profile_id, capacite, effet, decide_par, motif, cle)
  SELECT NEW.utilisee_par, k.code, 'retiree', v_c.decide_par, v_c.motif, pg_catalog.gen_random_uuid()
    FROM private.capacites_catalogue k
   WHERE k.defaut_collaborateur AND k.delegable AND NOT (k.code = ANY (v_c.capacites))
  ON CONFLICT DO NOTHING;
  GET DIAGNOSTICS v_ret = ROW_COUNT;
  INSERT INTO private.ge_journal (geste, acteur_id, cible_type, cible_id, issue, code, motif, details)
  VALUES ('inviter_collaborateur', v_c.decide_par, 'collaborateur', NEW.utilisee_par, 'fait', 'capacites_posees',
          v_c.motif, pg_catalog.jsonb_build_object('accordees', v_acc, 'retirees', v_ret));
  RETURN NULL;
END;
$function$;

CREATE TRIGGER ge_equipe_invitation_capacites
  AFTER UPDATE OF utilisee_par ON public.invitations_associe
  FOR EACH ROW
  WHEN (OLD.utilisee_par IS NULL AND NEW.utilisee_par IS NOT NULL)
  EXECUTE FUNCTION private.ge_equipe_invitation_appliquer();

-- ============================================================
-- 3. Aides privees (aucun EXECUTE pour les roles de l'API)
-- ============================================================

-- Une personne de l'equipe a qui des capacites peuvent etre donnees ou retirees : associe, enseignant ou comptable,
-- compte valide, jamais un compte officiel (Praxis).
CREATE FUNCTION private.ge_equipe_collaborateur_valide(p_profil uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM public.profiles p
     WHERE p.id = p_profil
       AND p.role IN ('associe', 'teacher', 'accountant')
       AND p.deleted_at IS NULL
       AND p.account_status IN ('active', 'provisional_active')
       AND (p.access_until IS NULL OR p.access_until > pg_catalog.now())
       AND NOT EXISTS (SELECT 1 FROM private.comptes_officiels o WHERE o.profile_id = p.id));
$function$;

-- « Prenom N. » d'une personne (pour deja_decide et les historiques).
CREATE FUNCTION private.ge_equipe_prenom(p_profil uuid)
RETURNS text
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT pg_catalog.btrim(coalesce(p.first_name, '') || ' '
           || coalesce(pg_catalog.left(pg_catalog.btrim(p.last_name), 1) || '.', ''))
    FROM public.profiles p WHERE p.id = p_profil;
$function$;

-- Les capacites effectives d'une personne, une ligne par capacite du catalogue (meme regle que
-- private.a_capacite, pour une personne quelconque et non pour l'appelant).
CREATE FUNCTION private.ge_equipe_capacites_de(p_profil uuid)
RETURNS TABLE (code text, rubrique text, ordre smallint, disponible boolean, effective boolean, source text,
               decide_par uuid, le timestamptz, motif text)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT c.code, c.rubrique, c.ordre, c.disponible,
         CASE WHEN p.role = 'admin' THEN true
              WHEN NOT c.delegable THEN false
              WHEN g.id IS NOT NULL THEN g.effet = 'accordee'
              ELSE (p.role = 'associe' AND c.defaut_collaborateur) END,
         CASE WHEN g.id IS NOT NULL THEN g.effet ELSE 'defaut' END,
         g.decide_par, g.cree_le, g.motif
    FROM private.capacites_catalogue c
    JOIN public.profiles p ON p.id = p_profil
    LEFT JOIN private.capacites_accordees g
           ON g.profile_id = p_profil AND g.capacite = c.code AND g.close_le IS NULL;
$function$;

-- Une personne (quelconque) a-t-elle cette capacite, compte valide compris ? Sert au routage et a l'attribution.
CREATE FUNCTION private.ge_equipe_a_capacite(p_profil uuid, p_capacite text)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce((
    SELECT k.effective
      FROM private.ge_equipe_capacites_de(p_profil) k
      JOIN public.profiles p ON p.id = p_profil
     WHERE k.code = p_capacite
       AND p.role IN ('admin', 'associe', 'teacher', 'accountant')
       AND p.deleted_at IS NULL
       AND p.account_status IN ('active', 'provisional_active')
       AND (p.access_until IS NULL OR p.access_until > pg_catalog.now())
       AND NOT EXISTS (SELECT 1 FROM private.comptes_officiels o WHERE o.profile_id = p.id)), false);
$function$;

-- Le refus d'une capacite : code ou NULL. Meme regle pour donner, retirer et regler.
CREATE FUNCTION private.ge_equipe_capacite_refus(p_capacite text)
RETURNS text
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT CASE WHEN c.code IS NULL THEN 'capacite_inconnue'
              WHEN NOT c.delegable THEN 'capacite_non_delegable'
              WHEN NOT c.disponible THEN 'capacite_indisponible'
              ELSE NULL END
    FROM (SELECT p_capacite AS code) q
    LEFT JOIN private.capacites_catalogue c ON c.code = q.code;
$function$;

-- Ecrit une decision (la ligne active est close, une nouvelle est inseree). Rend vrai si quelque chose a change,
-- faux si l'etat voulu etait deja l'etat effectif (rien n'est ecrit).
CREATE FUNCTION private.ge_equipe_poser(
  p_profil uuid, p_capacite text, p_effet text, p_acteur uuid, p_motif text, p_cle uuid)
RETURNS boolean
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_eff boolean;
BEGIN
  SELECT k.effective INTO v_eff FROM private.ge_equipe_capacites_de(p_profil) k WHERE k.code = p_capacite;
  IF v_eff IS NOT DISTINCT FROM (p_effet = 'accordee') THEN
    RETURN false;
  END IF;
  UPDATE private.capacites_accordees g
     SET close_le = pg_catalog.clock_timestamp()
   WHERE g.profile_id = p_profil AND g.capacite = p_capacite AND g.close_le IS NULL;
  INSERT INTO private.capacites_accordees (profile_id, capacite, effet, decide_par, motif, cle)
  VALUES (p_profil, p_capacite, p_effet, p_acteur, pg_catalog.btrim(p_motif), p_cle);
  RETURN true;
END;
$function$;

-- Le verrou de la personne dont on change les capacites : un seul changement a la fois (le meme que celui de
-- private.ge_verrouiller, pour le type « collaborateur » que ce dernier ne connait pas).
CREATE FUNCTION private.ge_equipe_verrouiller(p_profil uuid)
RETURNS void
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('ge:collaborateur:' || p_profil::text, 0));
  PERFORM 1 FROM public.profiles p WHERE p.id = p_profil FOR UPDATE;
END;
$function$;

-- ============================================================
-- 4. Les lectures et les gestes (public)
-- ============================================================

-- 4.1 Le catalogue, par rubrique (les libelles sont des cles de traduction cote ecran).
CREATE FUNCTION public.catalogue_capacites()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  PERFORM private.exiger_capacite('equipe.voir');
  RETURN coalesce((
    SELECT pg_catalog.jsonb_agg(r.obj ORDER BY r.rang)
      FROM (
        SELECT q.rang,
               pg_catalog.jsonb_build_object(
                 'rubrique', q.rubrique, 'ordre', q.rang,
                 'capacites', (
                   SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                            'code', c.code, 'ordre', c.ordre, 'defaut', c.defaut_collaborateur,
                            'delegable', c.delegable, 'copieSuperAdmin', c.copie_super_admin,
                            'disponible', c.disponible,
                            'gestes', coalesce((
                              SELECT pg_catalog.jsonb_agg(g.nom ORDER BY g.nom)
                                FROM private.gestes_catalogue g
                               WHERE g.capacite = c.code
                                  OR (c.code = 'equipe.attribuer_dossiers' AND g.nom = 'attribuer_dossier')),
                              '[]'::pg_catalog.jsonb)) ORDER BY c.ordre)
                     FROM private.capacites_catalogue c WHERE c.rubrique = q.rubrique)) AS obj
          FROM (SELECT DISTINCT k.rubrique,
                       CASE k.rubrique WHEN 'inscriptions' THEN 1 WHEN 'eleves' THEN 2 WHEN 'classes' THEN 3
                         WHEN 'evaluation' THEN 4 WHEN 'argent' THEN 5 WHEN 'messages' THEN 6
                         WHEN 'equipe' THEN 7 WHEN 'comptes' THEN 8 ELSE 9 END AS rang
                  FROM private.capacites_catalogue k) q) r),
    '[]'::pg_catalog.jsonb);
END;
$function$;

-- 4.2 La liste : les associes, les enseignants et comptables qui portent au moins une capacite accordee, et les
-- invitations en cours. Jamais un compte officiel. `capacites` = capacites effectives et disponibles.
CREATE FUNCTION public.lister_collaborateurs()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_col jsonb;
  v_inv jsonb;
BEGIN
  PERFORM private.exiger_capacite('equipe.voir');
  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
           'id', p.id, 'prenom', p.first_name, 'nom', p.last_name, 'role', p.role::text,
           'genre', p.gender::text, 'compte', p.account_status::text,
           'capacites', (SELECT pg_catalog.count(*) FROM private.ge_equipe_capacites_de(p.id) k
                          WHERE k.effective AND k.disponible),
           'dossiers', (SELECT pg_catalog.count(*) FROM private.foyer_responsables f
                         WHERE f.responsable_id = p.id AND f.clos_le IS NULL),
           'missions', (SELECT pg_catalog.count(*) FROM private.mission_attributions m
                         WHERE m.profile_id = p.id AND m.retiree_le IS NULL
                           AND (m.fin IS NULL OR m.fin > pg_catalog.now())),
           'depuisLe', p.created_at)
         ORDER BY p.last_name, p.first_name, p.id), '[]'::pg_catalog.jsonb)
    INTO v_col
    FROM public.profiles p
   WHERE p.deleted_at IS NULL
     AND NOT EXISTS (SELECT 1 FROM private.comptes_officiels o WHERE o.profile_id = p.id)
     AND (p.role = 'associe'
          OR (p.role IN ('teacher', 'accountant')
              AND EXISTS (SELECT 1 FROM private.capacites_accordees g
                           WHERE g.profile_id = p.id AND g.effet = 'accordee' AND g.close_le IS NULL)));
  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
           'id', i.id, 'nom', i.nom, 'courriel', i.email, 'expireLe', i.expire_le,
           'capacitesPrevues', coalesce(
             pg_catalog.to_jsonb(c.capacites),
             (SELECT pg_catalog.to_jsonb(pg_catalog.array_agg(k.code ORDER BY k.rubrique, k.ordre))
                FROM private.capacites_catalogue k WHERE k.defaut_collaborateur AND k.delegable)))
         ORDER BY i.cree_le DESC, i.id), '[]'::pg_catalog.jsonb)
    INTO v_inv
    FROM public.invitations_associe i
    LEFT JOIN private.invitations_capacites c ON c.invitation_id = i.id
   WHERE i.utilisee_le IS NULL AND i.revoquee_le IS NULL AND i.expire_le > pg_catalog.now();
  RETURN pg_catalog.jsonb_build_object('collaborateurs', v_col, 'invitations', v_inv);
END;
$function$;

-- 4.3 Un collaborateur : l'en-tete, TOUTES les capacites du catalogue avec leur source, 20 dossiers, 20 decisions.
CREATE FUNCTION public.lire_collaborateur(p_profil uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_p public.profiles;
BEGIN
  PERFORM private.exiger_capacite('equipe.voir');
  SELECT p.* INTO v_p FROM public.profiles p
   WHERE p.id = p_profil AND p.deleted_at IS NULL AND p.role IN ('associe', 'teacher', 'accountant')
     AND NOT EXISTS (SELECT 1 FROM private.comptes_officiels o WHERE o.profile_id = p.id);
  IF NOT FOUND THEN
    RETURN private.ge_reponse(false, 'introuvable', pg_catalog.jsonb_build_object('cible', 'collaborateur'),
                              '{}'::pg_catalog.jsonb);
  END IF;
  RETURN pg_catalog.jsonb_build_object(
    'id', v_p.id, 'prenom', v_p.first_name, 'nom', v_p.last_name, 'role', v_p.role::text,
    'genre', v_p.gender::text, 'compte', v_p.account_status::text,
    'capacites', (
      SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
               'code', k.code, 'rubrique', k.rubrique, 'ordre', k.ordre, 'disponible', k.disponible,
               'effective', k.effective, 'source', k.source,
               'decidePar', private.ge_equipe_prenom(k.decide_par), 'le', k.le, 'motif', k.motif)
             ORDER BY k.rubrique, k.ordre)
        FROM private.ge_equipe_capacites_de(p_profil) k),
    'dossiers', coalesce((
      SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
               'foyer', d.foyer_id, 'attribueLe', d.attribue_le) ORDER BY d.attribue_le DESC, d.foyer_id)
        FROM (SELECT f.foyer_id, f.attribue_le FROM private.foyer_responsables f
               WHERE f.responsable_id = p_profil AND f.clos_le IS NULL
               ORDER BY f.attribue_le DESC, f.foyer_id LIMIT 20) d), '[]'::pg_catalog.jsonb),
    'historique', coalesce((
      SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
               'code', h.capacite, 'effet', h.effet, 'decidePar', private.ge_equipe_prenom(h.decide_par),
               'le', h.cree_le, 'motif', h.motif) ORDER BY h.cree_le DESC, h.id DESC)
        FROM (SELECT g.* FROM private.capacites_accordees g WHERE g.profile_id = p_profil
               ORDER BY g.cree_le DESC, g.id DESC LIMIT 20) h), '[]'::pg_catalog.jsonb));
END;
$function$;

-- 4.4 Inviter un collaborateur : inviter_associe (version corrigee) puis les capacites prevues.
CREATE FUNCTION public.inviter_collaborateur(
  p_courriel text, p_nom text, p_capacites text[], p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_courriel text := pg_catalog.lower(pg_catalog.btrim(coalesce(p_courriel, '')));
  v_nom text := nullif(pg_catalog.btrim(coalesce(p_nom, '')), '');
  v_caps text[];
  v_o jsonb;
  v_acteur uuid;
  v_c text;
  v_refus text;
  v_r jsonb;
  v_inv uuid;
BEGIN
  SELECT pg_catalog.array_agg(DISTINCT x ORDER BY x) INTO v_caps FROM pg_catalog.unnest(p_capacites) AS x;
  v_o := private.ge_ouvrir('inviter_collaborateur', p_cle,
           pg_catalog.jsonb_build_object('courriel', v_courriel, 'nom', v_nom,
                                         'capacites', pg_catalog.to_jsonb(v_caps)),
           p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  v_acteur := (v_o ->> 'acteur')::uuid;

  IF coalesce(public.app_aal(), '') <> 'aal2' THEN
    RETURN private.ge_refuser('inviter_collaborateur', v_o, 'double_verification_requise',
                              '{}'::pg_catalog.jsonb, 'collaborateur', NULL);
  END IF;
  IF v_caps IS NOT NULL THEN
    FOREACH v_c IN ARRAY v_caps LOOP
      v_refus := private.ge_equipe_capacite_refus(v_c);
      -- Une capacite reservee (indisponible) est tolere a l'invitation : aucun geste ne la lit encore.
      IF v_refus IN ('capacite_inconnue', 'capacite_non_delegable') THEN
        RETURN private.ge_refuser('inviter_collaborateur', v_o, v_refus,
                                  pg_catalog.jsonb_build_object('capacite', v_c), 'collaborateur', NULL);
      END IF;
    END LOOP;
  END IF;

  BEGIN
    v_r := public.inviter_associe(v_courriel, v_nom, p_cle);
  EXCEPTION WHEN insufficient_privilege THEN
    -- inviter_associe reste reservee au role administrateur : un collaborateur qui a `equipe.inviter` ne peut pas
    -- encore inviter (a dire a la direction : voir le rapport du lot).
    RETURN private.ge_refuser('inviter_collaborateur', v_o, 'etat_incompatible',
                              pg_catalog.jsonb_build_object('etat', 'invitation_reservee_super_admin'),
                              'collaborateur', NULL);
  END;
  IF v_r ->> 'statut' IS DISTINCT FROM 'creee' THEN
    RETURN private.ge_refuser('inviter_collaborateur', v_o,
      CASE v_r ->> 'statut' WHEN 'email_invalide' THEN 'courriel_invalide'
                            WHEN 'compte_existant' THEN 'compte_existant'
                            WHEN 'deja_invite' THEN 'deja_invite'
                            ELSE 'etat_incompatible' END,
      CASE WHEN v_r ->> 'statut' = 'deja_invite'
           THEN pg_catalog.jsonb_build_object('expireLe', v_r #>> '{invitation,expire_le}')
           WHEN v_r ->> 'statut' IN ('email_invalide', 'compte_existant') THEN '{}'::pg_catalog.jsonb
           ELSE pg_catalog.jsonb_build_object('etat', coalesce(v_r ->> 'statut', 'inconnu')) END,
      'collaborateur', NULL);
  END IF;

  v_inv := (v_r #>> '{invitation,id}')::uuid;
  INSERT INTO private.invitations_capacites (invitation_id, capacites, decide_par, motif)
  VALUES (v_inv, v_caps, v_acteur, pg_catalog.btrim(p_motif))
  ON CONFLICT (invitation_id) DO NOTHING;

  RETURN private.ge_conclure('inviter_collaborateur', p_cle, v_o, 'fait', '{}'::pg_catalog.jsonb,
    pg_catalog.jsonb_build_object('invitation', v_inv, 'expireLe', v_r #>> '{invitation,expire_le}',
                                  'courrielEnFile', coalesce((v_r ->> 'courriel_en_file')::boolean, false)),
    'collaborateur', v_inv, NULL, p_motif,
    pg_catalog.jsonb_build_object('capacites', pg_catalog.cardinality(v_caps), 'parDefaut', v_caps IS NULL));
END;
$function$;

-- 4.5 Donner ou retirer UNE capacite.
CREATE FUNCTION private.ge_equipe_donner_ou_retirer(
  p_geste text, p_effet text, p_profil uuid, p_capacite text, p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_o jsonb;
  v_acteur uuid;
  v_refus text;
  v_eff boolean;
BEGIN
  v_o := private.ge_ouvrir(p_geste, p_cle,
           pg_catalog.jsonb_build_object('profil', p_profil, 'capacite', p_capacite), p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  v_acteur := (v_o ->> 'acteur')::uuid;

  IF coalesce(public.app_aal(), '') <> 'aal2' THEN
    RETURN private.ge_refuser(p_geste, v_o, 'double_verification_requise', '{}'::pg_catalog.jsonb,
                              'collaborateur', p_profil);
  END IF;
  IF p_profil IS NULL OR p_capacite IS NULL THEN
    RETURN private.ge_refuser(p_geste, v_o, 'parametre_invalide',
      pg_catalog.jsonb_build_object('champ', CASE WHEN p_profil IS NULL THEN 'profil' ELSE 'capacite' END),
      'collaborateur', p_profil);
  END IF;
  IF p_profil = v_acteur THEN
    RETURN private.ge_refuser(p_geste, v_o, 'soi_meme', '{}'::pg_catalog.jsonb, 'collaborateur', p_profil);
  END IF;

  PERFORM private.ge_equipe_verrouiller(p_profil);
  IF NOT private.ge_equipe_collaborateur_valide(p_profil) THEN
    RETURN private.ge_refuser(p_geste, v_o, 'pas_collaborateur', '{}'::pg_catalog.jsonb, 'collaborateur', p_profil);
  END IF;
  v_refus := private.ge_equipe_capacite_refus(p_capacite);
  IF v_refus IS NOT NULL THEN
    RETURN private.ge_refuser(p_geste, v_o, v_refus, pg_catalog.jsonb_build_object('capacite', p_capacite),
                              'collaborateur', p_profil);
  END IF;

  IF NOT private.ge_equipe_poser(p_profil, p_capacite, p_effet, v_acteur, p_motif, p_cle) THEN
    RETURN private.ge_reponse(true, 'deja_fait', '{}'::pg_catalog.jsonb, '{}'::pg_catalog.jsonb);
  END IF;
  SELECT k.effective INTO v_eff FROM private.ge_equipe_capacites_de(p_profil) k WHERE k.code = p_capacite;
  PERFORM private.ge_notifier_personne(p_profil, 'capacites_changees',
    pg_catalog.jsonb_build_object('accordees', CASE WHEN p_effet = 'accordee' THEN 1 ELSE 0 END,
                                  'retirees', CASE WHEN p_effet = 'retiree' THEN 1 ELSE 0 END),
    '/admin', p_cle::text);
  RETURN private.ge_conclure(p_geste, p_cle, v_o, 'fait', '{}'::pg_catalog.jsonb,
    pg_catalog.jsonb_build_object('profil', p_profil, 'capacite', p_capacite, 'effective', v_eff),
    'collaborateur', p_profil, NULL, p_motif,
    pg_catalog.jsonb_build_object('capacite', p_capacite, 'effet', p_effet));
END;
$function$;

CREATE FUNCTION public.donner_capacite(p_profil uuid, p_capacite text, p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE sql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT private.ge_equipe_donner_ou_retirer('donner_capacite', 'accordee', p_profil, p_capacite, p_motif, p_cle);
$function$;

CREATE FUNCTION public.retirer_capacite(p_profil uuid, p_capacite text, p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE sql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT private.ge_equipe_donner_ou_retirer('retirer_capacite', 'retiree', p_profil, p_capacite, p_motif, p_cle);
$function$;

-- 4.6 Regler plusieurs capacites d'un coup : tout ou rien, une seule notification.
CREATE FUNCTION public.regler_capacites(
  p_profil uuid, p_accordees text[], p_retirees text[], p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_acc text[];
  v_ret text[];
  v_o jsonb;
  v_acteur uuid;
  v_c text;
  v_refus text;
  v_na integer := 0;
  v_nr integer := 0;
BEGIN
  SELECT coalesce(pg_catalog.array_agg(DISTINCT x ORDER BY x), ARRAY[]::text[]) INTO v_acc
    FROM pg_catalog.unnest(p_accordees) AS x;
  SELECT coalesce(pg_catalog.array_agg(DISTINCT x ORDER BY x), ARRAY[]::text[]) INTO v_ret
    FROM pg_catalog.unnest(p_retirees) AS x;
  v_o := private.ge_ouvrir('regler_capacites', p_cle,
           pg_catalog.jsonb_build_object('profil', p_profil, 'accordees', pg_catalog.to_jsonb(v_acc),
                                         'retirees', pg_catalog.to_jsonb(v_ret)), p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  v_acteur := (v_o ->> 'acteur')::uuid;

  IF coalesce(public.app_aal(), '') <> 'aal2' THEN
    RETURN private.ge_refuser('regler_capacites', v_o, 'double_verification_requise', '{}'::pg_catalog.jsonb,
                              'collaborateur', p_profil);
  END IF;
  IF p_profil IS NULL OR (pg_catalog.cardinality(v_acc) = 0 AND pg_catalog.cardinality(v_ret) = 0)
     OR v_acc && v_ret THEN
    RETURN private.ge_refuser('regler_capacites', v_o, 'parametre_invalide',
      pg_catalog.jsonb_build_object('champ', CASE WHEN p_profil IS NULL THEN 'profil'
                                                  WHEN v_acc && v_ret THEN 'retirees' ELSE 'accordees' END),
      'collaborateur', p_profil);
  END IF;
  IF p_profil = v_acteur THEN
    RETURN private.ge_refuser('regler_capacites', v_o, 'soi_meme', '{}'::pg_catalog.jsonb, 'collaborateur', p_profil);
  END IF;

  PERFORM private.ge_equipe_verrouiller(p_profil);
  IF NOT private.ge_equipe_collaborateur_valide(p_profil) THEN
    RETURN private.ge_refuser('regler_capacites', v_o, 'pas_collaborateur', '{}'::pg_catalog.jsonb,
                              'collaborateur', p_profil);
  END IF;
  -- Tout est controle avant la premiere ecriture : un refus ne laisse aucune trace partielle.
  FOREACH v_c IN ARRAY (v_acc || v_ret) LOOP
    v_refus := private.ge_equipe_capacite_refus(v_c);
    IF v_refus IS NOT NULL THEN
      RETURN private.ge_refuser('regler_capacites', v_o, v_refus, pg_catalog.jsonb_build_object('capacite', v_c),
                                'collaborateur', p_profil);
    END IF;
  END LOOP;
  FOREACH v_c IN ARRAY v_acc LOOP
    IF private.ge_equipe_poser(p_profil, v_c, 'accordee', v_acteur, p_motif, p_cle) THEN v_na := v_na + 1; END IF;
  END LOOP;
  FOREACH v_c IN ARRAY v_ret LOOP
    IF private.ge_equipe_poser(p_profil, v_c, 'retiree', v_acteur, p_motif, p_cle) THEN v_nr := v_nr + 1; END IF;
  END LOOP;
  IF v_na + v_nr = 0 THEN
    RETURN private.ge_reponse(true, 'deja_fait', '{}'::pg_catalog.jsonb, '{}'::pg_catalog.jsonb);
  END IF;
  PERFORM private.ge_notifier_personne(p_profil, 'capacites_changees',
    pg_catalog.jsonb_build_object('accordees', v_na, 'retirees', v_nr), '/admin', p_cle::text);
  RETURN private.ge_conclure('regler_capacites', p_cle, v_o, 'fait',
    pg_catalog.jsonb_build_object('accordees', v_na, 'retirees', v_nr),
    pg_catalog.jsonb_build_object('profil', p_profil),
    'collaborateur', p_profil, NULL, p_motif,
    pg_catalog.jsonb_build_object('accordees', v_na, 'retirees', v_nr));
END;
$function$;

-- ============================================================
-- 5. Le catalogue des gestes (pour l'ecran Equipe et, plus tard, l'agent IA)
-- ============================================================
INSERT INTO private.gestes_catalogue (nom, capacite, rubrique, description, parametres, lecture, agent, lot) VALUES
 ('catalogue_capacites', 'equipe.voir', 'equipe',
  'Lire le catalogue des capacités, rubrique par rubrique, avec ce que chacune permet',
  '[]'::pg_catalog.jsonb, true, 'agir', 'V1-S-EQUIPE'),
 ('lister_collaborateurs', 'equipe.voir', 'equipe',
  'Lister les collaborateurs et les invitations en cours',
  '[]'::pg_catalog.jsonb, true, 'agir', 'V1-S-EQUIPE'),
 ('lire_collaborateur', 'equipe.voir', 'equipe',
  'Lire le détail d''un collaborateur : ses capacités, ses dossiers, ses dernières décisions',
  '[{"nom":"p_profil","type":"uuid","requis":true,"sens":"le collaborateur"}]'::pg_catalog.jsonb,
  true, 'agir', 'V1-S-EQUIPE'),
 ('inviter_collaborateur', 'equipe.inviter', 'equipe',
  'Inviter un collaborateur par courriel, avec les capacités prévues',
  '[{"nom":"p_courriel","type":"text","requis":true,"sens":"l''adresse de la personne invitée"},{"nom":"p_nom","type":"text","requis":false,"sens":"son nom"},{"nom":"p_capacites","type":"text[]","requis":false,"sens":"les capacités prévues ; vide pour les valeurs par défaut"},{"nom":"p_motif","type":"text","requis":true,"sens":"la raison de l''invitation"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"clé d''idempotence"}]'::pg_catalog.jsonb,
  false, 'jamais', 'V1-S-EQUIPE'),
 ('donner_capacite', 'equipe.capacites', 'equipe',
  'Donner une capacité à un collaborateur',
  '[{"nom":"p_profil","type":"uuid","requis":true,"sens":"le collaborateur"},{"nom":"p_capacite","type":"text","requis":true,"sens":"le code de la capacité"},{"nom":"p_motif","type":"text","requis":true,"sens":"la raison"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"clé d''idempotence"}]'::pg_catalog.jsonb,
  false, 'jamais', 'V1-S-EQUIPE'),
 ('retirer_capacite', 'equipe.capacites', 'equipe',
  'Retirer une capacité à un collaborateur',
  '[{"nom":"p_profil","type":"uuid","requis":true,"sens":"le collaborateur"},{"nom":"p_capacite","type":"text","requis":true,"sens":"le code de la capacité"},{"nom":"p_motif","type":"text","requis":true,"sens":"la raison"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"clé d''idempotence"}]'::pg_catalog.jsonb,
  false, 'jamais', 'V1-S-EQUIPE'),
 ('regler_capacites', 'equipe.capacites', 'equipe',
  'Donner et retirer plusieurs capacités à un collaborateur en une fois',
  '[{"nom":"p_profil","type":"uuid","requis":true,"sens":"le collaborateur"},{"nom":"p_accordees","type":"text[]","requis":true,"sens":"les capacités à donner"},{"nom":"p_retirees","type":"text[]","requis":true,"sens":"les capacités à retirer"},{"nom":"p_motif","type":"text","requis":true,"sens":"la raison"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"clé d''idempotence"}]'::pg_catalog.jsonb,
  false, 'jamais', 'V1-S-EQUIPE')
ON CONFLICT (nom) DO NOTHING;

-- ============================================================
-- 6. Droits, proprietaire, commentaires, postflight
-- ============================================================
DO $droits$
DECLARE
  v_sig text;
  v_oid pg_catalog.regprocedure;
  v_cap text;
BEGIN
  -- Aides privees : aucun droit pour les roles de l'API.
  FOREACH v_sig IN ARRAY ARRAY[
    'private.ge_equipe_invitation_appliquer()', 'private.ge_equipe_collaborateur_valide(uuid)',
    'private.ge_equipe_prenom(uuid)', 'private.ge_equipe_capacites_de(uuid)',
    'private.ge_equipe_a_capacite(uuid,text)', 'private.ge_equipe_capacite_refus(text)',
    'private.ge_equipe_poser(uuid,text,text,uuid,text,uuid)', 'private.ge_equipe_verrouiller(uuid)',
    'private.ge_equipe_donner_ou_retirer(text,text,uuid,text,text,uuid)'] LOOP
    v_oid := v_sig::pg_catalog.regprocedure;
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_oid);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role, agent_ro', v_oid);
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v_oid,
      'V1-S-EQUIPE: guard_type=SERVER_INTERNAL; interne (appele par les gestes de l''equipe, DEFINER); owner=postgres; search_path=""; date=2026-11-29.');
  END LOOP;
  -- Portes publiques : chacune commence par sa garde de capacite.
  FOR v_sig, v_cap IN SELECT * FROM (VALUES
    ('public.catalogue_capacites()', 'equipe.voir'),
    ('public.lister_collaborateurs()', 'equipe.voir'),
    ('public.lire_collaborateur(uuid)', 'equipe.voir'),
    ('public.inviter_collaborateur(text,text,text[],text,uuid)', 'equipe.inviter'),
    ('public.donner_capacite(uuid,text,text,uuid)', 'equipe.capacites'),
    ('public.retirer_capacite(uuid,text,text,uuid)', 'equipe.capacites'),
    ('public.regler_capacites(uuid,text[],text[],text,uuid)', 'equipe.capacites')) AS t(s, c) LOOP
    v_oid := v_sig::pg_catalog.regprocedure;
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_oid);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, service_role, agent_ro', v_oid);
    EXECUTE pg_catalog.format('GRANT EXECUTE ON FUNCTION %s TO authenticated', v_oid);
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v_oid, pg_catalog.format(
      'V1-S-EQUIPE: guard_type=CAPACITE:%s; DEFINER (lit les tables privees) ; reponse uniforme du contrat 1.2 ; owner=postgres; search_path=""; date=2026-11-29. Must-pass: supabase/tests/scenarios_ge_equipe.sql.', v_cap));
  END LOOP;
END
$droits$;

DO $postflight$
DECLARE
  v_oid pg_catalog.regprocedure;
  v_n integer;
BEGIN
  FOR v_oid IN
    SELECT p.oid::pg_catalog.regprocedure FROM pg_catalog.pg_proc p
      JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
     WHERE (n.nspname = 'private' AND p.proname LIKE 'ge\_equipe\_%')
        OR (n.nspname = 'public' AND p.proname IN ('catalogue_capacites', 'lister_collaborateurs',
             'lire_collaborateur', 'inviter_collaborateur', 'donner_capacite', 'retirer_capacite',
             'regler_capacites'))
  LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p WHERE p.oid = v_oid AND p.prosecdef
                     AND p.proowner = 'postgres'::pg_catalog.regrole
                     AND p.proconfig @> ARRAY['search_path=""'])
       OR pg_catalog.has_function_privilege('anon', v_oid, 'EXECUTE')
       OR pg_catalog.has_function_privilege('service_role', v_oid, 'EXECUTE')
       OR pg_catalog.has_function_privilege('agent_ro', v_oid, 'EXECUTE')
       OR pg_catalog.has_function_privilege('authenticated', v_oid, 'EXECUTE')
          <> (pg_catalog.obj_description(v_oid, 'pg_proc') LIKE '%guard_type=CAPACITE:%') THEN
      RAISE EXCEPTION 'GE-EQUIPE : DEFINER, ACL ou commentaire invalide pour %', v_oid;
    END IF;
  END LOOP;
  IF NOT (SELECT c.relrowsecurity FROM pg_catalog.pg_class c WHERE c.oid = 'private.invitations_capacites'::pg_catalog.regclass)
     OR pg_catalog.has_table_privilege('authenticated', 'private.invitations_capacites', 'SELECT')
     OR pg_catalog.has_table_privilege('anon', 'private.invitations_capacites', 'SELECT') THEN
    RAISE EXCEPTION 'GE-EQUIPE : invitations_capacites ouverte ou sans RLS';
  END IF;
  SELECT pg_catalog.count(*) INTO v_n FROM private.gestes_catalogue WHERE lot = 'V1-S-EQUIPE';
  IF v_n < 7 THEN
    RAISE EXCEPTION 'GE-EQUIPE : % gestes au catalogue (7 attendus au moins)', v_n;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t
                  WHERE t.tgrelid = 'public.invitations_associe'::pg_catalog.regclass
                    AND t.tgname = 'ge_equipe_invitation_capacites' AND NOT t.tgisinternal) THEN
    RAISE EXCEPTION 'GE-EQUIPE : declencheur de l''invitation absent';
  END IF;
END
$postflight$;
