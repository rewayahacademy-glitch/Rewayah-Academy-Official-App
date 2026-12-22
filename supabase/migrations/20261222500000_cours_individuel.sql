-- COURS INDIVIDUEL (directeur, 22/12/2026 : « des séances individuelles, en plus des groupes » ; « le prix […] doit
-- être un réglage accessible proche de chaque classe concernée, par défaut laissons 79 » ; « c'est en $. et par mois »).
--
-- Un cours individuel est une classe a une place. Creneaux, salle, presence, remplacement, factures, messages et paie
-- passent par les circuits des classes ; seuls changent le prix du mois et ce qu'il donne a l'enseignant.
--
--   1. `groupes.format` : 'groupe' (toutes les classes d'aujourd'hui) ou 'individuel' ; un cours individuel a une place.
--   2. Le prix de chaque cours, date : un changement vaut pour le mois en cours si aucune facture de ce mois n'est
--      emise, sinon pour le mois suivant. Une facture emise ne change jamais.
--   3. `private.fac_tarif_profil` reste la seule source du prix ; elle sait lire un mois.
--   4. La paie garde la regle de la politique (45 % enfant, 47 % adulte) : la part du prix est repartie sur les heures
--      prevues du cours (creneaux de la semaine x 52 / 12).
--   5. La direction cree un cours individuel, lit et change son prix.
--
-- Aucun mot de suppression. Aucune ligne de personne modifiee. Les classes de groupe sont inchangees au centime : les
-- fonctions d'argent retouchees rendent leur valeur d'avant quand la classe n'est pas individuelle.
-- Fonctions retouchees par ancres (la definition installee est relue ; une ancre absente ou multiple arrete tout) :
-- private.fac_mensualite, private.rch_prix_avance, private.fn115c_montant_propose, private.pai_due_seance,
-- private.pai_minutes_payees, private.h1s_due_estimee, private.vitrine_cartes.

-- ---------------------------------------------------------------------------------------------------------------------
-- 1. Le format d'une classe et les reglages de depart.
-- ---------------------------------------------------------------------------------------------------------------------
ALTER TABLE public.groupes ADD COLUMN IF NOT EXISTS format text NOT NULL DEFAULT 'groupe';
DO $format$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint c
                  WHERE c.conrelid = 'public.groupes'::pg_catalog.regclass AND c.conname = 'groupes_format_check') THEN
    ALTER TABLE public.groupes ADD CONSTRAINT groupes_format_check
      CHECK (format = 'groupe' OR (format = 'individuel' AND seuil_max = 1));
  END IF;
END
$format$;
COMMENT ON COLUMN public.groupes.format IS
  'groupe, ou individuel (une seule place, prix propre : private.prix_cours_individuel).';

INSERT INTO public.app_config (key, value) VALUES
  ('individuel.prix_mensuel_mineur', '7900'::jsonb),
  ('individuel.duree_minutes', '30'::jsonb),
  ('individuel.seances_par_semaine', '2'::jsonb)
ON CONFLICT (key) DO NOTHING;

CREATE OR REPLACE FUNCTION private.individuel_reglages_valider()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v numeric := CASE WHEN pg_catalog.jsonb_typeof(NEW.value) = 'number' THEN (NEW.value #>> '{}')::numeric END;
BEGIN
  IF v IS NULL OR v <> pg_catalog.trunc(v)
     OR (NEW.key = 'individuel.prix_mensuel_mineur' AND v NOT BETWEEN 1000 AND 100000)
     OR (NEW.key = 'individuel.duree_minutes' AND v NOT BETWEEN 15 AND 120)
     OR (NEW.key = 'individuel.seances_par_semaine' AND v NOT BETWEEN 1 AND 7) THEN
    RAISE EXCEPTION 'reglage % hors bornes', NEW.key USING ERRCODE = '22023';
  END IF;
  RETURN NEW;
END;
$function$;
REVOKE ALL ON FUNCTION private.individuel_reglages_valider() FROM PUBLIC, anon, authenticated, service_role;
CREATE OR REPLACE TRIGGER app_config_individuel
  BEFORE INSERT OR UPDATE ON public.app_config
  FOR EACH ROW WHEN (NEW.key LIKE 'individuel.%')
  EXECUTE FUNCTION private.individuel_reglages_valider();

-- ---------------------------------------------------------------------------------------------------------------------
-- 2. Le prix de chaque cours, mois par mois.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS private.prix_cours_individuel (
  groupe_id uuid NOT NULL REFERENCES public.groupes(id),
  effet_le date NOT NULL CHECK (EXTRACT(DAY FROM effet_le) = 1),
  prix_mineur bigint NOT NULL CHECK (prix_mineur BETWEEN 1000 AND 100000),
  pose_par uuid,
  pose_le timestamptz NOT NULL DEFAULT pg_catalog.now(),
  PRIMARY KEY (groupe_id, effet_le)
);
ALTER TABLE private.prix_cours_individuel ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.prix_cours_individuel FROM PUBLIC, anon, authenticated, service_role;
COMMENT ON TABLE private.prix_cours_individuel IS
  'Le prix mensuel hors taxe d''un cours individuel, a partir d''un mois. Lu et ecrit par des fonctions seulement.';

CREATE OR REPLACE FUNCTION private.ind_prix(p_groupe uuid, p_jour date)
RETURNS bigint
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
  -- Le prix en vigueur ce jour-la ; avant le premier prix pose, ce premier prix ; sans aucun prix, le reglage.
  SELECT coalesce(
    (SELECT x.prix_mineur FROM private.prix_cours_individuel x
      WHERE x.groupe_id = p_groupe AND x.effet_le <= p_jour ORDER BY x.effet_le DESC LIMIT 1),
    (SELECT x.prix_mineur FROM private.prix_cours_individuel x
      WHERE x.groupe_id = p_groupe ORDER BY x.effet_le LIMIT 1),
    public.app_config_int('individuel.prix_mensuel_mineur', 7900)::bigint);
$function$;

CREATE OR REPLACE FUNCTION private.fac_tarif_profil_au(p_profil uuid, p public.politiques_commerciales, p_jour date)
RETURNS bigint
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce(
    (SELECT private.ind_prix(g.id, m.mois)
       FROM (SELECT pg_catalog.date_trunc('month', p_jour)::date AS mois) m,
            LATERAL private.fac_adhesion(p_profil, m.mois) a
       JOIN public.groupes g ON g.id = a.groupe_id
      WHERE g.format = 'individuel'),
    (SELECT CASE WHEN sp.student_type = 'autonomous' THEN p.tarif_adulte_mineur ELSE p.tarif_enfant_mineur END
       FROM public.student_profiles sp WHERE sp.profile_id = p_profil));
$function$;

CREATE OR REPLACE FUNCTION private.fac_tarif_profil(p_profil uuid, p public.politiques_commerciales)
RETURNS bigint
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT private.fac_tarif_profil_au(p_profil, p, pg_catalog.now()::date);
$function$;

-- Le prix du mois sous lequel une seance a ete suivie : celui de SA classe, pas de la classe d'aujourd'hui.
CREATE OR REPLACE FUNCTION private.ind_tarif_seance(
  p_profil uuid, p public.politiques_commerciales, p_groupe uuid, p_quand timestamptz)
RETURNS bigint
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce(
    (SELECT private.ind_prix(g.id, pg_catalog.date_trunc('month', p_quand)::date)
       FROM public.groupes g WHERE g.id = p_groupe AND g.format = 'individuel'),
    (SELECT CASE WHEN sp.student_type = 'autonomous' THEN p.tarif_adulte_mineur ELSE p.tarif_enfant_mineur END
       FROM public.student_profiles sp WHERE sp.profile_id = p_profil),
    0);
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 3. La paie d'une seance individuelle.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.ind_taux_heure(p_groupe uuid, p_politique text, p_prix bigint)
RETURNS bigint
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
  -- prix x part / heures du mois, avec 52 / 12 semaines par mois. Nul si la part ou les creneaux manquent : la seance
  -- part alors a la direction, jamais une valeur inventee.
  SELECT pg_catalog.round(p_prix::numeric * w.part * 60 * 12 / (1000 * 52 * h.minutes))::bigint
    FROM public.groupes g
    JOIN public.politique_part_enseignant pe ON pe.politique_version = p_politique
    CROSS JOIN LATERAL (SELECT CASE g.type_public WHEN 'adulte' THEN pe.part_adulte_pour_mille
                                                  ELSE pe.part_enfant_pour_mille END AS part) w
    CROSS JOIN LATERAL (
      SELECT sum(coalesce(c.duree_minutes::integer,
                          CASE g.type_public WHEN 'adulte' THEN public.app_config_int('seance.duree_minutes_adulte', 90)
                                             ELSE public.app_config_int('seance.duree_minutes_enfant', 60) END)) AS minutes
        FROM public.groupe_creneaux c WHERE c.groupe_id = g.id) h
   WHERE g.id = p_groupe AND h.minutes > 0;
$function$;

-- La politique telle qu'elle s'applique a cette seance : inchangee pour une classe de groupe.
CREATE OR REPLACE FUNCTION private.ind_politique(p public.politiques_commerciales, p_seance uuid)
RETURNS public.politiques_commerciales
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_groupe uuid;
  v_quand timestamptz;
  v_taux bigint;
BEGIN
  SELECT g.id, s.started_at INTO v_groupe, v_quand
    FROM public.sessions s
    JOIN public.groupes g ON g.id = s.groupe_id AND g.format = 'individuel'
   WHERE s.id = p_seance;
  IF v_groupe IS NULL OR p.version IS NULL THEN
    RETURN p;
  END IF;
  v_taux := private.ind_taux_heure(v_groupe, p.version,
              private.ind_prix(v_groupe, pg_catalog.date_trunc('month', v_quand)::date));
  p.taux_eleve_heure_enfant_mineur := v_taux;
  p.taux_eleve_heure_adulte_mineur := v_taux;
  RETURN p;
END;
$function$;

-- Les minutes tenues qui donnent droit a la seance entiere : le reglage de la direction (45 minutes sur 60), ramene a
-- la duree d'un cours individuel plus court.
CREATE OR REPLACE FUNCTION private.ind_duree_due(p_due integer, p_seance uuid, p_fenetre numeric)
RETURNS integer
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT CASE WHEN p_due IS NOT NULL AND p_fenetre > 0 AND EXISTS (
                SELECT 1 FROM public.sessions s JOIN public.groupes g ON g.id = s.groupe_id
                 WHERE s.id = p_seance AND g.format = 'individuel')
              THEN least(p_due, pg_catalog.ceil(p_fenetre * 0.75)::integer)
              ELSE p_due END;
$function$;

DO $prive$
DECLARE
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'private.ind_prix(uuid,date)',
    'private.fac_tarif_profil_au(uuid,public.politiques_commerciales,date)',
    'private.fac_tarif_profil(uuid,public.politiques_commerciales)',
    'private.ind_tarif_seance(uuid,public.politiques_commerciales,uuid,timestamptz)',
    'private.ind_taux_heure(uuid,text,bigint)',
    'private.ind_politique(public.politiques_commerciales,uuid)',
    'private.ind_duree_due(integer,uuid,numeric)'] LOOP
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role', v_f);
  END LOOP;
END
$prive$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 4. Les fonctions d'argent lisent ces prix. Chaque ancre est cherchee dans la definition installee.
-- ---------------------------------------------------------------------------------------------------------------------
DO $ancres$
DECLARE
  v record;
  v_def text;
  v_n integer;
BEGIN
  FOR v IN
    SELECT * FROM (VALUES
      -- La facture d'un mois, au prix de ce mois.
      (1, 'private.fac_mensualite(uuid,date,public.politiques_commerciales,integer,boolean)',
       'private.fac_tarif_profil(p_profil, p)', 'private.fac_tarif_profil_au(p_profil, p, p_mois)', 1),
      -- Un paiement d'avance, au prix du premier mois paye.
      (2, 'private.rch_prix_avance(uuid,date,integer)',
       'private.fac_tarif_profil(p_profil, p)', 'private.fac_tarif_profil_au(p_profil, p, p_debut)', 1),
      -- Un remboursement retire chaque seance suivie au prix de la classe ou elle a eu lieu.
      (3, 'private.fn115c_montant_propose(uuid,uuid)',
       '(v_mensuel + coalesce(private.fac_remise_montant(v_p,',
       '(private.ind_tarif_seance(p_profil, v_p, s.groupe_id, s.started_at) + coalesce(private.fac_remise_montant(v_p,', 1),
      (4, 'private.fn115c_montant_propose(uuid,uuid)',
       '                 v_mensuel), 0))::numeric',
       '                 private.ind_tarif_seance(p_profil, v_p, s.groupe_id, s.started_at)), 0))::numeric', 1),
      -- La paie : le taux de cette seance, puis la duree qui donne droit au cours entier.
      (5, 'private.pai_due_seance(uuid,public.politiques_commerciales)',
       '  SELECT q.decision_debut, q.decision_fin, q.decision_montant_minor, q.decision_devise',
       E'  p := private.ind_politique(p, p_seance);\n'
       '  SELECT q.decision_debut, q.decision_fin, q.decision_montant_minor, q.decision_devise', 1),
      (6, 'private.pai_due_seance(uuid,public.politiques_commerciales)',
       '    v_payees := CASE WHEN v_duree_due IS NULL OR v_tenues >= v_duree_due THEN v_fenetre',
       E'    v_duree_due := private.ind_duree_due(v_duree_due, p_seance, v_fenetre);\n'
       '    v_payees := CASE WHEN v_duree_due IS NULL OR v_tenues >= v_duree_due THEN v_fenetre', 1),
      (7, 'private.pai_minutes_payees(uuid,public.politiques_commerciales)',
       '  SELECT m.montant_minor INTO v_ecrit',
       E'  p := private.ind_politique(p, p_seance);\n  SELECT m.montant_minor INTO v_ecrit', 1),
      (8, 'private.pai_minutes_payees(uuid,public.politiques_commerciales)',
       '  v_payees := CASE WHEN v_due IS NULL OR v_tenues >= v_due THEN v_fenetre',
       E'  v_due := private.ind_duree_due(v_due, p_seance, v_fenetre);\n'
       '  v_payees := CASE WHEN v_due IS NULL OR v_tenues >= v_due THEN v_fenetre', 1),
      (9, 'private.h1s_due_estimee(uuid,public.politiques_commerciales,numeric)',
       '  SELECT g.type_public INTO v_public FROM public.groupes g WHERE g.id = v_s.groupe_id;',
       E'  p := private.ind_politique(p, p_seance);\n'
       '  SELECT g.type_public INTO v_public FROM public.groupes g WHERE g.id = v_s.groupe_id;', 1),
      (10, 'private.h1s_due_estimee(uuid,public.politiques_commerciales,numeric)',
       '  minutes_payees := CASE WHEN v_duree_due IS NULL OR v_tenues >= v_duree_due THEN v_fenetre',
       E'  v_duree_due := private.ind_duree_due(v_duree_due, p_seance, v_fenetre);\n'
       '  minutes_payees := CASE WHEN v_duree_due IS NULL OR v_tenues >= v_duree_due THEN v_fenetre', 1),
      -- Les familles choisissent parmi les classes de groupe : un cours individuel n'est jamais une place libre.
      (11, 'private.vitrine_cartes(uuid,text,jsonb)',
       '       WHERE e.x ->> ''bande'' <> ''ne_convient_pas''',
       E'       WHERE e.x ->> ''bande'' <> ''ne_convient_pas''\n'
       '         AND NOT (e.x ->> ''_sorte'' = ''classe'' AND EXISTS (' || E'\n'
       '                    SELECT 1 FROM public.groupes gi'
       ' WHERE gi.id = (e.x ->> ''classe_id'')::uuid AND gi.format = ''individuel''))', 1)
    ) AS x(rang, fonction, ancre, texte, attendu)
    ORDER BY rang
  LOOP
    v_def := pg_catalog.pg_get_functiondef(v.fonction::pg_catalog.regprocedure);
    IF pg_catalog.strpos(v_def, v.texte) > 0 THEN
      CONTINUE; -- deja posee (rejeu)
    END IF;
    v_n := pg_catalog.array_length(pg_catalog.string_to_array(v_def, v.ancre), 1) - 1;
    IF v_n IS DISTINCT FROM v.attendu THEN
      RAISE EXCEPTION 'COURS-INDIVIDUEL : ancre % de % trouvee % fois', v.rang, v.fonction, v_n;
    END IF;
    EXECUTE pg_catalog.replace(v_def, v.ancre, v.texte);
  END LOOP;
END
$ancres$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 5. Les gestes de la direction.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.ind_direction()
RETURNS boolean
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce(public.app_role() = 'admin' AND public.app_account_valid(), false);
$function$;
REVOKE ALL ON FUNCTION private.ind_direction() FROM PUBLIC, anon, authenticated, service_role;

-- Le prix, ce qu'il donne a l'enseignant, et le prix du mois suivant s'il est deja change. Nul pour une classe de
-- groupe. Avec [p_prix], la meme lecture pour un prix pas encore pose : l'ecran montre l'effet avant le geste.
CREATE OR REPLACE FUNCTION public.cours_individuel(p_classe uuid, p_prix_mineur bigint DEFAULT NULL)
RETURNS jsonb
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_mois date := pg_catalog.date_trunc('month', pg_catalog.now())::date;
  v_pol public.politiques_commerciales := private.pai_politique_au(pg_catalog.now()::date);
  v_prix bigint;
  v_suivant private.prix_cours_individuel;
  v_minutes integer;
  v_seances integer;
  v_taux bigint;
BEGIN
  IF NOT private.ind_direction() THEN
    RAISE EXCEPTION 'reserve a la direction' USING ERRCODE = '42501';
  END IF;
  -- Sans classe : les valeurs de depart d'un nouveau cours.
  IF p_classe IS NULL THEN
    RETURN pg_catalog.jsonb_build_object(
      'devise', v_pol.devise,
      'prix_mineur', public.app_config_int('individuel.prix_mensuel_mineur', 7900),
      'duree_minutes', public.app_config_int('individuel.duree_minutes', 30),
      'seances_par_semaine', public.app_config_int('individuel.seances_par_semaine', 2));
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.groupes g WHERE g.id = p_classe AND g.format = 'individuel') THEN
    RETURN NULL;
  END IF;
  v_prix := coalesce(p_prix_mineur, private.ind_prix(p_classe, v_mois));
  SELECT * INTO v_suivant FROM private.prix_cours_individuel x
   WHERE x.groupe_id = p_classe AND x.effet_le > v_mois ORDER BY x.effet_le LIMIT 1;
  SELECT count(*)::integer, sum(coalesce(c.duree_minutes::integer,
           CASE g.type_public WHEN 'adulte' THEN public.app_config_int('seance.duree_minutes_adulte', 90)
                              ELSE public.app_config_int('seance.duree_minutes_enfant', 60) END))::integer
    INTO v_seances, v_minutes
    FROM public.groupe_creneaux c JOIN public.groupes g ON g.id = c.groupe_id
   WHERE c.groupe_id = p_classe;
  v_taux := private.ind_taux_heure(p_classe, v_pol.version, v_prix);
  RETURN pg_catalog.jsonb_build_object(
    'classe_id', p_classe,
    'devise', v_pol.devise,
    'prix_mineur', v_prix,
    'prix_suivant_mineur', CASE WHEN v_suivant.prix_mineur IS DISTINCT FROM v_prix THEN v_suivant.prix_mineur END,
    'prix_suivant_le', CASE WHEN v_suivant.prix_mineur IS DISTINCT FROM v_prix THEN v_suivant.effet_le END,
    'effet_le', private.ind_effet(p_classe),
    'seances_par_semaine', v_seances,
    'minutes_par_semaine', v_minutes,
    'enseignant_heure_mineur', v_taux);
END;
$function$;

-- Le mois a partir duquel un nouveau prix s'applique : le mois en cours tant qu'aucune facture de ce mois n'est
-- emise pour un eleve du cours, sinon le suivant.
CREATE OR REPLACE FUNCTION private.ind_effet(p_classe uuid)
RETURNS date
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT CASE WHEN EXISTS (
                SELECT 1 FROM public.factures_mensuelles f
                  JOIN public.groupe_membres m ON m.student_id = f.profile_id AND m.groupe_id = p_classe
                 WHERE f.mois = pg_catalog.date_trunc('month', pg_catalog.now())::date
                   AND f.annulee_le IS NULL)
              THEN (pg_catalog.date_trunc('month', pg_catalog.now()) + interval '1 month')::date
              ELSE pg_catalog.date_trunc('month', pg_catalog.now())::date END;
$function$;
REVOKE ALL ON FUNCTION private.ind_effet(uuid) FROM PUBLIC, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION public.cours_individuel_fixer_prix(p_classe uuid, p_prix_mineur bigint)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_effet date;
  v_avant bigint;
BEGIN
  IF NOT private.ind_direction() THEN
    RAISE EXCEPTION 'reserve a la direction' USING ERRCODE = '42501';
  END IF;
  IF p_prix_mineur IS NULL OR p_prix_mineur NOT BETWEEN 1000 AND 100000 THEN
    RAISE EXCEPTION 'PrixInvalide' USING ERRCODE = '22023';
  END IF;
  -- Le meme verrou que l'horaire de la classe : deux gestes ne se croisent pas.
  PERFORM 1 FROM public.groupes g
   WHERE g.id = p_classe AND g.format = 'individuel' AND g.ended_at IS NULL FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'CoursIndividuelIntrouvable' USING ERRCODE = 'P0002';
  END IF;
  v_effet := private.ind_effet(p_classe);
  v_avant := private.ind_prix(p_classe, v_effet);
  -- Le mois en cours, deja facture, garde son prix ecrit.
  INSERT INTO private.prix_cours_individuel (groupe_id, effet_le, prix_mineur, pose_par)
  SELECT p_classe, pg_catalog.date_trunc('month', pg_catalog.now())::date,
         private.ind_prix(p_classe, pg_catalog.date_trunc('month', pg_catalog.now())::date), auth.uid()
  ON CONFLICT (groupe_id, effet_le) DO NOTHING;
  INSERT INTO private.prix_cours_individuel (groupe_id, effet_le, prix_mineur, pose_par)
  VALUES (p_classe, v_effet, p_prix_mineur, auth.uid())
  ON CONFLICT (groupe_id, effet_le) DO UPDATE
    SET prix_mineur = EXCLUDED.prix_mineur, pose_par = EXCLUDED.pose_par, pose_le = pg_catalog.now();
  UPDATE private.prix_cours_individuel x
     SET prix_mineur = p_prix_mineur, pose_par = auth.uid(), pose_le = pg_catalog.now()
   WHERE x.groupe_id = p_classe AND x.effet_le > v_effet;
  PERFORM public.log_sensitive_access('cours_individuel_prix', 'groupes', p_classe::text,
    pg_catalog.jsonb_build_object('avant', v_avant, 'apres', p_prix_mineur, 'effet_le', v_effet));
  RETURN public.cours_individuel(p_classe);
END;
$function$;

CREATE OR REPLACE FUNCTION public.creer_cours_individuel(
  p_teacher_profile_id uuid, p_type_public text, p_libelle text, p_timezone_iana text, p_creneaux jsonb,
  p_genre text, p_prix_mineur bigint, p_couleur_jeton smallint DEFAULT NULL)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_classe uuid;
BEGIN
  IF NOT private.ind_direction() THEN
    RAISE EXCEPTION 'reserve a la direction' USING ERRCODE = '42501';
  END IF;
  IF p_prix_mineur IS NULL OR p_prix_mineur NOT BETWEEN 1000 AND 100000 THEN
    RAISE EXCEPTION 'PrixInvalide' USING ERRCODE = '22023';
  END IF;
  -- La meme creation que toute classe (horaire, disponibilites, seances), avec une place.
  v_classe := public.creer_classe_creneaux_admin(p_teacher_profile_id, p_type_public, p_libelle, 1::smallint,
                p_timezone_iana, p_creneaux, p_genre, p_couleur_jeton);
  UPDATE public.groupes SET format = 'individuel' WHERE id = v_classe;
  INSERT INTO private.prix_cours_individuel (groupe_id, effet_le, prix_mineur, pose_par)
  VALUES (v_classe, pg_catalog.date_trunc('month', pg_catalog.now())::date, p_prix_mineur, auth.uid());
  PERFORM public.log_sensitive_access('cours_individuel_cree', 'groupes', v_classe::text,
    pg_catalog.jsonb_build_object('prix_mineur', p_prix_mineur));
  RETURN v_classe;
END;
$function$;

DO $droits$
DECLARE
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'public.cours_individuel(uuid,bigint)',
    'public.cours_individuel_fixer_prix(uuid,bigint)',
    'public.creer_cours_individuel(uuid,text,text,text,jsonb,text,bigint,smallint)'] LOOP
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role', v_f);
    EXECUTE pg_catalog.format('GRANT EXECUTE ON FUNCTION %s TO authenticated', v_f);
  END LOOP;
END
$droits$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 6. Postflight.
-- ---------------------------------------------------------------------------------------------------------------------
DO $postflight$
DECLARE
  v record;
BEGIN
  FOR v IN SELECT * FROM (VALUES
      ('private.fac_mensualite(uuid,date,public.politiques_commerciales,integer,boolean)', 'fac_tarif_profil_au('),
      ('private.rch_prix_avance(uuid,date,integer)', 'fac_tarif_profil_au('),
      ('private.fn115c_montant_propose(uuid,uuid)', 'ind_tarif_seance('),
      ('private.pai_due_seance(uuid,public.politiques_commerciales)', 'ind_politique('),
      ('private.pai_due_seance(uuid,public.politiques_commerciales)', 'ind_duree_due('),
      ('private.pai_minutes_payees(uuid,public.politiques_commerciales)', 'ind_politique('),
      ('private.pai_minutes_payees(uuid,public.politiques_commerciales)', 'ind_duree_due('),
      ('private.h1s_due_estimee(uuid,public.politiques_commerciales,numeric)', 'ind_politique('),
      ('private.h1s_due_estimee(uuid,public.politiques_commerciales,numeric)', 'ind_duree_due('),
      ('private.vitrine_cartes(uuid,text,jsonb)', '''individuel''')
    ) AS x(fonction, marque) LOOP
    IF pg_catalog.strpos(pg_catalog.pg_get_functiondef(v.fonction::pg_catalog.regprocedure), v.marque) = 0 THEN
      RAISE EXCEPTION 'COURS-INDIVIDUEL : % ne porte pas %', v.fonction, v.marque;
    END IF;
  END LOOP;
  IF EXISTS (SELECT 1 FROM public.groupes g WHERE g.format <> 'groupe') THEN
    RAISE NOTICE 'COURS-INDIVIDUEL : des cours individuels existent deja (rejeu)';
  END IF;
  IF pg_catalog.has_function_privilege('anon', 'public.cours_individuel(uuid,bigint)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.cours_individuel_fixer_prix(uuid,bigint)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon',
          'public.creer_cours_individuel(uuid,text,text,text,jsonb,text,bigint,smallint)', 'EXECUTE')
     OR pg_catalog.has_table_privilege('authenticated', 'private.prix_cours_individuel', 'SELECT') THEN
    RAISE EXCEPTION 'COURS-INDIVIDUEL : droits inattendus';
  END IF;
END
$postflight$;
