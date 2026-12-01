-- CY-S1 (1/3, 01/12/2026) : le cycle d'une demande de creneau, cote serveur. Ici : les fondations.
-- Contrat : docs/current/GESTION-CLASSES/CYCLE-DEMANDE-CRENEAU.md (branche claude/student-management-redesign-c8uhaq),
-- sections 1 a 4 et 6 (lot CY-S1). Directeur, 01/12/2026 : « il est imperatif que ces resultats soient visibles et
-- traitables par la direction […] une fois inscriptions ouvertes ce sera le bordel car des centaines de demandes qui
-- tombent mais on ne voit rien, n'entend rien. »
--
-- Ce que pose ce fichier :
--   1. Les etats du cycle sur public.demandes_horaires_famille, en COLONNES (aucun etat de base nouveau) :
--        * prise en charge : prise_en_charge_par, prise_en_charge_le ;
--        * contre-proposee : contre_proposition (le creneau reel propose), contre_proposee_le, contre_proposition_echeance,
--          contre_proposition_reponse (acceptee, refusee), contre_proposition_repondue_le ;
--        * fermee par la direction : etat `refusee` (motif `refus_direction`, le code que l'application de la famille lit
--          deja) avec fermeture_raison (obligatoire, 3 a 500 signes), fermee_par, fermee_le.
--      Pourquoi pas un etat nouveau dans le CHECK de `etat` : une trentaine de fonctions installees lisent `envoyee` comme
--      « demande vivante » (regroupements, placement, vitrine, suivi de la famille, retrait, index unique d'une demande
--      vivante par eleve). Un etat `prise_en_charge` aurait sorti la demande de tous ces chemins. La demande reste donc
--      `envoyee` tant qu'elle vit ; son etat du cycle se lit par private.cy_etat (fichier 2) : a_traiter,
--      prise_en_charge, contre_proposee, placee, fermee. Le CHECK de `etat` n'est PAS reecrit.
--   2. Trois reglages valides (declencheur dedie) et semes : demandes_creneaux.seuil_ouverture (2),
--      demandes_creneaux.alerte_heures (48), demandes_creneaux.resume_heure (8, heure de Paris).
--   3. public.notifications : les deux CHECK fermes sont REECRITS EN SUR-ENSEMBLE (ancienne expression reprise telle
--      qu'installee, OR les valeurs nouvelles) : 9 evenements, l'adresse de la page nouvelle
--      /admin/operations/demandes-creneaux et la vitrine d'un enfant /tuteur/parcours/<uuid>.
--   4. Les courriels (decision du directeur du 01/12/2026, section 4) : demande_recue, demande_close et classe_validee
--      passent a « application seulement » (private.notification_courriel) ; les evenements nouveaux n'ont aucun courriel.
--      Restent avec courriel pour la famille : enseignant_affecte, tout_est_pret, eleve_inscrit, classe_creee (l'affectation
--      et la classe confirmee avec la date du premier cours).
--   5. Le catalogue des gestes : 2 lectures et 5 gestes de la direction.
--   6. private.cy_seuils : un creneau signale « la classe peut ouvrir » une seule fois tant qu'il reste au-dessus du seuil.
--
-- MOTS D'EFFACEMENT : 2, les deux de la reecriture des CHECK de public.notifications (DROP CONSTRAINT, seule exception
-- admise). Aucune donnee de personne n'est touchee. Sans BEGIN ni COMMIT de premier niveau. Aucun caractere non ASCII
-- dans le code executable.

DO $preflight$
DECLARE
  v_attendu text;
BEGIN
  FOREACH v_attendu IN ARRAY ARRAY[
    'private.ge_ouvrir(text,uuid,jsonb,text,boolean)',
    'private.ge_conclure(text,uuid,jsonb,text,jsonb,jsonb,text,uuid,uuid,text,jsonb)',
    'private.ge_refuser(text,jsonb,text,jsonb,text,uuid)',
    'private.ge_equipe_a_capacite(uuid,text)',
    'private.push1_ajouter(uuid,text,jsonb,text,text)',
    'private.notification_avec_courriel(text,text)'
  ] LOOP
    IF pg_catalog.to_regprocedure(v_attendu) IS NULL THEN
      RAISE EXCEPTION 'CY-S1 : % est absente (installer d''abord le socle GE et PUSH-1)', v_attendu;
    END IF;
  END LOOP;
  IF pg_catalog.to_regclass('private.notification_courriel') IS NULL OR pg_catalog.to_regclass('private.gestes_catalogue') IS NULL THEN
    RAISE EXCEPTION 'CY-S1 : private.notification_courriel ou private.gestes_catalogue manque';
  END IF;
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_attribute a
              WHERE a.attrelid = 'public.demandes_horaires_famille'::pg_catalog.regclass
                AND a.attname = 'prise_en_charge_le' AND NOT a.attisdropped)
     OR EXISTS (SELECT 1 FROM public.app_config c WHERE c.key LIKE 'demandes_creneaux.%') THEN
    RAISE EXCEPTION 'CY-S1 : deja installe';
  END IF;
  -- Le code de fermeture que l'application de la famille lit deja (lib/core/offres/demandes_suivi_supabase.dart).
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.refuser_demande_horaire(uuid,text)'::pg_catalog.regprocedure),
                       'refus_direction') = 0 THEN
    RAISE EXCEPTION 'CY-S1 : le code de fermeture refus_direction a change';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint c
                  WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass AND c.conname = 'notifications_evenement_check')
     OR NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint c
                     WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass AND c.conname = 'notifications_destination_check') THEN
    RAISE EXCEPTION 'CY-S1 : les deux CHECK de public.notifications manquent';
  END IF;
END
$preflight$;

-- ---------------------------------------------------------------------------
-- 1. Les etats du cycle, en colonnes (toutes nulles pour les lignes existantes)
-- ---------------------------------------------------------------------------
ALTER TABLE public.demandes_horaires_famille
  ADD COLUMN prise_en_charge_par uuid REFERENCES public.profiles (id) ON DELETE SET NULL,
  ADD COLUMN prise_en_charge_le timestamptz,
  ADD COLUMN contre_proposition jsonb,
  ADD COLUMN contre_proposee_le timestamptz,
  ADD COLUMN contre_proposition_echeance timestamptz,
  ADD COLUMN contre_proposition_reponse text,
  ADD COLUMN contre_proposition_repondue_le timestamptz,
  ADD COLUMN fermeture_raison text,
  ADD COLUMN fermee_par uuid REFERENCES public.profiles (id) ON DELETE SET NULL,
  ADD COLUMN fermee_le timestamptz;

ALTER TABLE public.demandes_horaires_famille
  ADD CONSTRAINT cy_prise_en_charge CHECK (prise_en_charge_par IS NULL OR prise_en_charge_le IS NOT NULL),
  ADD CONSTRAINT cy_contre_proposition CHECK (
    (contre_proposition IS NULL AND contre_proposee_le IS NULL AND contre_proposition_echeance IS NULL
     AND contre_proposition_reponse IS NULL AND contre_proposition_repondue_le IS NULL)
    OR (contre_proposition IS NOT NULL AND pg_catalog.jsonb_typeof(contre_proposition) = 'object'
        AND contre_proposee_le IS NOT NULL AND contre_proposition_echeance > contre_proposee_le
        AND (contre_proposition_reponse IS NULL) = (contre_proposition_repondue_le IS NULL)
        AND coalesce(contre_proposition_reponse IN ('acceptee', 'refusee'), true))),
  ADD CONSTRAINT cy_fermeture CHECK (
    (fermeture_raison IS NULL AND fermee_le IS NULL)
    OR (etat IN ('refusee', 'retiree') AND fermee_le IS NOT NULL
        AND pg_catalog.length(pg_catalog.btrim(fermeture_raison)) BETWEEN 3 AND 500)),
  ADD CONSTRAINT cy_fermee_par CHECK (fermee_par IS NULL OR fermeture_raison IS NOT NULL);

COMMENT ON COLUMN public.demandes_horaires_famille.prise_en_charge_par IS
  'CY-S1 : la personne de la direction qui a pris la demande en charge (public.prendre_en_charge).';
COMMENT ON COLUMN public.demandes_horaires_famille.contre_proposition IS
  'CY-S1 : le creneau reel propose par la direction (public.contre_proposer) : {sorte, jours, heures_locales, fuseau, classe}.';
COMMENT ON COLUMN public.demandes_horaires_famille.fermeture_raison IS
  'CY-S1 : la raison ecrite de la fermeture par la direction (public.fermer_demande), lue par la famille.';

-- La file de la direction : les demandes vivantes, les plus anciennes d'abord.
CREATE INDEX demandes_horaires_famille_cy_file ON public.demandes_horaires_famille (created_at, id)
  WHERE etat = 'envoyee';

-- ---------------------------------------------------------------------------
-- 2. Les reglages (seuil d'ouverture, alerte d'attente, heure du resume du matin)
-- ---------------------------------------------------------------------------
CREATE FUNCTION private.cy_reglages_valider()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $function$
DECLARE
  v_min integer;
  v_max integer;
BEGIN
  IF TG_OP = 'UPDATE' AND OLD.key LIKE 'demandes_creneaux.%' AND NEW.key IS DISTINCT FROM OLD.key THEN
    RAISE EXCEPTION 'le reglage % ne se renomme pas', OLD.key USING ERRCODE = '42501';
  END IF;
  IF NEW.key NOT LIKE 'demandes_creneaux.%' THEN
    RETURN NEW;
  END IF;
  IF NEW.key = 'demandes_creneaux.seuil_ouverture' THEN
    v_min := 1; v_max := 6;
  ELSIF NEW.key = 'demandes_creneaux.alerte_heures' THEN
    v_min := 1; v_max := 720;
  ELSIF NEW.key = 'demandes_creneaux.resume_heure' THEN
    v_min := 0; v_max := 23;
  ELSE
    RAISE EXCEPTION 'reglage des demandes de creneaux inconnu : %', NEW.key USING ERRCODE = '22023';
  END IF;
  IF pg_catalog.jsonb_typeof(NEW.value) IS DISTINCT FROM 'number'
     OR (NEW.value #>> '{}') !~ '^[0-9]{1,3}$'
     OR (NEW.value #>> '{}')::integer NOT BETWEEN v_min AND v_max THEN
    RAISE EXCEPTION 'reglage % : un entier de % a % est attendu', NEW.key, v_min, v_max USING ERRCODE = '22023';
  END IF;
  RETURN NEW;
END;
$function$;
REVOKE ALL ON FUNCTION private.cy_reglages_valider() FROM PUBLIC;
COMMENT ON FUNCTION private.cy_reglages_valider() IS
  'CY-S1: guard_type=TRIGGER; owner=postgres; search_path=""; valide les reglages demandes_creneaux.* ; date=2026-12-01.';

CREATE TRIGGER app_config_cy_demandes_creneaux
  BEFORE INSERT OR UPDATE ON public.app_config
  FOR EACH ROW EXECUTE FUNCTION private.cy_reglages_valider();

INSERT INTO public.app_config (key, value) VALUES
  ('demandes_creneaux.seuil_ouverture', '2'::jsonb),
  ('demandes_creneaux.alerte_heures', '48'::jsonb),
  ('demandes_creneaux.resume_heure', '8'::jsonb);

-- ---------------------------------------------------------------------------
-- 3. public.notifications : les deux CHECK, reecrits en sur-ensemble de la definition installee
-- ---------------------------------------------------------------------------
DO $notifications$
DECLARE
  v_ev text := (SELECT pg_catalog.pg_get_constraintdef(c.oid) FROM pg_catalog.pg_constraint c
                 WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass AND c.conname = 'notifications_evenement_check');
  v_de text := (SELECT pg_catalog.pg_get_constraintdef(c.oid) FROM pg_catalog.pg_constraint c
                 WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass AND c.conname = 'notifications_destination_check');
BEGIN
  IF v_ev !~ '^CHECK \(.*\)$' OR v_de !~ '^CHECK \(.*\)$' THEN
    RAISE EXCEPTION 'CY-S1 : forme inattendue des CHECK de public.notifications';
  END IF;
  -- « CHECK (expr) » : l'expression installee est reprise telle quelle, puis OR les valeurs nouvelles.
  v_ev := pg_catalog.substr(v_ev, 7);
  v_de := pg_catalog.substr(v_de, 7);
  EXECUTE pg_catalog.format(
    'ALTER TABLE public.notifications DROP CONSTRAINT notifications_evenement_check, '
    'ADD CONSTRAINT notifications_evenement_check CHECK (%s OR (evenement = ANY (ARRAY[%L, %L, %L, %L, %L, %L, %L, %L, %L]))) NOT VALID',
    v_ev,
    'creneaux_nouvelles_demandes', 'creneaux_classe_peut_ouvrir', 'creneaux_demande_attend', 'creneaux_resume_matin',
    'creneaux_reponse_famille', 'creneaux_demande_annulee',
    'demande_prise_en_charge', 'creneau_contre_propose', 'places_disponibles');
  EXECUTE pg_catalog.format(
    'ALTER TABLE public.notifications DROP CONSTRAINT notifications_destination_check, '
    'ADD CONSTRAINT notifications_destination_check CHECK (%s OR (destination = %L) OR (destination ~ %L)) NOT VALID',
    v_de, '/admin/operations/demandes-creneaux',
    '^/tuteur/parcours/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$');
END
$notifications$;
ALTER TABLE public.notifications VALIDATE CONSTRAINT notifications_evenement_check;
ALTER TABLE public.notifications VALIDATE CONSTRAINT notifications_destination_check;

-- ---------------------------------------------------------------------------
-- 4. Les courriels : la famille n'en recoit plus que pour l'affectation et le debut des cours
-- ---------------------------------------------------------------------------
INSERT INTO private.notification_courriel (evenement, portee, courriel) VALUES
  ('demande_recue', '*', false),
  ('demande_close', '*', false),
  ('classe_validee', '*', false),
  ('classe_validee', 'foyer', false),
  ('classe_validee', 'soi', false),
  ('demande_prise_en_charge', '*', false),
  ('creneau_contre_propose', '*', false),
  ('places_disponibles', '*', false),
  ('creneaux_nouvelles_demandes', '*', false),
  ('creneaux_classe_peut_ouvrir', '*', false),
  ('creneaux_demande_attend', '*', false),
  ('creneaux_resume_matin', '*', false),
  ('creneaux_reponse_famille', '*', false),
  ('creneaux_demande_annulee', '*', false)
ON CONFLICT (evenement, portee) DO UPDATE SET courriel = false;

-- ---------------------------------------------------------------------------
-- 5. Le catalogue des gestes (lu par l'ecran Equipe et par l'agent IA)
-- ---------------------------------------------------------------------------
INSERT INTO private.gestes_catalogue (nom, capacite, rubrique, description, parametres, lecture, agent, lot) VALUES
  ('demandes_creneaux_direction', 'classes.voir', 'classes',
   'Lire les demandes de creneaux une par une, toutes sources, les plus anciennes d''abord',
   '[{"nom":"p_etat","type":"text","requis":false,"sens":"a_traiter, prise_en_charge, contre_proposee, vivantes, placee, fermee ou toutes"},{"nom":"p_curseur","type":"text","requis":false,"sens":"curseur rendu par la page precedente"},{"nom":"p_taille","type":"integer","requis":false,"sens":"de 1 a 100, 50 par defaut"}]'::jsonb,
   true, 'agir', 'CY-S1'),
  ('demandes_par_creneau_direction', 'classes.voir', 'classes',
   'Lire les demandes vivantes regroupees par creneau compatible, avec le seuil d''ouverture et les enseignants possibles',
   '[{"nom":"p_curseur","type":"text","requis":false,"sens":"curseur rendu par la page precedente"},{"nom":"p_taille","type":"integer","requis":false,"sens":"de 1 a 100, 50 par defaut"}]'::jsonb,
   true, 'agir', 'CY-S1'),
  ('prendre_en_charge', 'classes.placer', 'classes',
   'Prendre en charge une demande de creneau (ouvrir la demande suffit)',
   '[{"nom":"p_demande","type":"uuid","requis":true,"sens":"la demande"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d''idempotence"},{"nom":"p_motif","type":"text","requis":false,"sens":"facultatif"}]'::jsonb,
   false, 'jamais', 'CY-S1'),
  ('contre_proposer', 'classes.placer', 'classes',
   'Proposer a la famille un autre creneau reel (une place de la vitrine ou une classe qui a de la place)',
   '[{"nom":"p_demande","type":"uuid","requis":true,"sens":"la demande"},{"nom":"p_creneau","type":"jsonb","requis":true,"sens":"{\"jours\":[1,3,5],\"heure\":19,\"fuseau\":\"Europe/Paris\"} ou {\"classe\":\"<uuid>\"}"},{"nom":"p_motif","type":"text","requis":true,"sens":"pourquoi, de 3 a 500 signes"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d''idempotence"},{"nom":"p_delai_heures","type":"integer","requis":false,"sens":"delai de reponse, de 1 a 336 heures, 72 par defaut"}]'::jsonb,
   false, 'jamais', 'CY-S1'),
  ('fermer_demande', 'classes.placer', 'classes',
   'Fermer une demande de creneau avec une raison ecrite, lue par la famille ; la demande n''est jamais effacee',
   '[{"nom":"p_demande","type":"uuid","requis":true,"sens":"la demande, ou une demande « aucun horaire ne convenait »"},{"nom":"p_motif","type":"text","requis":true,"sens":"la raison, de 3 a 500 signes"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d''idempotence"}]'::jsonb,
   false, 'jamais', 'CY-S1'),
  ('creer_classe_depuis_demandes', 'classes.gerer', 'classes',
   'Creer la classe avec les demandes d''un meme creneau ; l''enseignant est facultatif (la classe attend alors son enseignant)',
   '[{"nom":"p_demandes","type":"uuid[]","requis":true,"sens":"de 1 a 6 demandes vivantes du meme creneau"},{"nom":"p_enseignant","type":"uuid","requis":false,"sens":"vide : la classe attend son enseignant"},{"nom":"p_libelle","type":"text","requis":false,"sens":"vide : un nom de la banque"},{"nom":"p_motif","type":"text","requis":true,"sens":"pourquoi, de 3 a 500 signes"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d''idempotence"}]'::jsonb,
   false, 'jamais', 'CY-S1'),
  ('inviter_vitrine', 'classes.placer', 'classes',
   'Inviter une famille dont aucun horaire ne convenait (avant la vitrine) a choisir une place de la vitrine',
   '[{"nom":"p_demande","type":"uuid","requis":true,"sens":"la demande « aucun horaire ne convenait »"},{"nom":"p_motif","type":"text","requis":true,"sens":"pourquoi, de 3 a 500 signes"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d''idempotence"}]'::jsonb,
   false, 'jamais', 'CY-S1');

-- ---------------------------------------------------------------------------
-- 6. Les creneaux deja signales « la classe peut ouvrir » (une seule alerte tant que le seuil reste atteint)
-- ---------------------------------------------------------------------------
CREATE TABLE private.cy_seuils (
  cle text PRIMARY KEY,
  actif boolean NOT NULL,
  nb integer NOT NULL,
  signale_le timestamptz NOT NULL DEFAULT pg_catalog.now(),
  modifie_le timestamptz NOT NULL DEFAULT pg_catalog.now()
);
ALTER TABLE private.cy_seuils ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE private.cy_seuils FROM PUBLIC;
DO $droits_table$
DECLARE
  v_role text;
BEGIN
  FOREACH v_role IN ARRAY ARRAY['anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
      EXECUTE pg_catalog.format('REVOKE ALL ON TABLE private.cy_seuils FROM %I', v_role);
    END IF;
  END LOOP;
END
$droits_table$;
COMMENT ON TABLE private.cy_seuils IS
  'CY-S1 (01/12/2026) : un creneau compatible (cle de regroupement) deja signale « la classe peut ouvrir » ; actif tant que le seuil reste atteint. Aucune lecture client.';

-- ---------------------------------------------------------------------------
-- 7. Postflight
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_x text;
BEGIN
  IF NOT (SELECT bool_and(c.convalidated) FROM pg_catalog.pg_constraint c
           WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass
             AND c.conname IN ('notifications_evenement_check', 'notifications_destination_check')) THEN
    RAISE EXCEPTION 'CY-S1 : une contrainte de public.notifications n''est pas validee';
  END IF;
  -- Sur-ensemble : des valeurs anciennes et toutes les nouvelles sont dans la definition.
  FOREACH v_x IN ARRAY ARRAY['demande_recue', 'demande_horaire_recue', 'signalement_depose', 'creneaux_nouvelles_demandes',
                             'places_disponibles', 'creneau_contre_propose'] LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint c
                    WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass AND c.conname = 'notifications_evenement_check'
                      AND pg_catalog.strpos(pg_catalog.pg_get_constraintdef(c.oid), '''' || v_x || '''') > 0) THEN
      RAISE EXCEPTION 'CY-S1 : l''evenement % manque au CHECK', v_x;
    END IF;
  END LOOP;
  FOREACH v_x IN ARRAY ARRAY['/admin/operations/demandes', '/admin/eleves', '/admin/operations/demandes-creneaux', '/tuteur/parcours/'] LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint c
                    WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass AND c.conname = 'notifications_destination_check'
                      AND pg_catalog.strpos(pg_catalog.pg_get_constraintdef(c.oid), v_x) > 0) THEN
      RAISE EXCEPTION 'CY-S1 : l''adresse % manque au CHECK', v_x;
    END IF;
  END LOOP;
  IF private.notification_avec_courriel('demande_recue', NULL) OR private.notification_avec_courriel('demande_close', NULL)
     OR private.notification_avec_courriel('classe_validee', 'foyer')
     OR NOT private.notification_avec_courriel('enseignant_affecte', 'foyer')
     OR NOT private.notification_avec_courriel('tout_est_pret', 'foyer') THEN
    RAISE EXCEPTION 'CY-S1 : les courriels de la famille ne sont pas ceux de la decision du 01/12';
  END IF;
  IF (SELECT pg_catalog.count(*) FROM private.gestes_catalogue g WHERE g.lot = 'CY-S1') <> 7 THEN
    RAISE EXCEPTION 'CY-S1 : le catalogue des gestes n''a pas ses 7 lignes';
  END IF;
  IF (SELECT pg_catalog.count(*) FROM public.app_config c WHERE c.key LIKE 'demandes_creneaux.%') <> 3 THEN
    RAISE EXCEPTION 'CY-S1 : les trois reglages manquent';
  END IF;
  IF NOT (SELECT c.relrowsecurity FROM pg_catalog.pg_class c WHERE c.oid = 'private.cy_seuils'::pg_catalog.regclass) THEN
    RAISE EXCEPTION 'CY-S1 : RLS absente sur private.cy_seuils';
  END IF;
END
$postflight$;
