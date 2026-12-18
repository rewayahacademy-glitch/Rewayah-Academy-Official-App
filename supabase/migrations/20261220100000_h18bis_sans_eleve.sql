-- H18-BIS SANS ELEVE (pilote, arbitrage 7 du 18/12/2026, docs/current/HARMONISATION-2026-12-17/00-LIRE-D-ABORD.md §5) :
-- « Une seance dont aucun eleve ne peut entrer (tous suspendus ou partis) ne lance ni alerte de remplacement ni
-- report. » Sans eleve, il n'y a aucun cours a rattraper, et l'alerte a toute l'equipe n'est que du bruit.
-- Constat du 18/12 (production, lecture seule) : sur les 15 seances reportees depuis le 20/11, 9 l'ont ete dans des
-- classes ou aucun eleve ne pouvait entrer (une classe dont le seul eleve est suspendu depuis le 15/11, une autre dont
-- le seul eleve est suspendu, une classe active qui n'a jamais eu d'eleve) ; chacune a fait partir chaque semaine la
-- pre-alerte a l'equipe, l'alerte a la direction et un report.
-- Carte des consequences et preuves : docs/current/HARMONISATION-2026-12-17/H18BIS-SANS-ELEVE.md.
--
-- La regle, une seule definition, au serveur : « un eleve qui peut entrer » est celui que la salle laisse entrer.
-- Les eleves de la seance : private.acces_eleves_seance (membres actifs de la classe et eleves inscrits a la seance).
-- Leur acces : le compte que la salle accepte (non supprime, acces non echu, compte actif ou provisoire, la premiere
-- porte de public.autoriser_jeton_video) et private.acces_paye (la porte du paiement de la salle ; une bourse ou un
-- acces offert y passe : private.acces_lever_par_bourse retablit l'acces, private.fac_etat_paiement lit la bourse).
-- Aucune seconde definition : private.seance_sans_eleve ne fait que les assembler.
--
-- Ce qui change, au moment ou le circuit deciderait (private.remplacement_auto_passer), quand aucun eleve ne peut
-- entrer et qu'aucun remplacant n'est deja en route (remplacement pris ou designe) :
--   a. pas d'avertissement au titulaire ni de pre-alerte a l'equipe ;
--   c. a l'echeance du titulaire, pas de « un remplacant est recherche » a la famille ;
--   d. pas d'alerte a la direction (ni push, ni courriel) ;
--   e. a T + seance_non_tenue sans enseignant : pas de report (aucune ligne dans public.seances_reportees, donc aucune
--      nouvelle date proposee, fixee ni annoncee) ; la seance est annulee (statut canceled) avec sa phrase dans
--      sessions.motif_annulation, et une ligne dans public.seances_sans_eleve (quand, pourquoi, combien d'eleves).
--      Personne n'est prevenu : la suspension a deja ete annoncee, la seance est deja commencee (le declencheur des
--      seances annulees ne previent que pour une seance a venir).
-- Chaque minute relit l'acces : un eleve qui paie avant la seance, ou pendant, et tout redevient normal.
-- La paie : une seance annulee n'est jamais payee (private.pai_due_seance ne compte que ended et tech_failure).
-- La facture : mensuelle, sur l'horaire de la classe (private.fac_mensualite, politiques v2.x sans essai) ; rien ici
-- ne l'ecrit ni ne la change. La direction lit la seance au planning (public.remplacements_direction, etat
-- « sans_eleve »).
--
-- Aucun mot d'effacement. Aucune donnee de personne ecrite. Sans BEGIN ni COMMIT de
-- premier niveau. Rejouable.

-- ---------------------------------------------------------------------------------------------------------------------
-- 0. Preflight : H18 installee ; les corps remplaces ou lus sont ceux de la production du 18/12/2026 apres H18 (md5 de
--    prosrc), ou deja ceux de ce lot ; les fonctions appelees existent.
-- ---------------------------------------------------------------------------------------------------------------------
DO $preflight$
DECLARE
  v_attendu record;
  v_md5 text;
BEGIN
  IF pg_catalog.to_regclass('public.seances_attente_prevenue') IS NULL
     OR NOT EXISTS (SELECT 1 FROM public.app_config WHERE key = 'seances_reportees.delai_heures') THEN
    RAISE EXCEPTION 'H18-BIS : H18 (20261219400000) n''est pas installee';
  END IF;
  IF pg_catalog.to_regprocedure('private.acces_eleves_seance(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.acces_paye(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.seance_attente_prevenir(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.snt_seance_tenue(uuid,timestamptz)') IS NULL
     OR pg_catalog.to_regprocedure('public.log_sensitive_access(text,text,text,jsonb)') IS NULL THEN
    RAISE EXCEPTION 'H18-BIS : une fonction appelee manque, relire la production';
  END IF;
  FOR v_attendu IN
    SELECT v.column1 AS f, v.column2 AS avant, v.column3 AS apres
      FROM (VALUES
        -- Lue, pas remplacee : la regle s'appuie sur elles telles qu'elles sont.
        ('private.acces_eleves_seance(uuid)',
         '6ef8c50c7c1443bb6e7acdb6be8520af', '6ef8c50c7c1443bb6e7acdb6be8520af'),
        ('private.acces_paye(uuid)',
         '9988580ee963fe2108f1f9796e10cb0e', '9988580ee963fe2108f1f9796e10cb0e'),
        -- La sortie rapide de H18, lue, pas remplacee : une seance annulee quitte son ensemble (statut).
        ('private.remplacement_auto_a_faire(timestamptz,integer,integer,integer)',
         '17175cb04a54944f6d413745cef417a9', '17175cb04a54944f6d413745cef417a9'),
        -- Remplacees.
        ('private.remplacement_auto_passer(timestamptz)',
         '2ab819630d7e4b8265924f67c9833a5b', '3b5e3bb9053341deb00dfdedcf31c41e'),
        ('public.guard_session_state_transition()',
         'c1e707755ea2a14cada81f2cd9dbe3b1', 'f467629029961d767b3d9e613f56c6e1'),
        ('public.remplacements_direction(timestamptz,timestamptz)',
         '2389e25d41836241c042b541f3caaa84', '8ff1c1669fdb67622dad41e20dc9326b')
      ) AS v
  LOOP
    SELECT pg_catalog.md5(p.prosrc) INTO v_md5 FROM pg_catalog.pg_proc p
     WHERE p.oid = pg_catalog.to_regprocedure(v_attendu.f);
    IF v_md5 IS NULL OR v_md5 NOT IN (v_attendu.avant, v_attendu.apres) THEN
      RAISE EXCEPTION 'H18-BIS preflight : corps inattendu pour % (md5 prosrc %), relire la production', v_attendu.f, v_md5;
    END IF;
  END LOOP;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint c
                  WHERE c.conrelid = 'public.sessions'::pg_catalog.regclass AND c.contype = 'c'
                    AND pg_catalog.strpos(pg_catalog.pg_get_constraintdef(c.oid), 'motif_annulation') > 0) THEN
    RAISE EXCEPTION 'H18-BIS preflight : la contrainte de sessions.motif_annulation manque';
  END IF;
END
$preflight$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 1. La trace sur l'objet : une ligne par seance annulee faute d'eleve qui peut entrer. Qui : l'application (aucun
--    auteur) ; quoi : le motif ; depuis quand : constatee_le. La phrase est aussi dans sessions.motif_annulation.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.seances_sans_eleve (
  session_id uuid PRIMARY KEY REFERENCES public.sessions(id),
  constatee_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  motif text NOT NULL CONSTRAINT seances_sans_eleve_motif_check CHECK (motif IN ('acces_suspendu', 'aucun_eleve')),
  eleves integer NOT NULL CONSTRAINT seances_sans_eleve_eleves_check CHECK (eleves >= 0)
);
COMMENT ON TABLE public.seances_sans_eleve IS
  'H18-BIS : seance annulee par l''application a T + remplacement.seance_non_tenue_minutes, sans enseignant, parce '
  'qu''aucun eleve ne pouvait entrer (acces_suspendu : des eleves, aucun ne pouvait entrer ; aucun_eleve : la seance '
  'n''avait aucun eleve). Ni remplacement ni report. eleves : le nombre d''eleves de la seance a ce moment.';
ALTER TABLE public.seances_sans_eleve ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.seances_sans_eleve FROM PUBLIC, anon, authenticated, agent_ro;

-- ---------------------------------------------------------------------------------------------------------------------
-- 2. La regle : NULL quand au moins un eleve de la seance peut entrer ; sinon le motif. Lue a chaque minute du circuit,
--    jamais ecrite : un paiement la change aussitot.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.seance_sans_eleve(p_session uuid)
RETURNS text
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT CASE
    -- La premiere porte de public.autoriser_jeton_video (le compte), puis celle du paiement (private.acces_paye).
    WHEN EXISTS (SELECT 1
                   FROM private.acces_eleves_seance(p_session) AS e
                   JOIN public.profiles c ON c.id = e
                  WHERE c.deleted_at IS NULL
                    AND (c.access_until IS NULL OR c.access_until > pg_catalog.now())
                    AND c.account_status IN ('active', 'provisional_active')
                    AND private.acces_paye(c.id)) THEN NULL
    WHEN EXISTS (SELECT 1
                   FROM private.acces_eleves_seance(p_session) AS e
                   JOIN public.profiles c ON c.id = e
                  WHERE c.deleted_at IS NULL) THEN 'acces_suspendu'
    ELSE 'aucun_eleve'
  END;
$function$;
REVOKE ALL ON FUNCTION private.seance_sans_eleve(uuid) FROM PUBLIC, anon, authenticated, agent_ro;

-- ---------------------------------------------------------------------------------------------------------------------
-- 3. La garde des statuts (corps de production du 18/12, md5 verifie, recopie puis complete) : une seance ouverte
--    (preflight, ou in_progress apres un passage du titulaire) peut etre annulee quand la trace « sans eleve » est
--    ecrite, dans la meme transaction, juste avant (le meme ordre que le report de H2).
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.guard_session_state_transition()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if old.status = new.status then
    return new;
  end if;
  if not (
    (old.status = 'planned' and new.status in ('preflight', 'teacher_absent', 'student_absent', 'canceled_late', 'canceled')) or
    (old.status = 'preflight' and new.status in ('in_progress', 'teacher_absent', 'student_absent')) or
    -- C1 (02/11/2026) : une seance non lancee d'une classe close (FN-103).
    (old.status = 'preflight' and new.status = 'canceled'
     and exists (select 1 from public.groupes g
                  where g.id = new.groupe_id and g.ended_at is not null)) or
    (old.status = 'in_progress' and new.status in ('ended', 'tech_failure')) or
    -- 02/11/2026 : seance ouverte (par le jeton) ou l'enseignant n'est jamais
    -- entre. Jamais apres une arrivee : `tech_failure` reste a l'enseignant
    -- entre.
    (old.status = 'in_progress' and new.status = 'teacher_absent'
     and not exists (
       select 1 from public.session_events e
        where e.session_id = new.id
          and e.event_type = 'joined'
          and e.profile_id in (new.teacher_id,
                coalesce(private.c29_enseignant_effectif_session(new.id), new.teacher_id)))) or
    -- H2 (17/12/2026) : la seance est reportee faute de presence reelle (private.snt_seance_tenue) ; le report
    -- est ecrit avant le statut, dans la meme transaction.
    (old.status = 'in_progress' and new.status = 'teacher_absent'
     and exists (select 1 from public.seances_reportees r where r.session_id = new.id)) or
    -- H18-BIS (18/12/2026) : non tenue et aucun eleve ne pouvait entrer ; la trace est ecrite avant le statut,
    -- dans la meme transaction (private.remplacement_auto_passer, etape e).
    (old.status in ('preflight', 'in_progress') and new.status = 'canceled'
     and exists (select 1 from public.seances_sans_eleve x where x.session_id = new.id))
  ) then
    raise exception 'transition de session non autorisée: % -> %', old.status::text, new.status::text;
  end if;
  return new;
end;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 4. Le planning de la direction (corps de production du 18/12, md5 verifie, recopie puis complete) : chaque seance
--    annulee faute d'eleve est rendue dans « seances » avec l'etat « sans_eleve », son motif et l'heure du constat ;
--    elle prend la place d'une ligne de remplacement de la meme seance (une absence declaree a la main avant). Le
--    bilan par enseignant ne change pas. Un ecran plus ancien ignore cet etat (il ne lit que les deux autres).
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.remplacements_direction(p_debut timestamp with time zone, p_fin timestamp with time zone)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
BEGIN
  IF NOT coalesce(public.app_account_valid() AND public.app_role() = 'admin', false) THEN
    RAISE EXCEPTION 'RemplacementNonAutorise' USING ERRCODE = '42501';
  END IF;
  IF p_debut IS NULL OR p_fin IS NULL OR p_fin <= p_debut
     OR p_fin - p_debut > interval '93 days' THEN
    RAISE EXCEPTION 'RemplacementParametresInvalides' USING ERRCODE = '22023';
  END IF;
  RETURN (
    WITH seances AS (
      SELECT s.id AS seance_id, s.groupe_id, s.started_at, s.status,
             d.enseignant_titulaire_id AS titulaire_id,
             d.evenement, d.enseignant_remplacant_id AS remplacant_id,
             d.choix_hors_genre
        FROM public.sessions s
        CROSS JOIN LATERAL (
          SELECT r.evenement, r.enseignant_titulaire_id, r.enseignant_remplacant_id,
                 r.choix_hors_genre
            FROM public.remplacements_seance r
           WHERE r.session_id = s.id
           ORDER BY r.cree_le DESC, r.id DESC LIMIT 1
        ) d
       WHERE s.deleted_at IS NULL
         AND s.started_at >= p_debut AND s.started_at < p_fin
    ), sans_eleve AS (
      -- H18-BIS : les seances annulees faute d'eleve qui peut entrer.
      SELECT s.id AS seance_id, s.started_at, z.motif, z.constatee_le
        FROM public.seances_sans_eleve z
        JOIN public.sessions s ON s.id = z.session_id
       WHERE s.deleted_at IS NULL
         AND s.started_at >= p_debut AND s.started_at < p_fin
    )
    SELECT pg_catalog.jsonb_build_object(
      'par_enseignant', coalesce((
        SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                 'titulaire_id', a.titulaire_id, 'titulaire', a.titulaire,
                 'groupe_id', a.groupe_id, 'classe', a.classe,
                 'numero_dans_famille', a.numero,
                 'seances', a.seances, 'remplacees', a.remplacees,
                 'sans_remplacant', a.sans_remplacant,
                 'hors_genre', a.hors_genre, 'derniere', a.derniere)
               ORDER BY a.seances DESC, a.titulaire, a.classe)
          FROM (
            SELECT x.titulaire_id, x.groupe_id,
                   pg_catalog.btrim(pg_catalog.concat_ws(' ', p.first_name, p.last_name)) AS titulaire,
                   coalesce(g.libelle, '') AS classe, n.numero,
                   pg_catalog.count(*)::integer AS seances,
                   pg_catalog.count(*) FILTER (WHERE x.evenement <> 'absence_declaree')::integer AS remplacees,
                   pg_catalog.count(*) FILTER (WHERE x.evenement = 'absence_declaree')::integer AS sans_remplacant,
                   pg_catalog.count(*) FILTER (WHERE x.choix_hors_genre)::integer AS hors_genre,
                   pg_catalog.max(x.started_at) AS derniere
              FROM seances x
              JOIN public.profiles p ON p.id = x.titulaire_id
              LEFT JOIN public.groupes g ON g.id = x.groupe_id
              LEFT JOIN app_private.classes_numerotees() n ON n.groupe_id = x.groupe_id
             GROUP BY x.titulaire_id, x.groupe_id, p.first_name, p.last_name, g.libelle, n.numero
          ) a), '[]'::jsonb),
      'seances', coalesce((
        SELECT pg_catalog.jsonb_agg(l.ligne ORDER BY l.debut, l.seance_id)
          FROM (
            SELECT x.started_at AS debut, x.seance_id,
                   pg_catalog.jsonb_build_object(
                     'seance_id', x.seance_id,
                     'etat', CASE WHEN x.evenement = 'absence_declaree' THEN 'absence_declaree'
                                  ELSE 'remplacee' END,
                     'remplacant', CASE WHEN x.remplacant_id IS NULL THEN NULL ELSE
                       pg_catalog.btrim(pg_catalog.concat_ws(' ', r.first_name, r.last_name)) END,
                     'hors_genre', x.choix_hors_genre) AS ligne
              FROM seances x
              LEFT JOIN public.profiles r ON r.id = x.remplacant_id
             WHERE NOT EXISTS (SELECT 1 FROM sans_eleve z WHERE z.seance_id = x.seance_id)
            UNION ALL
            SELECT z.started_at, z.seance_id,
                   pg_catalog.jsonb_build_object(
                     'seance_id', z.seance_id, 'etat', 'sans_eleve',
                     'motif', z.motif, 'constatee_le', z.constatee_le,
                     'remplacant', NULL, 'hors_genre', false)
              FROM sans_eleve z
          ) l), '[]'::jsonb)
    )
  );
END;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 5. Le passage de chaque minute (corps de H18, md5 verifie, recopie puis complete : etapes a, c, d, e).
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.remplacement_auto_passer(p_maintenant timestamp with time zone)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_avert integer := private.remplacement_reglage('remplacement.avertissement_minutes');
  v_perte integer := private.remplacement_reglage('remplacement.perte_acces_minutes');
  v_objectif integer := private.remplacement_reglage('remplacement.debut_remplacant_minutes');
  v_s record;
  v_pret uuid;
  v_pre_alertes integer := 0;
  v_inutiles integer := 0;
  v_absences integer := 0;
  v_prises integer := 0;
  v_erreurs integer := 0;
  -- A3-bis (02/11/2026).
  v_alerte integer := private.remplacement_reglage('remplacement.alerte_direction_minutes');
  v_tardive integer := private.remplacement_reglage('remplacement.seance_tardive_minutes');
  v_alertes integer := 0;
  v_dir record;
  -- SNT (03/11/2026).
  v_non_tenue integer := private.remplacement_reglage('remplacement.seance_non_tenue_minutes');
  v_reportees integer := 0;
  v_report uuid;
  v_remplacant uuid;
  -- H2 (17/12/2026).
  v_cycle smallint;
  v_echeance timestamptz;
  v_n integer;
  -- H18 (18/12/2026).
  v_delai integer := private.seances_reportees_reglage('seances_reportees.delai_heures');
  v_preavis integer := private.seances_reportees_reglage('seances_reportees.preavis_heures');
  v_r record;
  v_date timestamptz;
  -- H18-BIS (18/12/2026).
  v_sans_eleve integer := 0;
  v_motif text;
  v_eleves integer;
BEGIN
  IF p_maintenant IS NULL THEN
    RAISE EXCEPTION 'instant de reference obligatoire' USING ERRCODE = '22023';
  END IF;
  IF NOT (v_avert < v_perte AND v_perte < v_objectif) THEN
    RAISE EXCEPTION 'reglages remplacement.* incoherents' USING ERRCODE = '22023';
  END IF;
  -- HARMONISATION-A : rien dans aucune fenetre, sortie aussitot.
  IF NOT private.remplacement_auto_a_faire(p_maintenant, v_avert, v_alerte, v_non_tenue) THEN
    RETURN pg_catalog.jsonb_build_object(
      'reportees', 0, 'alertes_direction', 0,
      'pre_alertes', 0, 'inutiles', 0,
      'absences', 0, 'prises', 0, 'erreurs', 0);
  END IF;

  -- a et a-bis (H2). A partir de T + avertissement et jusqu'a la fin prevue, aucun remplacant pris, aucun cycle
  -- ouvert, titulaire non present : un cycle s'ouvre (le premier, ou le suivant apres un retour puis une nouvelle
  -- sortie). Le titulaire est prevenu de l'echeance ; pre-alerte aux enseignants candidats. Un cycle ne s'ouvre que si
  -- son echeance tombe avant la fin prevue (sinon aucun remplacant ne pourrait commencer).
  FOR v_s IN
    SELECT s.id, s.teacher_id, s.groupe_id, s.ended_at
      FROM public.sessions s
      JOIN public.groupes g ON g.id = s.groupe_id AND g.ended_at IS NULL
     WHERE s.deleted_at IS NULL AND s.status IN ('planned', 'preflight', 'in_progress')
       AND NOT private.session_en_fermeture(s.started_at, s.groupe_id)
       AND s.teacher_id IS NOT NULL
       AND s.started_at + pg_catalog.make_interval(mins => v_avert) <= p_maintenant
       AND s.ended_at > p_maintenant
       AND NOT EXISTS (SELECT 1 FROM public.remplacements_seance r WHERE r.session_id = s.id)
       AND NOT EXISTS (
         SELECT 1 FROM public.remplacements_preparation pa
          WHERE pa.session_id = s.id AND pa.evenement = 'pre_alerte'
            AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation x
                             WHERE x.session_id = s.id AND x.evenement = 'remplacement_inutile'
                               AND x.cycle = pa.cycle))
     ORDER BY s.started_at, s.id
       FOR UPDATE OF s SKIP LOCKED
  LOOP
    BEGIN
      IF EXISTS (SELECT 1 FROM public.remplacements_seance r WHERE r.session_id = v_s.id)
         OR EXISTS (SELECT 1 FROM public.remplacements_preparation pa
                     WHERE pa.session_id = v_s.id AND pa.evenement = 'pre_alerte'
                       AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation x
                                        WHERE x.session_id = v_s.id AND x.evenement = 'remplacement_inutile'
                                          AND x.cycle = pa.cycle))
         OR private.enseignant_present(v_s.id, v_s.teacher_id, p_maintenant)
         -- H18-BIS (18/12/2026) : aucun eleve de la seance ne peut entrer, il n'y a rien a remplacer : ni
         -- avertissement au titulaire ni pre-alerte a l'equipe. Relu a chaque minute : un eleve qui paie, et le cycle
         -- s'ouvre a la minute suivante.
         OR private.seance_sans_eleve(v_s.id) IS NOT NULL THEN
        CONTINUE;
      END IF;
      v_echeance := private.remplacement_echeance(v_s.id, p_maintenant, v_avert, v_perte);
      IF v_echeance >= v_s.ended_at THEN
        CONTINUE;
      END IF;
      v_cycle := private.remplacement_cycle(v_s.id) + 1;
      INSERT INTO public.remplacements_preparation (session_id, evenement, cycle, cree_le)
      VALUES (v_s.id, 'pre_alerte', v_cycle, p_maintenant);
      IF v_echeance > p_maintenant THEN
        INSERT INTO public.notifications (destinataire, evenement, params, destination)
        VALUES (v_s.teacher_id, 'remplacement_avertissement',
                pg_catalog.jsonb_build_object('session_id', v_s.id, 'groupe_id', v_s.groupe_id,
                  'minutes', (pg_catalog.ceil(extract(epoch FROM (v_echeance - p_maintenant)) / 60))::integer::text,
                  'cycle', v_cycle),
                '/enseignant/journee');
      END IF;
      INSERT INTO public.notifications (destinataire, evenement, params, destination)
      SELECT p.id, 'remplacement_pre_alerte',
             pg_catalog.jsonb_build_object('session_id', v_s.id, 'cycle', v_cycle),
             '/enseignant/journee/remplacements'
        FROM public.profiles p
       WHERE p.role = 'teacher' AND p.id <> v_s.teacher_id
         AND p.account_status = 'active' AND p.deleted_at IS NULL
         AND private.remplacement_candidat(v_s.id, p.id);
      PERFORM public.log_sensitive_access('replacement_pre_alert', 'remplacements_preparation',
        v_s.id::text, pg_catalog.jsonb_build_object('session_id', v_s.id, 'automatique', true,
          'avertissement_minutes', v_avert, 'perte_acces_minutes', v_perte, 'cycle', v_cycle,
          'echeance', v_echeance));
      v_pre_alertes := v_pre_alertes + 1;
    EXCEPTION WHEN OTHERS THEN
      v_erreurs := v_erreurs + 1;
      RAISE WARNING 'pre-alerte de la seance % impossible : %', v_s.id, SQLERRM;
    END;
  END LOOP;

  -- b. Le titulaire est revenu (present sans interruption depuis le delai) pendant la pre-alerte du cycle courant :
  --    remplacement inutile pour ce cycle, l'enseignant pret de ce cycle est prevenu. Un passage de quelques secondes ne
  --    ferme rien.
  FOR v_s IN
    SELECT s.id, pa.cycle
      FROM public.sessions s
      JOIN public.remplacements_preparation pa ON pa.session_id = s.id AND pa.evenement = 'pre_alerte'
     WHERE s.deleted_at IS NULL AND s.status IN ('planned', 'preflight', 'in_progress')
       AND s.ended_at > p_maintenant
       AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation x
                        WHERE x.session_id = s.id AND x.evenement = 'remplacement_inutile' AND x.cycle = pa.cycle)
       AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation y
                        WHERE y.session_id = s.id AND y.cycle > pa.cycle)
       AND NOT EXISTS (SELECT 1 FROM public.remplacements_seance r WHERE r.session_id = s.id)
       AND private.enseignant_revenu(s.id, s.teacher_id, p_maintenant)
     ORDER BY s.started_at, s.id
       FOR UPDATE OF s SKIP LOCKED
  LOOP
    BEGIN
      INSERT INTO public.remplacements_preparation (session_id, evenement, cycle)
      VALUES (v_s.id, 'remplacement_inutile', v_s.cycle)
      ON CONFLICT (session_id, evenement, cycle) DO NOTHING;
      IF FOUND THEN
        INSERT INTO public.notifications (destinataire, evenement, params, destination)
        SELECT p.enseignant_id, 'remplacement_inutile',
               pg_catalog.jsonb_build_object('session_id', v_s.id, 'cycle', v_s.cycle),
               '/enseignant/journee/remplacements'
          FROM public.remplacements_preparation p
         WHERE p.session_id = v_s.id AND p.evenement = 'pret' AND p.cycle = v_s.cycle;
        v_inutiles := v_inutiles + 1;
      END IF;
    EXCEPTION WHEN OTHERS THEN
      v_erreurs := v_erreurs + 1;
      RAISE WARNING 'fin de pre-alerte de la seance % impossible : %', v_s.id, SQLERRM;
    END;
  END LOOP;

  -- c. Echeance du cycle courant (T + perte au cycle 1 d'un titulaire jamais entre ; pre-alerte + (perte -
  --    avertissement) apres une sortie) : titulaire toujours absent. Absence automatique ; l'enseignant pret du cycle,
  --    s'il est toujours candidat, devient remplacant ; sinon l'offre reste ouverte. Les familles, les eleves et la
  --    direction sont prevenus par le declencheur des familles.
  FOR v_s IN
    SELECT s.id, s.teacher_id, pa.cycle, pa.cree_le AS pre_alerte_le
      FROM public.sessions s
      JOIN public.groupes g ON g.id = s.groupe_id AND g.ended_at IS NULL
      JOIN public.remplacements_preparation pa ON pa.session_id = s.id AND pa.evenement = 'pre_alerte'
     WHERE s.deleted_at IS NULL AND s.status IN ('planned', 'preflight', 'in_progress')
       AND NOT private.session_en_fermeture(s.started_at, s.groupe_id)
       AND s.teacher_id IS NOT NULL
       -- L'echeance n'est jamais avant T + perte : premier filtre, avant le calcul exact ci-dessous.
       AND s.started_at + pg_catalog.make_interval(mins => v_perte) <= p_maintenant
       -- A3-bis : seance creee moins de v_tardive minutes avant son debut.
       AND s.created_at < s.started_at - pg_catalog.make_interval(mins => v_tardive)
       AND s.ended_at > p_maintenant
       AND NOT EXISTS (SELECT 1 FROM public.remplacements_seance r WHERE r.session_id = s.id)
       AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation x
                        WHERE x.session_id = s.id AND x.evenement = 'remplacement_inutile' AND x.cycle = pa.cycle)
       AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation y
                        WHERE y.session_id = s.id AND y.cycle > pa.cycle)
     ORDER BY s.started_at, s.id
       FOR UPDATE OF s SKIP LOCKED
  LOOP
    BEGIN
      IF private.remplacement_echeance(v_s.id, v_s.pre_alerte_le, v_avert, v_perte) > p_maintenant
         OR private.enseignant_present(v_s.id, v_s.teacher_id, p_maintenant)
         OR EXISTS (SELECT 1 FROM public.remplacements_seance r WHERE r.session_id = v_s.id)
         OR EXISTS (SELECT 1 FROM public.remplacements_preparation x
                     WHERE x.session_id = v_s.id AND x.evenement = 'remplacement_inutile'
                       AND x.cycle = v_s.cycle) THEN
        CONTINUE;
      END IF;
      -- A3-bis (02/11/2026) : jamais ecarter le titulaire sans remplacant
      -- pret. Sans enseignant pret et candidat, rien n'est pose : le
      -- titulaire peut encore entrer, la preparation reste ouverte.
      SELECT p.enseignant_id INTO v_pret FROM public.remplacements_preparation p
       WHERE p.session_id = v_s.id AND p.evenement = 'pret' AND p.cycle = v_s.cycle;
      IF v_pret IS NULL OR NOT private.remplacement_candidat(v_s.id, v_pret) THEN
        -- H18 (18/12/2026) : le titulaire a perdu la seance et personne n'est pret. La famille (l'eleve, son tuteur)
        -- lit une seule phrase vraie, une seule fois par seance : l'enseignant n'est pas dans la salle, un remplacant
        -- est recherche. Rien avant cette echeance (le titulaire peut encore entrer) ; « un remplacant arrive » suivra
        -- s'il en vient un (declencheur des familles), « seance reportee » sinon (e).
        -- H18-BIS (18/12/2026) : jamais quand aucun eleve ne peut entrer (personne n'attend de remplacant).
        IF private.seance_sans_eleve(v_s.id) IS NULL THEN
          PERFORM private.seance_attente_prevenir(v_s.id);
        END IF;
        CONTINUE;
      END IF;
      INSERT INTO public.remplacements_seance
        (session_id, evenement, enseignant_titulaire_id, acteur_id, cle_idempotence, origine)
      VALUES (v_s.id, 'absence_declaree', v_s.teacher_id, v_s.teacher_id,
              pg_catalog.md5('remplacement-auto-absence:' || v_s.id::text)::uuid, 'auto');
      PERFORM public.log_sensitive_access('replacement_absence_auto', 'remplacements_seance',
        v_s.id::text, pg_catalog.jsonb_build_object('session_id', v_s.id, 'automatique', true,
          'perte_acces_minutes', v_perte, 'cycle', v_s.cycle));
      v_absences := v_absences + 1;
      INSERT INTO public.remplacements_seance
        (session_id, evenement, enseignant_titulaire_id, enseignant_remplacant_id,
         acteur_id, cle_idempotence, origine)
      VALUES (v_s.id, 'remplacement_pris', v_s.teacher_id, v_pret, v_pret,
              pg_catalog.md5('remplacement-auto-pris:' || v_s.id::text)::uuid, 'auto');
      PERFORM public.log_sensitive_access('replacement_claimed', 'remplacements_seance',
        v_s.id::text, pg_catalog.jsonb_build_object('session_id', v_s.id, 'automatique', true,
          'enseignant_pret', true, 'cycle', v_s.cycle));
      v_prises := v_prises + 1;
    EXCEPTION WHEN OTHERS THEN
      v_erreurs := v_erreurs + 1;
      RAISE WARNING 'absence automatique de la seance % impossible : %', v_s.id, SQLERRM;
    END;
  END LOOP;

  -- d. A3-bis (02/11/2026) : T + alerte_direction, ni le titulaire ni le remplacant ne sont presents (H2 : presents,
  --    plus "entres une fois"), et l'enseignant de la seance n'est pas sorti depuis le debut (cette sortie-la est deja
  --    signalee par private.as_sorties_enseignant : pas deux alertes pour un fait). Une notification a chaque compte de
  --    la direction, une seule fois par seance ; le courriel suit, la porte des courriels (H3) decide. Aucun verrou :
  --    rien n'est ecrit dans la seance.
  FOR v_s IN
    SELECT s.id, s.teacher_id, s.started_at, g.libelle, g.timezone_iana,
           pg_catalog.btrim(coalesce(t.first_name, '') || ' ' || coalesce(t.last_name, '')) AS enseignant
      FROM public.sessions s
      JOIN public.groupes g ON g.id = s.groupe_id AND g.ended_at IS NULL
      LEFT JOIN public.profiles t ON t.id = s.teacher_id
     WHERE s.deleted_at IS NULL AND s.status IN ('planned', 'preflight', 'in_progress')
       AND NOT private.session_en_fermeture(s.started_at, s.groupe_id)
       AND s.teacher_id IS NOT NULL
       AND s.started_at + pg_catalog.make_interval(mins => v_alerte) <= p_maintenant
       AND s.ended_at > p_maintenant
       AND NOT private.enseignant_present(s.id, s.teacher_id, p_maintenant)
       AND NOT coalesce(private.enseignant_present(s.id, (
             SELECT r.enseignant_remplacant_id FROM public.remplacements_seance r
              WHERE r.session_id = s.id
                AND r.evenement IN ('remplacement_pris', 'remplacement_designe_admin')
              ORDER BY r.cree_le DESC, r.id DESC
              LIMIT 1), p_maintenant), false)
       AND NOT EXISTS (
         SELECT 1 FROM private.enseignant_connexion(
                  s.id, private.c29_enseignant_effectif_session(s.id), p_maintenant) c
          WHERE c.fermee_le >= s.started_at)
       -- H18-BIS (18/12/2026) : aucun eleve ne peut entrer et aucun remplacant n'est en route : rien a alerter.
       AND (private.seance_sans_eleve(s.id) IS NULL
            OR EXISTS (SELECT 1 FROM public.remplacements_seance r
                        WHERE r.session_id = s.id
                          AND r.evenement IN ('remplacement_pris', 'remplacement_designe_admin')))
     ORDER BY s.started_at, s.id
  LOOP
    BEGIN
      FOR v_dir IN
        SELECT p.id, h.timezone
          FROM public.profiles p
          LEFT JOIN public.households h ON h.id = p.household_id
         WHERE p.role = 'admin' AND p.deleted_at IS NULL AND p.account_status = 'active'
           AND (p.access_until IS NULL OR p.access_until > pg_catalog.now())
      LOOP
        -- PUSH-1 (07/11/2026) : l'alerte dans l'application (et en push), une fois par seance et par personne. Posee
        -- d'abord et comptee (H2) : depuis H3, la porte des courriels la pose aussi et ne cree plus de courriel.
        BEGIN
          v_n := private.push1_ajouter(v_dir.id, 'remplacement_personne_en_salle',
            pg_catalog.jsonb_build_object('session_id', v_s.id, 'portee', 'direction'),
            '/admin/operations/planning', v_s.id::text);
          v_alertes := v_alertes + coalesce(v_n, 0);
        EXCEPTION WHEN OTHERS THEN
          PERFORM private.push1_journaliser('remplacement_personne_en_salle', v_s.id::text, SQLSTATE);
        END;
        PERFORM public.courriel_enfiler(
          'classes', 'remplacement_personne_en_salle',
          public.courriel_adresse_profil(v_dir.id), v_dir.id,
          pg_catalog.jsonb_build_object(
            'session_id', v_s.id,
            'classe', v_s.libelle,
            'enseignant', nullif(v_s.enseignant, ''),
            'debut_local', pg_catalog.to_char(
              v_s.started_at AT TIME ZONE coalesce(v_dir.timezone, v_s.timezone_iana, 'UTC'),
              'YYYY-MM-DD"T"HH24:MI:SS')),
          'a3bis-alerte:' || v_s.id::text || ':' || v_dir.id::text);
      END LOOP;
    EXCEPTION WHEN OTHERS THEN
      v_erreurs := v_erreurs + 1;
      RAISE WARNING 'alerte a la direction pour la seance % impossible : %', v_s.id, SQLERRM;
    END;
  END LOOP;

  -- e. SNT (03/11/2026) : T + seance_non_tenue, la seance n'est pas tenue (H2 : presence reelle,
  --    private.snt_seance_tenue ; une entree de quelques secondes ne la tient plus). Le report est ecrit (une ligne, une
  --    seule fois), puis la seance passe en teacher_absent ; la classe et la direction sont prevenues. Le verrou de la
  --    seance est celui sous lequel le jeton enseignant est emis ; la tenue est revue apres.
  FOR v_s IN
    SELECT s.id, s.teacher_id, s.groupe_id, s.started_at, g.libelle, g.timezone_iana,
           pg_catalog.btrim(coalesce(t.first_name, '') || ' ' || coalesce(t.last_name, '')) AS enseignant
      FROM public.sessions s
      JOIN public.groupes g ON g.id = s.groupe_id AND g.ended_at IS NULL
      LEFT JOIN public.profiles t ON t.id = s.teacher_id
     WHERE s.deleted_at IS NULL AND s.status IN ('planned', 'preflight', 'in_progress')
       AND NOT private.session_en_fermeture(s.started_at, s.groupe_id)
       AND s.teacher_id IS NOT NULL
       AND s.started_at + pg_catalog.make_interval(mins => v_non_tenue) <= p_maintenant
       AND NOT EXISTS (SELECT 1 FROM public.seances_reportees x WHERE x.session_id = s.id)
     ORDER BY s.started_at, s.id
       FOR UPDATE OF s SKIP LOCKED
  LOOP
    BEGIN
      IF private.snt_seance_tenue(v_s.id, p_maintenant) THEN
        CONTINUE;
      END IF;
      -- H18-BIS (18/12/2026) : non tenue, aucun eleve ne pouvait entrer et aucun remplacant n'est en route. Rien a
      -- rattraper : ni report, ni nouvelle date, ni message (la suspension est deja annoncee a la famille). La trace
      -- d'abord (la garde des statuts la lit), puis la seance annulee avec sa phrase ; un echec annule les deux.
      v_motif := private.seance_sans_eleve(v_s.id);
      IF v_motif IS NOT NULL
         AND NOT EXISTS (SELECT 1 FROM public.remplacements_seance r
                          WHERE r.session_id = v_s.id
                            AND r.evenement IN ('remplacement_pris', 'remplacement_designe_admin')) THEN
        SELECT pg_catalog.count(*)::integer INTO v_eleves
          FROM private.acces_eleves_seance(v_s.id) AS e
          JOIN public.profiles c ON c.id = e
         WHERE c.deleted_at IS NULL;
        INSERT INTO public.seances_sans_eleve (session_id, motif, eleves)
        VALUES (v_s.id, v_motif, v_eleves)
        ON CONFLICT (session_id) DO NOTHING;
        UPDATE public.sessions
           SET status = 'canceled',
               motif_annulation = CASE v_motif
                 WHEN 'aucun_eleve' THEN 'La classe n''avait aucun élève : pas de remplacement ni de report.'
                 ELSE 'Aucun élève de la classe ne pouvait entrer (accès suspendu) : pas de remplacement ni de report.'
               END
         WHERE id = v_s.id AND status IN ('planned', 'preflight', 'in_progress');
        IF NOT FOUND THEN
          RAISE EXCEPTION 'statut de la seance % deja change', v_s.id;
        END IF;
        PERFORM public.log_sensitive_access('seance_sans_eleve', 'seances_sans_eleve',
          v_s.id::text, pg_catalog.jsonb_build_object('session_id', v_s.id, 'automatique', true,
            'motif', v_motif, 'eleves', v_eleves, 'seance_non_tenue_minutes', v_non_tenue));
        v_sans_eleve := v_sans_eleve + 1;
        CONTINUE;
      END IF;
      -- H2 : le report d'abord (la garde des statuts le lit), puis le statut ; un echec annule les deux.
      v_report := NULL;
      -- H18 (18/12/2026) : le report porte son echeance (seances_reportees.delai_heures apres le report) ; passe ce
      -- delai, l'application fixe elle-meme la date proposee (f). La date proposee est calculee apres l'echeance et le
      -- preavis (seances_reportees.preavis_heures) : la famille la connait toujours au moins le preavis avant.
      INSERT INTO public.seances_reportees (session_id, groupe_id, enseignant_titulaire_id, echeance)
      VALUES (v_s.id, v_s.groupe_id, v_s.teacher_id,
              p_maintenant + pg_catalog.make_interval(hours => v_delai))
      ON CONFLICT (session_id) DO NOTHING
      RETURNING id INTO v_report;
      IF v_report IS NULL THEN
        CONTINUE;
      END IF;
      UPDATE public.sessions SET status = 'teacher_absent'
       WHERE id = v_s.id AND status IN ('planned', 'preflight', 'in_progress');
      IF NOT FOUND THEN
        RAISE EXCEPTION 'statut de la seance % deja change', v_s.id;
      END IF;
      v_remplacant := NULL;
      SELECT r.enseignant_remplacant_id INTO v_remplacant
        FROM public.remplacements_seance r
       WHERE r.session_id = v_s.id
         AND r.evenement IN ('remplacement_pris', 'remplacement_designe_admin')
       ORDER BY r.cree_le DESC, r.id DESC
       LIMIT 1;
      PERFORM private.notifier_classe(
        v_s.groupe_id, 'seance_reportee',
        p_session := v_s.id, p_instant := v_s.started_at,
        p_enseignants := CASE WHEN v_remplacant IS NULL THEN NULL ELSE ARRAY[v_remplacant] END);
      -- La direction : la porte des courriels (H3) en fait une notification "seance_reportee" de portee direction
      -- (cloche et push), sans courriel ; aucun second appel ici.
      FOR v_dir IN
        SELECT p.id, h.timezone
          FROM public.profiles p
          LEFT JOIN public.households h ON h.id = p.household_id
         WHERE p.role = 'admin' AND p.deleted_at IS NULL AND p.account_status = 'active'
           AND (p.access_until IS NULL OR p.access_until > pg_catalog.now())
      LOOP
        PERFORM public.courriel_enfiler(
          'classes', 'seance_reportee_direction',
          public.courriel_adresse_profil(v_dir.id), v_dir.id,
          pg_catalog.jsonb_build_object(
            'session_id', v_s.id,
            'classe', v_s.libelle,
            'enseignant', nullif(v_s.enseignant, ''),
            'minutes', v_non_tenue::text,
            'debut_local', pg_catalog.to_char(
              v_s.started_at AT TIME ZONE coalesce(v_dir.timezone, v_s.timezone_iana, 'UTC'),
              'YYYY-MM-DD"T"HH24:MI:SS')),
          'snt-report:' || v_s.id::text || ':' || v_dir.id::text);
      END LOOP;
      PERFORM public.log_sensitive_access('seance_reportee_auto', 'seances_reportees',
        v_report::text, pg_catalog.jsonb_build_object('session_id', v_s.id, 'automatique', true,
          'seance_non_tenue_minutes', v_non_tenue, 'remplacant_pris', v_remplacant IS NOT NULL));
      -- H18 : la date proposee a l'enseignant (une seule fois, ecrite sur le report). Sans date libre dans la borne de
      -- recherche, rien n'est propose : l'echeance passee, la direction est relancee (f).
      UPDATE public.seances_reportees
         SET date_proposee = private.seance_reportee_proposer(
               v_report, p_maintenant + pg_catalog.make_interval(hours => v_delai + v_preavis))
       WHERE id = v_report;
      v_reportees := v_reportees + 1;
    EXCEPTION WHEN OTHERS THEN
      v_erreurs := v_erreurs + 1;
      RAISE WARNING 'report de la seance non tenue % impossible : %', v_s.id, SQLERRM;
    END;
  END LOOP;

  -- f. H18 (18/12/2026) : une seance reportee n'attend jamais sa nouvelle date au-dela de son echeance. Passe ce delai
  --    sans geste de l'enseignant ni de la direction, l'application fixe la date proposee (ou, si elle n'est plus libre
  --    ou plus assez loin, la premiere date libre apres le preavis), avec le titulaire qui enseigne toujours la classe.
  --    Sinon (classe sans ce titulaire, aucune date libre, refus) : la direction est relancee une seule fois, et la
  --    seance reste dans sa liste jusqu'a ce qu'elle la fixe.
  FOR v_r IN
    SELECT r.id, r.session_id, r.groupe_id, r.enseignant_titulaire_id, g.libelle, g.timezone_iana,
           g.etat, g.teacher_id AS enseignant_classe, s.started_at
      FROM public.seances_reportees r
      JOIN public.groupes g ON g.id = r.groupe_id AND g.ended_at IS NULL
      JOIN public.sessions s ON s.id = r.session_id
     WHERE r.seance_nouvelle_id IS NULL AND r.relance_le IS NULL
       AND r.echeance IS NOT NULL AND r.echeance <= p_maintenant
     ORDER BY r.echeance, r.id
       FOR UPDATE OF r SKIP LOCKED
  LOOP
    BEGIN
      v_date := NULL;
      IF v_r.etat = 'active' AND v_r.enseignant_classe = v_r.enseignant_titulaire_id
         AND EXISTS (SELECT 1 FROM public.profiles p
                      WHERE p.id = v_r.enseignant_titulaire_id AND p.deleted_at IS NULL
                        AND p.account_status = 'active') THEN
        v_date := private.seance_reportee_proposition(v_r.id, p_maintenant);
      END IF;
      IF v_date IS NOT NULL THEN
        BEGIN
          PERFORM private.seance_reportee_fixer(v_r.id, v_date, NULL, 'application');
          CONTINUE;
        EXCEPTION WHEN OTHERS THEN
          RAISE WARNING 'nouvelle date automatique de la seance reportee % impossible : %', v_r.id, SQLERRM;
        END;
      END IF;
      UPDATE public.seances_reportees SET relance_le = pg_catalog.clock_timestamp() WHERE id = v_r.id;
      FOR v_dir IN
        SELECT p.id, h.timezone
          FROM public.profiles p
          LEFT JOIN public.households h ON h.id = p.household_id
         WHERE p.role = 'admin' AND p.deleted_at IS NULL AND p.account_status = 'active'
           AND (p.access_until IS NULL OR p.access_until > pg_catalog.now())
      LOOP
        PERFORM private.push1_ajouter(v_dir.id, 'seance_reportee_sans_date',
          pg_catalog.jsonb_build_object(
            'session_id', v_r.session_id, 'groupe_id', v_r.groupe_id, 'portee', 'direction',
            'classe', nullif(pg_catalog.btrim(v_r.libelle), ''),
            'debut_local', pg_catalog.to_char(
              v_r.started_at AT TIME ZONE coalesce(v_dir.timezone, v_r.timezone_iana, 'UTC'),
              'YYYY-MM-DD"T"HH24:MI:SS'),
            'fuseau', coalesce(v_dir.timezone, v_r.timezone_iana, 'UTC')),
          '/admin/operations/planning', 'h18-sans-date:' || v_r.id::text);
      END LOOP;
      PERFORM public.log_sensitive_access('seance_reportee_relance', 'seances_reportees',
        v_r.id::text, pg_catalog.jsonb_build_object('session_id', v_r.session_id, 'automatique', true,
          'delai_heures', v_delai));
    EXCEPTION WHEN OTHERS THEN
      v_erreurs := v_erreurs + 1;
      RAISE WARNING 'relance de la seance reportee % impossible : %', v_r.id, SQLERRM;
    END;
  END LOOP;

  RETURN pg_catalog.jsonb_build_object(
    'reportees', v_reportees,
    'alertes_direction', v_alertes,
    'pre_alertes', v_pre_alertes, 'inutiles', v_inutiles,
    'absences', v_absences, 'prises', v_prises, 'erreurs', v_erreurs,
    'sans_eleve', v_sans_eleve);
END;
$function$;
REVOKE ALL ON FUNCTION private.remplacement_auto_passer(timestamptz) FROM PUBLIC, anon, authenticated, agent_ro;

-- ---------------------------------------------------------------------------------------------------------------------
-- 6. Postflight : droits et corps installes.
-- ---------------------------------------------------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_f text;
BEGIN
  IF NOT (SELECT c.relrowsecurity FROM pg_catalog.pg_class c
           WHERE c.oid = 'public.seances_sans_eleve'::pg_catalog.regclass) THEN
    RAISE EXCEPTION 'H18-BIS postflight : RLS absente sur seances_sans_eleve';
  END IF;
  IF pg_catalog.has_table_privilege('anon', 'public.seances_sans_eleve', 'SELECT,INSERT,UPDATE')
     OR pg_catalog.has_table_privilege('authenticated', 'public.seances_sans_eleve', 'SELECT,INSERT,UPDATE') THEN
    RAISE EXCEPTION 'H18-BIS postflight : seances_sans_eleve ouverte a un client';
  END IF;
  FOREACH v_f IN ARRAY ARRAY['private.seance_sans_eleve(uuid)',
                             'private.remplacement_auto_passer(timestamptz)'] LOOP
    IF pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE') THEN
      RAISE EXCEPTION 'H18-BIS postflight : % ouverte a un client', v_f;
    END IF;
  END LOOP;
  IF pg_catalog.has_function_privilege('anon', 'public.remplacements_direction(timestamptz,timestamptz)', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.remplacements_direction(timestamptz,timestamptz)', 'EXECUTE') THEN
    RAISE EXCEPTION 'H18-BIS postflight : droits inattendus sur remplacements_direction';
  END IF;
  IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p
       WHERE p.oid = 'private.remplacement_auto_passer(timestamptz)'::pg_catalog.regprocedure) <> '3b5e3bb9053341deb00dfdedcf31c41e'
     OR (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p
          WHERE p.oid = 'public.guard_session_state_transition()'::pg_catalog.regprocedure) <> 'f467629029961d767b3d9e613f56c6e1'
     OR (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p
          WHERE p.oid = 'public.remplacements_direction(timestamptz,timestamptz)'::pg_catalog.regprocedure) <> '8ff1c1669fdb67622dad41e20dc9326b'
     OR (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p
          WHERE p.oid = 'private.remplacement_auto_a_faire(timestamptz,integer,integer,integer)'::pg_catalog.regprocedure)
        <> '17175cb04a54944f6d413745cef417a9' THEN
    RAISE EXCEPTION 'H18-BIS postflight : corps inattendu apres installation';
  END IF;
END
$postflight$;
