-- CRENEAU 10-13 ANS du 12/12/2026, sur ordre du directeur du 12/12/2026 : il valide le creneau « jeudi vendredi samedi
-- 18 h pour les 10-13 ans », publie en poular (« OK ») pour que les familles des 6-9 ans en francais ne le voient pas a
-- cote du creneau du mercredi, vendredi et dimanche, puis : « donne-moi un message simple qui contient un visuel design
-- brandé de ce créneau on va l'envoyer à ces 4 personnes, tu l'enverra aussi par e-mail ».
--
-- Ce que fait ce fichier :
--  1. Publie un creneau vitrine enfants, en poular : jeudi, vendredi et samedi a 18 h, heure de Paris (20 h a La Mecque),
--     60 minutes, origine `administration`, au nom du compte de la direction (memes lignes que creer_offre_horaire puis
--     publier_offre_horaire). Seul creneau ou un candidat serieux de « Nos enseignants » parle francais et poular et
--     declare les trois jours pour les 10-13 ans (CAND-00427 : jeudi, vendredi, samedi de 17 h a 21 h,
--     heure de Paris, lecture du 12/12). Un creneau identique deja publie n'est pas republie. Le declencheur
--     `offres_horaires_prevenir_familles` ne previent personne (aucune demande en attente en poular ou enfant, 12/12).
--  2. Aucun courriel ici : le directeur veut le visuel dans le courriel, que `message_libre` refuse (image du site
--     public seulement). Les trois familles des 4 eleves de 10 a 13 ans (CAND-00645, CAND-00675, CAND-00681) recoivent le message et l'affiche depuis la boite Gmail de l'academie, apres
--     installation. Aucun seuil d'ouverture n'y est cite : la configuration dit 2, le journal du programme dit 3, le
--     directeur dit 4 (12/12) ; a trancher.
--
-- NON PROUVE : le candidat CAND-00427 est (prequalification) ; rien ne dit encore qu'il accepte la classe.
--
-- Additif ; sans compte de direction actif (base nue de la CI), rien n'est ecrit. Aucun effacement. Sans BEGIN ni
-- COMMIT de premier niveau.

DO $creneau$
DECLARE
  v_dir uuid;
  v_n integer;
  v_duree smallint := public.app_config_int('seance.duree_minutes_enfant', 60)::smallint;
  v_jours constant smallint[] := ARRAY[4,5,6]::smallint[];
BEGIN
  SELECT pg_catalog.count(*) INTO v_n FROM public.profiles p
   WHERE p.role = 'admin' AND p.deleted_at IS NULL AND p.account_status = 'active';
  IF v_n = 0 THEN
    RAISE NOTICE 'CRENEAU 10-13 : aucun compte de direction actif, aucun creneau publie (base nue)';
    RETURN;
  END IF;
  IF v_n > 1 THEN
    RAISE EXCEPTION 'CRENEAU 10-13 : % comptes de direction actifs, auteur ambigu : arret', v_n;
  END IF;
  SELECT p.id INTO v_dir FROM public.profiles p
   WHERE p.role = 'admin' AND p.deleted_at IS NULL AND p.account_status = 'active';
  IF NOT EXISTS (SELECT 1 FROM public.langues_cours l WHERE l.code = 'poular' AND l.actif) THEN
    RAISE EXCEPTION 'CRENEAU 10-13 : langue poular inconnue ou inactive';
  END IF;
  IF NOT public.jours_iso_valides(v_jours) THEN
    RAISE EXCEPTION 'CRENEAU 10-13 : jours invalides';
  END IF;
  IF NOT app_private.fuseau_connu('Europe/Paris') THEN
    RAISE EXCEPTION 'CRENEAU 10-13 : fuseau Europe/Paris inconnu';
  END IF;

  IF EXISTS (SELECT 1 FROM public.offres_horaires o
              WHERE o.etat = 'publiee' AND o.type_public = 'enfant' AND o.langue_code = 'poular'
                AND o.fuseau_iana = 'Europe/Paris' AND o.jours = v_jours AND o.heure_locale = 18) THEN
    RAISE NOTICE 'CRENEAU 10-13 : creneau deja publie';
  ELSE
    INSERT INTO public.offres_horaires
      (type_public, langue_code, fuseau_iana, jours, heure_locale, duree_minutes, created_by,
       etat, publiee_at, publiee_par, origine)
    VALUES
      ('enfant', 'poular', 'Europe/Paris', v_jours, 18, v_duree, v_dir,
       'publiee', pg_catalog.now(), v_dir, 'administration');
    RAISE NOTICE 'CRENEAU 10-13 : creneau publie';
  END IF;
END
$creneau$;
