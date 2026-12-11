-- RESTES-CL, premiere partie (R-07, 11/12/2026) : les restes de CL-SANS-PROF et de CY-S2 / CY-E2 notes le 04/12/2026
-- (docs/current/RESTE-A-FAIRE-2026-12-01.md, mise a jour du 04/12, "Limites connues").
-- Directeur, 01/12/2026 : "je dois pouvoir creer une classe sans prof" ; "quand je clique sur la notif [...] ca ne
-- permet pas de visualiser totalement". Directeur, 11/12/2026 : finir tous les lots, il testera a la fin.
--
-- Ce que pose ce fichier (additif, rejouable ; toutes les fonctions par CREATE OR REPLACE) :
--   a) La notification poussee d'UNE demande de creneau ouvre la demande, plus la liste. La destination d'une notification
--      est copiee dans la file d'envoi poussee a l'insertion : elle doit donc etre la bonne des la creation. La contrainte
--      notifications_destination_check admet /admin/operations/demandes-creneaux/<uuid> (reecriture du CHECK, rien
--      d'autre) ; private.cy_nouvelle_demande (la notification d'une nouvelle demande) et private.cy_notifier_groupe (les autres
--      notifications regroupees : reponse de la famille, annulation, attente) posent cette adresse quand la notification ne regroupe qu'une demande (nb = 1,
--      la regle de demande_id), et rend l'adresse de la page des qu'elle en regroupe plusieurs. Les notifications deja
--      posees gardent leur adresse (la cloche les resout encore cote application).
--   b) "Attente depassee" sur la page d'une demande : la ligne de la file rendait deja attente_depassee ; la lecture
--      d'une demande en entier (public.demande_creneau_direction) rend en plus alerte_heures (reglage
--      demandes_creneaux.alerte_heures, 48 par defaut) pour que l'ecran dise le delai prevu.
--   c) public.groupes_admin() : jointure externe sur l'enseignant. Une classe sans enseignant (teacher_id nul) est
--      rendue, avec un enseignant nul ; elle etait invisible, donc introuvable par un lien direct (dette CL-E3).
--   d) "Affecter un enseignant" (public.affecter_enseignant_classe_c11bis) n'exige plus de disponibilite declaree a
--      l'horaire de la classe : tout le reste du predicat reste exige. private.cl_disponibilite_manque dit si l'heure
--      n'etait pas declaree ; public.changer_enseignant_classe le rend dans la reponse (sansDisponibilite) et dans le
--      journal du geste, pour que l'ecran avertisse au lieu de refuser. Le deplacement d'une classe qui a deja son
--      enseignant garde son controle de disponibilite (declencheurs inchanges).
--
-- CE QUI EST FAUX, INCONNU OU NON PROUVE
--   * Rien n'est essaye par le directeur en production.
--   * Une notification poussee deja envoyee ou deja dans la file garde son adresse d'avant (la liste).
--   * Une demande ancienne (avant la vitrine) n'a pas de notification propre : inchangee.
--   * Le predicat d'affectation compte encore a l'heure pleine pour les disponibilites et les collisions : voir la
--     migration suivante (RESTES-CL, horaires a la minute).
--   * Les fonctions legacy affecter_enseignant_classe et enseignants_pour_classe (classes "en attente enseignant" de
--     l'ancien parcours) exigent encore la disponibilite : aucun ecran ne les appelle (le geste passe par
--     changer_enseignant_classe).
--
-- Une seule reecriture de CHECK (le mot qui l'efface apparait une fois, dans cette reecriture) ; aucune ligne de table
-- n'est supprimee. Sans BEGIN ni COMMIT de premier niveau. Aucun caractere non ASCII dans le code executable.

CREATE TEMP TABLE rcl1_empreintes (signature text PRIMARY KEY, avant text NOT NULL, apres text NOT NULL);
INSERT INTO rcl1_empreintes (signature, avant, apres) VALUES
  ('private.cy_nouvelle_demande(uuid)', 'e96850c11805319c9f8451f11e54c25f', 'fdea723f342249c4ba4ac29341bfa6c5'),
  ('private.cy_notifier_groupe(text,uuid,jsonb,jsonb)', '50e53590f8f68a634d9bd308162de2d6', '266f0c10f98a3ba9ea6035608b7f0888'),
  ('public.demande_creneau_direction(uuid)', '89fb9fdf8e28b2371128f598a49176af', '03ddd9784108934a8d96eab6ecd2959d'),
  ('public.groupes_admin()', 'b975db1bd5a8bcd4bb421a0572c46447', 'c0d38ca6f260b09f212d16a10ab4b51b'),
  ('public.affecter_enseignant_classe_c11bis(uuid,uuid)', '7c5c96560dde6be2513cce09b8bbe6cb', 'b819d0e165b94ada6c444f1ca72534a2'),
  ('public.changer_enseignant_classe(uuid,uuid,text,uuid)', 'c113f432558612bfeba26c143bf2efb0', '856b19ca6433c23df2517cbe338c5f9d');

DO $preflight$
DECLARE
  v_ligne record;
  v_vu text;
BEGIN
  FOR v_ligne IN SELECT * FROM rcl1_empreintes LOOP
    IF pg_catalog.to_regprocedure(v_ligne.signature) IS NULL THEN
      RAISE EXCEPTION 'RESTES-CL 1 : % est absente', v_ligne.signature;
    END IF;
    SELECT pg_catalog.md5(p.prosrc) INTO v_vu FROM pg_catalog.pg_proc p
     WHERE p.oid = pg_catalog.to_regprocedure(v_ligne.signature);
    -- Une fonction deja retouchee par ce fichier (rejeu) porte l'empreinte "apres" ; sinon, celle relue "avant".
    IF v_vu IS DISTINCT FROM v_ligne.avant AND v_vu IS DISTINCT FROM v_ligne.apres THEN
      RAISE EXCEPTION 'RESTES-CL 1 : % n''est ni celle relue (md5 %) ni celle posee par ce fichier (md5 %), mais %',
        v_ligne.signature, v_ligne.avant, v_ligne.apres, v_vu;
    END IF;
  END LOOP;
  IF pg_catalog.to_regprocedure('app_private.verifier_affectation_enseignant(uuid,uuid,boolean)') IS NULL
     OR pg_catalog.to_regprocedure('app_private.verifier_affectation_enseignant_base(uuid,uuid,boolean)') IS NULL
     OR pg_catalog.to_regprocedure('private.push1_ajouter(uuid,text,jsonb,text,text)') IS NULL
     OR pg_catalog.to_regprocedure('private.cl_phase(uuid,date)') IS NULL THEN
    RAISE EXCEPTION 'RESTES-CL 1 : installer d''abord CL-S1, CL-S3 et CY-S2';
  END IF;
END
$preflight$;

-- ---------------------------------------------------------------------------
-- 1. (a) La destination d'une demande
-- ---------------------------------------------------------------------------
DO $notifications$
DECLARE
  v_de text := (SELECT pg_catalog.pg_get_constraintdef(c.oid) FROM pg_catalog.pg_constraint c
                 WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass AND c.conname = 'notifications_destination_check');
BEGIN
  IF v_de IS NULL OR v_de !~ '^CHECK \(.*\)$' THEN
    RAISE EXCEPTION 'RESTES-CL 1 : forme inattendue du CHECK notifications_destination_check';
  END IF;
  IF pg_catalog.strpos(v_de, 'demandes-creneaux/') > 0 THEN
    RETURN;
  END IF;
  -- "CHECK (expr)" : l'expression installee est reprise telle quelle, puis OR la forme nouvelle.
  v_de := pg_catalog.substr(v_de, 7);
  EXECUTE pg_catalog.format(
    'ALTER TABLE public.notifications DROP CONSTRAINT notifications_destination_check, '
    'ADD CONSTRAINT notifications_destination_check CHECK (%s OR (destination ~ %L)) NOT VALID',
    v_de, '^/admin/operations/demandes-creneaux/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$');
END
$notifications$;
ALTER TABLE public.notifications VALIDATE CONSTRAINT notifications_destination_check;

CREATE OR REPLACE FUNCTION private.cy_nouvelle_demande(p_demande uuid)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_p uuid;
  v_id uuid;
  v_n integer := 0;
BEGIN
  FOR v_p IN SELECT d FROM private.cy_direction() d LOOP
    PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('cy_nouvelles:' || v_p::text, 0));
    SELECT n.id INTO v_id
      FROM public.notifications n
     WHERE n.destinataire = v_p AND n.evenement = 'creneaux_nouvelles_demandes'
       AND n.lu_le IS NULL AND n.ecartee_le IS NULL
     ORDER BY n.cree_le DESC LIMIT 1;
    IF v_id IS NOT NULL THEN
      UPDATE public.notifications n
         SET params = n.params || pg_catalog.jsonb_build_object(
                        'nb', coalesce((n.params ->> 'nb')::integer, 1) + 1,
                        'derniere_id', p_demande, 'derniere_le', private.cy_iso(pg_catalog.now())),
             -- RESTES-CL R-07a : regroupee (deux demandes ou plus), la notification ouvre la page.
             destination = '/admin/operations/demandes-creneaux',
             cree_le = pg_catalog.now()
       WHERE n.id = v_id;
      v_n := v_n + 1;
    ELSE
      v_n := v_n + private.push1_ajouter(v_p, 'creneaux_nouvelles_demandes',
               pg_catalog.jsonb_build_object('nb', 1, 'depuis', private.cy_iso(pg_catalog.now()),
                 'derniere_id', p_demande, 'derniere_le', private.cy_iso(pg_catalog.now()), 'portee', 'direction'),
               -- RESTES-CL R-07a : une seule demande, la notification (et la file poussee) ouvre cette demande.
               '/admin/operations/demandes-creneaux/' || p_demande::text, 'cy_nouvelles:' || pg_catalog.gen_random_uuid()::text);
    END IF;
  END LOOP;
  RETURN v_n;
END;
$function$;

CREATE OR REPLACE FUNCTION private.cy_notifier_groupe(p_evenement text, p_demande uuid, p_ajouts jsonb, p_fixes jsonb)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_p uuid;
  v_id uuid;
  v_avant jsonb;
  v_params jsonb;
  v_cle text;
  v_val jsonb;
  v_nb integer;
  v_dest text;
  v_n integer := 0;
BEGIN
  IF p_evenement IS NULL OR p_evenement NOT LIKE 'creneaux\_%' THEN
    RAISE EXCEPTION 'CY-S2 : evenement regroupe inconnu %', p_evenement USING ERRCODE = '22023';
  END IF;
  FOR v_p IN SELECT d FROM private.cy_direction() d LOOP
    PERFORM pg_catalog.pg_advisory_xact_lock(
      pg_catalog.hashtextextended('cy_groupe:' || p_evenement || ':' || v_p::text, 0));
    v_id := NULL;
    v_avant := NULL;
    SELECT n.id, n.params INTO v_id, v_avant
      FROM public.notifications n
     WHERE n.destinataire = v_p AND n.evenement = p_evenement AND n.params ? 'groupe'
       AND n.lu_le IS NULL AND n.ecartee_le IS NULL AND n.geste_fait_le IS NULL
     ORDER BY n.cree_le DESC, n.id DESC LIMIT 1;
    v_params := coalesce(v_avant, '{}'::jsonb);
    FOR v_cle, v_val IN SELECT e.key, e.value FROM pg_catalog.jsonb_each(coalesce(p_ajouts, '{}'::jsonb)) e LOOP
      v_params := v_params || pg_catalog.jsonb_build_object(v_cle,
                    coalesce((v_params ->> v_cle)::integer, 0) + coalesce((v_val #>> '{}')::integer, 0));
    END LOOP;
    IF coalesce(p_fixes, '{}'::jsonb) ? 'nb' THEN
      v_nb := (p_fixes ->> 'nb')::integer;
    ELSE
      v_nb := coalesce((v_avant ->> 'nb')::integer, 0) + 1;
    END IF;
    v_params := v_params || coalesce(p_fixes, '{}'::jsonb) || pg_catalog.jsonb_build_object(
                  'groupe', true, 'nb', v_nb,
                  'demande_id', CASE WHEN v_nb = 1 THEN p_demande END,
                  'derniere_id', p_demande, 'derniere_le', private.cy_iso(pg_catalog.now()),
                  'depuis', coalesce(v_avant ->> 'depuis', private.cy_iso(pg_catalog.now())),
                  'portee', 'direction');
    -- RESTES-CL R-07a : une notification d'UNE seule demande ouvre cette demande, aussi par la notification poussee
    -- (la destination est copiee dans la file d'envoi) ; des qu'elle en regroupe plusieurs, elle ouvre la page.
    v_dest := CASE WHEN v_nb = 1 AND p_demande IS NOT NULL
                   THEN '/admin/operations/demandes-creneaux/' || p_demande::text
                   ELSE '/admin/operations/demandes-creneaux' END;
    IF v_id IS NOT NULL THEN
      UPDATE public.notifications n SET params = v_params, destination = v_dest, cree_le = pg_catalog.now() WHERE n.id = v_id;
      v_n := v_n + 1;
    ELSE
      v_n := v_n + private.push1_ajouter(v_p, p_evenement, v_params, v_dest,
               'cy_groupe:' || p_evenement || ':' || pg_catalog.gen_random_uuid()::text);
    END IF;
  END LOOP;
  RETURN v_n;
END;
$function$;

-- ---------------------------------------------------------------------------
-- 2. (b) Le delai prevu, rendu avec la demande
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.demande_creneau_direction(p_demande uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
 SET jit TO 'off'
AS $function$
DECLARE
  v_masque boolean := coalesce(public.agent_identite_masquee(), false);
  v_contact boolean;
  v_dossiers boolean;
  v_seuil integer := public.app_config_int('demandes_creneaux.seuil_ouverture', 2);
  v_alerte integer := public.app_config_int('demandes_creneaux.alerte_heures', 48);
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
    'alerte_heures', v_alerte,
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
$function$;

-- ---------------------------------------------------------------------------
-- 3. (c) Une classe sans enseignant est rendue par groupes_admin()
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.groupes_admin()
 RETURNS TABLE(groupe_id uuid, libelle text, type_public text, seuil_max smallint, teacher_id uuid, teacher_immutable_id text, teacher_prenom text, teacher_nom text, weekday smallint, hour_local smallint, nombre_membres integer, actif boolean, created_at timestamp with time zone, timezone_iana text, couleur_jeton smallint, nom_cours text, programme_niveau_id uuid)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select
    g.id,
    g.libelle,
    g.type_public,
    g.seuil_max,
    g.teacher_id,
    p.immutable_id,
    case when public.agent_identite_masquee() then null else p.first_name end,
    case when public.agent_identite_masquee() then null else p.last_name end,
    g.weekday,
    g.hour_local,
    (select count(*)::int from public.groupe_membres m where m.groupe_id = g.id and m.left_at is null),
    g.ended_at is null,
    g.created_at,
    g.timezone_iana,
    g.couleur_jeton,
    g.nom_cours,
    g.programme_niveau_id
  from public.groupes g
  left join public.profiles p on p.id = g.teacher_id
  where public.app_role() = 'admin' and public.app_account_valid()
  order by (g.ended_at is not null), g.created_at desc;
$function$;

-- ---------------------------------------------------------------------------
-- 4. (d) Affecter un enseignant sans disponibilite declaree : on avertit
-- ---------------------------------------------------------------------------
-- Dit si la disponibilite declaree de l'enseignant ne couvre pas l'horaire de la classe : le meme predicat que
-- l'affectation, passe avec la disponibilite exigee, dont on ne retient que le refus "enseignant non disponible". Tout
-- autre refus est laisse a l'affectation, qui le leve. Sans effet d'ecriture.
CREATE OR REPLACE FUNCTION private.cl_disponibilite_manque(p_classe uuid, p_enseignant uuid)
RETURNS boolean
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $f$
BEGIN
  BEGIN
    PERFORM app_private.verifier_affectation_enseignant_base(p_classe, p_enseignant, true);
  EXCEPTION WHEN OTHERS THEN
    RETURN SQLSTATE = 'P0001' AND SQLERRM LIKE 'enseignant non disponible%';
  END;
  RETURN false;
END;
$f$;

CREATE OR REPLACE FUNCTION public.affecter_enseignant_classe_c11bis(p_groupe_id uuid, p_teacher_profile_id uuid)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_groupe public.groupes%ROWTYPE;
BEGIN
  IF NOT coalesce(
       private.a_capacite('classes.gerer'),
       false
     ) THEN
    RAISE EXCEPTION 'affectation reservee a l''administration'
      USING ERRCODE = '42501';
  END IF;
  IF p_groupe_id IS NULL OR p_teacher_profile_id IS NULL THEN
    RAISE EXCEPTION 'affectation reservee a l''administration'
      USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_groupe FROM public.groupes
   WHERE id = p_groupe_id
   FOR UPDATE;
  IF NOT FOUND OR v_groupe.ended_at IS NOT NULL THEN
    RAISE EXCEPTION 'classe indisponible';
  END IF;
  IF v_groupe.teacher_id IS NOT NULL THEN
    -- Rejeu du meme choix (reponse perdue, puis nouvel appui comme l'ecran le
    -- demande) : l'enseignant demande est deja en place et les familles ont
    -- ete prevenues par le premier appel. Rien n'est reecrit, ni seance, ni
    -- audit, ni notification : 'affecte', comme la premiere fois. Un autre
    -- enseignant deja confirme : 'deja_affecte', rien ne change.
    IF v_groupe.teacher_id = p_teacher_profile_id
       AND v_groupe.etat = 'active' THEN
      RETURN 'affecte';
    END IF;
    RETURN 'deja_affecte';
  END IF;
  IF v_groupe.etat <> 'en_attente_enseignant' THEN
    RAISE EXCEPTION 'classe indisponible';
  END IF;

  -- C-04, C-05, C-07 et verrou par enseignant (R8) : leve sur refus, avant
  -- toute ecriture.
  -- RESTES-CL R-07d (directeur, 01/12/2026 : je dois pouvoir creer une classe sans prof) : la disponibilite declaree
  -- n'est plus exigee ; tout le reste du predicat l'est (compte, langue, genre, plafonds, collisions, recrutement).
  -- changer_enseignant_classe dit a la direction que l'heure n'etait pas declaree.
  PERFORM app_private.verifier_affectation_enseignant(
    p_groupe_id, p_teacher_profile_id, false
  );

  -- Declencheurs : seances (0055), demandes classe_validee vers
  -- enseignant_affecte (0085), eleve adulte prevenu (0078).
  UPDATE public.groupes
     SET teacher_id = p_teacher_profile_id, etat = 'active'
   WHERE id = p_groupe_id;

  PERFORM public.log_sensitive_access(
    'enseignant_affecte_classe', 'groupes', p_groupe_id::text,
    pg_catalog.jsonb_build_object('teacher_id', p_teacher_profile_id)
  );

  -- Tuteur principal de chaque foyer de la classe : heure locale du foyer,
  -- premiere seance future (correctif M-b de 0075).
  INSERT INTO public.notifications
    (destinataire, foyer_id, evenement, params, destination)
  SELECT DISTINCT h.primary_guardian_id, h.id, 'enseignant_affecte',
         pg_catalog.jsonb_build_object(
           'groupe_id', p_groupe_id,
           'debut_local', pg_catalog.to_char(s.started_at AT TIME ZONE h.timezone,
                                             'YYYY-MM-DD"T"HH24:MI:SS')
         ),
         '/tuteur/demandes'
    FROM public.groupe_membres gm
    JOIN public.profiles p ON p.id = gm.student_id
    JOIN public.households h ON h.id = p.household_id
    JOIN public.sessions s ON s.groupe_id = gm.groupe_id AND s.deleted_at IS NULL
   WHERE gm.groupe_id = p_groupe_id
     AND gm.left_at IS NULL
     AND h.primary_guardian_id IS NOT NULL
     AND s.started_at = (
       SELECT pg_catalog.min(s2.started_at) FROM public.sessions s2
        WHERE s2.groupe_id = p_groupe_id AND s2.deleted_at IS NULL
          AND s2.started_at > pg_catalog.now()
     );

  RETURN 'affecte';
END;
$function$;

CREATE OR REPLACE FUNCTION public.changer_enseignant_classe(p_classe uuid, p_enseignant uuid, p_motif text, p_cle uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_o jsonb;
  v_g public.groupes;
  v_r jsonb;
  v_t text;
  v_msg text;
  v_dt text;
  v_seances integer := 0;
  v_donnees jsonb;
  v_sans_dispo boolean := false;
BEGIN
  v_o := private.ge_ouvrir('changer_enseignant_classe', p_cle,
           pg_catalog.jsonb_build_object('classe', p_classe, 'enseignant', p_enseignant), p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  IF p_classe IS NULL OR p_enseignant IS NULL THEN
    RETURN private.ge_refuser('changer_enseignant_classe', v_o, 'parametre_invalide',
             pg_catalog.jsonb_build_object('champ', CASE WHEN p_classe IS NULL THEN 'p_classe' ELSE 'p_enseignant' END),
             'classe', p_classe);
  END IF;
  PERFORM private.ge_verrouiller('classe', p_classe);
  SELECT g.* INTO v_g FROM public.groupes g WHERE g.id = p_classe;
  IF NOT FOUND THEN
    RETURN private.ge_refuser('changer_enseignant_classe', v_o, 'introuvable',
             pg_catalog.jsonb_build_object('cible', 'classe'), 'classe', p_classe);
  END IF;
  IF v_g.ended_at IS NOT NULL THEN
    RETURN private.ge_refuser('changer_enseignant_classe', v_o, 'etat_incompatible',
             pg_catalog.jsonb_build_object('etat', 'fermee'), 'classe', p_classe);
  END IF;
  IF v_g.teacher_id = p_enseignant THEN
    RETURN private.ge_reponse(true, 'deja_fait', '{}'::pg_catalog.jsonb,
             pg_catalog.jsonb_build_object('classe', private.ge_pl_classe_json(p_classe), 'enseignant', p_enseignant));
  END IF;

  BEGIN
    IF v_g.teacher_id IS NULL THEN
      -- RESTES-CL R-07d : l'heure non declaree n'arrete plus l'affectation, elle se dit.
      v_sans_dispo := private.cl_disponibilite_manque(p_classe, p_enseignant);
      v_t := public.affecter_enseignant_classe_c11bis(p_classe, p_enseignant);
      IF v_t IS DISTINCT FROM 'affecte' THEN
        RAISE EXCEPTION 'classe indisponible';
      END IF;
    ELSE
      v_r := public.reaffecter_enseignant_classe(p_classe, p_enseignant, p_motif);
      v_seances := coalesce((v_r ->> 'seances')::integer, 0);
    END IF;
  EXCEPTION WHEN OTHERS THEN
    IF SQLSTATE IN ('42501', '40001', '40P01', '55P03', '57014') THEN
      RAISE;
    END IF;
    GET STACKED DIAGNOSTICS v_msg = MESSAGE_TEXT, v_dt = PG_EXCEPTION_DETAIL;
    RETURN private.ge_refuser('changer_enseignant_classe', v_o, private.cl_code_refus(v_msg),
             pg_catalog.jsonb_build_object('detail', pg_catalog.left(v_msg || coalesce(' : ' || v_dt, ''), 300), 'sqlstate', SQLSTATE),
             'classe', p_classe);
  END;

  v_donnees := pg_catalog.jsonb_build_object('classe', private.ge_pl_classe_json(p_classe),
                 'ancien', v_g.teacher_id, 'nouveau', p_enseignant, 'seancesReaffectees', v_seances,
                 'phase', private.cl_phase(p_classe, private.ge_jour()),
                 'sansDisponibilite', v_sans_dispo);
  RETURN private.ge_conclure('changer_enseignant_classe', p_cle, v_o, 'fait', '{}'::pg_catalog.jsonb, v_donnees,
           'classe', p_classe, NULL, p_motif,
           pg_catalog.jsonb_build_object('ancien', v_g.teacher_id, 'nouveau', p_enseignant, 'seances', v_seances,
                                         'premiere_affectation', v_g.teacher_id IS NULL,
                                         'sans_disponibilite', v_sans_dispo));
END;
$function$;

-- ---------------------------------------------------------------------------
-- 5. Droits de l'aide privee, empreintes F86 des commentaires, controle final
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_f pg_catalog.regprocedure := 'private.cl_disponibilite_manque(uuid,uuid)'::pg_catalog.regprocedure;
  v_role text;
BEGIN
  EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
  EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC', v_f);
  FOREACH v_role IN ARRAY ARRAY['anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
      EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM %I', v_f, v_role);
    END IF;
  END LOOP;
  EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v_f,
    'RESTES-CL: guard_type=PRIVATE_HELPER; owner=postgres; search_path=""; aucun droit pour les roles de l''API; date=2026-12-11. Dit si la disponibilite declaree ne couvre pas l''horaire d''une classe (avertissement de changer_enseignant_classe).');
END
$droits$;

DO $empreintes$
DECLARE
  f pg_catalog.regprocedure;
  v_com text;
BEGIN
  FOR f IN SELECT pg_catalog.to_regprocedure(e.signature) FROM rcl1_empreintes e LOOP
    v_com := pg_catalog.obj_description(f, 'pg_proc');
    IF v_com LIKE '%md5_functiondef=%' THEN
      v_com := pg_catalog.regexp_replace(v_com, 'md5_functiondef=[0-9A-Za-z_]+',
        'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(f)));
      EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', f, v_com);
    END IF;
  END LOOP;
END
$empreintes$;

DO $postflight$
DECLARE
  v_ligne record;
BEGIN
  FOR v_ligne IN SELECT * FROM rcl1_empreintes LOOP
    IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure(v_ligne.signature))
       IS DISTINCT FROM v_ligne.apres THEN
      RAISE EXCEPTION 'RESTES-CL 1 : % n''a pas l''empreinte attendue apres ce fichier', v_ligne.signature;
    END IF;
    IF NOT coalesce((SELECT p.prosecdef AND p.proconfig @> ARRAY['search_path=""']
                       FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure(v_ligne.signature)), false) THEN
      RAISE EXCEPTION 'RESTES-CL 1 : % doit etre SECURITY DEFINER avec search_path vide', v_ligne.signature;
    END IF;
  END LOOP;
  IF pg_catalog.has_function_privilege('anon', 'public.groupes_admin()', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.changer_enseignant_classe(uuid,uuid,text,uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.demande_creneau_direction(uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.cl_disponibilite_manque(uuid,uuid)', 'EXECUTE') THEN
    RAISE EXCEPTION 'RESTES-CL 1 : droits inattendus';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint c
                  WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass
                    AND c.conname = 'notifications_destination_check' AND c.convalidated
                    AND pg_catalog.strpos(pg_catalog.pg_get_constraintdef(c.oid), 'demandes-creneaux/') > 0) THEN
    RAISE EXCEPTION 'RESTES-CL 1 : le CHECK des destinations n''admet pas l''adresse d''une demande';
  END IF;
END
$postflight$;
