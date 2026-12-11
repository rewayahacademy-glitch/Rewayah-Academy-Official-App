-- CY-S2 (3/3, 03/12/2026) : ce que la famille voit de sa demande, et la demande en entier pour la direction.
-- Source : docs/current/RESTE-A-FAIRE-2026-12-01.md, paragraphe 1, points 2 et 5.
--
-- Ce que pose ce fichier (deux fonctions NOUVELLES, aucune retouche) :
--   1. public.suivi_demandes_horaires_foyer_v2() : les douze colonnes de public.suivi_demandes_horaires_foyer (meme
--      garde, memes lignes, meme ordre ; les occurrences portent la minute de la demande) PLUS pris_en_charge,
--      prise_en_charge_le, contre_proposition, contre_proposition_echeance et fermeture_raison. Une fonction nouvelle
--      parce qu'ajouter une colonne a une fonction RETURNS TABLE oblige a supprimer puis recreer la fonction
--      (interdit) ; l'ancienne reste telle quelle pour ses lecteurs (suivi_demandes_horaires_foyer_utc, la frise).
--      pris_en_charge et prise_en_charge_le : seulement tant que la demande est envoyee ; jamais le nom de la personne.
--      contre_proposition : seulement en attente de reponse ; jours, heures et minutes A L'HEURE DU FOYER (meme
--      conversion que les occurrences), fuseau du foyer, echeance, echeance_depassee, reponse (null) ; ni enseignants ni
--      places. fermeture_raison : la raison ecrite par la direction quand elle ferme la demande.
--      Performance : les demandes sont prises par le foyer du jeton (ou l'eleve lui-meme) AVANT le controle
--      public.peut_decrire_apprenant (memes lignes : ce controle n'admet que ces deux cas) ; l'ancienne lecture appelle ce
--      controle sur toutes les demandes de la table.
--   2. public.demande_creneau_direction(p_demande uuid) : une demande en entier pour la direction (capacite
--      classes.voir, comme demandes_creneaux_direction) : la ligne de la file (meme calcul, lue par
--      demandes_creneaux_direction elle-meme), plus l'enfant (photo oui ou non, annee de naissance, age, langue de cours),
--      la famille (titulaire, langue, fuseau du foyer ; courriel et WhatsApp seulement avec eleves.voir_contact et jamais
--      sous masquage d'agent, lecture tracee par public.log_sensitive_access comme public.lire_famille), l'historique
--      (envoi, puis le journal des gestes faits sur la demande), le creneau compatible (demandes, familles, seuil,
--      creer_possible), les gestes permis par l'origine et l'etat, et les liens vers les dossiers (eleves.voir).
--      VOLATILE : elle ecrit la trace d'acces aux coordonnees.
--
-- MOTS D'EFFACEMENT : 0. Aucune donnee de personne n'est touchee a l'installation (une ligne de catalogue des gestes).
-- Sans BEGIN ni COMMIT de premier niveau. Aucun caractere non ASCII dans le code executable.

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.cy_creneau_paris(integer[],integer[],integer[],text)') IS NULL
     OR pg_catalog.strpos((SELECT p.prosrc FROM pg_catalog.pg_proc p
                            WHERE p.oid = 'public.demandes_creneaux_direction(text,text,integer)'::pg_catalog.regprocedure),
                          'v_familles') = 0 THEN
    RAISE EXCEPTION 'CY-S2 : installer d''abord 20261210210000 et 20261210210100';
  END IF;
  IF pg_catalog.to_regprocedure('public.suivi_demandes_horaires_foyer()') IS NULL
     OR pg_catalog.to_regprocedure('public.log_sensitive_access(text,text,text,jsonb)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_titulaire_du_foyer(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.photo_eleve_cle(text,text)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_journal_json(bigint,boolean)') IS NULL
     OR pg_catalog.to_regprocedure('public.courriel_adresse_profil(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.cy_cle_demande(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('public.app_household_id()') IS NULL
     OR pg_catalog.to_regprocedure('private.cy_uuid_precedent(uuid)') IS NULL THEN
    RAISE EXCEPTION 'CY-S2 : une fonction du socle manque';
  END IF;
  IF pg_catalog.to_regprocedure('public.suivi_demandes_horaires_foyer_v2()') IS NOT NULL
     OR pg_catalog.to_regprocedure('public.demande_creneau_direction(uuid)') IS NOT NULL THEN
    RAISE EXCEPTION 'CY-S2 : deja installe';
  END IF;
END
$preflight$;

-- ---------------------------------------------------------------------------
-- 1. Le suivi de la famille, avec la prise en charge et l'autre creneau propose
-- ---------------------------------------------------------------------------
CREATE FUNCTION public.suivi_demandes_horaires_foyer_v2()
RETURNS TABLE(demande_id uuid, eleve_id uuid, prenom text, etape text, motif text, occurrences jsonb, fuseau_iana text,
  personnalisee boolean, enseignant text, titre_public text, debut_cours timestamp without time zone,
  peut_choisir_autre_creneau boolean, pris_en_charge boolean, prise_en_charge_le timestamp with time zone,
  contre_proposition jsonb, contre_proposition_echeance timestamp with time zone, fermeture_raison text)
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path = ''
AS $f$
DECLARE
  v_foyer uuid := public.app_household_id();
  v_moi uuid := auth.uid();
BEGIN
  IF NOT coalesce(
    public.app_account_valid()
    AND EXISTS (
      SELECT 1
      FROM public.profiles courant
      WHERE courant.id = auth.uid()
        AND courant.role IN ('guardian', 'student')
        AND courant.deleted_at IS NULL
    ),
    false
  ) THEN
    RAISE EXCEPTION 'suivi reserve a un compte famille actif'
      USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  SELECT
    d.id,
    d.eleve_id,
    p.first_name,
    CASE d.etat
      WHEN 'envoyee' THEN 'envoyee'
      WHEN 'classe_validee' THEN 'classe_validee'
      WHEN 'enseignant_affecte' THEN 'enseignant_affecte'
      ELSE 'close'
    END,
    CASE d.motif
      WHEN 'retrait_famille' THEN d.motif
      WHEN 'offre_retiree' THEN d.motif
      WHEN 'classe_non_constituee' THEN d.motif
      WHEN 'refus_direction' THEN d.motif
      WHEN 'deja_en_classe' THEN d.motif
      ELSE NULL
    END,
    coalesce((
      SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
               'jour_iso', extract(isodow FROM x.heure_foyer)::integer,
               'heure', extract(hour FROM x.heure_foyer)::integer,
               'minute', extract(minute FROM x.heure_foyer)::integer) ORDER BY x.position)
        FROM (SELECT i AS position,
                     (((pg_catalog.date_trunc('week', pg_catalog.now() AT TIME ZONE d.fuseau_iana))::date + (d.jours[i] - 1)
                       + pg_catalog.make_interval(hours => d.heures_locales[i], mins => coalesce(d.minutes_locales[i], 0)))
                      AT TIME ZONE d.fuseau_iana) AT TIME ZONE h.timezone AS heure_foyer
                FROM pg_catalog.generate_subscripts(d.jours, 1) AS positions(i)) AS x
    ), '[]'::jsonb),
    h.timezone,
    d.source = 'personnalisee',
    CASE WHEN d.etat = 'enseignant_affecte'
      THEN nullif(pg_catalog.btrim(pg_catalog.concat_ws(' ', enseignant.first_name, enseignant.last_name)), '')
      ELSE NULL
    END,
    CASE WHEN d.etat = 'enseignant_affecte' THEN CASE enseignant.gender
      WHEN 'female' THEN 'sayyida'
      WHEN 'male' THEN 'sayid'
      ELSE NULL
    END ELSE NULL END,
    CASE WHEN d.etat = 'enseignant_affecte' THEN (
      SELECT pg_catalog.min(s.started_at) AT TIME ZONE h.timezone
      FROM public.sessions s
      WHERE s.groupe_id = d.groupe_id
        AND s.deleted_at IS NULL
        AND s.started_at > pg_catalog.now()
    ) ELSE NULL END,
    d.etat IN ('refusee', 'retiree')
      AND NOT EXISTS (
        SELECT 1
        FROM public.groupe_membres gm
        WHERE gm.student_id = d.eleve_id
          AND gm.left_at IS NULL
      ),
    -- CY-S2 : la prise en charge, tant que la demande est envoyee (jamais le nom de la personne).
    d.etat = 'envoyee' AND d.prise_en_charge_le IS NOT NULL,
    CASE WHEN d.etat = 'envoyee' THEN d.prise_en_charge_le END,
    -- CY-S2 : l'autre creneau propose, en attente de reponse, a l'heure du foyer.
    CASE WHEN d.etat = 'envoyee' AND d.contre_proposition IS NOT NULL AND d.contre_proposition_reponse IS NULL
              AND private.moteur_fuseau_valide(d.contre_proposition ->> 'fuseau') IS NOT NULL THEN (
      SELECT pg_catalog.jsonb_build_object(
               'sorte', d.contre_proposition ->> 'sorte',
               'jours', pg_catalog.jsonb_agg(extract(isodow FROM y.t)::integer ORDER BY y.o),
               'heures_locales', pg_catalog.jsonb_agg(extract(hour FROM y.t)::integer ORDER BY y.o),
               'minutes_locales', pg_catalog.jsonb_agg(extract(minute FROM y.t)::integer ORDER BY y.o),
               'fuseau', h.timezone,
               'propose_le', private.cy_iso(d.contre_proposee_le),
               'echeance', private.cy_iso(d.contre_proposition_echeance),
               'echeance_depassee', d.contre_proposition_echeance < pg_catalog.now(),
               'reponse', NULL)
        FROM (SELECT j.o,
                     (((pg_catalog.date_trunc('week', pg_catalog.now() AT TIME ZONE (d.contre_proposition ->> 'fuseau')))::date
                        + (j.v::integer - 1)
                        + pg_catalog.make_interval(
                            hours => (d.contre_proposition -> 'heures_locales' ->> (j.o::integer - 1))::integer,
                            mins => coalesce((d.contre_proposition -> 'minutes_locales' ->> (j.o::integer - 1))::integer, 0)))
                      AT TIME ZONE (d.contre_proposition ->> 'fuseau')) AT TIME ZONE h.timezone AS t
                FROM pg_catalog.jsonb_array_elements_text(d.contre_proposition -> 'jours') WITH ORDINALITY j(v, o)) y
    ) END,
    CASE WHEN d.etat = 'envoyee' AND d.contre_proposition IS NOT NULL AND d.contre_proposition_reponse IS NULL
         THEN d.contre_proposition_echeance END,
    -- CY-S2 : la raison ecrite par la direction quand elle ferme la demande.
    CASE WHEN d.etat = 'refusee' AND d.fermee_par IS NOT NULL THEN d.fermeture_raison END
  FROM public.demandes_horaires_famille d
  JOIN public.profiles p ON p.id = d.eleve_id
  JOIN public.households h ON h.id = p.household_id
  LEFT JOIN public.groupes g ON g.id = d.groupe_id
  LEFT JOIN public.profiles enseignant ON enseignant.id = g.teacher_id
  WHERE (p.household_id = v_foyer OR p.id = v_moi)
    -- p.id = d.eleve_id : le controle porte sur le profil deja borne au foyer, pas sur chaque demande de la table.
    AND coalesce(public.peut_decrire_apprenant(p.id), false)
    AND p.deleted_at IS NULL
    AND h.status = 'active'
    AND h.deleted_at IS NULL
  ORDER BY d.created_at DESC, d.id;
END;
$f$;

-- ---------------------------------------------------------------------------
-- 2. Une demande en entier, pour la direction
-- ---------------------------------------------------------------------------
CREATE FUNCTION public.demande_creneau_direction(p_demande uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE SECURITY DEFINER
SET search_path = ''
SET jit = 'off'
AS $f$
DECLARE
  v_masque boolean := coalesce(public.agent_identite_masquee(), false);
  v_contact boolean;
  v_dossiers boolean;
  v_seuil integer := public.app_config_int('demandes_creneaux.seuil_ouverture', 2);
  v_origine text;
  v_cree_le timestamptz;
  v_prec uuid;
  v_file jsonb;
  v_ligne jsonb;
  v_eleve uuid;
  v_foyer uuid;
  v_annee smallint;
  v_photo boolean;
  v_langue_cours text;
  v_tit uuid;
  t public.profiles%ROWTYPE;
  v_fuseau text;
  v_cand uuid;
  v_courriel text;
  v_whatsapp text;
  v_d public.demandes_horaires_famille%ROWTYPE;
  v_v record;
  v_groupe jsonb := NULL;
  v_creer boolean := false;
  v_historique jsonb;
  v_gestes jsonb := '[]'::jsonb;
BEGIN
  PERFORM private.moteur_garde('classes.voir');
  IF p_demande IS NULL THEN
    RAISE EXCEPTION 'DemandeParametresInvalides' USING ERRCODE = '22023';
  END IF;
  SELECT b.origine, b.cree_le INTO v_origine, v_cree_le FROM private.cy_base() b WHERE b.id = p_demande LIMIT 1;
  IF NOT FOUND THEN
    RETURN NULL;
  END IF;
  v_contact := coalesce(private.a_capacite('eleves.voir_contact'), false);
  v_dossiers := coalesce(private.a_capacite('eleves.voir'), false);

  -- La ligne de la file, calculee par la file elle-meme : UNE ligne, lue par un curseur juste avant la demande
  -- ((cree_le, id) > (cree_le, identifiant precedent) ; rien ne tient entre les deux).
  v_prec := private.cy_uuid_precedent(p_demande);
  v_file := public.demandes_creneaux_direction('toutes',
              CASE WHEN v_prec IS NULL
                   THEN private.cy_iso(v_cree_le - interval '1 microsecond') || '|ffffffff-ffff-ffff-ffff-ffffffffffff'
                   ELSE private.cy_iso(v_cree_le) || '|' || v_prec::text END, 1);
  SELECT l INTO v_ligne FROM pg_catalog.jsonb_array_elements(v_file -> 'lignes') l WHERE l ->> 'id' = p_demande::text LIMIT 1;
  IF v_ligne IS NULL THEN
    RETURN NULL;
  END IF;

  -- L'enfant.
  v_eleve := (v_ligne -> 'eleve' ->> 'id')::uuid;
  SELECT p.household_id, sp.annee_naissance,
         private.photo_eleve_cle(sp.avatar_storage_key, p.photo_storage_key) IS NOT NULL, sp.langue_cours
    INTO v_foyer, v_annee, v_photo, v_langue_cours
    FROM public.profiles p
    LEFT JOIN public.student_profiles sp ON sp.profile_id = p.id AND sp.deleted_at IS NULL
   WHERE p.id = v_eleve;

  -- La famille : titulaire, fuseau du foyer ; les coordonnees seulement avec le droit, jamais sous masquage, tracees.
  IF v_foyer IS NOT NULL THEN
    v_tit := private.ge_titulaire_du_foyer(v_foyer);
    SELECT h.timezone INTO v_fuseau FROM public.households h WHERE h.id = v_foyer;
  END IF;
  IF v_tit IS NOT NULL THEN
    SELECT * INTO t FROM public.profiles x WHERE x.id = v_tit;
    IF v_contact AND NOT v_masque THEN
      v_courriel := public.courriel_adresse_profil(v_tit);
      SELECT c.id INTO v_cand FROM public.candidatures c
       WHERE c.type_code IN ('famille', 'eleve_adulte') AND c.profile_id = v_tit
       ORDER BY c.recue_le DESC, c.id DESC LIMIT 1;
      IF v_cand IS NOT NULL THEN
        SELECT k.telephone INTO v_whatsapp FROM public.candidature_contacts k WHERE k.candidature_id = v_cand;
      END IF;
      IF v_courriel IS NOT NULL OR v_whatsapp IS NOT NULL THEN
        PERFORM public.log_sensitive_access('demande_creneau_contact_lu', 'households', v_foyer::text,
          pg_catalog.jsonb_build_object('demande', p_demande, 'champs', pg_catalog.jsonb_build_array('courriel', 'whatsapp')));
      END IF;
    END IF;
  END IF;

  -- L'historique : l'envoi, puis les gestes faits sur la demande (journal des gestes), du plus ancien au plus recent.
  SELECT pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('geste', 'envoyee', 'le', private.cy_iso(v_cree_le),
           'par', NULL, 'parAgent', false, 'issue', 'fait', 'motif', NULL))
         || coalesce(pg_catalog.jsonb_agg(private.ge_journal_json(j.id, v_masque)
              || pg_catalog.jsonb_build_object(
                   'le', private.cy_iso(j.cree_le),
                   'creneau', CASE WHEN j.geste = 'contre_proposer'
                                   THEN (j.details -> 'contre_proposition') - 'enseignants' - 'places_restantes' END,
                   'reponse', j.details ->> 'reponse')
              ORDER BY j.cree_le, j.id), '[]'::jsonb)
    INTO v_historique
    FROM private.ge_journal j
   WHERE j.cible_type = 'demande' AND j.cible_id = p_demande AND j.issue = 'fait';

  -- Le creneau compatible et les gestes permis.
  IF v_origine = 'avant_vitrine' THEN
    v_gestes := coalesce(v_ligne -> 'gestes', '[]'::jsonb);
  ELSE
    SELECT d.* INTO v_d FROM public.demandes_horaires_famille d WHERE d.id = p_demande;
    IF v_d.etat = 'envoyee' THEN
      -- La cle de la demande sans parcourir toutes les demandes vivantes (meme calcul que private.cy_vivantes).
      SELECT private.cy_cle_demande(p_demande) AS cle, v_d.type_public, v_d.langue_code AS langue, p.gender::text AS genre,
             sp.cohorte
        INTO v_v
        FROM public.profiles p
        LEFT JOIN public.student_profiles sp ON sp.profile_id = p.id AND sp.deleted_at IS NULL
       WHERE p.id = v_d.eleve_id AND p.deleted_at IS NULL;
      IF v_v.cle IS NOT NULL THEN
        SELECT pg_catalog.jsonb_build_object(
                 'cle', pg_catalog.md5(v_v.cle),
                 'nb_demandes', pg_catalog.count(*)::integer,
                 'familles', pg_catalog.count(DISTINCT coalesce(fp.household_id, w.eleve_id))::integer,
                 'seuil', v_seuil,
                 -- Les 50 plus anciennes seulement (le nombre total est nb_demandes) : la reponse reste bornee.
                 'demandes', coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                    'id', w.id, 'cree_le', private.cy_iso(w.cree_le), 'etat', w.etat_cy,
                    'eleve', pg_catalog.jsonb_build_object('id', w.eleve_id,
                      'prenom', CASE WHEN v_masque THEN NULL ELSE fp.first_name END))
                    ORDER BY w.cree_le, w.id) FILTER (WHERE w.rang <= 50), '[]'::jsonb),
                 'demandes_tronquees', pg_catalog.count(*) > 50)
          INTO v_groupe
          FROM (SELECT x.id, x.cree_le, x.etat_cy, x.eleve_id,
                       pg_catalog.row_number() OVER (ORDER BY x.cree_le, x.id) AS rang
                  FROM private.cy_vivantes(v_v.type_public, v_v.langue, v_v.genre, v_v.cohorte) x
                 WHERE x.cle = v_v.cle) w
          LEFT JOIN public.profiles fp ON fp.id = w.eleve_id;
        v_creer := (v_groupe ->> 'nb_demandes')::integer >= v_seuil AND (v_groupe ->> 'familles')::integer >= 2;
        v_groupe := v_groupe || pg_catalog.jsonb_build_object(
                      'seuil_atteint', (v_groupe ->> 'nb_demandes')::integer >= v_seuil, 'creer_possible', v_creer);
      END IF;
      v_gestes := CASE WHEN v_d.prise_en_charge_le IS NULL THEN '["prendre_en_charge"]'::jsonb ELSE '[]'::jsonb END
                  || CASE WHEN v_d.contre_proposition IS NULL OR v_d.contre_proposition_reponse IS NOT NULL
                          THEN '["contre_proposer"]'::jsonb ELSE '[]'::jsonb END
                  || '["fermer_demande"]'::jsonb
                  || CASE WHEN v_d.source = 'classe' THEN '["placer_choix_classe"]'::jsonb ELSE '[]'::jsonb END
                  || CASE WHEN v_creer THEN '["creer_classe_depuis_demandes"]'::jsonb ELSE '[]'::jsonb END;
    END IF;
  END IF;

  RETURN v_ligne || pg_catalog.jsonb_build_object(
    'version', 1,
    'eleve', coalesce(v_ligne -> 'eleve', '{}'::jsonb) || pg_catalog.jsonb_build_object(
       'photo', coalesce(v_photo, false),
       'annee_naissance', v_annee,
       'age', CASE WHEN v_annee IS NOT NULL
                   THEN extract(year FROM pg_catalog.now() AT TIME ZONE 'Europe/Paris')::integer - v_annee END,
       'langue_cours', v_langue_cours),
    'famille', coalesce(v_ligne -> 'famille', '{}'::jsonb) || pg_catalog.jsonb_build_object(
       'fuseau', v_fuseau,
       'titulaire', CASE WHEN v_tit IS NULL THEN NULL ELSE pg_catalog.jsonb_build_object('id', t.id,
          'prenom', CASE WHEN v_masque THEN NULL ELSE t.first_name END,
          'nom', CASE WHEN v_masque THEN NULL ELSE t.last_name END,
          'langue', t.langue_communication,
          'courriel', v_courriel, 'whatsapp', v_whatsapp) END,
       'contact_permis', v_contact AND NOT v_masque),
    'a_la_minute', v_origine = 'demande' AND NOT private.cy_minutes_nulles(v_d.minutes_locales::integer[]),
    'creneau_groupe', v_groupe,
    'historique', v_historique,
    'gestes', v_gestes,
    'liens', pg_catalog.jsonb_build_object(
       'dossier_eleve', CASE WHEN v_dossiers THEN v_eleve END,
       'dossier_famille', CASE WHEN v_dossiers THEN v_foyer END));
END;
$f$;

-- ---------------------------------------------------------------------------
-- 3. Catalogue, droits, commentaires
-- ---------------------------------------------------------------------------
INSERT INTO private.gestes_catalogue (nom, capacite, rubrique, description, parametres, lecture, agent, lot) VALUES
  ('demande_creneau_direction', 'classes.voir', 'classes',
   'Lire une demande de creneau en entier : enfant, famille, creneau chez la famille et a Paris, origine, historique, creneau compatible, gestes permis',
   '[{"nom":"p_demande","type":"uuid","requis":true,"sens":"la demande (de creneau ou d''avant la vitrine)"}]'::jsonb,
   true, 'agir', 'CY-S2');

DO $droits$
DECLARE
  v_f pg_catalog.regprocedure;
  v_role text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'public.suivi_demandes_horaires_foyer_v2()'::pg_catalog.regprocedure,
    'public.demande_creneau_direction(uuid)'::pg_catalog.regprocedure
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
END
$droits$;

COMMENT ON FUNCTION public.suivi_demandes_horaires_foyer_v2() IS
  'CY-S2: guard_type=COMPTE_FAMILLE+peut_decrire_apprenant; owner=postgres; search_path=""; STABLE, lecture seule; date=2026-12-03. Le suivi des demandes de la famille (colonnes de suivi_demandes_horaires_foyer) avec la prise en charge, l''autre creneau propose a l''heure du foyer, son echeance et la raison de fermeture.';
COMMENT ON FUNCTION public.demande_creneau_direction(uuid) IS
  'CY-S2: guard_type=CAPACITE:classes.voir; owner=postgres; search_path=""; VOLATILE (trace la lecture des coordonnees, eleves.voir_contact); date=2026-12-03. Une demande de creneau en entier pour la direction.';

DO $postflight$
DECLARE
  v_role text;
BEGIN
  IF (SELECT p.provolatile FROM pg_catalog.pg_proc p WHERE p.oid = 'public.suivi_demandes_horaires_foyer_v2()'::pg_catalog.regprocedure) <> 's'
     OR (SELECT p.provolatile FROM pg_catalog.pg_proc p WHERE p.oid = 'public.demande_creneau_direction(uuid)'::pg_catalog.regprocedure) <> 'v' THEN
    RAISE EXCEPTION 'CY-S2 : volatilite inattendue';
  END IF;
  FOREACH v_role IN ARRAY ARRAY['public', 'anon', 'service_role', 'agent_ro'] LOOP
    IF (v_role = 'public' OR EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role))
       AND (pg_catalog.has_function_privilege(v_role, 'public.suivi_demandes_horaires_foyer_v2()'::pg_catalog.regprocedure, 'EXECUTE')
            OR pg_catalog.has_function_privilege(v_role, 'public.demande_creneau_direction(uuid)'::pg_catalog.regprocedure, 'EXECUTE')) THEN
      RAISE EXCEPTION 'CY-S2 : % peut executer une lecture de ce lot', v_role;
    END IF;
  END LOOP;
  IF NOT pg_catalog.has_function_privilege('authenticated', 'public.suivi_demandes_horaires_foyer_v2()'::pg_catalog.regprocedure, 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.demande_creneau_direction(uuid)'::pg_catalog.regprocedure, 'EXECUTE') THEN
    RAISE EXCEPTION 'CY-S2 : authenticated doit executer les lectures de ce lot';
  END IF;
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
              WHERE p.oid IN ('public.suivi_demandes_horaires_foyer_v2()'::pg_catalog.regprocedure,
                              'public.demande_creneau_direction(uuid)'::pg_catalog.regprocedure)
                AND NOT (p.prosecdef AND p.proowner = 'postgres'::pg_catalog.regrole
                         AND coalesce(p.proconfig @> ARRAY['search_path=""'], false))) THEN
    RAISE EXCEPTION 'CY-S2 : proprietaire, SECURITY DEFINER ou search_path inattendu';
  END IF;
  IF (SELECT pg_catalog.count(*) FROM private.gestes_catalogue g WHERE g.lot = 'CY-S2') <> 1 THEN
    RAISE EXCEPTION 'CY-S2 : catalogue des gestes';
  END IF;
END
$postflight$;
