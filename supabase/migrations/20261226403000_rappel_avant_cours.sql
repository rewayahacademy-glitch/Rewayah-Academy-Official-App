-- RAPPEL-COURS (02/01/2027) : un rappel avant chaque cours.
--
-- Constat du 02/01/2027 : personne n'est entre au cours de 12 h UTC, et rien n'avait rappele ce cours, ni a l'enseignant
-- ni a la famille. Le seul rappel (premier_cours_demain) ne part que la veille du tout premier cours.
--
-- La regle :
--   1. `rappel_cours.minutes_avant` minutes avant chaque cours prevu (60 ; 0 eteint), un avis par personne et par cours :
--      a la personne qui donne le cours (titulaire ou remplacant), a la famille ou a l'eleve adulte ;
--   2. rien pour un cours annule, reporte ou deja commence ; rien a l'enseignant qui a declare son absence ; rien a la
--      famille d'un eleve dont l'absence est annoncee ou dont l'acces est suspendu ;
--   3. aucun eleve ne peut venir (private.seance_sans_eleve : aucun eleve inscrit, ou acces suspendu) : l'enseignant lit
--      « vous n'avez pas a venir ». Une absence annoncee lui a deja ete dite par eleve_absent_annonce : rien de plus ;
--   4. l'heure est celle de la personne qui lit ;
--   5. une notification ; et un courriel seulement quand le telephone ne recoit pas (repli H15, ouvert ici aux familles et
--      aux eleves adultes pour ce seul avis ; un mineur ne recoit jamais de courriel).
-- Un cours deplace dans l'heure, ou un eleve qui redevient attendu, donne un nouvel avis : la cle porte l'heure et l'etat.
-- Aucune ligne effacee. Le DROP CONSTRAINT est la reecriture d'un CHECK (seule exception admise).

-- 1. L'evenement ---------------------------------------------------------------------------------------------
DO $checks$
DECLARE
  v_ev text := (SELECT pg_catalog.pg_get_constraintdef(k.oid) FROM pg_catalog.pg_constraint k
                 WHERE k.conrelid = 'public.notifications'::pg_catalog.regclass AND k.conname = 'notifications_evenement_check');
BEGIN
  IF v_ev IS NULL OR v_ev !~ '^CHECK \(.*\)$' THEN
    RAISE EXCEPTION 'RAPPEL-COURS : forme inattendue de la contrainte des evenements';
  END IF;
  IF pg_catalog.strpos(v_ev, '''rappel_cours''') = 0 THEN
    EXECUTE pg_catalog.format('ALTER TABLE public.notifications DROP CONSTRAINT notifications_evenement_check, '
      'ADD CONSTRAINT notifications_evenement_check CHECK (%s OR (evenement = %L)) NOT VALID',
      pg_catalog.substr(v_ev, 7), 'rappel_cours');
    ALTER TABLE public.notifications VALIDATE CONSTRAINT notifications_evenement_check;
  END IF;
END
$checks$;
INSERT INTO private.notification_courriel (evenement, portee, courriel) VALUES ('rappel_cours', '*', false)
ON CONFLICT (evenement, portee) DO NOTHING;
INSERT INTO private.push_evenements (evenement, categorie) VALUES ('rappel_cours', 'classes')
ON CONFLICT (evenement) DO NOTHING;
INSERT INTO public.app_config (key, value) VALUES ('rappel_cours.minutes_avant', '60'::jsonb)
ON CONFLICT (key) DO NOTHING;
UPDATE public.app_config c SET value = c.value || '["rappel_cours"]'::jsonb
 WHERE c.key = 'courriels.repli_sans_push' AND NOT c.value ? 'rappel_cours';

-- 2. Le courriel de repli, ouvert aux familles et aux eleves adultes pour le seul rappel ----------------------
SELECT private.lot1_inserer('private.courriel_repli_sans_push(text, uuid)'::pg_catalog.regprocedure,
$ancre$                  WHERE pr.id = p_profil AND pr.role IN ('teacher', 'admin')
                    AND pr.account_status = 'active' AND pr.deleted_at IS NULL$ancre$,
$neuf$                  WHERE pr.id = p_profil
                    -- RAPPEL-COURS (02/01/2027) : le rappel d'un cours va aussi aux familles et aux eleves adultes.
                    AND ((pr.role IN ('teacher', 'admin') AND pr.account_status = 'active')
                         OR (p_modele = 'rappel_cours' AND pr.account_status IN ('active', 'provisional_active')))
                    AND pr.deleted_at IS NULL$neuf$);

-- 3. Les destinataires d'un cours ----------------------------------------------------------------------------
-- Une ligne par personne. `etat` : cours, ou sans_eleve (l'enseignant n'a pas a venir).
CREATE OR REPLACE FUNCTION private.rappel_cours_destinataires(p_seance uuid)
RETURNS TABLE(destinataire uuid, portee text, destination text, fuseau text, etat text, eleves text[])
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $fonction$
  WITH s AS (
    SELECT x.id, x.started_at, g.timezone_iana AS tz_classe, private.seance_sans_eleve(x.id) AS vide,
           coalesce(private.c29_enseignant_effectif_session(x.id), x.teacher_id) AS ens,
           (SELECT r.evenement FROM public.remplacements_seance r WHERE r.session_id = x.id
             ORDER BY r.cree_le DESC, r.id DESC LIMIT 1) AS dernier
      FROM public.sessions x LEFT JOIN public.groupes g ON g.id = x.groupe_id
     WHERE x.id = p_seance
  ), attendus AS (
    SELECT e.id, nullif(pg_catalog.btrim(e.first_name), '') AS prenom
      FROM s CROSS JOIN LATERAL private.acces_eleves_seance(s.id) AS a
      JOIN public.profiles e ON e.id = a
     WHERE e.deleted_at IS NULL AND e.account_status IN ('active', 'provisional_active')
       AND (e.access_until IS NULL OR e.access_until > pg_catalog.now())
       AND private.acces_paye(e.id) AND NOT private.absence_eleve_couvre(e.id, s.started_at)
  )
  -- La direction peut donner un cours elle-meme (#1239) : son planning, pas la journee d'un enseignant.
  SELECT s.ens, 'classe',
         CASE WHEN (SELECT p.role::text FROM public.profiles p WHERE p.id = s.ens) = 'admin'
              THEN '/admin/operations/planning' ELSE '/enseignant/journee' END,
         coalesce((SELECT tp.timezone_iana FROM public.teacher_profiles tp
                    WHERE tp.profile_id = s.ens AND tp.deleted_at IS NULL), s.tz_classe, 'UTC'),
         CASE WHEN s.vide IS NULL THEN 'cours' ELSE 'sans_eleve' END, NULL::text[]
    FROM s
   WHERE s.ens IS NOT NULL AND s.dernier IS DISTINCT FROM 'absence_declaree'
     AND s.vide IS DISTINCT FROM 'absence_annoncee'
  UNION ALL
  -- Un foyer de plusieurs enfants dans la meme classe : un seul avis, qui les nomme. Un parent eleve lui-meme, avec son
  -- enfant dans la meme classe : un seul avis aussi, celui du foyer.
  SELECT l.id, CASE WHEN pg_catalog.bool_or(l.portee = 'foyer') THEN 'foyer' ELSE 'soi' END,
         pg_catalog.min(l.destination), pg_catalog.min(private.absence_eleve_fuseau(a.id)), 'cours',
         pg_catalog.array_agg(a.prenom ORDER BY a.prenom)
           FILTER (WHERE a.prenom IS NOT NULL AND l.portee = 'foyer')
    FROM attendus a CROSS JOIN LATERAL private.absence_eleve_lecteurs(a.id) AS l
   GROUP BY l.id;
$fonction$;

-- 4. La tache --------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.rappel_cours_passer(p_maintenant timestamptz DEFAULT pg_catalog.now())
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
SET jit = 'off'
AS $fonction$
DECLARE
  v_avant integer := LEAST(public.app_config_int('rappel_cours.minutes_avant', 60), 180);
  v_s record;
  v_n integer := 0;
BEGIN
  IF v_avant <= 0 THEN
    RETURN 0;
  END IF;
  FOR v_s IN
    SELECT s.id, s.groupe_id, s.started_at, g.format, nullif(pg_catalog.btrim(g.libelle), '') AS classe
      FROM public.sessions s LEFT JOIN public.groupes g ON g.id = s.groupe_id
     WHERE s.deleted_at IS NULL AND s.status = 'planned'
       AND s.started_at > p_maintenant AND s.started_at <= p_maintenant + pg_catalog.make_interval(mins => v_avant)
     ORDER BY s.started_at, s.id
  LOOP
    BEGIN
      v_n := v_n + coalesce((
        SELECT pg_catalog.sum(private.push1_ajouter(d.destinataire, 'rappel_cours',
          pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
            'portee', CASE WHEN d.etat = 'sans_eleve' THEN 'sans_eleve' ELSE d.portee END,
            'session_id', v_s.id, 'groupe_id', v_s.groupe_id, 'classe', v_s.classe,
            'format', CASE WHEN v_s.format = 'individuel' THEN 'individuel' END,
            'eleves', d.eleves,
            -- Le repli par courriel ne garde qu'une ligne par seance et par cycle : l'etat et l'heure en sont un.
            'cycle', d.etat || ':' || extract(epoch FROM v_s.started_at)::bigint::text,
            'debut_local', pg_catalog.to_char(v_s.started_at AT TIME ZONE d.fuseau, 'YYYY-MM-DD"T"HH24:MI:SS'),
            'fuseau', d.fuseau)),
          d.destination,
          'rappel:' || v_s.id::text || ':' || extract(epoch FROM v_s.started_at)::bigint::text || ':' || d.etat))
          FROM private.rappel_cours_destinataires(v_s.id) AS d
         -- push1_ajouter laisse repasser un avis ecarte : un rappel ecarte ne revient pas.
         WHERE NOT EXISTS (
           SELECT 1 FROM public.notifications n
            WHERE n.destinataire = d.destinataire AND n.evenement = 'rappel_cours'
              AND n.params ->> 'source_id' = 'rappel:' || v_s.id::text || ':'
                    || extract(epoch FROM v_s.started_at)::bigint::text || ':' || d.etat)), 0);
    EXCEPTION WHEN OTHERS THEN
      -- Une seance illisible n'empeche pas le rappel des autres.
      RAISE WARNING 'RAPPEL-COURS : seance % sans rappel (%)', v_s.id, SQLERRM;
    END;
  END LOOP;
  RETURN v_n;
END;
$fonction$;

REVOKE ALL ON FUNCTION private.rappel_cours_destinataires(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION private.rappel_cours_passer(timestamptz) FROM PUBLIC, anon, authenticated;

-- 5. Toutes les cinq minutes ----------------------------------------------------------------------------------
DO $planification$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_extension WHERE extname = 'pg_cron') THEN
    PERFORM cron.schedule('rappel-cours', '*/5 * * * *', 'SELECT private.rappel_cours_passer()');
  ELSE
    RAISE NOTICE 'RAPPEL-COURS : pg_cron absent, rien n''est planifie';
  END IF;
END
$planification$;
