-- CRENEAU 6-9 FRANCAIS du 12/12/2026, sur ordre du directeur du 12/12/2026 :
--   « On doit trouver le créneau parfait de référence pour que les autres puissent y adhérer facilement. On ne peut pas
--   regrouper les ados aux enfants... Regarde entre 6-9 ans. » puis « Oui, mixte accepté à 6-7 ans, vas-y, mais ajoute
--   aussi Ibrahima et on choisira un prof qui poular et français, tu peux modifier la langue de la personne vu que sa
--   mère le confirme. »
--
-- Ce que fait ce fichier :
--  1. Publie un creneau vitrine enfants, en francais : mercredi, vendredi et dimanche a 18 h, heure de Paris (20 h a
--     La Mecque), 60 minutes, origine `administration`, au nom du compte de la direction (memes lignes que
--     creer_offre_horaire puis publier_offre_horaire). C'est le creneau demande par la mere de Yely (message du
--     12/12) ; cinq candidats francophones de « Nos enseignants » l'ont declare les trois jours pour les 6-9 ans
--     (lecture du 12/12). Un creneau identique deja publie n'est pas republie.
--     Le declencheur `offres_horaires_prevenir_familles` ne previent personne : aucune demande « aucun horaire ne
--     convient » en francais ou enfant n'attend (lecture du 12/12).
--  2. Passe la langue de cours de Yely (CAND-00720, apprenant 19dbb0d2, profil eleve 1b8586e9) de `poular` a
--     `francais`, le poular devenant sa langue de secours : decision ecrite du directeur ci-dessus, la mere le
--     confirme. L'interface ne permet pas ce changement. Seules ces deux lignes sont touchees, et seulement si elles
--     ont encore la valeur lue le 12/12.
--
-- Aucun effacement. Sans compte de direction actif ni ces lignes (base nue de la CI), rien n'est ecrit.
-- Sans BEGIN ni COMMIT de premier niveau.

DO $creneau$
DECLARE
  v_dir uuid;
  v_n integer;
  v_duree smallint := public.app_config_int('seance.duree_minutes_enfant', 60)::smallint;
  v_jours constant smallint[] := ARRAY[3,5,7]::smallint[];
BEGIN
  SELECT pg_catalog.count(*) INTO v_n FROM public.profiles p
   WHERE p.role = 'admin' AND p.deleted_at IS NULL AND p.account_status = 'active';
  IF v_n = 0 THEN
    RAISE NOTICE 'CRENEAU 6-9 : aucun compte de direction actif, aucun creneau publie (base nue)';
    RETURN;
  END IF;
  IF v_n > 1 THEN
    RAISE EXCEPTION 'CRENEAU 6-9 : % comptes de direction actifs, auteur ambigu : arret', v_n;
  END IF;
  SELECT p.id INTO v_dir FROM public.profiles p
   WHERE p.role = 'admin' AND p.deleted_at IS NULL AND p.account_status = 'active';
  IF NOT EXISTS (SELECT 1 FROM public.langues_cours l WHERE l.code = 'francais' AND l.actif) THEN
    RAISE EXCEPTION 'CRENEAU 6-9 : langue francais inconnue ou inactive';
  END IF;
  IF NOT public.jours_iso_valides(v_jours) THEN
    RAISE EXCEPTION 'CRENEAU 6-9 : jours invalides';
  END IF;
  IF NOT app_private.fuseau_connu('Europe/Paris') THEN
    RAISE EXCEPTION 'CRENEAU 6-9 : fuseau Europe/Paris inconnu';
  END IF;

  IF EXISTS (SELECT 1 FROM public.offres_horaires o
              WHERE o.etat = 'publiee' AND o.type_public = 'enfant' AND o.langue_code = 'francais'
                AND o.fuseau_iana = 'Europe/Paris' AND o.jours = v_jours AND o.heure_locale = 18) THEN
    RAISE NOTICE 'CRENEAU 6-9 : creneau deja publie';
  ELSE
    INSERT INTO public.offres_horaires
      (type_public, langue_code, fuseau_iana, jours, heure_locale, duree_minutes, created_by,
       etat, publiee_at, publiee_par, origine)
    VALUES
      ('enfant', 'francais', 'Europe/Paris', v_jours, 18, v_duree, v_dir,
       'publiee', pg_catalog.now(), v_dir, 'administration');
    RAISE NOTICE 'CRENEAU 6-9 : creneau publie';
  END IF;
END
$creneau$;

DO $langue_yely$
DECLARE
  v_n integer;
BEGIN
  UPDATE public.candidature_apprenants a
     SET langue_code = 'francais', langue_demandee = 'francais', langue_secours = 'poular'
    FROM public.candidatures c
   WHERE a.id = '19dbb0d2-4fe7-442c-83a1-5a83c9cb5f69'
     AND c.id = a.candidature_id AND c.reference = 'CAND-00720'
     AND a.profil_eleve_id = '1b8586e9-0c22-4bc9-9b0e-1a8edcef56ea'
     AND a.retire_le IS NULL AND a.langue_code = 'poular';
  GET DIAGNOSTICS v_n = ROW_COUNT;
  RAISE NOTICE 'CRENEAU 6-9 : % ligne(s) de candidature de Yely passee(s) en francais', v_n;

  UPDATE public.student_profiles s
     SET langue_cours = 'francais'
   WHERE s.profile_id = '1b8586e9-0c22-4bc9-9b0e-1a8edcef56ea'
     AND s.deleted_at IS NULL AND s.langue_cours = 'poular';
  GET DIAGNOSTICS v_n = ROW_COUNT;
  RAISE NOTICE 'CRENEAU 6-9 : % profil eleve de Yely passe en francais', v_n;
END
$langue_yely$;
