-- H14 (18/12/2026) : LES NOTIFICATIONS ATTEIGNENT LES GENS. Chaine des consequences :
-- docs/current/HARMONISATION-2026-12-17/H14-PUSH.md, §3.
--
-- 1. Les candidats enseignants (compte `pending_kyc` d'une candidature `enseignant`) recoivent le push des seules
--    nouvelles de LEUR dossier. Aucune raison ecrite ne les ecartait : PLAN-TROIS-SALLES-2026-11-07.md prevoyait leur
--    push « des PUSH-1 » ; l'en-tete de 20261121000100 le reportait (« decision du directeur, hors de ce lot ») sans
--    motif. `private.push_compte_autorise` est INCHANGEE (les autres regles qui la lisent ne bougent pas) ; trois
--    fonctions nouvelles la completent :
--      `private.push_compte_candidat(uuid)`        le candidat enseignant ;
--      `private.push_peut_s_abonner(uuid)`         un compte autorise, ou un candidat ;
--      `private.push_destinataire_autorise(uuid, text)`  un compte autorise, ou un candidat pour un evenement marque
--                                                  `candidat` dans `private.push_evenements` (colonne nouvelle).
--    Evenements du dossier marques : retenu_entretien, candidature_refusee, candidature_en_pause, entretien_reserve,
--    entretien_rappel, entretien_tenu, entretien_a_replanifier, push_essai. Les quatre `entretien_*` passent de la
--    categorie par defaut (« classes ») a « admissions » (Demandes et dossiers), aussi pour la direction et
--    l'enseignant qui recoivent leur propre avis d'entretien : c'est la categorie que le candidat peut couper.
-- 2. Les moments de la demande : `push_mes_reglages` rend `moments` (ce que l'application dit a la personne pour lui
--    redemander, une fois par moment et par appareil) et `candidat` ; un candidat ne voit que la categorie
--    « admissions ».
--      equipe           enseignant actif, piece approuvee : il recoit les alertes de remplacement ;
--      premiere_classe  enseignant qui a au moins une classe en cours ;
--      classe_enfant    famille dont un enfant est dans une classe en cours ;
--      classe           eleve adulte dans une classe en cours ;
--      candidature      candidat enseignant.
-- 3. Corps de production recopies (md5 de prosrc lus le 18/12, identiques a la base rejouee), une seule garde changee
--    par fonction : `push_inscrire` (3feeb7afe0fd674792136ca12630cc40), `push_mes_reglages`
--    (a3c584a9df8576c6bd317696899c2394), `push_regler_categorie` (1b9fd7fa32f55035eb684989d0df7062),
--    `private.push_depuis_notification` (c44aedf056790235a52c5d3f77664941), `push_essai` (H14-A,
--    ff1719002163b49bbea6cbd6a15a5f3c ; destination `/attente` pour un candidat).
--
-- Mots d'effacement : aucun. Sans BEGIN ni COMMIT de premier niveau. Rejouable. Aucune donnee de personne modifiee.
-- Prerequis : H4-BIS (destination `/attente`, evenements `candidature_*`) et H14-A (`push_essai`).

DO $preflight$
DECLARE
  v_md5 text;
  v_attendu record;
BEGIN
  IF pg_catalog.to_regprocedure('public.push_essai()') IS NULL
     OR pg_catalog.to_regclass('private.push_evenements') IS NULL
     OR pg_catalog.to_regclass('public.candidatures') IS NULL
     OR pg_catalog.to_regclass('public.groupes') IS NULL
     OR pg_catalog.to_regclass('public.groupe_membres') IS NULL THEN
    RAISE EXCEPTION 'H14 : H14-A ou les tables attendues ne sont pas installees';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint c
                  WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass
                    AND c.conname = 'notifications_destination_check'
                    AND pg_catalog.strpos(pg_catalog.pg_get_constraintdef(c.oid), '''/attente''') > 0) THEN
    RAISE EXCEPTION 'H14 : la destination /attente (H4-BIS) n''est pas installee';
  END IF;
  FOR v_attendu IN
    SELECT * FROM (VALUES
      ('public.push_inscrire(text,text,text,text)', '3feeb7afe0fd674792136ca12630cc40'),
      ('public.push_mes_reglages(text)', 'a3c584a9df8576c6bd317696899c2394'),
      ('public.push_regler_categorie(text,boolean)', '1b9fd7fa32f55035eb684989d0df7062'),
      ('private.push_depuis_notification()', 'c44aedf056790235a52c5d3f77664941'),
      ('public.push_essai()', 'ff1719002163b49bbea6cbd6a15a5f3c')) AS a(f, prod)
  LOOP
    SELECT pg_catalog.md5(p.prosrc) INTO v_md5 FROM pg_catalog.pg_proc p
     WHERE p.oid = v_attendu.f::pg_catalog.regprocedure;
    -- Le corps de production, ou celui de ce fichier (rejeu : la garde nouvelle y est deja).
    IF v_md5 IS DISTINCT FROM v_attendu.prod
       AND NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                        WHERE p.oid = v_attendu.f::pg_catalog.regprocedure
                          AND (pg_catalog.strpos(p.prosrc, 'push_peut_s_abonner') > 0
                               OR pg_catalog.strpos(p.prosrc, 'push_compte_candidat') > 0
                               OR pg_catalog.strpos(p.prosrc, 'push_destinataire_autorise') > 0)) THEN
      RAISE EXCEPTION 'H14 : % differe du corps de production attendu (md5 %)', v_attendu.f, v_md5;
    END IF;
  END LOOP;
END
$preflight$;

-- ---------------------------------------------------------------------------
-- 1. Les evenements du dossier, que le candidat recoit
-- ---------------------------------------------------------------------------
ALTER TABLE private.push_evenements ADD COLUMN IF NOT EXISTS candidat boolean NOT NULL DEFAULT false;
COMMENT ON COLUMN private.push_evenements.candidat IS
  'H14 (18/12/2026) : vrai pour une nouvelle du dossier d''un candidat enseignant, poussee aussi a un compte pending_kyc (private.push_destinataire_autorise).';

INSERT INTO private.push_evenements (evenement, categorie, tag, candidat) VALUES
  ('retenu_entretien', 'admissions', NULL, true),
  ('candidature_refusee', 'admissions', NULL, true),
  ('candidature_en_pause', 'admissions', NULL, true),
  ('entretien_reserve', 'admissions', NULL, true),
  ('entretien_rappel', 'admissions', NULL, true),
  ('entretien_tenu', 'admissions', NULL, true),
  ('entretien_a_replanifier', 'admissions', NULL, true),
  ('push_essai', 'suivi', 'push_essai', true)
ON CONFLICT (evenement) DO UPDATE
  SET categorie = EXCLUDED.categorie, tag = EXCLUDED.tag, candidat = EXCLUDED.candidat;

CREATE OR REPLACE FUNCTION private.push_compte_candidat(p_profil uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM public.profiles p
     WHERE p.id = p_profil
       AND p.deleted_at IS NULL
       AND p.role = 'teacher'
       AND p.account_status = 'pending_kyc'
       AND (p.access_until IS NULL OR p.access_until > pg_catalog.now())
       AND EXISTS (SELECT 1 FROM public.candidatures c
                    WHERE c.profile_id = p.id AND c.type_code = 'enseignant'));
$function$;
REVOKE ALL ON FUNCTION private.push_compte_candidat(uuid) FROM PUBLIC, anon, authenticated;
COMMENT ON FUNCTION private.push_compte_candidat(uuid) IS
  'H14 (18/12/2026) : un candidat enseignant (compte pending_kyc, candidature enseignant). DEFINER, search_path vide.';

CREATE OR REPLACE FUNCTION private.push_peut_s_abonner(p_profil uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce(private.push_compte_autorise(p_profil) OR private.push_compte_candidat(p_profil), false);
$function$;
REVOKE ALL ON FUNCTION private.push_peut_s_abonner(uuid) FROM PUBLIC, anon, authenticated;
COMMENT ON FUNCTION private.push_peut_s_abonner(uuid) IS
  'H14 (18/12/2026) : peut abonner un appareil (compte adulte actif, ou candidat enseignant). DEFINER, search_path vide.';

CREATE OR REPLACE FUNCTION private.push_destinataire_autorise(p_profil uuid, p_evenement text)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce(
    private.push_compte_autorise(p_profil)
    OR (private.push_compte_candidat(p_profil)
        AND EXISTS (SELECT 1 FROM private.push_evenements e
                     WHERE e.evenement = p_evenement AND e.candidat)),
    false);
$function$;
REVOKE ALL ON FUNCTION private.push_destinataire_autorise(uuid, text) FROM PUBLIC, anon, authenticated;
COMMENT ON FUNCTION private.push_destinataire_autorise(uuid, text) IS
  'H14 (18/12/2026) : recoit ce push (compte adulte actif ; candidat enseignant pour une nouvelle de son dossier). DEFINER, search_path vide.';

-- ---------------------------------------------------------------------------
-- 2. Les RPC de la personne : une garde changee chacune
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.push_inscrire(
  p_endpoint text, p_p256dh text, p_auth text, p_appareil text DEFAULT NULL)
RETURNS uuid
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_id uuid;
BEGIN
  -- H14 (18/12/2026) : un candidat enseignant peut abonner son appareil (nouvelles de son dossier seulement).
  IF NOT coalesce(v_uid IS NOT NULL AND private.push_peut_s_abonner(v_uid), false) THEN
    RAISE EXCEPTION 'notifications sur l''appareil reservees aux comptes adultes actifs'
      USING ERRCODE = '42501';
  END IF;
  IF p_endpoint IS NULL OR NOT private.push_hote_autorise(p_endpoint)
     OR pg_catalog.char_length(p_endpoint) > 2048
     OR p_p256dh IS NULL OR p_p256dh !~ '^[A-Za-z0-9_-]{80,100}$'
     OR p_auth IS NULL OR p_auth !~ '^[A-Za-z0-9_-]{16,32}$' THEN
    RAISE EXCEPTION 'abonnement illisible' USING ERRCODE = '22023';
  END IF;
  INSERT INTO public.abonnements_push AS a (profile_id, endpoint, p256dh, auth, appareil)
  VALUES (v_uid, p_endpoint, p_p256dh, p_auth, pg_catalog.left(nullif(pg_catalog.btrim(p_appareil), ''), 120))
  ON CONFLICT (endpoint) DO UPDATE
     SET profile_id = v_uid, p256dh = EXCLUDED.p256dh, auth = EXCLUDED.auth,
         appareil = EXCLUDED.appareil, vu_le = pg_catalog.now(),
         retire_le = NULL, motif_retrait = NULL
  RETURNING a.id INTO v_id;
  RETURN v_id;
END;
$function$;

-- Les Reglages : le compte peut-il recevoir des notifications sur l'appareil,
-- cet appareil est-il inscrit, et les cinq categories avec leur etat.
-- H14 : `candidat` (une seule categorie, « admissions ») et `moments`.
CREATE OR REPLACE FUNCTION public.push_mes_reglages(p_endpoint text DEFAULT NULL)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_adulte boolean;
  v_candidat boolean;
  v_role text;
  v_foyer uuid;
  v_moments text[] := ARRAY[]::text[];
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'aucune session' USING ERRCODE = '42501';
  END IF;
  v_adulte := coalesce(private.push_compte_autorise(v_uid), false);
  v_candidat := NOT v_adulte AND coalesce(private.push_compte_candidat(v_uid), false);
  IF v_adulte THEN
    SELECT p.role::text, p.household_id INTO v_role, v_foyer FROM public.profiles p WHERE p.id = v_uid;
    IF v_role = 'teacher' THEN
      -- L'equipe recoit les alertes de remplacement (piece approuvee, DECISION-REMPLACEMENT §1).
      IF EXISTS (SELECT 1 FROM public.teacher_profiles tp
                  WHERE tp.profile_id = v_uid AND tp.deleted_at IS NULL AND tp.kyc_status = 'approved') THEN
        v_moments := v_moments || 'equipe'::text;
      END IF;
      IF EXISTS (SELECT 1 FROM public.groupes g WHERE g.teacher_id = v_uid AND g.ended_at IS NULL) THEN
        v_moments := v_moments || 'premiere_classe'::text;
      END IF;
    ELSIF v_role = 'guardian' AND v_foyer IS NOT NULL THEN
      IF EXISTS (SELECT 1 FROM public.groupe_membres m
                   JOIN public.groupes g ON g.id = m.groupe_id
                   JOIN public.profiles e ON e.id = m.student_id
                  WHERE m.left_at IS NULL AND g.ended_at IS NULL
                    AND e.household_id = v_foyer AND e.deleted_at IS NULL) THEN
        v_moments := v_moments || 'classe_enfant'::text;
      END IF;
    ELSIF v_role = 'student' THEN
      IF EXISTS (SELECT 1 FROM public.groupe_membres m
                   JOIN public.groupes g ON g.id = m.groupe_id
                  WHERE m.student_id = v_uid AND m.left_at IS NULL AND g.ended_at IS NULL) THEN
        v_moments := v_moments || 'classe'::text;
      END IF;
    END IF;
  ELSIF v_candidat THEN
    v_moments := ARRAY['candidature'];
  END IF;
  RETURN pg_catalog.jsonb_build_object(
    'autorise', v_adulte OR v_candidat,
    'candidat', v_candidat,
    'moments', pg_catalog.to_jsonb(v_moments),
    'cetAppareil', p_endpoint IS NOT NULL AND EXISTS (
      SELECT 1 FROM public.abonnements_push a
       WHERE a.endpoint = p_endpoint AND a.profile_id = v_uid AND a.retire_le IS NULL),
    'appareils', (SELECT pg_catalog.count(*) FROM public.abonnements_push a
                   WHERE a.profile_id = v_uid AND a.retire_le IS NULL),
    'categories', (
      SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
               'code', c.code,
               'actif', coalesce((SELECT pp.actif FROM public.push_preferences pp
                                   WHERE pp.profile_id = v_uid AND pp.categorie = c.code), true))
               ORDER BY c.rang)
        FROM (VALUES ('classes', 1), ('remplacements', 2), ('paiements', 3),
                     ('admissions', 4), ('suivi', 5)) AS c(code, rang)
       -- H14 : le candidat ne recoit que les nouvelles de son dossier.
       WHERE NOT v_candidat OR c.code = 'admissions'));
END;
$function$;

CREATE OR REPLACE FUNCTION public.push_regler_categorie(p_categorie text, p_actif boolean)
RETURNS void
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
BEGIN
  -- H14 (18/12/2026) : le candidat enseignant regle aussi la categorie de son dossier.
  IF NOT coalesce(v_uid IS NOT NULL AND private.push_peut_s_abonner(v_uid), false) THEN
    RAISE EXCEPTION 'reglages reserves aux comptes adultes actifs' USING ERRCODE = '42501';
  END IF;
  IF p_categorie IS NULL OR p_actif IS NULL
     OR p_categorie NOT IN ('classes', 'remplacements', 'paiements', 'admissions', 'suivi') THEN
    RAISE EXCEPTION 'categorie inconnue' USING ERRCODE = '22023';
  END IF;
  INSERT INTO public.push_preferences (profile_id, categorie, actif)
  VALUES (v_uid, p_categorie, p_actif)
  ON CONFLICT (profile_id, categorie) DO UPDATE SET actif = EXCLUDED.actif, maj_le = pg_catalog.now();
END;
$function$;

-- ---------------------------------------------------------------------------
-- 3. La file : une notification du dossier part aussi au candidat
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.push_depuis_notification()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_categorie text;
  v_tag text;
BEGIN
  BEGIN
    -- H14 (18/12/2026) : un candidat enseignant recoit les nouvelles de son dossier
    -- (`private.push_evenements.candidat`) ; les autres comptes, la regle d'avant.
    IF NOT private.notification_avec_push(NEW.evenement, NEW.params ->> 'portee')
       OR NOT private.push_destinataire_autorise(NEW.destinataire, NEW.evenement) THEN
      RETURN NULL;
    END IF;
    SELECT e.categorie, e.tag INTO v_categorie, v_tag
      FROM private.push_evenements e WHERE e.evenement = NEW.evenement;
    v_categorie := coalesce(v_categorie, 'classes');
    IF EXISTS (SELECT 1 FROM public.push_preferences pp
                WHERE pp.profile_id = NEW.destinataire AND pp.categorie = v_categorie
                  AND NOT pp.actif)
       OR NOT EXISTS (SELECT 1 FROM public.abonnements_push a
                       WHERE a.profile_id = NEW.destinataire AND a.retire_le IS NULL) THEN
      RETURN NULL;
    END IF;
    INSERT INTO public.push_sortants (notification_id, destinataire, evenement, portee, destination, tag)
    -- HORLOGE-ET-LIEU (I1, 13/11/2026) : l'annonce d'un changement d'heure et le
    -- refus d'une conversion portent leur propre « portee » de push (le texte du push
    -- la lit : vrai et sans prenom), sans nouvel evenement ni nouvelle contrainte.
    VALUES (NEW.id, NEW.destinataire, NEW.evenement,
            CASE
              WHEN NEW.evenement = 'creneau_change' AND NEW.params ->> 'motif' = 'changement_heure'
                THEN 'heure_' || coalesce(nullif(NEW.params ->> 'sens', ''), 'classe')
              WHEN NEW.evenement = 'creneau_change' AND NEW.params ->> 'motif' = 'conversion_refusee'
                THEN 'conversion_refusee'
              ELSE NEW.params ->> 'portee'
            END,
            NEW.destination, v_tag)
    ON CONFLICT (notification_id) DO NOTHING;
  EXCEPTION WHEN OTHERS THEN
    PERFORM private.push1_journaliser('push:' || NEW.evenement, NEW.id::text, SQLSTATE);
  END;
  RETURN NULL;
END;
$function$;

-- ---------------------------------------------------------------------------
-- 4. La notification d'essai : aussi pour le candidat, vers sa page
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.push_essai()
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_role text;
  v_foyer uuid;
  v_destination text;
  v_appareils integer;
  v_id uuid;
BEGIN
  -- H14 (18/12/2026) : le candidat enseignant essaie aussi son appareil.
  IF NOT coalesce(v_uid IS NOT NULL AND private.push_peut_s_abonner(v_uid), false) THEN
    RAISE EXCEPTION 'notifications sur l''appareil reservees aux comptes adultes actifs'
      USING ERRCODE = '42501';
  END IF;
  SELECT pg_catalog.count(*)::integer INTO v_appareils
    FROM public.abonnements_push a WHERE a.profile_id = v_uid AND a.retire_le IS NULL;
  -- Aucun appareil abonne : rien a essayer, l'ecran propose d'activer.
  IF v_appareils = 0 THEN
    RETURN pg_catalog.jsonb_build_object('envoye', false, 'appareils', 0);
  END IF;
  -- Une par minute : un second appui ne double pas l'essai.
  IF EXISTS (SELECT 1 FROM public.notifications n
              WHERE n.destinataire = v_uid AND n.evenement = 'push_essai'
                AND n.cree_le > pg_catalog.now() - interval '1 minute') THEN
    RETURN pg_catalog.jsonb_build_object('envoye', true, 'appareils', v_appareils, 'deja', true);
  END IF;
  SELECT p.role::text, p.household_id INTO v_role, v_foyer FROM public.profiles p WHERE p.id = v_uid;
  -- L'accueil de chaque role (destinations deja admises par le CHECK) ; la page du candidat (H4-BIS).
  v_destination := CASE
    WHEN private.push_compte_candidat(v_uid) THEN '/attente'
    WHEN v_role = 'admin' THEN '/admin'
    WHEN v_role = 'guardian' THEN '/tuteur'
    WHEN v_role = 'student' THEN '/eleve'
    WHEN v_role = 'teacher' THEN '/enseignant/journee'
    WHEN v_role = 'controller' THEN '/controleur'
    ELSE '/comptable/tresorerie/paiements-familles' END;
  INSERT INTO public.notifications (destinataire, foyer_id, evenement, params, destination)
  VALUES (v_uid, CASE WHEN v_role IN ('guardian', 'student') THEN v_foyer END, 'push_essai', '{}'::jsonb,
          v_destination)
  RETURNING id INTO v_id;
  -- Poussee meme si la personne a coupe une categorie : c'est l'essai qu'elle demande.
  INSERT INTO public.push_sortants (notification_id, destinataire, evenement, portee, destination, tag)
  VALUES (v_id, v_uid, 'push_essai', NULL, v_destination, 'push_essai')
  ON CONFLICT (notification_id) DO NOTHING;
  RETURN pg_catalog.jsonb_build_object('envoye', true, 'appareils', v_appareils);
END;
$function$;

-- Les droits des RPC (CREATE OR REPLACE les garde ; repetes pour un rejeu sur une base nue).
REVOKE ALL ON FUNCTION public.push_inscrire(text, text, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.push_inscrire(text, text, text, text) TO authenticated;
REVOKE ALL ON FUNCTION public.push_mes_reglages(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.push_mes_reglages(text) TO authenticated;
REVOKE ALL ON FUNCTION public.push_regler_categorie(text, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.push_regler_categorie(text, boolean) TO authenticated;
REVOKE ALL ON FUNCTION public.push_essai() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.push_essai() TO authenticated;

-- ---------------------------------------------------------------------------
-- 5. Postflight
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY['public.push_inscrire(text,text,text,text)', 'public.push_mes_reglages(text)',
                             'public.push_regler_categorie(text,boolean)', 'public.push_essai()'] LOOP
    IF pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE')
       OR NOT pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE') THEN
      RAISE EXCEPTION 'H14 : droits inattendus sur %', v_f;
    END IF;
  END LOOP;
  FOREACH v_f IN ARRAY ARRAY['private.push_compte_candidat(uuid)', 'private.push_peut_s_abonner(uuid)',
                             'private.push_destinataire_autorise(uuid,text)'] LOOP
    IF pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE') THEN
      RAISE EXCEPTION 'H14 : % ouverte a anon ou authenticated', v_f;
    END IF;
  END LOOP;
  IF (SELECT pg_catalog.count(*) FROM private.push_evenements e WHERE e.candidat) <> 8 THEN
    RAISE EXCEPTION 'H14 : les huit evenements du dossier ne sont pas marques';
  END IF;
END
$postflight$;
