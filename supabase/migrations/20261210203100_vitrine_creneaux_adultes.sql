-- VITRINE : les premiers creneaux pour ADULTES (30/11/2026), suite de 20261210203000_vitrine_premiers_creneaux.sql.
-- Le directeur a teste la vitrine avec un compte d'eleve adulte le 30/11 au soir : aucune carte, car les cinq creneaux publies
-- etaient tous pour enfants. Meme ordre du directeur (« pour que les vitrines apparaissent aujourd'hui chez les familles »).
--
-- Quatre creneaux vitrine pour adultes, 90 minutes (seance.duree_minutes_adulte), trois jours, heure de Paris, aux heures ou
-- des enseignants ont declare les DEUX heures touchees les trois jours (candidatures `verifications` et `confirmee`, public
-- `adultes`, langue declaree ; comptes du 30/11) :
--   1. francais lun-mar-dim 19:00  (hommes : 11, femmes : 0)
--   2. francais mer-sam-dim 19:00  (hommes : 7, femmes : 1)
--   3. peul     mar-jeu-sam 19:00  (hommes : 1)
--   4. peul     mer-sam-dim 15:00  (hommes : 1)
-- Memes lignes que creer_offre_horaire puis publier_offre_horaire, au nom du compte de la direction. Pas des donnees de
-- personnes ; aucune ligne existante touchee ; aucun effacement. Le declencheur previent une fois les familles dont une demande
-- « aucun horaire ne convient » correspond (langue ou age). Sans compte de direction actif (CI), rien n'est ecrit ; un creneau
-- identique deja publie n'est pas republie. Sans BEGIN ni COMMIT de premier niveau.

DO $publier$
DECLARE
  v_dir uuid;
  v_n integer;
  v_duree smallint := public.app_config_int('seance.duree_minutes_adulte', 90)::smallint;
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
      ('francais', ARRAY[1,2,7]::smallint[], 19::smallint),
      ('francais', ARRAY[3,6,7]::smallint[], 19::smallint),
      ('poular',   ARRAY[2,4,6]::smallint[], 19::smallint),
      ('poular',   ARRAY[3,6,7]::smallint[], 15::smallint)) AS t(langue, jours, heure)
  LOOP
    IF NOT EXISTS (SELECT 1 FROM public.langues_cours l WHERE l.code = r.langue AND l.actif) THEN
      RAISE EXCEPTION 'VITRINE : langue % inconnue ou inactive', r.langue;
    END IF;
    IF NOT public.jours_iso_valides(r.jours) OR pg_catalog.array_length(r.jours, 1) <> 3 THEN
      RAISE EXCEPTION 'VITRINE : jours invalides %', r.jours;
    END IF;
    IF EXISTS (SELECT 1 FROM public.offres_horaires o
                WHERE o.etat = 'publiee' AND o.type_public = 'adulte' AND o.langue_code = r.langue
                  AND o.fuseau_iana = 'Europe/Paris' AND o.jours = r.jours AND o.heure_locale = r.heure) THEN
      CONTINUE;
    END IF;
    INSERT INTO public.offres_horaires
      (type_public, langue_code, fuseau_iana, jours, heure_locale, duree_minutes, created_by,
       etat, publiee_at, publiee_par, origine)
    VALUES
      ('adulte', r.langue, 'Europe/Paris', r.jours, r.heure, v_duree, v_dir,
       'publiee', pg_catalog.now(), v_dir, 'administration');
    v_poses := v_poses + 1;
  END LOOP;
  RAISE NOTICE 'VITRINE : % creneau(x) pour adultes publie(s)', v_poses;
END
$publier$;
