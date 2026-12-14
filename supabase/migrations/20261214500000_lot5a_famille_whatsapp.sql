-- LOT 5A (14/12/2026) : famille et WhatsApp. Plan maitre 13/12, lot 5 ; inventaire des actions, lignes 19, 41, 42, 47,
-- 48 (la ligne 10 n'a besoin d'aucune ecriture serveur : `lire_famille` existe). Carte des consequences :
-- docs/current/GESTION-ELEVES/LIGNE/progres/LOT5-FAMILLE.md.
--
--   1. `whatsapp_fiche_direction(candidature, profil)` : la lecture du composant WhatsApp unique. Le numero (meme garde
--      que `whatsapp_famille_direction` : eleves.voir_contact ou inscriptions.contacter, nul sous masquage, lecture
--      tracee), et ce que l'objet dit de lui-meme, lu au journal des gestes : « demande par X le ... », « ajoute par X
--      le ... », « donne par la famille le ... ». Elle dit aussi, en lecture, si « Demander » et « Ajouter » peuvent
--      aboutir et, sinon, pourquoi (sans_demande_admission, sans_famille) : l'ecran ne propose jamais un bouton qui ment.
--   2. `demander_whatsapp_famille` (capacite messages.ecrire_familles) : une demande par famille et par jour (jour de
--      l'academie, private.ge_jour ; AUCUN reglage de relance n'existe dans app_config, la regle du lot 3B est en dur
--      aussi), notification `whatsapp_demande` (dans l'application seulement, aucun courriel), journal.
--   3. `ajouter_whatsapp_famille` (comptes.corriger) : motif, numero normalise, range dans candidature_contacts (la
--      seule place du numero) ; jamais le numero au journal ; `compte_corrige` (nature whatsapp) a la famille.
--   4. La photo par la direction (comptes.corriger) : `preparer_photo_eleve_direction(eleve)` ouvre pour 10 minutes le
--      depot dans le SEUL dossier de cet eleve (table private.photo_depots_direction, lue par la politique
--      `avatar_ecriture_direction` via public.photo_direction_dossier) ; `poser_photo_eleve_direction` pose la cle avec
--      un motif, ferme le depot, journal, `compte_corrige` (nature photo).
--   5. `corriger_langue_cours` (comptes.corriger) : student_profiles.langue_cours, la source unique du lot 1-B.
--   6. `etapes_programme_publie()` et `definir_etape_eleve` (evaluation.evaluer) : l'etape d'un eleve choisie a la main
--      parmi les etapes de la version PUBLIEE du programme (aucune etape inventee : programme_niveaux), premiere
--      decision permise ; ecrit progression_historique, le declencheur existant private.socle_decision_niveau pose
--      eleve_etape_en_cours (origine decision).
--   7. `faits_corrections_eleve(eleve)` : « photo changee par X le ... », « langue corrigee ... », « etape definie ... »
--      lus au journal, pour que le dossier l'ecrive sur l'objet.
--   8. `noter_contact_eleve` (eleves.noter) : un contact hors application (appel, WhatsApp, courriel, rencontre, autre)
--      devient une note interne qui porte son canal et son moment ; `lister_notes_eleve` les rend (retouche par ancre).
--   9. `mon_whatsapp` rend en plus `demandeLe` : la ligne « A faire » de la famille dit que la direction le demande.
--
-- Preconditions (md5 de prosrc, base rejouee depuis main le 14/12) : public.mon_whatsapp() 17404146d991326d5d7dae431f730b16,
-- public.lister_notes_eleve(uuid,text,integer) 491a779654b4310047e7235bd0fd41a3. Arret si l'une differe.
-- Additif : deux colonnes nulles, une table, des fonctions, une politique de seau ajoutee (aucune retiree), un evenement
-- ajoute au CHECK des notifications (reecriture du CHECK : la seule exception admise aux mots d'effacement). Aucune donnee
-- de personne ecrite a l'installation. Sans BEGIN ni COMMIT de premier niveau. Rejouable : non (preflight).
-- Must-pass : supabase/tests/scenarios_lot5a_famille.sql.

-- ---------------------------------------------------------------------------
-- 0. Preflight
-- ---------------------------------------------------------------------------
DO $preflight$
DECLARE
  v_ligne record;
BEGIN
  IF pg_catalog.to_regprocedure('public.whatsapp_fiche_direction(uuid,uuid)') IS NOT NULL THEN
    RAISE EXCEPTION 'LOT5A : deja installee';
  END IF;
  IF pg_catalog.to_regprocedure('private.whatsapp_normaliser(text)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_ouvrir(text,uuid,jsonb,text,boolean)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_jour()') IS NULL
     OR pg_catalog.to_regprocedure('private.photo_cle_valide(uuid,text)') IS NULL
     OR pg_catalog.to_regclass('public.eleve_etape_en_cours') IS NULL
     OR pg_catalog.to_regclass('private.notes_eleve') IS NULL
     OR pg_catalog.to_regclass('private.notification_courriel') IS NULL THEN
    RAISE EXCEPTION 'LOT5A : socle GE, WHATSAPP-FAMILLE, photos, socle du programme ou notes internes absents';
  END IF;
  FOR v_ligne IN
    SELECT * FROM (VALUES
      ('public.mon_whatsapp()', '17404146d991326d5d7dae431f730b16'),
      ('public.lister_notes_eleve(uuid,text,integer)', '491a779654b4310047e7235bd0fd41a3')
    ) AS t(signature, empreinte)
  LOOP
    IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p
         WHERE p.oid = pg_catalog.to_regprocedure(v_ligne.signature)) IS DISTINCT FROM v_ligne.empreinte THEN
      RAISE EXCEPTION 'LOT5A : % n''est plus celle relue le 14/12 (md5 attendu %), relire', v_ligne.signature, v_ligne.empreinte;
    END IF;
  END LOOP;
END
$preflight$;

-- ---------------------------------------------------------------------------
-- 1. L'evenement de la demande du numero (reecriture du CHECK, sans courriel)
-- ---------------------------------------------------------------------------
DO $notifications$
DECLARE
  v_ev text := (SELECT pg_catalog.pg_get_constraintdef(c.oid) FROM pg_catalog.pg_constraint c
                 WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass AND c.conname = 'notifications_evenement_check');
BEGIN
  IF v_ev !~ '^CHECK \(.*\)$' THEN
    RAISE EXCEPTION 'LOT5A : forme inattendue du CHECK des evenements';
  END IF;
  IF pg_catalog.strpos(v_ev, '''whatsapp_demande''') > 0 THEN
    RETURN;
  END IF;
  EXECUTE pg_catalog.format(
    'ALTER TABLE public.notifications DROP CONSTRAINT notifications_evenement_check, '
    'ADD CONSTRAINT notifications_evenement_check CHECK (%s OR (evenement = %L)) NOT VALID',
    pg_catalog.substr(v_ev, 7), 'whatsapp_demande');
END
$notifications$;
ALTER TABLE public.notifications VALIDATE CONSTRAINT notifications_evenement_check;

INSERT INTO private.notification_courriel (evenement, portee, courriel) VALUES
  ('whatsapp_demande', '*', false)
ON CONFLICT DO NOTHING;

-- ---------------------------------------------------------------------------
-- 2. Ce que le lot ajoute aux tables
-- ---------------------------------------------------------------------------
ALTER TABLE private.notes_eleve
  ADD COLUMN contact_canal text
    CHECK (contact_canal IS NULL OR contact_canal IN ('appel', 'whatsapp', 'courriel', 'rencontre', 'autre')),
  ADD COLUMN contact_le timestamptz;
COMMENT ON COLUMN private.notes_eleve.contact_canal IS
  'LOT5A (ligne 19) : la note dit un contact hors application (canal) ; nul pour une note ordinaire.';
COMMENT ON COLUMN private.notes_eleve.contact_le IS
  'LOT5A (ligne 19) : le moment du contact, dit par la personne qui le note (jamais dans le futur).';

-- Le depot de photo ouvert par la direction : un eleve, une personne, dix minutes. Sans cle etrangere (un compte efface
-- ne doit pas etre bloque). Jamais efface : fermer = expire_le passe.
CREATE TABLE private.photo_depots_direction (
  acteur_id uuid NOT NULL,
  eleve_id uuid NOT NULL,
  ouvert_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  expire_le timestamptz NOT NULL,
  PRIMARY KEY (acteur_id, eleve_id)
);
ALTER TABLE private.photo_depots_direction ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE private.photo_depots_direction FROM PUBLIC, anon, authenticated, service_role, agent_ro;
COMMENT ON TABLE private.photo_depots_direction IS
  'LOT5A (ligne 47) : le seul dossier du seau avatars ou une personne de la direction peut deposer, pour dix minutes, '
  'ouvert par preparer_photo_eleve_direction, ferme par poser_photo_eleve_direction. Aucune politique.';

-- ---------------------------------------------------------------------------
-- 3. Le catalogue des gestes
-- ---------------------------------------------------------------------------
INSERT INTO private.gestes_catalogue (nom, capacite, rubrique, description, parametres, lecture, agent, lot) VALUES
  ('demander_whatsapp_famille', 'messages.ecrire_familles', 'messages',
   'Demander a une famille son numero WhatsApp (notification dans l''application, une par jour)',
   '[{"nom":"p_candidature","type":"uuid","requis":true,"sens":"la demande d''admission de la famille"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d''idempotence"}]'::jsonb,
   false, 'jamais', 'LOT5A'),
  ('ajouter_whatsapp_famille', 'comptes.corriger', 'comptes',
   'Ajouter ou corriger le numero WhatsApp d''une famille',
   '[{"nom":"p_candidature","type":"uuid","requis":true,"sens":"la demande d''admission de la famille"},{"nom":"p_numero","type":"text","requis":true,"sens":"+ puis l''indicatif et le numero"},{"nom":"p_motif","type":"text","requis":true,"sens":"pourquoi, de 3 a 500 signes"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d''idempotence"}]'::jsonb,
   false, 'jamais', 'LOT5A'),
  ('poser_photo_eleve_direction', 'comptes.corriger', 'comptes',
   'Changer la photo d''un eleve',
   '[{"nom":"p_eleve","type":"uuid","requis":true,"sens":"l''eleve"},{"nom":"p_cle_photo","type":"text","requis":true,"sens":"la cle du fichier depose dans son dossier"},{"nom":"p_motif","type":"text","requis":true,"sens":"pourquoi, de 3 a 500 signes"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d''idempotence"}]'::jsonb,
   false, 'jamais', 'LOT5A'),
  ('corriger_langue_cours', 'comptes.corriger', 'comptes',
   'Corriger la langue de cours d''un eleve',
   '[{"nom":"p_eleve","type":"uuid","requis":true,"sens":"l''eleve"},{"nom":"p_langue","type":"text","requis":true,"sens":"code de langues_cours"},{"nom":"p_motif","type":"text","requis":true,"sens":"pourquoi, de 3 a 500 signes"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d''idempotence"}]'::jsonb,
   false, 'jamais', 'LOT5A'),
  ('definir_etape_eleve', 'evaluation.evaluer', 'evaluation',
   'Definir a la main l''etape d''un eleve, parmi les etapes du programme publie',
   '[{"nom":"p_eleve","type":"uuid","requis":true,"sens":"l''eleve"},{"nom":"p_niveau","type":"uuid","requis":true,"sens":"une etape de la version publiee"},{"nom":"p_motif","type":"text","requis":true,"sens":"pourquoi, de 3 a 500 signes"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d''idempotence"}]'::jsonb,
   false, 'jamais', 'LOT5A'),
  ('noter_contact_eleve', 'eleves.noter', 'eleves',
   'Noter un contact avec la famille fait hors de l''application',
   '[{"nom":"p_eleve","type":"uuid","requis":true,"sens":"l''eleve"},{"nom":"p_canal","type":"text","requis":true,"sens":"appel, whatsapp, courriel, rencontre ou autre"},{"nom":"p_texte","type":"text","requis":true,"sens":"ce qui a ete dit, 1 a 2000 signes"},{"nom":"p_contact_le","type":"timestamptz","requis":false,"sens":"quand ; vide : maintenant"},{"nom":"p_cle_idempotence","type":"text","requis":true,"sens":"cle d''idempotence"}]'::jsonb,
   false, 'jamais', 'LOT5A')
ON CONFLICT (nom) DO NOTHING;

-- ---------------------------------------------------------------------------
-- 4. Aides privees
-- ---------------------------------------------------------------------------
-- La demande d'admission d'une famille : celle donnee, sinon celle du profil lui-meme (adulte), sinon celle du titulaire
-- de son foyer (meme regle que whatsapp_famille_direction).
CREATE FUNCTION private.lot5_candidature(p_candidature uuid, p_profil uuid)
RETURNS uuid
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce(
    (SELECT c.id FROM public.candidatures c
      WHERE c.id = p_candidature AND c.type_code IN ('famille', 'eleve_adulte')),
    (SELECT c.id FROM public.candidatures c
      WHERE p_candidature IS NULL AND p_profil IS NOT NULL
        AND c.type_code IN ('famille', 'eleve_adulte')
        AND (c.profile_id = p_profil
             OR c.profile_id IN (
               SELECT t.id FROM public.profiles t
                WHERE t.role = 'guardian' AND t.deleted_at IS NULL
                  AND t.household_id = (SELECT p.household_id FROM public.profiles p WHERE p.id = p_profil)))
      ORDER BY (c.profile_id = p_profil) DESC, c.recue_le DESC, c.id
      LIMIT 1));
$function$;

-- Le foyer de la personne qui a fait la demande d'admission ; nul si elle n'a pas encore de compte ou de foyer.
CREATE FUNCTION private.lot5_foyer_candidature(p_candidature uuid)
RETURNS uuid
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT p.household_id FROM public.candidatures c JOIN public.profiles p ON p.id = c.profile_id
   WHERE c.id = p_candidature;
$function$;

-- « Prenom N. » et l'instant (UTC) du dernier geste abouti de cette liste sur cette cible ; nul s'il n'y en a pas.
CREATE FUNCTION private.lot5_dernier(p_cible_type text, p_cible_id uuid, p_gestes text[])
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT pg_catalog.jsonb_build_object(
           'geste', j.geste,
           'par', pg_catalog.btrim(coalesce(p.first_name, '') || ' '
                   || coalesce(pg_catalog.left(pg_catalog.btrim(p.last_name), 1) || '.', '')),
           'le', pg_catalog.to_char(j.cree_le AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'))
    FROM private.ge_journal j
    LEFT JOIN public.profiles p ON p.id = j.acteur_id
   WHERE j.cible_type = p_cible_type AND j.cible_id = p_cible_id
     AND j.issue = 'fait' AND j.code = 'fait' AND j.geste = ANY (p_gestes)
   ORDER BY j.id DESC
   LIMIT 1;
$function$;

-- Vrai si la demande du numero a deja ete faite aujourd'hui (jour de l'academie) pour ce foyer.
CREATE FUNCTION private.lot5_demande_aujourdhui(p_foyer uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM private.ge_journal j
     WHERE j.geste = 'demander_whatsapp_famille' AND j.cible_type = 'foyer' AND j.cible_id = p_foyer
       AND j.issue = 'fait' AND j.code = 'fait'
       AND (j.cree_le AT TIME ZONE coalesce(
             (SELECT c.value #>> '{}' FROM public.app_config c WHERE c.key = 'fuseau_academie'), 'UTC'))::date
           = private.ge_jour());
$function$;

-- ---------------------------------------------------------------------------
-- 5. La lecture du composant WhatsApp unique
-- ---------------------------------------------------------------------------
CREATE FUNCTION public.whatsapp_fiche_direction(p_candidature uuid DEFAULT NULL, p_profil uuid DEFAULT NULL)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_candidature uuid;
  v_foyer uuid;
  v_numero text;
  v_raison text;
  v_demande jsonb;
  v_ajout jsonb;
  v_aujourdhui boolean := false;
BEGIN
  IF NOT (coalesce(private.a_capacite('eleves.voir_contact'), false)
          OR coalesce(private.a_capacite('inscriptions.contacter'), false)) THEN
    RAISE EXCEPTION 'numero WhatsApp : capacite requise' USING ERRCODE = '42501';
  END IF;
  IF public.agent_identite_masquee() THEN
    RETURN pg_catalog.jsonb_build_object('masque', true, 'numero', NULL, 'peutDemander', false, 'peutAjouter', false);
  END IF;
  v_candidature := private.lot5_candidature(p_candidature, p_profil);
  IF v_candidature IS NULL THEN
    v_raison := 'sans_demande_admission';
  ELSE
    v_foyer := private.lot5_foyer_candidature(v_candidature);
    IF v_foyer IS NULL THEN
      v_raison := 'sans_famille';
    END IF;
    SELECT k.telephone INTO v_numero FROM public.candidature_contacts k WHERE k.candidature_id = v_candidature;
  END IF;
  IF v_foyer IS NOT NULL THEN
    v_demande := private.lot5_dernier('foyer', v_foyer, ARRAY['demander_whatsapp_famille']);
    v_ajout := private.lot5_dernier('foyer', v_foyer, ARRAY['ajouter_whatsapp_famille', 'definir_mon_whatsapp']);
    v_aujourdhui := private.lot5_demande_aujourdhui(v_foyer);
  END IF;
  IF v_numero IS NOT NULL THEN
    PERFORM public.log_sensitive_access('whatsapp_famille_lu', 'candidature_contacts', v_candidature::text,
      pg_catalog.jsonb_build_object('champ', 'telephone'));
  END IF;
  RETURN pg_catalog.jsonb_build_object(
    'masque', false,
    'candidature', v_candidature,
    'foyer', v_foyer,
    'numero', v_numero,
    'raison', v_raison,
    -- La demande n'est dite que tant que le numero manque ; une fois le numero la, c'est l'ajout qui parle.
    'demande', CASE WHEN v_numero IS NULL THEN v_demande END,
    'demandeAujourdhui', v_aujourdhui,
    'ajout', CASE WHEN v_numero IS NOT NULL AND v_ajout IS NOT NULL THEN
      v_ajout || pg_catalog.jsonb_build_object('source',
        CASE WHEN v_ajout ->> 'geste' = 'definir_mon_whatsapp' THEN 'famille' ELSE 'direction' END) END,
    'peutDemander', v_raison IS NULL AND v_numero IS NULL AND NOT v_aujourdhui
                    AND coalesce(private.a_capacite('messages.ecrire_familles'), false),
    'peutAjouter', v_raison IS NULL AND coalesce(private.a_capacite('comptes.corriger'), false));
END;
$function$;

-- ---------------------------------------------------------------------------
-- 6. Demander le numero
-- ---------------------------------------------------------------------------
CREATE FUNCTION public.demander_whatsapp_famille(p_candidature uuid, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_o jsonb;
  v_c public.candidatures;
  v_foyer uuid;
  v_notifies integer;
BEGIN
  v_o := private.ge_ouvrir('demander_whatsapp_famille', p_cle,
    pg_catalog.jsonb_build_object('candidature', p_candidature), NULL, false);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;

  SELECT c.* INTO v_c FROM public.candidatures c
   WHERE c.id = p_candidature AND c.type_code IN ('famille', 'eleve_adulte');
  IF NOT FOUND THEN
    RETURN private.ge_refuser('demander_whatsapp_famille', v_o, 'sans_demande_admission', '{}'::jsonb, 'demande', p_candidature);
  END IF;
  v_foyer := private.lot5_foyer_candidature(v_c.id);
  IF v_foyer IS NULL THEN
    RETURN private.ge_refuser('demander_whatsapp_famille', v_o, 'sans_famille', '{}'::jsonb, 'demande', v_c.id);
  END IF;
  PERFORM private.ge_verrouiller('foyer', v_foyer);
  IF EXISTS (SELECT 1 FROM public.candidature_contacts k WHERE k.candidature_id = v_c.id AND k.telephone IS NOT NULL) THEN
    RETURN private.ge_refuser('demander_whatsapp_famille', v_o, 'numero_deja_connu', '{}'::jsonb, 'foyer', v_foyer);
  END IF;
  IF private.lot5_demande_aujourdhui(v_foyer) THEN
    RETURN private.ge_refuser('demander_whatsapp_famille', v_o, 'deja_demande_aujourdhui',
      private.ge_dernier_decideur('foyer', v_foyer, ARRAY['demander_whatsapp_famille']), 'foyer', v_foyer);
  END IF;

  -- Une notification informe : elle ouvre l'accueil, ou le geste est un bouton de la famille.
  -- Le compte des tuteurs prevenus est rendu : l'ecran ne pretend jamais un envoi qui n'a pas eu lieu.
  v_notifies := coalesce(private.ge_notifier_famille(v_c.profile_id, 'whatsapp_demande', '{}'::jsonb, '/tuteur',
    'whatsapp_demande:' || v_foyer::text || ':' || private.ge_jour()::text), 0);

  RETURN private.ge_conclure('demander_whatsapp_famille', p_cle, v_o, 'fait',
    '{}'::jsonb, pg_catalog.jsonb_build_object('foyer', v_foyer, 'candidature', v_c.id, 'notifies', v_notifies),
    'foyer', v_foyer, v_foyer, NULL, pg_catalog.jsonb_build_object('candidature', v_c.id, 'notifies', v_notifies));
END;
$function$;

-- ---------------------------------------------------------------------------
-- 7. Ajouter (ou corriger) le numero
-- ---------------------------------------------------------------------------
CREATE FUNCTION public.ajouter_whatsapp_famille(p_candidature uuid, p_numero text, p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_o jsonb;
  v_c public.candidatures;
  v_foyer uuid;
  v_numero text;
  v_avant text;
BEGIN
  -- Le numero ne part ni au journal ni dans l'empreinte en clair : seulement son md5.
  v_o := private.ge_ouvrir('ajouter_whatsapp_famille', p_cle,
    pg_catalog.jsonb_build_object('candidature', p_candidature, 'numero', pg_catalog.md5(coalesce(p_numero, ''))), p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;

  SELECT c.* INTO v_c FROM public.candidatures c
   WHERE c.id = p_candidature AND c.type_code IN ('famille', 'eleve_adulte');
  IF NOT FOUND THEN
    RETURN private.ge_refuser('ajouter_whatsapp_famille', v_o, 'sans_demande_admission', '{}'::jsonb, 'demande', p_candidature);
  END IF;
  v_foyer := private.lot5_foyer_candidature(v_c.id);
  IF v_foyer IS NULL THEN
    RETURN private.ge_refuser('ajouter_whatsapp_famille', v_o, 'sans_famille', '{}'::jsonb, 'demande', v_c.id);
  END IF;
  BEGIN
    v_numero := private.whatsapp_normaliser(p_numero);
  EXCEPTION WHEN invalid_parameter_value THEN
    v_numero := NULL;
  END;
  IF v_numero IS NULL THEN
    RETURN private.ge_refuser('ajouter_whatsapp_famille', v_o, 'numero_illisible', '{}'::jsonb, 'foyer', v_foyer);
  END IF;

  PERFORM private.ge_verrouiller('foyer', v_foyer);
  SELECT k.telephone INTO v_avant FROM public.candidature_contacts k WHERE k.candidature_id = v_c.id FOR UPDATE;
  IF v_avant IS NOT DISTINCT FROM v_numero THEN
    RETURN private.ge_conclure('ajouter_whatsapp_famille', p_cle, v_o, 'deja_fait', '{}'::jsonb,
      pg_catalog.jsonb_build_object('foyer', v_foyer), 'foyer', v_foyer, v_foyer, v_o ->> 'motif');
  END IF;

  INSERT INTO public.candidature_contacts (candidature_id, telephone)
  VALUES (v_c.id, v_numero)
  ON CONFLICT (candidature_id) DO UPDATE SET telephone = EXCLUDED.telephone, telephone_brut = NULL;

  PERFORM private.ge_notifier_famille(v_c.profile_id, 'compte_corrige',
    pg_catalog.jsonb_build_object('nature', 'whatsapp'), '/tuteur',
    'compte_corrige:whatsapp:' || v_foyer::text || ':' || (p_cle)::text);

  RETURN private.ge_conclure('ajouter_whatsapp_famille', p_cle, v_o, 'fait', '{}'::jsonb,
    pg_catalog.jsonb_build_object('foyer', v_foyer, 'candidature', v_c.id),
    'foyer', v_foyer, v_foyer, v_o ->> 'motif',
    pg_catalog.jsonb_build_object('candidature', v_c.id, 'remplace', v_avant IS NOT NULL));
END;
$function$;

-- ---------------------------------------------------------------------------
-- 8. La photo par la direction
-- ---------------------------------------------------------------------------
CREATE FUNCTION public.preparer_photo_eleve_direction(p_eleve uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_acteur uuid := private.exiger_capacite('comptes.corriger');
BEGIN
  IF p_eleve IS NULL OR NOT EXISTS (SELECT 1 FROM public.student_profiles s
                                     WHERE s.profile_id = p_eleve AND s.deleted_at IS NULL) THEN
    RETURN private.ge_reponse(false, 'introuvable', pg_catalog.jsonb_build_object('cible', 'eleve'), '{}'::jsonb);
  END IF;
  INSERT INTO private.photo_depots_direction (acteur_id, eleve_id, ouvert_le, expire_le)
  VALUES (v_acteur, p_eleve, pg_catalog.clock_timestamp(), pg_catalog.clock_timestamp() + interval '10 minutes')
  ON CONFLICT (acteur_id, eleve_id) DO UPDATE
    SET ouvert_le = EXCLUDED.ouvert_le, expire_le = EXCLUDED.expire_le;
  RETURN private.ge_reponse(true, 'fait', '{}'::jsonb,
    pg_catalog.jsonb_build_object('seau', 'avatars', 'dossier', p_eleve));
END;
$function$;

-- Lue par la politique du seau, sous le role de l'appelant : vrai seulement pour le dossier d'un eleve dont cette
-- personne a ouvert le depot depuis moins de dix minutes, et si elle a toujours la capacite.
CREATE FUNCTION public.photo_direction_dossier(p_dossier text)
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_eleve uuid;
BEGIN
  IF p_dossier IS NULL OR p_dossier !~ '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$' THEN
    RETURN false;
  END IF;
  v_eleve := p_dossier::uuid;
  RETURN auth.uid() IS NOT NULL
     AND EXISTS (SELECT 1 FROM private.photo_depots_direction d
                  WHERE d.acteur_id = auth.uid() AND d.eleve_id = v_eleve
                    AND d.expire_le > pg_catalog.clock_timestamp())
     AND coalesce(private.a_capacite('comptes.corriger'), false);
END;
$function$;

DO $seau$
BEGIN
  IF pg_catalog.to_regclass('storage.objects') IS NULL THEN
    RAISE NOTICE 'LOT5A : schema storage absent, politique du seau ignoree';
    RETURN;
  END IF;
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_policies
              WHERE schemaname = 'storage' AND tablename = 'objects' AND policyname = 'avatar_ecriture_direction') THEN
    RETURN;
  END IF;
  EXECUTE $p$
    CREATE POLICY avatar_ecriture_direction ON storage.objects
      FOR INSERT TO authenticated
      WITH CHECK (
        bucket_id = 'avatars'
        AND public.photo_direction_dossier((storage.foldername(name))[1])
      )
  $p$;
END
$seau$;

CREATE FUNCTION public.poser_photo_eleve_direction(p_eleve uuid, p_cle_photo text, p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_o jsonb;
  v_acteur uuid;
  v_cle_photo text := nullif(pg_catalog.btrim(coalesce(p_cle_photo, '')), '');
  v_avant text;
  v_foyer uuid;
BEGIN
  v_o := private.ge_ouvrir('poser_photo_eleve_direction', p_cle,
    pg_catalog.jsonb_build_object('eleve', p_eleve, 'photo', v_cle_photo), p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  v_acteur := (v_o ->> 'acteur')::uuid;

  IF p_eleve IS NULL OR NOT EXISTS (SELECT 1 FROM public.student_profiles s
                                     WHERE s.profile_id = p_eleve AND s.deleted_at IS NULL) THEN
    RETURN private.ge_refuser('poser_photo_eleve_direction', v_o, 'introuvable',
      pg_catalog.jsonb_build_object('cible', 'eleve'), 'eleve', p_eleve);
  END IF;
  IF v_cle_photo IS NULL OR NOT private.photo_cle_valide(p_eleve, v_cle_photo) THEN
    RETURN private.ge_refuser('poser_photo_eleve_direction', v_o, 'parametre_invalide',
      pg_catalog.jsonb_build_object('champ', 'photo'), 'eleve', p_eleve);
  END IF;
  -- La cle doit nommer un fichier vraiment depose dans le seau des avatars.
  IF NOT EXISTS (SELECT 1 FROM storage.objects o WHERE o.bucket_id = 'avatars' AND o.name = v_cle_photo) THEN
    RETURN private.ge_refuser('poser_photo_eleve_direction', v_o, 'photo_absente', '{}'::jsonb, 'eleve', p_eleve);
  END IF;

  v_foyer := private.ge_foyer_de(p_eleve);
  IF v_foyer IS NOT NULL THEN PERFORM private.ge_verrouiller('foyer', v_foyer); END IF;
  PERFORM private.ge_verrouiller('eleve', p_eleve);
  SELECT s.avatar_storage_key INTO v_avant FROM public.student_profiles s
   WHERE s.profile_id = p_eleve AND s.deleted_at IS NULL FOR UPDATE;
  IF v_avant IS NOT DISTINCT FROM v_cle_photo THEN
    RETURN private.ge_conclure('poser_photo_eleve_direction', p_cle, v_o, 'deja_fait', '{}'::jsonb,
      pg_catalog.jsonb_build_object('eleve', p_eleve), 'eleve', p_eleve, v_foyer, v_o ->> 'motif');
  END IF;

  UPDATE public.student_profiles s SET avatar_storage_key = v_cle_photo
   WHERE s.profile_id = p_eleve AND s.deleted_at IS NULL;
  -- Le depot se ferme : un second fichier demande un nouveau geste.
  UPDATE private.photo_depots_direction d SET expire_le = pg_catalog.clock_timestamp()
   WHERE d.acteur_id = v_acteur AND d.eleve_id = p_eleve;

  PERFORM private.ge_notifier_famille(p_eleve, 'compte_corrige',
    pg_catalog.jsonb_build_object('nature', 'photo'), '/tuteur',
    'compte_corrige:photo:' || p_eleve::text || ':' || p_cle::text);

  RETURN private.ge_conclure('poser_photo_eleve_direction', p_cle, v_o, 'fait', '{}'::jsonb,
    pg_catalog.jsonb_build_object('eleve', p_eleve), 'eleve', p_eleve, v_foyer, v_o ->> 'motif',
    pg_catalog.jsonb_build_object('avaitPhoto', v_avant IS NOT NULL));
END;
$function$;

-- ---------------------------------------------------------------------------
-- 9. La langue de cours
-- ---------------------------------------------------------------------------
CREATE FUNCTION public.corriger_langue_cours(p_eleve uuid, p_langue text, p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_o jsonb;
  v_langue text := nullif(pg_catalog.btrim(coalesce(p_langue, '')), '');
  v_avant text;
  v_foyer uuid;
BEGIN
  v_o := private.ge_ouvrir('corriger_langue_cours', p_cle,
    pg_catalog.jsonb_build_object('eleve', p_eleve, 'langue', v_langue), p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;

  IF p_eleve IS NULL OR NOT EXISTS (SELECT 1 FROM public.student_profiles s
                                     WHERE s.profile_id = p_eleve AND s.deleted_at IS NULL) THEN
    RETURN private.ge_refuser('corriger_langue_cours', v_o, 'introuvable',
      pg_catalog.jsonb_build_object('cible', 'eleve'), 'eleve', p_eleve);
  END IF;
  IF v_langue IS NULL OR NOT EXISTS (SELECT 1 FROM public.langues_cours l WHERE l.code = v_langue AND l.actif) THEN
    RETURN private.ge_refuser('corriger_langue_cours', v_o, 'parametre_invalide',
      pg_catalog.jsonb_build_object('champ', 'langue'), 'eleve', p_eleve);
  END IF;

  v_foyer := private.ge_foyer_de(p_eleve);
  IF v_foyer IS NOT NULL THEN PERFORM private.ge_verrouiller('foyer', v_foyer); END IF;
  PERFORM private.ge_verrouiller('eleve', p_eleve);
  SELECT s.langue_cours INTO v_avant FROM public.student_profiles s
   WHERE s.profile_id = p_eleve AND s.deleted_at IS NULL FOR UPDATE;
  IF v_avant IS NOT DISTINCT FROM v_langue THEN
    RETURN private.ge_conclure('corriger_langue_cours', p_cle, v_o, 'deja_fait', '{}'::jsonb,
      pg_catalog.jsonb_build_object('eleve', p_eleve), 'eleve', p_eleve, v_foyer, v_o ->> 'motif');
  END IF;

  UPDATE public.student_profiles s SET langue_cours = v_langue
   WHERE s.profile_id = p_eleve AND s.deleted_at IS NULL;

  PERFORM private.ge_notifier_famille(p_eleve, 'compte_corrige',
    pg_catalog.jsonb_build_object('nature', 'langue'), '/tuteur',
    'compte_corrige:langue:' || p_eleve::text || ':' || p_cle::text);

  RETURN private.ge_conclure('corriger_langue_cours', p_cle, v_o, 'fait', '{}'::jsonb,
    pg_catalog.jsonb_build_object('eleve', p_eleve, 'langue', v_langue), 'eleve', p_eleve, v_foyer, v_o ->> 'motif',
    pg_catalog.jsonb_build_object('avant', v_avant, 'apres', v_langue));
END;
$function$;

-- ---------------------------------------------------------------------------
-- 10. L'etape, choisie dans le programme publie
-- ---------------------------------------------------------------------------
CREATE FUNCTION public.etapes_programme_publie()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  PERFORM private.exiger_capacite('evaluation.evaluer');
  RETURN coalesce((
    SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
             'niveau_id', n.id, 'code_technique', n.code_technique, 'nom_humain', n.nom_humain,
             'cycle', n.cycle, 'ordre', n.ordre) ORDER BY n.ordre, n.code_technique)
      FROM public.programme_niveaux n
      JOIN public.programme_versions v ON v.id = n.version_id
     WHERE v.statut = 'publiee'), '[]'::jsonb);
END;
$function$;

CREATE FUNCTION public.definir_etape_eleve(p_eleve uuid, p_niveau uuid, p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_o jsonb;
  v_foyer uuid;
  v_type text;
BEGIN
  v_o := private.ge_ouvrir('definir_etape_eleve', p_cle,
    pg_catalog.jsonb_build_object('eleve', p_eleve, 'niveau', p_niveau), p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;

  IF p_eleve IS NULL OR NOT EXISTS (SELECT 1 FROM public.student_profiles s
                                     WHERE s.profile_id = p_eleve AND s.deleted_at IS NULL) THEN
    RETURN private.ge_refuser('definir_etape_eleve', v_o, 'introuvable',
      pg_catalog.jsonb_build_object('cible', 'eleve'), 'eleve', p_eleve);
  END IF;
  IF p_niveau IS NULL OR NOT EXISTS (SELECT 1 FROM public.programme_niveaux n
                                      JOIN public.programme_versions v ON v.id = n.version_id
                                     WHERE n.id = p_niveau AND v.statut = 'publiee') THEN
    RETURN private.ge_refuser('definir_etape_eleve', v_o, 'etape_hors_programme', '{}'::jsonb, 'eleve', p_eleve);
  END IF;

  v_foyer := private.ge_foyer_de(p_eleve);
  IF v_foyer IS NOT NULL THEN PERFORM private.ge_verrouiller('foyer', v_foyer); END IF;
  PERFORM private.ge_verrouiller('eleve', p_eleve);
  IF EXISTS (SELECT 1 FROM public.eleve_etape_en_cours f WHERE f.student_id = p_eleve AND f.niveau_id = p_niveau) THEN
    RETURN private.ge_conclure('definir_etape_eleve', p_cle, v_o, 'deja_fait', '{}'::jsonb,
      pg_catalog.jsonb_build_object('eleve', p_eleve), 'eleve', p_eleve, v_foyer, v_o ->> 'motif');
  END IF;

  v_type := CASE WHEN EXISTS (SELECT 1 FROM public.progression_historique h WHERE h.student_id = p_eleve)
                 THEN 'correction' ELSE 'diagnostic_initial' END;
  -- Le declencheur existant (private.socle_decision_niveau) pose eleve_etape_en_cours, origine « decision ».
  INSERT INTO public.progression_historique (student_id, niveau_id, type_mouvement, decide_par, motif)
  VALUES (p_eleve, p_niveau, v_type, (v_o ->> 'acteur')::uuid, v_o ->> 'motif');

  RETURN private.ge_conclure('definir_etape_eleve', p_cle, v_o, 'fait', '{}'::jsonb,
    pg_catalog.jsonb_build_object('eleve', p_eleve, 'niveau', p_niveau), 'eleve', p_eleve, v_foyer, v_o ->> 'motif',
    pg_catalog.jsonb_build_object('niveau', p_niveau, 'mouvement', v_type));
END;
$function$;

-- ---------------------------------------------------------------------------
-- 11. Ce que le dossier ecrit sur l'objet : qui a change quoi, quand
-- ---------------------------------------------------------------------------
CREATE FUNCTION public.faits_corrections_eleve(p_eleve uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  PERFORM private.exiger_capacite('eleves.voir');
  RETURN pg_catalog.jsonb_build_object(
    'photo', private.lot5_dernier('eleve', p_eleve, ARRAY['poser_photo_eleve_direction']),
    'langue', private.lot5_dernier('eleve', p_eleve, ARRAY['corriger_langue_cours']),
    -- Le dernier « Definir l'etape », avec le nom de l'etape que ce geste a pose (lu dans son journal).
    'etape', private.lot5_dernier('eleve', p_eleve, ARRAY['definir_etape_eleve'])
             || coalesce((SELECT pg_catalog.jsonb_build_object('nom', n.nom_humain)
                            FROM private.ge_journal j
                            JOIN public.programme_niveaux n ON n.id::text = j.details ->> 'niveau'
                           WHERE j.cible_type = 'eleve' AND j.cible_id = p_eleve
                             AND j.geste = 'definir_etape_eleve' AND j.issue = 'fait' AND j.code = 'fait'
                           ORDER BY j.id DESC LIMIT 1), '{}'::jsonb),
    -- L'etape en cours de l'eleve, avec ou sans classe : le dossier ne dit jamais « aucune etape » quand elle existe.
    'etapeEnCours', (SELECT pg_catalog.jsonb_build_object('nom', n.nom_humain, 'niveau', n.id, 'origine', e.origine)
                       FROM public.eleve_etape_en_cours e
                       JOIN public.programme_niveaux n ON n.id = e.niveau_id
                      WHERE e.student_id = p_eleve));
END;
$function$;

-- ---------------------------------------------------------------------------
-- 12. Noter un contact hors de l'application (ligne 19)
-- ---------------------------------------------------------------------------
CREATE FUNCTION public.noter_contact_eleve(
  p_eleve uuid, p_canal text, p_texte text, p_contact_le timestamptz, p_cle_idempotence text)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_cle uuid;
  v_texte text := pg_catalog.btrim(p_texte);
  v_canal text := nullif(pg_catalog.btrim(coalesce(p_canal, '')), '');
  v_le timestamptz := coalesce(p_contact_le, pg_catalog.clock_timestamp());
  v_o jsonb;
  v_id uuid;
BEGIN
  BEGIN
    v_cle := nullif(pg_catalog.btrim(p_cle_idempotence), '')::uuid;
  EXCEPTION WHEN invalid_text_representation THEN
    RAISE EXCEPTION 'cle d''idempotence invalide' USING ERRCODE = '22023';
  END;
  v_o := private.ge_ouvrir('noter_contact_eleve', v_cle,
    pg_catalog.jsonb_build_object('eleve', p_eleve, 'canal', v_canal, 'texte', v_texte, 'le', v_le), NULL, false);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; END IF;
  IF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;

  IF p_eleve IS NULL OR NOT EXISTS (SELECT 1 FROM public.student_profiles sp WHERE sp.profile_id = p_eleve) THEN
    RETURN private.ge_refuser('noter_contact_eleve', v_o, 'introuvable',
      pg_catalog.jsonb_build_object('cible', 'eleve'), 'eleve', p_eleve);
  END IF;
  IF v_canal IS NULL OR v_canal NOT IN ('appel', 'whatsapp', 'courriel', 'rencontre', 'autre') THEN
    RETURN private.ge_refuser('noter_contact_eleve', v_o, 'parametre_invalide',
      pg_catalog.jsonb_build_object('champ', 'canal'), 'eleve', p_eleve);
  END IF;
  IF v_texte IS NULL OR pg_catalog.length(v_texte) NOT BETWEEN 1 AND 2000 THEN
    RETURN private.ge_refuser('noter_contact_eleve', v_o, 'parametre_invalide',
      pg_catalog.jsonb_build_object('champ', 'texte'), 'eleve', p_eleve);
  END IF;
  IF v_le > pg_catalog.clock_timestamp() + interval '5 minutes' THEN
    RETURN private.ge_refuser('noter_contact_eleve', v_o, 'parametre_invalide',
      pg_catalog.jsonb_build_object('champ', 'quand'), 'eleve', p_eleve);
  END IF;

  PERFORM private.ge_verrouiller('eleve', p_eleve);
  INSERT INTO private.notes_eleve (eleve_id, auteur_id, texte, contact_canal, contact_le)
  VALUES (p_eleve, (v_o ->> 'acteur')::uuid, v_texte, v_canal, v_le)
  RETURNING id INTO v_id;

  -- Le texte n'est jamais copie dans le journal (il part avec le compte).
  RETURN private.ge_conclure('noter_contact_eleve', v_cle, v_o, 'fait', '{}'::pg_catalog.jsonb,
    pg_catalog.jsonb_build_object('noteId', v_id, 'eleveId', p_eleve),
    'eleve', p_eleve, private.ge_foyer_de(p_eleve), NULL,
    pg_catalog.jsonb_build_object('noteId', v_id, 'canal', v_canal));
END;
$function$;

CREATE OR REPLACE FUNCTION pg_temp.remplacer(p_def text, p_avant text, p_apres text, p_nom text)
RETURNS text
LANGUAGE plpgsql
AS $f$
DECLARE
  v_n integer := (pg_catalog.length(p_def) - pg_catalog.length(pg_catalog.replace(p_def, p_avant, '')))
                 / pg_catalog.length(p_avant);
BEGIN
  IF v_n <> 1 THEN
    RAISE EXCEPTION 'LOT5A : ancre % trouvee % fois (1 attendue)', p_nom, v_n;
  END IF;
  RETURN pg_catalog.replace(p_def, p_avant, p_apres);
END
$f$;

DO $notes$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef('public.lister_notes_eleve(uuid,text,integer)'::pg_catalog.regprocedure);
BEGIN
  v_def := pg_temp.remplacer(v_def,
    'SELECT n.id, n.texte, n.auteur_id, n.cree_le,',
    'SELECT n.id, n.texte, n.auteur_id, n.cree_le, n.contact_canal, n.contact_le,',
    'notes.colonnes');
  v_def := pg_temp.remplacer(v_def,
    '''id'', g.id, ''texte'', g.texte,',
    '''id'', g.id, ''texte'', g.texte,
           ''contact'', CASE WHEN g.contact_canal IS NULL THEN NULL ELSE pg_catalog.jsonb_build_object(
             ''canal'', g.contact_canal,
             ''le'', pg_catalog.to_char(g.contact_le AT TIME ZONE ''UTC'', ''YYYY-MM-DD"T"HH24:MI:SS"Z"'')) END,',
    'notes.contact');
  EXECUTE v_def;
END
$notes$;

-- ---------------------------------------------------------------------------
-- 13. La famille : la demande de la direction se lit sur son accueil
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.mon_whatsapp()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_candidature uuid;
  v_numero text;
  v_foyer uuid;
  v_demande jsonb;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'aucune session' USING ERRCODE = '42501'; END IF;
  SELECT c.id INTO v_candidature
    FROM public.candidatures c
   WHERE c.profile_id = auth.uid() AND c.type_code IN ('famille', 'eleve_adulte')
   ORDER BY c.recue_le DESC, c.id
   LIMIT 1;
  IF v_candidature IS NULL THEN
    RETURN pg_catalog.jsonb_build_object('possible', false, 'numero', NULL, 'demandeLe', NULL);
  END IF;
  SELECT k.telephone INTO v_numero
    FROM public.candidature_contacts k WHERE k.candidature_id = v_candidature;
  SELECT p.household_id INTO v_foyer FROM public.profiles p WHERE p.id = auth.uid();
  IF v_numero IS NULL AND v_foyer IS NOT NULL THEN
    v_demande := private.lot5_dernier('foyer', v_foyer, ARRAY['demander_whatsapp_famille']);
  END IF;
  RETURN pg_catalog.jsonb_build_object('possible', true, 'numero', v_numero, 'demandeLe', v_demande ->> 'le');
END;
$function$;

-- ---------------------------------------------------------------------------
-- 14. Droits
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_f pg_catalog.regprocedure;
  v_role text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'private.lot5_candidature(uuid,uuid)'::pg_catalog.regprocedure,
    'private.lot5_foyer_candidature(uuid)'::pg_catalog.regprocedure,
    'private.lot5_dernier(text,uuid,text[])'::pg_catalog.regprocedure,
    'private.lot5_demande_aujourdhui(uuid)'::pg_catalog.regprocedure
  ] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC', v_f);
    FOREACH v_role IN ARRAY ARRAY['anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
      IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
        EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM %I', v_f, v_role);
      END IF;
    END LOOP;
  END LOOP;

  FOREACH v_f IN ARRAY ARRAY[
    'public.whatsapp_fiche_direction(uuid,uuid)'::pg_catalog.regprocedure,
    'public.demander_whatsapp_famille(uuid,uuid)'::pg_catalog.regprocedure,
    'public.ajouter_whatsapp_famille(uuid,text,text,uuid)'::pg_catalog.regprocedure,
    'public.preparer_photo_eleve_direction(uuid)'::pg_catalog.regprocedure,
    'public.photo_direction_dossier(text)'::pg_catalog.regprocedure,
    'public.poser_photo_eleve_direction(uuid,text,text,uuid)'::pg_catalog.regprocedure,
    'public.corriger_langue_cours(uuid,text,text,uuid)'::pg_catalog.regprocedure,
    'public.etapes_programme_publie()'::pg_catalog.regprocedure,
    'public.definir_etape_eleve(uuid,uuid,text,uuid)'::pg_catalog.regprocedure,
    'public.faits_corrections_eleve(uuid)'::pg_catalog.regprocedure,
    'public.noter_contact_eleve(uuid,text,text,timestamptz,text)'::pg_catalog.regprocedure,
    'public.lister_notes_eleve(uuid,text,integer)'::pg_catalog.regprocedure,
    'public.mon_whatsapp()'::pg_catalog.regprocedure
  ] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC', v_f);
    FOREACH v_role IN ARRAY ARRAY['anon', 'service_role', 'agent_ro'] LOOP
      IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
        EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM %I', v_f, v_role);
      END IF;
    END LOOP;
    EXECUTE pg_catalog.format('GRANT EXECUTE ON FUNCTION %s TO authenticated', v_f);
  END LOOP;

  COMMENT ON FUNCTION public.whatsapp_fiche_direction(uuid, uuid) IS
    'LOT5A: guard_type=CAPACITE:eleves.voir_contact|inscriptions.contacter; owner=postgres; search_path=""; VOLATILE (lecture tracee). Le composant WhatsApp unique : numero, demande, ajout, ce que les gestes peuvent faire.';
  COMMENT ON FUNCTION public.demander_whatsapp_famille(uuid, uuid) IS
    'LOT5A: guard_type=CAPACITE:messages.ecrire_familles (catalogue des gestes); owner=postgres; search_path=""; une par foyer et par jour de l''academie, en dur (aucun reglage de relance). Must-pass: scenarios_lot5a_famille.sql.';
  COMMENT ON FUNCTION public.ajouter_whatsapp_famille(uuid, text, text, uuid) IS
    'LOT5A: guard_type=CAPACITE:comptes.corriger; owner=postgres; search_path=""; motif; numero jamais au journal.';
  COMMENT ON FUNCTION public.preparer_photo_eleve_direction(uuid) IS
    'LOT5A: guard_type=CAPACITE:comptes.corriger; ouvre pour dix minutes le depot dans le dossier de cet eleve seulement.';
  COMMENT ON FUNCTION public.photo_direction_dossier(text) IS
    'LOT5A: lue par la politique avatar_ecriture_direction ; vrai pour un depot ouvert, non expire, et la capacite comptes.corriger.';
  COMMENT ON FUNCTION public.poser_photo_eleve_direction(uuid, text, text, uuid) IS
    'LOT5A: guard_type=CAPACITE:comptes.corriger; owner=postgres; search_path=""; motif; student_profiles.avatar_storage_key.';
  COMMENT ON FUNCTION public.corriger_langue_cours(uuid, text, text, uuid) IS
    'LOT5A: guard_type=CAPACITE:comptes.corriger; owner=postgres; search_path=""; motif; student_profiles.langue_cours.';
  COMMENT ON FUNCTION public.etapes_programme_publie() IS
    'LOT5A: guard_type=CAPACITE:evaluation.evaluer; les etapes de la version publiee seulement.';
  COMMENT ON FUNCTION public.definir_etape_eleve(uuid, uuid, text, uuid) IS
    'LOT5A: guard_type=CAPACITE:evaluation.evaluer; owner=postgres; search_path=""; motif; progression_historique, puis le declencheur du socle.';
  COMMENT ON FUNCTION public.faits_corrections_eleve(uuid) IS
    'LOT5A: guard_type=CAPACITE:eleves.voir; qui a change la photo, la langue, l''etape, et quand (journal).';
  COMMENT ON FUNCTION public.noter_contact_eleve(uuid, text, text, timestamptz, text) IS
    'LOT5A: guard_type=CAPACITE:eleves.noter; owner=postgres; search_path=""; une note interne qui porte son canal et son moment.';
END
$droits$;
