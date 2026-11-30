-- VITRINE : les premiers creneaux publies (30/11/2026), sur ordre du directeur du 30/11/2026 : « l'autre session te donnera
-- des combinaisons possibles que tu devras ouvrir une fois que tu as fini les prerequis pour que les vitrines apparaissent
-- aujourd'hui chez les familles ».
--
-- Ce que fait ce fichier : il publie cinq creneaux vitrine (offres_horaires, etat `publiee`, origine `administration`),
-- les memes lignes que creer_offre_horaire puis publier_offre_horaire auraient ecrites, au nom du compte de la direction.
-- Ce ne sont PAS des donnees de personnes. Aucune ligne existante n'est touchee. Aucun effacement.
--
-- Le choix (pilote, 30/11/2026) : enfants, 60 minutes (seance.duree_minutes_enfant), trois jours (groupe.seances_par_semaine),
-- heure de Paris (fuseau des cinq demandes en attente, matching_requests du 23 et du 26/11), en peul et en francais (les
-- langues de ces demandes), aux heures ou des enseignants ont declare la meme heure les trois jours (comptes du 30/11 sur les
-- candidatures `verifications` et `confirmee`, langue et tranche declarees) :
--   1. peul     mer-sam-dim 17:00  (peul 6-9 : 1, 10-13 : 1)
--   2. peul     mar-jeu-dim 18:00  (peul 6-9 : 1, 10-13 : 1)
--   3. francais lun-mar-dim 19:00  (hommes 6-9 : 6, 10-13 : 11, 14-17 : 12 ; femmes 6-9 : 1, 10-13 : 1)
--   4. francais mer-sam-dim 17:00  (hommes 6-9 : 3, 10-13 : 5, 14-17 : 6 ; femmes 1, 1, 1)
--   5. francais mar-ven-dim 20:00  (hommes 6-9 : 4, 10-13 : 6, 14-17 : 7 ; femmes 2, 2, 1)
--
-- EFFET VOULU ET CONNU : le declencheur `offres_horaires_prevenir_familles` previent une fois chaque famille dont une demande
-- « aucun horaire ne convient » correspond a la langue ou a l'age (message dans l'application et courriel « Un horaire s'est
-- ouvert »). Une classe ne s'ouvre toujours qu'avec un enseignant recrute et le placement par la direction (porte AR2).
--
-- Sans compte de direction actif (base nue de la CI), rien n'est ecrit. Un creneau identique deja publie n'est pas
-- republie. Sans BEGIN ni COMMIT de premier niveau.

DO $publier$
DECLARE
  v_dir uuid;
  v_n integer;
  v_duree smallint := public.app_config_int('seance.duree_minutes_enfant', 60)::smallint;
  v_attendu integer := public.app_config_int('groupe.seances_par_semaine', 3);
  r record;
  v_poses integer := 0;
BEGIN
  SELECT pg_catalog.count(*) INTO v_n FROM public.profiles p
   WHERE p.role = 'admin' AND p.deleted_at IS NULL AND p.account_status = 'active';
  IF v_n = 0 THEN
    RAISE NOTICE 'VITRINE : aucun compte de direction actif, aucun creneau publie (base nue)';
    RETURN;
  END IF;
  IF v_n > 1 THEN
    RAISE EXCEPTION 'VITRINE : % comptes de direction actifs, auteur ambigu : arret', v_n;
  END IF;
  SELECT p.id INTO v_dir FROM public.profiles p
   WHERE p.role = 'admin' AND p.deleted_at IS NULL AND p.account_status = 'active';
  IF v_attendu <> 3 THEN
    RAISE EXCEPTION 'VITRINE : groupe.seances_par_semaine vaut %, trois jours attendus : arret', v_attendu;
  END IF;
  IF NOT app_private.fuseau_connu('Europe/Paris') THEN
    RAISE EXCEPTION 'VITRINE : fuseau Europe/Paris inconnu';
  END IF;

  FOR r IN SELECT * FROM (VALUES
      ('poular',   ARRAY[3,6,7]::smallint[], 17::smallint),
      ('poular',   ARRAY[2,4,7]::smallint[], 18::smallint),
      ('francais', ARRAY[1,2,7]::smallint[], 19::smallint),
      ('francais', ARRAY[3,6,7]::smallint[], 17::smallint),
      ('francais', ARRAY[2,5,7]::smallint[], 20::smallint)) AS t(langue, jours, heure)
  LOOP
    IF NOT EXISTS (SELECT 1 FROM public.langues_cours l WHERE l.code = r.langue AND l.actif) THEN
      RAISE EXCEPTION 'VITRINE : langue % inconnue ou inactive', r.langue;
    END IF;
    IF NOT public.jours_iso_valides(r.jours) OR pg_catalog.array_length(r.jours, 1) <> 3 THEN
      RAISE EXCEPTION 'VITRINE : jours invalides %', r.jours;
    END IF;
    IF EXISTS (SELECT 1 FROM public.offres_horaires o
                WHERE o.etat = 'publiee' AND o.type_public = 'enfant' AND o.langue_code = r.langue
                  AND o.fuseau_iana = 'Europe/Paris' AND o.jours = r.jours AND o.heure_locale = r.heure) THEN
      CONTINUE;
    END IF;
    INSERT INTO public.offres_horaires
      (type_public, langue_code, fuseau_iana, jours, heure_locale, duree_minutes, created_by,
       etat, publiee_at, publiee_par, origine)
    VALUES
      ('enfant', r.langue, 'Europe/Paris', r.jours, r.heure, v_duree, v_dir,
       'publiee', pg_catalog.now(), v_dir, 'administration');
    v_poses := v_poses + 1;
  END LOOP;
  RAISE NOTICE 'VITRINE : % creneau(x) publie(s)', v_poses;
END
$publier$;
