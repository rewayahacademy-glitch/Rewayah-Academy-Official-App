-- CY-S2 (2/3, 03/12/2026) : la minute d'un creneau propose, les alertes regroupees, "Creer la classe" seulement pour
-- un creneau qui a assez de demandes de plusieurs familles.
-- Source : docs/current/RESTE-A-FAIRE-2026-12-01.md, paragraphe 1, points 2, 5 et 6.
--
-- Retouches PAR ANCRAGE seulement (chaque ancre comptee, trouvee le nombre de fois attendu, sinon arret), sur la
-- definition lue (memes attributs, memes droits, memes commentaires) :
--   1. public.contre_proposer : p_creneau accepte "minute" (0, 15, 30 ou 45 ; absente = 0 ; toute autre valeur :
--      creneaux_invalides). Meme signature, aucun appelant casse. Les enseignants sont comptes sur toutes les heures
--      touchees par la seance (duree + minute : 21:30 pour 60 minutes couvre 21 h et 22 h) ; les places, sur le jeton du
--      creneau decale de la minute ; "meme creneau" compare aussi les minutes. La proposition d'une cellule porte
--      "minute" et "minutes_locales" (une par jour). Une proposition de classe garde les heures de la classe.
--   2. public.repondre_contre_proposition : l'acceptation recopie les minutes dans minutes_locales (NULL si toutes a 0) ;
--      la reponse va a la direction dans UNE notification regroupee creneaux_reponse_famille (acceptees, refusees, nb).
--   3. private.push1_depuis_demande_horaire : creneaux_demande_annulee regroupee de meme (seule la ligne CY-S1 change).
--   4. private.cy_tache_horaire : UNE notification creneaux_demande_attend "N demandes attendent depuis plus de X
--      heures" (plus une par demande, constat du 01/12 : 5 notifications separees). Le resume du matin ne change pas.
--   5. private.cy_vivantes et private.cy_cle_demande : le jeton suit la minute (private.cy_decaler) ; une demande a la
--      minute n'a pas de cle de regroupement (voir 20261210210000, lecteurs qui ignorent la minute). Performance : le
--      calcul du moteur de cy_vivantes est materialise (un appel de moteur_plat par demande au lieu de trois).
--   6. public.demandes_creneaux_direction : la minute dans creneau_famille et creneau_paris ; familles_meme_creneau,
--      compte parmi les seules demandes vivantes de meme public, langue, genre et cohorte qu'une ligne de la page ;
--      le geste creer_classe_depuis_demandes n'est propose que si le creneau a au moins le seuil de demandes ET au moins
--      deux familles (jamais pour une famille seule ; avant : propose sur toute demande vivante).
--   7. public.demandes_par_creneau_direction : familles et creer_possible par creneau.
-- Le serveur de creer_classe_depuis_demandes n'est pas touche (lecture seule pour ce lot) : il ne refuse pas encore une
-- famille seule ; seules les lectures cessent de proposer le geste.
--
-- Preflight : md5(prosrc) relus sur une base rejouee (stub_auth puis toutes les migrations de main au 03/12) ; arret si
-- l'un differe. MOTS D'EFFACEMENT : 0. Sans BEGIN ni COMMIT de premier niveau. Aucun caractere non ASCII dans le code
-- executable.

DO $preflight$
DECLARE
  v_ligne record;
BEGIN
  IF pg_catalog.to_regprocedure('private.cy_notifier_groupe(text,uuid,jsonb,jsonb)') IS NULL
     OR pg_catalog.to_regprocedure('private.cy_decaler(integer[],integer[])') IS NULL
     OR pg_catalog.to_regclass('private.cy_attentes_signalees') IS NULL THEN
    RAISE EXCEPTION 'CY-S2 : installer d''abord 20261210210000';
  END IF;
  FOR v_ligne IN
    SELECT * FROM (VALUES
      ('public.contre_proposer(uuid,jsonb,text,uuid,integer)', '99d617bc5b1214522049994904221a09'),
      ('public.repondre_contre_proposition(uuid,boolean,uuid)', '6b6c4b750dcd1f158caf3e5d12fd11ba'),
      ('private.push1_depuis_demande_horaire()', '1e9cc34c7998a6c62359cf9e353a5422'),
      ('private.cy_tache_horaire()', 'f2325f914c0b1529d7fdd1c345d47109'),
      ('private.cy_vivantes(text,text,text,text)', '36e80e650eb37c2cd6da48dc8b62c7f4'),
      ('private.cy_cle_demande(uuid)', '8213b84d67c2aad26bb6755712fd80fc'),
      ('public.demandes_creneaux_direction(text,text,integer)', 'e212dbbaf649c8a425f5b0313d52b2c8'),
      ('public.demandes_par_creneau_direction(text,integer)', 'bf04765ab1383190426ef54aa55cda5b')
    ) AS t(signature, empreinte)
  LOOP
    IF pg_catalog.to_regprocedure(v_ligne.signature) IS NULL THEN
      RAISE EXCEPTION 'CY-S2 : % est absente', v_ligne.signature;
    END IF;
    IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p
         WHERE p.oid = pg_catalog.to_regprocedure(v_ligne.signature))
       IS DISTINCT FROM v_ligne.empreinte THEN
      RAISE EXCEPTION 'CY-S2 : % n''est plus celle relue (md5 %), relire avant d''installer', v_ligne.signature, v_ligne.empreinte;
    END IF;
  END LOOP;
END
$preflight$;

CREATE OR REPLACE FUNCTION pg_temp.cy_s2_remplacer(p_def text, p_avant text, p_apres text, p_nom text)
RETURNS text
LANGUAGE plpgsql
AS $f$
DECLARE
  v_n integer := (pg_catalog.length(p_def) - pg_catalog.length(pg_catalog.replace(p_def, p_avant, '')))
                 / pg_catalog.length(p_avant);
BEGIN
  IF v_n <> 1 THEN
    RAISE EXCEPTION 'CY-S2 : ancre % trouvee % fois (une attendue)', p_nom, v_n;
  END IF;
  RETURN pg_catalog.replace(p_def, p_avant, p_apres);
END;
$f$;

-- ---------------------------------------------------------------------------
-- 1. contre_proposer : la minute
-- ---------------------------------------------------------------------------
DO $contre_proposer$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef('public.contre_proposer(uuid,jsonb,text,uuid,integer)'::pg_catalog.regprocedure);
BEGIN
  v_def := pg_temp.cy_s2_remplacer(v_def,
    $a$  v_heure integer;$a$,
    $a$  v_heure integer;
  v_minute integer := 0;$a$, 'cp-declare');
  v_def := pg_temp.cy_s2_remplacer(v_def,
    $a$OR (p_creneau ->> 'heure')::integer > 23 THEN$a$,
    $a$OR (p_creneau ->> 'heure')::integer > 23
       OR ((p_creneau ->> 'minute') IS NOT NULL AND (p_creneau ->> 'minute') !~ '^(0|15|30|45)$') THEN$a$, 'cp-valider');
  v_def := pg_temp.cy_s2_remplacer(v_def,
    $a$v_heure := (p_creneau ->> 'heure')::integer;$a$,
    $a$v_heure := (p_creneau ->> 'heure')::integer;
    -- CY-S2 : la minute (pas de 15), 0 par defaut.
    v_minute := coalesce((p_creneau ->> 'minute')::integer, 0);$a$, 'cp-minute');
  v_def := pg_temp.cy_s2_remplacer(v_def,
    $a$AND pg_catalog.array_fill(v_heure, ARRAY[v_k]) = v_d.heures_locales::integer[] THEN$a$,
    $a$AND pg_catalog.array_fill(v_heure, ARRAY[v_k]) = v_d.heures_locales::integer[]
       AND pg_catalog.array_fill(v_minute, ARRAY[v_k])
           = coalesce(v_d.minutes_locales::integer[], pg_catalog.array_fill(0, ARRAY[v_k])) THEN$a$, 'cp-identique');
  v_def := pg_temp.cy_s2_remplacer(v_def,
    $a$'duree', app_private.duree_seance_minutes(NULL, v_d.type_public), 'fuseau', v_fz))$a$,
    $a$'duree', app_private.duree_seance_minutes(NULL, v_d.type_public) + v_minute, 'fuseau', v_fz))$a$, 'cp-duree');
  v_def := pg_temp.cy_s2_remplacer(v_def,
    $a$private.moteur_signature($a$,
    $a$private.moteur_signature(private.cy_decaler($a$, 'cp-jeton-1');
  v_def := pg_temp.cy_s2_remplacer(v_def,
    $a$pg_catalog.array_fill(v_fz, ARRAY[v_k]))));$a$,
    $a$pg_catalog.array_fill(v_fz, ARRAY[v_k])), pg_catalog.array_fill(v_minute, ARRAY[v_k]))));$a$, 'cp-jeton-2');
  v_def := pg_temp.cy_s2_remplacer(v_def,
    $a$'heures_locales', pg_catalog.to_jsonb(pg_catalog.array_fill(v_heure, ARRAY[v_k])), 'fuseau', v_fz,$a$,
    $a$'heures_locales', pg_catalog.to_jsonb(pg_catalog.array_fill(v_heure, ARRAY[v_k])),
                'minute', v_minute, 'minutes_locales', pg_catalog.to_jsonb(pg_catalog.array_fill(v_minute, ARRAY[v_k])),
                'fuseau', v_fz,$a$, 'cp-proposition');
  EXECUTE v_def;
END
$contre_proposer$;

-- ---------------------------------------------------------------------------
-- 2. repondre_contre_proposition : la minute gardee, la reponse regroupee
-- ---------------------------------------------------------------------------
DO $repondre$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef('public.repondre_contre_proposition(uuid,boolean,uuid)'::pg_catalog.regprocedure);
BEGIN
  v_def := pg_temp.cy_s2_remplacer(v_def,
    $a$fuseau_iana = v_cp ->> 'fuseau',$a$,
    $a$fuseau_iana = v_cp ->> 'fuseau',
           -- CY-S2 : la minute du creneau propose (NULL quand toutes valent 0).
           minutes_locales = CASE WHEN pg_catalog.jsonb_typeof(v_cp -> 'minutes_locales') = 'array'
                                       AND EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements_text(v_cp -> 'minutes_locales') z
                                                    WHERE z <> '0')
                                  THEN ARRAY(SELECT z.v::smallint
                                               FROM pg_catalog.jsonb_array_elements_text(v_cp -> 'minutes_locales')
                                                    WITH ORDINALITY z(v, o) ORDER BY z.o) END,$a$, 'rep-minutes');
  v_def := pg_temp.cy_s2_remplacer(v_def,
    $a$  PERFORM private.cy_notifier_direction('creneaux_reponse_famille',
    pg_catalog.jsonb_build_object('demande_id', p_demande, 'reponse', v_rep),
    'cy_rep:' || p_demande::text || ':' || pg_catalog.gen_random_uuid()::text);$a$,
    $a$  -- CY-S2 : une notification regroupee par membre de la direction (acceptees, refusees), plus une par reponse.
  PERFORM private.cy_notifier_groupe('creneaux_reponse_famille', p_demande,
    pg_catalog.jsonb_build_object(CASE WHEN p_accepte THEN 'acceptees' ELSE 'refusees' END, 1),
    pg_catalog.jsonb_build_object('reponse', v_rep));$a$, 'rep-notification');
  EXECUTE v_def;
END
$repondre$;

-- ---------------------------------------------------------------------------
-- 3. Le declencheur des demandes : l'annulation regroupee
-- ---------------------------------------------------------------------------
DO $annulee$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef('private.push1_depuis_demande_horaire()'::pg_catalog.regprocedure);
BEGIN
  v_def := pg_temp.cy_s2_remplacer(v_def,
    $a$        PERFORM private.cy_notifier_direction('creneaux_demande_annulee',
          pg_catalog.jsonb_build_object('demande_id', NEW.id), 'cy_annulee:' || NEW.id::text);$a$,
    $a$        -- CY-S2 : une notification regroupee, plus une par demande retiree.
        PERFORM private.cy_notifier_groupe('creneaux_demande_annulee', NEW.id, NULL, NULL);$a$, 'annulee');
  EXECUTE v_def;
END
$annulee$;

-- ---------------------------------------------------------------------------
-- 4. La tache horaire : une seule alerte "N demandes attendent"
-- ---------------------------------------------------------------------------
DO $tache$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef('private.cy_tache_horaire()'::pg_catalog.regprocedure);
BEGIN
  v_def := pg_temp.cy_s2_remplacer(v_def,
    $a$  v_res jsonb;$a$,
    $a$  v_res jsonb;
  v_total integer;
  v_nouvelles integer;
  v_premiere uuid;
  v_plus_ancienne timestamptz;$a$, 'tache-declare');
  v_def := pg_temp.cy_s2_remplacer(v_def,
    $a$  FOR r IN
    SELECT b.id, b.origine, b.cree_le FROM private.cy_base() b
     WHERE b.etat_cy = 'a_traiter' AND b.cree_le < pg_catalog.now() - pg_catalog.make_interval(hours => v_alerte)
       AND NOT EXISTS (SELECT 1 FROM public.notifications n
                        WHERE n.evenement = 'creneaux_demande_attend' AND n.params ->> 'source_id' = 'cy_attente:' || b.id::text)
     ORDER BY b.cree_le, b.id
  LOOP
    v_n := v_n + private.cy_notifier_direction('creneaux_demande_attend',
             pg_catalog.jsonb_build_object('demande_id', r.id, 'origine', r.origine,
               'heures', (extract(epoch FROM (pg_catalog.now() - r.cree_le)) / 3600)::integer),
             'cy_attente:' || r.id::text);
  END LOOP;$a$,
    $a$  -- CY-S2 (03/12/2026) : UNE notification regroupee "N demandes attendent depuis plus de X heures", plus une par
  -- demande. Une demande n'y est comptee comme nouvelle qu'une fois (private.cy_attentes_signalees ; une alerte unitaire
  -- de CY-S1, source cy_attente:<id>, vaut signalement). Sans nouvelle demande en retard, le nombre d'une alerte encore
  -- non lue suit la realite (0 quand toutes ont ete prises en charge), sans remonter en tete ni renvoyer de push.
  SELECT pg_catalog.count(*)::integer, pg_catalog.min(b.cree_le),
         (pg_catalog.array_agg(b.id ORDER BY b.cree_le, b.id))[1]
    INTO v_total, v_plus_ancienne, v_premiere
    FROM private.cy_base() b
   WHERE b.etat_cy = 'a_traiter' AND b.cree_le < pg_catalog.now() - pg_catalog.make_interval(hours => v_alerte);
  WITH nouvelles AS (
    INSERT INTO private.cy_attentes_signalees (demande_id, origine)
    SELECT b.id, b.origine FROM private.cy_base() b
     WHERE b.etat_cy = 'a_traiter' AND b.cree_le < pg_catalog.now() - pg_catalog.make_interval(hours => v_alerte)
       AND NOT EXISTS (SELECT 1 FROM private.cy_attentes_signalees s WHERE s.demande_id = b.id)
       AND NOT EXISTS (SELECT 1 FROM public.notifications n
                        WHERE n.evenement = 'creneaux_demande_attend' AND n.params ->> 'source_id' = 'cy_attente:' || b.id::text)
    ON CONFLICT (demande_id) DO NOTHING
    RETURNING 1
  )
  SELECT pg_catalog.count(*)::integer INTO v_nouvelles FROM nouvelles;
  IF v_nouvelles > 0 THEN
    v_n := v_n + private.cy_notifier_groupe('creneaux_demande_attend', v_premiere, NULL,
             pg_catalog.jsonb_build_object('nb', v_total, 'heures', v_alerte, 'nouvelles', v_nouvelles,
               'plus_ancienne_le', private.cy_iso(v_plus_ancienne)));
  ELSE
    UPDATE public.notifications n
       SET params = n.params || pg_catalog.jsonb_build_object('nb', v_total,
                      'demande_id', CASE WHEN v_total = 1 THEN v_premiere END,
                      'plus_ancienne_le', private.cy_iso(v_plus_ancienne))
     WHERE n.evenement = 'creneaux_demande_attend' AND n.params ? 'groupe'
       AND n.lu_le IS NULL AND n.ecartee_le IS NULL AND n.geste_fait_le IS NULL
       AND (n.params ->> 'nb')::integer IS DISTINCT FROM v_total;
  END IF;$a$, 'tache-attente');
  EXECUTE v_def;
END
$tache$;

-- ---------------------------------------------------------------------------
-- 5. cy_vivantes et cy_cle_demande : le jeton suit la minute ; pas de cle a la minute
-- ---------------------------------------------------------------------------
DO $vivantes$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef('private.cy_vivantes(text,text,text,text)'::pg_catalog.regprocedure);
BEGIN
  v_def := pg_temp.cy_s2_remplacer(v_def,
    $a$d.jours::integer[] AS jours, d.heures_locales::integer[] AS heures, d.source,$a$,
    $a$d.jours::integer[] AS jours, d.heures_locales::integer[] AS heures,
           d.minutes_locales::integer[] AS minutes, d.source,$a$, 'viv-minutes');
  v_def := pg_temp.cy_s2_remplacer(v_def,
    $a$private.moteur_plat(l.l, d.jours, d.heures,$a$,
    $a$private.cy_decaler(private.moteur_plat(l.l, d.jours, d.heures,$a$, 'viv-plat-1');
  v_def := pg_temp.cy_s2_remplacer(v_def,
    $a$pg_catalog.array_fill(d.fuseau_iana, ARRAY[pg_catalog.cardinality(d.jours)])) END AS m$a$,
    $a$pg_catalog.array_fill(d.fuseau_iana, ARRAY[pg_catalog.cardinality(d.jours)])), d.minutes) END AS m$a$, 'viv-plat-2');
  v_def := pg_temp.cy_s2_remplacer(v_def,
    $a$private.cy_cle(dm.type_public, dm.genre, dm.langue_code, dm.cohorte, dm.m)$a$,
    $a$CASE WHEN private.cy_minutes_nulles(dm.minutes)
              THEN private.cy_cle(dm.type_public, dm.genre, dm.langue_code, dm.cohorte, dm.m) END$a$, 'viv-cle');
  -- Performance : dm est lue trois fois (m, jeton, cle) ; non materialisee, Postgres recopie le calcul du moteur a chaque
  -- reference (trois appels de private.moteur_plat par demande). Materialisee : un seul (mesure locale, 200 demandes
  -- vivantes : 113 ms -> 36 ms).
  v_def := pg_temp.cy_s2_remplacer(v_def, $a$  dm AS ($a$, $a$  dm AS MATERIALIZED ($a$, 'viv-materialise');
  EXECUTE v_def;

  v_def := pg_catalog.pg_get_functiondef('private.cy_cle_demande(uuid)'::pg_catalog.regprocedure);
  v_def := pg_temp.cy_s2_remplacer(v_def,
    $a$SELECT CASE WHEN private.moteur_fuseau_valide(d.fuseau_iana) IS NULL THEN NULL ELSE$a$,
    $a$SELECT CASE WHEN private.moteur_fuseau_valide(d.fuseau_iana) IS NULL
                   OR NOT private.cy_minutes_nulles(d.minutes_locales::integer[]) THEN NULL ELSE$a$, 'cle-demande');
  EXECUTE v_def;
END
$vivantes$;

-- ---------------------------------------------------------------------------
-- 6. demandes_creneaux_direction : minutes, familles, geste "Creer la classe"
-- ---------------------------------------------------------------------------
DO $file$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef('public.demandes_creneaux_direction(text,text,integer)'::pg_catalog.regprocedure);
BEGIN
  v_def := pg_temp.cy_s2_remplacer(v_def,
    $a$  v_suivant text;$a$,
    $a$  v_suivant text;
  v_familles jsonb;$a$, 'file-declare');
  v_def := pg_temp.cy_s2_remplacer(v_def,
    $a$  SELECT coalesce(pg_catalog.jsonb_object_agg(x.cle, x.n), '{}'::jsonb) INTO v_cles
    FROM (SELECT v.cle, pg_catalog.count(*)::integer AS n FROM private.cy_vivantes(NULL, NULL, NULL, NULL) v
           WHERE v.cle IS NOT NULL GROUP BY v.cle) x;$a$,
    $a$  -- CY-S2 : avec le nombre de familles distinctes du creneau (jamais "Creer la classe" pour une famille seule), parmi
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
           WHERE v.cle IS NOT NULL GROUP BY v.cle) x;$a$, 'file-cles');
  v_def := pg_temp.cy_s2_remplacer(v_def,
    $a$'jour', d.jours[i], 'heure', d.heures_locales[i]) ORDER BY d.jours[i], d.heures_locales[i]$a$,
    $a$'jour', d.jours[i], 'heure', d.heures_locales[i], 'minute', coalesce(d.minutes_locales[i], 0))
                                 ORDER BY d.jours[i], d.heures_locales[i]$a$, 'file-creneau-famille');
  v_def := pg_temp.cy_s2_remplacer(v_def,
    $a$private.cy_creneau_paris(d.jours::integer[], d.heures_locales::integer[], d.fuseau_iana)$a$,
    $a$private.cy_creneau_paris(d.jours::integer[], d.heures_locales::integer[], d.minutes_locales::integer[], d.fuseau_iana)$a$,
    'file-creneau-paris');
  v_def := pg_temp.cy_s2_remplacer(v_def,
    $a$'demandes_meme_creneau', CASE WHEN d.etat = 'envoyee' THEN (v_cles ->> c.cle)::integer END,$a$,
    $a$'demandes_meme_creneau', CASE WHEN d.etat = 'envoyee' THEN (v_cles ->> c.cle)::integer END,
               'familles_meme_creneau', CASE WHEN d.etat = 'envoyee' THEN (v_familles ->> c.cle)::integer END,$a$,
    'file-familles');
  v_def := pg_temp.cy_s2_remplacer(v_def,
    $a$                  ELSE pg_catalog.jsonb_build_array('prendre_en_charge', 'contre_proposer', 'fermer_demande',
                         'creer_classe_depuis_demandes')$a$,
    $a$                  ELSE pg_catalog.jsonb_build_array('prendre_en_charge', 'contre_proposer', 'fermer_demande')
                       -- CY-S2 : seulement un creneau qui a le seuil de demandes et au moins deux familles.
                       || CASE WHEN c.cle IS NOT NULL
                                    AND coalesce((v_cles ->> c.cle)::integer, 0)
                                        >= public.app_config_int('demandes_creneaux.seuil_ouverture', 2)
                                    AND coalesce((v_familles ->> c.cle)::integer, 0) >= 2
                               THEN '["creer_classe_depuis_demandes"]'::jsonb ELSE '[]'::jsonb END$a$, 'file-gestes');
  v_def := pg_temp.cy_s2_remplacer(v_def,
    $a$CASE WHEN d.etat = 'envoyee' AND private.moteur_fuseau_valide(d.fuseau_iana) IS NOT NULL$a$,
    $a$CASE WHEN d.etat = 'envoyee' AND private.moteur_fuseau_valide(d.fuseau_iana) IS NOT NULL
                                             AND private.cy_minutes_nulles(d.minutes_locales::integer[])$a$, 'file-cle');
  EXECUTE v_def;
END
$file$;

-- ---------------------------------------------------------------------------
-- 7. demandes_par_creneau_direction : familles et creer_possible
-- ---------------------------------------------------------------------------
DO $par_creneau$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef('public.demandes_par_creneau_direction(text,integer)'::pg_catalog.regprocedure);
BEGIN
  v_def := pg_temp.cy_s2_remplacer(v_def,
    $a$pg_catalog.count(*)::integer AS nb,$a$,
    $a$pg_catalog.count(*)::integer AS nb,
           pg_catalog.count(DISTINCT coalesce(p.household_id, v.eleve_id))::integer AS familles,$a$, 'pc-familles');
  v_def := pg_temp.cy_s2_remplacer(v_def,
    $a$'seuil_atteint', o.nb >= v_seuil,$a$,
    $a$'seuil_atteint', o.nb >= v_seuil,
           'familles', o.familles,
           'creer_possible', o.nb >= v_seuil AND o.familles >= 2,$a$, 'pc-creer');
  EXECUTE v_def;
END
$par_creneau$;

-- ---------------------------------------------------------------------------
-- 8. Postflight : attributs, droits, retouches prises
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_ligne record;
  v_role text;
BEGIN
  FOR v_ligne IN
    SELECT * FROM (VALUES
      ('public.contre_proposer(uuid,jsonb,text,uuid,integer)', '99d617bc5b1214522049994904221a09', 'v', 'v_minute', true),
      ('public.repondre_contre_proposition(uuid,boolean,uuid)', '6b6c4b750dcd1f158caf3e5d12fd11ba', 'v', 'cy_notifier_groupe', true),
      ('private.push1_depuis_demande_horaire()', '1e9cc34c7998a6c62359cf9e353a5422', 'v', 'cy_notifier_groupe', false),
      ('private.cy_tache_horaire()', 'f2325f914c0b1529d7fdd1c345d47109', 'v', 'cy_attentes_signalees', false),
      ('private.cy_vivantes(text,text,text,text)', '36e80e650eb37c2cd6da48dc8b62c7f4', 's', 'cy_decaler', false),
      ('private.cy_cle_demande(uuid)', '8213b84d67c2aad26bb6755712fd80fc', 's', 'cy_minutes_nulles', false),
      ('public.demandes_creneaux_direction(text,text,integer)', 'e212dbbaf649c8a425f5b0313d52b2c8', 's', 'v_familles', true),
      ('public.demandes_par_creneau_direction(text,integer)', 'bf04765ab1383190426ef54aa55cda5b', 's', 'creer_possible', true)
    ) AS t(signature, avant, volatilite, marque, client)
  LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                    WHERE p.oid = pg_catalog.to_regprocedure(v_ligne.signature)
                      AND p.provolatile = v_ligne.volatilite
                      AND p.prosecdef
                      AND p.proowner = 'postgres'::pg_catalog.regrole
                      AND p.proconfig @> ARRAY['search_path=""']
                      AND pg_catalog.md5(p.prosrc) <> v_ligne.avant
                      AND pg_catalog.strpos(p.prosrc, v_ligne.marque) > 0) THEN
      RAISE EXCEPTION 'CY-S2 : % n''a pas les attributs ou la retouche attendus', v_ligne.signature;
    END IF;
    FOREACH v_role IN ARRAY ARRAY['public', 'anon', 'service_role', 'agent_ro'] LOOP
      IF (v_role = 'public' OR EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role))
         AND pg_catalog.has_function_privilege(v_role, pg_catalog.to_regprocedure(v_ligne.signature), 'EXECUTE') THEN
        RAISE EXCEPTION 'CY-S2 : % peut executer %', v_role, v_ligne.signature;
      END IF;
    END LOOP;
    IF pg_catalog.has_function_privilege('authenticated', pg_catalog.to_regprocedure(v_ligne.signature), 'EXECUTE')
       IS DISTINCT FROM v_ligne.client THEN
      RAISE EXCEPTION 'CY-S2 : le droit d''authenticated sur % a change', v_ligne.signature;
    END IF;
  END LOOP;
  -- L'ancienne alerte par demande et l'ancienne reponse unitaire ont disparu.
  IF pg_catalog.strpos((SELECT p.prosrc FROM pg_catalog.pg_proc p
                         WHERE p.oid = 'private.cy_tache_horaire()'::pg_catalog.regprocedure), 'FOR r IN') > 0
     OR pg_catalog.strpos((SELECT p.prosrc FROM pg_catalog.pg_proc p
                            WHERE p.oid = 'public.repondre_contre_proposition(uuid,boolean,uuid)'::pg_catalog.regprocedure),
                          'cy_rep:') > 0
     OR pg_catalog.strpos((SELECT p.prosrc FROM pg_catalog.pg_proc p
                            WHERE p.oid = 'public.demandes_creneaux_direction(text,text,integer)'::pg_catalog.regprocedure),
                          '''fermer_demande'',
                         ''creer_classe_depuis_demandes'')') > 0
     OR pg_catalog.strpos((SELECT p.prosrc FROM pg_catalog.pg_proc p
                            WHERE p.oid = 'public.demandes_creneaux_direction(text,text,integer)'::pg_catalog.regprocedure),
                          'cy_vivantes(NULL, NULL, NULL, NULL)') > 0
     OR pg_catalog.strpos((SELECT p.prosrc FROM pg_catalog.pg_proc p
                            WHERE p.oid = 'private.cy_vivantes(text,text,text,text)'::pg_catalog.regprocedure),
                          'dm AS MATERIALIZED (') = 0 THEN
    RAISE EXCEPTION 'CY-S2 : une ancienne forme est restee';
  END IF;
END
$postflight$;
