-- H28 (pilote, 19/12/2026) : le remplacement, les derniers restes de H27.
--
-- Ce qui change (chaine de chaque point : docs/current/HARMONISATION-2026-12-17/H28-REMPLACEMENT-RESTES.md) :
--   8. Celui qui tient la seance (private.c29_enseignant_effectif_session) et en sort plus que
--      salle.sorties.delai_secondes relance toujours un cycle a son nom, titulaire ou remplacant : le titulaire qui a
--      repris la seance apres une prise (regle A3-bis : le premier entre la tient) n'y echappe plus. Meme circuit que
--      H27 (private.remplacement_remplacant_passer, colonne enseignant_absent_id generalisee) : il est averti, l'equipe
--      libre est pre-alertee (ni lui, ni le titulaire, ni un remplacant deja retenu), l'enseignant pret prend la seance a
--      l'echeance ; la direction n'est prevenue qu'une fois par fait ; rien sans eleve ; la paie (H13) ne change pas.
--      Le cycle porte la prise ou la designation dont il parle (colonne remplacement_id) : tout evenement de remplacement
--      plus recent le ferme.
--   9. Pendant la seance, la direction peut designer un remplacant (public.designer_remplacant_admin) : seance commencee
--      (prevue, salle ouverte ou en cours), avant remplacement.seance_non_tenue_minutes et avant la fin, non reportee,
--      et personne qui la tient n'est present. Memes conditions qu'avant la seance (compatible, libre a l'heure, jamais
--      le titulaire, jamais un remplacant deja retenu, jamais sans eleve). Le remplacant designe lit "La seance vous est
--      confiee : entrez maintenant" (portee remplacant_maintenant, declencheur inchange) ; le cycle ouvert se ferme.
--      public.remplacants_possibles_seance suit la meme fenetre et ecarte les remplacants deja retenus.
--  12. Le remplacant qui est parti et revient lit une phrase vraie : public.motif_refus_salle rend le motif
--      "confiee_autre" (la seance a ete confiee a un autre enseignant pendant son absence).
--   Ajout du pilote (19/12) : private.absence_fuseau et public.whatsapp_modeles_eleve valident le fuseau par
--      app_private.fuseau_connu au lieu de lire la vue des fuseaux (environ 300 ms par lecture en production) ;
--      section 7 bis.
--
-- Fonctions remplacees (CREATE OR REPLACE, corps de main recopie puis retouche), md5(prosrc) avant -> apres : voir le
-- preflight et le postflight. Fonction nouvelle : private.remplacement_seance_en_cours(uuid, timestamptz).
--
-- ASCII seulement. Aucun mot d'effacement. Aucune donnee de personne ecrite. Sans BEGIN ni COMMIT de premier niveau.
-- Rejouable.

-- ---------------------------------------------------------------------------------------------------------------------
-- 0. Preflight : chaque fonction remplacee a le corps installe par H27 (md5 de prosrc, base locale apres toutes les
--    migrations de main, et production relue en lecture seule le 19/12/2026 : les memes empreintes), ou deja celui de
--    ce lot ; les fonctions et tables lues existent.
--    avant :
--      ca348d0c2f9a4ea2ea6e2e332ba2e237  private.remplacement_preparation_vivante(uuid,uuid)
--      3d2d61f12f85e252e97dea1b4a42a027  private.remplacement_remplacant_passer(timestamptz,integer,integer,integer)
--      a3acd131121a831a3fbf51cb4729d8a9  public.designer_remplacant_admin(uuid,uuid,uuid,boolean)
--      eb2ac900ba5e47028372032f99753418  public.remplacants_possibles_seance(uuid)
--      bcc20911c59fbbceeabe877a678d7f01  public.motif_refus_salle(uuid,uuid,uuid)
--      a5511e2107dae5ba896b67ff910d82b5  private.absence_fuseau(uuid) (20261211295000)
--      4bddd200f14e59bd512b3cc3206fdffc  public.whatsapp_modeles_eleve(uuid,text) (20261215100000)
-- ---------------------------------------------------------------------------------------------------------------------
DO $preflight$
DECLARE
  v_md5 text;
  v_f record;
BEGIN
  IF pg_catalog.to_regprocedure('private.remplacement_cycle_remplacant_ouvert(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.c29_enseignant_effectif_session(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.enseignant_present(uuid,uuid,timestamptz)') IS NULL
     OR pg_catalog.to_regprocedure('private.seance_sans_eleve(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.remplacement_reglage(text)') IS NULL
     OR pg_catalog.to_regprocedure('private.session_en_fermeture(timestamptz,uuid)') IS NULL
     OR pg_catalog.to_regclass('public.seances_reportees') IS NULL
     OR pg_catalog.to_regprocedure('app_private.fuseau_connu(text)') IS NULL
     OR NOT EXISTS (SELECT 1 FROM pg_catalog.pg_attribute
                     WHERE attrelid = 'public.remplacements_preparation'::regclass
                       AND attname = 'enseignant_absent_id' AND NOT attisdropped) THEN
    RAISE EXCEPTION 'H28 preflight : H27 ou ses dependances manquent';
  END IF;
  FOR v_f IN
    SELECT * FROM (VALUES
      ('private.remplacement_preparation_vivante(uuid,uuid)', 'ca348d0c2f9a4ea2ea6e2e332ba2e237', '34c1062d78c12ac61eaf04c4f7c9022d'),
      ('private.remplacement_remplacant_passer(timestamptz,integer,integer,integer)', '3d2d61f12f85e252e97dea1b4a42a027', '10f8df6be6eabdc9cd51d72ccccfed56'),
      ('public.designer_remplacant_admin(uuid,uuid,uuid,boolean)', 'a3acd131121a831a3fbf51cb4729d8a9', '93f62078506626698efda9138af9664f'),
      ('public.remplacants_possibles_seance(uuid)', 'eb2ac900ba5e47028372032f99753418', 'eb8cdaf775d4a24d419b2443c46efd87'),
      ('public.motif_refus_salle(uuid,uuid,uuid)', 'bcc20911c59fbbceeabe877a678d7f01', '411f5121d82744863716dbd3c770db73'),
      ('private.absence_fuseau(uuid)', 'a5511e2107dae5ba896b67ff910d82b5', '589cf67ddaa6e679e2e5d2a6c186ee45'),
      ('public.whatsapp_modeles_eleve(uuid,text)', '4bddd200f14e59bd512b3cc3206fdffc', '70103765e805109369f3034a9b7cfdfd')
    ) AS x(sig, avant, apres)
  LOOP
    SELECT pg_catalog.md5(p.prosrc) INTO v_md5 FROM pg_catalog.pg_proc p
     WHERE p.oid = pg_catalog.to_regprocedure(v_f.sig);
    IF v_md5 IS NULL OR v_md5 NOT IN (v_f.avant, v_f.apres) THEN
      RAISE EXCEPTION 'H28 preflight : corps inattendu pour % (md5 prosrc %), relire la production', v_f.sig, v_md5;
    END IF;
  END LOOP;
END
$preflight$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 1. La verite sur l'objet : le cycle de celui qui tenait la seance porte son nom (enseignant_absent_id, H27, qui peut
--    etre le titulaire depuis ce lot) et la prise ou la designation dont il parle (remplacement_id). NULL : le cycle du
--    titulaire sans aucun remplacement (H2), ou une pre-alerte ecrite avant ce lot. Colonne ajoutee, aucune donnee
--    ecrite.
-- ---------------------------------------------------------------------------------------------------------------------
ALTER TABLE public.remplacements_preparation
  ADD COLUMN IF NOT EXISTS remplacement_id uuid REFERENCES public.remplacements_seance(id);

DO $contrainte$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint
                  WHERE conname = 'remplacements_preparation_remplacement_check'
                    AND conrelid = 'public.remplacements_preparation'::regclass) THEN
    ALTER TABLE public.remplacements_preparation
      ADD CONSTRAINT remplacements_preparation_remplacement_check
      CHECK (remplacement_id IS NULL OR (evenement = 'pre_alerte' AND enseignant_absent_id IS NOT NULL));
  END IF;
END
$contrainte$;

COMMENT ON COLUMN public.remplacements_preparation.enseignant_absent_id IS
  'H27 (19/12/2026) : sur une pre_alerte, celui qui tenait la seance (private.c29_enseignant_effectif_session) et '
  'n''est pas venu ou est sorti plus que salle.sorties.delai_secondes ; depuis H28 (19/12/2026), le titulaire aussi '
  'quand il avait repris la seance apres une prise. NULL pour le cycle du titulaire sans remplacement (H2).';
COMMENT ON COLUMN public.remplacements_preparation.remplacement_id IS
  'H28 (19/12/2026) : sur une pre_alerte d''un cycle nomme, la prise ou la designation (public.remplacements_seance) '
  'dont le cycle parle ; un evenement de remplacement plus recent le ferme. NULL avant H28.';

-- ---------------------------------------------------------------------------------------------------------------------
-- 2. Un cycle de preparation est-il encore celui de la seance ?
--    Cycle du titulaire sans remplacement (p_absent NULL) : aucun evenement de remplacement sur la seance (H2,
--    inchange).
--    Cycle nomme (p_absent) : le dernier evenement de la seance est une prise ou une designation, et c'est celle dont
--    parle la derniere pre-alerte a son nom (remplacement_id) ; pour une pre-alerte ecrite avant ce lot (sans
--    remplacement_id), la regle de H27 : le dernier evenement est sa propre prise.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.remplacement_preparation_vivante(p_session uuid, p_absent uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT CASE
    WHEN p_absent IS NULL THEN
      NOT EXISTS (SELECT 1 FROM public.remplacements_seance r WHERE r.session_id = p_session)
    ELSE coalesce((
      SELECT d.evenement IN ('remplacement_pris', 'remplacement_designe_admin')
             AND CASE WHEN pa.remplacement_id IS NULL THEN d.enseignant_remplacant_id = p_absent
                      ELSE pa.remplacement_id = d.id END
        FROM (SELECT r.id, r.evenement, r.enseignant_remplacant_id
                FROM public.remplacements_seance r
               WHERE r.session_id = p_session
               ORDER BY r.cree_le DESC, r.id DESC
               LIMIT 1) d
        LEFT JOIN LATERAL (
          SELECT x.remplacement_id
            FROM public.remplacements_preparation x
           WHERE x.session_id = p_session AND x.evenement = 'pre_alerte'
             AND x.enseignant_absent_id = p_absent
           ORDER BY x.cycle DESC
           LIMIT 1) pa ON true), false)
  END;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 3. La seance est-elle en cours, encore a reprendre par une designation de la direction ? Commencee (prevue, salle
--    ouverte ou en cours), avant sa fin prevue et avant remplacement.seance_non_tenue_minutes (au-dela, l'etape e de
--    private.remplacement_auto_passer la reporte si personne ne l'a tenue), classe ouverte, hors fermeture, non
--    reportee.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.remplacement_seance_en_cours(p_session uuid, p_maintenant timestamptz)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce((
    SELECT s.status IN ('planned', 'preflight', 'in_progress')
           AND s.started_at <= p_maintenant
           AND p_maintenant < s.ended_at
           AND p_maintenant < s.started_at + pg_catalog.make_interval(
                 mins => private.remplacement_reglage('remplacement.seance_non_tenue_minutes'))
           AND NOT private.session_en_fermeture(s.started_at, s.groupe_id)
           AND NOT EXISTS (SELECT 1 FROM public.seances_reportees r WHERE r.session_id = s.id)
      FROM public.sessions s
      JOIN public.groupes g ON g.id = s.groupe_id AND g.ended_at IS NULL
     WHERE s.id = p_session AND s.deleted_at IS NULL AND s.teacher_id IS NOT NULL), false);
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 4. Celui qui tient la seance est traite comme le titulaire (H2 point 6, H17 5.3, H27), qu'il soit le remplacant
--    retenu ou le titulaire qui a repris la seance apres une prise. Appelee par private.remplacement_auto_passer a
--    chaque minute (etape c-bis), avec les memes reglages ; meme circuit, memes tables, memes regles.
--    a. La seance a un remplacement (dernier evenement : prise ou designation). Celui qui la tient
--       (private.c29_enseignant_effectif_session) n'est pas present (jamais entre, ou sorti depuis plus de
--       salle.sorties.delai_secondes), le titulaire et le dernier remplacant non plus, depuis
--       remplacement.avertissement_minutes apres le plus tard du debut, de la prise et de l'echeance du dernier cycle ;
--       aucun cycle nomme n'est ouvert. Un cycle s'ouvre a son nom, sur cette prise ; il est prevenu de l'echeance ;
--       l'equipe libre est pre-alertee (ni lui, ni le titulaire, ni un remplacant deja retenu :
--       private.remplacement_candidat). La direction : une sortie est deja signalee par private.as_sorties_enseignant ;
--       un remplacant jamais entre, pris apres l'alerte de la direction, l'est ici, une fois par personne et par seance.
--       Aucun eleve ne peut entrer (private.seance_sans_eleve) : rien ne s'ouvre.
--    b. Celui qui tient la seance revient (present sans interruption depuis le delai) : remplacement inutile pour ce
--       cycle, l'enseignant pret de ce cycle est prevenu. (Inchange.)
--    c. A l'echeance, toujours absent, avec un enseignant pret et encore candidat : il devient le remplacant (une prise
--       automatique de plus ; aucune absence declaree). (Inchange.)
--    La paie suit H13 sans changement : private.h13_mesures compte chaque enseignant de la seance a ses minutes de
--    presence reelle.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.remplacement_remplacant_passer(
  p_maintenant timestamptz, p_avert integer, p_perte integer, p_alerte integer)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_s record;
  v_dir record;
  v_cycle smallint;
  v_echeance timestamptz;
  v_pret uuid;
  v_effectif uuid;
  v_tient uuid;
  v_n integer;
  v_pre_alertes integer := 0;
  v_inutiles integer := 0;
  v_prises integer := 0;
  v_alertes integer := 0;
  v_erreurs integer := 0;
BEGIN
  IF p_maintenant IS NULL OR p_avert IS NULL OR p_perte IS NULL OR p_alerte IS NULL OR NOT (p_avert < p_perte) THEN
    RAISE EXCEPTION 'H27 : reglages du remplacement incoherents' USING ERRCODE = '22023';
  END IF;

  -- a. Le cycle de celui qui tient la seance s'ouvre.
  FOR v_s IN
    SELECT s.id, s.teacher_id, s.groupe_id, s.started_at, s.ended_at, g.libelle, g.timezone_iana,
           d.id AS remplacement_id, d.enseignant_remplacant_id AS remplacant, d.cree_le AS pris_le,
           pg_catalog.btrim(coalesce(t.first_name, '') || ' ' || coalesce(t.last_name, '')) AS enseignant
      FROM public.sessions s
      JOIN public.groupes g ON g.id = s.groupe_id AND g.ended_at IS NULL
      LEFT JOIN public.profiles t ON t.id = s.teacher_id
      CROSS JOIN LATERAL (
        SELECT r.id, r.evenement, r.enseignant_remplacant_id, r.cree_le
          FROM public.remplacements_seance r
         WHERE r.session_id = s.id
         ORDER BY r.cree_le DESC, r.id DESC
         LIMIT 1) d
     WHERE s.deleted_at IS NULL AND s.status IN ('planned', 'preflight', 'in_progress')
       AND NOT private.session_en_fermeture(s.started_at, s.groupe_id)
       AND s.teacher_id IS NOT NULL
       AND s.started_at + pg_catalog.make_interval(mins => p_avert) <= p_maintenant
       AND s.ended_at > p_maintenant
       AND d.evenement IN ('remplacement_pris', 'remplacement_designe_admin')
       AND d.enseignant_remplacant_id IS NOT NULL
       -- Le delai part de l'instant ou la seance a ete confiee : la prise, ou l'echeance du cycle qui l'a confiee (une
       -- prise automatique a lieu a cette echeance) ; jamais avant le debut.
       AND GREATEST(s.started_at, d.cree_le,
             (SELECT pg_catalog.max(pa.cree_le) + pg_catalog.make_interval(mins => p_perte - p_avert)
                FROM public.remplacements_preparation pa
               WHERE pa.session_id = s.id AND pa.evenement = 'pre_alerte'))
           + pg_catalog.make_interval(mins => p_avert) <= p_maintenant
       -- H28 : aucun cycle nomme encore ouvert sur la seance (celui de ce remplacant, du titulaire qui a repris la
       -- seance, ou d'un autre : un seul cycle a la fois).
       AND private.remplacement_cycle_remplacant_ouvert(s.id) IS NULL
     ORDER BY s.started_at, s.id
       FOR UPDATE OF s SKIP LOCKED
  LOOP
    BEGIN
      -- Relu sous le verrou de la seance : le meme dernier evenement, aucun cycle ouvert, personne de present.
      v_tient := private.c29_enseignant_effectif_session(v_s.id);
      IF v_tient IS NULL
         OR (SELECT r.id FROM public.remplacements_seance r
              WHERE r.session_id = v_s.id
              ORDER BY r.cree_le DESC, r.id DESC
              LIMIT 1) IS DISTINCT FROM v_s.remplacement_id
         OR private.remplacement_cycle_remplacant_ouvert(v_s.id) IS NOT NULL
         OR private.enseignant_present(v_s.id, v_tient, p_maintenant)
         OR private.enseignant_present(v_s.id, v_s.teacher_id, p_maintenant)
         OR private.enseignant_present(v_s.id, v_s.remplacant, p_maintenant)
         OR private.seance_sans_eleve(v_s.id) IS NOT NULL THEN
        CONTINUE;
      END IF;
      v_echeance := p_maintenant + pg_catalog.make_interval(mins => p_perte - p_avert);
      IF v_echeance >= v_s.ended_at THEN
        CONTINUE;
      END IF;
      v_cycle := private.remplacement_cycle(v_s.id) + 1;
      INSERT INTO public.remplacements_preparation
        (session_id, evenement, cycle, cree_le, enseignant_absent_id, remplacement_id)
      VALUES (v_s.id, 'pre_alerte', v_cycle, p_maintenant, v_tient, v_s.remplacement_id);
      INSERT INTO public.notifications (destinataire, evenement, params, destination)
      VALUES (v_tient, 'remplacement_avertissement',
              pg_catalog.jsonb_build_object('session_id', v_s.id, 'groupe_id', v_s.groupe_id,
                'minutes', (p_perte - p_avert)::text, 'cycle', v_cycle),
              '/enseignant/journee');
      INSERT INTO public.notifications (destinataire, evenement, params, destination)
      SELECT p.id, 'remplacement_pre_alerte',
             pg_catalog.jsonb_build_object('session_id', v_s.id, 'cycle', v_cycle),
             '/enseignant/journee/remplacements'
        FROM public.profiles p
       WHERE p.role = 'teacher' AND p.id <> v_s.teacher_id AND p.id <> v_tient
         AND p.account_status = 'active' AND p.deleted_at IS NULL
         AND private.remplacement_candidat(v_s.id, p.id);
      -- La direction, pour un remplacant jamais entre dans la salle de cette seance et pris apres son alerte de
      -- l'etape d (avant, l'etape d la previent deja que personne n'est dans la salle). Celui qui est sorti (le
      -- titulaire qui a repris la seance compris) l'est deja par private.as_sorties_enseignant : pas deux alertes pour
      -- un fait.
      IF v_s.pris_le > v_s.started_at + pg_catalog.make_interval(mins => p_alerte)
         AND NOT EXISTS (SELECT 1 FROM public.session_events e
                          WHERE e.session_id = v_s.id AND e.profile_id = v_tient
                            AND e.event_type = 'joined' AND e.server_ts <= p_maintenant) THEN
        FOR v_dir IN
          SELECT p.id, h.timezone
            FROM public.profiles p
            LEFT JOIN public.households h ON h.id = p.household_id
           WHERE p.role = 'admin' AND p.deleted_at IS NULL AND p.account_status = 'active'
             AND (p.access_until IS NULL OR p.access_until > pg_catalog.now())
        LOOP
          BEGIN
            v_n := private.push1_ajouter(v_dir.id, 'remplacement_personne_en_salle',
              pg_catalog.jsonb_build_object('session_id', v_s.id, 'portee', 'direction', 'cycle', v_cycle),
              '/admin/operations/planning', 'h27-remplacant:' || v_s.id::text || ':' || v_tient::text);
            v_alertes := v_alertes + coalesce(v_n, 0);
          EXCEPTION WHEN OTHERS THEN
            PERFORM private.push1_journaliser('remplacement_personne_en_salle', v_s.id::text, SQLSTATE);
          END;
          PERFORM public.courriel_enfiler(
            'classes', 'remplacement_personne_en_salle',
            public.courriel_adresse_profil(v_dir.id), v_dir.id,
            pg_catalog.jsonb_build_object(
              'session_id', v_s.id,
              'cycle', v_cycle,
              'classe', v_s.libelle,
              'enseignant', nullif(v_s.enseignant, ''),
              'debut_local', pg_catalog.to_char(
                v_s.started_at AT TIME ZONE coalesce(v_dir.timezone, v_s.timezone_iana, 'UTC'),
                'YYYY-MM-DD"T"HH24:MI:SS')),
            'h27-remplacant:' || v_s.id::text || ':' || v_tient::text || ':' || v_dir.id::text);
        END LOOP;
      END IF;
      PERFORM public.log_sensitive_access('replacement_pre_alert', 'remplacements_preparation',
        v_s.id::text, pg_catalog.jsonb_build_object('session_id', v_s.id, 'automatique', true,
          'avertissement_minutes', p_avert, 'perte_acces_minutes', p_perte, 'cycle', v_cycle,
          'echeance', v_echeance, 'remplacant_absent', v_tient <> v_s.teacher_id,
          'titulaire_absent', v_tient = v_s.teacher_id, 'remplacement_id', v_s.remplacement_id));
      v_pre_alertes := v_pre_alertes + 1;
    EXCEPTION WHEN OTHERS THEN
      v_erreurs := v_erreurs + 1;
      RAISE WARNING 'H28 : pre-alerte de la seance % (celui qui la tient est absent) impossible : %', v_s.id, SQLERRM;
    END;
  END LOOP;

  -- b. Celui qui tient la seance est revenu : remplacement inutile pour ce cycle.
  FOR v_s IN
    SELECT s.id, pa.cycle
      FROM public.sessions s
      JOIN public.remplacements_preparation pa
        ON pa.session_id = s.id AND pa.evenement = 'pre_alerte' AND pa.enseignant_absent_id IS NOT NULL
     WHERE s.deleted_at IS NULL AND s.status IN ('planned', 'preflight', 'in_progress')
       AND s.ended_at > p_maintenant
       AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation x
                        WHERE x.session_id = s.id AND x.evenement = 'remplacement_inutile' AND x.cycle = pa.cycle)
       AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation y
                        WHERE y.session_id = s.id AND y.cycle > pa.cycle)
       AND private.remplacement_preparation_vivante(s.id, pa.enseignant_absent_id)
       AND private.enseignant_revenu(s.id, private.c29_enseignant_effectif_session(s.id), p_maintenant)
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
      RAISE WARNING 'H27 : fin de pre-alerte du remplacant de la seance % impossible : %', v_s.id, SQLERRM;
    END;
  END LOOP;

  -- c. L'echeance du cycle nomme.
  FOR v_s IN
    SELECT s.id, s.teacher_id, pa.cycle, pa.enseignant_absent_id AS absent
      FROM public.sessions s
      JOIN public.groupes g ON g.id = s.groupe_id AND g.ended_at IS NULL
      JOIN public.remplacements_preparation pa
        ON pa.session_id = s.id AND pa.evenement = 'pre_alerte' AND pa.enseignant_absent_id IS NOT NULL
     WHERE s.deleted_at IS NULL AND s.status IN ('planned', 'preflight', 'in_progress')
       AND NOT private.session_en_fermeture(s.started_at, s.groupe_id)
       AND s.teacher_id IS NOT NULL
       AND s.ended_at > p_maintenant
       AND pa.cree_le + pg_catalog.make_interval(mins => p_perte - p_avert) <= p_maintenant
       AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation x
                        WHERE x.session_id = s.id AND x.evenement = 'remplacement_inutile' AND x.cycle = pa.cycle)
       AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation y
                        WHERE y.session_id = s.id AND y.cycle > pa.cycle)
       AND private.remplacement_preparation_vivante(s.id, pa.enseignant_absent_id)
     ORDER BY s.started_at, s.id
       FOR UPDATE OF s SKIP LOCKED
  LOOP
    BEGIN
      v_effectif := private.c29_enseignant_effectif_session(v_s.id);
      IF NOT private.remplacement_preparation_vivante(v_s.id, v_s.absent)
         OR private.enseignant_present(v_s.id, v_effectif, p_maintenant)
         OR private.enseignant_present(v_s.id, v_s.teacher_id, p_maintenant)
         OR private.seance_sans_eleve(v_s.id) IS NOT NULL
         OR EXISTS (SELECT 1 FROM public.remplacements_preparation x
                     WHERE x.session_id = v_s.id AND x.evenement = 'remplacement_inutile'
                       AND x.cycle = v_s.cycle) THEN
        CONTINUE;
      END IF;
      SELECT p.enseignant_id INTO v_pret FROM public.remplacements_preparation p
       WHERE p.session_id = v_s.id AND p.evenement = 'pret' AND p.cycle = v_s.cycle;
      IF v_pret IS NULL OR NOT private.remplacement_candidat(v_s.id, v_pret) THEN
        CONTINUE;
      END IF;
      INSERT INTO public.remplacements_seance
        (session_id, evenement, enseignant_titulaire_id, enseignant_remplacant_id,
         acteur_id, cle_idempotence, origine)
      VALUES (v_s.id, 'remplacement_pris', v_s.teacher_id, v_pret, v_pret,
              pg_catalog.md5('h27-remplacant-pris:' || v_s.id::text || ':' || v_s.cycle::text)::uuid, 'auto');
      PERFORM public.log_sensitive_access('replacement_claimed', 'remplacements_seance',
        v_s.id::text, pg_catalog.jsonb_build_object('session_id', v_s.id, 'automatique', true,
          'enseignant_pret', true, 'cycle', v_s.cycle, 'remplacant_absent', v_s.absent <> v_s.teacher_id,
          'titulaire_absent', v_s.absent = v_s.teacher_id));
      v_prises := v_prises + 1;
    EXCEPTION WHEN OTHERS THEN
      v_erreurs := v_erreurs + 1;
      RAISE WARNING 'H27 : nouveau remplacant de la seance % impossible : %', v_s.id, SQLERRM;
    END;
  END LOOP;

  RETURN pg_catalog.jsonb_build_object(
    'pre_alertes', v_pre_alertes, 'inutiles', v_inutiles, 'prises', v_prises,
    'alertes_direction', v_alertes, 'erreurs', v_erreurs);
END;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 5. La direction designe un remplacant : avant la seance (inchange), ou pendant la seance (H28) quand personne qui la
--    tient n'est present (SeanceTenue sinon). Jamais le titulaire, jamais un remplacant deja retenu pour cette seance
--    (RemplacantDejaRetenu), jamais sans eleve (H27). Pendant la seance, la designation remplace un remplacant absent ;
--    avant, une seance deja remplacee le reste (RemplacementDejaPris, inchange). Le declencheur de
--    public.remplacements_seance dit au remplacant d'entrer maintenant (portee remplacant_maintenant) et previent la
--    classe ; le cycle ouvert se ferme (private.remplacement_preparation_vivante).
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.designer_remplacant_admin(p_session_id uuid, p_remplacant_id uuid, p_cle_idempotence uuid, p_hors_genre boolean)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_session public.sessions%ROWTYPE;
  v_existing public.remplacements_seance%ROWTYPE;
  v_compatible boolean;
  v_en_cours boolean := false;
BEGIN
  IF NOT coalesce(private.a_capacite('seances.gerer'), false) THEN
    RAISE EXCEPTION 'RemplacementNonAutorise' USING ERRCODE = '42501';
  END IF;
  IF p_session_id IS NULL OR p_remplacant_id IS NULL OR p_cle_idempotence IS NULL
     OR p_hors_genre IS NULL THEN
    RAISE EXCEPTION 'RemplacementParametresInvalides' USING ERRCODE = '22023';
  END IF;
  SELECT * INTO v_existing FROM public.remplacements_seance
   WHERE acteur_id = auth.uid() AND cle_idempotence = p_cle_idempotence;
  IF FOUND THEN
    IF v_existing.session_id <> p_session_id OR v_existing.evenement <> 'remplacement_designe_admin'
       OR v_existing.enseignant_remplacant_id <> p_remplacant_id THEN
      RAISE EXCEPTION 'CleIdempotenceDejaUtilisee' USING ERRCODE = '23505';
    END IF;
    RETURN pg_catalog.jsonb_build_object('etat', 'designe', 'sessionId', p_session_id);
  END IF;
  SELECT * INTO v_session FROM public.sessions WHERE id = p_session_id FOR UPDATE;
  IF NOT FOUND OR v_session.deleted_at IS NOT NULL OR v_session.groupe_id IS NULL THEN
    RAISE EXCEPTION 'SeanceIndisponible' USING ERRCODE = 'P0002';
  END IF;
  -- H28 (19/12/2026) : a venir (inchange), ou commencee et encore a reprendre (private.remplacement_seance_en_cours).
  IF NOT (v_session.status = 'planned' AND v_session.started_at > pg_catalog.now()) THEN
    v_en_cours := private.remplacement_seance_en_cours(p_session_id, pg_catalog.now());
    IF NOT v_en_cours THEN
      RAISE EXCEPTION 'SeanceIndisponible' USING ERRCODE = 'P0002';
    END IF;
  END IF;
  -- H27 (19/12/2026) : une seance dont aucun eleve ne peut entrer n'a besoin d'aucun remplacant (H25 0 point 7, la
  -- regle de public.prendre_remplacement) ; elle suit H18-TER.
  IF private.seance_sans_eleve(p_session_id) IS NOT NULL THEN
    RAISE EXCEPTION 'RemplacementSansEleve' USING ERRCODE = '22023';
  END IF;
  SELECT * INTO v_existing FROM public.remplacements_seance
   WHERE session_id = p_session_id ORDER BY cree_le DESC, id DESC LIMIT 1;
  -- H28 : pendant la seance, seulement quand personne qui la tient n'est present (celui qui la tient, le titulaire, le
  -- dernier remplacant retenu) ; la presence reelle (private.enseignant_present).
  IF v_en_cours
     AND (coalesce(private.enseignant_present(p_session_id,
                     private.c29_enseignant_effectif_session(p_session_id), pg_catalog.now()), false)
          OR private.enseignant_present(p_session_id, v_session.teacher_id, pg_catalog.now())
          OR (v_existing.id IS NOT NULL
              AND v_existing.evenement IN ('remplacement_pris', 'remplacement_designe_admin')
              AND v_existing.enseignant_remplacant_id IS NOT NULL
              AND private.enseignant_present(p_session_id, v_existing.enseignant_remplacant_id,
                                             pg_catalog.now()))) THEN
    RAISE EXCEPTION 'SeanceTenue' USING ERRCODE = '22023';
  END IF;
  IF p_remplacant_id = v_session.teacher_id THEN
    RAISE EXCEPTION 'RemplacantIncompatible' USING ERRCODE = '22023';
  END IF;
  v_compatible := public.remplacement_enseignant_compatible(p_session_id, p_remplacant_id);
  IF NOT v_compatible
     AND NOT (p_hors_genre AND private.remplacant_eligible_sans_genre(p_session_id, p_remplacant_id)) THEN
    RAISE EXCEPTION 'RemplacantIncompatible' USING ERRCODE = '22023';
  END IF;
  -- R12, regle stricte : libre a l'instant exact de la seance.
  IF NOT private.remplacant_libre_a_l_heure(p_session_id, p_remplacant_id) THEN
    RAISE EXCEPTION 'RemplacantOccupe' USING ERRCODE = '22023';
  END IF;
  IF NOT v_en_cours AND v_existing.id IS NOT NULL
     AND v_existing.evenement IN ('remplacement_pris', 'remplacement_designe_admin') THEN
    RAISE EXCEPTION 'RemplacementDejaPris' USING ERRCODE = '23505';
  END IF;
  -- H28 : celui qui a deja ete retenu pour cette seance (et l'a laissee) ne la reprend pas (la regle de
  -- private.remplacement_candidat).
  IF EXISTS (SELECT 1 FROM public.remplacements_seance r
              WHERE r.session_id = p_session_id
                AND r.evenement IN ('remplacement_pris', 'remplacement_designe_admin')
                AND r.enseignant_remplacant_id = p_remplacant_id) THEN
    RAISE EXCEPTION 'RemplacantDejaRetenu' USING ERRCODE = '22023';
  END IF;
  INSERT INTO public.remplacements_seance
    (session_id, evenement, enseignant_titulaire_id, enseignant_remplacant_id,
     acteur_id, cle_idempotence, choix_hors_genre)
  VALUES (p_session_id, 'remplacement_designe_admin', v_session.teacher_id,
          p_remplacant_id, auth.uid(), p_cle_idempotence, NOT v_compatible);
  PERFORM public.log_sensitive_access('replacement_admin_assigned', 'remplacements_seance',
    p_session_id::text,
    pg_catalog.jsonb_build_object('session_id', p_session_id,
      'replacement_teacher_id', p_remplacant_id, 'choix_hors_genre', NOT v_compatible,
      'pendant_la_seance', v_en_cours));
  RETURN pg_catalog.jsonb_build_object('etat', 'designe', 'sessionId', p_session_id);
END;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 6. Les remplacants que la direction peut designer : la meme fenetre que la designation, jamais un remplacant deja
--    retenu pour cette seance.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.remplacants_possibles_seance(p_session_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_titulaire uuid;
BEGIN
  IF NOT coalesce(public.app_account_valid() AND public.app_role() = 'admin', false) THEN
    RAISE EXCEPTION 'RemplacementNonAutorise' USING ERRCODE = '42501';
  END IF;
  -- H28 (19/12/2026) : a venir, ou en cours et encore a reprendre (private.remplacement_seance_en_cours).
  SELECT s.teacher_id INTO v_titulaire FROM public.sessions s
   WHERE s.id = p_session_id AND s.deleted_at IS NULL AND s.groupe_id IS NOT NULL
     AND ((s.status = 'planned' AND s.started_at > pg_catalog.now())
          OR private.remplacement_seance_en_cours(s.id, pg_catalog.now()));
  IF NOT FOUND THEN
    RETURN '[]'::jsonb;
  END IF;
  RETURN coalesce((
    SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
             'enseignant_id', c.id, 'nom', c.nom, 'identifiant', c.immutable_id,
             'genre_compatible', c.compatible)
           ORDER BY c.compatible DESC, c.nom, c.id)
      FROM (
        SELECT p.id, p.immutable_id,
               pg_catalog.btrim(pg_catalog.concat_ws(' ', p.first_name, p.last_name)) AS nom,
               public.remplacement_enseignant_compatible(p_session_id, p.id) AS compatible
          FROM public.profiles p
         WHERE p.role = 'teacher'
           AND p.id <> v_titulaire
           -- H28 : jamais un remplacant deja retenu pour cette seance.
           AND NOT EXISTS (SELECT 1 FROM public.remplacements_seance r
                            WHERE r.session_id = p_session_id
                              AND r.evenement IN ('remplacement_pris', 'remplacement_designe_admin')
                              AND r.enseignant_remplacant_id = p.id)
           AND private.remplacant_eligible_sans_genre(p_session_id, p.id)
           AND private.remplacant_libre_a_l_heure(p_session_id, p.id)
         LIMIT 200
      ) c), '[]'::jsonb);
END;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 7. Le refus de la salle dit pourquoi au remplacant parti : la seance a ete confiee a un autre enseignant pendant son
--    absence (motif "confiee_autre"). Seulement a un enseignant qui a ete retenu pour cette seance (une prise ou une
--    designation a son nom), qui n'en est ni le titulaire, ni le dernier remplacant, ni celui qui la tient, tant que la
--    seance n'est ni finie, ni annulee, ni reportee. Le reste est inchange.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.motif_refus_salle(p_session_id uuid, p_profile_id uuid, p_eleve_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_seance    record;
  v_fenetre   int := public.app_config_int('join_window_minutes', 20);
  v_grace     int := public.app_config_int('grace_after_end_minutes', 15);
  v_foyer     uuid;
  v_qui       uuid;
  v_ouverture timestamptz;
  v_autorise  boolean := false;
  v_motif     text;
  v_a3_titulaire  uuid;
  v_a3_remplacant uuid;
  v_a3_premier    uuid;
begin
  if p_session_id is null or p_profile_id is null then
    return null;
  end if;

  select s.id, s.status, s.started_at, s.ended_at, s.join_opens_at, s.session_type
    into v_seance
    from public.sessions s
   where s.id = p_session_id
     and s.deleted_at is null;
  if not found then
    return null;
  end if;

  -- SNT (03/11/2026) : la seance non tenue est reportee ; le titulaire et
  -- tout remplacant de cette seance le lisent.
  if p_eleve_id is null
     and v_seance.status = 'teacher_absent'
     and exists (select 1 from public.seances_reportees r where r.session_id = p_session_id)
     and (exists (select 1 from public.sessions s3
                   where s3.id = p_session_id and s3.teacher_id = p_profile_id)
          or exists (select 1 from public.remplacements_seance r3
                      where r3.session_id = p_session_id
                        and r3.enseignant_remplacant_id = p_profile_id)) then
    return jsonb_build_object(
      'motif', 'seance_reportee',
      'fin_utc', v_seance.ended_at,
      'ouverture_utc', null,
      'grace_minutes', v_grace
    );
  end if;

  -- A3-bis (03/11/2026) : apres une prise, le premier des deux enseignants
  -- entre ferme la porte a l'autre, qui lit qui est entre.
  if p_eleve_id is null then
    select s2.teacher_id, x.enseignant_remplacant_id,
           private.a3bis_premier_entre(p_session_id, s2.teacher_id,
                                       x.enseignant_remplacant_id, x.cree_le)
      into v_a3_titulaire, v_a3_remplacant, v_a3_premier
      from public.sessions s2
      join lateral (
        select r.evenement, r.enseignant_remplacant_id, r.cree_le
          from public.remplacements_seance r
         where r.session_id = s2.id
         order by r.cree_le desc, r.id desc
         limit 1) x on true
     where s2.id = p_session_id
       and x.evenement in ('remplacement_pris', 'remplacement_designe_admin');
    if v_a3_premier is not null and v_a3_premier <> p_profile_id
       and p_profile_id in (v_a3_titulaire, v_a3_remplacant) then
      return jsonb_build_object(
        'motif', case when v_a3_premier = v_a3_titulaire
                      then 'titulaire_entre' else 'remplacant_entre' end,
        'fin_utc', v_seance.ended_at,
        'ouverture_utc', null,
        'grace_minutes', v_grace
      );
    end if;
  end if;

  -- H28 (19/12/2026) : le remplacant retenu qui n'est pas venu ou qui est sorti, et dont la seance a ete confiee a un
  -- autre enseignant pendant son absence, le lit (au lieu du refus generique "pas inscrit"). Il a eu droit a cette
  -- seance : la phrase ne revele rien qu'il ne sache.
  if p_eleve_id is null
     and v_seance.status in ('planned', 'preflight', 'in_progress')
     and exists (select 1 from public.remplacements_seance r4
                  where r4.session_id = p_session_id
                    and r4.evenement in ('remplacement_pris', 'remplacement_designe_admin')
                    and r4.enseignant_remplacant_id = p_profile_id)
     and not exists (select 1 from public.sessions s4
                      where s4.id = p_session_id and s4.teacher_id = p_profile_id)
     and (select r5.enseignant_remplacant_id
            from public.remplacements_seance r5
           where r5.session_id = p_session_id
           order by r5.cree_le desc, r5.id desc
           limit 1) is distinct from p_profile_id
     and private.c29_enseignant_effectif_session(p_session_id) is distinct from p_profile_id then
    return jsonb_build_object(
      'motif', 'confiee_autre',
      'fin_utc', v_seance.ended_at,
      'ouverture_utc', null,
      'grace_minutes', v_grace
    );
  end if;

  -- A3 (31/10/2026, 20261102500000) : le titulaire qui n'est pas entre a
  -- temps perd l'acces a la seance de ce jour (absence automatique). Le
  -- jeton le refuse ("acces a cette seance perdu") ; on le dit, au lieu du
  -- refus generique "la salle s'ouvre peu avant l'heure du cours" (prod du
  -- 01/11/2026, 18:16-18:24 UTC). Meme predicat que le refus du jeton.
  if p_eleve_id is null
     and private.remplacement_titulaire_ecarte(p_session_id, p_profile_id) then
    return jsonb_build_object(
      'motif', 'acces_perdu',
      'fin_utc', v_seance.ended_at,
      'ouverture_utc', null,
      'grace_minutes', v_grace
    );
  end if;

  -- Qui pouvait entrer. Exigence positive : sans preuve, aucun motif.
  if p_eleve_id is not null then
    -- Chemin du tuteur pour un eleve : meme preuve que
    -- `autoriser_jeton_video_eleve` (tuteur valide, eleve de son foyer).
    select p.household_id into v_foyer
      from public.profiles p
     where p.id = p_profile_id
       and p.role = 'guardian'
       and p.deleted_at is null
       and p.account_status in ('active', 'provisional_active');
    if v_foyer is not null and exists (
      select 1 from public.profiles e
       where e.id = p_eleve_id
         and e.role = 'student'
         and e.deleted_at is null
         and e.household_id = v_foyer
    ) then
      v_qui := p_eleve_id;
    end if;
  else
    v_qui := p_profile_id;
  end if;

  if v_qui is not null then
    v_autorise := exists (
      select 1 from public.session_participants sp
       where sp.session_id = p_session_id
         and sp.profile_id = v_qui
         and sp.deleted_at is null
    ) or (
      p_eleve_id is null
      and private.c29_enseignant_effectif_session(p_session_id) = p_profile_id
    );
  end if;
  if not v_autorise then
    return null;
  end if;

  v_ouverture := private.salle_ouverture(v_seance.session_type::text, v_seance.started_at, v_seance.join_opens_at, v_fenetre);
  -- SALLE-20-ENSEIGNANT (11/12/2026) : chacun lit SA porte. Ouverte pour lui : aucune heure a attendre ;
  -- l'enseignant, fermee : son heure (debut - 20).
  if now() < v_ouverture then
    if private.salle_porte_ouverte(p_session_id, v_seance.session_type::text, v_seance.started_at, v_ouverture,
         p_eleve_id is null
         and coalesce(private.salle_enseignant_effectif(p_session_id) = p_profile_id, false)) then
      v_ouverture := now();
    elsif p_eleve_id is null
          and coalesce(private.salle_enseignant_effectif(p_session_id) = p_profile_id, false) then
      v_ouverture := private.salle_ouverture_enseignant(v_seance.session_type::text, v_seance.started_at, v_ouverture);
    end if;
  end if;

  if v_seance.status = 'teacher_absent'
     and exists (select 1 from public.seances_reportees r where r.session_id = p_session_id) then
    -- SNT (03/11/2026).
    v_motif := 'seance_reportee';
  elsif v_seance.status in ('canceled', 'canceled_late') then
    v_motif := 'annulee';
  elsif v_seance.status = 'ended'
     or now() + interval '1 second' >= v_seance.ended_at + make_interval(mins => v_grace) then
    v_motif := 'terminee';
  elsif now() < v_ouverture then
    v_motif := 'pas_encore_ouverte';
  else
    return null;
  end if;

  return jsonb_build_object(
    'motif', v_motif,
    'fin_utc', v_seance.ended_at,
    'ouverture_utc', v_ouverture,
    'grace_minutes', v_grace
  );
end;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 7 bis. Le fuseau sans lire la vue des fuseaux (pilote, 19/12/2026, ajout au lot). En production, une lecture de
--    pg_catalog.pg_timezone_names coute environ 300 ms (pg_stat_statements : 284 appels, 296 ms en moyenne) ; or
--    private.absence_fuseau est sur le chemin des alertes de remplacement (private.seance_debut_local,
--    private.enseignant_heure_mecque, public.declarer_absence_periode, public.mes_absences_periode). Ces deux
--    fonctions sont les dernieres a la lire en dehors de app_private.fuseau_connu (20261120200500 : table figee
--    d'abord, repli sur la vue pour un nom absent, NULL = faux) ; elles passent par elle, comme les quinze autres.
--    Comportement inchange : un fuseau inconnu ou absent donne toujours La Mecque.
--    a. private.absence_fuseau : CREATE OR REPLACE, meme signature, memes droits (postgres seul).
--    b. public.whatsapp_modeles_eleve : remplacee PAR ANCRE (le motif de 20261120200500) : la seule lecture de la vue
--       devient une selection du meme nom gardee par app_private.fuseau_connu, meme repli ; l'ancre est trouvee une
--       seule fois et l'ancre remise a sa place redonne exactement l'ancienne definition. CREATE OR REPLACE garde le
--       proprietaire et les droits (authenticated seul).
--    Les preflights de H23 (20261220300000) et H25 (20261220700000) lisent l'empreinte de private.absence_fuseau
--    d'avant ce lot : ils sont installes avant lui et ne se rejouent pas apres.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.absence_fuseau(p_enseignant uuid)
RETURNS text
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce(
    (SELECT tp.timezone_iana FROM public.teacher_profiles tp
      WHERE tp.profile_id = p_enseignant
        AND app_private.fuseau_connu(tp.timezone_iana)),
    'Asia/Riyadh');
$function$;
ALTER FUNCTION private.absence_fuseau(uuid) OWNER TO postgres;
REVOKE ALL ON FUNCTION private.absence_fuseau(uuid) FROM PUBLIC, anon, authenticated, service_role, agent_ro;

DO $whatsapp$
DECLARE
  v_f constant pg_catalog.regprocedure := 'public.whatsapp_modeles_eleve(uuid,text)'::pg_catalog.regprocedure;
  v_avant constant text := $a1$  SELECT z.name INTO v_fuseau FROM pg_catalog.pg_timezone_names z
   WHERE z.name = coalesce(
     nullif(v_cand.fuseau_iana, ''),
     (SELECT nullif(h.timezone, '') FROM public.households h WHERE h.id = coalesce(v_contact.household_id, v_eleve.household_id)),
     (SELECT c.value #>> '{}' FROM public.app_config c WHERE c.key = 'fuseau_academie'));$a1$;
  v_apres constant text := $a2$  SELECT x.nom INTO v_fuseau FROM (SELECT coalesce(
     nullif(v_cand.fuseau_iana, ''),
     (SELECT nullif(h.timezone, '') FROM public.households h WHERE h.id = coalesce(v_contact.household_id, v_eleve.household_id)),
     (SELECT c.value #>> '{}' FROM public.app_config c WHERE c.key = 'fuseau_academie')) AS nom) x
   WHERE app_private.fuseau_connu(x.nom);$a2$;
  v_ancien text := pg_catalog.pg_get_functiondef(v_f);
  v_nouveau text;
  v_n integer;
BEGIN
  IF pg_catalog.strpos(v_ancien, v_avant) = 0 AND pg_catalog.strpos(v_ancien, v_apres) > 0 THEN
    RAISE NOTICE 'H28 : public.whatsapp_modeles_eleve est deja remplacee';
    RETURN;
  END IF;
  v_n := (pg_catalog.length(v_ancien) - pg_catalog.length(pg_catalog.replace(v_ancien, v_avant, '')))
         / pg_catalog.length(v_avant);
  IF v_n <> 1 THEN
    RAISE EXCEPTION 'H28 : ancre de public.whatsapp_modeles_eleve trouvee % fois au lieu de 1', v_n;
  END IF;
  v_nouveau := pg_catalog.replace(v_ancien, v_avant, v_apres);
  IF pg_catalog.replace(v_nouveau, v_apres, v_avant) <> v_ancien THEN
    RAISE EXCEPTION 'H28 : le remplacement de public.whatsapp_modeles_eleve ne se reverse pas a l''identique';
  END IF;
  EXECUTE v_nouveau;
END
$whatsapp$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 8. Droits : jamais a PUBLIC ni a anon ; agent_ro jamais ; le seul role utile.
-- ---------------------------------------------------------------------------------------------------------------------
REVOKE ALL ON FUNCTION private.remplacement_preparation_vivante(uuid,uuid) FROM PUBLIC, anon, authenticated, agent_ro;
REVOKE ALL ON FUNCTION private.remplacement_seance_en_cours(uuid,timestamptz) FROM PUBLIC, anon, authenticated, agent_ro;
REVOKE ALL ON FUNCTION private.remplacement_remplacant_passer(timestamptz,integer,integer,integer) FROM PUBLIC, anon, authenticated, agent_ro;
REVOKE ALL ON FUNCTION public.designer_remplacant_admin(uuid,uuid,uuid,boolean) FROM PUBLIC, anon, authenticated, agent_ro;
GRANT EXECUTE ON FUNCTION public.designer_remplacant_admin(uuid,uuid,uuid,boolean) TO authenticated;
REVOKE ALL ON FUNCTION public.remplacants_possibles_seance(uuid) FROM PUBLIC, anon, authenticated, agent_ro;
GRANT EXECUTE ON FUNCTION public.remplacants_possibles_seance(uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.motif_refus_salle(uuid,uuid,uuid) FROM PUBLIC, anon, authenticated, agent_ro;
GRANT EXECUTE ON FUNCTION public.motif_refus_salle(uuid,uuid,uuid) TO service_role;

-- ---------------------------------------------------------------------------------------------------------------------
-- 9. Postflight : les corps installes sont ceux de ce fichier ; aucun client n'execute une fonction privee ; anon
--    n'execute rien ; la colonne et sa contrainte sont la.
--    apres :
--      34c1062d78c12ac61eaf04c4f7c9022d  private.remplacement_preparation_vivante(uuid,uuid)
--      10f8df6be6eabdc9cd51d72ccccfed56  private.remplacement_remplacant_passer(timestamptz,integer,integer,integer)
--      93f62078506626698efda9138af9664f  public.designer_remplacant_admin(uuid,uuid,uuid,boolean)
--      eb8cdaf775d4a24d419b2443c46efd87  public.remplacants_possibles_seance(uuid)
--      411f5121d82744863716dbd3c770db73  public.motif_refus_salle(uuid,uuid,uuid)
--      f7a236cd4a12978124a40d6153c233db  private.remplacement_seance_en_cours(uuid,timestamptz) (nouvelle)
--      589cf67ddaa6e679e2e5d2a6c186ee45  private.absence_fuseau(uuid)
--      70103765e805109369f3034a9b7cfdfd  public.whatsapp_modeles_eleve(uuid,text)
--    et seule app_private.fuseau_connu lit encore la vue des fuseaux (public, private, app_private).
-- ---------------------------------------------------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_f record;
BEGIN
  FOR v_f IN
    SELECT * FROM (VALUES
      ('private.remplacement_preparation_vivante(uuid,uuid)', '34c1062d78c12ac61eaf04c4f7c9022d'),
      ('private.remplacement_remplacant_passer(timestamptz,integer,integer,integer)', '10f8df6be6eabdc9cd51d72ccccfed56'),
      ('public.designer_remplacant_admin(uuid,uuid,uuid,boolean)', '93f62078506626698efda9138af9664f'),
      ('public.remplacants_possibles_seance(uuid)', 'eb8cdaf775d4a24d419b2443c46efd87'),
      ('public.motif_refus_salle(uuid,uuid,uuid)', '411f5121d82744863716dbd3c770db73'),
      ('private.remplacement_seance_en_cours(uuid,timestamptz)', 'f7a236cd4a12978124a40d6153c233db'),
      ('private.absence_fuseau(uuid)', '589cf67ddaa6e679e2e5d2a6c186ee45'),
      ('public.whatsapp_modeles_eleve(uuid,text)', '70103765e805109369f3034a9b7cfdfd')
    ) AS x(sig, apres)
  LOOP
    IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p
         WHERE p.oid = pg_catalog.to_regprocedure(v_f.sig)) IS DISTINCT FROM v_f.apres THEN
      RAISE EXCEPTION 'H28 postflight : corps inattendu pour %', v_f.sig;
    END IF;
  END LOOP;
  FOR v_f IN
    SELECT p.oid::regprocedure AS sig, n.nspname, p.prosecdef, p.proconfig
      FROM pg_catalog.pg_proc p JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
     WHERE p.oid IN (
       pg_catalog.to_regprocedure('private.remplacement_preparation_vivante(uuid,uuid)'),
       pg_catalog.to_regprocedure('private.remplacement_seance_en_cours(uuid,timestamptz)'),
       pg_catalog.to_regprocedure('private.remplacement_remplacant_passer(timestamptz,integer,integer,integer)'),
       pg_catalog.to_regprocedure('public.designer_remplacant_admin(uuid,uuid,uuid,boolean)'),
       pg_catalog.to_regprocedure('public.remplacants_possibles_seance(uuid)'),
       pg_catalog.to_regprocedure('public.motif_refus_salle(uuid,uuid,uuid)'),
       pg_catalog.to_regprocedure('private.absence_fuseau(uuid)'),
       pg_catalog.to_regprocedure('public.whatsapp_modeles_eleve(uuid,text)')
     )
  LOOP
    IF NOT v_f.prosecdef OR NOT coalesce('search_path=""' = ANY (v_f.proconfig), false) THEN
      RAISE EXCEPTION 'H28 postflight : % sans SECURITY DEFINER ou sans search_path vide', v_f.sig;
    END IF;
    IF pg_catalog.has_function_privilege('anon', v_f.sig, 'EXECUTE') THEN
      RAISE EXCEPTION 'H28 postflight : % ouverte a anon', v_f.sig;
    END IF;
    IF v_f.nspname = 'private' AND pg_catalog.has_function_privilege('authenticated', v_f.sig, 'EXECUTE') THEN
      RAISE EXCEPTION 'H28 postflight : % ouverte a un client', v_f.sig;
    END IF;
  END LOOP;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_attribute
                  WHERE attrelid = 'public.remplacements_preparation'::regclass
                    AND attname = 'remplacement_id' AND NOT attisdropped)
     OR NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint
                     WHERE conname = 'remplacements_preparation_remplacement_check') THEN
    RAISE EXCEPTION 'H28 postflight : colonne remplacement_id ou sa contrainte absente';
  END IF;
  -- 7 bis : les droits de avant (absence_fuseau : postgres seul ; whatsapp_modeles_eleve : authenticated seul), et
  -- plus aucune lecture de la vue des fuseaux hors de app_private.fuseau_connu.
  IF pg_catalog.has_function_privilege('service_role', 'private.absence_fuseau(uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('service_role', 'public.whatsapp_modeles_eleve(uuid,text)', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.whatsapp_modeles_eleve(uuid,text)', 'EXECUTE')
     OR pg_catalog.pg_get_userbyid((SELECT p.proowner FROM pg_catalog.pg_proc p
                                     WHERE p.oid = 'public.whatsapp_modeles_eleve(uuid,text)'::pg_catalog.regprocedure))
        IS DISTINCT FROM 'postgres' THEN
    RAISE EXCEPTION 'H28 postflight : droits de private.absence_fuseau ou de public.whatsapp_modeles_eleve changes';
  END IF;
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_proc p JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
              WHERE p.prosrc ILIKE '%pg_timezone_names%' AND n.nspname IN ('public', 'private', 'app_private')
                AND p.oid <> 'app_private.fuseau_connu(text)'::pg_catalog.regprocedure) THEN
    RAISE EXCEPTION 'H28 postflight : une fonction lit encore la vue des fuseaux hors de app_private.fuseau_connu';
  END IF;
END
$postflight$;
