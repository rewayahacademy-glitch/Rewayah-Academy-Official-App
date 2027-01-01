-- LE NOMME ENSEIGNE TOUT DE SUITE (directeur, 01/01/2027). Pendant un cours que l'enseignante n'arrivait pas a tenir, la
-- direction change l'enseignant de la classe : la classe et les seances futures changent, pas la seance en cours, et le
-- nomme est refuse a la porte. Desormais, si un cours de la classe est en cours et que personne qui le tient n'est dans la
-- salle, il passe au nomme dans la meme transaction, par l'evenement EXISTANT du remplacement (public.remplacements_seance :
-- la porte de la salle, les notifications, la paie au temps reel, tout est le circuit d'avant). S'il y a quelqu'un dans la
-- salle, rien ne bouge pour ce cours et la reponse le dit (« seanceEnCours » = « tenue »).
-- Un changement decide par la direction n'est pas une absence : l'evenement porte son origine, « changement_classe »,
-- qui ne compte ni dans l'assiduite de l'ancien ni dans le bilan des remplacements ; et l'ancien ne reprend pas ce cours.
-- Un CHECK est reecrit (DROP CONSTRAINT puis ADD, seule exception admise). Aucun autre effacement. Rejouable.
-- Scenario : supabase/tests/scenarios_nomme_pendant_le_cours.sql.
SET LOCAL lock_timeout = '5s';

DO $origine$
BEGIN
  IF pg_catalog.strpos((SELECT pg_catalog.pg_get_constraintdef(k.oid) FROM pg_catalog.pg_constraint k
       WHERE k.conrelid = 'public.remplacements_seance'::pg_catalog.regclass AND k.conname = 'remplacements_seance_origine_check'),
       '''changement_classe''') = 0 THEN
    ALTER TABLE public.remplacements_seance DROP CONSTRAINT remplacements_seance_origine_check,
      ADD CONSTRAINT remplacements_seance_origine_check CHECK (origine IN ('manuelle', 'auto', 'changement_classe'));
  END IF;
END
$origine$;

-- Rend : NULL (aucun cours en cours), 'maintenant' (le cours est au nomme), 'tenue' (quelqu'un est dans la salle),
-- 'occupe' (le nomme donne un autre cours a cette heure).
CREATE OR REPLACE FUNCTION private.seance_en_cours_confier(p_groupe uuid, p_ancien uuid, p_enseignant uuid)
RETURNS text LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
  v_s public.sessions;
  v_effectif uuid;
  v_maintenant timestamptz := pg_catalog.now();
BEGIN
  SELECT s.* INTO v_s
    FROM public.sessions s
   WHERE s.groupe_id = p_groupe AND s.deleted_at IS NULL AND s.teacher_id = p_ancien
     AND s.status IN ('planned', 'preflight', 'in_progress')
     AND s.started_at <= v_maintenant AND s.ended_at > v_maintenant
     AND NOT private.session_en_fermeture(s.started_at, s.groupe_id)
     AND NOT EXISTS (SELECT 1 FROM public.seances_reportees r WHERE r.session_id = s.id)
   ORDER BY s.started_at DESC LIMIT 1
     FOR UPDATE;
  -- Aucun eleve ne peut entrer, ou tous ont prevenu : il n'y a pas de cours a confier.
  IF NOT FOUND OR private.seance_sans_eleve(v_s.id) IS NOT NULL THEN
    RETURN NULL;
  END IF;
  v_effectif := coalesce(private.c29_enseignant_effectif_session(v_s.id), v_s.teacher_id);
  IF v_effectif = p_enseignant THEN
    RETURN 'maintenant';
  END IF;
  -- La presence reelle (H28) : celui qui tient le cours, le titulaire, et tout remplacant deja retenu.
  IF EXISTS (SELECT 1 FROM (SELECT v_effectif AS id UNION SELECT v_s.teacher_id
                            UNION SELECT r.enseignant_remplacant_id FROM public.remplacements_seance r WHERE r.session_id = v_s.id) q
              WHERE q.id IS NOT NULL AND q.id <> p_enseignant
                AND private.enseignant_present(v_s.id, q.id, v_maintenant)) THEN
    RETURN 'tenue';
  END IF;
  IF NOT private.remplacant_libre_a_l_heure(v_s.id, p_enseignant) THEN
    RETURN 'occupe';
  END IF;
  INSERT INTO public.remplacements_seance
    (session_id, evenement, enseignant_titulaire_id, enseignant_remplacant_id, acteur_id, cle_idempotence, origine)
  VALUES (v_s.id, 'remplacement_designe_admin', v_s.teacher_id, p_enseignant, auth.uid(), pg_catalog.gen_random_uuid(),
          'changement_classe');
  PERFORM public.log_sensitive_access('replacement_admin_assigned', 'remplacements_seance', v_s.id::text,
    pg_catalog.jsonb_build_object('session_id', v_s.id, 'replacement_teacher_id', p_enseignant,
      'changement_classe', true, 'pendant_la_seance', true));
  RETURN 'maintenant';
END;
$$;
ALTER FUNCTION private.seance_en_cours_confier(uuid, uuid, uuid) OWNER TO postgres;
REVOKE ALL ON FUNCTION private.seance_en_cours_confier(uuid, uuid, uuid) FROM PUBLIC, anon, authenticated, service_role;

-- L'ancien ne reprend pas un cours que la direction a donne au nomme.
SELECT private.lot1_inserer('private.c29_enseignant_effectif_session(uuid)'::regprocedure,
  'x.enseignant_remplacant_id, x.cree_le
', 'x.enseignant_remplacant_id, x.cree_le, x.origine
');
SELECT private.lot1_inserer('private.c29_enseignant_effectif_session(uuid)'::regprocedure,
  '  SELECT CASE
', '  SELECT CASE
    WHEN r.origine = ''changement_classe'' THEN r.enseignant_remplacant_id
');

SELECT private.lot1_inserer('private.a3bis_titulaire_peut_entrer(uuid,uuid)'::regprocedure,
  '        SELECT r.evenement, r.enseignant_remplacant_id, r.cree_le
', '        SELECT r.evenement, r.enseignant_remplacant_id, r.cree_le, r.origine
');
SELECT private.lot1_inserer('private.a3bis_titulaire_peut_entrer(uuid,uuid)'::regprocedure,
  '    SELECT x.evenement IN (''remplacement_pris'', ''remplacement_designe_admin'')
', '    SELECT x.origine <> ''changement_classe''
           AND x.evenement IN (''remplacement_pris'', ''remplacement_designe_admin'')
');
-- Il lit pourquoi, a la porte : la seance est confiee a un autre enseignant.
SELECT private.lot1_inserer((SELECT p.oid::regprocedure FROM pg_catalog.pg_proc p WHERE p.proname = 'motif_refus_salle' AND p.pronamespace = 'public'::regnamespace),
  '  -- H28 (19/12/2026) : le remplacant retenu qui n''est pas venu ou qui est sorti, et dont la seance a ete confiee a un
', '  -- 01/01/2027 : la direction a change l''enseignant de la classe pendant ce cours.
  if p_eleve_id is null
     and v_seance.status in (''planned'', ''preflight'', ''in_progress'')
     and exists (select 1 from public.sessions s6 where s6.id = p_session_id and s6.teacher_id = p_profile_id)
     and (select r6.origine from public.remplacements_seance r6 where r6.session_id = p_session_id
           order by r6.cree_le desc, r6.id desc limit 1) = ''changement_classe'' then
    return jsonb_build_object(''motif'', ''confiee_autre'', ''fin_utc'', v_seance.ended_at, ''ouverture_utc'', null,
                              ''grace_minutes'', v_grace);
  end if;

  -- H28 (19/12/2026) : le remplacant retenu qui n''est pas venu ou qui est sorti, et dont la seance a ete confiee a un
');

SELECT private.lot1_inserer('public.reaffecter_enseignant_classe(uuid,uuid,text)'::regprocedure,
  '  v_message text;
BEGIN
', '  v_message text;
  v_en_cours text;
BEGIN
');
SELECT private.lot1_inserer('public.reaffecter_enseignant_classe(uuid,uuid,text)'::regprocedure,
  '  UPDATE public.groupes SET teacher_id = p_enseignant_id WHERE id = p_groupe_id;
', '  UPDATE public.groupes SET teacher_id = p_enseignant_id WHERE id = p_groupe_id;
  -- 01/01/2027 : le cours en cours aussi, si personne ne le tient.
  v_en_cours := private.seance_en_cours_confier(p_groupe_id, v_groupe.teacher_id, p_enseignant_id);
');
SELECT private.lot1_inserer('public.reaffecter_enseignant_classe(uuid,uuid,text)'::regprocedure,
  '''etat'', ''reaffecte'', ''seances'', v_seances)', '''etat'', ''reaffecte'', ''seances'', v_seances, ''seanceEnCours'', v_en_cours)');
SELECT private.lot1_inserer('public.changer_enseignant_classe(uuid,uuid,text,uuid)'::regprocedure,
  '                 ''sansDisponibilite'', v_sans_dispo);', '                 ''sansDisponibilite'', v_sans_dispo,
                 ''seanceEnCours'', v_r ->> ''seanceEnCours'');');

-- Ni l'assiduite, ni le non-retour, ni le bilan par enseignant.
SELECT private.lot1_inserer('private.assiduite_apres_remplacement()'::regprocedure,
  'BEGIN
  BEGIN
', 'BEGIN
  IF NEW.origine = ''changement_classe'' THEN
    RETURN NULL;
  END IF;
  BEGIN
');
SELECT private.lot1_inserer('private.absence_non_retour_apres_remplacement()'::regprocedure,
  'BEGIN
  BEGIN
', 'BEGIN
  IF pg_catalog.to_jsonb(NEW) ->> ''origine'' = ''changement_classe'' THEN
    RETURN NULL;
  END IF;
  BEGIN
');
SELECT private.lot1_inserer('public.remplacements_direction(timestamptz,timestamptz)'::regprocedure,
  '             d.choix_hors_genre
', '             d.choix_hors_genre, d.origine
');
SELECT private.lot1_inserer('public.remplacements_direction(timestamptz,timestamptz)'::regprocedure,
  '                 r.choix_hors_genre
', '                 r.choix_hors_genre, r.origine
');
SELECT private.lot1_inserer('public.remplacements_direction(timestamptz,timestamptz)'::regprocedure,
  '              JOIN public.profiles p ON p.id = x.titulaire_id
', '              JOIN public.profiles p ON p.id = x.titulaire_id AND x.origine <> ''changement_classe''
');

-- L'horloge de la classe : aussi a qui donne le cours en ce moment (un remplacant, ou l'ancien qui finit son cours).
SELECT private.lot1_inserer('public.horloge_classe(uuid)'::regprocedure,
  '                WHERE g.id = p_groupe_id AND g.teacher_id = auth.uid()))
', '                WHERE g.id = p_groupe_id AND g.teacher_id = auth.uid()))
         OR (public.app_role() = ''teacher'' AND EXISTS (
               SELECT 1 FROM public.sessions se
                WHERE se.groupe_id = p_groupe_id AND se.deleted_at IS NULL
                  AND se.status IN (''planned'', ''preflight'', ''in_progress'')
                  AND se.started_at <= pg_catalog.now() AND se.ended_at > pg_catalog.now()
                  AND private.c29_enseignant_effectif_session(se.id) = auth.uid()))
');
