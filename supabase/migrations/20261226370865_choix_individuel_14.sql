DO $m$ DECLARE t text := $charge$
-- "A ouvrir" compte les classes a former : jamais un cours individuel.
CREATE OR REPLACE FUNCTION public.compteurs_gestion_eleves()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_acteur uuid;
  v_insc boolean := coalesce(private.a_capacite('inscriptions.voir'), false);
  v_el boolean := coalesce(private.a_capacite('eleves.voir'), false);
  v_cl boolean := coalesce(private.a_capacite('classes.voir'), false);
  v_jour date := private.ge_jour();
  v_ins jsonb := NULL;
  v_ele jsonb := NULL;
  v_cla jsonb := NULL;
  v_mes integer := 0;
BEGIN
  IF NOT (v_insc OR v_el OR v_cl) THEN
    RAISE EXCEPTION 'capacite requise : inscriptions.voir, eleves.voir ou classes.voir' USING ERRCODE = '42501';
  END IF;
  SELECT a.profile_id INTO v_acteur FROM private.ge_acteur() a;

  IF v_insc THEN
    v_ins := pg_catalog.jsonb_build_object(
      'aDecider', (SELECT pg_catalog.count(*)::integer FROM public.candidatures c
                    WHERE c.type_code IN ('famille', 'eleve_adulte') AND c.issue = 'en_cours' AND c.etape = 'recue'),
      'aCompleter', (SELECT pg_catalog.count(*)::integer FROM public.candidatures c
                      WHERE c.type_code IN ('famille', 'eleve_adulte') AND c.issue = 'en_cours'
                        AND c.etape = 'prequalification' AND c.etat = 'a_completer'),
      'interrompues', (SELECT pg_catalog.count(*)::integer
                         FROM public.households h
                         JOIN public.profiles t ON t.id = private.ge_titulaire_du_foyer(h.id) AND t.deleted_at IS NULL
                        WHERE h.deleted_at IS NULL
                          AND NOT EXISTS (SELECT 1 FROM public.candidatures c
                                           WHERE c.type_code IN ('famille', 'eleve_adulte') AND c.profile_id = t.id)
                          AND NOT EXISTS (SELECT 1 FROM public.profiles m
                                            JOIN public.student_profiles sp ON sp.profile_id = m.id AND sp.deleted_at IS NULL
                                           WHERE m.household_id = h.id AND m.deleted_at IS NULL)
                          AND NOT EXISTS (SELECT 1 FROM private.comptes_officiels o WHERE o.profile_id = t.id)));
  END IF;

  IF v_el THEN
    SELECT pg_catalog.jsonb_build_object(
             'sansClasse', pg_catalog.count(*) FILTER (WHERE e.phase = 'accepte_sans_classe')::integer,
             'enPause', pg_catalog.count(*) FILTER (WHERE e.phase = 'en_pause')::integer,
             'suspendus', pg_catalog.count(*) FILTER (WHERE e.phase = 'suspendu')::integer,
             'aSuivre', pg_catalog.count(*) FILTER (WHERE e.phase <> 'parti' AND sg.eleve_id IS NOT NULL)::integer)
      INTO v_ele
      FROM private.ge_eleves_phases(v_jour) e
      LEFT JOIN private.ge_signalees(v_jour) sg ON sg.eleve_id = e.eleve_id
     WHERE e.officiel AND NOT private.est_compte_test(e.eleve_id);
  END IF;

  IF v_cl THEN
    v_cla := pg_catalog.jsonb_build_object(
      'aOuvrir', (SELECT pg_catalog.count(DISTINCT d.eleve_id)::integer
                    FROM public.demandes_horaires_famille d
                   WHERE d.etat = 'envoyee' AND d.format = 'classe' AND NOT private.est_compte_test(d.eleve_id)
                     AND NOT EXISTS (SELECT 1 FROM public.groupe_membres gm
                                      WHERE gm.student_id = d.eleve_id AND gm.left_at IS NULL)),
      'seancesReportees', (SELECT pg_catalog.count(*)::integer
                             FROM public.seances_reportees sr
                             JOIN public.groupes g ON g.id = sr.groupe_id AND g.ended_at IS NULL AND NOT private.est_classe_test(g.id)
                            WHERE sr.seance_nouvelle_id IS NULL),
      'remplacementsNonPourvus', (SELECT pg_catalog.count(*)::integer
                                    FROM public.sessions s
                                   WHERE s.deleted_at IS NULL AND s.status IN ('planned', 'preflight')
                                     AND s.started_at > pg_catalog.now()
                                     AND EXISTS (SELECT 1 FROM public.remplacements_seance r
                                                  WHERE r.session_id = s.id AND r.evenement = 'absence_declaree')
                                     AND NOT EXISTS (SELECT 1 FROM public.remplacements_seance r
                                                      WHERE r.session_id = s.id AND r.evenement = 'remplacement_pris')),
      'aSurveiller', (SELECT pg_catalog.count(*)::integer FROM private.cl_etat(v_jour) e WHERE e.a_surveiller AND NOT private.est_classe_test(e.id)),
      'creneauxBrouillon', (SELECT pg_catalog.count(*)::integer FROM public.offres_horaires o WHERE o.etat = 'brouillon'));
  END IF;

  SELECT pg_catalog.count(*)::integer INTO v_mes
    FROM private.foyer_responsables r WHERE r.responsable_id = v_acteur AND r.clos_le IS NULL;

  RETURN pg_catalog.jsonb_build_object(
    'inscriptions', v_ins, 'eleves', v_ele || pg_catalog.jsonb_build_object('situations', private.ge_compteurs_situations(v_jour)), 'classes', v_cla,
    'mesDossiers', coalesce(v_mes, 0), 'calculeLe', pg_catalog.clock_timestamp());
END;
$function$;

-- La notification sur le telephone sait qu'il s'agit d'un cours individuel.
CREATE OR REPLACE FUNCTION public.push_reserver(p_lot integer DEFAULT 20)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_ids uuid[];
BEGIN
  -- Plus d'appareil actif : la ligne sort de la file, sans envoi.
  UPDATE public.push_sortants s
     SET statut = 'sans_appareil'
   WHERE s.statut = 'en_attente'
     AND NOT EXISTS (SELECT 1 FROM public.abonnements_push a
                      WHERE a.profile_id = s.destinataire AND a.retire_le IS NULL);

  WITH choisis AS (
    SELECT s.id FROM public.push_sortants s
     WHERE ((s.statut = 'en_attente' AND s.prochaine_tentative <= pg_catalog.now())
        OR (s.statut = 'envoi' AND s.reserve_le < pg_catalog.now() - interval '10 minutes'))
     -- 23/12/2026 : pendant une seance, rien qui ne la concerne pas ; la ligne reste en attente jusqu'a la sortie.
       AND NOT (private.push_attend_la_sortie(s.evenement) AND private.est_en_salle(s.destinataire))
     -- H3 : une diffusion (annonce) passe apres toute alerte.
     ORDER BY (s.evenement = 'annonce_direction'), s.prochaine_tentative
     LIMIT LEAST(GREATEST(coalesce(p_lot, 20), 1), 100)
     FOR UPDATE SKIP LOCKED
  ), pris AS (
    UPDATE public.push_sortants s
       SET statut = 'envoi', reserve_le = pg_catalog.now(), tentatives = s.tentatives + 1
      FROM choisis WHERE s.id = choisis.id
    RETURNING s.id
  )
  SELECT pg_catalog.array_agg(pris.id) INTO v_ids FROM pris;

  RETURN coalesce((
    SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
             'id', s.id,
             'evenement', s.evenement,
             'portee', s.portee,
             'destination', s.destination,
             'tag', s.tag,
             'langue', coalesce(pr.langue_communication, 'fr'),
             -- H23 : l'heure de la seance chez la personne, quand la notification la porte.
             'debut_local', n0.params ->> 'debut_local',
             -- "individuel" : ce qui est pret est un cours individuel, pas une classe.
             'format', n0.params ->> 'format',
             -- H25 : cette heure est celle de La Mecque, faute de fuseau enregistre.
             'heure_mecque', coalesce(n0.params -> 'heure_mecque' = 'true'::jsonb, false),
             -- H27 (19/12/2026) : pourquoi la seance est annulee ; le code (dit dans la langue de la personne), ou
             -- "libre" quand la direction a ecrit son texte (lu dans l'application, jamais sur un ecran verrouille).
             'motif_code', CASE WHEN s.evenement = 'seance_annulee' THEN
               coalesce(n0.params ->> 'motif_annulation_code',
                        CASE WHEN n0.params ? 'motif_annulation' THEN 'libre' END) END,
             -- Le nombre d'alertes ouvertes sous la meme etiquette.
             'nombre', CASE WHEN s.tag IS NULL THEN 1 ELSE GREATEST(1, (
               SELECT pg_catalog.count(*)::integer FROM public.notifications n
                 JOIN private.push_evenements e ON e.evenement = n.evenement
                WHERE n.destinataire = s.destinataire AND e.tag = s.tag
                  AND n.geste_requis AND n.geste_fait_le IS NULL AND n.ecartee_le IS NULL)) END,
             'abonnements', (
               SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                        'id', a.id, 'endpoint', a.endpoint, 'p256dh', a.p256dh, 'auth', a.auth)),
                      '[]'::jsonb)
                 FROM public.abonnements_push a
                WHERE a.profile_id = s.destinataire AND a.retire_le IS NULL
                  AND private.push_hote_autorise(a.endpoint)))
             ORDER BY (s.evenement = 'annonce_direction'), s.prochaine_tentative)
      FROM public.push_sortants s
      JOIN public.profiles pr ON pr.id = s.destinataire
      LEFT JOIN public.notifications n0 ON n0.id = s.notification_id
     WHERE s.id = ANY (v_ids)), '[]'::jsonb);
END;
$function$;

-- La mesure de l'inscription connait l'etape du choix : sans elle, un arret a cette etape ne se verrait pas.
CREATE OR REPLACE FUNCTION private.inscription_etapes()
 RETURNS TABLE(etape text, rang integer, groupe text)
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO ''
AS $function$
  SELECT v.etape, v.rang, v.groupe
    FROM (VALUES
      ('accueil_vue', 10, 'entree'),
      ('mode_courriel', 20, 'entree'),
      ('mode_google', 30, 'entree'),
      ('courriel_envoye', 40, 'entree'),
      ('code_saisi', 50, 'entree'),
      ('code_refuse', 55, 'entree'),
      ('connexion_reussie', 60, 'entree'),
      ('q_accueil', 100, 'questionnaire'),
      ('q_garde', 105, 'questionnaire'),
      ('q_enseigner', 110, 'questionnaire'),
      ('q_pour_qui', 115, 'questionnaire'),
      ('q_prenom', 120, 'questionnaire'),
      ('q_age', 125, 'questionnaire'),
      ('q_genre', 130, 'questionnaire'),
      ('q_famille', 135, 'questionnaire'),
      ('q_niveau', 140, 'questionnaire'),
      ('q_lecture', 145, 'questionnaire'),
      ('q_memorise', 150, 'questionnaire'),
      ('q_detail', 155, 'questionnaire'),
      ('q_objectif', 160, 'questionnaire'),
      ('q_depart', 165, 'questionnaire'),
      ('q_format', 167, 'questionnaire'),
      ('q_langue', 170, 'questionnaire'),
      ('q_langue_secours', 175, 'questionnaire'),
      ('q_chemin', 180, 'questionnaire'),
      ('q_recap', 185, 'questionnaire'),
      ('i_usage', 200, 'inscription'),
      ('i_identite', 210, 'inscription'),
      ('i_genre', 220, 'inscription'),
      ('i_telephone', 230, 'inscription'),
      ('i_recapitulatif', 240, 'inscription'),
      ('profil_cree', 300, 'suite'),
      ('creneau_choisi', 310, 'suite')
    ) AS v(etape, rang, groupe);
$function$;

-- L'empreinte ecrite dans le commentaire d'une fonction (F86) suit la fonction.
DO $emp$
DECLARE
  v record;
BEGIN
  FOR v IN SELECT p.oid::pg_catalog.regprocedure AS f, pg_catalog.obj_description(p.oid, 'pg_proc') AS c,
                  pg_catalog.md5(pg_catalog.pg_get_functiondef(p.oid)) AS m
             FROM pg_catalog.pg_proc p
            WHERE p.oid IN (pg_catalog.to_regprocedure('public.regroupements_c11bis_admin()'),
                            pg_catalog.to_regprocedure('public.creer_classe_depuis_regroupement(uuid,uuid,text)'),
                            pg_catalog.to_regprocedure('public.inscrire_titulaire(text,text,text,public.gender,text,boolean,jsonb,text,text,text)')) LOOP
    IF v.c ~ 'md5_functiondef=[0-9a-f]{32};' THEN
      EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v.f,
        pg_catalog.regexp_replace(v.c, 'md5_functiondef=[0-9a-f]{32};', 'md5_functiondef=' || v.m || ';'));
    END IF;
  END LOOP;
END
$emp$;
$charge$; BEGIN IF pg_catalog.md5(t) <> '2611a1ea22c540cdfc611b248fab5b69' THEN RAISE EXCEPTION 'morceau 14 : texte abime, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('public.enseignants_cours_individuel(uuid)')) IS DISTINCT FROM 'e0b797ede58259f0ff73820fc2d2ee83' THEN
  RAISE EXCEPTION 'morceau 14 : le morceau 13 n''est pas installe, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('private.inscription_etapes()')) = 'cf5987921561cf1a825773e12b180d9e' THEN
  RAISE EXCEPTION 'morceau 14 : deja installe, rien n''est refait'; END IF;
EXECUTE t; END $m$;
