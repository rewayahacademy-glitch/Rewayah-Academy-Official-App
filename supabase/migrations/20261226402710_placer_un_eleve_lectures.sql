-- PLACER UN ELEVE, CE QUE CHACUN LIT (suite de 20261226402700).
--   . la direction : qui attend, et pour chacun l'enseignant qui convient le mieux ; puis tous ceux qui pourraient convenir, avec ce
--     qui va et ce qui ne va pas (heures libres, cours voisin, attente entre deux cours, charge), et l'autre heure la plus proche ;
--   . l'enseignant : l'eleve qu'on lui propose, et sa journee avec lui ;
--   . la famille : l'enseignant, le premier cours, les heures chez elle et chez lui.
-- Les heures se comparent en minutes de la semaine, a deux dates (aujourd'hui et dans six mois) : un changement d'heure ne cache
-- pas un chevauchement. Le geste reverifie tout, semaine par semaine ; ces lectures n'ecrivent rien. 0 effacement, rejouable.
SET LOCAL lock_timeout = '5s';

-- L'ecart d'une ville a l'heure universelle, en minutes, a une date.
CREATE OR REPLACE FUNCTION private.pla_ecart(p_fuseau text, p_ref timestamptz)
RETURNS integer LANGUAGE sql STABLE SET search_path = ''
AS $$ SELECT (pg_catalog.date_part('epoch', (p_ref AT TIME ZONE p_fuseau) - (p_ref AT TIME ZONE 'UTC')) / 60)::integer $$;
-- La minute de la semaine (0 a 10079, lundi minuit universel) d'un creneau local dont on connait l'ecart.
CREATE OR REPLACE FUNCTION private.pla_minute(p_jour integer, p_heure integer, p_minute integer, p_ecart integer)
RETURNS integer LANGUAGE sql IMMUTABLE SET search_path = ''
AS $$ SELECT ((p_jour - 1) * 1440 + p_heure * 60 + p_minute - p_ecart + 10080) % 10080 $$;

-- Les memes creneaux, dits a l'heure d'une autre ville.
CREATE OR REPLACE FUNCTION private.pla_ailleurs(p_creneaux jsonb, p_de text, p_vers text)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('jour', pg_catalog.date_part('isodow', x.l)::integer, 'heure', pg_catalog.date_part('hour', x.l)::integer,
           'minute', pg_catalog.date_part('minute', x.l)::integer, 'duree', x.d) ORDER BY x.rang)
    FROM (SELECT private.hmc_instant((c ->> 'jour')::integer, (c ->> 'heure')::integer, (c ->> 'minute')::integer, p_de, 0, pg_catalog.now()) AT TIME ZONE p_vers AS l,
                 (c ->> 'duree')::integer AS d, rang
            FROM pg_catalog.jsonb_array_elements(p_creneaux) WITH ORDINALITY y(c, rang)) x $$;

-- Ce qu'un enseignant donne deja, en minutes de la semaine.
CREATE OR REPLACE FUNCTION private.pla_occupe(p_ids uuid[])
RETURNS TABLE(enseignant uuid, classe uuid, individuel boolean, m0 integer, m1 integer, duree integer)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  WITH g AS MATERIALIZED (
    SELECT g.* FROM public.groupes g WHERE g.teacher_id = ANY (p_ids) AND g.ended_at IS NULL AND g.etat = 'active'
  ), z AS MATERIALIZED (
    SELECT x.f, private.pla_ecart(x.f, pg_catalog.now()) AS e0, private.pla_ecart(x.f, pg_catalog.now() + interval '182 days') AS e1 FROM (SELECT DISTINCT g.timezone_iana AS f FROM g) x
  ), d AS MATERIALIZED (
    SELECT x.offre_id, x.type_public, app_private.duree_seance_minutes(x.offre_id, x.type_public) AS duree FROM (SELECT DISTINCT g.offre_id, g.type_public FROM g) x
  )
  SELECT g.teacher_id, g.id, g.format = 'individuel', private.pla_minute(c.weekday, c.hour_local, c.minute_local, z.e0),
         private.pla_minute(c.weekday, c.hour_local, c.minute_local, z.e1), coalesce(c.duree_minutes::integer, d.duree)
    FROM g
    -- Une classe d'avant les creneaux multiples n'a que son premier cours.
    CROSS JOIN LATERAL (
      SELECT k.weekday, k.hour_local, k.minute_local, k.duree_minutes FROM public.groupe_creneaux k WHERE k.groupe_id = g.id
      UNION ALL SELECT g.weekday, g.hour_local, g.minute_local, NULL WHERE NOT EXISTS (SELECT 1 FROM public.groupe_creneaux k WHERE k.groupe_id = g.id)) c
    JOIN z ON z.f = g.timezone_iana
    JOIN d ON d.type_public = g.type_public AND d.offre_id IS NOT DISTINCT FROM g.offre_id $$;

-- Les enseignants du meme genre et de la meme langue, chacun avec sa verite a ces heures. Le meilleur d'abord.
CREATE OR REPLACE FUNCTION private.pla_candidats(p_eleve uuid, p_v jsonb)
RETURNS TABLE(enseignant uuid, etat text, avant integer, avant_n integer, apres integer, apres_n integer, attente integer, classes integer, minutes integer,
              meme_jour boolean,
  langue text, rang_langue integer, rang bigint)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' SET jit = 'off'
AS $$
  WITH r AS MATERIALIZED (
    SELECT public.app_config_int('placement.meme_journee_minutes', 360) AS journee, public.app_config_int('placement.attente_longue_minutes', 30) AS longue
  ), voulu AS MATERIALIZED (
    SELECT x.n, private.pla_minute((c ->> 'jour')::integer, (c ->> 'heure')::integer, (c ->> 'minute')::integer, private.pla_ecart(p_v ->> 'fuseau', pg_catalog.now())) AS m0,
           private.pla_minute((c ->> 'jour')::integer, (c ->> 'heure')::integer, (c ->> 'minute')::integer, private.pla_ecart(p_v ->> 'fuseau', pg_catalog.now() + interval '182 days')) AS m1,
           (c ->> 'duree')::integer AS duree
      FROM pg_catalog.jsonb_array_elements(p_v -> 'creneaux') WITH ORDINALITY x(c, n)
  ), ens AS MATERIALIZED (
    SELECT p.id, tp.weekly_hours_cap AS plafond, l.l AS langue, coalesce(l.n, 1)::integer AS rang_langue
      FROM public.profiles p
      JOIN public.teacher_profiles tp ON tp.profile_id = p.id AND tp.deleted_at IS NULL AND tp.kyc_status = 'approved'
      -- La premiere langue de l'eleve que l'enseignant parle, sinon sa deuxieme.
      LEFT JOIN LATERAL (SELECT x.l, x.n FROM pg_catalog.jsonb_array_elements_text(p_v -> 'langues') WITH ORDINALITY x(l, n) WHERE x.l = ANY (tp.languages) ORDER BY x.n LIMIT 1) l ON true
     WHERE p.role = 'teacher' AND p.deleted_at IS NULL AND p.account_status IN ('active', 'provisional_active')
       AND (p.access_until IS NULL OR p.access_until > pg_catalog.now())
       AND p.gender = (SELECT e.gender FROM public.profiles e WHERE e.id = p_eleve)
       AND (l.l IS NOT NULL OR (pg_catalog.jsonb_array_length(p_v -> 'langues') = 0 AND p_v ->> 'classe' IS NOT NULL))
       AND private.enseignant_recrute(p.id)
  ), occ AS MATERIALIZED (
    SELECT o.* FROM private.pla_occupe(ARRAY(SELECT e.id FROM ens e)) o
  ), dispo AS MATERIALIZED (
    SELECT w.profile_id AS id, pg_catalog.array_agg(private.pla_minute(w.weekday, w.hour_local, 0, z.e)) AS heures
      FROM public.weekly_availability w
      JOIN (SELECT x.f, private.pla_ecart(x.f, pg_catalog.now()) AS e FROM (SELECT DISTINCT y.timezone_iana AS f FROM public.weekly_availability y) x) z ON z.f = w.timezone_iana
     WHERE w.profile_id IN (SELECT e.id FROM ens e) GROUP BY 1
  ), charge AS (
    SELECT o.enseignant AS id, pg_catalog.count(DISTINCT o.classe) FILTER (WHERE NOT o.individuel)::integer AS classes, pg_catalog.sum(o.duree)::integer AS minutes
      FROM occ o GROUP BY 1
  ), voisin AS (
    SELECT o.enseignant AS id, v.n,
           bool_or(pg_catalog.mod(o.m0 - v.m0 + 10080, 10080) < v.duree OR pg_catalog.mod(v.m0 - o.m0 + 10080, 10080) < o.duree
                OR pg_catalog.mod(o.m1 - v.m1 + 10080, 10080) < v.duree OR pg_catalog.mod(v.m1 - o.m1 + 10080, 10080) < o.duree) AS pris,
           pg_catalog.min(pg_catalog.mod(v.m0 - o.m0 - o.duree + 20160, 10080)) AS avant,
           pg_catalog.min(pg_catalog.mod(o.m0 - v.m0 - v.duree + 20160, 10080)) AS apres
      FROM occ o CROSS JOIN voulu v GROUP BY 1, 2
  ), vu AS (
    SELECT x.id, bool_or(x.pris) AS pris,
           -- Le premier jour ou un cours est voisin (placement.meme_journee_minutes) sert de phrase.
           (pg_catalog.array_agg(x.avant ORDER BY x.n) FILTER (WHERE x.avant < r.journee))[1] AS avant,
           (pg_catalog.min(x.n) FILTER (WHERE x.avant < r.journee))::integer AS avant_n, (pg_catalog.min(x.n) FILTER (WHERE x.apres < r.journee))::integer AS apres_n,
           (pg_catalog.array_agg(x.apres ORDER BY x.n) FILTER (WHERE x.apres < r.journee))[1] AS apres,
           pg_catalog.max(CASE WHEN least(x.avant, x.apres) < r.journee THEN least(x.avant, x.apres) END) AS attente
      FROM voisin x CROSS JOIN r GROUP BY 1
  ), lu AS (
    SELECT e.id, e.langue, e.rang_langue, coalesce(c.classes, 0) AS classes, coalesce(c.minutes, 0) AS minutes, v.avant, v.avant_n, v.apres, v.apres_n, v.attente,
           CASE WHEN coalesce(v.pris, false) THEN 'pris'
                WHEN p_v ->> 'format' <> 'individuel' AND coalesce(c.classes, 0) >= app_private.classes_max_par_enseignant() THEN 'classes_pleines'
                WHEN e.plafond IS NULL OR (coalesce(c.minutes, 0) + (SELECT pg_catalog.sum(w.duree) FROM voulu w)) / 60.0 > e.plafond THEN 'heures_pleines'
                WHEN d.heures IS NOT NULL AND NOT EXISTS (SELECT 1 FROM voulu w CROSS JOIN LATERAL pg_catalog.generate_series(0, w.duree - 1, 15) q(k)
                                  WHERE NOT EXISTS (SELECT 1 FROM pg_catalog.unnest(d.heures) h(m) WHERE (w.m0 + q.k - h.m + 10080) % 10080 < 60)) THEN 'libre'
                ELSE 'non_declare' END AS etat
      FROM ens e LEFT JOIN charge c ON c.id = e.id LEFT JOIN vu v ON v.id = e.id LEFT JOIN dispo d ON d.id = e.id
  )
  SELECT l.id, l.etat, l.avant, l.avant_n, l.apres, l.apres_n, l.attente, l.classes, l.minutes, l.attente IS NOT NULL, l.langue, l.rang_langue,
         pg_catalog.row_number() OVER (ORDER BY pg_catalog.array_position(ARRAY['libre', 'non_declare', 'pris', 'heures_pleines', 'classes_pleines'], l.etat), l.rang_langue,
           -- D'abord un cours qui suit ou precede de pres, puis une journee neuve, puis les longues attentes.
           CASE WHEN l.attente <= r.longue THEN 0 WHEN l.attente IS NULL THEN 1 ELSE 2 END, CASE WHEN l.attente > r.longue THEN l.attente ELSE 0 END, l.minutes, l.id)
    FROM lu l CROSS JOIN r $$;

-- L'autre heure la plus utile chez cet enseignant, les memes jours : libre, declaree, sans attente si possible. En minutes de decalage.
CREATE OR REPLACE FUNCTION private.pla_autre_heure(p_enseignant uuid, p_v jsonb, p_attente integer DEFAULT NULL)
RETURNS integer LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' SET jit = 'off'
AS $$
  WITH r AS MATERIALIZED (
    SELECT public.app_config_int('placement.meme_journee_minutes', 360) AS journee, public.app_config_int('placement.attente_longue_minutes', 30) AS longue,
           public.app_config_int('placement.autre_heure_ecart_minutes', 240) / 15 * 15 AS ecart,
           -- La nuit de la famille : le meme reglage que pour une classe.
           (n.x ->> 1)::integer * 60 AS matin, CASE WHEN (n.x ->> 0)::integer > (n.x ->> 1)::integer THEN (n.x ->> 0)::integer * 60 ELSE 1440 END AS soir
      FROM (SELECT private.moteur_reglage(CASE p_v ->> 'type_public' WHEN 'adulte' THEN 'moteur.classes.nuit_adulte' ELSE 'moteur.classes.nuit_enfant' END) AS x) n
  ), voulu AS MATERIALIZED (
    SELECT (c ->> 'heure')::integer * 60 + (c ->> 'minute')::integer AS l, (c ->> 'duree')::integer AS duree,
           private.pla_minute((c ->> 'jour')::integer, (c ->> 'heure')::integer, (c ->> 'minute')::integer, private.pla_ecart(p_v ->> 'fuseau', pg_catalog.now())) AS m0,
           private.pla_minute((c ->> 'jour')::integer, (c ->> 'heure')::integer, (c ->> 'minute')::integer, private.pla_ecart(p_v ->> 'fuseau', pg_catalog.now() + interval '182 days')) AS m1
      FROM pg_catalog.jsonb_array_elements(p_v -> 'creneaux') c
  ), occ AS MATERIALIZED (SELECT o.* FROM private.pla_occupe(ARRAY[p_enseignant]) o
  ), dispo AS MATERIALIZED (
    SELECT private.pla_minute(w.weekday, w.hour_local, 0, private.pla_ecart(w.timezone_iana, pg_catalog.now())) AS m FROM public.weekly_availability w WHERE w.profile_id = p_enseignant
  ), s AS (
    SELECT d FROM r CROSS JOIN LATERAL pg_catalog.generate_series(-r.ecart, r.ecart, 15) d WHERE d <> 0
       AND NOT EXISTS (SELECT 1 FROM voulu v WHERE v.l + d < r.matin OR v.l + d + v.duree > r.soir)
       AND NOT EXISTS (SELECT 1 FROM voulu v CROSS JOIN LATERAL pg_catalog.generate_series(0, v.duree - 1, 15) q(k)
                        WHERE NOT EXISTS (SELECT 1 FROM dispo x WHERE pg_catalog.mod(v.m0 + d + q.k - x.m + 20160, 10080) < 60))
       AND NOT EXISTS (SELECT 1 FROM voulu v CROSS JOIN occ o
                        WHERE pg_catalog.mod(o.m0 - v.m0 - d + 20160, 10080) < v.duree OR pg_catalog.mod(v.m0 + d - o.m0 + 20160, 10080) < o.duree
                           OR pg_catalog.mod(o.m1 - v.m1 - d + 20160, 10080) < v.duree OR pg_catalog.mod(v.m1 + d - o.m1 + 20160, 10080) < o.duree)
  ), note AS (
    SELECT s.d, coalesce((SELECT pg_catalog.max(y.g) FROM (
             SELECT pg_catalog.min(least(pg_catalog.mod(v.m0 + s.d - o.m0 - o.duree + 20160, 10080), pg_catalog.mod(o.m0 - v.m0 - s.d - v.duree + 20160, 10080))) AS g
               FROM voulu v CROSS JOIN occ o GROUP BY v.m0) y WHERE y.g < r.journee), 0) AS attente FROM s CROSS JOIN r
  )
  SELECT n.d FROM note n CROSS JOIN r WHERE p_attente IS NULL OR n.attente + r.longue <= p_attente
   ORDER BY n.attente + pg_catalog.abs(n.d), pg_catalog.abs(n.d), n.d LIMIT 1 $$;

-- Une personne, telle qu'un ecran la montre. Le nom complet : la direction seule.
CREATE OR REPLACE FUNCTION private.pla_eleve_json(p_eleve uuid, p_complet boolean)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT pg_catalog.jsonb_build_object('id', p.id, 'prenom', CASE WHEN coalesce(public.agent_identite_masquee(), false) THEN p.immutable_id ELSE p.first_name END,
           'nom', CASE WHEN p_complet AND NOT coalesce(public.agent_identite_masquee(), false) THEN p.last_name END, 'genre', p.gender,
           'age', CASE WHEN s.annee_naissance IS NOT NULL THEN pg_catalog.date_part('year', pg_catalog.now())::integer - s.annee_naissance END,
           'adulte', s.student_type = 'autonomous', 'niveau', s.niveau_declare, 'accent', s.accent_key,
           'photo', CASE WHEN p_complet THEN private.photo_eleve_cle(s.avatar_storage_key, p.photo_storage_key) END)
    FROM public.profiles p JOIN public.student_profiles s ON s.profile_id = p.id WHERE p.id = p_eleve $$;

CREATE OR REPLACE FUNCTION private.pla_enseignant_json(p_enseignant uuid)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT pg_catalog.jsonb_build_object('id', p.id, 'prenom', CASE WHEN coalesce(public.agent_identite_masquee(), false) THEN p.immutable_id ELSE p.first_name END,
           'nom', CASE WHEN NOT coalesce(public.agent_identite_masquee(), false) THEN p.last_name END, 'genre', p.gender,
           'fuseau', coalesce(t.timezone_iana, private.fuseau_academie()), 'photo', coalesce(t.photo_storage_key, p.photo_storage_key))
    FROM public.profiles p LEFT JOIN public.teacher_profiles t ON t.profile_id = p.id WHERE p.id = p_enseignant $$;

-- La journee de l'enseignant, chaque jour voulu, l'eleve dedans ; a l'heure de p_fuseau.
CREATE OR REPLACE FUNCTION private.pla_journee(p_enseignant uuid, p_v jsonb, p_eleve uuid, p_fuseau text)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  WITH voulu AS (
    SELECT (x.c ->> 'jour')::integer AS jour, (x.c ->> 'heure')::integer * 60 + (x.c ->> 'minute')::integer AS debut, (x.c ->> 'duree')::integer AS duree, x.n
      FROM pg_catalog.jsonb_array_elements(private.pla_ailleurs(p_v -> 'creneaux', p_v ->> 'fuseau', p_fuseau)) WITH ORDINALITY x(c, n)
  ), cours AS (
    SELECT g.id, pg_catalog.date_part('isodow', l.t)::integer AS jour, pg_catalog.date_part('hour', l.t)::integer * 60 + pg_catalog.date_part('minute', l.t)::integer AS debut,
           coalesce(c.duree_minutes::integer, app_private.duree_seance_minutes(g.offre_id, g.type_public)) AS duree, g.libelle,
           (SELECT pg_catalog.jsonb_agg(private.pla_eleve_json(m.student_id, false) ORDER BY m.joined_at) FROM public.groupe_membres m WHERE m.groupe_id = g.id AND m.left_at IS NULL) AS eleves
      FROM public.groupes g JOIN public.groupe_creneaux c ON c.groupe_id = g.id
      CROSS JOIN LATERAL (SELECT private.hmc_instant(c.weekday, c.hour_local, c.minute_local, g.timezone_iana, 0, pg_catalog.now()) AT TIME ZONE p_fuseau AS t) l
     WHERE g.teacher_id = p_enseignant AND g.ended_at IS NULL AND g.etat = 'active'
  ), libre AS (
    SELECT pg_catalog.date_part('isodow', l.t)::integer AS jour, pg_catalog.date_part('hour', l.t)::integer * 60 + pg_catalog.date_part('minute', l.t)::integer AS debut
      FROM public.weekly_availability w
      CROSS JOIN LATERAL (SELECT private.hmc_instant(w.weekday, w.hour_local, 0, w.timezone_iana, 0, pg_catalog.now()) AT TIME ZONE p_fuseau AS t) l
     WHERE w.profile_id = p_enseignant
  )
  SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('jour', v.jour, 'attente_longue', public.app_config_int('placement.attente_longue_minutes', 30),
           'cours', (SELECT pg_catalog.jsonb_agg(y.j ORDER BY y.debut) FROM (
              SELECT c.debut, pg_catalog.jsonb_build_object('debut', c.debut, 'fin', c.debut + c.duree, 'classe', c.libelle, 'eleves', coalesce(c.eleves, '[]'::jsonb), 'nouveau', false) AS j
                FROM cours c WHERE c.jour = v.jour
              UNION ALL
              SELECT v.debut, pg_catalog.jsonb_build_object('debut', v.debut, 'fin', v.debut + v.duree, 'eleves', pg_catalog.jsonb_build_array(private.pla_eleve_json(p_eleve, false)), 'nouveau', true)) y),
           -- La derniere heure declaree d'affilee apres l'eleve ; rien si elle finit avec lui, ou si un cours suit.
           'libre_jusqua', CASE WHEN NOT EXISTS (SELECT 1 FROM cours c WHERE c.jour = v.jour AND c.debut > v.debut) THEN (
              SELECT nullif(pg_catalog.min(f.debut + 60), NULL) FROM libre f WHERE f.jour = v.jour AND f.debut + 60 > v.debut + v.duree
                 AND NOT EXISTS (SELECT 1 FROM libre s WHERE s.jour = v.jour AND s.debut = f.debut + 60)
                 AND NOT EXISTS (SELECT 1 FROM pg_catalog.generate_series(v.debut, f.debut, 15) q(k)
                                  WHERE NOT EXISTS (SELECT 1 FROM libre z WHERE z.jour = v.jour AND q.k >= z.debut AND q.k < z.debut + 60))) END) ORDER BY v.n)
    FROM voulu v $$;

-- Une ligne d'enseignant pour la direction. Les heures voisines sont dites a l'heure de l'academie, celle de ses ecrans.
CREATE OR REPLACE FUNCTION private.pla_candidat_json(c record, p_eleve uuid, p_v jsonb)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $$
DECLARE v_h jsonb := private.pla_ailleurs(p_v -> 'creneaux', p_v ->> 'fuseau', private.fuseau_academie()); v_av jsonb := v_h -> (c.avant_n - 1); v_ap jsonb := v_h -> (c.apres_n - 1); v_r record;
BEGIN
  SELECT x.raison, x.mot, x.close_le INTO v_r FROM private.propositions_placement x
   WHERE x.eleve_id = p_eleve AND x.enseignant_id = c.enseignant AND x.etat = 'refusee' AND x.voeu -> 'creneaux' = p_v -> 'creneaux' ORDER BY x.close_le DESC LIMIT 1;
  RETURN private.pla_enseignant_json(c.enseignant) || pg_catalog.jsonb_build_object('etat', c.etat, 'langue', c.langue, 'seconde', c.langue IS NOT NULL AND private.pla_est_seconde(p_eleve, (p_v ->> 'classe')::uuid, c.langue), 'classes', c.classes, 'minutes', c.minutes, 'attente', c.attente,
    'longue', coalesce(c.attente > public.app_config_int('placement.attente_longue_minutes', 30), false),
    'finit_a', CASE WHEN c.avant IS NOT NULL THEN pg_catalog.mod((v_av ->> 'heure')::integer * 60 + (v_av ->> 'minute')::integer - c.avant + 2880, 1440) END,
    'commence_a', CASE WHEN c.apres IS NOT NULL THEN pg_catalog.mod((v_ap ->> 'heure')::integer * 60 + (v_ap ->> 'minute')::integer + (v_ap ->> 'duree')::integer + c.apres, 1440) END,
    'avant', c.avant, 'apres', c.apres, 'refus', CASE WHEN v_r.raison IS NOT NULL THEN pg_catalog.jsonb_build_object('raison', v_r.raison, 'mot', v_r.mot, 'le', v_r.close_le) END);
END $$;

-- La classe qui attend son enseignant, et ses eleves ; NULL pour un eleve seul.
CREATE OR REPLACE FUNCTION private.pla_classe_json(p_v jsonb)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT pg_catalog.jsonb_build_object('id', g.id, 'libelle', g.libelle, 'eleves', (SELECT pg_catalog.jsonb_agg(private.pla_eleve_json(m.student_id, true) ORDER BY m.joined_at)
           FROM public.groupe_membres m WHERE m.groupe_id = g.id AND m.left_at IS NULL))
    FROM public.groupes g WHERE g.id = (p_v ->> 'classe')::uuid $$;

-- Ce qui empechera tout placement, quel que soit l'enseignant : a dire avant le bouton (memes regles que ge_placement_refus).
CREATE OR REPLACE FUNCTION private.pla_empechement(p_eleve uuid)
RETURNS text LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT CASE WHEN p.gender IS NULL THEN 'genre_eleve_inconnu'
              WHEN s.student_type = 'minor' AND private.photo_eleve_cle(s.avatar_storage_key, p.photo_storage_key) IS NULL
               AND coalesce((SELECT (c.value #>> '{}')::boolean FROM public.app_config c WHERE c.key = 'placement.photo_enfant_obligatoire'), true) THEN 'photo_manquante' END
    FROM public.profiles p JOIN public.student_profiles s ON s.profile_id = p.id WHERE p.id = p_eleve $$;

CREATE OR REPLACE FUNCTION private.pla_voeu_json(p_v jsonb)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$ SELECT p_v || pg_catalog.jsonb_build_object('academie', CASE WHEN p_v -> 'creneaux' <> 'null'::jsonb THEN private.pla_ailleurs(p_v -> 'creneaux', p_v ->> 'fuseau', private.fuseau_academie()) END,
  'fuseau_academie', private.fuseau_academie()) $$;

CREATE OR REPLACE FUNCTION private.pla_proposition_json(p_id uuid)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$ SELECT pg_catalog.jsonb_build_object('id', x.id, 'enseignant', private.pla_enseignant_json(x.enseignant_id), 'etat', x.etat, 'le', x.proposee_le, 'automatique', x.proposee_par IS NULL, 'raison', x.raison, 'mot', x.mot,
        'voeu', private.pla_voeu_json(x.voeu), 'perimee', (x.demande_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.demandes_horaires_famille d WHERE d.id = x.demande_id AND d.etat = 'envoyee')))
   FROM private.propositions_placement x WHERE x.id = p_id $$;

-- Les classes ouvertes ou l'eleve peut entrer, meme encore sans enseignant : celle que sa famille a choisie, puis l'ordre du moteur
-- (private.moteur_classer et ses reglages moteur.classes.* : age, niveau, genre, langue, heures, places). La porte reste celle de
-- tout placement. Un cours individuel ne se partage pas.
CREATE OR REPLACE FUNCTION private.pla_classes(p_eleve uuid, p_v jsonb, p_taille integer DEFAULT 6)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' SET jit = 'off'
AS $$
BEGIN
  IF p_v ->> 'format' = 'individuel' OR p_v ->> 'classe' IS NOT NULL THEN RETURN '[]'::jsonb; END IF;
  RETURN (WITH l AS MATERIALIZED (
    SELECT (o.l ->> 'classe_id')::uuid AS id, o.l, o.n,
           EXISTS (SELECT 1 FROM public.demandes_horaires_famille d WHERE d.id = (p_v ->> 'demande')::uuid AND d.groupe_souhaite_id = (o.l ->> 'classe_id')::uuid) AS choisie
      FROM pg_catalog.jsonb_array_elements(private.moteur_classer(p_eleve, NULL, 'placement', CASE WHEN p_v -> 'creneaux' = 'null'::jsonb THEN '{}'::jsonb
             ELSE pg_catalog.jsonb_build_object('voeu', pg_catalog.jsonb_build_object('creneaux', p_v -> 'creneaux', 'fuseau', p_v ->> 'fuseau')) END) -> 'ordre') WITH ORDINALITY o(l, n)
     WHERE o.l ->> '_sorte' = 'classe' AND pg_catalog.jsonb_array_length(o.l -> 'blocages') = 0
       -- Dans l'une de ses langues ; jamais dans une langue qu'il n'a pas.
       AND (o.l -> 'classe' ->> 'langue_code' IS NULL OR (p_v -> 'langues') ? (o.l -> 'classe' ->> 'langue_code'))
  ), ok AS (
    SELECT q.* FROM (SELECT l.* FROM l JOIN public.groupes g ON g.id = l.id AND g.format = 'groupe' ORDER BY l.choisie DESC, l.n LIMIT 40) q
     WHERE pg_catalog.cardinality(private.ge_placement_refus(p_eleve, q.id)) = 0 ORDER BY q.choisie DESC, q.n LIMIT p_taille
  )
  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('id', g.id, 'libelle', g.libelle, 'places', o.l -> 'classe' -> 'places', 'choisie', o.choisie,
           'conseillee', coalesce((o.l ->> '_eligible')::boolean, false),
           'reserves', (SELECT coalesce(pg_catalog.jsonb_agg(r.x -> 'code'), '[]'::jsonb) FROM pg_catalog.jsonb_array_elements(o.l -> 'reserves') r(x) WHERE r.x ->> 'code' <> 'LANGUE_DE_SECOURS'),
           'langue', g.langue_code, 'seconde', g.langue_code IS NOT NULL AND private.pla_est_seconde(p_eleve, NULL, g.langue_code),
           'enseignant', CASE WHEN g.teacher_id IS NOT NULL THEN private.pla_enseignant_json(g.teacher_id) END,
           'eleves', (SELECT coalesce(pg_catalog.jsonb_agg(private.pla_eleve_json(m.student_id, true) ORDER BY m.joined_at), '[]'::jsonb) FROM public.groupe_membres m WHERE m.groupe_id = g.id AND m.left_at IS NULL),
           'academie', (SELECT private.pla_ailleurs(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('jour', c.jour, 'heure', c.heure, 'minute', c.minute, 'duree', c.duree)
                          ORDER BY c.jour, c.heure), g.timezone_iana, private.fuseau_academie()) FROM app_private.creneaux_de_classe_minutes(g.id) c)) ORDER BY o.choisie DESC, o.n), '[]'::jsonb)
    FROM ok o JOIN public.groupes g ON g.id = o.id);
END $$;

-- 1. Qui attend : les eleves acceptes sans classe, et les classes sans enseignant (une ligne par classe, ouverte par son premier
-- eleve). Ceux qui ont dit leurs heures d'abord, du plus ancien au plus recent. Avec p_enseignants a faux, la liste vient seule, tout
-- de suite ; l'ecran demande ensuite, page par page, l'enseignant qui convient.
CREATE OR REPLACE FUNCTION public.eleves_a_placer(p_depuis integer DEFAULT 0, p_taille integer DEFAULT 12, p_enseignants boolean DEFAULT true)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' SET jit = 'off'
AS $$
DECLARE v_depuis integer := greatest(coalesce(p_depuis, 0), 0); v_taille integer := least(greatest(coalesce(p_taille, 12), 1), 30);
BEGIN
  PERFORM private.exiger_capacite('classes.placer');
  RETURN (WITH attend AS MATERIALIZED (
    SELECT f.eleve_id, d.created_at AS le, d.id IS NULL AS sans_heure, NULL::uuid AS classe
      FROM private.ge_eleves_phases((pg_catalog.now() AT TIME ZONE private.fuseau_academie())::date) f
      LEFT JOIN public.demandes_horaires_famille d ON d.eleve_id = f.eleve_id AND d.etat = 'envoyee'
     WHERE f.phase = 'accepte_sans_classe'
    UNION ALL
    SELECT m.student_id, g.created_at, false, g.id
      FROM public.groupes g
      CROSS JOIN LATERAL (SELECT x.student_id FROM public.groupe_membres x WHERE x.groupe_id = g.id AND x.left_at IS NULL ORDER BY x.joined_at, x.student_id LIMIT 1) m
     WHERE g.ended_at IS NULL AND g.teacher_id IS NULL
  ), file AS MATERIALIZED (
    SELECT a.eleve_id, a.le, a.classe, pr.id AS proposition, pg_catalog.count(*) OVER () AS total,
           pg_catalog.row_number() OVER (ORDER BY (pr.id IS NOT NULL), a.sans_heure, a.le, a.eleve_id) AS n
      FROM attend a
      LEFT JOIN private.propositions_placement pr ON pr.etat = 'en_attente' AND CASE WHEN a.classe IS NULL THEN pr.eleve_id = a.eleve_id ELSE pr.voeu ->> 'classe' = a.classe::text END
  ), page AS MATERIALIZED (
    SELECT x.*, private.pla_voeu(x.eleve_id) AS v FROM file x WHERE x.n > v_depuis ORDER BY x.n LIMIT v_taille
  )
  SELECT pg_catalog.jsonb_build_object('total', coalesce((SELECT pg_catalog.max(f.total) FROM file f), 0),
    'suite', CASE WHEN (SELECT pg_catalog.max(f.total) FROM file f) > v_depuis + v_taille THEN v_depuis + v_taille END,
    'cherche', p_enseignants, 'plafond', app_private.classes_max_par_enseignant(),
    'eleves', coalesce((SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('eleve', private.pla_eleve_json(p.eleve_id, true), 'demande_le', p.le,
      'classe', private.pla_classe_json(p.v), 'voeu', private.pla_voeu_json(p.v), 'empechement', CASE WHEN p.classe IS NULL THEN private.pla_empechement(p.eleve_id) END,
      'proposition', CASE WHEN p.proposition IS NOT NULL THEN private.pla_proposition_json(p.proposition) END,
      'sans_langue', p_enseignants AND p.proposition IS NULL AND p.v ->> 'code' IS NULL AND p.v -> 'creneaux' <> 'null'::jsonb AND NOT EXISTS (SELECT 1 FROM private.pla_candidats(p.eleve_id, p.v)),
      -- D'abord une classe qui existe et qui lui convient : celle que sa famille a choisie, ou celle que le moteur conseille.
      'classe_proposee', CASE WHEN p_enseignants AND p.proposition IS NULL AND p.classe IS NULL AND p.v -> 'creneaux' <> 'null'::jsonb THEN (
         SELECT c.x FROM pg_catalog.jsonb_array_elements(private.pla_classes(p.eleve_id, p.v)) WITH ORDINALITY c(x, n)
          WHERE (c.x ->> 'choisie')::boolean OR (c.x ->> 'conseillee')::boolean ORDER BY c.n LIMIT 1) END,
      'enseignant', CASE WHEN p_enseignants AND p.proposition IS NULL AND p.v -> 'creneaux' <> 'null'::jsonb THEN (
         SELECT private.pla_candidat_json(c, p.eleve_id, p.v) FROM private.pla_candidats(p.eleve_id, p.v) c
          WHERE c.etat IN ('libre', 'non_declare') AND NOT EXISTS (SELECT 1 FROM private.propositions_placement r WHERE r.eleve_id = p.eleve_id
                  AND r.enseignant_id = c.enseignant AND r.etat IN ('refusee', 'expiree') AND r.voeu -> 'creneaux' = p.v -> 'creneaux')
          ORDER BY c.rang LIMIT 1) END) ORDER BY p.n) FROM page p), '[]'::jsonb)));
END $$;

-- 2. Pour un eleve : ses heures (ou d'autres, convenues), et les enseignants qui pourraient convenir.
CREATE OR REPLACE FUNCTION public.enseignants_pour_eleve(p_eleve uuid, p_creneaux jsonb DEFAULT NULL, p_fuseau text DEFAULT NULL, p_taille integer DEFAULT 12)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' SET jit = 'off'
AS $$
DECLARE v jsonb; v_taille integer := least(greatest(coalesce(p_taille, 12), 1), 40); v_phase text;
BEGIN
  PERFORM private.exiger_capacite('classes.placer');
  -- Une notification ou un courriel porte l'identifiant d'une demande : elle ouvre son eleve.
  SELECT d.eleve_id INTO p_eleve FROM public.demandes_horaires_famille d WHERE d.id = p_eleve
  UNION ALL SELECT p_eleve WHERE NOT EXISTS (SELECT 1 FROM public.demandes_horaires_famille d WHERE d.id = p_eleve);
  v := private.pla_voeu(p_eleve, p_creneaux, p_fuseau);
  IF v ->> 'code' = 'introuvable' THEN RETURN pg_catalog.jsonb_build_object('code', 'introuvable'); END IF;
  SELECT CASE WHEN NOT private.ge_est_officiel(p_eleve) THEN 'eleve_non_officiel'
              WHEN v ->> 'classe' IS NULL AND EXISTS (SELECT 1 FROM public.groupe_membres m WHERE m.student_id = p_eleve AND m.left_at IS NULL) THEN 'deja_en_classe' END INTO v_phase;
  RETURN pg_catalog.jsonb_build_object('code', coalesce(v_phase, v ->> 'code'), 'eleve', private.pla_eleve_json(p_eleve, true), 'voeu', private.pla_voeu_json(v), 'empechement', private.pla_empechement(p_eleve),
    'proposition', (SELECT private.pla_proposition_json(x.id) FROM private.propositions_placement x
       WHERE x.etat = 'en_attente' AND (x.eleve_id = p_eleve OR x.voeu ->> 'classe' = v ->> 'classe') LIMIT 1),
    'classe', private.pla_classe_json(v), 'plafond', app_private.classes_max_par_enseignant(),
    'classes', CASE WHEN v_phase IS NULL AND v ->> 'classe' IS NULL THEN private.pla_classes(p_eleve, v) ELSE '[]'::jsonb END,
    'total', CASE WHEN v -> 'creneaux' <> 'null'::jsonb THEN (SELECT pg_catalog.count(*) FROM private.pla_candidats(p_eleve, v)) ELSE 0 END,
    'enseignants', CASE WHEN v -> 'creneaux' <> 'null'::jsonb THEN coalesce((
      SELECT pg_catalog.jsonb_agg(private.pla_candidat_json(c, p_eleve, v) || pg_catalog.jsonb_build_object('autre_heure', h.a) ORDER BY c.rang)
        FROM (SELECT * FROM private.pla_candidats(p_eleve, v) q ORDER BY q.rang LIMIT v_taille) c
        LEFT JOIN LATERAL (SELECT (SELECT pg_catalog.jsonb_build_object('creneaux', s.cr, 'academie', private.pla_ailleurs(s.cr, v ->> 'fuseau', private.fuseau_academie()))
              FROM (SELECT (SELECT pg_catalog.jsonb_agg(x || pg_catalog.jsonb_build_object('heure', (((x ->> 'heure')::integer * 60 + (x ->> 'minute')::integer + o.d) / 60),
                                     'minute', pg_catalog.mod((x ->> 'heure')::integer * 60 + (x ->> 'minute')::integer + o.d, 60)))
                              FROM pg_catalog.jsonb_array_elements(v -> 'creneaux') x) AS cr
                      FROM (SELECT private.pla_autre_heure(c.enseignant, v, CASE WHEN c.etat = 'libre' THEN coalesce(c.attente, 0) END) AS d) o WHERE o.d IS NOT NULL) s) AS a
             -- Les heures d'une classe qui existe ne se deplacent pas ici.
             WHERE v ->> 'classe' IS NULL AND c.etat NOT IN ('heures_pleines', 'classes_pleines')) h ON true), '[]'::jsonb) ELSE '[]'::jsonb END);
END $$;

-- 3. La journee d'un enseignant, avec cet eleve.
CREATE OR REPLACE FUNCTION public.journee_enseignant_avec_eleve(p_enseignant uuid, p_eleve uuid, p_creneaux jsonb DEFAULT NULL, p_fuseau text DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $$
DECLARE v jsonb;
BEGIN
  PERFORM private.exiger_capacite('classes.placer');
  v := private.pla_voeu(p_eleve, p_creneaux, p_fuseau);
  IF v -> 'creneaux' IS NULL OR v -> 'creneaux' = 'null'::jsonb OR NOT EXISTS (SELECT 1 FROM public.teacher_profiles t WHERE t.profile_id = p_enseignant) THEN
    RETURN pg_catalog.jsonb_build_object('code', coalesce(v ->> 'code', 'introuvable'));
  END IF;
  RETURN pg_catalog.jsonb_build_object('enseignant', private.pla_enseignant_json(p_enseignant), 'fuseau', private.fuseau_academie(),
    'jours', private.pla_journee(p_enseignant, v, p_eleve, private.fuseau_academie()));
END $$;

-- 4. L'enseignant : les eleves qu'on lui propose. Un eleve place ou une demande changee n'y est plus.
CREATE OR REPLACE FUNCTION public.mes_eleves_proposes()
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $$
DECLARE v_moi uuid := auth.uid(); v_fz text;
BEGIN
  IF v_moi IS NULL OR NOT coalesce(public.app_role()::text = 'teacher' AND public.app_account_valid(), false) THEN
    RAISE EXCEPTION 'reserve a l''enseignant' USING ERRCODE = '42501';
  END IF;
  SELECT coalesce(t.timezone_iana, private.fuseau_academie()) INTO v_fz FROM public.teacher_profiles t WHERE t.profile_id = v_moi;
  RETURN coalesce((SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('id', x.id, 'le', x.proposee_le,
      'eleve', private.pla_eleve_json(x.eleve_id, false) || pg_catalog.jsonb_build_object('niveau', x.voeu ->> 'niveau'),
      'eleves', CASE WHEN x.voeu ->> 'classe' IS NULL THEN '[]'::jsonb ELSE (SELECT pg_catalog.jsonb_agg(private.pla_eleve_json(m.student_id, false) ORDER BY m.joined_at)
        FROM public.groupe_membres m WHERE m.groupe_id = (x.voeu ->> 'classe')::uuid AND m.left_at IS NULL) END, 'format', x.voeu ->> 'format',
      'langue', x.voeu ->> 'langue', 'seconde', coalesce((x.voeu ->> 'seconde')::boolean, false),
      'fuseau_eleve', x.voeu ->> 'fuseau', 'chez_lui', x.voeu -> 'creneaux', 'fuseau', v_fz, 'chez_vous', private.pla_ailleurs(x.voeu -> 'creneaux', x.voeu ->> 'fuseau', v_fz),
      'jours', private.pla_journee(v_moi, x.voeu, x.eleve_id, v_fz)) ORDER BY x.proposee_le)
    FROM private.propositions_placement x
   WHERE x.enseignant_id = v_moi AND x.etat = 'en_attente'
     AND (x.demande_id IS NULL OR EXISTS (SELECT 1 FROM public.demandes_horaires_famille d WHERE d.id = x.demande_id AND d.etat = 'envoyee'))
     AND CASE WHEN x.voeu ->> 'classe' IS NULL THEN NOT EXISTS (SELECT 1 FROM public.groupe_membres m WHERE m.student_id = x.eleve_id AND m.left_at IS NULL)
              ELSE EXISTS (SELECT 1 FROM public.groupes g WHERE g.id = (x.voeu ->> 'classe')::uuid AND g.ended_at IS NULL AND g.teacher_id IS NULL) END), '[]'::jsonb);
END $$;

-- 5. La famille (ou l'eleve lui-meme) : son enseignant, le premier cours, la semaine chez elle et chez lui. Aucun montant ici.
CREATE OR REPLACE FUNCTION public.enseignant_de_mon_eleve(p_eleve uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $$
DECLARE v_moi uuid := auth.uid(); v_g public.groupes%ROWTYPE; v_fz text; v_e jsonb; v_c jsonb;
BEGIN
  IF v_moi IS NULL OR NOT coalesce(public.app_account_valid(), false) OR NOT (v_moi = p_eleve OR EXISTS (
       SELECT 1 FROM public.profiles t JOIN public.profiles e ON e.household_id = t.household_id
        WHERE t.id = v_moi AND t.role = 'guardian' AND t.deleted_at IS NULL AND e.id = p_eleve)) THEN
    RAISE EXCEPTION 'pas votre eleve' USING ERRCODE = '42501';
  END IF;
  SELECT g.* INTO v_g FROM public.groupes g JOIN public.groupe_membres m ON m.groupe_id = g.id
   WHERE m.student_id = p_eleve AND m.left_at IS NULL AND g.ended_at IS NULL AND g.teacher_id IS NOT NULL AND g.etat = 'active' ORDER BY m.joined_at DESC LIMIT 1;
  IF NOT FOUND THEN RETURN NULL; END IF;
  SELECT coalesce(h.timezone, 'Europe/Paris') INTO v_fz FROM public.profiles p LEFT JOIN public.households h ON h.id = p.household_id WHERE p.id = p_eleve;
  v_e := private.pla_enseignant_json(v_g.teacher_id);
  SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('jour', c.jour, 'heure', c.heure, 'minute', c.minute, 'duree', c.duree) ORDER BY c.jour, c.heure)
    INTO v_c FROM app_private.creneaux_de_classe_minutes(v_g.id) c;
  RETURN pg_catalog.jsonb_build_object('classe', v_g.id, 'format', v_g.format,
    'langue', v_g.langue_code, 'seconde', v_g.langue_code IS NOT NULL AND private.pla_est_seconde(p_eleve, NULL, v_g.langue_code),
    'eleve', (SELECT p.first_name FROM public.profiles p WHERE p.id = p_eleve), 'enseignant', v_e - 'nom' - 'photo', 'fuseau', v_fz,
    'premier', (SELECT pg_catalog.to_char(pg_catalog.min(s.started_at) AT TIME ZONE v_fz, 'YYYY-MM-DD"T"HH24:MI') FROM public.sessions s WHERE s.groupe_id = v_g.id AND s.deleted_at IS NULL AND s.status NOT IN ('canceled', 'canceled_late') AND s.started_at > pg_catalog.now()),
    'deja_commence', EXISTS (SELECT 1 FROM public.sessions s JOIN public.session_participants q ON q.session_id = s.id AND q.profile_id = p_eleve WHERE s.groupe_id = v_g.id AND s.deleted_at IS NULL AND s.status = 'ended'),
    'chez_vous', private.pla_ailleurs(v_c, v_g.timezone_iana, v_fz), 'chez_enseignant', private.pla_ailleurs(v_c, v_g.timezone_iana, v_e ->> 'fuseau'));
END $$;

REVOKE ALL ON FUNCTION private.pla_ecart(text, timestamptz), private.pla_minute(integer, integer, integer, integer), private.pla_ailleurs(jsonb, text, text), private.pla_occupe(uuid[]),
  private.pla_candidats(uuid, jsonb), private.pla_autre_heure(uuid, jsonb, integer), private.pla_eleve_json(uuid, boolean), private.pla_enseignant_json(uuid),
  private.pla_journee(uuid, jsonb, uuid, text), private.pla_candidat_json(record, uuid, jsonb), private.pla_voeu_json(jsonb), private.pla_proposition_json(uuid), private.pla_classes(uuid, jsonb, integer), private.pla_empechement(uuid), private.pla_classe_json(jsonb) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.eleves_a_placer(integer, integer, boolean), public.enseignants_pour_eleve(uuid, jsonb, text, integer),
  public.journee_enseignant_avec_eleve(uuid, uuid, jsonb, text), public.mes_eleves_proposes(), public.enseignant_de_mon_eleve(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.eleves_a_placer(integer, integer, boolean), public.enseignants_pour_eleve(uuid, jsonb, text, integer),
  public.journee_enseignant_avec_eleve(uuid, uuid, jsonb, text), public.mes_eleves_proposes(), public.enseignant_de_mon_eleve(uuid) TO authenticated;
