DO $m$ DECLARE t text := $charge$-- Choisir "En classe" ou "Cours individuel" (directeur, 23/12/2026 : "il faut instaurer sur l'inscription, l'onboarding,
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
$charge$; BEGIN IF pg_catalog.md5(t) <> 'dfb08cdcef438fe47df67d057a10238e' THEN RAISE EXCEPTION 'morceau 1 : texte abime, rien n''est installe'; END IF; EXECUTE t; END $m$;
