-- Choisir "En classe" ou "Cours individuel" (directeur, 23/12/2026 : "il faut instaurer sur l'inscription, l'onboarding,
-- que les parents puissent choisir leur type de cours" ; decisions du pilote du 24/12/2026).
-- Cahier : docs/current/COURS-INDIVIDUEL/03-LE-CHOIX-DE-LA-FAMILLE.md.
--   * la famille demande un cours individuel : ses jours, son heure, la duree et le prix montres ce jour-la ;
--   * une demande individuelle n'est jamais regroupee, n'ouvre pas une classe et ne prend aucune place de la vitrine ;
--   * rien ne se paie avant que l'enseignant soit trouve ;
--   * la direction cree le cours en un seul geste, rejouable : le cours, l'eleve place, la demande fermee ;
--   * le prix special et la remise de fratrie d'un eleve ne changent pas : ils valent comme aujourd'hui ;
--   * un cours individuel compte ses heures chez l'enseignant, pas une classe entiere.
-- La paie de l'enseignant n'est ni fixee, ni changee, ni montree ici.
-- Aucune ligne existante ne change : les colonnes nouvelles prennent leur valeur de depart.

DO $garde$
DECLARE
  v_x record;
  v_md5 text;
BEGIN
  FOR v_x IN SELECT * FROM (VALUES
    ('private.cy_vivantes(text,text,text,text)', '857962b26d3a279e437a2b3e51f4466f'),
    ('private.cy_cle_demande(uuid)', 'd056852f42aa318d24632d81eb9aac32'),
    ('private.cl_par_horaire()', '5f277dff5a0e77ec33c460582875d957'),
    ('private.cl_par_horaire_minutes()', 'f7c2c640bb6981405fb90970e409e179'),
    ('private.moteur_sujets(text,uuid[],uuid[])', '1e4ea7c8eb0c9364d7d5bc6745407735'),
    ('regroupements_c11bis_admin()', 'f8680035c24f471afa61e5958046df7a'),
    ('regroupements_demandes_horaires_admin()', '4b9df1c30eae59486618b78e09c5533e'),
    ('creer_classe_depuis_regroupement(uuid,uuid,text)', '18e78b350d4ea0a4e6afd9c078a42905'),
    ('private.cy_enseignants(uuid[])', '303cfb5b3f1e9771ad565a59dbe2cb7c'),
    ('demandes_creneaux_direction(text,text,integer)', '4135ff501d32c85e8b347e2891431c5c'),
    ('demande_creneau_direction(uuid)', '49e73834b061f81bb5b37846d49aa721'),
    ('contre_proposer(uuid,jsonb,text,uuid,integer)', 'd5eb2e11a604fb199261ba8fe6126885'),
    ('repondre_contre_proposition(uuid,boolean,uuid)', '59e43e045cb9eedddd4dcce446670ab7'),
    ('choisir_carte_vitrine(uuid,text,text,uuid,jsonb)', '9b60e2f82814748f89f9a38e0f77d3c6'),
    ('private.rch_options(uuid)', '6482fb13e8d6db6b8f30197642711cf2'),
    ('app_private.classes_actives_enseignant(uuid,uuid)', 'feab1e328ea5faf809f8b99389c6e212'),
    ('app_private.verifier_plafond_classes_enseignant(uuid,uuid)', 'e4fd008f76a910fa8f835288bb2780e5'),
    ('private.cl_etat(date,uuid[])', 'a188536eeb823187c066b628539a6f42'),
    ('tc_notification_demande_horaire_famille()', '7bd31f386c5156fb89b67a3e5fdb6f72'),
    ('tc_notification_etape_adulte_autonome()', 'd99a5fc3e6569641bb4fbd0c305b2016'),
    ('private.suivi_attente_notifier_pret(uuid)', '6036837c5367ce34433ee512679e1fed'),
    ('inscrire_titulaire(text,text,text,gender,text,boolean,jsonb,text,text,text)', '43d489c24d0310e5940ce84cb91481ba'),
    ('creer_cours_individuel(uuid,text,text,text,jsonb,text,bigint,smallint)', '698f3b458cf21b3d11aeb3be009ff157'),
    ('private.inscription_etapes()', 'a3cd1599a50c06058ada41486dbcd98d'),
    ('compteurs_gestion_eleves()', '6cb2884a61ae13921c4fd8eb567d1a06'),
    ('push_reserver(integer)', '294897bbb2932e27b5cae76ee5347235')
  ) AS t(f, attendu) LOOP
    SELECT pg_catalog.md5(p.prosrc) INTO v_md5 FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure(v_x.f);
    IF v_md5 IS DISTINCT FROM v_x.attendu THEN
      RAISE EXCEPTION 'choix du cours : % n''est pas celle attendue (%), rien n''est installe', v_x.f, coalesce(v_md5, 'absente');
    END IF;
  END LOOP;
  FOREACH v_md5 IN ARRAY ARRAY['public.demander_cours_individuel(uuid,text,uuid,jsonb,jsonb)', 'public.choisir_format_cours(uuid,text)',
    'public.formats_cours_foyer()', 'private.apprenants_format(uuid,jsonb)', 'public.creer_cours_individuel_depuis_demande(uuid,uuid,bigint,text,text,uuid)',
    'private.fac_prix_accorde(uuid,date,text,bigint)', 'public.cours_individuel_ouvert()', 'public.enseignants_cours_individuel(uuid)',
    'private.ind_creer(uuid,text,text,text,jsonb,text,bigint,smallint,text,text)'] LOOP
    IF pg_catalog.to_regprocedure(v_md5) IS NOT NULL THEN
      RAISE EXCEPTION 'choix du cours : % existe deja, rien n''est refait', v_md5;
    END IF;
  END LOOP;
END
$garde$;

ALTER TABLE public.demandes_horaires_famille
  ADD COLUMN format text NOT NULL DEFAULT 'classe',
  ADD COLUMN duree_minutes smallint,
  ADD COLUMN seances_semaine smallint,
  ADD COLUMN prix_mineur bigint,
  -- Ce que la famille a lu ce jour-la : un reglage change plus tard ne change pas sa demande.
  ADD CONSTRAINT demande_horaire_format CHECK (
    (format = 'classe' AND duree_minutes IS NULL AND seances_semaine IS NULL AND prix_mineur IS NULL)
    OR (format = 'individuel' AND source = 'personnalisee' AND duree_minutes IS NOT NULL AND seances_semaine IS NOT NULL
        AND prix_mineur IS NOT NULL AND duree_minutes BETWEEN 15 AND 120 AND seances_semaine BETWEEN 1 AND 7
        AND prix_mineur > 0));
COMMENT ON COLUMN public.demandes_horaires_famille.format IS
  'classe ou individuel. Une demande individuelle n''est jamais regroupee avec une autre.';

ALTER TABLE public.student_profiles
  ADD COLUMN format_souhaite text,
  ADD CONSTRAINT student_profiles_format_souhaite CHECK (format_souhaite IS NULL OR format_souhaite IN ('classe', 'individuel'));
COMMENT ON COLUMN public.student_profiles.format_souhaite IS
  'Le dernier choix de la famille dans l''application ; vide : celui de son inscription, sinon la classe. Il ne demande rien.';

ALTER TABLE public.candidature_apprenants
  ADD COLUMN format_souhaite text,
  ADD CONSTRAINT candidature_apprenants_format_souhaite CHECK (format_souhaite IS NULL OR format_souhaite IN ('classe', 'individuel'));
COMMENT ON COLUMN public.candidature_apprenants.format_souhaite IS
  'Le choix fait a l''inscription (classe ou cours individuel) ; vide : pas demande.';

-- Les demandes qui forment une classe : jamais un cours individuel.
CREATE OR REPLACE FUNCTION private.cy_vivantes(p_type text, p_langue text, p_genre text, p_cohorte text)
 RETURNS TABLE(id uuid, eleve_id uuid, cree_le timestamp with time zone, type_public text, langue text, genre text, cohorte text, niveau text, fuseau text, jours integer[], heures integer[], source text, etat_cy text, m integer[], jeton text, cle text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
 SET jit TO 'off'
AS $function$
  WITH l AS MATERIALIZED (SELECT private.moteur_lundis() AS l),
  d AS (
    SELECT d.id, d.eleve_id, d.created_at, d.type_public, d.langue_code, p.gender::text AS genre, sp.cohorte,
           coalesce(d.niveau_declare, sp.niveau_declare) AS niveau, d.fuseau_iana,
           d.jours::integer[] AS jours, d.heures_locales::integer[] AS heures,
           d.minutes_locales::integer[] AS minutes, d.source,
           private.cy_etat(d.etat, d.prise_en_charge_le, d.contre_proposition, d.contre_proposition_reponse) AS etat_cy
      FROM public.demandes_horaires_famille d
      JOIN public.profiles p ON p.id = d.eleve_id AND p.deleted_at IS NULL
      LEFT JOIN public.student_profiles sp ON sp.profile_id = d.eleve_id AND sp.deleted_at IS NULL
     WHERE d.etat = 'envoyee'
       AND d.format = 'classe'
       AND NOT private.est_compte_test(d.eleve_id)
       AND (p_type IS NULL OR d.type_public = p_type)
       AND (p_langue IS NULL OR d.langue_code = p_langue)
       AND (p_genre IS NULL OR p.gender::text = p_genre)
       AND (p_cohorte IS NULL OR sp.cohorte = p_cohorte)
  ),
  dm AS MATERIALIZED (
    SELECT d.*, CASE WHEN private.moteur_fuseau_valide(d.fuseau_iana) IS NOT NULL THEN
             private.cy_decaler(private.moteur_plat(l.l, d.jours, d.heures,
                                 pg_catalog.array_fill(d.fuseau_iana, ARRAY[pg_catalog.cardinality(d.jours)])), d.minutes) END AS m
      FROM d CROSS JOIN l
  )
  SELECT dm.id, dm.eleve_id, dm.created_at, dm.type_public, dm.langue_code, dm.genre, dm.cohorte, dm.niveau, dm.fuseau_iana,
         dm.jours, dm.heures, dm.source, dm.etat_cy, dm.m,
         CASE WHEN dm.m IS NOT NULL THEN
           pg_catalog.md5(dm.type_public || '|' || dm.langue_code || '|' || private.moteur_signature(dm.m)) END,
         -- HORAIRES-MINUTES (04/12/2026) : dm.m est deja decale de la minute (cy_decaler) : la cle compare les instants.
         private.cy_cle(dm.type_public, dm.genre, dm.langue_code, dm.cohorte, dm.m)
    FROM dm;
$function$;

-- Un cours individuel n'a pas de cle de regroupement : aucun seuil, aucune alerte "la classe peut ouvrir".
CREATE OR REPLACE FUNCTION private.cy_cle_demande(p_demande uuid)
 RETURNS text
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  -- HORAIRES-MINUTES (04/12/2026) : une demande a la minute a sa cle, faite des instants decales de la minute.
  SELECT CASE WHEN d.format = 'individuel' OR private.moteur_fuseau_valide(d.fuseau_iana) IS NULL THEN NULL ELSE
    private.cy_cle(d.type_public, p.gender::text, d.langue_code, sp.cohorte,
      private.cy_decaler(private.moteur_plat(private.moteur_lundis(), d.jours::integer[], d.heures_locales::integer[],
                          pg_catalog.array_fill(d.fuseau_iana, ARRAY[pg_catalog.cardinality(d.jours)])),
                         d.minutes_locales::integer[])) END
    FROM public.demandes_horaires_famille d
    JOIN public.profiles p ON p.id = d.eleve_id
    LEFT JOIN public.student_profiles sp ON sp.profile_id = d.eleve_id AND sp.deleted_at IS NULL
   WHERE d.id = p_demande;
$function$;

-- Le pilotage des horaires de classe ne compte pas une demande individuelle.
CREATE OR REPLACE FUNCTION private.cl_par_horaire()
 RETURNS TABLE(id text, type text, jour integer, heure integer, fuseau text, classes integer, effectif integer, capacite integer, sous_minimum integer, attente integer, demandes integer, libres_h integer, libres_f integer, manquants_h integer, manquants_f integer, manquants_i integer, besoin_i integer, manquants integer, penurie boolean)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  WITH cfg AS (
    SELECT public.app_config_int('groupe.minimum_lancement', 4) AS v_minimum,
           greatest(1, public.app_config_int('groupe.capacite_enfant', 5)) AS v_cap_enfant,
           greatest(1, public.app_config_int('groupe.capacite_adulte', 6)) AS v_cap_adulte
  ), classes AS MATERIALIZED (
    SELECT g.type_public AS type, g.weekday::integer AS jour, g.hour_local::integer AS heure,
           g.timezone_iana AS fuseau, coalesce(g.genre_public, 'indetermine') AS genre,
           g.seuil_max::integer AS capacite, g.teacher_id,
           (SELECT pg_catalog.count(*)::integer FROM public.groupe_membres m
             WHERE m.groupe_id = g.id AND m.left_at IS NULL) AS membres
      FROM public.groupes g
     WHERE g.ended_at IS NULL
  ), demandes AS MATERIALIZED (
    SELECT d.type_public AS type, premier.jour, premier.heure, d.fuseau_iana AS fuseau
      FROM public.demandes_horaires_famille d
      CROSS JOIN LATERAL (
        SELECT u.j::integer AS jour, u.h::integer AS heure
          FROM ROWS FROM (pg_catalog.unnest(d.jours), pg_catalog.unnest(d.heures_locales)) AS u(j, h)
         ORDER BY u.j, u.h LIMIT 1) premier
     WHERE d.etat = 'envoyee' AND d.format = 'classe'
  ), cles AS MATERIALIZED (
    SELECT k.*, app_private.instant_hebdo_utc(k.jour, k.heure, k.fuseau) AS instant
      FROM (SELECT type, jour, heure, fuseau FROM classes
            UNION SELECT type, jour, heure, fuseau FROM demandes) k
  ), enseignants AS MATERIALIZED (
    SELECT DISTINCT p.id, CASE p.gender WHEN 'male' THEN 'hommes' ELSE 'femmes' END AS genre,
           app_private.instant_hebdo_utc(wa.weekday, wa.hour_local, wa.timezone_iana) AS instant
      FROM public.profiles p
      JOIN public.teacher_profiles tp ON tp.profile_id = p.id
      JOIN public.weekly_availability wa ON wa.profile_id = p.id
     WHERE p.role = 'teacher' AND p.deleted_at IS NULL
       AND p.account_status IN ('active', 'provisional_active')
       AND (p.access_until IS NULL OR p.access_until > pg_catalog.now())
       AND p.gender IS NOT NULL
       AND tp.deleted_at IS NULL AND tp.kyc_status = 'approved'
  ), occupes AS MATERIALIZED (
    SELECT DISTINCT g.teacher_id AS id,
           app_private.instant_hebdo_utc(s.weekday, s.hour_local, g.timezone_iana) AS instant
      FROM public.groupes g
      CROSS JOIN LATERAL (
        SELECT g.weekday, g.hour_local
        UNION SELECT gc.weekday, gc.hour_local FROM public.groupe_creneaux gc WHERE gc.groupe_id = g.id) s
     WHERE g.ended_at IS NULL AND g.teacher_id IS NOT NULL AND g.etat = 'active'
  ), lignes AS MATERIALIZED (
    SELECT c.*,
           c.attente_h + c.attente_f + c.attente_i AS attente,
           greatest(0, c.attente_h - c.libres_h) AS manquants_h,
           greatest(0, c.attente_f - c.libres_f) AS manquants_f,
           greatest(0, c.attente_i
             + ((greatest(0, c.demandes - greatest(0, c.capacite - c.effectif)) + c.cap_type - 1) / c.cap_type)
             - greatest(0, c.libres_h - c.attente_h)
             - greatest(0, c.libres_f - c.attente_f)) AS manquants_i,
           c.attente_i
             + ((greatest(0, c.demandes - greatest(0, c.capacite - c.effectif)) + c.cap_type - 1) / c.cap_type) AS besoin_i
      FROM (
        SELECT k.type, k.jour, k.heure, k.fuseau,
               CASE k.type WHEN 'enfant' THEN (SELECT cfg.v_cap_enfant FROM cfg) ELSE (SELECT cfg.v_cap_adulte FROM cfg) END AS cap_type,
               (SELECT pg_catalog.count(*)::integer FROM classes c WHERE (c.type, c.jour, c.heure, c.fuseau) = (k.type, k.jour, k.heure, k.fuseau)) AS classes,
               (SELECT coalesce(pg_catalog.sum(c.membres), 0)::integer FROM classes c WHERE (c.type, c.jour, c.heure, c.fuseau) = (k.type, k.jour, k.heure, k.fuseau)) AS effectif,
               (SELECT coalesce(pg_catalog.sum(c.capacite), 0)::integer FROM classes c WHERE (c.type, c.jour, c.heure, c.fuseau) = (k.type, k.jour, k.heure, k.fuseau)) AS capacite,
               (SELECT pg_catalog.count(*)::integer FROM classes c WHERE (c.type, c.jour, c.heure, c.fuseau) = (k.type, k.jour, k.heure, k.fuseau) AND c.membres < (SELECT cfg.v_minimum FROM cfg)) AS sous_minimum,
               (SELECT pg_catalog.count(*)::integer FROM classes c WHERE (c.type, c.jour, c.heure, c.fuseau) = (k.type, k.jour, k.heure, k.fuseau) AND c.teacher_id IS NULL AND c.genre = 'hommes') AS attente_h,
               (SELECT pg_catalog.count(*)::integer FROM classes c WHERE (c.type, c.jour, c.heure, c.fuseau) = (k.type, k.jour, k.heure, k.fuseau) AND c.teacher_id IS NULL AND c.genre = 'femmes') AS attente_f,
               (SELECT pg_catalog.count(*)::integer FROM classes c WHERE (c.type, c.jour, c.heure, c.fuseau) = (k.type, k.jour, k.heure, k.fuseau) AND c.teacher_id IS NULL AND c.genre = 'indetermine') AS attente_i,
               (SELECT pg_catalog.count(*)::integer FROM demandes d WHERE (d.type, d.jour, d.heure, d.fuseau) = (k.type, k.jour, k.heure, k.fuseau)) AS demandes,
               (SELECT pg_catalog.count(*)::integer FROM enseignants e WHERE e.instant = k.instant AND e.genre = 'hommes'
                  AND NOT EXISTS (SELECT 1 FROM occupes o WHERE o.id = e.id
                                    AND app_private.instants_se_croisent(o.instant, k.instant))) AS libres_h,
               (SELECT pg_catalog.count(*)::integer FROM enseignants e WHERE e.instant = k.instant AND e.genre = 'femmes'
                  AND NOT EXISTS (SELECT 1 FROM occupes o WHERE o.id = e.id
                                    AND app_private.instants_se_croisent(o.instant, k.instant))) AS libres_f
          FROM cles k
      ) c
  )
  SELECT l.type || '|' || l.jour || '|' || l.heure || '|' || l.fuseau, l.type, l.jour, l.heure, l.fuseau,
         l.classes, l.effectif, l.capacite, l.sous_minimum, l.attente, l.demandes, l.libres_h, l.libres_f,
         l.manquants_h, l.manquants_f, l.manquants_i, l.besoin_i,
         l.manquants_h + l.manquants_f + l.manquants_i,
         (l.manquants_h + l.manquants_f + l.manquants_i) > 0
    FROM lignes l;
$function$;

-- Le pilotage des horaires de classe ne compte pas une demande individuelle.
CREATE OR REPLACE FUNCTION private.cl_par_horaire_minutes()
 RETURNS TABLE(id text, type text, jour integer, heure integer, minute integer, fuseau text, classes integer, effectif integer, capacite integer, sous_minimum integer, attente integer, demandes integer, libres_h integer, libres_f integer, manquants_h integer, manquants_f integer, manquants_i integer, besoin_i integer, manquants integer, penurie boolean)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  WITH cfg AS (
    SELECT public.app_config_int('groupe.minimum_lancement', 4) AS v_minimum,
           greatest(1, public.app_config_int('groupe.capacite_enfant', 5)) AS v_cap_enfant,
           greatest(1, public.app_config_int('groupe.capacite_adulte', 6)) AS v_cap_adulte,
           greatest(1, public.app_config_int('session_duration_minutes', 60)) AS v_duree_individuelle
  ), semaines AS MATERIALIZED (
    -- Les quatre semaines de reference de app_private.instant_hebdo_utc (une par saison de changement d'heure).
    SELECT v.n, v.lundi FROM (VALUES (1, date '2026-01-12'), (2, date '2026-03-16'), (3, date '2026-07-13'), (4, date '2026-10-26')) v(n, lundi)
  ), classes AS MATERIALIZED (
    SELECT g.type_public AS type, g.weekday::integer AS jour, g.hour_local::integer AS heure, g.minute_local::integer AS minute,
           g.timezone_iana AS fuseau, coalesce(g.genre_public, 'indetermine') AS genre,
           g.seuil_max::integer AS capacite, g.teacher_id,
           coalesce(gc.duree_minutes::integer, app_private.duree_seance_minutes(g.offre_id, g.type_public)) AS duree,
           (SELECT pg_catalog.count(*)::integer FROM public.groupe_membres m
             WHERE m.groupe_id = g.id AND m.left_at IS NULL) AS membres
      FROM public.groupes g
      LEFT JOIN public.groupe_creneaux gc ON gc.groupe_id = g.id AND gc.weekday = g.weekday AND gc.hour_local = g.hour_local
     WHERE g.ended_at IS NULL
  ), demandes AS MATERIALIZED (
    SELECT d.type_public AS type, premier.jour, premier.heure, premier.minute, d.fuseau_iana AS fuseau,
           app_private.duree_seance_minutes(NULL, d.type_public) AS duree
      FROM public.demandes_horaires_famille d
      CROSS JOIN LATERAL (
        SELECT u.j::integer AS jour, u.h::integer AS heure, coalesce(u.m, 0)::integer AS minute
          FROM ROWS FROM (pg_catalog.unnest(d.jours), pg_catalog.unnest(d.heures_locales), pg_catalog.unnest(d.minutes_locales)) AS u(j, h, m)
         ORDER BY u.j, u.h, coalesce(u.m, 0) LIMIT 1) premier
     WHERE d.etat = 'envoyee' AND d.format = 'classe'
  ), cles AS MATERIALIZED (
    -- Une cle par horaire a la minute ; la duree de la seance est celle de ses classes (la plus longue), a defaut celle du public.
    SELECT k.type, k.jour, k.heure, k.minute, k.fuseau, pg_catalog.max(k.duree) AS duree
      FROM (SELECT type, jour, heure, minute, fuseau, duree FROM classes
            UNION ALL SELECT type, jour, heure, minute, fuseau, duree FROM demandes) k
     GROUP BY k.type, k.jour, k.heure, k.minute, k.fuseau
  ), enseignants AS MATERIALIZED (
    -- Les heures declarees d'un enseignant valide, une ligne par semaine de reference : les cases d'une heure qui se touchent
    -- ne font qu'une plage (une seance de 90 minutes tient sur deux cases consecutives).
    SELECT p.id, CASE p.gender WHEN 'male' THEN 'hommes' ELSE 'femmes' END AS genre, s.n AS sem, s.lundi,
           pg_catalog.range_agg(app_private.fenetre_hebdo_reference(wa.weekday::integer, wa.hour_local::integer, 0,
                                                                    wa.timezone_iana, s.lundi, 60)) AS plages
      FROM public.profiles p
      JOIN public.teacher_profiles tp ON tp.profile_id = p.id
      JOIN public.weekly_availability wa ON wa.profile_id = p.id
      CROSS JOIN semaines s
     WHERE p.role = 'teacher' AND p.deleted_at IS NULL
       AND p.account_status IN ('active', 'provisional_active')
       AND (p.access_until IS NULL OR p.access_until > pg_catalog.now())
       AND p.gender IS NOT NULL
       AND tp.deleted_at IS NULL AND tp.kyc_status = 'approved'
     GROUP BY p.id, p.gender, s.n, s.lundi
  ), occupes AS MATERIALIZED (
    -- Les creneaux deja pris d'un enseignant, a la minute et a la duree de chacun : classes actives (tous leurs creneaux) et cours
    -- individuels (comme le predicat d'affectation), fondus en une plage par enseignant et par semaine de reference.
    SELECT o.id, o.sem, pg_catalog.range_agg(o.fenetre) AS occ
      FROM (
        SELECT g.teacher_id AS id, s.n AS sem,
               app_private.fenetre_hebdo_reference(c.jour, c.heure, c.minute, g.timezone_iana, s.lundi, c.duree) AS fenetre
          FROM public.groupes g
          CROSS JOIN LATERAL app_private.creneaux_de_classe_minutes(g.id) c
          CROSS JOIN semaines s
         WHERE g.ended_at IS NULL AND g.teacher_id IS NOT NULL AND g.etat = 'active'
        UNION ALL
        SELECT tsa.teacher_id, s.n,
               app_private.fenetre_hebdo_reference(wa.weekday::integer, wa.hour_local::integer, 0, wa.timezone_iana, s.lundi,
                                                   (SELECT cfg.v_duree_individuelle FROM cfg))
          FROM public.teacher_student_assignments tsa
          JOIN public.weekly_availability wa ON wa.profile_id = tsa.student_id
          CROSS JOIN semaines s
         WHERE tsa.ended_at IS NULL
      ) o
     GROUP BY o.id, o.sem
  ), lignes AS MATERIALIZED (
    SELECT c.*,
           c.attente_h + c.attente_f + c.attente_i AS attente,
           greatest(0, c.attente_h - c.libres_h) AS manquants_h,
           greatest(0, c.attente_f - c.libres_f) AS manquants_f,
           greatest(0, c.attente_i
             + ((greatest(0, c.demandes - greatest(0, c.capacite - c.effectif)) + c.cap_type - 1) / c.cap_type)
             - greatest(0, c.libres_h - c.attente_h)
             - greatest(0, c.libres_f - c.attente_f)) AS manquants_i,
           c.attente_i
             + ((greatest(0, c.demandes - greatest(0, c.capacite - c.effectif)) + c.cap_type - 1) / c.cap_type) AS besoin_i
      FROM (
        SELECT k.type, k.jour, k.heure, k.minute, k.fuseau,
               CASE k.type WHEN 'enfant' THEN (SELECT cfg.v_cap_enfant FROM cfg) ELSE (SELECT cfg.v_cap_adulte FROM cfg) END AS cap_type,
               (SELECT pg_catalog.count(*)::integer FROM classes c WHERE (c.type, c.jour, c.heure, c.minute, c.fuseau) = (k.type, k.jour, k.heure, k.minute, k.fuseau)) AS classes,
               (SELECT coalesce(pg_catalog.sum(c.membres), 0)::integer FROM classes c WHERE (c.type, c.jour, c.heure, c.minute, c.fuseau) = (k.type, k.jour, k.heure, k.minute, k.fuseau)) AS effectif,
               (SELECT coalesce(pg_catalog.sum(c.capacite), 0)::integer FROM classes c WHERE (c.type, c.jour, c.heure, c.minute, c.fuseau) = (k.type, k.jour, k.heure, k.minute, k.fuseau)) AS capacite,
               (SELECT pg_catalog.count(*)::integer FROM classes c WHERE (c.type, c.jour, c.heure, c.minute, c.fuseau) = (k.type, k.jour, k.heure, k.minute, k.fuseau) AND c.membres < (SELECT cfg.v_minimum FROM cfg)) AS sous_minimum,
               (SELECT pg_catalog.count(*)::integer FROM classes c WHERE (c.type, c.jour, c.heure, c.minute, c.fuseau) = (k.type, k.jour, k.heure, k.minute, k.fuseau) AND c.teacher_id IS NULL AND c.genre = 'hommes') AS attente_h,
               (SELECT pg_catalog.count(*)::integer FROM classes c WHERE (c.type, c.jour, c.heure, c.minute, c.fuseau) = (k.type, k.jour, k.heure, k.minute, k.fuseau) AND c.teacher_id IS NULL AND c.genre = 'femmes') AS attente_f,
               (SELECT pg_catalog.count(*)::integer FROM classes c WHERE (c.type, c.jour, c.heure, c.minute, c.fuseau) = (k.type, k.jour, k.heure, k.minute, k.fuseau) AND c.teacher_id IS NULL AND c.genre = 'indetermine') AS attente_i,
               (SELECT pg_catalog.count(*)::integer FROM demandes d WHERE (d.type, d.jour, d.heure, d.minute, d.fuseau) = (k.type, k.jour, k.heure, k.minute, k.fuseau)) AS demandes,
               -- Libre : sur les QUATRE semaines de reference, ses heures declarees couvrent toute la fenetre [debut, debut + duree)
               -- de la seance, et sur AUCUNE un de ses creneaux pris (a la minute et a la duree de chacun) ne la croise. Comme avant :
               -- il fallait le meme instant UTC sur les quatre semaines pour etre libre (un horaire qui ne coincide qu'une moitie
               -- de l'annee, avant et apres un changement d'heure, ne compte pas), et une seule coincidence suffisait a occuper.
               (SELECT pg_catalog.count(*)::integer FROM (
                  SELECT e.id
                    FROM enseignants e
                    CROSS JOIN LATERAL (SELECT app_private.fenetre_hebdo_reference(k.jour, k.heure, k.minute, k.fuseau, e.lundi, k.duree) AS w) f
                    LEFT JOIN occupes o ON o.id = e.id AND o.sem = e.sem
                   WHERE e.genre = 'hommes'
                   GROUP BY e.id
                  HAVING pg_catalog.bool_and(e.plages @> f.w)
                     AND NOT pg_catalog.bool_or(coalesce(o.occ && f.w, false))) q) AS libres_h,
               (SELECT pg_catalog.count(*)::integer FROM (
                  SELECT e.id
                    FROM enseignants e
                    CROSS JOIN LATERAL (SELECT app_private.fenetre_hebdo_reference(k.jour, k.heure, k.minute, k.fuseau, e.lundi, k.duree) AS w) f
                    LEFT JOIN occupes o ON o.id = e.id AND o.sem = e.sem
                   WHERE e.genre = 'femmes'
                   GROUP BY e.id
                  HAVING pg_catalog.bool_and(e.plages @> f.w)
                     AND NOT pg_catalog.bool_or(coalesce(o.occ && f.w, false))) q) AS libres_f
          FROM cles k
      ) c
  )
  SELECT l.type || '|' || l.jour || '|' || l.heure || '|' || l.fuseau || CASE WHEN l.minute <> 0 THEN '|' || l.minute ELSE '' END,
         l.type, l.jour, l.heure, l.minute, l.fuseau,
         l.classes, l.effectif, l.capacite, l.sous_minimum, l.attente, l.demandes, l.libres_h, l.libres_f,
         l.manquants_h, l.manquants_f, l.manquants_i, l.besoin_i,
         l.manquants_h + l.manquants_f + l.manquants_i,
         (l.manquants_h + l.manquants_f + l.manquants_i) > 0
    FROM lignes l;
$function$;

-- Le moteur des classes ne lit pas une demande individuelle comme un voeu de classe.
CREATE OR REPLACE FUNCTION private.moteur_sujets(p_univers text, p_eleves uuid[] DEFAULT NULL::uuid[], p_apprenants uuid[] DEFAULT NULL::uuid[])
 RETURNS SETOF private.moteur_sujet_t
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
 SET jit TO 'off'
AS $function$
DECLARE
  v_l date[] := private.moteur_lundis();
  v_partis uuid[] := private.moteur_partis();
BEGIN
  RETURN QUERY
  WITH base AS (
    SELECT p0.* FROM public.profiles p0 WHERE p_univers = 'ids' AND p0.id = ANY (coalesce(p_eleves, '{}'::uuid[]))
    UNION ALL
    SELECT p0.* FROM public.profiles p0 WHERE p_univers = 'tous'
    UNION ALL
    SELECT p0.* FROM public.profiles p0 WHERE p_univers = 'sans_classe'
       AND NOT EXISTS (SELECT 1 FROM public.groupe_membres g0 WHERE g0.student_id = p0.id AND g0.left_at IS NULL)
  ), b AS (
    SELECT p.id AS pid, p.household_id, p.first_name, p.last_name, p.immutable_id, p.gender::text AS gen,
           sp.student_type::text AS st, sp.cohorte AS coh, ca.ordre::integer AS coh_ordre,
           sp.langue_cours AS lang, sec.s AS lang_sec,
           coalesce(sp.niveau_declare, dh.niveau_declare) AS niv,
           ee.niveau_id AS en, et.version_id AS ev, et.rang AS er,
           dh.fuseau_iana AS dh_fuseau, h.timezone AS h_fuseau,
           dh.id AS dh_id, dh.jours::integer[] AS dh_jours, dh.heures_locales::integer[] AS dh_heures,
           da.j AS da_j, da.h AS da_h, da.f AS da_f,
           (private.photo_eleve_cle(sp.avatar_storage_key, p.photo_storage_key) IS NOT NULL) AS photo, gm.groupe_id AS cl,
           coalesce(dh.created_at, p.created_at) AS dem,
           (p.access_until IS NULL OR p.access_until > pg_catalog.now()) AS valide,
           ((sp.student_type = 'minor' AND sp.cohorte = 'adulte_18_plus')
            OR (sp.student_type = 'autonomous' AND sp.cohorte IS NOT NULL AND sp.cohorte <> 'adulte_18_plus')) AS inc
      FROM base p
      JOIN public.student_profiles sp ON sp.profile_id = p.id AND sp.deleted_at IS NULL
      LEFT JOIN public.cohortes_age ca ON ca.code = sp.cohorte
      LEFT JOIN public.households h ON h.id = p.household_id
      LEFT JOIN LATERAL (
        SELECT d.* FROM public.demandes_horaires_famille d
         WHERE d.eleve_id = p.id AND d.etat IN ('envoyee', 'classe_validee', 'enseignant_affecte')
           AND NOT (d.format = 'individuel' AND d.etat = 'envoyee')
         ORDER BY d.created_at DESC, d.id LIMIT 1) dh ON true
      LEFT JOIN LATERAL (
        SELECT pg_catalog.array_agg(w.weekday::integer ORDER BY w.weekday, w.hour_local) AS j,
               pg_catalog.array_agg(w.hour_local::integer ORDER BY w.weekday, w.hour_local) AS h,
               pg_catalog.array_agg(w.timezone_iana ORDER BY w.weekday, w.hour_local) AS f
          FROM public.weekly_availability w WHERE w.profile_id = p.id) da ON true
      LEFT JOIN LATERAL (
        SELECT a.langue_secours AS s FROM public.candidature_apprenants a
         WHERE a.profil_eleve_id = p.id AND a.retire_le IS NULL
         ORDER BY a.cree_le DESC, a.id LIMIT 1) sec ON true
      LEFT JOIN public.eleve_etape_en_cours ee ON ee.student_id = p.id
      LEFT JOIN private.moteur_etapes() et ON et.niveau_id = ee.niveau_id
      LEFT JOIN public.groupe_membres gm ON gm.student_id = p.id AND gm.left_at IS NULL
     WHERE p.deleted_at IS NULL AND p.account_status <> 'disabled'
       AND NOT (p.id = ANY (v_partis))
       AND (p_univers = 'ids' OR NOT (p.id = ANY ((SELECT private.moteur_comptes_test())::uuid[])))
  ), mm AS MATERIALIZED (
    SELECT t.j, t.h, t.f, private.moteur_minutes_ref(v_l, t.j, t.h, t.f) AS m FROM (
      SELECT DISTINCT u.j, u.h, b.dh_fuseau AS f FROM b,
        ROWS FROM (pg_catalog.unnest(b.dh_jours), pg_catalog.unnest(b.dh_heures)) u(j, h) WHERE b.dh_id IS NOT NULL
      UNION
      SELECT DISTINCT u.j, u.h, u.f FROM b,
        ROWS FROM (pg_catalog.unnest(b.da_j), pg_catalog.unnest(b.da_h), pg_catalog.unnest(b.da_f)) u(j, h, f)) t
  ), cm AS MATERIALIZED (
    SELECT c.j, c.h, c.f,
           (SELECT coalesce(pg_catalog.array_agg(w.v ORDER BY u.j, u.h, w.o), '{}'::integer[])
              FROM ROWS FROM (pg_catalog.unnest(c.j), pg_catalog.unnest(c.h)) u(j, h)
              JOIN mm ON mm.j = u.j AND mm.h = u.h AND mm.f = c.f
              CROSS JOIN LATERAL pg_catalog.unnest(mm.m) WITH ORDINALITY w(v, o)) AS m,
           (SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('jour', x.j, 'heure', x.h) ORDER BY x.j, x.h), '[]'::jsonb)
              FROM ROWS FROM (pg_catalog.unnest(c.j), pg_catalog.unnest(c.h)) x(j, h)) AS cren
      FROM (SELECT DISTINCT b.dh_jours AS j, b.dh_heures AS h, b.dh_fuseau AS f FROM b WHERE b.dh_id IS NOT NULL) c
  ), cd AS MATERIALIZED (
    SELECT c.j, c.h, c.f,
           (SELECT coalesce(pg_catalog.array_agg(w.v ORDER BY u.j, u.h, w.o), '{}'::integer[])
              FROM ROWS FROM (pg_catalog.unnest(c.j), pg_catalog.unnest(c.h), pg_catalog.unnest(c.f)) u(j, h, f)
              JOIN mm ON mm.j = u.j AND mm.h = u.h AND mm.f = u.f
              CROSS JOIN LATERAL pg_catalog.unnest(mm.m) WITH ORDINALITY w(v, o)) AS m
      FROM (SELECT DISTINCT b.da_j AS j, b.da_h AS h, b.da_f AS f FROM b WHERE b.da_j IS NOT NULL) c
  ), fz AS MATERIALIZED (
    SELECT t.f, private.moteur_fuseau_valide(t.f) AS v FROM (SELECT DISTINCT coalesce(b.dh_fuseau, b.h_fuseau) AS f FROM b) t
  ), eleves AS (
    SELECT 'eleve'::text AS sorte, b.pid AS id, b.household_id AS foyer, b.first_name AS prenom, b.last_name AS nom,
           b.immutable_id AS matricule,
           CASE b.st WHEN 'minor' THEN 'enfant' ELSE 'adulte' END AS type_public,
           b.gen AS genre, b.coh AS cohorte, b.coh_ordre AS cohorte_ordre, b.lang AS langue,
           b.niv AS niveau_declare, private.moteur_niveau_n(b.niv) AS niveau_n,
           b.en AS etape_niveau, b.ev AS etape_version, b.er AS etape_rang,
           fz.v AS fuseau,
           CASE WHEN b.dh_id IS NOT NULL AND coalesce(pg_catalog.cardinality(b.dh_jours), 0) > 0 THEN 'demande'
                WHEN coalesce(pg_catalog.cardinality(b.da_j), 0) > 0 THEN 'disponibilites'
                ELSE 'inconnu' END AS voeu_mode,
           CASE WHEN b.dh_id IS NOT NULL AND coalesce(pg_catalog.cardinality(b.dh_jours), 0) > 0 THEN cm.m
                WHEN coalesce(pg_catalog.cardinality(b.da_j), 0) > 0 THEN cd.m
                ELSE '{}'::integer[] END AS voeu_m,
           CASE WHEN b.dh_id IS NOT NULL THEN coalesce(cm.cren, '[]'::jsonb) ELSE '[]'::jsonb END AS voeu_creneaux,
           '{}'::text[] AS voeu_moments,
           b.photo, b.cl AS classe_actuelle, b.dem AS demande_le, b.valide AS compte_valide, b.inc AS incoherent,
           b.lang_sec AS langue_secours
      FROM b
      LEFT JOIN fz ON fz.f IS NOT DISTINCT FROM coalesce(b.dh_fuseau, b.h_fuseau)
      LEFT JOIN cm ON b.dh_id IS NOT NULL AND cm.j = b.dh_jours AND cm.h = b.dh_heures AND cm.f = b.dh_fuseau
      LEFT JOIN cd ON cd.j = b.da_j AND cd.h = b.da_h AND cd.f = b.da_f
  ), appr AS (
    SELECT 'apprenant'::text AS sorte, a.id, hp.household_id AS foyer, a.prenom, NULL::text AS nom, NULL::text AS matricule,
           CASE WHEN a.est_titulaire THEN 'adulte' ELSE 'enfant' END AS type_public,
           coalesce(a.genre::text, c.genre::text) AS genre,
           CASE WHEN a.est_titulaire THEN 'adulte_18_plus' ELSE k.code END AS cohorte,
           CASE WHEN a.est_titulaire THEN (SELECT z.ordre::integer FROM public.cohortes_age z WHERE z.code = 'adulte_18_plus') ELSE k.ordre::integer END AS cohorte_ordre,
           a.langue_code AS langue, a.niveau_declare, private.moteur_niveau_n(a.niveau_declare) AS niveau_n,
           NULL::uuid, NULL::uuid, NULL::integer,
           private.moteur_fuseau_valide(coalesce(c.fuseau_iana, hh.timezone)) AS fuseau,
           CASE WHEN coalesce(pg_catalog.cardinality(a.moments), 0) > 0 THEN 'moments' ELSE 'inconnu' END AS voeu_mode,
           '{}'::integer[] AS voeu_m, '[]'::jsonb AS voeu_creneaux, coalesce(a.moments, '{}'::text[]) AS voeu_moments,
           false AS photo, NULL::uuid AS classe_actuelle, c.recue_le AS demande_le, true AS compte_valide, false AS incoherent,
           a.langue_secours
      FROM public.candidature_apprenants a
      JOIN public.candidatures c ON c.id = a.candidature_id AND c.issue = 'en_cours'
      LEFT JOIN public.profiles hp ON hp.id = c.profile_id
      LEFT JOIN public.households hh ON hh.id = hp.household_id
      LEFT JOIN LATERAL (SELECT z.* FROM public.cohortes_age z
                          WHERE z.actif AND z.type_public = 'enfant' AND a.age BETWEEN z.age_min AND z.age_max_inclus
                          ORDER BY z.ordre LIMIT 1) k ON true
     WHERE a.profil_eleve_id IS NULL AND (pg_catalog.to_jsonb(a) ->> 'retire_le') IS NULL
       AND ((p_univers = 'ids' AND a.id = ANY (coalesce(p_apprenants, '{}'::uuid[])))
            OR (p_univers IN ('sans_classe', 'tous') AND NOT (c.profile_id IS NOT NULL AND c.profile_id = ANY ((SELECT private.moteur_comptes_test())::uuid[]))))
  )
  SELECT * FROM eleves UNION ALL SELECT * FROM appr;
END;
$function$;

-- Aucun regroupement avec une demande individuelle.
CREATE OR REPLACE FUNCTION public.regroupements_c11bis_admin()
 RETURNS SETOF jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
BEGIN
  IF NOT coalesce(
    public.app_account_valid() AND public.app_role() = 'admin',
    false
  ) THEN
    RAISE EXCEPTION 'regroupements_reserves_administration'
      USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  WITH demandes AS (
    SELECT
      d.*,
      p.gender,
      CASE p.gender
        WHEN 'male' THEN 'hommes'
        WHEN 'female' THEN 'femmes'
        ELSE NULL
      END AS genre_public,
      sp.niveau_declare AS niveau_actuel,
      CASE WHEN d.niveau_declare IN (
        'debut_lettres', 'lettres_avec_aide', 'lecture_lente',
        'lecture_courante', 'memorisation_partielle'
      ) THEN d.niveau_declare ELSE NULL END AS niveau,
      public.cle_horaire_utc(d.jours, d.heures_locales, d.fuseau_iana) AS cle_utc,
      h.timezone,
      (p.deleted_at IS NULL
       AND p.account_status IN ('active', 'provisional_active')
       AND (p.access_until IS NULL OR p.access_until > pg_catalog.now())
       AND h.status = 'active' AND h.deleted_at IS NULL
       AND sp.deleted_at IS NULL
       AND c.actif AND l.actif
       AND NOT EXISTS (
         SELECT 1 FROM public.groupe_membres gm
          WHERE gm.student_id = d.eleve_id AND gm.left_at IS NULL
       )) AS eligible
    FROM public.demandes_horaires_famille d
    JOIN public.profiles p ON p.id = d.eleve_id
    LEFT JOIN public.student_profiles sp ON sp.profile_id = d.eleve_id
    LEFT JOIN public.cohortes_age c
      ON c.code = sp.cohorte AND c.type_public = d.type_public
    LEFT JOIN public.langues_cours l
      ON l.code = d.langue_code AND l.code = sp.langue_cours
    LEFT JOIN public.households h ON h.id = p.household_id
    WHERE d.etat = 'envoyee' AND d.format = 'classe'
  ),
  complets AS (
    SELECT d.*,
      public.c11bis_cle_regroupement(
        d.type_public, d.langue_code, d.jours, d.heures_locales,
        d.fuseau_iana, d.genre_public, d.niveau
      ) AS cle_famille
    FROM demandes d
    WHERE d.eligible
      AND d.genre_public IS NOT NULL
      AND d.niveau IS NOT NULL
  ),
  agr AS (
    SELECT
      public.c11bis_id_regroupement(cle_famille) AS regroupement_id,
      cle_famille,
      type_public,
      langue_code,
      genre_public,
      niveau,
      count(*)::integer AS nombre_eleves,
      CASE type_public
        WHEN 'adulte' THEN public.app_config_int('groupe.capacite_adulte', 6)
        ELSE public.app_config_int('groupe.capacite_enfant', 5)
      END AS quota
    FROM complets
    GROUP BY cle_famille, type_public, langue_code, genre_public, niveau
  ),
  inconnus AS (
    SELECT d.*,
      CASE
        WHEN d.genre_public IS NULL THEN 'genre_inconnu'
        ELSE 'niveau_inconnu'
      END AS motif_incomplet
    FROM demandes d
    WHERE d.eligible
      AND (d.genre_public IS NULL OR d.niveau IS NULL)
  )
  SELECT pg_catalog.jsonb_build_object(
    'regroupement_id', a.regroupement_id,
    'type_public', a.type_public,
    'langue_code', a.langue_code,
    'langue_nom', lc.nom_humain,
    'genre_public', a.genre_public,
    'niveau', a.niveau,
    'fuseau_iana', e.fuseau_iana,
    'occurrences', (
      SELECT coalesce(pg_catalog.jsonb_agg(
        pg_catalog.jsonb_build_object(
          'jour_iso', e.jours[i], 'heure', e.heures_locales[i], 'minute', 0
        ) ORDER BY i
      ), '[]'::jsonb)
      FROM pg_catalog.generate_subscripts(e.jours, 1) AS positions(i)
    ),
    'nombre_eleves', a.nombre_eleves,
    'quota', a.quota,
    'autres_fuseaux', coalesce(e.autres_fuseaux, '[]'::jsonb),
    'peut_creer_classe', a.nombre_eleves >= a.quota,
    'classe', e.classe
  )
  FROM agr a
  JOIN public.langues_cours lc ON lc.code = a.langue_code
  LEFT JOIN LATERAL (
    SELECT c.*,
      CASE WHEN existing.groupe_id IS NULL THEN NULL ELSE
        pg_catalog.jsonb_build_object(
          'classe_id', existing.groupe_id,
          'libelle', existing.libelle,
          'genre_classe', existing.genre_public,
          'peut_affecter_enseignant',
            existing.teacher_id IS NULL
            AND existing.etat = 'en_attente_enseignant'
        ) END AS classe,
      (
        SELECT pg_catalog.jsonb_agg(
          pg_catalog.jsonb_build_object(
            'fuseau', z.timezone,
            'jour_iso', h.heure ->> 'jour_iso',
            'heure', (h.heure ->> 'heure')::integer,
            'minute', (h.heure ->> 'minute')::integer,
            'decalage_jour', (h.heure ->> 'decalage_jour')::integer
          ) ORDER BY z.timezone, (h.heure ->> 'jour_iso')::integer
        )
        FROM (
          SELECT DISTINCT d.timezone
            FROM complets d
           WHERE d.cle_famille = a.cle_famille
             AND d.timezone <> c.fuseau_iana
        ) z
        CROSS JOIN LATERAL pg_catalog.jsonb_array_elements(
          public.traduire_occurrences_fuseau(
            c.jours, c.heures_locales, c.fuseau_iana, z.timezone
          )
        ) h(heure)
      ) AS autres_fuseaux
    FROM LATERAL (
      SELECT d.fuseau_iana, d.jours, d.heures_locales
        FROM complets d
       WHERE d.cle_famille = a.cle_famille
       ORDER BY d.created_at, d.id
       LIMIT 1
    ) c
    LEFT JOIN LATERAL (
      SELECT g.id AS groupe_id, g.libelle, g.genre_public,
             g.teacher_id, g.etat
        FROM public.groupes g
       WHERE g.ended_at IS NULL
         AND g.teacher_id IS NULL
         AND g.etat = 'en_attente_enseignant'
         AND g.type_public = a.type_public
         AND g.langue_code = a.langue_code
         AND g.genre_public = a.genre_public
         AND g.niveau = a.niveau
         AND public.cle_horaire_utc(
           ARRAY(SELECT gc.weekday FROM public.groupe_creneaux gc
                  WHERE gc.groupe_id = g.id ORDER BY gc.weekday, gc.hour_local),
           ARRAY(SELECT gc.hour_local FROM public.groupe_creneaux gc
                  WHERE gc.groupe_id = g.id ORDER BY gc.weekday, gc.hour_local),
           g.timezone_iana
         ) = public.cle_horaire_utc(
           c.jours, c.heures_locales, c.fuseau_iana
         )
       ORDER BY g.created_at, g.id
       LIMIT 1
    ) existing ON true
  ) e ON true

  UNION ALL

  SELECT pg_catalog.jsonb_build_object(
    'regroupement_id', i.id,
    'type_public', i.type_public,
    'langue_code', i.langue_code,
    'langue_nom', lc.nom_humain,
    'genre_public', i.genre_public,
    'niveau', i.niveau,
    'etat', 'a_completer',
    'motif_a_completer', i.motif_incomplet,
    'fuseau_iana', i.fuseau_iana,
    'occurrences', (
      SELECT coalesce(pg_catalog.jsonb_agg(
        pg_catalog.jsonb_build_object(
          'jour_iso', i.jours[j], 'heure', i.heures_locales[j], 'minute', 0
        ) ORDER BY j
      ), '[]'::jsonb)
      FROM pg_catalog.generate_subscripts(i.jours, 1) AS positions(j)
    ),
    'nombre_eleves', 1,
    'quota', CASE i.type_public
      WHEN 'adulte' THEN public.app_config_int('groupe.capacite_adulte', 6)
      ELSE public.app_config_int('groupe.capacite_enfant', 5)
    END,
    'autres_fuseaux', '[]'::jsonb,
    'peut_creer_classe', false,
    'classe', NULL
  )
  FROM inconnus i
  JOIN public.langues_cours lc ON lc.code = i.langue_code

  UNION ALL

  SELECT pg_catalog.jsonb_build_object(
    'regroupement_id', 'g:' || g.id::text,
    'type_public', g.type_public,
    'langue_code', g.langue_code,
    'langue_nom', lc.nom_humain,
    'genre_public', g.genre_public,
    'niveau', g.niveau,
    'fuseau_iana', g.timezone_iana,
    'occurrences', coalesce(slots.valeurs, '[]'::jsonb),
    'nombre_eleves', membres.nombre,
    'quota', g.seuil_max,
    'autres_fuseaux', '[]'::jsonb,
    'peut_creer_classe', false,
    'classe', pg_catalog.jsonb_build_object(
      'classe_id', g.id,
      'libelle', g.libelle,
      'genre_classe', g.genre_public,
      'peut_affecter_enseignant', a.peut_affecter_enseignant
    )
  )
  FROM public.classes_a_confirmer_admin() a
  JOIN public.groupes g ON g.id = a.classe_id
  JOIN public.langues_cours lc ON lc.code = g.langue_code
  LEFT JOIN LATERAL (
    SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
      'jour_iso', gc.weekday, 'heure', gc.hour_local, 'minute', 0
    ) ORDER BY gc.weekday, gc.hour_local) AS valeurs
    FROM public.groupe_creneaux gc WHERE gc.groupe_id = g.id
  ) slots ON true
  LEFT JOIN LATERAL (
    SELECT count(*)::integer AS nombre
    FROM public.groupe_membres gm
    WHERE gm.groupe_id = g.id AND gm.left_at IS NULL
  ) membres ON true
  ORDER BY 1;
END;
$function$;

-- Aucun regroupement avec une demande individuelle.
CREATE OR REPLACE FUNCTION public.regroupements_demandes_horaires_admin()
 RETURNS TABLE(regroupement_id text, type_public text, langue_code text, fuseau_iana text, jours smallint[], heures_locales smallint[], nombre_eleves integer, quota integer, pret boolean)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if not coalesce(public.app_role() = 'admin' and public.app_account_valid(), false) then
    raise exception 'acces reserve a l''administration';
  end if;

  return query
  with preparation as (
    select
      d.*,
      o.fuseau_iana as fuseau_offre,
      o.jours as jours_offre,
      o.heure_locale as heure_offre,
      u.jours_utc,
      u.heures_utc,
      p.deleted_at as profil_supprime,
      p.account_status,
      p.access_until,
      h.status as foyer_status,
      h.deleted_at as foyer_supprime,
      sp.deleted_at as apprentissage_supprime,
      c.actif as cohorte_active,
      l.actif as langue_active,
      not exists (
        select 1 from public.groupe_membres gm
        where gm.student_id = d.eleve_id and gm.left_at is null
      ) as sans_classe_active
    from public.demandes_horaires_famille d
    join public.profiles p on p.id = d.eleve_id
    left join public.households h on h.id = p.household_id
    left join public.student_profiles sp on sp.profile_id = d.eleve_id
    left join public.cohortes_age c on c.code = sp.cohorte
      and c.type_public = d.type_public
    left join public.langues_cours l on l.code = sp.langue_cours
      and l.code = d.langue_code
    left join public.offres_horaires o on o.id = d.offre_id
    left join lateral (
      select
        pg_catalog.array_agg(n.jour_iso order by n.jour_iso, n.heure_locale) as jours_utc,
        pg_catalog.array_agg(n.heure_locale order by n.jour_iso, n.heure_locale) as heures_utc
      from public.creneaux_normalises_utc(d.jours, d.heures_locales, d.fuseau_iana) n
    ) u on d.source = 'personnalisee'
    where d.etat = 'envoyee' and d.format = 'classe'
  ),
  horaires as (
    select
      p.*,
      case when p.source = 'offre' then 'o:' || p.offre_id::text
           else 'p:' || pg_catalog.md5(
             p.type_public || '|' || p.langue_code || '|' ||
             public.cle_horaire_utc(p.jours, p.heures_locales, p.fuseau_iana)
           )
      end as cle,
      case when p.source = 'offre' then p.fuseau_offre else p.fuseau_iana end as fuseau_groupe,
      case when p.source = 'offre' then p.jours_offre else p.jours_utc end as jours_groupe,
      case when p.source = 'offre'
           then pg_catalog.array_fill(p.heure_offre, array[cardinality(p.jours_offre)])
           else p.heures_utc
      end as heures_groupe,
      (p.profil_supprime is null
       and p.account_status in ('active', 'provisional_active')
       and (p.access_until is null or p.access_until > pg_catalog.now())
       and p.foyer_status = 'active' and p.foyer_supprime is null
       and p.apprentissage_supprime is null
       and p.cohorte_active and p.langue_active
       and p.sans_classe_active) as eligible
    from preparation p
  ),
  quotas as (
    select
      h.cle,
      h.type_public,
      h.langue_code,
      pg_catalog.mode() WITHIN GROUP (ORDER BY h.fuseau_groupe) as fuseau_groupe,
      h.jours_groupe,
      h.heures_groupe,
      count(*) filter (where h.eligible)::integer as nombre,
      case h.type_public
        when 'adulte' then public.app_config_int('groupe.capacite_adulte', 6)
        else public.app_config_int('groupe.capacite_enfant', 5)
      end as capacite
    from horaires h
    group by h.cle, h.type_public, h.langue_code,
             h.jours_groupe, h.heures_groupe
  )
  select
    q.cle, q.type_public, q.langue_code, q.fuseau_groupe,
    q.jours_groupe, q.heures_groupe, q.nombre, q.capacite,
    q.nombre >= q.capacite
  from quotas q
  order by q.type_public, q.langue_code, q.cle;
end;
$function$;

-- Une classe ne prend jamais une demande individuelle.
CREATE OR REPLACE FUNCTION public.creer_classe_depuis_regroupement(p_regroupement_id uuid, p_cle_idempotence uuid, p_libelle text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_type text;
  v_langue text;
  v_fuseau text;
  v_jours smallint[];
  v_heures smallint[];
  v_genre text;
  v_niveau text;
  v_quota integer;
  v_groupe uuid;
  v_student uuid;
  v_count integer;
BEGIN
  IF NOT coalesce(
       private.a_capacite('classes.gerer'),
       false
     ) THEN
    RAISE EXCEPTION 'creation_classe_non_autorisee'
      USING ERRCODE = '42501';
  END IF;
  IF p_regroupement_id IS NULL
     OR p_cle_idempotence IS NULL THEN
    RAISE EXCEPTION 'parametres_creation_classe_invalides'
      USING ERRCODE = '22023';
  END IF;

  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('classe-idempotence:' || p_cle_idempotence::text, 0)
  );

  SELECT c.groupe_id INTO v_groupe
    FROM public.demandes_horaires_creation_classe c
   WHERE c.cle_idempotence = p_cle_idempotence;
  IF FOUND THEN
    IF EXISTS (
      SELECT 1 FROM public.demandes_horaires_creation_classe c
       WHERE c.cle_idempotence = p_cle_idempotence
         AND c.regroupement_id = p_regroupement_id::text
    ) THEN
      RETURN v_groupe;
    END IF;
    RAISE EXCEPTION 'cle_idempotence_deja_utilisee';
  END IF;

  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('regroupement-c11bis:' || p_regroupement_id::text, 0)
  );

  SELECT
    d.type_public,
    d.langue_code,
    CASE p.gender WHEN 'male' THEN 'hommes' WHEN 'female' THEN 'femmes' END,
    d.niveau_declare,
    d.fuseau_iana,
    d.jours,
    d.heures_locales,
    CASE d.type_public
      WHEN 'adulte' THEN public.app_config_int('groupe.capacite_adulte', 6)
      ELSE public.app_config_int('groupe.capacite_enfant', 5)
    END
  INTO v_type, v_langue, v_genre, v_niveau, v_fuseau, v_jours, v_heures, v_quota
  FROM public.demandes_horaires_famille d
  JOIN public.profiles p ON p.id = d.eleve_id
  JOIN public.student_profiles sp ON sp.profile_id = d.eleve_id
  JOIN public.cohortes_age c ON c.code = sp.cohorte AND c.type_public = d.type_public
  JOIN public.langues_cours l ON l.code = sp.langue_cours AND l.code = d.langue_code
  JOIN public.households h ON h.id = p.household_id
  WHERE d.etat = 'envoyee' AND d.format = 'classe'
    AND p.gender IN ('male', 'female')
    AND sp.niveau_declare = d.niveau_declare
    AND d.niveau_declare IN (
      'debut_lettres', 'lettres_avec_aide', 'lecture_lente',
      'lecture_courante', 'memorisation_partielle'
    )
    AND public.c11bis_id_regroupement(public.c11bis_cle_regroupement(
      d.type_public, d.langue_code, d.jours, d.heures_locales, d.fuseau_iana,
      CASE p.gender WHEN 'male' THEN 'hommes' WHEN 'female' THEN 'femmes' END,
      d.niveau_declare
    )) = p_regroupement_id
    AND p.deleted_at IS NULL
    AND p.account_status IN ('active', 'provisional_active')
    AND (p.access_until IS NULL OR p.access_until > pg_catalog.now())
    AND h.status = 'active' AND h.deleted_at IS NULL
    AND sp.deleted_at IS NULL
    AND c.actif AND l.actif
    AND NOT EXISTS (
      SELECT 1 FROM public.groupe_membres gm
       WHERE gm.student_id = d.eleve_id AND gm.left_at IS NULL
    )
  ORDER BY d.created_at, d.id
  LIMIT 1
  FOR UPDATE OF d;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'regroupement_introuvable';
  END IF;

  SELECT count(*)::integer INTO v_count
    FROM public.demandes_horaires_famille d
    JOIN public.profiles p ON p.id = d.eleve_id
    JOIN public.student_profiles sp ON sp.profile_id = d.eleve_id
    JOIN public.cohortes_age c ON c.code = sp.cohorte AND c.type_public = d.type_public
    JOIN public.langues_cours l ON l.code = sp.langue_cours AND l.code = d.langue_code
    JOIN public.households h ON h.id = p.household_id
   WHERE d.etat = 'envoyee' AND d.format = 'classe'
     AND p.gender = (CASE v_genre WHEN 'hommes' THEN 'male' WHEN 'femmes' THEN 'female' END)::public.gender
     AND d.type_public = v_type
     AND d.langue_code = v_langue
     AND d.niveau_declare = v_niveau
     AND sp.niveau_declare = d.niveau_declare
     AND public.c11bis_id_regroupement(public.c11bis_cle_regroupement(
       d.type_public, d.langue_code, d.jours, d.heures_locales, d.fuseau_iana,
       v_genre, d.niveau_declare
     )) = p_regroupement_id
     AND p.deleted_at IS NULL
     AND p.account_status IN ('active', 'provisional_active')
     AND (p.access_until IS NULL OR p.access_until > pg_catalog.now())
     AND h.status = 'active' AND h.deleted_at IS NULL
     AND sp.deleted_at IS NULL AND c.actif AND l.actif
     AND NOT EXISTS (
       SELECT 1 FROM public.groupe_membres gm
        WHERE gm.student_id = d.eleve_id AND gm.left_at IS NULL
     );

  IF v_count < v_quota THEN
    RAISE EXCEPTION 'regroupement_incoherent';
  END IF;

  INSERT INTO public.groupes
    (teacher_id, etat, type_public, seuil_max, libelle, weekday, hour_local,
     timezone_iana, langue_code, genre_public, niveau)
  VALUES
    (NULL, 'en_attente_enseignant', v_type, v_quota, nullif(btrim(p_libelle), ''),
     v_jours[1], v_heures[1], v_fuseau, v_langue, v_genre, v_niveau)
  RETURNING id INTO v_groupe;

  FOR v_count IN 1..cardinality(v_jours) LOOP
    INSERT INTO public.groupe_creneaux (groupe_id, weekday, hour_local)
    VALUES (v_groupe, v_jours[v_count], v_heures[v_count])
    ON CONFLICT (groupe_id, weekday, hour_local) DO NOTHING;
  END LOOP;

  FOR v_student IN
    SELECT d.eleve_id
      FROM public.demandes_horaires_famille d
      JOIN public.profiles p ON p.id = d.eleve_id
      JOIN public.student_profiles sp ON sp.profile_id = d.eleve_id
      JOIN public.cohortes_age c ON c.code = sp.cohorte AND c.type_public = d.type_public
      JOIN public.langues_cours l ON l.code = sp.langue_cours AND l.code = d.langue_code
      JOIN public.households h ON h.id = p.household_id
     WHERE d.etat = 'envoyee' AND d.format = 'classe'
       AND p.gender = (CASE v_genre WHEN 'hommes' THEN 'male' WHEN 'femmes' THEN 'female' END)::public.gender
       AND d.type_public = v_type AND d.langue_code = v_langue
       AND d.niveau_declare = v_niveau AND sp.niveau_declare = d.niveau_declare
       AND public.c11bis_id_regroupement(public.c11bis_cle_regroupement(
         d.type_public, d.langue_code, d.jours, d.heures_locales, d.fuseau_iana,
         v_genre, d.niveau_declare
       )) = p_regroupement_id
       AND p.deleted_at IS NULL
       AND p.account_status IN ('active', 'provisional_active')
       AND (p.access_until IS NULL OR p.access_until > pg_catalog.now())
       AND h.status = 'active' AND h.deleted_at IS NULL
       AND sp.deleted_at IS NULL AND c.actif AND l.actif
       AND NOT EXISTS (
         SELECT 1 FROM public.groupe_membres gm
          WHERE gm.student_id = d.eleve_id AND gm.left_at IS NULL
       )
     ORDER BY d.created_at, d.id
     LIMIT v_quota
     FOR UPDATE OF d
  LOOP
    PERFORM private.fratrie_verifier(v_groupe, v_student);
    IF EXISTS (SELECT 1 FROM pg_catalog.unnest(private.ge_placement_refus(v_student, v_groupe)) AS r
                WHERE r <> 'eleve_non_officiel') THEN
      RAISE EXCEPTION 'placement refuse : %', (SELECT r FROM pg_catalog.unnest(private.ge_placement_refus(v_student, v_groupe)) AS r
                                                WHERE r <> 'eleve_non_officiel' LIMIT 1)
        USING ERRCODE = 'P0001';
    END IF;
    INSERT INTO public.groupe_membres (groupe_id, student_id)
    VALUES (v_groupe, v_student);
    UPDATE public.demandes_horaires_famille
       SET etat = 'classe_validee', groupe_id = v_groupe, updated_at = pg_catalog.now()
     WHERE eleve_id = v_student AND etat = 'envoyee' AND format = 'classe';
  END LOOP;

  IF (SELECT count(*) FROM public.groupe_membres
       WHERE groupe_id = v_groupe AND left_at IS NULL) < v_quota THEN
    RAISE EXCEPTION 'regroupement_incoherent';
  END IF;

  INSERT INTO public.demandes_horaires_creation_classe
    (cle_idempotence, regroupement_id, groupe_id, cree_par)
  VALUES (p_cle_idempotence, p_regroupement_id::text, v_groupe, auth.uid());

  PERFORM public.log_sensitive_access(
    'classe_creee_depuis_regroupement', 'groupes', v_groupe::text,
    pg_catalog.jsonb_build_object(
      'regroupement_id', p_regroupement_id,
      'genre_public', v_genre,
      'niveau', v_niveau
    )
  );

  IF pg_catalog.to_regclass('public.notifications') IS NOT NULL THEN
    EXECUTE $sql$
      INSERT INTO public.notifications
        (destinataire, foyer_id, evenement, params, destination)
      SELECT DISTINCT h.primary_guardian_id, h.id, 'classe_validee',
             pg_catalog.jsonb_build_object('groupe_id', $1), '/tuteur/demandes'
        FROM public.groupe_membres gm
        JOIN public.profiles p ON p.id = gm.student_id
        JOIN public.households h ON h.id = p.household_id
       WHERE gm.groupe_id = $1
         AND gm.left_at IS NULL
         AND h.primary_guardian_id IS NOT NULL
    $sql$ USING v_groupe;
  END IF;

  RETURN v_groupe;
END;
$function$;

-- Les enseignants libres, pour la duree demandee.
CREATE OR REPLACE FUNCTION private.cy_enseignants(p_demandes uuid[])
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
 SET jit TO 'off'
AS $function$
DECLARE
  r record;
  v_nb jsonb;
  v_res jsonb := '{}'::jsonb;
BEGIN
  IF p_demandes IS NULL OR pg_catalog.cardinality(p_demandes) = 0 THEN
    RETURN v_res;
  END IF;
  FOR r IN
    SELECT (pg_catalog.array_agg(d.eleve_id ORDER BY d.eleve_id))[1] AS rep,
           pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
             'jeton', d.id::text, 'langue', d.langue_code, 'groupe', NULL,
             'creneaux', (SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                                   'jour', d.jours[i], 'heure', d.heures_locales[i],
                                   'duree', coalesce(d.duree_minutes::integer, app_private.duree_seance_minutes(NULL, d.type_public)), 'fuseau', d.fuseau_iana))
                            FROM pg_catalog.generate_subscripts(d.jours, 1) i))) AS cartes
      FROM public.demandes_horaires_famille d
      JOIN public.profiles p ON p.id = d.eleve_id
      JOIN public.student_profiles sp ON sp.profile_id = d.eleve_id AND sp.deleted_at IS NULL
     WHERE d.id = ANY (p_demandes) AND p.gender IS NOT NULL AND sp.cohorte IS NOT NULL
     GROUP BY p.gender, sp.cohorte
  LOOP
    v_nb := coalesce(private.of_nombres_cartes(r.rep, r.cartes), '{}'::jsonb);
    SELECT v_res || coalesce(pg_catalog.jsonb_object_agg(x.key, (x.value ->> 'nb_enseignants')::integer), '{}'::jsonb)
      INTO v_res
      FROM pg_catalog.jsonb_each(v_nb) x;
  END LOOP;
  RETURN v_res;
END;
$function$;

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

-- Le meme geste sur la page d'une demande.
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
  v_seuil integer := public.app_config_int('groupe.minimum_lancement', 4);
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
                  || CASE WHEN v_creer THEN '["creer_classe_depuis_demandes"]'::jsonb ELSE '[]'::jsonb END
                  || CASE WHEN v_d.format = 'individuel' THEN '["creer_cours_individuel_depuis_demande"]'::jsonb
                          ELSE '[]'::jsonb END;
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

-- Proposer un autre creneau a une demande individuelle : ses seances, sa duree.
CREATE OR REPLACE FUNCTION public.contre_proposer(p_demande uuid, p_creneau jsonb, p_motif text, p_cle uuid, p_delai_heures integer DEFAULT 72)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
 SET jit TO 'off'
AS $function$
DECLARE
  v_o jsonb;
  v_acteur uuid;
  v_d public.demandes_horaires_famille%ROWTYPE;
  v_foyer uuid;
  v_k integer := public.app_config_int('groupe.seances_par_semaine', 3);
  v_jours integer[];
  v_heures integer[];
  v_heure integer;
  v_minute integer := 0;
  v_fz text;
  v_classe uuid;
  v_g public.groupes%ROWTYPE;
  v_raisons text[];
  v_prop jsonb;
  v_nb jsonb;
  v_ens integer;
  v_genre text;
  v_cohorte text;
  v_niveau text;
  v_dem integer;
  v_places integer;
  v_echeance timestamptz;
BEGIN
  v_o := private.ge_ouvrir('contre_proposer', p_cle,
           pg_catalog.jsonb_build_object('demande', p_demande, 'creneau', p_creneau, 'delai', p_delai_heures), p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  v_acteur := (v_o ->> 'acteur')::uuid;
  IF p_delai_heures IS NULL OR p_delai_heures NOT BETWEEN 1 AND 336 THEN
    RETURN private.ge_refuser('contre_proposer', v_o, 'parametre_invalide',
             pg_catalog.jsonb_build_object('champ', 'p_delai_heures'), 'demande', p_demande);
  END IF;
  SELECT d.* INTO v_d FROM public.demandes_horaires_famille d WHERE d.id = p_demande;
  IF NOT FOUND THEN
    RETURN private.ge_refuser('contre_proposer', v_o, 'introuvable',
             pg_catalog.jsonb_build_object('cible', 'demande'), 'demande', p_demande);
  END IF;
  v_foyer := private.ge_foyer_de(v_d.eleve_id);
  PERFORM private.ge_verrouiller('foyer', coalesce(v_foyer, v_d.eleve_id));
  PERFORM private.ge_verrouiller('eleve', v_d.eleve_id);
  SELECT d.* INTO v_d FROM public.demandes_horaires_famille d WHERE d.id = p_demande FOR UPDATE;
  IF v_d.etat <> 'envoyee' THEN
    RETURN private.ge_refuser('contre_proposer', v_o, 'demande_deja_traitee',
             pg_catalog.jsonb_build_object('etat', v_d.etat), 'demande', p_demande);
  END IF;
  IF v_d.contre_proposition IS NOT NULL AND v_d.contre_proposition_reponse IS NULL THEN
    RETURN private.ge_refuser('contre_proposer', v_o, 'etat_incompatible',
             pg_catalog.jsonb_build_object('etat', 'contre_proposee'), 'demande', p_demande);
  END IF;
  IF v_d.format = 'individuel' THEN
    v_k := v_d.seances_semaine;
  END IF;
  SELECT p.gender::text, sp.cohorte, coalesce(v_d.niveau_declare, sp.niveau_declare) INTO v_genre, v_cohorte, v_niveau
    FROM public.profiles p LEFT JOIN public.student_profiles sp ON sp.profile_id = p.id AND sp.deleted_at IS NULL
   WHERE p.id = v_d.eleve_id;

  IF pg_catalog.jsonb_typeof(p_creneau) IS DISTINCT FROM 'object' THEN
    RETURN private.ge_refuser('contre_proposer', v_o, 'parametre_invalide',
             pg_catalog.jsonb_build_object('champ', 'p_creneau'), 'demande', p_demande);
  END IF;

  IF p_creneau ? 'classe' THEN
    -- Une classe existante : ouverte, du meme public et de la meme langue, avec de la place, qui accepte l'eleve.
    IF coalesce(p_creneau ->> 'classe', '') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
      RETURN private.ge_refuser('contre_proposer', v_o, 'parametre_invalide',
               pg_catalog.jsonb_build_object('champ', 'classe'), 'demande', p_demande);
    END IF;
    v_classe := (p_creneau ->> 'classe')::uuid;
    SELECT g.* INTO v_g FROM public.groupes g WHERE g.id = v_classe;
    IF NOT FOUND OR v_g.ended_at IS NOT NULL THEN
      RETURN private.ge_refuser('contre_proposer', v_o, 'introuvable',
               pg_catalog.jsonb_build_object('cible', 'classe'), 'demande', p_demande);
    END IF;
    IF v_g.type_public <> v_d.type_public OR coalesce(v_g.langue_code, v_d.langue_code) <> v_d.langue_code THEN
      RETURN private.ge_refuser('contre_proposer', v_o, 'classe_incompatible',
               pg_catalog.jsonb_build_object('classe', v_classe), 'demande', p_demande);
    END IF;
    IF (SELECT pg_catalog.count(*) FROM public.groupe_membres m WHERE m.groupe_id = v_classe AND m.left_at IS NULL) >= v_g.seuil_max THEN
      RETURN private.ge_refuser('contre_proposer', v_o, 'classe_complete',
               pg_catalog.jsonb_build_object('classe', v_classe), 'demande', p_demande);
    END IF;
    v_raisons := private.ge_placement_refus(v_d.eleve_id, v_classe);
    IF pg_catalog.cardinality(v_raisons) > 0 THEN
      RETURN private.ge_refuser('contre_proposer', v_o, 'placement_impossible',
               pg_catalog.jsonb_build_object('raisons', pg_catalog.to_jsonb(v_raisons)), 'demande', p_demande);
    END IF;
    SELECT pg_catalog.array_agg(c.weekday::integer ORDER BY c.weekday, c.hour_local),
           pg_catalog.array_agg(c.hour_local::integer ORDER BY c.weekday, c.hour_local)
      INTO v_jours, v_heures
      FROM (SELECT gc.weekday, gc.hour_local FROM public.groupe_creneaux gc WHERE gc.groupe_id = v_classe
            UNION SELECT v_g.weekday, v_g.hour_local
             WHERE NOT EXISTS (SELECT 1 FROM public.groupe_creneaux gc WHERE gc.groupe_id = v_classe)) c;
    v_prop := pg_catalog.jsonb_build_object('sorte', 'classe', 'classe', v_classe,
                'jours', pg_catalog.to_jsonb(v_jours), 'heures_locales', pg_catalog.to_jsonb(v_heures), 'fuseau', v_g.timezone_iana);
  ELSE
    -- Une cellule : v_k jours distincts, une heure, un fuseau ; un enseignant au moins et une place au moins.
    IF pg_catalog.jsonb_typeof(p_creneau -> 'jours') IS DISTINCT FROM 'array'
       OR EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements_text(p_creneau -> 'jours') j WHERE j !~ '^[1-7]$')
       OR coalesce(p_creneau ->> 'heure', '') !~ '^[0-9]{1,2}$' OR (p_creneau ->> 'heure')::integer > 23
       OR ((p_creneau ->> 'minute') IS NOT NULL AND (p_creneau ->> 'minute') !~ '^(0|15|30|45)$') THEN
      RETURN private.ge_refuser('contre_proposer', v_o, 'creneaux_invalides',
               pg_catalog.jsonb_build_object('champ', 'p_creneau'), 'demande', p_demande);
    END IF;
    SELECT pg_catalog.array_agg(DISTINCT j::integer ORDER BY j::integer) INTO v_jours
      FROM pg_catalog.jsonb_array_elements_text(p_creneau -> 'jours') j;
    v_heure := (p_creneau ->> 'heure')::integer;
    -- CY-S2 : la minute (pas de 15), 0 par defaut.
    v_minute := coalesce((p_creneau ->> 'minute')::integer, 0);
    v_fz := coalesce(private.moteur_fuseau_valide(p_creneau ->> 'fuseau'), v_d.fuseau_iana);
    IF pg_catalog.cardinality(v_jours) <> v_k
       OR pg_catalog.cardinality(v_jours) <> pg_catalog.jsonb_array_length(p_creneau -> 'jours')
       OR (p_creneau ? 'fuseau' AND private.moteur_fuseau_valide(p_creneau ->> 'fuseau') IS NULL) THEN
      RETURN private.ge_refuser('contre_proposer', v_o, 'creneaux_invalides',
               pg_catalog.jsonb_build_object('champ', 'p_creneau', 'jours_attendus', v_k), 'demande', p_demande);
    END IF;
    IF v_fz = v_d.fuseau_iana AND v_jours = v_d.jours::integer[]
       AND pg_catalog.array_fill(v_heure, ARRAY[v_k]) = v_d.heures_locales::integer[]
       AND pg_catalog.array_fill(v_minute, ARRAY[v_k])
           = coalesce(v_d.minutes_locales::integer[], pg_catalog.array_fill(0, ARRAY[v_k])) THEN
      RETURN private.ge_refuser('contre_proposer', v_o, 'creneau_identique', '{}'::jsonb, 'demande', p_demande);
    END IF;
    v_nb := private.of_nombres_cartes(v_d.eleve_id, pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object(
              'jeton', 'cy', 'langue', v_d.langue_code, 'groupe', NULL,
              'creneaux', (SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('jour', j, 'heure', v_heure,
                             'duree', coalesce(v_d.duree_minutes::integer, app_private.duree_seance_minutes(NULL, v_d.type_public)) + v_minute, 'fuseau', v_fz))
                             FROM pg_catalog.unnest(v_jours) j))));
    v_ens := coalesce((v_nb -> 'cy' ->> 'nb_enseignants')::integer, 0);
    IF v_ens < 1 THEN
      RETURN private.ge_refuser('contre_proposer', v_o, 'aucun_enseignant', '{}'::jsonb, 'demande', p_demande);
    END IF;
    SELECT coalesce(pg_catalog.sum(x.n), 0)::integer INTO v_dem
      FROM private.cy_demandes_par_jeton(v_d.type_public, v_d.langue_code, v_genre, v_cohorte, v_d.eleve_id) x
     WHERE x.jeton = pg_catalog.md5(v_d.type_public || '|' || v_d.langue_code || '|' || private.moteur_signature(private.cy_decaler(
             private.moteur_plat(private.moteur_lundis(), v_jours, pg_catalog.array_fill(v_heure, ARRAY[v_k]),
                                 pg_catalog.array_fill(v_fz, ARRAY[v_k])), pg_catalog.array_fill(v_minute, ARRAY[v_k]))));
    -- Un cours individuel ne prend aucune place de classe : un enseignant libre suffit.
    v_places := CASE WHEN v_d.format = 'individuel' THEN v_ens
                     ELSE v_ens * private.cy_taille(v_d.type_public, v_niveau) - v_dem END;
    IF v_places < 1 THEN
      RETURN private.ge_refuser('contre_proposer', v_o, 'creneau_complet',
               pg_catalog.jsonb_build_object('enseignants', v_ens, 'demandes', v_dem), 'demande', p_demande);
    END IF;
    v_prop := pg_catalog.jsonb_build_object('sorte', 'cellule', 'jours', pg_catalog.to_jsonb(v_jours),
                'heures_locales', pg_catalog.to_jsonb(pg_catalog.array_fill(v_heure, ARRAY[v_k])),
                'minute', v_minute, 'minutes_locales', pg_catalog.to_jsonb(pg_catalog.array_fill(v_minute, ARRAY[v_k])),
                'fuseau', v_fz,
                'enseignants', v_ens, 'places_restantes', v_places);
  END IF;

  v_echeance := pg_catalog.now() + pg_catalog.make_interval(hours => p_delai_heures);
  UPDATE public.demandes_horaires_famille
     SET contre_proposition = v_prop,
         contre_proposee_le = pg_catalog.now(),
         contre_proposition_echeance = v_echeance,
         contre_proposition_reponse = NULL,
         contre_proposition_repondue_le = NULL,
         prise_en_charge_par = coalesce(prise_en_charge_par, v_acteur),
         prise_en_charge_le = coalesce(prise_en_charge_le, pg_catalog.now()),
         updated_at = pg_catalog.now()
   WHERE id = p_demande;
  PERFORM private.push1_clore(ARRAY['demande_horaire_recue'], p_demande::text);
  PERFORM private.ge_notifier_famille(v_d.eleve_id, 'creneau_contre_propose',
    pg_catalog.jsonb_build_object('demande_id', p_demande, 'eleve_id', v_d.eleve_id,
      'echeance', private.cy_iso(v_echeance), 'creneau', v_prop - 'enseignants' - 'places_restantes'),
    '/tuteur/demandes', 'cy_cp:' || p_demande::text || ':' || pg_catalog.gen_random_uuid()::text);
  RETURN private.ge_conclure('contre_proposer', p_cle, v_o, 'fait', '{}'::jsonb,
           pg_catalog.jsonb_build_object('demande', p_demande, 'etat', 'contre_proposee', 'contre_proposition', v_prop,
             'echeance', private.cy_iso(v_echeance)),
           'demande', p_demande, v_foyer, v_o ->> 'motif', pg_catalog.jsonb_build_object('contre_proposition', v_prop));
END;
$function$;

-- Accepter une classe change le format de la demande.
CREATE OR REPLACE FUNCTION public.repondre_contre_proposition(p_demande uuid, p_accepte boolean, p_cle uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_acteur uuid := auth.uid();
  v_d public.demandes_horaires_famille%ROWTYPE;
  v_emp text;
  v_i private.ge_idempotence;
  v_foyer uuid;
  v_rep text := CASE WHEN p_accepte THEN 'acceptee' ELSE 'refusee' END;
  v_cp jsonb;
  v_classe uuid;
  v_reponse jsonb;
BEGIN
  IF p_demande IS NULL OR p_accepte IS NULL OR p_cle IS NULL THEN
    RAISE EXCEPTION 'ContrePropositionParametresInvalides' USING ERRCODE = '22023';
  END IF;
  SELECT d.* INTO v_d FROM public.demandes_horaires_famille d WHERE d.id = p_demande;
  IF NOT FOUND
     OR NOT coalesce(public.app_account_valid() AND public.app_role() IN ('guardian', 'student'), false)
     OR NOT coalesce(public.peut_decrire_apprenant(v_d.eleve_id), false) THEN
    RAISE EXCEPTION 'ContrePropositionNonAutorisee' USING ERRCODE = '42501';
  END IF;

  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('ge:cle:' || v_acteur::text || ':' || p_cle::text, 0));
  v_emp := pg_catalog.md5(pg_catalog.jsonb_build_object('d', p_demande, 'a', p_accepte)::text);
  SELECT i.* INTO v_i FROM private.ge_idempotence i WHERE i.acteur_id = v_acteur AND i.cle = p_cle;
  IF FOUND THEN
    IF v_i.geste = 'repondre_contre_proposition' AND v_i.empreinte = v_emp THEN
      RETURN v_i.reponse || pg_catalog.jsonb_build_object('rejoue', true);
    END IF;
    RETURN private.ge_reponse(false, 'cle_deja_utilisee', '{}'::jsonb, '{}'::jsonb);
  END IF;

  v_foyer := private.ge_foyer_de(v_d.eleve_id);
  PERFORM private.ge_verrouiller('foyer', coalesce(v_foyer, v_d.eleve_id));
  PERFORM private.ge_verrouiller('eleve', v_d.eleve_id);
  SELECT d.* INTO v_d FROM public.demandes_horaires_famille d WHERE d.id = p_demande FOR UPDATE;

  IF v_d.etat <> 'envoyee' THEN
    RETURN private.ge_reponse(false, 'demande_deja_traitee', pg_catalog.jsonb_build_object('etat', v_d.etat), '{}'::jsonb);
  ELSIF v_d.contre_proposition IS NULL THEN
    RETURN private.ge_reponse(false, 'aucune_contre_proposition', '{}'::jsonb, '{}'::jsonb);
  ELSIF v_d.contre_proposition_reponse IS NOT NULL THEN
    RETURN private.ge_reponse(v_d.contre_proposition_reponse = v_rep,
             CASE WHEN v_d.contre_proposition_reponse = v_rep THEN 'deja_fait' ELSE 'deja_repondu' END,
             pg_catalog.jsonb_build_object('reponse', v_d.contre_proposition_reponse), '{}'::jsonb);
  ELSIF v_d.contre_proposition_echeance < pg_catalog.now() THEN
    RETURN private.ge_reponse(false, 'echeance_depassee', '{}'::jsonb, '{}'::jsonb);
  END IF;

  v_cp := v_d.contre_proposition;
  IF p_accepte THEN
    IF v_cp ->> 'sorte' = 'classe' THEN
      v_classe := (v_cp ->> 'classe')::uuid;
      IF NOT EXISTS (SELECT 1 FROM public.groupes g WHERE g.id = v_classe AND g.ended_at IS NULL
                        AND (SELECT pg_catalog.count(*) FROM public.groupe_membres m
                              WHERE m.groupe_id = g.id AND m.left_at IS NULL) < g.seuil_max) THEN
        RETURN private.ge_reponse(false, 'plus_de_place', '{}'::jsonb, '{}'::jsonb);
      END IF;
    END IF;
    UPDATE public.demandes_horaires_famille
       SET jours = ARRAY(SELECT x::smallint FROM pg_catalog.jsonb_array_elements_text(v_cp -> 'jours') x),
           heures_locales = ARRAY(SELECT x::smallint FROM pg_catalog.jsonb_array_elements_text(v_cp -> 'heures_locales') x),
           fuseau_iana = v_cp ->> 'fuseau',
           -- CY-S2 : la minute du creneau propose (NULL quand toutes valent 0).
           minutes_locales = CASE WHEN pg_catalog.jsonb_typeof(v_cp -> 'minutes_locales') = 'array'
                                       AND EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements_text(v_cp -> 'minutes_locales') z
                                                    WHERE z <> '0')
                                  THEN ARRAY(SELECT z.v::smallint
                                               FROM pg_catalog.jsonb_array_elements_text(v_cp -> 'minutes_locales')
                                                    WITH ORDINALITY z(v, o) ORDER BY z.o) END,
           source = CASE WHEN v_classe IS NOT NULL THEN 'classe' ELSE 'personnalisee' END,
           offre_id = NULL,
           -- La famille accepte une classe a la place du cours individuel : la demande devient une demande de classe.
           format = CASE WHEN v_classe IS NOT NULL THEN 'classe' ELSE format END,
           duree_minutes = CASE WHEN v_classe IS NULL THEN duree_minutes END,
           seances_semaine = CASE WHEN v_classe IS NULL THEN seances_semaine END,
           prix_mineur = CASE WHEN v_classe IS NULL THEN prix_mineur END,
           groupe_souhaite_id = v_classe,
           contre_proposition_reponse = 'acceptee',
           contre_proposition_repondue_le = pg_catalog.now(),
           updated_at = pg_catalog.now()
     WHERE id = p_demande;
    -- La famille a pris une classe : le choix retenu pour l'eleve le dit aussi.
    IF v_classe IS NOT NULL THEN
      UPDATE public.student_profiles SET format_souhaite = 'classe'
       WHERE profile_id = v_d.eleve_id AND format_souhaite = 'individuel';
    END IF;
  ELSE
    UPDATE public.demandes_horaires_famille
       SET contre_proposition_reponse = 'refusee', contre_proposition_repondue_le = pg_catalog.now(),
           updated_at = pg_catalog.now()
     WHERE id = p_demande;
  END IF;

  INSERT INTO private.ge_journal (geste, acteur_id, cible_type, cible_id, foyer_id, issue, code, details)
  VALUES ('repondre_contre_proposition', v_acteur, 'demande', p_demande, v_foyer, 'fait', 'fait',
          pg_catalog.jsonb_build_object('reponse', v_rep, 'contre_proposition', v_cp));
  -- CY-S2 : une notification regroupee par membre de la direction (acceptees, refusees), plus une par reponse.
  PERFORM private.cy_notifier_groupe('creneaux_reponse_famille', p_demande,
    pg_catalog.jsonb_build_object(CASE WHEN p_accepte THEN 'acceptees' ELSE 'refusees' END, 1),
    pg_catalog.jsonb_build_object('reponse', v_rep));
  IF p_accepte THEN
    PERFORM private.cy_verifier_seuil(p_demande);
  END IF;

  v_reponse := private.ge_reponse(true, 'fait', '{}'::jsonb,
                 pg_catalog.jsonb_build_object('demande', p_demande, 'reponse', v_rep));
  INSERT INTO private.ge_idempotence (acteur_id, cle, geste, empreinte, reponse)
  VALUES (v_acteur, p_cle, 'repondre_contre_proposition', v_emp, v_reponse);
  RETURN v_reponse;
END;
$function$;

-- Choisir une place de classe apres une demande individuelle la remplace, meme aux memes heures.
CREATE OR REPLACE FUNCTION public.choisir_carte_vitrine(p_eleve_id uuid, p_carte text, p_fuseau text, p_cle uuid, p_voeu jsonb DEFAULT NULL::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
 SET jit TO 'off'
 SET work_mem TO '32MB'
AS $function$
DECLARE
  v_acteur uuid := auth.uid();
  v_emp text;
  v_i private.ge_idempotence;
  v_foyer uuid;
  v_int jsonb;
  v_sujet jsonb;
  v_carte jsonb;
  v_voeu jsonb;
  v_fz text;
  v_codes text[];
  v_refus text[];
  v_code text;
  v_perso boolean := (p_carte = 'personnalise');
  v_d public.demandes_horaires_famille%ROWTYPE;
  v_remplace uuid;
  v_nouveau uuid;
  v_type text; v_langue text;
  v_jours smallint[]; v_heures smallint[]; v_minutes smallint[];
  v_source text; v_offre uuid; v_groupe uuid;
  v_rep jsonb;
  v_nconseillees integer;
  v_reponse jsonb;
  v_donnees jsonb;
BEGIN
  IF NOT coalesce(public.app_account_valid() AND public.app_role() IN ('guardian', 'student'), false)
     OR p_eleve_id IS NULL
     OR NOT coalesce(public.peut_decrire_apprenant(p_eleve_id), false) THEN
    RAISE EXCEPTION 'VitrineNonAutorisee' USING ERRCODE = '42501';
  END IF;
  IF p_cle IS NULL OR p_carte IS NULL OR pg_catalog.btrim(p_carte) = '' OR pg_catalog.length(p_carte) > 64
     OR (p_fuseau IS NOT NULL AND private.moteur_fuseau_valide(p_fuseau) IS NULL) THEN
    RAISE EXCEPTION 'VitrineParametresInvalides' USING ERRCODE = '22023';
  END IF;
  v_voeu := private.vitrine_voeu_valide(p_voeu);

  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('ge:cle:' || v_acteur::text || ':' || p_cle::text, 0));
  v_emp := pg_catalog.md5(pg_catalog.jsonb_build_object('e', p_eleve_id, 'c', p_carte, 'f', p_fuseau, 'v', v_voeu)::text);
  SELECT i.* INTO v_i FROM private.ge_idempotence i WHERE i.acteur_id = v_acteur AND i.cle = p_cle;
  IF FOUND THEN
    IF v_i.geste = 'choisir_carte_vitrine' AND v_i.empreinte = v_emp THEN
      RETURN v_i.reponse || pg_catalog.jsonb_build_object('rejoue', true);
    END IF;
    RETURN private.ge_reponse(false, 'cle_deja_utilisee', '{}'::jsonb, '{}'::jsonb);
  END IF;

  -- Verrous : foyer, eleve (puis cle de regroupement, puis classe, plus bas).
  v_foyer := private.ge_foyer_de(p_eleve_id);
  PERFORM private.ge_verrouiller('foyer', coalesce(v_foyer, p_eleve_id));
  PERFORM private.ge_verrouiller('eleve', p_eleve_id);
  -- CY-S1 (01/12/2026) : un verrou par carte (jeton = type | langue | horaire) avant de recalculer les places : deux
  -- familles a la meme seconde passent l'une apres l'autre, la seconde voit la demande de la premiere.
  IF NOT v_perso THEN
    PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('vitrine:carte:' || p_carte, 0));
  END IF;

  -- Le recalcul : les cartes d'aujourd'hui pour cet eleve (le voeu simule ne sert qu'a ranger, pas au jeton).
  v_int := private.vitrine_cartes(p_eleve_id, p_fuseau, CASE WHEN v_perso THEN NULL ELSE v_voeu END);
  -- VT-STOCK (01/12/2026) : les cellules sont recalculees au clic comme les autres cartes (reglage eteint : rien ne change).
  IF NOT v_perso THEN
    v_int := private.vitrine_completer(v_int, p_eleve_id, p_fuseau, v_voeu);
  END IF;
  v_sujet := v_int -> 'sujet';
  v_fz := v_sujet ->> 'fuseau';
  SELECT coalesce(pg_catalog.array_agg(e.x ->> 'code'), '{}'::text[]) INTO v_codes
    FROM pg_catalog.jsonb_array_elements(v_int -> 'prerequis') e(x);

  -- Ce que la famille doit regler d'abord, dans l'ordre (VITRINE §2.4).
  v_code := CASE
    WHEN 'ELEVE_NON_OFFICIEL' = ANY (v_codes) THEN 'eleve_non_officiel'
    WHEN 'DEJA_EN_CLASSE' = ANY (v_codes) THEN 'deja_en_classe'
    WHEN 'COMPTE_NON_VALIDE' = ANY (v_codes) THEN 'compte_non_valide'
    WHEN coalesce(private.dette_famille_ouverte(v_foyer), 0) > 0 THEN 'famille_en_dette'
    WHEN 'PHOTO_ENFANT_MANQUANTE' = ANY (v_codes) THEN 'photo_manquante'
    WHEN v_fz IS NULL THEN 'fuseau_inconnu'
    WHEN v_sujet ->> 'langue' IS NULL THEN 'langue_inconnue'
    END;
  IF v_code IS NOT NULL THEN
    RETURN private.vitrine_refuser(v_acteur, p_eleve_id, v_foyer, v_code, p_carte);
  END IF;

  v_type := v_sujet ->> 'type_public';
  v_langue := v_sujet ->> 'langue';

  IF v_perso THEN
    -- Creneau personnalise : jour ET heure obligatoires.
    IF v_voeu IS NULL OR pg_catalog.jsonb_array_length(v_voeu -> 'creneaux') = 0 THEN
      RETURN private.vitrine_refuser(v_acteur, p_eleve_id, v_foyer, 'creneau_manquant', p_carte);
    END IF;
    -- HORAIRES-MINUTES (03/12/2026) : une demande ne porte que des heures ; un voeu a la minute n'est jamais ramene a
    -- l'heure entiere en silence.
    IF EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(v_voeu -> 'creneaux') x
                WHERE coalesce((x ->> 'minute')::integer, 0) <> 0) THEN
      RETURN private.vitrine_refuser(v_acteur, p_eleve_id, v_foyer, 'minute_non_prise', p_carte);
    END IF;
    SELECT pg_catalog.array_agg(q.jour::smallint ORDER BY q.jour), pg_catalog.array_agg(q.heure::smallint ORDER BY q.jour)
      INTO v_jours, v_heures
      FROM (SELECT DISTINCT ON ((x ->> 'jour')::integer) (x ->> 'jour')::integer AS jour, (x ->> 'heure')::integer AS heure
              FROM pg_catalog.jsonb_array_elements(v_voeu -> 'creneaux') x
             ORDER BY (x ->> 'jour')::integer, (x ->> 'heure')::integer) q;
    v_source := 'personnalisee';
    v_fz := coalesce(private.moteur_fuseau_valide(v_voeu ->> 'fuseau'), v_fz);
  ELSE
    SELECT e.x INTO v_carte FROM pg_catalog.jsonb_array_elements(v_int -> 'cartes') e(x) WHERE e.x ->> 'jeton' = p_carte;
    IF v_carte IS NULL THEN
      RETURN private.vitrine_refuser(v_acteur, p_eleve_id, v_foyer, 'carte_perimee', p_carte);
    END IF;
    PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('ge:regroupement:' || p_carte, 0));
    IF v_carte ->> 'sorte' = 'classe' THEN
      v_groupe := (v_carte ->> 'groupe')::uuid;
      PERFORM private.ge_verrouiller('classe', v_groupe);
      v_refus := private.ge_placement_refus(p_eleve_id, v_groupe);
      IF pg_catalog.cardinality(v_refus) > 0 THEN
        RETURN private.vitrine_refuser(v_acteur, p_eleve_id, v_foyer,
                 CASE WHEN 'classe_pleine' = ANY (v_refus) THEN 'place_prise' ELSE v_refus[1] END, p_carte);
      END IF;
      v_source := 'classe';
    ELSIF v_carte ->> 'sorte' = 'cellule' THEN
      -- VT-STOCK : une cellule (au moins vitrine.cellules_min_enseignants enseignants a cet instant) devient une demande
      -- personnalisee, jours et heures de la cellule chez la famille ; la direction place (placement direct eteint).
      v_source := 'personnalisee';
    ELSE
      v_offre := (v_carte ->> 'offre')::uuid;
      v_source := 'offre';
    END IF;
    -- Les jours et heures de la carte, chez la famille (meme calcul que offres_compatibles : instant_creneau).
    SELECT pg_catalog.array_agg(q.jour::smallint ORDER BY q.jour), pg_catalog.array_agg(q.heure::smallint ORDER BY q.jour),
           pg_catalog.array_agg(q.minute::smallint ORDER BY q.jour)
      INTO v_jours, v_heures, v_minutes
      FROM (SELECT DISTINCT ON (z.jour) z.jour, z.heure, z.minute FROM (
              SELECT extract(isodow FROM z0.l)::integer AS jour, extract(hour FROM z0.l)::integer AS heure,
                     extract(minute FROM z0.l)::integer AS minute
                FROM (SELECT (public.instant_creneau((c ->> 'jour')::integer, (c ->> 'heure')::integer, c ->> 'fuseau')
                              + pg_catalog.make_interval(mins => CASE WHEN (c ->> 'minute') ~ '^[0-5]?[0-9]$'
                                                                      THEN (c ->> 'minute')::integer ELSE 0 END))
                             AT TIME ZONE v_fz AS l
                        FROM pg_catalog.jsonb_array_elements(v_carte -> 'source_creneaux') c) z0) z
             ORDER BY z.jour, z.heure, z.minute) q;
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.unnest(v_minutes) x WHERE x <> 0) THEN
      v_minutes := NULL;
    END IF;
    IF v_carte ->> 'langue' IS NOT NULL THEN
      v_langue := v_carte ->> 'langue';
    END IF;
  END IF;

  -- Une seule demande vivante par eleve : la meme carte ne change rien ; une demande en attente est remplacee ; une demande
  -- deja validee par la direction ne se remplace pas ici.
  SELECT d.* INTO v_d FROM public.demandes_horaires_famille d
   WHERE d.eleve_id = p_eleve_id AND d.etat IN ('envoyee', 'classe_validee', 'enseignant_affecte') FOR UPDATE;
  IF FOUND THEN
    IF v_d.etat <> 'envoyee' THEN
      RETURN private.vitrine_refuser(v_acteur, p_eleve_id, v_foyer, 'demande_en_cours', p_carte);
    END IF;
    IF v_d.format = 'classe' AND ((v_source = 'classe' AND v_d.source = 'classe' AND v_d.groupe_souhaite_id = v_groupe)
       OR (v_source = 'offre' AND v_d.source = 'offre' AND v_d.offre_id = v_offre)
       OR (v_source = 'personnalisee' AND v_d.source = 'personnalisee' AND v_d.jours = v_jours AND v_d.heures_locales = v_heures
           AND v_d.minutes_locales IS NOT DISTINCT FROM v_minutes
           AND v_d.fuseau_iana = v_fz)) THEN
      v_reponse := private.ge_reponse(true, 'deja_fait', '{}'::jsonb,
                     pg_catalog.jsonb_build_object('demande', v_d.id, 'etat', v_carte ->> 'etat'));
      INSERT INTO private.ge_idempotence (acteur_id, cle, geste, empreinte, reponse)
      VALUES (v_acteur, p_cle, 'choisir_carte_vitrine', v_emp, v_reponse);
      RETURN v_reponse;
    END IF;
    PERFORM public.retirer_demande_horaire(p_eleve_id, 'remplacee_par_un_nouveau_choix');
    v_remplace := v_d.id;
  END IF;

  INSERT INTO public.demandes_horaires_famille
    (eleve_id, type_public, langue_code, fuseau_iana, jours, heures_locales, minutes_locales, source, offre_id,
     groupe_souhaite_id)
  VALUES
    (p_eleve_id, v_type, v_langue, v_fz, v_jours, v_heures, v_minutes, v_source, v_offre, v_groupe)
  RETURNING id INTO v_nouveau;

  IF v_source = 'offre' THEN
    INSERT INTO public.intentions_horaire (eleve_id, offre_id, fuseau_affiche, heure_affichee, jours_affiches, created_by)
    VALUES (p_eleve_id, v_offre, v_fz, v_heures[1], v_jours, v_acteur);
  END IF;
  UPDATE public.student_profiles SET format_souhaite = 'classe'
   WHERE profile_id = p_eleve_id AND format_souhaite IS DISTINCT FROM 'classe';
  UPDATE public.student_profiles SET diagnostic_statut = 'a_planifier'
   WHERE profile_id = p_eleve_id AND diagnostic_statut = 'non_requis';

  -- VT-12 : de quoi mesurer « tres pertinent » (rang et bande de la carte choisie, nombre de cartes conseillees, version, reglages).
  SELECT pg_catalog.count(*)::integer INTO v_nconseillees
    FROM pg_catalog.jsonb_array_elements(v_int -> 'cartes') e(x) WHERE e.x ->> 'bande' = 'conseille';
  INSERT INTO private.ge_journal (geste, acteur_id, cible_type, cible_id, foyer_id, issue, code, details)
  VALUES ('choisir_carte_vitrine', v_acteur, 'eleve', p_eleve_id, v_foyer, 'fait', 'demande_envoyee',
          pg_catalog.jsonb_build_object(
            'source', v_source, 'demande', v_nouveau, 'remplace', v_remplace,
            'carte', CASE WHEN v_perso THEN NULL ELSE p_carte END,
            'rang_carte', (v_carte ->> 'rang')::integer, 'bande_carte', v_carte ->> 'bande',
            'etat_carte', v_carte ->> 'etat', 'sorte_carte', v_carte ->> 'sorte', 'cartes_conseillees', v_nconseillees,
            'cartes_total', pg_catalog.jsonb_array_length(v_int -> 'cartes'),
            'moteur_version', v_int -> 'moteur' ->> 'version', 'reglages', v_int -> 'moteur' ->> 'reglages',
            'placement_direct_demande', coalesce((SELECT (c.value #>> '{}')::boolean FROM public.app_config c
                                                   WHERE c.key = 'vitrine.placement_direct_famille'), false)));
  PERFORM public.log_sensitive_access('choix_carte_vitrine', 'demandes_horaires_famille', v_nouveau::text,
            pg_catalog.jsonb_build_object('eleve_id', p_eleve_id, 'source', v_source));

  v_donnees := pg_catalog.jsonb_build_object('demande', v_nouveau, 'etat', v_carte ->> 'etat');
  v_reponse := private.ge_reponse(true, 'demande_envoyee', '{}'::jsonb, v_donnees);
  INSERT INTO private.ge_idempotence (acteur_id, cle, geste, empreinte, reponse)
  VALUES (v_acteur, p_cle, 'choisir_carte_vitrine', v_emp, v_reponse);
  RETURN v_reponse;
END;
$function$;

-- Rien a payer tant qu'aucun enseignant n'est trouve.
CREATE OR REPLACE FUNCTION private.rch_options(p_profil uuid)
 RETURNS TABLE(nb_mois integer, formule text, montant bigint, dette bigint, avance bigint, mois_debut date, avance_detail jsonb)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_m0 date := private.fac_mois_courant();
  v_etat text := private.rch_etat(p_profil);
  v_dette jsonb := private.rch_dette(p_profil);
  v_d bigint := (v_dette ->> 'totalMineur')::bigint;
  -- H22 (directeur, 18/12/2026) : un profil paie au plus N mois en une fois (reglage paiement.mois_max, 1 par
  -- defaut), ce qui est du compris. Ce qui est du se paie toujours en entier : chaque mois du (un mois au prorata
  -- compris) compte pour un ; les mois d'avance remplissent ce qui reste.
  v_mois_max integer := private.rch_mois_max();
  v_avance_max integer;
  v_debut date;
  v_fin_eng date;
  v_fin_fac date;
  v_a jsonb;
  n integer;
BEGIN
  v_avance_max := greatest(v_mois_max - CASE WHEN v_d > 0
                                             THEN pg_catalog.jsonb_array_length(v_dette -> 'mois') ELSE 0 END, 0);
  -- Ce qui est du seul : toujours propose (H22 : meme au-dela de N mois, la dette se paie en entier).
  IF v_d > 0 THEN
    RETURN QUERY SELECT 0, 'libre'::text, v_d, v_d, 0::bigint, NULL::date, NULL::jsonb;
  END IF;
  IF v_avance_max = 0 THEN
    RETURN;
  END IF;
  IF v_etat = 'en_classe' THEN
    -- Le premier mois d'avance : apres le mois courant, apres le dernier mois deja prepaye, et apres le dernier mois
    -- deja facture (PAIEMENT-AVANCE-APRES-FACTURES : un mois deja facture n'est jamais paye une seconde fois).
    SELECT max((e.mois_debut + pg_catalog.make_interval(months => e.nb_mois))::date) INTO v_fin_eng
      FROM public.engagements_prepaiement e WHERE e.profile_id = p_profil;
    SELECT max((x.mois + interval '1 month')::date) INTO v_fin_fac
      FROM public.factures_mensuelles x WHERE x.profile_id = p_profil AND x.statut <> 'annulee';
    v_debut := greatest((v_m0 + interval '1 month')::date, coalesce(v_fin_eng, v_m0), coalesce(v_fin_fac, v_m0));
    FOR n IN 1..v_avance_max LOOP  -- H22 : au plus N mois, ce qui est du compris
      v_a := private.rch_prix_avance(p_profil, v_debut, n);
      EXIT WHEN v_a IS NULL;
      RETURN QUERY SELECT n, v_a ->> 'formule', v_d + (v_a ->> 'totalMineur')::bigint, v_d,
                          (v_a ->> 'totalMineur')::bigint, v_debut, private.rch_sans_remise_avance(v_a, v_mois_max);
    END LOOP;
  ELSIF v_etat = 'avant_premier_mois' THEN
    -- VT-PAIEMENT (11/12/2026) : une demande vivante qui a deja sa garantie (en reserve, ou affectee a une classe pas
    -- encore commencee) a deja paye son premier mois : aucun second mois n'est propose.
    IF EXISTS (SELECT 1 FROM public.garanties_demande g
                 JOIN public.demandes_horaires_famille d ON d.id = g.demande_id
                WHERE g.profile_id = p_profil AND g.etat IN ('en_reserve', 'affectee')
                  AND d.etat IN ('envoyee', 'classe_validee', 'enseignant_affecte')) THEN
      RETURN;
    END IF;
    -- Un cours individuel se paie quand l'enseignant est trouve, jamais avec la demande.
    IF EXISTS (SELECT 1 FROM public.demandes_horaires_famille d
                WHERE d.eleve_id = p_profil AND d.etat = 'envoyee' AND d.format = 'individuel') THEN
      RETURN;
    END IF;
    -- Avant le premier mois reel : un seul mois, le mois courant, au prix qu'aura sa facture.
    v_a := private.rch_prix_avance(p_profil, v_m0, 1);
    IF v_a IS NOT NULL THEN
      RETURN QUERY SELECT 1, 'mois'::text, v_d + (v_a ->> 'totalMineur')::bigint, v_d, (v_a ->> 'totalMineur')::bigint,
                          NULL::date, private.rch_sans_remise_avance(v_a - 'debut' - 'fin', v_mois_max);
    END IF;
  END IF;
END;
$function$;

-- Un cours individuel ne compte pas comme une classe : ses heures comptent deja dans les heures de la semaine.
CREATE OR REPLACE FUNCTION app_private.classes_actives_enseignant(p_teacher_id uuid, p_sauf_groupe_id uuid DEFAULT NULL::uuid)
 RETURNS integer
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  SELECT pg_catalog.count(*)::integer
    FROM public.groupes g
   WHERE g.teacher_id = p_teacher_id
     AND g.ended_at IS NULL
     AND g.etat = 'active'
     AND g.format IS DISTINCT FROM 'individuel'
     AND g.id IS DISTINCT FROM p_sauf_groupe_id;
$function$;

-- Le maximum de classes ne s'applique pas a un cours individuel.
CREATE OR REPLACE FUNCTION app_private.verifier_plafond_classes_enseignant(p_teacher_id uuid, p_sauf_groupe_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
DECLARE
  v_max integer := app_private.classes_max_par_enseignant();
  v_actives integer := app_private.classes_actives_enseignant(p_teacher_id, p_sauf_groupe_id);
BEGIN
  -- Un cours individuel n'est pas une classe de plus : seules ses heures comptent (verifier_affectation_enseignant_base).
  IF EXISTS (SELECT 1 FROM public.groupes g WHERE g.id = p_sauf_groupe_id AND g.format = 'individuel') THEN
    RETURN;
  END IF;
  IF NOT coalesce(p_teacher_id IS NOT NULL AND v_actives < v_max, false) THEN
    RAISE EXCEPTION 'plafond_classes_atteint'
      USING DETAIL = pg_catalog.format('classes actives : %s ; maximum : %s', v_actives, v_max);
  END IF;
END;
$function$;

-- Un cours individuel n'est jamais "sous le minimum d'eleves".
CREATE OR REPLACE FUNCTION private.cl_etat(p_jour date, p_classes uuid[] DEFAULT NULL::uuid[])
 RETURNS TABLE(id uuid, libelle text, numero integer, type_public text, genre_public text, mixte boolean, langue_code text, niveau text, programme_niveau_id uuid, etat text, teacher_id uuid, capacite integer, effectif integer, created_at timestamp with time zone, ended_at timestamp with time zone, end_reason text, timezone_iana text, phase text, signaux text[], a_surveiller boolean, n_reprogrammer integer, n_choix integer, n_horaire integer, n_sans_etape integer, jours_sans_enseignant integer)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  WITH cfg AS (
    SELECT public.app_config_int('groupe.minimum_lancement', 4) AS minimum,
           coalesce((private.moteur_reglage('classes.mixite_enfants', 'false'::jsonb) #>> '{}')::boolean, false) AS mixite
  ), g AS (
    SELECT x.id, x.libelle, cn.numero, x.type_public, x.genre_public, x.mixte, x.langue_code, x.niveau,
           x.programme_niveau_id, x.etat, x.teacher_id, x.seuil_max::integer AS capacite, x.created_at, x.ended_at,
           x.end_reason, x.timezone_iana, x.format
      FROM public.groupes x
      LEFT JOIN app_private.classes_numerotees() cn ON cn.groupe_id = x.id
     WHERE p_classes IS NULL OR x.id = ANY (p_classes)
  ), m AS (
    SELECT gm.groupe_id, pg_catalog.count(*)::integer AS eff,
           (pg_catalog.count(*) FILTER (WHERE NOT EXISTS (SELECT 1 FROM public.eleve_etape_en_cours ee
                                                           WHERE ee.student_id = gm.student_id)))::integer AS sans_etape
      FROM public.groupe_membres gm
     WHERE gm.left_at IS NULL AND gm.groupe_id IN (SELECT g0.id FROM g g0)
     GROUP BY gm.groupe_id
  ), s AS (
    SELECT se.groupe_id,
           pg_catalog.bool_or(se.status = 'ended') AS tenue,
           pg_catalog.bool_or(se.status = 'teacher_absent'
                              AND (se.started_at AT TIME ZONE g1.timezone_iana)::date = p_jour
                              AND NOT EXISTS (SELECT 1 FROM public.remplacements_seance r
                                               WHERE r.session_id = se.id AND r.evenement = 'remplacement_pris')) AS absent_auj
      FROM public.sessions se
      JOIN g g1 ON g1.id = se.groupe_id
     WHERE se.deleted_at IS NULL
     GROUP BY se.groupe_id
  ), r AS (
    SELECT sr.groupe_id, pg_catalog.count(*)::integer AS n
      FROM public.seances_reportees sr
     WHERE sr.seance_nouvelle_id IS NULL AND sr.groupe_id IN (SELECT g0.id FROM g g0)
     GROUP BY sr.groupe_id
  ), d AS (
    SELECT dh.groupe_souhaite_id AS groupe_id, pg_catalog.count(DISTINCT dh.eleve_id)::integer AS n
      FROM public.demandes_horaires_famille dh
     WHERE dh.etat = 'envoyee' AND dh.groupe_souhaite_id IN (SELECT g0.id FROM g g0)
     GROUP BY dh.groupe_souhaite_id
  ), h AS (
    SELECT gm.groupe_id, pg_catalog.count(DISTINCT mr.id)::integer AS n
      FROM public.matching_requests mr
      JOIN public.groupe_membres gm ON gm.student_id = mr.subject_profile_id AND gm.left_at IS NULL
     WHERE mr.kind = 'horaire_insatisfait' AND mr.status = 'pending' AND gm.groupe_id IN (SELECT g0.id FROM g g0)
     GROUP BY gm.groupe_id
  ), b AS (
    SELECT g.*, coalesce(m.eff, 0) AS eff, coalesce(m.sans_etape, 0) AS sans_etape,
           coalesce(s.tenue, false) AS tenue, coalesce(s.absent_auj, false) AS absent_auj,
           coalesce(r.n, 0) AS n_rep, coalesce(d.n, 0) AS n_cho, coalesce(h.n, 0) AS n_hor,
           CASE WHEN g.ended_at IS NOT NULL THEN 'fermee'
                WHEN private.jour_ferme_pour_classe(p_jour, g.id) THEN 'en_pause'
                WHEN g.etat = 'en_attente_enseignant' OR g.teacher_id IS NULL THEN 'sans_enseignant'
                WHEN NOT coalesce(s.tenue, false) THEN 'pas_encore_commencee'
                ELSE 'active' END AS ph,
           (g.genre_public IS NULL OR (g.genre_public = 'indetermine' AND NOT g.mixte)) AS genre_non_regle
      FROM g
      LEFT JOIN m ON m.groupe_id = g.id
      LEFT JOIN s ON s.groupe_id = g.id
      LEFT JOIN r ON r.groupe_id = g.id
      LEFT JOIN d ON d.groupe_id = g.id
      LEFT JOIN h ON h.groupe_id = g.id
  ), c AS (
    SELECT b.*,
           CASE WHEN b.ph = 'fermee' THEN '{}'::text[]
                ELSE (SELECT coalesce(pg_catalog.array_agg(v.code ORDER BY v.o), '{}'::text[])
                        FROM (VALUES
                          (1,  'pleine',                   b.capacite > 0 AND b.eff >= b.capacite),
                          (2,  'places_libres',            b.eff < b.capacite),
                          (3,  'vide',                     b.eff = 0),
                          (4,  'sous_minimum',             b.format IS DISTINCT FROM 'individuel'
                                                           AND b.eff < (SELECT cfg.minimum FROM cfg)),
                          (5,  'sans_enseignant',          b.ph = 'sans_enseignant'),
                          (6,  'enseignant_absent_aujourdhui', b.absent_auj),
                          (7,  'seances_a_reprogrammer',   b.n_rep > 0),
                          (8,  'genre_a_regler',           b.eff > 0 AND b.genre_non_regle),
                          (9,  'premier_eleve_fixera_genre', b.eff = 0 AND b.genre_non_regle),
                          (10, 'mixte_enfants_ferme',      b.mixte AND b.type_public = 'enfant'
                                                           AND NOT (SELECT cfg.mixite FROM cfg)),
                          (11, 'langue_a_poser',           b.langue_code IS NULL),
                          (12, 'etape_a_poser',            b.programme_niveau_id IS NULL),
                          (13, 'eleves_sans_etape',        b.sans_etape > 0),
                          (14, 'choix_familles_attente',   b.n_cho > 0),
                          (15, 'horaire_ne_convient_pas',  b.n_hor > 0),
                          (16, 'enseignant_non_recrute',   b.teacher_id IS NOT NULL
                                                           AND NOT private.enseignant_recrute(b.teacher_id))
                        ,
                          (17, 'mixte_enfants_tranche', b.mixte AND b.type_public = 'enfant'
                                                           AND EXISTS (SELECT 1 FROM public.groupe_membres gm2
                                                                         JOIN public.student_profiles sp2 ON sp2.profile_id = gm2.student_id AND sp2.deleted_at IS NULL
                                                                        WHERE gm2.groupe_id = b.id AND gm2.left_at IS NULL
                                                                          AND private.mix_tranche_hors_limite(sp2.cohorte)))
                        ) v(o, code, actif)
                       WHERE v.actif) END AS sg
      FROM b
  )
  SELECT c.id, c.libelle, c.numero, c.type_public, c.genre_public, c.mixte, c.langue_code, c.niveau,
         c.programme_niveau_id, c.etat, c.teacher_id, c.capacite, c.eff, c.created_at, c.ended_at, c.end_reason,
         c.timezone_iana, c.ph, c.sg,
         coalesce((SELECT pg_catalog.bool_or(x NOT IN ('pleine', 'places_libres', 'premier_eleve_fixera_genre'))
                     FROM pg_catalog.unnest(c.sg) x), false),
         c.n_rep, c.n_cho, c.n_hor, c.sans_etape,
         CASE WHEN c.ph = 'sans_enseignant'
              THEN greatest(0, p_jour - (c.created_at AT TIME ZONE 'UTC')::date) END
    FROM c;
$function$;

-- L'avis dit "cours individuel" quand c'en est un.
CREATE OR REPLACE FUNCTION public.tc_notification_demande_horaire_famille()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
DECLARE
  v_evenement text;
  v_foyer_id uuid;
  v_destinataire uuid;
BEGIN
  IF TG_OP = 'INSERT' THEN
    v_evenement := 'demande_recue';
  ELSIF OLD.etat IS DISTINCT FROM NEW.etat
        AND NEW.etat IN ('refusee', 'retiree') THEN
    v_evenement := 'demande_close';
  ELSE
    RETURN NEW;
  END IF;

  SELECT h.id, guardian.id
    INTO v_foyer_id, v_destinataire
    FROM public.profiles student
    JOIN public.households h ON h.id = student.household_id
    JOIN public.profiles guardian ON guardian.id = h.primary_guardian_id
   WHERE student.id = NEW.eleve_id
     AND student.role = 'student'
     AND student.deleted_at IS NULL
     AND guardian.role = 'guardian'
     AND guardian.account_status IN ('active', 'provisional_active')
     AND guardian.deleted_at IS NULL;

  INSERT INTO public.notifications
    (destinataire, foyer_id, evenement, params, destination)
  SELECT DISTINCT destinataire, v_foyer_id, v_evenement,
         jsonb_strip_nulls(jsonb_build_object(
           'demande_id', NEW.id,
           'format', CASE WHEN NEW.format = 'individuel' THEN NEW.format END,
           'etat', NEW.etat,
           'motif', CASE WHEN TG_OP = 'UPDATE' THEN NEW.motif END,
           'raison', CASE WHEN TG_OP = 'UPDATE' THEN NEW.fermeture_raison END
         )),
         '/tuteur/demandes'
    FROM unnest(ARRAY[
      v_destinataire,
      CASE WHEN NEW.type_public = 'adulte' THEN NEW.eleve_id END
    ]::uuid[]) AS destinataire
   WHERE destinataire IS NOT NULL;

  RETURN NEW;
END;
$function$;

-- Le meme mot dans l'avis de l'adulte.
CREATE OR REPLACE FUNCTION public.tc_notification_etape_adulte_autonome()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_foyer uuid;
  v_tuteur uuid;
  v_autonome boolean;
  v_evenement text;
  v_params jsonb;
BEGIN
  IF TG_OP <> 'UPDATE'
     OR OLD.etat IS NOT DISTINCT FROM NEW.etat
     OR NEW.etat NOT IN ('classe_validee', 'enseignant_affecte')
     OR NEW.type_public <> 'adulte' THEN
    RETURN NEW;
  END IF;

  SELECT p.household_id, h.primary_guardian_id,
         coalesce(sp.student_type = 'autonomous', false)
    INTO v_foyer, v_tuteur, v_autonome
  FROM public.profiles p
  JOIN public.households h ON h.id = p.household_id
  JOIN public.student_profiles sp ON sp.profile_id = p.id
  WHERE p.id = NEW.eleve_id
    AND p.role = 'student'
    AND p.deleted_at IS NULL
    AND p.account_status IN ('active', 'provisional_active')
    AND h.status = 'active'
    AND h.deleted_at IS NULL;

  IF NOT coalesce(v_autonome, false)
     OR v_foyer IS NULL
     OR v_tuteur = NEW.eleve_id THEN
    RETURN NEW;
  END IF;

  v_evenement := CASE NEW.etat
    WHEN 'classe_validee' THEN 'classe_validee'
    ELSE 'enseignant_affecte'
  END;
  v_params := jsonb_strip_nulls(jsonb_build_object('groupe_id', NEW.groupe_id,
    'format', CASE WHEN NEW.format = 'individuel' THEN NEW.format END));
  IF NEW.etat = 'enseignant_affecte' THEN
    v_params := v_params || jsonb_build_object(
      'debut_local',
      (
        SELECT pg_catalog.to_char(
          min(
            public.instant_creneau(
              gc.weekday, gc.hour_local, g.timezone_iana, 0
            ) AT TIME ZONE h.timezone
          ),
          'YYYY-MM-DD"T"HH24:MI:SS'
        )
        FROM public.groupes g
        JOIN public.groupe_creneaux gc ON gc.groupe_id = g.id
        JOIN public.households h ON h.id = v_foyer
        WHERE g.id = NEW.groupe_id
          AND g.teacher_id IS NOT NULL
          AND g.etat = 'active'
      )
    );
  END IF;

  INSERT INTO public.notifications
    (destinataire, foyer_id, evenement, params, destination)
  VALUES (
    NEW.eleve_id,
    v_foyer,
    v_evenement,
    v_params,
    '/tuteur/demandes'
  );
  RETURN NEW;
END;
$function$;

-- "Tout est pret" dit aussi que c'est un cours individuel.
CREATE OR REPLACE FUNCTION private.suivi_attente_notifier_pret(p_groupe uuid)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_g public.groupes%ROWTYPE;
  v_n integer := 0;
BEGIN
  IF p_groupe IS NULL THEN
    RETURN 0;
  END IF;
  SELECT * INTO v_g FROM public.groupes g WHERE g.id = p_groupe;
  IF NOT FOUND OR v_g.teacher_id IS NULL OR v_g.ended_at IS NOT NULL
     OR v_g.etat <> 'active' THEN
    RETURN 0;
  END IF;
  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('suivi_attente_pret:' || p_groupe::text, 0));
  BEGIN
    WITH eleves AS (
      SELECT d.eleve_id, d.type_public, p.household_id, p.first_name,
             h.timezone AS tz, h.primary_guardian_id,
             (SELECT min(s.started_at)
                FROM public.sessions s
               WHERE s.groupe_id = p_groupe
                 AND s.deleted_at IS NULL
                 AND s.status NOT IN ('canceled', 'canceled_late')
                 AND s.started_at > (SELECT min(gm.joined_at)
                                       FROM public.groupe_membres gm
                                      WHERE gm.groupe_id = p_groupe
                                        AND gm.student_id = d.eleve_id
                                        AND gm.left_at IS NULL)) AS premier
        FROM public.demandes_horaires_famille d
        JOIN public.profiles p ON p.id = d.eleve_id AND p.deleted_at IS NULL
        JOIN public.households h ON h.id = p.household_id
                                AND h.deleted_at IS NULL AND h.status = 'active'
       WHERE d.groupe_id = p_groupe
         AND d.etat NOT IN ('refusee', 'retiree')
         AND (d.etat = 'enseignant_affecte'
              OR EXISTS (SELECT 1 FROM public.demande_evenements e
                          WHERE e.demande_id = d.id AND e.type = 'enseignant_affecte'))
         AND EXISTS (SELECT 1 FROM public.groupe_membres gm
                      WHERE gm.groupe_id = p_groupe AND gm.student_id = d.eleve_id
                        AND gm.left_at IS NULL)
         AND NOT EXISTS (SELECT 1 FROM public.notifications n
                          WHERE n.evenement = 'tout_est_pret'
                            AND n.params ->> 'groupe_id' = p_groupe::text
                            AND n.params ->> 'eleve_id' = d.eleve_id::text)
    ), dest AS (
      -- L'eleve adulte, lui-meme.
      SELECT e.eleve_id AS destinataire, e.household_id AS foyer, 'soi'::text AS portee,
             e.tz, e.eleve_id, NULL::text AS prenom, e.premier
        FROM eleves e
       WHERE e.type_public = 'adulte' AND e.premier > pg_catalog.now()
      UNION ALL
      -- Les tuteurs du foyer d'un mineur : jamais l'enfant.
      SELECT t.id, e.household_id, 'foyer', e.tz, e.eleve_id, e.first_name, e.premier
        FROM eleves e
        JOIN public.profiles t ON t.deleted_at IS NULL
                              AND t.role = 'guardian'
                              AND (t.id = e.primary_guardian_id OR t.household_id = e.household_id)
       WHERE e.type_public <> 'adulte' AND e.premier > pg_catalog.now()
    )
    INSERT INTO public.notifications (destinataire, foyer_id, evenement, params, destination)
    SELECT x.destinataire, x.foyer, 'tout_est_pret',
           pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
             'groupe_id', p_groupe,
             'format', CASE WHEN v_g.format = 'individuel' THEN v_g.format END,
             'eleve_id', x.eleve_id,
             'portee', x.portee,
             'classe', nullif(pg_catalog.btrim(v_g.libelle), ''),
             'fuseau', x.tz,
             'prochaine_local', pg_catalog.to_char(x.premier AT TIME ZONE x.tz,
                                                   'YYYY-MM-DD"T"HH24:MI:SS'),
             'eleves', CASE WHEN x.prenom IS NULL THEN NULL
                            ELSE pg_catalog.jsonb_build_array(x.prenom) END,
             -- Le prenom de l'enfant, pour le tuteur seulement : un tuteur de deux
             -- enfants dans la meme classe recoit deux notifications, chacune
             -- nommant son enfant. Pas `prenom` : le courriel salue le
             -- destinataire par cette cle.
             'eleve_prenom', x.prenom)),
           CASE x.portee WHEN 'soi' THEN '/eleve' ELSE '/tuteur/demandes' END
      FROM dest x;
    GET DIAGNOSTICS v_n = ROW_COUNT;
  EXCEPTION WHEN OTHERS THEN
    -- Jamais d'echec ici : un fait de la classe ne depend pas d'un avis.
    RAISE WARNING 'tout_est_pret : notification non posee (%)', SQLERRM;
    v_n := 0;
  END;
  RETURN v_n;
END;
$function$;

-- L'inscription garde le choix fait pour chaque eleve.
CREATE OR REPLACE FUNCTION public.inscrire_titulaire(p_usage text, p_first_name text, p_last_name text, p_gender gender DEFAULT NULL::gender, p_timezone text DEFAULT 'Europe/Paris'::text, p_suit_des_cours boolean DEFAULT false, p_apprenants jsonb DEFAULT NULL::jsonb, p_source text DEFAULT NULL::text, p_langue text DEFAULT NULL::text, p_whatsapp text DEFAULT NULL::text)
 RETURNS profiles
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_profile public.profiles;
  v_numero text;
  v_candidature uuid;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'aucune session'; END IF;
  -- Refuse avant toute ecriture : un numero mal forme ne cree rien.
  v_numero := private.whatsapp_normaliser(p_whatsapp);
  v_profile := private.inscrire_titulaire_avant_whatsapp(
    p_usage, p_first_name, p_last_name, p_gender, p_timezone, p_suit_des_cours,
    p_apprenants, p_source, p_langue);
  -- V1-NOMS-DOUBLES : le nom et le lien de chaque enfant, tels que la famille les a donnes.
  PERFORM private.apprenants_nom_lien(v_profile.id, p_apprenants);
  -- Le choix "En classe" ou "Cours individuel", quand le questionnaire l'a demande.
  PERFORM private.apprenants_format(v_profile.id, p_apprenants);
  IF v_numero IS NOT NULL THEN
    SELECT c.id INTO v_candidature
      FROM public.candidatures c
     WHERE c.profile_id = v_profile.id AND c.type_code IN ('famille', 'eleve_adulte');
    IF v_candidature IS NOT NULL THEN
      INSERT INTO public.candidature_contacts (candidature_id, telephone)
      VALUES (v_candidature, v_numero)
      ON CONFLICT (candidature_id) DO UPDATE
        SET telephone = EXCLUDED.telephone, telephone_brut = NULL;
    END IF;
  END IF;
  RETURN v_profile;
END;
$function$;

-- Creer un cours individuel : le cours nait sans enseignant, devient individuel, puis recoit son enseignant. Ainsi le maximum
-- de classes d'un enseignant ne le refuse plus, et ses heures comptent.
CREATE FUNCTION private.ind_creer(p_enseignant uuid, p_type_public text, p_libelle text, p_fuseau text, p_creneaux jsonb,
  p_genre text, p_prix_mineur bigint, p_couleur smallint, p_langue text, p_niveau text)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_classe uuid;
BEGIN
  IF p_prix_mineur IS NULL OR p_prix_mineur NOT BETWEEN 1000 AND 100000 THEN
    RAISE EXCEPTION 'PrixInvalide' USING ERRCODE = '22023';
  END IF;
  v_classe := public.creer_classe_creneaux_admin(NULL, p_type_public, p_libelle, 1::smallint, p_fuseau, p_creneaux, p_genre,
                p_couleur);
  UPDATE public.groupes
     SET format = 'individuel', langue_code = coalesce(p_langue, langue_code), niveau = coalesce(p_niveau, niveau)
   WHERE id = v_classe;
  INSERT INTO private.prix_cours_individuel (groupe_id, effet_le, prix_mineur, pose_par)
  VALUES (v_classe, pg_catalog.date_trunc('month', pg_catalog.now())::date, p_prix_mineur, auth.uid());
  IF p_enseignant IS NOT NULL THEN
    PERFORM app_private.verifier_affectation_enseignant(v_classe, p_enseignant, false);
    BEGIN
      UPDATE public.groupes SET teacher_id = p_enseignant, etat = 'active' WHERE id = v_classe;
    EXCEPTION WHEN exclusion_violation THEN
      -- Comme creer_classe_creneaux_admin (C1) : le refus nomme le cours et l'heure du conflit.
      UPDATE public.groupes SET teacher_id = p_enseignant WHERE id = v_classe;
      PERFORM app_private.verifier_horaire_contre_seances_planifiees(v_classe);
      RAISE;
    END;
    PERFORM public.materialiser_seances_groupe(v_classe);
  END IF;
  PERFORM public.log_sensitive_access('cours_individuel_cree', 'groupes', v_classe::text,
    pg_catalog.jsonb_build_object('prix_mineur', p_prix_mineur));
  RETURN v_classe;
END;
$function$;
REVOKE ALL ON FUNCTION private.ind_creer(uuid, text, text, text, jsonb, text, bigint, smallint, text, text)
  FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.creer_cours_individuel(p_teacher_profile_id uuid, p_type_public text, p_libelle text,
  p_timezone_iana text, p_creneaux jsonb, p_genre text, p_prix_mineur bigint, p_couleur_jeton smallint DEFAULT NULL::smallint)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF NOT private.ind_direction() THEN
    RAISE EXCEPTION 'reserve a la direction' USING ERRCODE = '42501';
  END IF;
  RETURN private.ind_creer(p_teacher_profile_id, p_type_public, p_libelle, p_timezone_iana, p_creneaux, p_genre,
           p_prix_mineur, p_couleur_jeton, NULL, NULL);
END;
$function$;

-- Le choix fait a l'inscription, apprenant par apprenant (meme ordre que la liste envoyee). Une valeur inconnue est ignoree :
-- elle ne fait jamais echouer une inscription.
CREATE FUNCTION private.apprenants_format(p_profil uuid, p_apprenants jsonb)
RETURNS void
LANGUAGE sql
SECURITY DEFINER
SET search_path = ''
AS $function$
  UPDATE public.candidature_apprenants a
     SET format_souhaite = x.e ->> 'format'
    FROM pg_catalog.jsonb_array_elements(CASE WHEN pg_catalog.jsonb_typeof(p_apprenants) = 'array' THEN p_apprenants
                                              ELSE '[]'::jsonb END) WITH ORDINALITY x(e, rang),
         public.candidatures c
   WHERE c.profile_id = p_profil AND c.type_code IN ('famille', 'eleve_adulte')
     AND a.candidature_id = c.id AND a.rang = x.rang AND x.e ->> 'format' IN ('classe', 'individuel');
$function$;
REVOKE ALL ON FUNCTION private.apprenants_format(uuid, jsonb) FROM PUBLIC, anon, authenticated;

-- Changer ce choix ensuite. Il ne demande rien a la direction : il range l'ecran des creneaux.
CREATE FUNCTION public.choisir_format_cours(p_eleve_id uuid, p_format text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF NOT coalesce(public.app_account_valid() AND public.app_role() IN ('guardian', 'student'), false)
     OR p_eleve_id IS NULL OR NOT coalesce(public.peut_decrire_apprenant(p_eleve_id), false) THEN
    RAISE EXCEPTION 'FormatNonAutorise' USING ERRCODE = '42501';
  END IF;
  IF NOT coalesce(p_format IN ('classe', 'individuel'), false) THEN
    RAISE EXCEPTION 'FormatInvalide' USING ERRCODE = '22023';
  END IF;
  UPDATE public.student_profiles SET format_souhaite = p_format
   WHERE profile_id = p_eleve_id AND deleted_at IS NULL;
  IF NOT FOUND THEN
    RETURN private.ge_reponse(false, 'introuvable', '{}'::jsonb, '{}'::jsonb);
  END IF;
  RETURN private.ge_reponse(true, 'fait', '{}'::jsonb, pg_catalog.jsonb_build_object('format', p_format));
END;
$function$;
REVOKE ALL ON FUNCTION public.choisir_format_cours(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.choisir_format_cours(uuid, text) TO authenticated;

-- L'application ne propose le cours individuel que si le serveur sait le recevoir. Elle le demande ici, avant meme qu'un compte
-- existe : tant que cette migration n'est pas installee, la fonction manque et seule la classe se propose. Une fonction a part, et
-- non une cle de plus dans tarifs_publics() : le site public refuse une reponse dont les cles ne sont pas exactement les siennes.
CREATE FUNCTION public.cours_individuel_ouvert()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT private.offre_individuelle() IS NOT NULL;
$function$;
REVOKE ALL ON FUNCTION public.cours_individuel_ouvert() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.cours_individuel_ouvert() TO anon, authenticated;
COMMENT ON FUNCTION public.cours_individuel_ouvert() IS
  'CHOIX-DU-COURS (24/12/2026) : guard_type=PUBLIC_READ_WHITELIST ; owner=postgres ; search_path="" ; lecture publique voulue, un booleen sans donnee de personne.';

-- Demander un cours individuel : les jours et l'heure de la famille, la duree et le prix du reglage, ecrits sur la demande.
-- [p_lu] : ce que la famille avait sous les yeux (duree_minutes, seances_semaine, prix_mineur ; un prix null quand l'ecran n'en
-- montre aucun, la version des magasins). Si le reglage a change depuis, rien n'est ecrit : la famille relit, puis confirme.
CREATE FUNCTION public.demander_cours_individuel(p_eleve_id uuid, p_fuseau text, p_cle uuid, p_voeu jsonb, p_lu jsonb)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
SET jit = off
AS $function$
DECLARE
  v_acteur uuid := auth.uid();
  v_emp text;
  v_i private.ge_idempotence;
  v_foyer uuid;
  v_voeu jsonb;
  v_int jsonb;
  v_sujet jsonb;
  v_codes text[];
  v_code text;
  v_fz text;
  v_offre jsonb := private.offre_individuelle();
  v_seances integer := (v_offre ->> 'seancesParSemaine')::integer;
  v_duree integer := (v_offre ->> 'dureeMinutes')::integer;
  v_prix bigint;
  v_jours smallint[]; v_heures smallint[]; v_minutes smallint[];
  v_d public.demandes_horaires_famille%ROWTYPE;
  v_remplace uuid;
  v_nouveau uuid;
  v_reponse jsonb;
BEGIN
  IF NOT coalesce(public.app_account_valid() AND public.app_role() IN ('guardian', 'student'), false)
     OR p_eleve_id IS NULL OR NOT coalesce(public.peut_decrire_apprenant(p_eleve_id), false) THEN
    RAISE EXCEPTION 'VitrineNonAutorisee' USING ERRCODE = '42501';
  END IF;
  IF p_cle IS NULL OR (p_fuseau IS NOT NULL AND private.moteur_fuseau_valide(p_fuseau) IS NULL) THEN
    RAISE EXCEPTION 'VitrineParametresInvalides' USING ERRCODE = '22023';
  END IF;
  v_voeu := private.vitrine_voeu_valide(p_voeu);

  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('ge:cle:' || v_acteur::text || ':' || p_cle::text, 0));
  v_emp := pg_catalog.md5(pg_catalog.jsonb_build_object('e', p_eleve_id, 'f', p_fuseau, 'v', v_voeu, 'l', p_lu)::text);
  SELECT i.* INTO v_i FROM private.ge_idempotence i WHERE i.acteur_id = v_acteur AND i.cle = p_cle;
  IF FOUND THEN
    IF v_i.geste = 'demander_cours_individuel' AND v_i.empreinte = v_emp THEN
      RETURN v_i.reponse || pg_catalog.jsonb_build_object('rejoue', true);
    END IF;
    RETURN private.ge_reponse(false, 'cle_deja_utilisee', '{}'::jsonb, '{}'::jsonb);
  END IF;

  v_foyer := private.ge_foyer_de(p_eleve_id);
  PERFORM private.ge_verrouiller('foyer', coalesce(v_foyer, p_eleve_id));
  PERFORM private.ge_verrouiller('eleve', p_eleve_id);

  -- Les memes conditions que pour une classe, lues au meme endroit.
  v_int := private.vitrine_cartes(p_eleve_id, p_fuseau, NULL);
  v_sujet := v_int -> 'sujet';
  v_fz := coalesce(private.moteur_fuseau_valide(v_voeu ->> 'fuseau'), v_sujet ->> 'fuseau');
  SELECT coalesce(pg_catalog.array_agg(e.x ->> 'code'), '{}'::text[]) INTO v_codes
    FROM pg_catalog.jsonb_array_elements(v_int -> 'prerequis') e(x);
  v_code := CASE
    WHEN 'ELEVE_NON_OFFICIEL' = ANY (v_codes) THEN 'eleve_non_officiel'
    WHEN 'DEJA_EN_CLASSE' = ANY (v_codes) THEN 'deja_en_classe'
    WHEN 'COMPTE_NON_VALIDE' = ANY (v_codes) THEN 'compte_non_valide'
    WHEN coalesce(private.dette_famille_ouverte(v_foyer), 0) > 0 THEN 'famille_en_dette'
    WHEN 'PHOTO_ENFANT_MANQUANTE' = ANY (v_codes) THEN 'photo_manquante'
    WHEN v_fz IS NULL THEN 'fuseau_inconnu'
    WHEN v_sujet ->> 'langue' IS NULL THEN 'langue_inconnue'
    WHEN v_voeu IS NULL THEN 'creneau_manquant'
    END;
  IF v_code IS NOT NULL THEN
    RETURN private.vitrine_refuser(v_acteur, p_eleve_id, v_foyer, v_code, 'individuel');
  END IF;

  v_prix := CASE v_sujet ->> 'type_public' WHEN 'adulte' THEN (v_offre ->> 'prixAdulteMineur')::bigint
                                           ELSE (v_offre ->> 'prixEnfantMineur')::bigint END;
  -- L'offre lue doit etre celle d'aujourd'hui : jamais un prix, une duree ou un nombre de seances que la famille n'a pas vus.
  IF p_lu IS NULL OR pg_catalog.jsonb_typeof(p_lu) <> 'object'
     OR p_lu -> 'duree_minutes' IS DISTINCT FROM pg_catalog.to_jsonb(v_duree)
     OR p_lu -> 'seances_semaine' IS DISTINCT FROM pg_catalog.to_jsonb(v_seances)
     OR (coalesce(p_lu -> 'prix_mineur', 'null'::jsonb) <> 'null'::jsonb
         AND p_lu -> 'prix_mineur' IS DISTINCT FROM pg_catalog.to_jsonb(v_prix)) THEN
    RETURN private.vitrine_refuser(v_acteur, p_eleve_id, v_foyer, 'offre_changee', 'individuel');
  END IF;

  SELECT pg_catalog.array_agg(q.jour::smallint ORDER BY q.jour), pg_catalog.array_agg(q.heure::smallint ORDER BY q.jour),
         pg_catalog.array_agg(q.minute::smallint ORDER BY q.jour)
    INTO v_jours, v_heures, v_minutes
    FROM (SELECT DISTINCT ON ((x ->> 'jour')::integer) (x ->> 'jour')::integer AS jour, (x ->> 'heure')::integer AS heure,
                 coalesce((x ->> 'minute')::integer, 0) AS minute
            FROM pg_catalog.jsonb_array_elements(v_voeu -> 'creneaux') x
           ORDER BY (x ->> 'jour')::integer, (x ->> 'heure')::integer, coalesce((x ->> 'minute')::integer, 0)) q;
  IF pg_catalog.cardinality(v_jours) <> v_seances
     OR pg_catalog.jsonb_array_length(v_voeu -> 'creneaux') <> v_seances THEN
    RETURN private.vitrine_refuser(v_acteur, p_eleve_id, v_foyer, 'nombre_de_jours', 'individuel');
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.unnest(v_minutes) x WHERE x <> 0) THEN
    v_minutes := NULL;
  END IF;

  -- Une seule demande vivante par eleve, comme pour une classe.
  SELECT d.* INTO v_d FROM public.demandes_horaires_famille d
   WHERE d.eleve_id = p_eleve_id AND d.etat IN ('envoyee', 'classe_validee', 'enseignant_affecte') FOR UPDATE;
  IF FOUND THEN
    IF v_d.etat <> 'envoyee' THEN
      RETURN private.vitrine_refuser(v_acteur, p_eleve_id, v_foyer, 'demande_en_cours', 'individuel');
    END IF;
    IF v_d.format = 'individuel' AND v_d.jours = v_jours AND v_d.heures_locales = v_heures
       AND v_d.minutes_locales IS NOT DISTINCT FROM v_minutes AND v_d.fuseau_iana = v_fz THEN
      v_reponse := private.ge_reponse(true, 'deja_fait', '{}'::jsonb, pg_catalog.jsonb_build_object('demande', v_d.id));
      INSERT INTO private.ge_idempotence (acteur_id, cle, geste, empreinte, reponse)
      VALUES (v_acteur, p_cle, 'demander_cours_individuel', v_emp, v_reponse);
      RETURN v_reponse;
    END IF;
    PERFORM public.retirer_demande_horaire(p_eleve_id, 'remplacee_par_un_nouveau_choix');
    v_remplace := v_d.id;
  END IF;

  INSERT INTO public.demandes_horaires_famille
    (eleve_id, type_public, langue_code, fuseau_iana, jours, heures_locales, minutes_locales, source, format, duree_minutes,
     seances_semaine, prix_mineur)
  VALUES
    (p_eleve_id, v_sujet ->> 'type_public', v_sujet ->> 'langue', v_fz, v_jours, v_heures, v_minutes, 'personnalisee',
     'individuel', v_duree::smallint, v_seances::smallint, v_prix)
  RETURNING id INTO v_nouveau;
  UPDATE public.student_profiles
     SET format_souhaite = 'individuel',
         diagnostic_statut = CASE WHEN diagnostic_statut = 'non_requis' THEN 'a_planifier' ELSE diagnostic_statut END
   WHERE profile_id = p_eleve_id;

  INSERT INTO private.ge_journal (geste, acteur_id, cible_type, cible_id, foyer_id, issue, code, details)
  VALUES ('demander_cours_individuel', v_acteur, 'eleve', p_eleve_id, v_foyer, 'fait', 'demande_envoyee',
          pg_catalog.jsonb_build_object('demande', v_nouveau, 'remplace', v_remplace, 'duree_minutes', v_duree,
            'seances_semaine', v_seances, 'prix_mineur', v_prix));
  PERFORM public.log_sensitive_access('cours_individuel_demande', 'demandes_horaires_famille', v_nouveau::text,
            pg_catalog.jsonb_build_object('eleve_id', p_eleve_id));
  v_reponse := private.ge_reponse(true, 'demande_envoyee', '{}'::jsonb,
                 pg_catalog.jsonb_build_object('demande', v_nouveau));
  INSERT INTO private.ge_idempotence (acteur_id, cle, geste, empreinte, reponse)
  VALUES (v_acteur, p_cle, 'demander_cours_individuel', v_emp, v_reponse);
  RETURN v_reponse;
END;
$function$;
REVOKE ALL ON FUNCTION public.demander_cours_individuel(uuid, text, uuid, jsonb, jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.demander_cours_individuel(uuid, text, uuid, jsonb, jsonb) TO authenticated;

-- Ce que la famille a choisi, eleve par eleve, et sa demande individuelle vivante (en attente, ou devenue un cours). Lecture seule.
-- Ce que coute un mois a ce prix-la, avec ce que la direction a accorde a l'eleve (prix special, bourse, acces offert) ; null
-- quand elle n'a rien accorde. Le meme calcul que private.fac_mensualite, sur un prix que l'eleve n'a pas encore : le
-- scenario du choix compare les deux au centime.
CREATE FUNCTION private.fac_prix_accorde(p_profil uuid, p_mois date, p_devise text, p_tarif bigint)
RETURNS bigint
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT CASE
           WHEN b.id IS NULL THEN NULL
           WHEN b.montant_mineur IS NOT NULL
             THEN CASE WHEN b.devise = p_devise THEN least(b.montant_mineur, p_tarif) ELSE p_tarif END
           ELSE greatest(p_tarif - ((p_tarif * b.pour_mille + 500) / 1000), 0)
         END
    FROM private.fac_bourse(p_profil, p_mois) b;
$function$;
REVOKE ALL ON FUNCTION private.fac_prix_accorde(uuid, date, text, bigint) FROM PUBLIC, anon, authenticated, service_role;

CREATE FUNCTION public.formats_cours_foyer()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_mois date := private.fac_mois_courant();
  v_pol public.politiques_commerciales := private.fac_politique_au(private.fac_aujourdhui());
  v_offre jsonb := private.offre_individuelle();
BEGIN
  IF NOT coalesce(public.app_account_valid() AND public.app_role() IN ('guardian', 'student'), false) THEN
    RAISE EXCEPTION 'FormatNonAutorise' USING ERRCODE = '42501';
  END IF;
  RETURN coalesce((
    SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
             'eleve_id', p.id,
             'format', coalesce(sp.format_souhaite,
                (SELECT a.format_souhaite FROM public.candidature_apprenants a
                   JOIN public.candidatures c ON c.id = a.candidature_id
                  WHERE a.format_souhaite IS NOT NULL
                    AND (a.profil_eleve_id = p.id OR (a.est_titulaire AND c.profile_id = p.id))
                  ORDER BY a.cree_le DESC, a.id LIMIT 1), 'classe'),
             'demande', CASE WHEN d.id IS NULL THEN NULL ELSE pg_catalog.jsonb_build_object(
                'id', d.id, 'duree_minutes', d.duree_minutes, 'seances_semaine', d.seances_semaine,
                -- Un eleve mineur ne recoit aucun prix.
                'prix_mineur', CASE WHEN public.app_role() = 'guardian' OR sp.student_type = 'autonomous' THEN d.prix_mineur END,
                'envoyee_le', private.cy_iso(d.created_at)) END,
             -- Le prix que la direction a accorde, pour chaque facon de suivre ses cours ; jamais dit a un eleve mineur.
             'prix_accorde', CASE WHEN public.app_role() = 'guardian' OR sp.student_type = 'autonomous' THEN (
                SELECT pg_catalog.jsonb_build_object(
                         'classe_mineur', private.fac_prix_accorde(p.id, v_mois, v_pol.devise,
                            CASE WHEN sp.student_type = 'autonomous' THEN v_pol.tarif_adulte_mineur ELSE v_pol.tarif_enfant_mineur END),
                         'individuel_mineur', private.fac_prix_accorde(p.id, v_mois, v_pol.devise,
                            (v_offre ->> CASE WHEN sp.student_type = 'autonomous' THEN 'prixAdulteMineur' ELSE 'prixEnfantMineur' END)::bigint),
                         'devise', v_pol.devise,
                         'offert', b.nature = 'acces_offert',
                         'dernier_mois', pg_catalog.to_char(b.mois_fin, 'YYYY-MM-DD'))
                  FROM private.fac_bourse(p.id, v_mois) b
                 WHERE b.id IS NOT NULL AND v_pol.version IS NOT NULL) END)
           ORDER BY p.created_at, p.id)
      FROM public.profiles p
      JOIN public.student_profiles sp ON sp.profile_id = p.id AND sp.deleted_at IS NULL
      LEFT JOIN public.demandes_horaires_famille d
        ON d.eleve_id = p.id AND d.etat IN ('envoyee', 'classe_validee', 'enseignant_affecte') AND d.format = 'individuel'
     WHERE p.deleted_at IS NULL
       AND ((public.app_role() = 'student' AND p.id = auth.uid())
            OR (public.app_role() = 'guardian' AND p.household_id IS NOT NULL
                AND p.household_id = public.app_household_id()))), '[]'::jsonb);
END;
$function$;
REVOKE ALL ON FUNCTION public.formats_cours_foyer() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.formats_cours_foyer() TO authenticated;

INSERT INTO private.gestes_catalogue (nom, capacite, rubrique, description, parametres, lecture, agent, lot)
VALUES ('creer_cours_individuel_depuis_demande', 'classes.gerer', 'classes',
  'Creer le cours individuel demande par une famille : le cours, l''eleve place, la demande fermee',
  '[{"nom": "p_demande", "sens": "la demande individuelle", "type": "uuid", "requis": true},
    {"nom": "p_enseignant", "sens": "l''enseignant trouve", "type": "uuid", "requis": true},
    {"nom": "p_prix_mineur", "sens": "vide : le prix montre a la famille ; jamais plus haut", "type": "bigint", "requis": false},
    {"nom": "p_libelle", "sens": "vide : un nom de la banque", "type": "text", "requis": false},
    {"nom": "p_motif", "sens": "pourquoi, de 3 a 500 signes", "type": "text", "requis": true},
    {"nom": "p_cle", "sens": "cle d''idempotence", "type": "uuid", "requis": true}]'::jsonb,
  false, 'jamais', 'COURS-INDIVIDUEL');

-- Le seul geste de la direction : tout, ou rien. Rejoue avec la meme cle, il rend la meme reponse.
CREATE FUNCTION public.creer_cours_individuel_depuis_demande(p_demande uuid, p_enseignant uuid, p_prix_mineur bigint,
  p_libelle text, p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_g constant text := 'creer_cours_individuel_depuis_demande';
  v_o jsonb;
  v_d public.demandes_horaires_famille%ROWTYPE;
  v_foyer uuid;
  v_genre text;
  v_niveau text;
  v_prix bigint;
  v_classe uuid;
  v_res jsonb;
  v_code text;
  v_msg text;
  v_detail text;
  v_conflit jsonb;
BEGIN
  v_o := private.ge_ouvrir(v_g, p_cle, pg_catalog.jsonb_build_object('demande', p_demande, 'enseignant', p_enseignant,
           'prix', p_prix_mineur, 'libelle', nullif(pg_catalog.btrim(p_libelle), '')), p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  -- Un prix se pose et un eleve se place ici.
  PERFORM private.exiger_capacite('classes.placer');
  IF NOT private.ind_direction() THEN
    RAISE EXCEPTION 'reserve a la direction' USING ERRCODE = '42501';
  END IF;
  IF p_demande IS NULL OR p_enseignant IS NULL THEN
    RETURN private.ge_refuser(v_g, v_o, 'parametre_invalide', pg_catalog.jsonb_build_object('champ',
             CASE WHEN p_demande IS NULL THEN 'p_demande' ELSE 'p_enseignant' END), 'demande', p_demande);
  END IF;
  SELECT d.* INTO v_d FROM public.demandes_horaires_famille d WHERE d.id = p_demande;
  IF NOT FOUND OR v_d.format <> 'individuel' THEN
    RETURN private.ge_refuser(v_g, v_o, 'introuvable', pg_catalog.jsonb_build_object('cible', 'demande'), 'demande', p_demande);
  END IF;
  v_foyer := private.ge_foyer_de(v_d.eleve_id);
  PERFORM private.ge_verrouiller('foyer', coalesce(v_foyer, v_d.eleve_id));
  PERFORM private.ge_verrouiller('eleve', v_d.eleve_id);
  SELECT d.* INTO v_d FROM public.demandes_horaires_famille d WHERE d.id = p_demande FOR UPDATE;
  IF v_d.etat <> 'envoyee' OR v_d.format <> 'individuel' THEN
    RETURN private.ge_refuser(v_g, v_o, 'demande_deja_traitee', pg_catalog.jsonb_build_object('etat', v_d.etat),
             'demande', p_demande);
  END IF;
  -- La famille n'a pas encore repondu a l'autre creneau propose : son accord d'abord.
  IF v_d.contre_proposition IS NOT NULL AND v_d.contre_proposition_reponse IS NULL THEN
    RETURN private.ge_refuser(v_g, v_o, 'etat_incompatible', pg_catalog.jsonb_build_object('etat', 'contre_proposee'),
             'demande', p_demande);
  END IF;
  v_prix := coalesce(p_prix_mineur, v_d.prix_mineur);
  IF v_prix > v_d.prix_mineur THEN
    RETURN private.ge_refuser(v_g, v_o, 'prix_plus_haut', pg_catalog.jsonb_build_object('montre', v_d.prix_mineur),
             'demande', p_demande);
  END IF;
  SELECT CASE p.gender::text WHEN 'male' THEN 'hommes' WHEN 'female' THEN 'femmes' END,
         coalesce(v_d.niveau_declare, sp.niveau_declare)
    INTO v_genre, v_niveau
    FROM public.profiles p
    LEFT JOIN public.student_profiles sp ON sp.profile_id = p.id AND sp.deleted_at IS NULL
   WHERE p.id = v_d.eleve_id;

  BEGIN
    v_classe := private.ind_creer(p_enseignant, v_d.type_public, nullif(pg_catalog.btrim(p_libelle), ''), v_d.fuseau_iana,
      (SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('jour', v_d.jours[i], 'heure', v_d.heures_locales[i],
                'minute', coalesce(v_d.minutes_locales[i], 0), 'duree', v_d.duree_minutes) ORDER BY i)
         FROM pg_catalog.generate_subscripts(v_d.jours, 1) i),
      v_genre, v_prix, NULL, v_d.langue_code, v_niveau);
    PERFORM private.ge_verrouiller('classe', v_classe);
    v_res := private.ge_pl_placer(v_d.eleve_id, v_classe, p_motif);
    IF NOT (v_res ->> 'ok')::boolean THEN
      v_code := v_res ->> 'code';
      RAISE EXCEPTION 'placement refuse : %', v_code USING ERRCODE = 'P0001';
    END IF;
  EXCEPTION WHEN OTHERS THEN
    IF SQLSTATE IN ('42501', '40001', '40P01', '55P03', '57014') THEN
      RAISE;
    END IF;
    GET STACKED DIAGNOSTICS v_msg = MESSAGE_TEXT, v_detail = PG_EXCEPTION_DETAIL;
    -- L'enseignant est pris : son autre cours, le jour et l'heure, quand la regle les nomme.
    IF v_code IS NULL AND v_msg LIKE 'chevauchement%' THEN
      BEGIN
        v_conflit := pg_catalog.substring(v_detail, '\{.*\}')::jsonb;
      EXCEPTION WHEN OTHERS THEN
        v_conflit := NULL;
      END;
      RETURN private.ge_refuser(v_g, v_o, 'enseignant_occupe', pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
               'classe', v_conflit ->> 'classe', 'jour', v_conflit -> 'jour', 'heure', v_conflit -> 'heure',
               'minute', v_conflit -> 'minute', 'fuseau', v_conflit ->> 'fuseau')), 'demande', p_demande);
    END IF;
    RETURN private.ge_refuser(v_g, v_o, coalesce(v_code, 'cours_impossible'),
             pg_catalog.jsonb_build_object('detail', pg_catalog.left(v_msg, 300), 'sqlstate', SQLSTATE), 'demande', p_demande);
  END;

  UPDATE public.demandes_horaires_famille
     SET etat = 'classe_validee', groupe_id = v_classe, updated_at = pg_catalog.now() WHERE id = p_demande;
  UPDATE public.demandes_horaires_famille
     SET etat = 'enseignant_affecte', updated_at = pg_catalog.now() WHERE id = p_demande;
  PERFORM private.ge_notifier_personne(h.primary_guardian_id, 'classe_validee',
            pg_catalog.jsonb_build_object('groupe_id', v_classe, 'demande_id', p_demande, 'format', 'individuel'),
            CASE WHEN (SELECT r.role::text FROM public.profiles r WHERE r.id = h.primary_guardian_id) = 'student'
              THEN '/eleve' ELSE '/tuteur/classes/' || v_classe::text END,
            'cy_classe:' || p_demande::text)
     FROM public.households h WHERE h.id = v_foyer AND h.primary_guardian_id IS NOT NULL;

  RETURN private.ge_conclure(v_g, p_cle, v_o, 'fait', '{}'::jsonb,
           pg_catalog.jsonb_build_object('classe', private.ge_pl_classe_json(v_classe), 'demande', p_demande,
             'enseignant', p_enseignant, 'prix_mineur', v_prix),
           'demande', p_demande, v_foyer, v_o ->> 'motif',
           pg_catalog.jsonb_build_object('classe', v_classe, 'enseignant', p_enseignant, 'prix_mineur', v_prix));
END;
$function$;
REVOKE ALL ON FUNCTION public.creer_cours_individuel_depuis_demande(uuid, uuid, bigint, text, text, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.creer_cours_individuel_depuis_demande(uuid, uuid, bigint, text, text, uuid) TO authenticated;

-- Pour la direction : les enseignants que ce cours peut recevoir (genre de l'eleve, langue du cours, recrutes), et ce que
-- chacun a a l'horaire demande : "libre", "hors_disponibilites" (rien de pris, mais il n'a pas declare ces heures : le cours se
-- cree quand meme), "pris" ou "heures_pleines" (la creation serait refusee). Les libres d'abord. Lecture seule.
CREATE FUNCTION public.enseignants_cours_individuel(p_demande uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
SET jit = off
AS $function$
DECLARE
  v_d public.demandes_horaires_famille%ROWTYPE;
  v_genre public.gender;
  v_masque boolean := coalesce(public.agent_identite_masquee(), false);
  v_seule integer := public.app_config_int('session_duration_minutes', 60);
BEGIN
  PERFORM private.exiger_capacite('classes.placer');
  IF NOT private.ind_direction() THEN
    RAISE EXCEPTION 'reserve a la direction' USING ERRCODE = '42501';
  END IF;
  SELECT d.* INTO v_d FROM public.demandes_horaires_famille d WHERE d.id = p_demande AND d.format = 'individuel';
  IF NOT FOUND THEN
    RAISE EXCEPTION 'demande individuelle introuvable' USING ERRCODE = 'P0002';
  END IF;
  SELECT p.gender INTO v_genre FROM public.profiles p WHERE p.id = v_d.eleve_id;
  RETURN coalesce((
    WITH voulu AS MATERIALIZED (
      SELECT v_d.jours[i]::integer AS jour, v_d.heures_locales[i]::integer AS heure,
             coalesce(v_d.minutes_locales[i], 0)::integer AS minute, v_d.duree_minutes::integer AS duree
        FROM pg_catalog.generate_subscripts(v_d.jours, 1) i
    ), ens AS MATERIALIZED (
      SELECT p.id, p.immutable_id AS identifiant, tp.weekly_hours_cap AS plafond,
             CASE WHEN v_masque THEN p.immutable_id
                  ELSE coalesce(nullif(pg_catalog.btrim(pg_catalog.concat_ws(' ', p.first_name, p.last_name)), ''), p.immutable_id)
             END AS nom
        FROM public.profiles p
        JOIN public.teacher_profiles tp ON tp.profile_id = p.id AND tp.deleted_at IS NULL AND tp.kyc_status = 'approved'
       WHERE p.role = 'teacher' AND p.deleted_at IS NULL AND p.gender = v_genre
         AND p.account_status IN ('active', 'provisional_active')
         AND (p.access_until IS NULL OR p.access_until > pg_catalog.now())
         AND (v_d.langue_code IS NULL OR v_d.langue_code = ANY (tp.languages))
         AND private.enseignant_recrute(p.id)
    ), occupe AS MATERIALIZED (
      SELECT g.teacher_id AS id, s.jour, s.heure, s.minute, g.timezone_iana AS fuseau, s.duree
        FROM public.groupes g
        CROSS JOIN LATERAL app_private.creneaux_de_classe_minutes(g.id) s(jour, heure, minute, duree)
       WHERE g.ended_at IS NULL AND g.etat = 'active' AND g.teacher_id IN (SELECT e.id FROM ens e)
      UNION ALL
      SELECT a.teacher_id, w.weekday::integer, w.hour_local::integer, 0, w.timezone_iana, v_seule
        FROM public.teacher_student_assignments a
        JOIN public.weekly_availability w ON w.profile_id = a.student_id
       WHERE a.ended_at IS NULL AND a.teacher_id IN (SELECT e.id FROM ens e)
    ), lu AS (
      SELECT e.id, e.nom, e.identifiant,
             EXISTS (SELECT 1 FROM occupe o CROSS JOIN voulu v
                      WHERE o.id = e.id AND app_private.creneaux_recurrents_se_chevauchent_durees_minutes(
                              v.jour, v.heure, v.minute, v_d.fuseau_iana, v.duree,
                              o.jour, o.heure, o.minute, o.fuseau, o.duree))
             OR EXISTS (SELECT 1 FROM public.sessions s CROSS JOIN voulu v
                         WHERE s.teacher_id = e.id AND s.groupe_id IS NULL AND s.deleted_at IS NULL
                           AND s.status NOT IN ('canceled') AND s.ended_at > pg_catalog.now()
                           AND app_private.creneau_recurrent_chevauche_session(
                                 v.jour, v.heure, v_d.fuseau_iana, v.minute + v.duree, s.started_at, s.ended_at)) AS pris,
             e.plafond IS NULL OR (coalesce((SELECT pg_catalog.sum(o.duree) FROM occupe o WHERE o.id = e.id), 0)
                                   + (SELECT pg_catalog.sum(v.duree) FROM voulu v)) / 60.0 > e.plafond AS plein,
             NOT EXISTS (SELECT 1 FROM voulu v
                          WHERE NOT app_private.creneau_couvert_par_disponibilites(
                                      e.id, v.jour, v.heure, v_d.fuseau_iana, v.minute + v.duree)) AS declare
        FROM ens e
    ), etat AS (
      SELECT l.id, l.nom, l.identifiant, CASE WHEN l.pris THEN 'pris' WHEN l.plein THEN 'heures_pleines'
                               WHEN l.declare THEN 'libre' ELSE 'hors_disponibilites' END AS etat FROM lu l
    )
    SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('id', x.id, 'nom', x.nom, 'identifiant', x.identifiant, 'etat', x.etat)
             ORDER BY pg_catalog.array_position(ARRAY['libre', 'hors_disponibilites', 'pris', 'heures_pleines'], x.etat),
                      pg_catalog.lower(x.nom), x.id)
      FROM etat x), '[]'::jsonb);
END;
$function$;
REVOKE ALL ON FUNCTION public.enseignants_cours_individuel(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.enseignants_cours_individuel(uuid) TO authenticated;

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
