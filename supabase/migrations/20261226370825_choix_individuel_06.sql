DO $m$ DECLARE t text := $charge$
-- La file de la direction : ce qui est individuel le dit, et porte son geste.
CREATE OR REPLACE FUNCTION public.demandes_creneaux_direction(p_etat text DEFAULT 'a_traiter'::text, p_curseur text DEFAULT NULL::text, p_taille integer DEFAULT 50)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
 SET jit TO 'off'
AS $function$
DECLARE
  v_masque boolean := coalesce(public.agent_identite_masquee(), false);
  v_etat text := coalesce(nullif(pg_catalog.btrim(p_etat), ''), 'a_traiter');
  v_alerte integer := public.app_config_int('demandes_creneaux.alerte_heures', 48);
  v_c_le timestamptz;
  v_c_id uuid;
  v_page record;
  v_ids uuid[];
  v_origines text[];
  v_n integer;
  v_fin boolean;
  v_ens jsonb;
  v_cles jsonb;
  v_lignes jsonb;
  v_compteurs jsonb;
  v_suivant text;
  v_familles jsonb;
BEGIN
  PERFORM private.moteur_garde('classes.voir');
  IF v_etat NOT IN ('a_traiter', 'prise_en_charge', 'contre_proposee', 'vivantes', 'placee', 'fermee', 'toutes', 'individuelles')
     OR p_taille IS NULL OR p_taille NOT BETWEEN 1 AND 100 THEN
    RAISE EXCEPTION 'DemandesParametresInvalides' USING ERRCODE = '22023';
  END IF;
  IF p_curseur IS NOT NULL THEN
    IF p_curseur !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:.]+Z\|[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
      RAISE EXCEPTION 'DemandesCurseurInvalide' USING ERRCODE = '22023';
    END IF;
    v_c_le := pg_catalog.split_part(p_curseur, '|', 1)::timestamptz;
    v_c_id := pg_catalog.split_part(p_curseur, '|', 2)::uuid;
  END IF;

  SELECT pg_catalog.jsonb_build_object(
           'a_traiter', pg_catalog.count(*) FILTER (WHERE b.etat_cy = 'a_traiter'),
           'prise_en_charge', pg_catalog.count(*) FILTER (WHERE b.etat_cy = 'prise_en_charge'),
           'contre_proposee', pg_catalog.count(*) FILTER (WHERE b.etat_cy = 'contre_proposee'),
           'vivantes', pg_catalog.count(*) FILTER (WHERE b.etat_cy IN ('a_traiter', 'prise_en_charge', 'contre_proposee')),
           'placee', pg_catalog.count(*) FILTER (WHERE b.etat_cy = 'placee'),
           'fermee', pg_catalog.count(*) FILTER (WHERE b.etat_cy = 'fermee'),
           'toutes', pg_catalog.count(*),
           'individuelles', pg_catalog.count(*) FILTER (WHERE b.etat_cy IN ('a_traiter', 'prise_en_charge', 'contre_proposee')
                                 AND b.id IN (SELECT d.id FROM public.demandes_horaires_famille d WHERE d.format = 'individuel')),
           'avant_vitrine', pg_catalog.count(*) FILTER (WHERE b.origine = 'avant_vitrine' AND b.etat_cy = 'a_traiter'),
           'attente_depassee', pg_catalog.count(*) FILTER (WHERE b.etat_cy = 'a_traiter'
                                 AND b.cree_le < pg_catalog.now() - pg_catalog.make_interval(hours => v_alerte)))
    INTO v_compteurs
    FROM private.cy_base() b;

  SELECT pg_catalog.array_agg(q.id ORDER BY q.cree_le, q.id), pg_catalog.array_agg(q.origine ORDER BY q.cree_le, q.id),
         pg_catalog.count(*)::integer
    INTO v_ids, v_origines, v_n
    FROM (SELECT b.id, b.origine, b.cree_le
            FROM private.cy_base() b
           WHERE (v_etat = 'toutes' OR b.etat_cy = v_etat
                  OR (v_etat = 'vivantes' AND b.etat_cy IN ('a_traiter', 'prise_en_charge', 'contre_proposee'))
                  OR (v_etat = 'individuelles' AND b.etat_cy IN ('a_traiter', 'prise_en_charge', 'contre_proposee')
                      AND b.id IN (SELECT d.id FROM public.demandes_horaires_famille d WHERE d.format = 'individuel')))
             AND (v_c_le IS NULL OR (b.cree_le, b.id) > (v_c_le, v_c_id))
           ORDER BY b.cree_le, b.id
           LIMIT p_taille + 1) q;
  v_n := coalesce(v_n, 0);
  v_fin := v_n <= p_taille;
  IF NOT v_fin THEN
    v_ids := v_ids[1:p_taille];
    v_origines := v_origines[1:p_taille];
  END IF;
  v_ids := coalesce(v_ids, ARRAY[]::uuid[]);

  -- Les enseignants disponibles (demandes vivantes de la page seulement) et les demandes vivantes par creneau compatible.
  v_ens := private.cy_enseignants(ARRAY(
             SELECT d.id FROM public.demandes_horaires_famille d WHERE d.id = ANY (v_ids) AND d.etat = 'envoyee'));
  -- CY-S2 : avec le nombre de familles distinctes du creneau (jamais "Creer la classe" pour une famille seule), parmi
  -- les seules demandes vivantes qui peuvent partager un creneau avec une ligne de la page : meme public, langue, genre et
  -- cohorte (la cle contient les quatre, tous non nuls), au lieu de recalculer toutes les demandes vivantes.
  SELECT coalesce(pg_catalog.jsonb_object_agg(x.cle, x.n), '{}'::jsonb),
         coalesce(pg_catalog.jsonb_object_agg(x.cle, x.f), '{}'::jsonb)
    INTO v_cles, v_familles
    FROM (SELECT v.cle, pg_catalog.count(*)::integer AS n,
                 pg_catalog.count(DISTINCT coalesce(fp.household_id, v.eleve_id))::integer AS f
            FROM (SELECT DISTINCT d.type_public, d.langue_code, p.gender::text AS genre, sp.cohorte
                    FROM public.demandes_horaires_famille d
                    JOIN public.profiles p ON p.id = d.eleve_id AND p.gender IS NOT NULL
                    JOIN public.student_profiles sp ON sp.profile_id = d.eleve_id AND sp.deleted_at IS NULL
                                                   AND sp.cohorte IS NOT NULL
                   WHERE d.id = ANY (v_ids) AND d.etat = 'envoyee') t
            CROSS JOIN LATERAL private.cy_vivantes(t.type_public, t.langue_code, t.genre, t.cohorte) v
            LEFT JOIN public.profiles fp ON fp.id = v.eleve_id
           WHERE v.cle IS NOT NULL GROUP BY v.cle) x;

  SELECT coalesce(pg_catalog.jsonb_agg(l.x ORDER BY l.o), '[]'::jsonb) INTO v_lignes
    FROM (
      -- Les demandes de creneau (place de la vitrine, creneau publie, classe existante).
      SELECT u.o, pg_catalog.jsonb_build_object(
               'id', d.id,
               'origine', 'demande',
               'source', d.source,
               'format', d.format,
               'individuel', CASE WHEN d.format = 'individuel' THEN pg_catalog.jsonb_build_object(
                  'duree_minutes', d.duree_minutes, 'seances_semaine', d.seances_semaine,
                  'prix_mineur', d.prix_mineur,
                  'devise', (private.fac_politique_au(pg_catalog.now()::date)).devise) END,
               'source_mots', CASE WHEN d.format = 'individuel' THEN 'Un cours individuel' ELSE CASE d.source
                  WHEN 'personnalisee' THEN U&'Une place de la vitrine'
                  WHEN 'offre' THEN U&'Un cr\00E9neau publi\00E9'
                  WHEN 'classe' THEN U&'Une classe existante' END END,
               'etat', k.etat_cy,
               'etat_base', d.etat,
               'cree_le', private.cy_iso(d.created_at),
               'attente_minutes', (extract(epoch FROM (pg_catalog.now() - d.created_at)) / 60)::bigint,
               'attente_depassee', k.etat_cy = 'a_traiter'
                                   AND d.created_at < pg_catalog.now() - pg_catalog.make_interval(hours => v_alerte),
               'eleve', pg_catalog.jsonb_build_object('id', d.eleve_id,
                  'prenom', CASE WHEN v_masque THEN NULL ELSE p.first_name END,
                  'nom', CASE WHEN v_masque THEN NULL ELSE p.last_name END,
                  'matricule', p.immutable_id, 'genre', p.gender::text,
                  'cohorte', sp.cohorte, 'niveau', coalesce(d.niveau_declare, sp.niveau_declare)),
               'famille', pg_catalog.jsonb_build_object('id', p.household_id,
                  'titulaire', CASE WHEN t.id IS NULL THEN NULL ELSE pg_catalog.jsonb_build_object('id', t.id,
                     'prenom', CASE WHEN v_masque THEN NULL ELSE t.first_name END,
                     'nom', CASE WHEN v_masque THEN NULL ELSE t.last_name END) END),
               'public', pg_catalog.jsonb_build_object('type_public', d.type_public,
                  'cote', private.of_cote(p.gender::text, d.type_public), 'tranche', sp.cohorte),
               'langue', d.langue_code,
               'creneau_famille', pg_catalog.jsonb_build_object('fuseau', d.fuseau_iana,
                  'duree', coalesce(d.duree_minutes::integer, app_private.duree_seance_minutes(NULL, d.type_public)),
                  'creneaux', (SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                                 'jour', d.jours[i], 'heure', d.heures_locales[i], 'minute', coalesce(d.minutes_locales[i], 0))
                                 ORDER BY d.jours[i], d.heures_locales[i]), '[]'::jsonb)
                                 FROM pg_catalog.generate_subscripts(d.jours, 1) i)),
               'creneau_paris', private.cy_creneau_paris(d.jours::integer[], d.heures_locales::integer[], d.minutes_locales::integer[], d.fuseau_iana),
               'pris_en_charge', CASE WHEN d.prise_en_charge_le IS NULL THEN NULL ELSE pg_catalog.jsonb_build_object(
                  'par', private.cy_personne(d.prise_en_charge_par), 'le', private.cy_iso(d.prise_en_charge_le)) END,
               'contre_proposition', CASE WHEN d.contre_proposition IS NULL THEN NULL ELSE d.contre_proposition
                  || pg_catalog.jsonb_build_object(
                       'propose_le', private.cy_iso(d.contre_proposee_le),
                       'echeance', private.cy_iso(d.contre_proposition_echeance),
                       'echeance_depassee', d.contre_proposition_reponse IS NULL AND d.contre_proposition_echeance < pg_catalog.now(),
                       'reponse', d.contre_proposition_reponse,
                       'repondue_le', private.cy_iso(d.contre_proposition_repondue_le)) END,
               'fermeture', CASE WHEN d.etat NOT IN ('refusee', 'retiree') THEN NULL ELSE pg_catalog.jsonb_build_object(
                  'qui', CASE WHEN d.etat = 'retiree' THEN 'famille' ELSE 'direction' END,
                  'motif', d.motif, 'raison', d.fermeture_raison,
                  'par', private.cy_personne(d.fermee_par),
                  'le', private.cy_iso(coalesce(d.fermee_le, d.updated_at))) END,
               'classe', CASE WHEN coalesce(d.groupe_id, d.groupe_souhaite_id) IS NULL THEN NULL
                              ELSE private.ge_pl_classe_json(coalesce(d.groupe_id, d.groupe_souhaite_id)) END,
               'enseignants_disponibles', CASE WHEN d.etat = 'envoyee' THEN coalesce((v_ens ->> d.id::text)::integer, 0) END,
               'taille_classe', CASE WHEN d.format = 'individuel' THEN 1
                  ELSE private.cy_taille(d.type_public, coalesce(d.niveau_declare, sp.niveau_declare)) END,
               'demandes_meme_creneau', CASE WHEN d.etat = 'envoyee' THEN (v_cles ->> c.cle)::integer END,
               'familles_meme_creneau', CASE WHEN d.etat = 'envoyee' THEN (v_familles ->> c.cle)::integer END,
               'places_restantes', CASE WHEN d.etat = 'envoyee' AND c.cle IS NOT NULL THEN
                  coalesce((v_ens ->> d.id::text)::integer, 0)
                    * private.cy_taille(d.type_public, coalesce(d.niveau_declare, sp.niveau_declare))
                  - coalesce((v_cles ->> c.cle)::integer, 0) END,
               'raison', NULL,
               'gestes', CASE WHEN d.etat <> 'envoyee' THEN '[]'::jsonb
                  ELSE pg_catalog.jsonb_build_array('prendre_en_charge', 'contre_proposer', 'fermer_demande')
                       -- CY-S2 : seulement un creneau qui a le seuil de demandes et au moins deux familles.
                       || CASE WHEN c.cle IS NOT NULL
                                    AND coalesce((v_cles ->> c.cle)::integer, 0)
                                        >= public.app_config_int('groupe.minimum_lancement', 4)
                                    AND coalesce((v_familles ->> c.cle)::integer, 0) >= 2
                               THEN '["creer_classe_depuis_demandes"]'::jsonb ELSE '[]'::jsonb END
                       || CASE WHEN d.source = 'classe' THEN '["placer_choix_classe"]'::jsonb ELSE '[]'::jsonb END
                       || CASE WHEN d.format = 'individuel' THEN '["creer_cours_individuel_depuis_demande"]'::jsonb
                               ELSE '[]'::jsonb END END) AS x
        FROM ROWS FROM (pg_catalog.unnest(v_ids), pg_catalog.unnest(v_origines)) WITH ORDINALITY u(id, origine, o)
        JOIN public.demandes_horaires_famille d ON d.id = u.id AND u.origine = 'demande'
        JOIN public.profiles p ON p.id = d.eleve_id
        LEFT JOIN public.student_profiles sp ON sp.profile_id = d.eleve_id AND sp.deleted_at IS NULL
        LEFT JOIN public.households h ON h.id = p.household_id
        LEFT JOIN public.profiles t ON t.id = h.primary_guardian_id
        CROSS JOIN LATERAL (SELECT private.cy_etat(d.etat, d.prise_en_charge_le, d.contre_proposition,
                                                   d.contre_proposition_reponse) AS etat_cy) k
        -- HORAIRES-MINUTES (04/12/2026) : la cle de private.cy_vivantes, minute comprise (instants decales).
        CROSS JOIN LATERAL (SELECT CASE WHEN d.etat = 'envoyee' AND d.format = 'classe'
                                              AND private.moteur_fuseau_valide(d.fuseau_iana) IS NOT NULL
                                        THEN private.cy_cle(d.type_public, p.gender::text, d.langue_code, sp.cohorte,
                                               private.cy_decaler(private.moteur_plat(private.moteur_lundis(), d.jours::integer[],
                                                 d.heures_locales::integer[],
                                                 pg_catalog.array_fill(d.fuseau_iana, ARRAY[pg_catalog.cardinality(d.jours)])),
                                                 d.minutes_locales::integer[]))
                                   END AS cle) c
      UNION ALL
      -- Les demandes « aucun horaire ne convenait », d'avant la vitrine (public.matching_requests).
      SELECT u.o, pg_catalog.jsonb_build_object(
               'id', m.id,
               'origine', 'avant_vitrine',
               'source', 'avant_vitrine',
               'source_mots', U&'Aucun horaire ne convenait, avant la vitrine',
               'etat', CASE m.status WHEN 'pending' THEN 'a_traiter' ELSE 'fermee' END,
               'etat_base', m.status,
               'cree_le', private.cy_iso(m.created_at),
               'attente_minutes', (extract(epoch FROM (pg_catalog.now() - m.created_at)) / 60)::bigint,
               'attente_depassee', m.status = 'pending'
                                   AND m.created_at < pg_catalog.now() - pg_catalog.make_interval(hours => v_alerte),
               'eleve', pg_catalog.jsonb_build_object('id', m.subject_profile_id,
                  'prenom', CASE WHEN v_masque THEN NULL ELSE p.first_name END,
                  'nom', CASE WHEN v_masque THEN NULL ELSE p.last_name END,
                  'matricule', p.immutable_id, 'genre', p.gender::text,
                  'cohorte', coalesce(sp.cohorte, m.rule_value ->> 'cohorte'), 'niveau', sp.niveau_declare),
               'famille', pg_catalog.jsonb_build_object('id', p.household_id,
                  'titulaire', CASE WHEN t.id IS NULL THEN NULL ELSE pg_catalog.jsonb_build_object('id', t.id,
                     'prenom', CASE WHEN v_masque THEN NULL ELSE t.first_name END,
                     'nom', CASE WHEN v_masque THEN NULL ELSE t.last_name END) END),
               'public', pg_catalog.jsonb_build_object('type_public', ca.type_public,
                  'cote', private.of_cote(p.gender::text, ca.type_public), 'tranche', coalesce(sp.cohorte, m.rule_value ->> 'cohorte')),
               'langue', coalesce(m.rule_value ->> 'langue', sp.langue_cours),
               'creneau_famille', NULL,
               'creneau_paris', NULL,
               'pris_en_charge', NULL,
               'contre_proposition', NULL,
               'fermeture', CASE WHEN m.status = 'pending' THEN NULL ELSE pg_catalog.jsonb_build_object(
                  'qui', 'direction',
                  'motif', CASE m.status WHEN 'approved' THEN 'invitee_vitrine' ELSE 'refus_direction' END,
                  'raison', m.decision_reason,
                  'par', private.cy_personne(m.decided_by), 'le', private.cy_iso(m.decided_at)) END,
               'classe', NULL,
               'enseignants_disponibles', NULL,
               'taille_classe', NULL,
               'demandes_meme_creneau', NULL,
               'places_restantes', NULL,
               'raison', m.reason,
               'detail', m.rule_value,
               'gestes', CASE WHEN m.status = 'pending' THEN '["inviter_vitrine", "fermer_demande"]'::jsonb
                              ELSE '[]'::jsonb END) AS x
        FROM ROWS FROM (pg_catalog.unnest(v_ids), pg_catalog.unnest(v_origines)) WITH ORDINALITY u(id, origine, o)
        JOIN public.matching_requests m ON m.id = u.id AND u.origine = 'avant_vitrine'
        JOIN public.profiles p ON p.id = m.subject_profile_id
        LEFT JOIN public.student_profiles sp ON sp.profile_id = m.subject_profile_id AND sp.deleted_at IS NULL
        LEFT JOIN public.cohortes_age ca ON ca.code = coalesce(sp.cohorte, m.rule_value ->> 'cohorte')
        LEFT JOIN public.households h ON h.id = p.household_id
        LEFT JOIN public.profiles t ON t.id = h.primary_guardian_id
      UNION ALL
      -- CY-S1 (amendement) : les demandes de la file du quota, avant la vitrine (public.demandes_creneau_personnalise).
      SELECT u.o, pg_catalog.jsonb_build_object(
               'id', q.id,
               'origine', 'avant_vitrine',
               'source', 'creneau_quota',
               'source_mots', U&'Cr\00E9neau demand\00E9, avant la vitrine',
               'etat', CASE q.etat WHEN 'en_attente_quota' THEN 'a_traiter' ELSE 'fermee' END,
               'etat_base', q.etat,
               'cree_le', private.cy_iso(q.created_at),
               'attente_minutes', (extract(epoch FROM (pg_catalog.now() - q.created_at)) / 60)::bigint,
               'attente_depassee', q.etat = 'en_attente_quota'
                                   AND q.created_at < pg_catalog.now() - pg_catalog.make_interval(hours => v_alerte),
               'eleve', pg_catalog.jsonb_build_object('id', q.eleve_id,
                  'prenom', CASE WHEN v_masque THEN NULL ELSE p.first_name END,
                  'nom', CASE WHEN v_masque THEN NULL ELSE p.last_name END,
                  'matricule', p.immutable_id, 'genre', p.gender::text,
                  'cohorte', sp.cohorte, 'niveau', sp.niveau_declare),
               'famille', pg_catalog.jsonb_build_object('id', p.household_id,
                  'titulaire', CASE WHEN t.id IS NULL THEN NULL ELSE pg_catalog.jsonb_build_object('id', t.id,
                     'prenom', CASE WHEN v_masque THEN NULL ELSE t.first_name END,
                     'nom', CASE WHEN v_masque THEN NULL ELSE t.last_name END) END),
               'public', pg_catalog.jsonb_build_object('type_public', q.type_public,
                  'cote', private.of_cote(p.gender::text, q.type_public), 'tranche', sp.cohorte),
               'langue', q.langue_code,
               'creneau_famille', pg_catalog.jsonb_build_object('fuseau', q.fuseau_iana,
                  'duree', app_private.duree_seance_minutes(NULL, q.type_public),
                  'creneaux', (SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                                 'jour', j, 'heure', q.heure_locale) ORDER BY j), '[]'::jsonb)
                                 FROM pg_catalog.unnest(q.jours) j)),
               'creneau_paris', private.cy_creneau_paris(q.jours::integer[],
                  pg_catalog.array_fill(q.heure_locale::integer, ARRAY[pg_catalog.cardinality(q.jours)]), q.fuseau_iana),
               'pris_en_charge', NULL,
               'contre_proposition', NULL,
               'fermeture', CASE WHEN q.etat = 'en_attente_quota' THEN NULL
                  WHEN jq.geste IS NULL THEN pg_catalog.jsonb_build_object('qui', 'famille', 'motif', q.etat,
                     'raison', NULL, 'par', NULL, 'le', private.cy_iso(q.retiree_at))
                  ELSE pg_catalog.jsonb_build_object('qui', 'direction',
                     'motif', CASE jq.geste WHEN 'inviter_vitrine' THEN 'invitee_vitrine' ELSE 'refus_direction' END,
                     'raison', jq.motif, 'par', private.cy_personne(jq.acteur_id), 'le', private.cy_iso(jq.cree_le)) END,
               'classe', NULL,
               'enseignants_disponibles', NULL,
               'taille_classe', NULL,
               'demandes_meme_creneau', NULL,
               'places_restantes', NULL,
               'raison', NULL,
               'gestes', CASE WHEN q.etat = 'en_attente_quota' THEN '["inviter_vitrine", "fermer_demande"]'::jsonb
                              ELSE '[]'::jsonb END) AS x
        FROM ROWS FROM (pg_catalog.unnest(v_ids), pg_catalog.unnest(v_origines)) WITH ORDINALITY u(id, origine, o)
        JOIN public.demandes_creneau_personnalise q ON q.id = u.id AND u.origine = 'avant_vitrine'
        JOIN public.profiles p ON p.id = q.eleve_id
        LEFT JOIN public.student_profiles sp ON sp.profile_id = q.eleve_id AND sp.deleted_at IS NULL
        LEFT JOIN public.households h ON h.id = p.household_id
        LEFT JOIN public.profiles t ON t.id = h.primary_guardian_id
        LEFT JOIN LATERAL (SELECT j.geste, j.motif, j.acteur_id, j.cree_le FROM private.ge_journal j
                            WHERE j.cible_type = 'demande' AND j.cible_id = q.id AND j.issue = 'fait'
                              AND j.geste IN ('inviter_vitrine', 'fermer_demande')
                            ORDER BY j.id DESC LIMIT 1) jq ON true
    ) l;

  IF NOT v_fin AND pg_catalog.cardinality(v_ids) > 0 THEN
    SELECT private.cy_iso(b.cree_le) || '|' || b.id::text INTO v_suivant
      FROM private.cy_base() b WHERE b.id = v_ids[pg_catalog.cardinality(v_ids)]
     ORDER BY b.cree_le LIMIT 1;
  END IF;

  RETURN pg_catalog.jsonb_build_object(
    'version', 1,
    'etat', v_etat,
    'compteurs', v_compteurs,
    'reglages', pg_catalog.jsonb_build_object(
      'seuil_ouverture', public.app_config_int('groupe.minimum_lancement', 4),
      'alerte_heures', v_alerte),
    'lignes', v_lignes,
    'page', pg_catalog.jsonb_build_object('taille', p_taille, 'fin', v_fin, 'curseur_suivant', v_suivant));
END;
$function$;
$charge$; BEGIN IF pg_catalog.md5(t) <> '4055af10bfef377aba08bcefaeeed1c7' THEN RAISE EXCEPTION 'morceau 6 : texte abime, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('private.cy_enseignants(uuid[])')) IS DISTINCT FROM 'e313c80619e047a24fc752f99b56cdce' THEN
  RAISE EXCEPTION 'morceau 6 : le morceau 5 n''est pas installe, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('public.demandes_creneaux_direction(text,text,integer)')) = '86173b2a0915b3f51695d31eed6be29d' THEN
  RAISE EXCEPTION 'morceau 6 : deja installe, rien n''est refait'; END IF;
EXECUTE t; END $m$;
