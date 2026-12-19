-- H27 (pilote, 19/12/2026) : le remplacement tient jusqu'au bout.
--
-- Ce qui change (chaine de chaque point : docs/current/HARMONISATION-2026-12-17/H27-REMPLACEMENT-BOUT.md) :
--   1. Le remplacant retenu qui ne vient pas, ou qui sort plus que salle.sorties.delai_secondes, est traite comme le
--      titulaire (H2 point 6, H17 5.3) : son cycle s'ouvre a son nom (public.remplacements_preparation, colonne
--      ajoutee enseignant_absent_id), il est averti, l'equipe libre est pre-alertee (ni le titulaire ni un remplacant
--      deja retenu), l'enseignant pret le remplace a l'echeance ; la direction est prevenue (sortie : deja par
--      private.as_sorties_enseignant ; jamais entre : ici). Aucun eleve ne peut entrer : rien ne s'ouvre. La paie
--      (H13, private.h13_mesures) compte deja chaque enseignant a ses minutes : aucun calcul nouveau.
--   2. Sans eleve, aucune designation : public.designer_remplacant_admin refuse (RemplacementSansEleve, 22023) ;
--      private.remplacement_choisir ne designe personne (H25 0 point 7).
--   3. La notification "seance annulee" porte son motif (motif_annulation_code, motif_annulation), la regle des
--      ecrans (H26 6) ; public.push_reserver le rend au travailleur des push (motif_code).
--   4. Le repli par courriel (H15) tient compte de la categorie de push coupee par la personne (H17 5.9) :
--      private.push_marche(uuid, text), private.courriel_repli_sans_push.
--
-- Fonctions remplacees (CREATE OR REPLACE, corps de main recopie puis retouche), md5(prosrc) avant -> apres : voir le
-- preflight et le postflight. Fonctions nouvelles : private.remplacement_preparation_vivante,
-- private.remplacement_cycle_remplacant_ouvert, private.remplacement_remplacant_passer, private.seance_motif_annulation,
-- private.push_marche(uuid, text).
--
-- ASCII seulement (les deux phrases accentuees de private.remplacement_auto_passer sont ecrites en echappements
-- Unicode, U&'...', la meme valeur stockee). Aucun mot d'effacement. Aucune donnee de personne ecrite. Sans BEGIN ni
-- COMMIT de premier niveau. Rejouable.


-- ---------------------------------------------------------------------------------------------------------------------
-- 0. Preflight : chaque fonction remplacee a le corps de main (md5 de prosrc, base locale apres toutes les migrations
--    de main, 19/12/2026), ou deja celui de ce lot ; les fonctions et tables lues existent. Relu en production le
--    19/12/2026 (lecture seule) : les memes empreintes, sauf public.designer_remplacant_admin, dont le corps installe
--    est celui de main sans la ligne de commentaire "R12, regle stricte" (meme code) : ses deux empreintes sont admises.
--    avant :
--      4382345f7f5767c3dd4e240028884629  private.remplacement_auto_passer(timestamptz)
--      fe5102cdfffc19facc4433255470dad0  private.remplacement_candidat(uuid,uuid)
--      f756bd97d4e38865b2bbac8ca84e188c  public.designer_remplacant_admin(uuid,uuid,uuid,boolean) (production : 10020d9d5b3f2ad5cdc29e3be48e127b)
--      5a44abfb08fc7f4fcce3a5c0e96d959b  private.remplacement_choisir(uuid)
--      c90fb302b094c20c864d9251b13d8db4  private.courriel_repli_sans_push(text,uuid)
--      e95a724188db846c527de3b730351959  private.notifier_classe(uuid,text,uuid,timestamptz,uuid[],uuid[],boolean)
--      dec115f50c917bcb463e52e9d952422d  public.push_reserver(integer)
--      0a03fb75c4efda59d3117b9055b66e5d  public.se_declarer_pret_remplacement(uuid)
--      278da7122c6ef54700708520b127d564  private.remplacement_choisir_pret(uuid)
--      c6cc35567fda309b51744d19c6af29de  private.remplacement_fenetres_passer()
--      6d9c580a960d0705488622ac78fb4a13  public.offres_remplacement()
--      59eef0858ac6d3f7b5ffce304b4477c3  public.salle_etat_attente(uuid)
-- ---------------------------------------------------------------------------------------------------------------------
DO $preflight$
DECLARE
  v_md5 text;
  v_f record;
BEGIN
  IF pg_catalog.to_regprocedure('private.seance_sans_eleve(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.enseignant_present(uuid,uuid,timestamptz)') IS NULL
     OR pg_catalog.to_regprocedure('private.enseignant_revenu(uuid,uuid,timestamptz)') IS NULL
     OR pg_catalog.to_regprocedure('private.c29_enseignant_effectif_session(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.push_marche(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.h13_mesures(uuid)') IS NULL
     OR pg_catalog.to_regclass('public.push_preferences') IS NULL
     OR pg_catalog.to_regclass('private.push_evenements') IS NULL
     OR pg_catalog.to_regclass('public.seances_sans_eleve') IS NULL THEN
    RAISE EXCEPTION 'H27 preflight : H2, H13, H15, H18-BIS ou H25 manquent';
  END IF;
  FOR v_f IN
    SELECT * FROM (VALUES
      ('private.remplacement_auto_passer(timestamptz)', '4382345f7f5767c3dd4e240028884629', '4382345f7f5767c3dd4e240028884629', '02a2e0699aac0178a3c2bec4f7472ce6'),
      ('private.remplacement_candidat(uuid,uuid)', 'fe5102cdfffc19facc4433255470dad0', 'fe5102cdfffc19facc4433255470dad0', '14ce0cbbe015050c12192fe8dce306cb'),
      ('public.designer_remplacant_admin(uuid,uuid,uuid,boolean)', 'f756bd97d4e38865b2bbac8ca84e188c', '10020d9d5b3f2ad5cdc29e3be48e127b', 'a3acd131121a831a3fbf51cb4729d8a9'),
      ('private.remplacement_choisir(uuid)', '5a44abfb08fc7f4fcce3a5c0e96d959b', '5a44abfb08fc7f4fcce3a5c0e96d959b', '8b2840b5547883e3ee4d166223bb2d06'),
      ('private.courriel_repli_sans_push(text,uuid)', 'c90fb302b094c20c864d9251b13d8db4', 'c90fb302b094c20c864d9251b13d8db4', 'f8c400b0ff0a20d20b97db5cbad3ad91'),
      ('private.notifier_classe(uuid,text,uuid,timestamptz,uuid[],uuid[],boolean)', 'e95a724188db846c527de3b730351959', 'e95a724188db846c527de3b730351959', '422172208fb624303c89e4989523e219'),
      ('public.push_reserver(integer)', 'dec115f50c917bcb463e52e9d952422d', 'dec115f50c917bcb463e52e9d952422d', '509daebbda82b1f607a467a676ec5b49'),
      ('public.se_declarer_pret_remplacement(uuid)', '0a03fb75c4efda59d3117b9055b66e5d', '0a03fb75c4efda59d3117b9055b66e5d', '2077abd8568ae7b9dee66bcb6eb94b86'),
      ('private.remplacement_choisir_pret(uuid)', '278da7122c6ef54700708520b127d564', '278da7122c6ef54700708520b127d564', '60f1532e7c35e2c836814f6404b22937'),
      ('private.remplacement_fenetres_passer()', 'c6cc35567fda309b51744d19c6af29de', 'c6cc35567fda309b51744d19c6af29de', 'ed733a4d1ea9555c578a5008cb789af6'),
      ('public.offres_remplacement()', '6d9c580a960d0705488622ac78fb4a13', '6d9c580a960d0705488622ac78fb4a13', '10b8685ac537a49a7d1096a2e1e17367'),
      ('public.salle_etat_attente(uuid)', '59eef0858ac6d3f7b5ffce304b4477c3', '59eef0858ac6d3f7b5ffce304b4477c3', 'bca6855f6ad7673a621bc0ede40aabc6')
    ) AS x(sig, avant, avant_production, apres)
  LOOP
    SELECT pg_catalog.md5(p.prosrc) INTO v_md5 FROM pg_catalog.pg_proc p
     WHERE p.oid = pg_catalog.to_regprocedure(v_f.sig);
    IF v_md5 IS NULL OR v_md5 NOT IN (v_f.avant, v_f.avant_production, v_f.apres) THEN
      RAISE EXCEPTION 'H27 preflight : corps inattendu pour % (md5 prosrc %), relire la production', v_f.sig, v_md5;
    END IF;
  END LOOP;
END
$preflight$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 1. La verite sur l'objet : le cycle d'un remplacant absent porte son nom (qui), son evenement pre_alerte et son numero
--    de cycle (quoi), son instant cree_le (depuis quand). NULL : le cycle du titulaire (toutes les lignes d'avant).
--    Colonne ajoutee, aucune donnee ecrite.
-- ---------------------------------------------------------------------------------------------------------------------
ALTER TABLE public.remplacements_preparation
  ADD COLUMN IF NOT EXISTS enseignant_absent_id uuid REFERENCES public.profiles(id);

DO $contrainte$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint
                  WHERE conname = 'remplacements_preparation_absent_check'
                    AND conrelid = 'public.remplacements_preparation'::regclass) THEN
    ALTER TABLE public.remplacements_preparation
      ADD CONSTRAINT remplacements_preparation_absent_check
      CHECK (enseignant_absent_id IS NULL OR evenement = 'pre_alerte');
  END IF;
END
$contrainte$;

COMMENT ON COLUMN public.remplacements_preparation.enseignant_absent_id IS
  'H27 (19/12/2026) : sur une pre_alerte, le remplacant retenu qui n''est pas venu ou qui est sorti plus que '
  'salle.sorties.delai_secondes ; NULL pour le cycle du titulaire.';

-- ---------------------------------------------------------------------------------------------------------------------
-- 2. Un cycle de preparation est-il encore celui de la seance ?
--    Cycle du titulaire (p_absent NULL) : aucun evenement de remplacement sur la seance (regle de H2, inchangee).
--    Cycle d'un remplacant : le dernier evenement de la seance est encore sa prise (ou sa designation).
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
      SELECT r.evenement IN ('remplacement_pris', 'remplacement_designe_admin')
             AND r.enseignant_remplacant_id = p_absent
        FROM public.remplacements_seance r
       WHERE r.session_id = p_session
       ORDER BY r.cree_le DESC, r.id DESC
       LIMIT 1), false)
  END;
$function$;

-- Le cycle ouvert d'un remplacant absent : l'instant de sa pre-alerte, NULL s'il n'y en a pas.
CREATE OR REPLACE FUNCTION private.remplacement_cycle_remplacant_ouvert(p_session uuid)
RETURNS timestamptz
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT pa.cree_le
    FROM public.remplacements_preparation pa
   WHERE pa.session_id = p_session AND pa.evenement = 'pre_alerte'
     AND pa.enseignant_absent_id IS NOT NULL
     AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation x
                      WHERE x.session_id = p_session AND x.evenement = 'remplacement_inutile'
                        AND x.cycle = pa.cycle)
     AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation y
                      WHERE y.session_id = p_session AND y.cycle > pa.cycle)
     AND private.remplacement_preparation_vivante(p_session, pa.enseignant_absent_id)
   ORDER BY pa.cycle DESC
   LIMIT 1;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 3. Le motif d'une seance annulee, avec la regle des vues mes_seances_v et mes_seances_enseignant_v et de
--    public.salle_etat_attente (ELV-2, 20261220400000) : un code quand l'application a annule ou que la classe a ete
--    fermee, sinon le texte de la direction tel qu'elle l'a ecrit. {} quand rien n'est ecrit.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.seance_motif_annulation(p_session uuid)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
           'code', CASE
             WHEN sse.motif IS NOT NULL THEN sse.motif
             WHEN g.nature_fermeture IS NOT NULL AND s.motif_annulation LIKE 'fermeture de la classe (%'
               THEN 'classe_fermee'
           END,
           'motif', CASE
             WHEN sse.motif IS NOT NULL THEN NULL
             WHEN g.nature_fermeture IS NOT NULL AND s.motif_annulation LIKE 'fermeture de la classe (%' THEN
               CASE WHEN pg_catalog.strpos(s.motif_annulation, ') : ') > 0
                    THEN NULLIF(pg_catalog.btrim(pg_catalog.substr(s.motif_annulation,
                           pg_catalog.strpos(s.motif_annulation, ') : ') + 4)), '') END
             ELSE NULLIF(pg_catalog.btrim(s.motif_annulation), '')
           END))
    FROM public.sessions s
    LEFT JOIN public.groupes g ON g.id = s.groupe_id
    LEFT JOIN public.seances_sans_eleve sse ON sse.session_id = s.id
   WHERE s.id = p_session;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 4. Le push marche-t-il pour cette alerte ? (H17 5.9) Le push de la personne marche (private.push_marche, inchangee)
--    ET la categorie de l'alerte n'est pas coupee dans ses preferences (public.push_preferences ; categorie lue dans
--    private.push_evenements, 'classes' par defaut, la regle de private.push_depuis_notification). p_evenement peut
--    porter une portee ("modele:portee") : seule la partie avant les deux-points compte.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.push_marche(p_profil uuid, p_evenement text)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT private.push_marche(p_profil)
     AND NOT EXISTS (
       SELECT 1 FROM public.push_preferences pp
        WHERE pp.profile_id = p_profil AND NOT pp.actif
          AND pp.categorie = coalesce(
                (SELECT e.categorie FROM private.push_evenements e
                  WHERE e.evenement = pg_catalog.split_part(coalesce(p_evenement, ''), ':', 1)),
                'classes'));
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 5. Le candidat d'un remplacement : jamais le titulaire (inchange), jamais un remplacant deja retenu pour cette seance
--    (H27 : celui qui est parti ou qui n'est pas venu ne reprend pas la seance qu'il a laissee). Une seule definition,
--    lue par la pre-alerte, le "pret", le choix, les offres et la proposition.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.remplacement_candidat(p_session_id uuid, p_teacher_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT EXISTS (SELECT 1 FROM public.sessions s
                  WHERE s.id = p_session_id AND s.teacher_id <> p_teacher_id)
     AND NOT EXISTS (SELECT 1 FROM public.remplacements_seance r
                      WHERE r.session_id = p_session_id
                        AND r.evenement IN ('remplacement_pris', 'remplacement_designe_admin')
                        AND r.enseignant_remplacant_id = p_teacher_id)
     AND private.remplacant_eligible_sans_genre(p_session_id, p_teacher_id)
     AND private.remplacant_libre_a_l_heure(p_session_id, p_teacher_id);
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 6. Le remplacant retenu est traite comme le titulaire (H2 point 6, H17 5.3). Appelee par
--    private.remplacement_auto_passer a chaque minute, avec les memes reglages ; meme circuit, memes tables, memes
--    regles (la pre-alerte aux seuls enseignants candidats, le rang par genre puis langue dans la fenetre de priorite,
--    l'enseignant pret retenu par private.remplacement_choisir_pret).
--    a. La seance a un remplacant retenu (dernier evenement : prise ou designation), c'est lui qui la tient
--       (private.c29_enseignant_effectif_session), et depuis remplacement.avertissement_minutes apres le plus tard du
--       debut, de sa prise et de l'echeance du dernier cycle (la prise automatique), il n'est pas present (jamais
--       entre, ou sorti depuis plus de salle.sorties.delai_secondes : private.enseignant_present) ; le titulaire non
--       plus. Un cycle s'ouvre a son nom ; il est prevenu de l'echeance
--       (la phrase du titulaire) ; l'equipe libre est pre-alertee (ni le titulaire, ni un remplacant deja retenu). La
--       direction : un remplacant sorti est deja signale par private.as_sorties_enseignant ; un remplacant jamais entre,
--       pris apres l'alerte de la direction (remplacement.alerte_direction_minutes), l'est ici, comme a l'etape d.
--       Aucun eleve ne peut entrer (private.seance_sans_eleve) : rien ne s'ouvre (H18-BIS, H18-TER).
--    b. Celui qui tient la seance revient (present sans interruption depuis le delai) : remplacement inutile pour ce
--       cycle, l'enseignant pret de ce cycle est prevenu.
--    c. A l'echeance (pre-alerte + perte - avertissement, la regle du titulaire sorti), toujours absent, avec un
--       enseignant pret et encore candidat : il devient le remplacant (une prise automatique de plus ; aucune absence
--       declaree, le titulaire n'est pas en cause). Sans enseignant pret, l'offre reste ouverte jusqu'a T + seance non
--       tenue (etape e, inchangee).
--    La paie suit H13 sans changement : private.h13_mesures compte chaque enseignant de la seance a ses minutes de
--    presence reelle, le remplacant parti les siennes, le nouveau les siennes.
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

  -- a. Le cycle du remplacant absent s'ouvre.
  FOR v_s IN
    SELECT s.id, s.teacher_id, s.groupe_id, s.started_at, s.ended_at, g.libelle, g.timezone_iana,
           d.enseignant_remplacant_id AS remplacant, d.cree_le AS pris_le,
           pg_catalog.btrim(coalesce(t.first_name, '') || ' ' || coalesce(t.last_name, '')) AS enseignant
      FROM public.sessions s
      JOIN public.groupes g ON g.id = s.groupe_id AND g.ended_at IS NULL
      LEFT JOIN public.profiles t ON t.id = s.teacher_id
      CROSS JOIN LATERAL (
        SELECT r.evenement, r.enseignant_remplacant_id, r.cree_le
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
       -- Le delai du remplacant part de l'instant ou la seance lui est confiee : sa prise, ou l'echeance du cycle qui la
       -- lui a confiee (une prise automatique a lieu a cette echeance) ; jamais avant le debut.
       AND GREATEST(s.started_at, d.cree_le,
             (SELECT pg_catalog.max(pa.cree_le) + pg_catalog.make_interval(mins => p_perte - p_avert)
                FROM public.remplacements_preparation pa
               WHERE pa.session_id = s.id AND pa.evenement = 'pre_alerte'))
           + pg_catalog.make_interval(mins => p_avert) <= p_maintenant
       AND NOT EXISTS (
         SELECT 1 FROM public.remplacements_preparation pa
          WHERE pa.session_id = s.id AND pa.evenement = 'pre_alerte'
            AND pa.enseignant_absent_id = d.enseignant_remplacant_id
            AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation x
                             WHERE x.session_id = s.id AND x.evenement = 'remplacement_inutile'
                               AND x.cycle = pa.cycle))
     ORDER BY s.started_at, s.id
       FOR UPDATE OF s SKIP LOCKED
  LOOP
    BEGIN
      -- Relu sous le verrou de la seance.
      IF NOT private.remplacement_preparation_vivante(v_s.id, v_s.remplacant)
         OR private.remplacement_cycle_remplacant_ouvert(v_s.id) IS NOT NULL
         OR private.c29_enseignant_effectif_session(v_s.id) IS DISTINCT FROM v_s.remplacant
         OR private.enseignant_present(v_s.id, v_s.remplacant, p_maintenant)
         OR private.enseignant_present(v_s.id, v_s.teacher_id, p_maintenant)
         OR private.seance_sans_eleve(v_s.id) IS NOT NULL THEN
        CONTINUE;
      END IF;
      v_echeance := p_maintenant + pg_catalog.make_interval(mins => p_perte - p_avert);
      IF v_echeance >= v_s.ended_at THEN
        CONTINUE;
      END IF;
      v_cycle := private.remplacement_cycle(v_s.id) + 1;
      INSERT INTO public.remplacements_preparation (session_id, evenement, cycle, cree_le, enseignant_absent_id)
      VALUES (v_s.id, 'pre_alerte', v_cycle, p_maintenant, v_s.remplacant);
      INSERT INTO public.notifications (destinataire, evenement, params, destination)
      VALUES (v_s.remplacant, 'remplacement_avertissement',
              pg_catalog.jsonb_build_object('session_id', v_s.id, 'groupe_id', v_s.groupe_id,
                'minutes', (p_perte - p_avert)::text, 'cycle', v_cycle),
              '/enseignant/journee');
      INSERT INTO public.notifications (destinataire, evenement, params, destination)
      SELECT p.id, 'remplacement_pre_alerte',
             pg_catalog.jsonb_build_object('session_id', v_s.id, 'cycle', v_cycle),
             '/enseignant/journee/remplacements'
        FROM public.profiles p
       WHERE p.role = 'teacher' AND p.id <> v_s.teacher_id AND p.id <> v_s.remplacant
         AND p.account_status = 'active' AND p.deleted_at IS NULL
         AND private.remplacement_candidat(v_s.id, p.id);
      -- La direction, pour un remplacant jamais entre dans la salle de cette seance et pris apres son alerte de
      -- l'etape d (avant, l'etape d la previent deja que personne n'est dans la salle).
      IF v_s.pris_le > v_s.started_at + pg_catalog.make_interval(mins => p_alerte)
         AND NOT EXISTS (SELECT 1 FROM public.session_events e
                          WHERE e.session_id = v_s.id AND e.profile_id = v_s.remplacant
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
              '/admin/operations/planning', 'h27-remplacant:' || v_s.id::text || ':' || v_s.remplacant::text);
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
            'h27-remplacant:' || v_s.id::text || ':' || v_s.remplacant::text || ':' || v_dir.id::text);
        END LOOP;
      END IF;
      PERFORM public.log_sensitive_access('replacement_pre_alert', 'remplacements_preparation',
        v_s.id::text, pg_catalog.jsonb_build_object('session_id', v_s.id, 'automatique', true,
          'avertissement_minutes', p_avert, 'perte_acces_minutes', p_perte, 'cycle', v_cycle,
          'echeance', v_echeance, 'remplacant_absent', true));
      v_pre_alertes := v_pre_alertes + 1;
    EXCEPTION WHEN OTHERS THEN
      v_erreurs := v_erreurs + 1;
      RAISE WARNING 'H27 : pre-alerte du remplacant de la seance % impossible : %', v_s.id, SQLERRM;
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

  -- c. L'echeance du cycle du remplacant absent.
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
          'enseignant_pret', true, 'cycle', v_s.cycle, 'remplacant_absent', true));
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
-- 7. Le passage de chaque minute : etape c-bis (H27), le reste inchange.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.remplacement_auto_passer(p_maintenant timestamp with time zone)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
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
  -- H27 (19/12/2026).
  v_h27 jsonb := '{}'::jsonb;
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
        -- est recherche. Rien avant cette echeance (le titulaire peut encore entrer) ; "un remplacant arrive" suivra
        -- s'il en vient un (declencheur des familles), "seance reportee" sinon (e).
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

  -- c-bis. H27 (19/12/2026) : le remplacant retenu qui ne vient pas, ou qui sort plus que salle.sorties.delai_secondes,
  --    est traite comme le titulaire (private.remplacement_remplacant_passer : son cycle, la pre-alerte a l'equipe libre,
  --    l'enseignant pret qui le remplace a l'echeance). Isole : un echec n'arrete pas les etapes suivantes.
  BEGIN
    v_h27 := private.remplacement_remplacant_passer(p_maintenant, v_avert, v_perte, v_alerte);
  EXCEPTION WHEN OTHERS THEN
    v_h27 := pg_catalog.jsonb_build_object('erreurs', 1);
    RAISE WARNING 'H27 : cycle du remplacant impossible : %', SQLERRM;
  END;
  v_erreurs := v_erreurs + coalesce((v_h27 ->> 'erreurs')::integer, 0);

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
       -- H18-BIS (18/12/2026), H18-TER : aucun eleve ne peut entrer, personne n'attend dans la salle : rien a
       -- alerter, qu'un remplacant ait pris la seance ou non.
       AND private.seance_sans_eleve(s.id) IS NULL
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
      -- H18-BIS (18/12/2026) : non tenue et aucun eleve ne pouvait entrer. Rien a rattraper : ni report, ni nouvelle
      -- date, ni message (la suspension est deja annoncee a la famille). H18-TER : de meme quand un remplacant avait
      -- pris la seance (personne ne l'attendait ; il lit l'annulation et sa phrase sur la seance). La trace d'abord
      -- (la garde des statuts la lit), puis la seance annulee avec sa phrase ; un echec annule les deux.
      v_motif := private.seance_sans_eleve(v_s.id);
      IF v_motif IS NOT NULL THEN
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
                 WHEN 'aucun_eleve' THEN U&'La classe n''avait aucun \00E9l\00E8ve : pas de remplacement ni de report.'
                 ELSE U&'Aucun \00E9l\00E8ve de la classe ne pouvait entrer (acc\00E8s suspendu) : pas de remplacement ni de report.'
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
    'sans_eleve', v_sans_eleve,
    'pre_alertes_remplacant', coalesce((v_h27 ->> 'pre_alertes')::integer, 0),
    'inutiles_remplacant', coalesce((v_h27 ->> 'inutiles')::integer, 0),
    'prises_remplacant', coalesce((v_h27 ->> 'prises')::integer, 0),
    'alertes_direction_remplacant', coalesce((v_h27 ->> 'alertes_direction')::integer, 0));
END;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 13. La direction ne designe pas de remplacant pour une seance sans eleve.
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
  IF NOT FOUND OR v_session.deleted_at IS NOT NULL OR v_session.status <> 'planned'
     OR v_session.started_at <= pg_catalog.now() OR v_session.groupe_id IS NULL THEN
    RAISE EXCEPTION 'SeanceIndisponible' USING ERRCODE = 'P0002';
  END IF;
  -- H27 (19/12/2026) : une seance dont aucun eleve ne peut entrer n'a besoin d'aucun remplacant (H25 0 point 7, la
  -- regle de public.prendre_remplacement) ; elle suit H18-TER.
  IF private.seance_sans_eleve(p_session_id) IS NOT NULL THEN
    RAISE EXCEPTION 'RemplacementSansEleve' USING ERRCODE = '22023';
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
  SELECT * INTO v_existing FROM public.remplacements_seance
   WHERE session_id = p_session_id ORDER BY cree_le DESC, id DESC LIMIT 1;
  IF FOUND AND v_existing.evenement IN ('remplacement_pris', 'remplacement_designe_admin') THEN
    RAISE EXCEPTION 'RemplacementDejaPris' USING ERRCODE = '23505';
  END IF;
  INSERT INTO public.remplacements_seance
    (session_id, evenement, enseignant_titulaire_id, enseignant_remplacant_id,
     acteur_id, cle_idempotence, choix_hors_genre)
  VALUES (p_session_id, 'remplacement_designe_admin', v_session.teacher_id,
          p_remplacant_id, auth.uid(), p_cle_idempotence, NOT v_compatible);
  PERFORM public.log_sensitive_access('replacement_admin_assigned', 'remplacements_seance',
    p_session_id::text,
    pg_catalog.jsonb_build_object('session_id', p_session_id,
      'replacement_teacher_id', p_remplacant_id, 'choix_hors_genre', NOT v_compatible));
  RETURN pg_catalog.jsonb_build_object('etat', 'designe', 'sessionId', p_session_id);
END;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 14. Le choix automatique ne designe personne pour une seance sans eleve.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.remplacement_choisir(p_absence_id uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_absence public.remplacements_seance%ROWTYPE;
  v_dernier uuid;
  v_o record;
  v_cle uuid;
BEGIN
  SELECT * INTO v_absence FROM public.remplacements_seance WHERE id = p_absence_id;
  IF NOT FOUND OR v_absence.evenement <> 'absence_declaree' THEN
    RETURN NULL;
  END IF;
  -- CALENDRIER-ET-PAUSES (13/11/2026) : une seance mise de cote par une fermeture ne se remplace pas.
  IF EXISTS (SELECT 1 FROM public.sessions s
              WHERE s.id = v_absence.session_id
                AND (s.deleted_at IS NOT NULL OR private.session_en_fermeture(s.started_at, s.groupe_id))) THEN
    RETURN NULL;
  END IF;
  -- L'absence doit etre le dernier evenement de la seance : sinon, deja prise.
  SELECT r.id INTO v_dernier FROM public.remplacements_seance r
   WHERE r.session_id = v_absence.session_id ORDER BY r.cree_le DESC, r.id DESC LIMIT 1;
  IF v_dernier IS DISTINCT FROM p_absence_id THEN
    RETURN NULL;
  END IF;
  -- H27 (19/12/2026) : aucun eleve ne peut entrer, aucune designation (la seance suit H18-TER).
  IF private.seance_sans_eleve(v_absence.session_id) IS NOT NULL THEN
    RETURN NULL;
  END IF;
  -- HARMONISATION-A : l'ordre et la fenetre communs (absence et pre-alerte). H23 : parmi les seuls enseignants encore
  -- candidats (libres a l'heure de la seance).
  SELECT o.* INTO v_o FROM private.remplacement_ordre_absence(p_absence_id) o;
  IF NOT coalesce(v_o.tranche, false) THEN
    RETURN NULL;
  END IF;
  SELECT a.cle_idempotence INTO v_cle FROM private.remplacements_acceptations a
   WHERE a.absence_id = p_absence_id AND a.enseignant_id = v_o.meilleur;
  INSERT INTO public.remplacements_seance
    (session_id, evenement, enseignant_titulaire_id, enseignant_remplacant_id,
     acteur_id, cle_idempotence)
  VALUES (v_absence.session_id, 'remplacement_pris', v_absence.enseignant_titulaire_id,
          v_o.meilleur, v_o.meilleur, v_cle);
  PERFORM public.log_sensitive_access('replacement_claimed', 'remplacements_seance',
    v_absence.session_id::text,
    pg_catalog.jsonb_build_object('session_id', v_absence.session_id, 'rang', v_o.meilleur_rang));
  RETURN v_o.meilleur;
END;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 15. Le repli par courriel lit la categorie de push coupee.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.courriel_repli_sans_push(p_modele text, p_profil uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
BEGIN
  IF p_profil IS NULL OR p_modele IS NULL
     OR NOT (p_modele = ANY (private.app_config_liste('courriels.repli_sans_push'))) THEN
    RETURN false;
  END IF;
  -- Un enseignant ou une personne de la direction, au compte actif : jamais un candidat (pending_kyc), une famille, un
  -- eleve, un compte desactive ou expire.
  IF NOT EXISTS (SELECT 1 FROM public.profiles pr
                  WHERE pr.id = p_profil AND pr.role IN ('teacher', 'admin')
                    AND pr.account_status = 'active' AND pr.deleted_at IS NULL
                    AND (pr.access_until IS NULL OR pr.access_until > pg_catalog.now())) THEN
    RETURN false;
  END IF;
  -- H27 (19/12/2026, H17 5.9) : une personne qui a coupe la categorie de cette alerte n'est pas joignable par push.
  RETURN NOT private.push_marche(p_profil, p_modele);
END;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 16. Les notifications de la classe : "seance annulee" porte son motif.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.notifier_classe(p_groupe_id uuid, p_evenement text, p_session uuid DEFAULT NULL::uuid, p_instant timestamp with time zone DEFAULT NULL::timestamp with time zone, p_eleves uuid[] DEFAULT NULL::uuid[], p_enseignants uuid[] DEFAULT NULL::uuid[], p_sans_enseignant boolean DEFAULT false)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_groupe public.groupes%ROWTYPE;
  v_equivalents text[];
  v_prochaine timestamptz;
  v_n integer;
  -- H27 (19/12/2026).
  v_motif jsonb;
BEGIN
  IF p_groupe_id IS NULL OR p_evenement IS NULL THEN
    RETURN 0;
  END IF;
  SELECT * INTO v_groupe FROM public.groupes g WHERE g.id = p_groupe_id;

  -- Les evenements d'un chemin plus ancien qui disent deja le meme fait.
  v_equivalents := CASE p_evenement
    WHEN 'classe_creee'       THEN ARRAY['classe_validee', 'classe_changee']
    WHEN 'eleve_inscrit'      THEN ARRAY['classe_creee', 'classe_validee', 'classe_changee']
    WHEN 'eleve_retire'       THEN ARRAY['classe_changee', 'classe_supprimee']
    WHEN 'creneau_change'     THEN ARRAY['classe_creee', 'classe_validee']
    WHEN 'seance_annulee'     THEN ARRAY['classe_supprimee', 'classe_changee']
    WHEN 'enseignante_absente' THEN ARRAY['remplacement_propose']
    WHEN 'classe_supprimee'   THEN ARRAY['classe_changee']
    ELSE ARRAY[]::text[]
  END;

  -- COURRIELS-UX : une classe creee, ou un eleve qui la rejoint, se dit avec
  -- sa prochaine seance prevue (les declencheurs sont differes : les seances
  -- materialisees dans la meme transaction sont deja la).
  IF p_instant IS NULL AND p_evenement IN ('classe_creee', 'eleve_inscrit') THEN
    SELECT pg_catalog.min(s.started_at) INTO v_prochaine
      FROM public.sessions s
     WHERE s.groupe_id = p_groupe_id
       AND s.deleted_at IS NULL
       AND s.status = 'planned'
       AND s.started_at > pg_catalog.now();
  END IF;

  -- H27 (19/12/2026, H26 6) : une seance annulee dit pourquoi, la regle des ecrans (private.seance_motif_annulation).
  IF p_evenement = 'seance_annulee' AND p_session IS NOT NULL THEN
    v_motif := private.seance_motif_annulation(p_session);
  END IF;

  WITH eleves AS (
    SELECT gm.student_id
      FROM public.groupe_membres gm
     WHERE gm.groupe_id = p_groupe_id
       AND p_eleves IS NULL
       AND (gm.left_at IS NULL
            -- Une classe fermee : ses membres sortent dans la meme
            -- transaction (cloturer_groupe) ; ils sont prevenus.
            OR (p_evenement = 'classe_supprimee' AND gm.left_at >= pg_catalog.now()))
    UNION
    SELECT e FROM pg_catalog.unnest(coalesce(p_eleves, ARRAY[]::uuid[])) AS e
  ),
  personnes AS (
    -- L'eleve lui-meme.
    SELECT p.id AS destinataire, p.household_id AS foyer, 'soi'::text AS portee,
           h.timezone AS fuseau, 1 AS rang, p.first_name AS prenom
      FROM eleves e
      JOIN public.profiles p ON p.id = e.student_id AND p.deleted_at IS NULL
      LEFT JOIN public.households h ON h.id = p.household_id
    UNION ALL
    -- Les tuteurs de son foyer.
    SELECT t.id, p.household_id, 'foyer', h.timezone, 2, p.first_name
      FROM eleves e
      JOIN public.profiles p ON p.id = e.student_id AND p.deleted_at IS NULL
      JOIN public.households h ON h.id = p.household_id AND h.deleted_at IS NULL
      JOIN public.profiles t ON t.deleted_at IS NULL
                            AND t.role = 'guardian'
                            AND (t.id = h.primary_guardian_id OR t.household_id = h.id)
     WHERE t.id <> e.student_id
    UNION ALL
    -- L'enseignante de la classe, et celles donnees (l'ancienne).
    SELECT x.id, NULL::uuid, 'classe', coalesce(tp.timezone_iana, v_groupe.timezone_iana), 3, NULL::text
      FROM (SELECT v_groupe.teacher_id AS id
            UNION
            SELECT e FROM pg_catalog.unnest(coalesce(p_enseignants, ARRAY[]::uuid[])) AS e) x
      JOIN public.profiles p ON p.id = x.id AND p.deleted_at IS NULL
      LEFT JOIN public.teacher_profiles tp ON tp.profile_id = x.id
     WHERE NOT p_sans_enseignant
  ),
  destinataires AS (
    -- Une personne, une ligne : l'eleve avant le tuteur avant l'enseignante.
    SELECT DISTINCT ON (destinataire) destinataire, foyer, portee, fuseau
      FROM personnes
     ORDER BY destinataire, rang
  ),
  -- COURRIELS-UX : les prenoms des eleves concernes, pour un tuteur seulement.
  prenoms AS (
    SELECT x.destinataire,
           pg_catalog.jsonb_agg(DISTINCT x.prenom ORDER BY x.prenom) AS eleves
      FROM personnes x
      JOIN destinataires d ON d.destinataire = x.destinataire AND d.portee = x.portee
     WHERE x.portee = 'foyer' AND x.prenom IS NOT NULL AND pg_catalog.btrim(x.prenom) <> ''
     GROUP BY x.destinataire
  )
  INSERT INTO public.notifications (destinataire, foyer_id, evenement, params, destination)
  SELECT d.destinataire, d.foyer, p_evenement,
         pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
           'groupe_id', p_groupe_id,
           'session_id', p_session,
           'portee', d.portee,
           'debut_local', CASE WHEN p_instant IS NULL THEN NULL
                               ELSE pg_catalog.to_char(
                                 p_instant AT TIME ZONE coalesce(d.fuseau, v_groupe.timezone_iana, 'UTC'),
                                 'YYYY-MM-DD"T"HH24:MI:SS') END,
           'prochaine_local', CASE WHEN v_prochaine IS NULL THEN NULL
                                   ELSE pg_catalog.to_char(
                                     v_prochaine AT TIME ZONE coalesce(d.fuseau, v_groupe.timezone_iana, 'UTC'),
                                     'YYYY-MM-DD"T"HH24:MI:SS') END,
           'fuseau', CASE WHEN p_instant IS NULL AND v_prochaine IS NULL THEN NULL
                          ELSE coalesce(d.fuseau, v_groupe.timezone_iana, 'UTC') END,
           'classe', nullif(pg_catalog.btrim(v_groupe.libelle), ''),
           'eleves', pr.eleves,
           'motif_annulation_code', v_motif ->> 'code',
           'motif_annulation', v_motif ->> 'motif')),
         CASE d.portee
           WHEN 'soi' THEN '/eleve'
           WHEN 'foyer' THEN
             CASE
               -- CL-SANS-PROF (20261210208000) : une classe sans enseignant n'a pas encore de page pour la famille
               -- (mes_groupes_famille_v) ; son accueil la montre.
               WHEN p_evenement IN ('eleve_retire', 'classe_supprimee') OR v_groupe.teacher_id IS NULL THEN '/tuteur'
               WHEN p_session IS NOT NULL THEN '/tuteur/classes/' || p_groupe_id::text || '/planning'
               ELSE '/tuteur/classes/' || p_groupe_id::text
             END
           ELSE
             CASE WHEN p_session IS NOT NULL THEN '/enseignant/journee'
                  ELSE '/enseignant/classes' END
         END
    FROM destinataires d
    LEFT JOIN prenoms pr ON pr.destinataire = d.destinataire
   WHERE NOT coalesce(p_evenement = 'enseignant_change'
                           AND d.portee = 'classe'
                           AND d.destinataire = v_groupe.teacher_id, false)
     AND NOT EXISTS (
     SELECT 1 FROM public.notifications n
      WHERE n.destinataire = d.destinataire
        AND n.cree_le = pg_catalog.now()
        AND (n.evenement = p_evenement OR n.evenement = ANY (v_equivalents))
        AND (n.params ->> 'groupe_id' IS NULL OR n.params ->> 'groupe_id' = p_groupe_id::text)
        AND (p_session IS NULL
             OR n.params ->> 'session_id' IS NULL
             OR n.params ->> 'session_id' = p_session::text)
   );
  GET DIAGNOSTICS v_n = ROW_COUNT;
  RETURN v_n;
END;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 17. La file des push rend le motif d'une seance annulee.
-- ---------------------------------------------------------------------------------------------------------------------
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
     WHERE (s.statut = 'en_attente' AND s.prochaine_tentative <= pg_catalog.now())
        OR (s.statut = 'envoi' AND s.reserve_le < pg_catalog.now() - interval '10 minutes')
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

-- ---------------------------------------------------------------------------------------------------------------------
-- 8. "Je suis pret" : le cycle d'un remplacant absent compte comme celui du titulaire.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.se_declarer_pret_remplacement(p_session_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_session public.sessions%ROWTYPE;
  v_moi uuid := auth.uid();
  v_retenu uuid;
  v_o record;
  v_cycle smallint;
BEGIN
  IF NOT coalesce(public.app_account_valid() AND public.app_role() = 'teacher', false) THEN
    RAISE EXCEPTION 'RemplacementNonAutorise' USING ERRCODE = '42501';
  END IF;
  IF p_session_id IS NULL THEN
    RAISE EXCEPTION 'RemplacementParametresInvalides' USING ERRCODE = '22023';
  END IF;
  -- Verrou par seance : deux "pret" simultanes se suivent ici.
  SELECT * INTO v_session FROM public.sessions WHERE id = p_session_id FOR UPDATE;
  -- H2 (17/12/2026) : le cycle courant, lu sous le verrou.
  v_cycle := private.remplacement_cycle(p_session_id);
  -- Deja tranche : retenu ou deja retenu, comme avant.
  SELECT p.enseignant_id INTO v_retenu FROM public.remplacements_preparation p
   WHERE p.session_id = p_session_id AND p.evenement = 'pret' AND p.cycle = v_cycle;
  IF v_retenu IS NOT NULL THEN
    RETURN pg_catalog.jsonb_build_object('etat',
      CASE WHEN v_retenu = v_moi THEN 'retenu' ELSE 'dejaRetenu' END);
  END IF;
  IF v_session.id IS NULL
     OR v_session.deleted_at IS NOT NULL
     OR v_session.status NOT IN ('planned', 'preflight', 'in_progress')
     OR v_session.ended_at <= pg_catalog.now()
     OR NOT EXISTS (SELECT 1 FROM public.remplacements_preparation p
                     WHERE p.session_id = p_session_id AND p.evenement = 'pre_alerte' AND p.cycle = v_cycle)
     OR EXISTS (SELECT 1 FROM public.remplacements_preparation p
                 WHERE p.session_id = p_session_id AND p.evenement = 'remplacement_inutile' AND p.cycle = v_cycle)
     -- H27 (19/12/2026) : le cycle est encore celui de la seance (titulaire : aucun evenement de remplacement ;
     -- remplacant absent : sa prise est toujours la derniere).
     OR NOT private.remplacement_preparation_vivante(p_session_id, (
          SELECT p.enseignant_absent_id FROM public.remplacements_preparation p
           WHERE p.session_id = p_session_id AND p.evenement = 'pre_alerte' AND p.cycle = v_cycle))
     OR NOT private.remplacement_candidat(p_session_id, v_moi) THEN
    RETURN pg_catalog.jsonb_build_object('etat', 'fermee');
  END IF;
  -- HARMONISATION-A : le candidat est inscrit avec son rang (un second appel,
  -- a la fin du compte a rebours, n'ecrit rien de plus), puis on tranche.
  INSERT INTO private.remplacements_prets_candidats (session_id, enseignant_id, rang, cycle)
  VALUES (p_session_id, v_moi, private.remplacement_rang(p_session_id, v_moi), v_cycle)
  ON CONFLICT (session_id, enseignant_id, cycle) DO NOTHING;
  v_retenu := private.remplacement_choisir_pret(p_session_id);
  IF v_retenu IS NOT NULL THEN
    RETURN pg_catalog.jsonb_build_object('etat',
      CASE WHEN v_retenu = v_moi THEN 'retenu' ELSE 'dejaRetenu' END);
  END IF;
  SELECT o.* INTO v_o
    FROM (SELECT pg_catalog.array_agg(c.enseignant_id) AS e, pg_catalog.array_agg(c.rang) AS r,
                 pg_catalog.array_agg(c.recu_le) AS t
            FROM private.remplacements_prets_candidats c
           WHERE c.session_id = p_session_id AND c.cycle = v_cycle) c
    CROSS JOIN LATERAL private.remplacement_ordre(c.e, c.r, c.t) o;
  RETURN pg_catalog.jsonb_build_object('etat', 'enAttente', 'sessionId', p_session_id,
    'finFenetre', v_o.fin_fenetre, 'enTete', v_o.meilleur = v_moi);
END;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 9. Le choix de l'enseignant pret : idem.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.remplacement_choisir_pret(p_session_id uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_deja uuid;
  v_o record;
  v_cycle smallint;
BEGIN
  -- CALENDRIER-ET-PAUSES (13/11/2026) : une seance mise de cote par une fermeture ne se remplace pas.
  IF EXISTS (SELECT 1 FROM public.sessions s
              WHERE s.id = p_session_id
                AND (s.deleted_at IS NOT NULL OR private.session_en_fermeture(s.started_at, s.groupe_id))) THEN
    RETURN NULL;
  END IF;
  -- H2 (17/12/2026) : tout se lit au cycle courant.
  v_cycle := private.remplacement_cycle(p_session_id);
  SELECT p.enseignant_id INTO v_deja FROM public.remplacements_preparation p
   WHERE p.session_id = p_session_id AND p.evenement = 'pret' AND p.cycle = v_cycle;
  IF v_deja IS NOT NULL THEN
    RETURN v_deja;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.remplacements_preparation p
                  WHERE p.session_id = p_session_id AND p.evenement = 'pre_alerte' AND p.cycle = v_cycle)
     OR EXISTS (SELECT 1 FROM public.remplacements_preparation p
                 WHERE p.session_id = p_session_id AND p.evenement = 'remplacement_inutile' AND p.cycle = v_cycle)
     -- H27 (19/12/2026) : le cycle est encore celui de la seance.
     OR NOT private.remplacement_preparation_vivante(p_session_id, (
          SELECT p.enseignant_absent_id FROM public.remplacements_preparation p
           WHERE p.session_id = p_session_id AND p.evenement = 'pre_alerte' AND p.cycle = v_cycle)) THEN
    RETURN NULL;
  END IF;
  -- H23 : parmi les seuls enseignants encore candidats (libres a l'heure de la seance).
  SELECT o.* INTO v_o
    FROM (SELECT pg_catalog.array_agg(c.enseignant_id) AS e, pg_catalog.array_agg(c.rang) AS r,
                 pg_catalog.array_agg(c.recu_le) AS t
            FROM private.remplacements_prets_candidats c
           WHERE c.session_id = p_session_id AND c.cycle = v_cycle
             AND private.remplacement_candidat(c.session_id, c.enseignant_id)) c
    CROSS JOIN LATERAL private.remplacement_ordre(c.e, c.r, c.t) o;
  IF NOT coalesce(v_o.tranche, false) THEN
    RETURN NULL;
  END IF;
  INSERT INTO public.remplacements_preparation (session_id, evenement, enseignant_id, cycle)
  VALUES (p_session_id, 'pret', v_o.meilleur, v_cycle);
  PERFORM public.log_sensitive_access('replacement_ready', 'remplacements_preparation',
    p_session_id::text,
    pg_catalog.jsonb_build_object('session_id', p_session_id, 'rang', v_o.meilleur_rang, 'cycle', v_cycle));
  RETURN v_o.meilleur;
END;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 10. Le filet de la fenetre de priorite : idem.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.remplacement_fenetres_passer()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_a record;
  v_n integer := 0;
  v_fenetre interval := private.remplacement_fenetre();
BEGIN
  FOR v_a IN
    SELECT a.absence_id, a.session_id
      FROM private.remplacements_acceptations a
     WHERE a.absence_id = (
             SELECT r.id FROM public.remplacements_seance r
              WHERE r.session_id = a.session_id
              ORDER BY r.cree_le DESC, r.id DESC LIMIT 1)
     GROUP BY a.absence_id, a.session_id
    HAVING min(a.recu_le) + v_fenetre <= pg_catalog.clock_timestamp()
       AND min(a.recu_le) > pg_catalog.clock_timestamp() - interval '1 day'
  LOOP
    BEGIN
      PERFORM 1 FROM public.sessions s WHERE s.id = v_a.session_id FOR UPDATE;
      IF private.remplacement_choisir(v_a.absence_id) IS NOT NULL THEN
        v_n := v_n + 1;
      END IF;
    EXCEPTION WHEN OTHERS THEN
      RAISE WARNING 'REMPLACEMENT-TEMPS-REEL : filet, seance % non tranchee (SQLSTATE %)',
        v_a.session_id, SQLSTATE;
    END;
  END LOOP;
  -- HARMONISATION-A : les pre-alertes encore ouvertes, sans "pret" retenu,
  -- dont la fenetre est finie. Chaque seance est isolee. H2 (17/12/2026) : les
  -- candidats du cycle courant seulement.
  FOR v_a IN
    SELECT c.session_id
      FROM private.remplacements_prets_candidats c
     WHERE c.cycle = (SELECT pg_catalog.max(m.cycle) FROM public.remplacements_preparation m
                       WHERE m.session_id = c.session_id)
       AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation p
                        WHERE p.session_id = c.session_id AND p.cycle = c.cycle
                          AND p.evenement IN ('pret', 'remplacement_inutile'))
       -- H27 (19/12/2026) : le cycle est encore celui de la seance (celui d'un remplacant absent compris).
       AND private.remplacement_preparation_vivante(c.session_id, (
             SELECT p.enseignant_absent_id FROM public.remplacements_preparation p
              WHERE p.session_id = c.session_id AND p.evenement = 'pre_alerte' AND p.cycle = c.cycle))
     GROUP BY c.session_id
    HAVING min(c.recu_le) + v_fenetre <= pg_catalog.clock_timestamp()
       AND min(c.recu_le) > pg_catalog.clock_timestamp() - interval '1 day'
  LOOP
    BEGIN
      PERFORM 1 FROM public.sessions s WHERE s.id = v_a.session_id FOR UPDATE;
      IF private.remplacement_choisir_pret(v_a.session_id) IS NOT NULL THEN
        v_n := v_n + 1;
      END IF;
    EXCEPTION WHEN OTHERS THEN
      RAISE WARNING 'HARMONISATION-A : filet, pre-alerte % non tranchee (SQLSTATE %)',
        v_a.session_id, SQLSTATE;
    END;
  END LOOP;
  RETURN v_n;
END;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 11. Les offres de l'enseignant : la preparation du cycle d'un remplacant absent, une ligne par seance.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.offres_remplacement()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_moi uuid := auth.uid();
BEGIN
  IF NOT coalesce(public.app_account_valid() AND public.app_role() = 'teacher', false) THEN
    RAISE EXCEPTION 'RemplacementNonAutorise' USING ERRCODE = '42501';
  END IF;
  RETURN coalesce((
    SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
             'seance_id', o.session_id, 'groupe_id', o.groupe_id, 'classe', o.libelle,
             'numero_dans_famille', o.numero, 'debut', o.started_at, 'fin', o.ended_at,
             'nb_eleves', o.nb_eleves, 'etat', o.etat)
           ORDER BY o.started_at, o.session_id)
    FROM (
      -- Les offres : le dernier evenement de remplacements_seance.
      SELECT s.id AS session_id, g.id AS groupe_id, g.libelle, n.numero, s.started_at, s.ended_at,
             (SELECT count(*)::integer FROM public.session_participants sp
               WHERE sp.session_id = s.id AND sp.role = 'student' AND sp.deleted_at IS NULL) AS nb_eleves,
             CASE WHEN dernier.evenement = 'absence_declaree' THEN 'ouverte'
                  WHEN dernier.enseignant_remplacant_id = v_moi THEN 'prise_par_moi'
                  ELSE 'prise_par_un_collegue' END AS etat
      FROM public.sessions s
      JOIN public.groupes g ON g.id = s.groupe_id AND g.ended_at IS NULL
      LEFT JOIN app_private.classes_numerotees() n ON n.groupe_id = g.id
      CROSS JOIN LATERAL (
        SELECT r.evenement, r.enseignant_titulaire_id, r.enseignant_remplacant_id
        FROM public.remplacements_seance r
        WHERE r.session_id = s.id
        ORDER BY r.cree_le DESC, r.id DESC LIMIT 1
      ) dernier
      WHERE s.deleted_at IS NULL AND s.status IN ('planned', 'preflight', 'in_progress')
        AND s.ended_at > pg_catalog.now()
        AND dernier.enseignant_titulaire_id <> v_moi
        -- H27 (19/12/2026) : le remplacant retenu est absent et son cycle est ouvert : les autres lisent la
        -- preparation (seconde partie), jamais deux lignes pour une seance.
        AND NOT (dernier.evenement IN ('remplacement_pris', 'remplacement_designe_admin')
                 AND dernier.enseignant_remplacant_id IS DISTINCT FROM v_moi
                 AND private.remplacement_cycle_remplacant_ouvert(s.id) IS NOT NULL)
        AND CASE WHEN dernier.evenement = 'absence_declaree'
                 -- H23 : ouverte, seulement si elle peut etre proposee a l'appelant.
                 THEN private.remplacement_proposable(s.id, v_moi)
                 ELSE dernier.enseignant_remplacant_id = v_moi
                      OR (private.remplacant_eligible_sans_genre(s.id, v_moi)
                          AND private.remplacant_libre_a_l_heure(s.id, v_moi)) END
      UNION ALL
      -- La preparation : pre-alerte du cycle courant ouverte (H2, 17/12/2026), aucun evenement de remplacement ; H27 :
      -- ou le cycle d'un remplacant absent, tant que sa prise est la derniere.
      SELECT s.id, g.id, g.libelle, n.numero, s.started_at, s.ended_at,
             (SELECT count(*)::integer FROM public.session_participants sp
               WHERE sp.session_id = s.id AND sp.role = 'student' AND sp.deleted_at IS NULL),
             CASE WHEN pret.enseignant_id IS NULL THEN 'preparation'
                  WHEN pret.enseignant_id = v_moi THEN 'pret_moi'
                  ELSE 'pret_collegue' END
      FROM public.sessions s
      JOIN public.groupes g ON g.id = s.groupe_id AND g.ended_at IS NULL
      JOIN public.remplacements_preparation pa ON pa.session_id = s.id AND pa.evenement = 'pre_alerte'
           AND pa.cycle = (SELECT pg_catalog.max(m.cycle) FROM public.remplacements_preparation m
                            WHERE m.session_id = s.id)
      LEFT JOIN public.remplacements_preparation pret
             ON pret.session_id = s.id AND pret.evenement = 'pret' AND pret.cycle = pa.cycle
      LEFT JOIN app_private.classes_numerotees() n ON n.groupe_id = g.id
      WHERE s.deleted_at IS NULL AND s.status IN ('planned', 'preflight', 'in_progress')
        AND s.ended_at > pg_catalog.now()
        AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation x
                         WHERE x.session_id = s.id AND x.evenement = 'remplacement_inutile'
                           AND x.cycle = pa.cycle)
        AND private.remplacement_preparation_vivante(s.id, pa.enseignant_absent_id)
        AND s.teacher_id <> v_moi
        AND (pret.enseignant_id = v_moi OR private.remplacement_candidat(s.id, v_moi))
    ) o), '[]'::jsonb);
END;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 12. La salle d'attente de l'eleve : un remplacant est de nouveau recherche.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.salle_etat_attente(p_session uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_role public.app_role := public.app_role();
  v_autorise boolean := false;
  v_seance record;
  v_code text;
  v_motif text;
  v_depuis timestamptz;
  v_report record;
  v_nouvelle timestamptz;
  v_dernier record;
BEGIN
  -- Qui lit : l'eleve de la seance, ou le tuteur d'un eleve de la seance. Exigence positive ; la meme reponse pour une
  -- seance inconnue et pour une seance d'un autre.
  IF v_uid IS NOT NULL AND public.app_account_valid() THEN
    IF v_role = 'student' THEN
      v_autorise := EXISTS (SELECT 1 FROM private.acces_eleves_seance(p_session) AS e(id) WHERE e.id = v_uid);
    ELSIF v_role = 'guardian' THEN
      v_autorise := EXISTS (SELECT 1 FROM private.acces_eleves_seance(p_session) AS e(id)
                             WHERE public.est_du_foyer(e.id));
    END IF;
  END IF;
  IF v_autorise IS NOT TRUE THEN
    RAISE EXCEPTION 'SalleAttenteNonAutorisee' USING ERRCODE = '42501';
  END IF;

  SELECT s.status, s.motif_annulation, g.nature_fermeture
    INTO v_seance
    FROM public.sessions s
    LEFT JOIN public.groupes g ON g.id = s.groupe_id
   WHERE s.id = p_session AND s.deleted_at IS NULL;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'SalleAttenteNonAutorisee' USING ERRCODE = '42501';
  END IF;

  -- Annulee : le motif, avec les regles des vues mes_seances_v et mes_seances_enseignant_v.
  IF v_seance.status IN ('canceled', 'canceled_late') THEN
    SELECT sse.motif, sse.constatee_le INTO v_code, v_depuis
      FROM public.seances_sans_eleve sse
     WHERE sse.session_id = p_session;
    IF v_code IS NULL THEN
      IF v_seance.nature_fermeture IS NOT NULL AND v_seance.motif_annulation LIKE 'fermeture de la classe (%' THEN
        v_code := 'classe_fermee';
        IF pg_catalog.strpos(v_seance.motif_annulation, ') : ') > 0 THEN
          v_motif := NULLIF(pg_catalog.btrim(pg_catalog.substr(v_seance.motif_annulation,
                       pg_catalog.strpos(v_seance.motif_annulation, ') : ') + 4)), '');
        END IF;
      ELSE
        v_motif := NULLIF(pg_catalog.btrim(v_seance.motif_annulation), '');
      END IF;
    END IF;
    RETURN pg_catalog.jsonb_build_object('etat', 'annulee', 'motif', v_motif, 'motif_code', v_code,
                                         'depuis', v_depuis);
  END IF;

  -- Reportee (H18) : la nouvelle date quand elle est fixee.
  SELECT r.cree_le, r.seance_nouvelle_id INTO v_report
    FROM public.seances_reportees r
   WHERE r.session_id = p_session;
  IF FOUND THEN
    SELECT n.started_at INTO v_nouvelle
      FROM public.sessions n
     WHERE n.id = v_report.seance_nouvelle_id AND n.deleted_at IS NULL
       AND n.status NOT IN ('canceled', 'canceled_late');
    RETURN pg_catalog.jsonb_build_object('etat', 'reportee', 'depuis', v_report.cree_le,
                                         'nouvelle_debut', v_nouvelle);
  END IF;

  -- Terminee : plus rien a attendre (l'ecran de fin le dit deja).
  IF v_seance.status IN ('ended', 'student_absent', 'tech_failure', 'teacher_absent') THEN
    RETURN pg_catalog.jsonb_build_object('etat', 'terminee');
  END IF;

  -- Le remplacement : le dernier evenement de la seance.
  SELECT r.evenement, r.cree_le INTO v_dernier
    FROM public.remplacements_seance r
   WHERE r.session_id = p_session
   ORDER BY r.cree_le DESC, r.id DESC
   LIMIT 1;
  IF FOUND THEN
    IF v_dernier.evenement IN ('remplacement_pris', 'remplacement_designe_admin') THEN
      -- H27 (19/12/2026) : le remplacant retenu n'est pas venu, ou est sorti : un remplacant est de nouveau recherche.
      v_depuis := private.remplacement_cycle_remplacant_ouvert(p_session);
      IF v_depuis IS NOT NULL THEN
        RETURN pg_catalog.jsonb_build_object('etat', 'remplacant_cherche', 'depuis', v_depuis);
      END IF;
      RETURN pg_catalog.jsonb_build_object('etat', 'remplacant_arrive', 'depuis', v_dernier.cree_le);
    END IF;
    IF v_dernier.evenement = 'absence_declaree' THEN
      RETURN pg_catalog.jsonb_build_object('etat', 'remplacant_cherche', 'depuis', v_dernier.cree_le);
    END IF;
  END IF;

  -- La pre-alerte du cycle courant encore ouverte (H2) : un remplacant est recherche.
  SELECT pa.cree_le INTO v_depuis
    FROM public.remplacements_preparation pa
   WHERE pa.session_id = p_session AND pa.evenement = 'pre_alerte'
     AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation x
                      WHERE x.session_id = p_session AND x.evenement = 'remplacement_inutile' AND x.cycle = pa.cycle)
     AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation y
                      WHERE y.session_id = p_session AND y.cycle > pa.cycle)
   ORDER BY pa.cycle DESC
   LIMIT 1;
  IF FOUND THEN
    RETURN pg_catalog.jsonb_build_object('etat', 'remplacant_cherche', 'depuis', v_depuis);
  END IF;

  RETURN pg_catalog.jsonb_build_object('etat', 'attente_titulaire');
END;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 18. Droits : jamais a PUBLIC ni a anon ; agent_ro jamais ; le seul role utile.
-- ---------------------------------------------------------------------------------------------------------------------
REVOKE ALL ON FUNCTION private.remplacement_auto_passer(timestamptz) FROM PUBLIC, anon, authenticated, agent_ro;
REVOKE ALL ON FUNCTION private.remplacement_candidat(uuid,uuid) FROM PUBLIC, anon, authenticated, agent_ro;
REVOKE ALL ON FUNCTION public.designer_remplacant_admin(uuid,uuid,uuid,boolean) FROM PUBLIC, anon, authenticated, agent_ro;
GRANT EXECUTE ON FUNCTION public.designer_remplacant_admin(uuid,uuid,uuid,boolean) TO authenticated;
REVOKE ALL ON FUNCTION private.remplacement_choisir(uuid) FROM PUBLIC, anon, authenticated, agent_ro;
REVOKE ALL ON FUNCTION private.courriel_repli_sans_push(text,uuid) FROM PUBLIC, anon, authenticated, agent_ro;
REVOKE ALL ON FUNCTION private.notifier_classe(uuid,text,uuid,timestamptz,uuid[],uuid[],boolean) FROM PUBLIC, anon, authenticated, agent_ro;
REVOKE ALL ON FUNCTION public.push_reserver(integer) FROM PUBLIC, anon, authenticated, agent_ro;
GRANT EXECUTE ON FUNCTION public.push_reserver(integer) TO service_role;
REVOKE ALL ON FUNCTION public.se_declarer_pret_remplacement(uuid) FROM PUBLIC, anon, authenticated, agent_ro;
GRANT EXECUTE ON FUNCTION public.se_declarer_pret_remplacement(uuid) TO authenticated;
REVOKE ALL ON FUNCTION private.remplacement_choisir_pret(uuid) FROM PUBLIC, anon, authenticated, agent_ro;
REVOKE ALL ON FUNCTION private.remplacement_fenetres_passer() FROM PUBLIC, anon, authenticated, agent_ro;
REVOKE ALL ON FUNCTION public.offres_remplacement() FROM PUBLIC, anon, authenticated, agent_ro;
GRANT EXECUTE ON FUNCTION public.offres_remplacement() TO authenticated;
REVOKE ALL ON FUNCTION public.salle_etat_attente(uuid) FROM PUBLIC, anon, authenticated, agent_ro;
GRANT EXECUTE ON FUNCTION public.salle_etat_attente(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.salle_etat_attente(uuid) TO service_role;
REVOKE ALL ON FUNCTION private.remplacement_preparation_vivante(uuid,uuid) FROM PUBLIC, anon, authenticated, agent_ro;
REVOKE ALL ON FUNCTION private.remplacement_cycle_remplacant_ouvert(uuid) FROM PUBLIC, anon, authenticated, agent_ro;
REVOKE ALL ON FUNCTION private.seance_motif_annulation(uuid) FROM PUBLIC, anon, authenticated, agent_ro;
REVOKE ALL ON FUNCTION private.push_marche(uuid,text) FROM PUBLIC, anon, authenticated, agent_ro;
REVOKE ALL ON FUNCTION private.remplacement_remplacant_passer(timestamptz,integer,integer,integer) FROM PUBLIC, anon, authenticated, agent_ro;

-- ---------------------------------------------------------------------------------------------------------------------
-- 19. Postflight : les corps installes sont ceux de ce fichier ; aucun client n'execute une fonction privee ; anon
--     n'execute rien ; la colonne et sa contrainte sont la.
--    apres :
--      02a2e0699aac0178a3c2bec4f7472ce6  private.remplacement_auto_passer(timestamptz)
--      14ce0cbbe015050c12192fe8dce306cb  private.remplacement_candidat(uuid,uuid)
--      a3acd131121a831a3fbf51cb4729d8a9  public.designer_remplacant_admin(uuid,uuid,uuid,boolean)
--      8b2840b5547883e3ee4d166223bb2d06  private.remplacement_choisir(uuid)
--      f8c400b0ff0a20d20b97db5cbad3ad91  private.courriel_repli_sans_push(text,uuid)
--      422172208fb624303c89e4989523e219  private.notifier_classe(uuid,text,uuid,timestamptz,uuid[],uuid[],boolean)
--      509daebbda82b1f607a467a676ec5b49  public.push_reserver(integer)
--      2077abd8568ae7b9dee66bcb6eb94b86  public.se_declarer_pret_remplacement(uuid)
--      60f1532e7c35e2c836814f6404b22937  private.remplacement_choisir_pret(uuid)
--      ed733a4d1ea9555c578a5008cb789af6  private.remplacement_fenetres_passer()
--      10b8685ac537a49a7d1096a2e1e17367  public.offres_remplacement()
--      bca6855f6ad7673a621bc0ede40aabc6  public.salle_etat_attente(uuid)
-- ---------------------------------------------------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_f record;
BEGIN
  FOR v_f IN
    SELECT * FROM (VALUES
      ('private.remplacement_auto_passer(timestamptz)', '02a2e0699aac0178a3c2bec4f7472ce6'),
      ('private.remplacement_candidat(uuid,uuid)', '14ce0cbbe015050c12192fe8dce306cb'),
      ('public.designer_remplacant_admin(uuid,uuid,uuid,boolean)', 'a3acd131121a831a3fbf51cb4729d8a9'),
      ('private.remplacement_choisir(uuid)', '8b2840b5547883e3ee4d166223bb2d06'),
      ('private.courriel_repli_sans_push(text,uuid)', 'f8c400b0ff0a20d20b97db5cbad3ad91'),
      ('private.notifier_classe(uuid,text,uuid,timestamptz,uuid[],uuid[],boolean)', '422172208fb624303c89e4989523e219'),
      ('public.push_reserver(integer)', '509daebbda82b1f607a467a676ec5b49'),
      ('public.se_declarer_pret_remplacement(uuid)', '2077abd8568ae7b9dee66bcb6eb94b86'),
      ('private.remplacement_choisir_pret(uuid)', '60f1532e7c35e2c836814f6404b22937'),
      ('private.remplacement_fenetres_passer()', 'ed733a4d1ea9555c578a5008cb789af6'),
      ('public.offres_remplacement()', '10b8685ac537a49a7d1096a2e1e17367'),
      ('public.salle_etat_attente(uuid)', 'bca6855f6ad7673a621bc0ede40aabc6')
    ) AS x(sig, apres)
  LOOP
    IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p
         WHERE p.oid = pg_catalog.to_regprocedure(v_f.sig)) IS DISTINCT FROM v_f.apres THEN
      RAISE EXCEPTION 'H27 postflight : corps inattendu pour %', v_f.sig;
    END IF;
  END LOOP;
  FOR v_f IN
    SELECT p.oid::regprocedure AS sig, n.nspname
      FROM pg_catalog.pg_proc p JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
     WHERE p.oid IN (
       pg_catalog.to_regprocedure('private.remplacement_auto_passer(timestamptz)'),
       pg_catalog.to_regprocedure('private.remplacement_candidat(uuid,uuid)'),
       pg_catalog.to_regprocedure('public.designer_remplacant_admin(uuid,uuid,uuid,boolean)'),
       pg_catalog.to_regprocedure('private.remplacement_choisir(uuid)'),
       pg_catalog.to_regprocedure('private.courriel_repli_sans_push(text,uuid)'),
       pg_catalog.to_regprocedure('private.notifier_classe(uuid,text,uuid,timestamptz,uuid[],uuid[],boolean)'),
       pg_catalog.to_regprocedure('public.push_reserver(integer)'),
       pg_catalog.to_regprocedure('public.se_declarer_pret_remplacement(uuid)'),
       pg_catalog.to_regprocedure('private.remplacement_choisir_pret(uuid)'),
       pg_catalog.to_regprocedure('private.remplacement_fenetres_passer()'),
       pg_catalog.to_regprocedure('public.offres_remplacement()'),
       pg_catalog.to_regprocedure('public.salle_etat_attente(uuid)'),
       pg_catalog.to_regprocedure('private.remplacement_preparation_vivante(uuid,uuid)'),
       pg_catalog.to_regprocedure('private.remplacement_cycle_remplacant_ouvert(uuid)'),
       pg_catalog.to_regprocedure('private.seance_motif_annulation(uuid)'),
       pg_catalog.to_regprocedure('private.push_marche(uuid,text)'),
       pg_catalog.to_regprocedure('private.remplacement_remplacant_passer(timestamptz,integer,integer,integer)')
     )
  LOOP
    IF pg_catalog.has_function_privilege('anon', v_f.sig, 'EXECUTE') THEN
      RAISE EXCEPTION 'H27 postflight : % ouverte a anon', v_f.sig;
    END IF;
    IF v_f.nspname = 'private' AND pg_catalog.has_function_privilege('authenticated', v_f.sig, 'EXECUTE') THEN
      RAISE EXCEPTION 'H27 postflight : % ouverte a un client', v_f.sig;
    END IF;
  END LOOP;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_attribute
                  WHERE attrelid = 'public.remplacements_preparation'::regclass
                    AND attname = 'enseignant_absent_id' AND NOT attisdropped)
     OR NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint
                     WHERE conname = 'remplacements_preparation_absent_check') THEN
    RAISE EXCEPTION 'H27 postflight : colonne enseignant_absent_id ou sa contrainte absente';
  END IF;
END
$postflight$;
