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

-- Rend : NULL (aucun cours en cours), ou {etat, limite} : 'maintenant' (le cours est au nomme, qui peut entrer jusqu'a
-- limite), 'tenue' (quelqu'un est dans la salle), 'occupe' (le nomme donne un autre cours a cette heure), 'trop_tard' (moins
-- de cinq minutes pour entrer : rien n'est confie, rien n'est promis).
-- La limite est celle de la regle existante (private.snt_seance_tenue) : sans personne a T + seance_non_tenue, le cours est
-- reporte ; s'il a deja ete assez tenu, il vit jusqu'a sa fin.
-- Revenir au titulaire (« annuler son geste ») : la table refuse un remplacant egal au titulaire de la ligne. La ligne dit
-- alors qui il remplace vraiment, celui qui tenait le cours : le titulaire reprend son cours.
CREATE OR REPLACE FUNCTION private.seance_en_cours_confier(p_groupe uuid, p_enseignant uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
  v_s public.sessions;
  v_effectif uuid;
  v_maintenant timestamptz := pg_catalog.now();
  v_seuil timestamptz;
  v_limite timestamptz;
BEGIN
  SELECT s.* INTO v_s
    FROM public.sessions s
   WHERE s.groupe_id = p_groupe AND s.deleted_at IS NULL AND s.teacher_id IS NOT NULL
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
  v_seuil := least(v_s.ended_at, v_s.started_at + pg_catalog.make_interval(
               mins => private.remplacement_reglage('remplacement.seance_non_tenue_minutes')));
  v_effectif := coalesce(private.c29_enseignant_effectif_session(v_s.id), v_s.teacher_id);
  IF v_effectif = p_enseignant THEN
    RETURN pg_catalog.jsonb_build_object('etat', 'maintenant', 'limite',
      CASE WHEN v_maintenant >= v_seuil OR private.snt_seance_tenue(v_s.id, v_seuil) THEN v_s.ended_at ELSE v_seuil END);
  END IF;
  -- La presence reelle (H28) : celui qui tient le cours, le titulaire, et tout remplacant deja retenu.
  IF EXISTS (SELECT 1 FROM (SELECT v_effectif AS id UNION SELECT v_s.teacher_id
                            UNION SELECT r.enseignant_remplacant_id FROM public.remplacements_seance r WHERE r.session_id = v_s.id) q
              WHERE q.id IS NOT NULL AND q.id <> p_enseignant
                AND private.enseignant_present(v_s.id, q.id, v_maintenant)) THEN
    RETURN pg_catalog.jsonb_build_object('etat', 'tenue');
  END IF;
  IF NOT private.remplacant_libre_a_l_heure(v_s.id, p_enseignant) THEN
    RETURN pg_catalog.jsonb_build_object('etat', 'occupe');
  END IF;
  BEGIN
    INSERT INTO public.remplacements_seance
      (session_id, evenement, enseignant_titulaire_id, enseignant_remplacant_id, acteur_id, cle_idempotence, origine)
    VALUES (v_s.id, 'remplacement_designe_admin', CASE WHEN p_enseignant = v_s.teacher_id THEN v_effectif ELSE v_s.teacher_id END,
            p_enseignant, auth.uid(), pg_catalog.gen_random_uuid(), 'changement_classe');
    v_limite := CASE WHEN v_maintenant >= v_seuil OR private.snt_seance_tenue(v_s.id, v_seuil) THEN v_s.ended_at ELSE v_seuil END;
    IF v_limite - v_maintenant < interval '5 minutes' THEN
      RAISE EXCEPTION 'TropTard' USING ERRCODE = 'P0T30';
    END IF;
  EXCEPTION WHEN SQLSTATE 'P0T30' THEN
    RETURN pg_catalog.jsonb_build_object('etat', 'trop_tard');
  END;
  PERFORM public.log_sensitive_access('replacement_admin_assigned', 'remplacements_seance', v_s.id::text,
    pg_catalog.jsonb_build_object('session_id', v_s.id, 'replacement_teacher_id', p_enseignant,
      'changement_classe', true, 'pendant_la_seance', true));
  RETURN pg_catalog.jsonb_build_object('etat', 'maintenant', 'limite', v_limite);
END;
$$;
ALTER FUNCTION private.seance_en_cours_confier(uuid, uuid) OWNER TO postgres;
REVOKE ALL ON FUNCTION private.seance_en_cours_confier(uuid, uuid) FROM PUBLIC, anon, authenticated, service_role;

-- La decision de la direction tient jusqu'a la fin de ce cours, quoi qu'il arrive ensuite (le nomme ne vient pas, un collegue
-- est pris) : vrai quand le dernier « changement_classe » de la seance designe quelqu'un d'autre que lui.
CREATE OR REPLACE FUNCTION private.ecarte_par_changement(p_session uuid, p_enseignant uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT coalesce((SELECT r.enseignant_remplacant_id <> p_enseignant
                     FROM public.remplacements_seance r
                    WHERE r.session_id = p_session AND r.origine = 'changement_classe'
                    ORDER BY r.cree_le DESC, r.id DESC LIMIT 1), false);
$$;
ALTER FUNCTION private.ecarte_par_changement(uuid, uuid) OWNER TO postgres;
REVOKE ALL ON FUNCTION private.ecarte_par_changement(uuid, uuid) FROM PUBLIC, anon, authenticated, service_role;

-- L'ancien ne reprend pas un cours que la direction a donne au nomme.
SELECT private.lot1_inserer('private.a3bis_premier_entre(uuid,uuid,uuid,timestamptz)'::regprocedure,
  'AND (g.profile_id = p_remplacant OR g.emis_le >= p_depuis)',
  'AND (g.profile_id = p_remplacant OR (g.emis_le >= p_depuis AND NOT private.ecarte_par_changement(p_session_id, g.profile_id)))');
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
           AND NOT private.ecarte_par_changement(s.id, s.teacher_id)
           AND x.evenement IN (''remplacement_pris'', ''remplacement_designe_admin'')
');
-- Il lit pourquoi, a la porte : la seance est confiee a un autre enseignant.
SELECT private.lot1_inserer((SELECT p.oid::regprocedure FROM pg_catalog.pg_proc p WHERE p.proname = 'motif_refus_salle' AND p.pronamespace = 'public'::regnamespace),
  '  -- H28 (19/12/2026) : le remplacant retenu qui n''est pas venu ou qui est sorti, et dont la seance a ete confiee a un
', '  -- 01/01/2027 : la direction a change l''enseignant de la classe pendant ce cours.
  if p_eleve_id is null
     and v_seance.status in (''planned'', ''preflight'', ''in_progress'')
     and exists (select 1 from public.sessions s6 where s6.id = p_session_id and s6.teacher_id = p_profile_id)
     and private.ecarte_par_changement(p_session_id, p_profile_id)
     and private.c29_enseignant_effectif_session(p_session_id) is distinct from p_profile_id then
    return jsonb_build_object(''motif'', ''confiee_autre'', ''fin_utc'', v_seance.ended_at, ''ouverture_utc'', null,
                              ''grace_minutes'', v_grace);
  end if;

  -- H28 (19/12/2026) : le remplacant retenu qui n''est pas venu ou qui est sorti, et dont la seance a ete confiee a un
');

SELECT private.lot1_inserer('public.reaffecter_enseignant_classe(uuid,uuid,text)'::regprocedure,
  '  v_message text;
BEGIN
', '  v_message text;
  v_en_cours jsonb;
BEGIN
');
SELECT private.lot1_inserer('public.reaffecter_enseignant_classe(uuid,uuid,text)'::regprocedure,
  '  UPDATE public.groupes SET teacher_id = p_enseignant_id WHERE id = p_groupe_id;
', '  UPDATE public.groupes SET teacher_id = p_enseignant_id WHERE id = p_groupe_id;
  -- 01/01/2027 : le cours en cours aussi, si personne ne le tient.
  v_en_cours := private.seance_en_cours_confier(p_groupe_id, p_enseignant_id);
');
SELECT private.lot1_inserer('public.reaffecter_enseignant_classe(uuid,uuid,text)'::regprocedure,
  '''etat'', ''reaffecte'', ''seances'', v_seances)', '''etat'', ''reaffecte'', ''seances'', v_seances, ''seanceEnCours'', v_en_cours ->> ''etat'', ''peutEntrerJusqua'', v_en_cours ->> ''limite'')');
SELECT private.lot1_inserer('public.changer_enseignant_classe(uuid,uuid,text,uuid)'::regprocedure,
  '                 ''sansDisponibilite'', v_sans_dispo);', '                 ''sansDisponibilite'', v_sans_dispo,
                 ''seanceEnCours'', v_r ->> ''seanceEnCours'', ''peutEntrerJusqua'', v_r ->> ''peutEntrerJusqua'');');

-- Ni l'assiduite, ni le non-retour, ni le bilan par enseignant.
SELECT private.lot1_inserer('private.assiduite_apres_remplacement()'::regprocedure,
  'BEGIN
  BEGIN
', 'BEGIN
  -- Des que la direction a change l''enseignant pendant ce cours, aucun evenement du jour ne compte contre l''ancien.
  IF EXISTS (SELECT 1 FROM public.remplacements_seance c WHERE c.session_id = NEW.session_id AND c.origine = ''changement_classe'') THEN
    RETURN NULL;
  END IF;
  BEGIN
');
SELECT private.lot1_inserer('private.absence_non_retour_apres_remplacement()'::regprocedure,
  'BEGIN
  BEGIN
', 'BEGIN
  IF EXISTS (SELECT 1 FROM public.remplacements_seance c WHERE c.session_id = NEW.session_id AND c.origine = ''changement_classe'') THEN
    RETURN NULL;
  END IF;
  BEGIN
');
SELECT private.lot1_inserer('public.remplacements_direction(timestamptz,timestamptz)'::regprocedure,
  '              JOIN public.profiles p ON p.id = x.titulaire_id
', '              JOIN public.profiles p ON p.id = x.titulaire_id
               AND NOT EXISTS (SELECT 1 FROM public.remplacements_seance c WHERE c.session_id = x.seance_id AND c.origine = ''changement_classe'')
');

-- Le titulaire revenu (B puis A) n'est le remplacant de personne : il ne lit pas « un remplacant donne ce cours », la famille
-- ne lit pas « un remplacant arrive », et ses minutes ne comptent qu'une fois.
SELECT private.lot1_inserer('public.remplacements_direction(timestamptz,timestamptz)'::regprocedure,
  '         AND s.started_at >= p_debut AND s.started_at < p_fin
    ), sans_eleve AS (
', '         AND s.started_at >= p_debut AND s.started_at < p_fin
         AND d.enseignant_remplacant_id IS DISTINCT FROM s.teacher_id
    ), sans_eleve AS (
');
-- Il lit « Votre cours vous est rendu », par l'avis existant.
SELECT private.lot1_inserer('public.remplacements_seance_notifier_enseignants()'::regprocedure,
  '              ''portee'', v_portee,
', '              ''portee'', v_portee,
              ''rendu'', CASE WHEN EXISTS (SELECT 1 FROM public.sessions s WHERE s.id = NEW.session_id AND s.teacher_id = NEW.enseignant_remplacant_id) THEN true END,
');
SELECT private.lot1_inserer('private.notifier_classe_remplacements()'::regprocedure,
  '  -- H23 (18/12/2026) : une absence declaree pour une seance', '  -- 01/01/2027 : le titulaire reprend son cours.
  IF NEW.enseignant_remplacant_id = (SELECT s.teacher_id FROM public.sessions s WHERE s.id = NEW.session_id) THEN
    RETURN NULL;
  END IF;
  -- H23 (18/12/2026) : une absence declaree pour une seance');
SELECT private.lot1_inserer('public.seances_prises_en_remplacement()'::regprocedure,
  '   WHERE r.enseignant_remplacant_id = auth.uid()
', '   WHERE r.enseignant_remplacant_id = auth.uid()
     AND NOT EXISTS (SELECT 1 FROM public.sessions s WHERE s.id = r.session_id AND s.teacher_id = auth.uid())
');
SELECT private.lot1_inserer('private.snt_seance_tenue(uuid,timestamptz)'::regprocedure,
  'ARRAY[v_s.teacher_id, v_s.remplacant]', 'ARRAY[v_s.teacher_id, nullif(v_s.remplacant, v_s.teacher_id)]');
SELECT private.lot1_inserer('public.salle_etat_attente(uuid)'::regprocedure,
  '  SELECT r.evenement, r.cree_le INTO v_dernier
    FROM public.remplacements_seance r
   WHERE r.session_id = p_session
', '  SELECT r.evenement, r.cree_le INTO v_dernier
    FROM public.remplacements_seance r
   WHERE r.session_id = p_session
     AND NOT EXISTS (SELECT 1 FROM public.sessions s
                      WHERE s.id = p_session AND s.teacher_id = (SELECT d.enseignant_remplacant_id FROM public.remplacements_seance d
                        WHERE d.session_id = p_session ORDER BY d.cree_le DESC, d.id DESC LIMIT 1))
');
DO $vue$
DECLARE
  v_def text := pg_catalog.pg_get_viewdef('public.mes_seances_enseignant_v'::pg_catalog.regclass);
  v_opt text := (SELECT pg_catalog.array_to_string(c.reloptions, ', ') FROM pg_catalog.pg_class c WHERE c.oid = 'public.mes_seances_enseignant_v'::pg_catalog.regclass);
  v_ancre constant text := 'THEN ''remplacant_confirme''::text';
BEGIN
  IF pg_catalog.strpos(v_def, 'r.enseignant_remplacant_id IS DISTINCT FROM s.teacher_id') > 0 THEN
    RETURN;
  END IF;
  IF pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, v_ancre, '')) <> pg_catalog.length(v_ancre) THEN
    RAISE EXCEPTION 'mes_seances_enseignant_v : l''etat du remplacant est introuvable';
  END IF;
  EXECUTE 'CREATE OR REPLACE VIEW public.mes_seances_enseignant_v' || coalesce(' WITH (' || v_opt || ')', '') || ' AS '
    || pg_catalog.replace(v_def, v_ancre, 'AND (r.enseignant_remplacant_id IS DISTINCT FROM s.teacher_id) ' || v_ancre);
END
$vue$;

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
