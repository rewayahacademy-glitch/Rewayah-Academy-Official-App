DO $m$ DECLARE t text := $charge$
-- Accepter une classe change le format de la demande.
CREATE OR REPLACE FUNCTION public.repondre_contre_proposition(p_demande uuid, p_accepte boolean, p_cle uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_acteur uuid := auth.uid();
  v_d public.demandes_horaires_famille%ROWTYPE;
  v_emp text;
  v_i private.ge_idempotence;
  v_foyer uuid;
  v_rep text := CASE WHEN p_accepte THEN 'acceptee' ELSE 'refusee' END;
  v_cp jsonb;
  v_classe uuid;
  v_reponse jsonb;
BEGIN
  IF p_demande IS NULL OR p_accepte IS NULL OR p_cle IS NULL THEN
    RAISE EXCEPTION 'ContrePropositionParametresInvalides' USING ERRCODE = '22023';
  END IF;
  SELECT d.* INTO v_d FROM public.demandes_horaires_famille d WHERE d.id = p_demande;
  IF NOT FOUND
     OR NOT coalesce(public.app_account_valid() AND public.app_role() IN ('guardian', 'student'), false)
     OR NOT coalesce(public.peut_decrire_apprenant(v_d.eleve_id), false) THEN
    RAISE EXCEPTION 'ContrePropositionNonAutorisee' USING ERRCODE = '42501';
  END IF;

  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('ge:cle:' || v_acteur::text || ':' || p_cle::text, 0));
  v_emp := pg_catalog.md5(pg_catalog.jsonb_build_object('d', p_demande, 'a', p_accepte)::text);
  SELECT i.* INTO v_i FROM private.ge_idempotence i WHERE i.acteur_id = v_acteur AND i.cle = p_cle;
  IF FOUND THEN
    IF v_i.geste = 'repondre_contre_proposition' AND v_i.empreinte = v_emp THEN
      RETURN v_i.reponse || pg_catalog.jsonb_build_object('rejoue', true);
    END IF;
    RETURN private.ge_reponse(false, 'cle_deja_utilisee', '{}'::jsonb, '{}'::jsonb);
  END IF;

  v_foyer := private.ge_foyer_de(v_d.eleve_id);
  PERFORM private.ge_verrouiller('foyer', coalesce(v_foyer, v_d.eleve_id));
  PERFORM private.ge_verrouiller('eleve', v_d.eleve_id);
  SELECT d.* INTO v_d FROM public.demandes_horaires_famille d WHERE d.id = p_demande FOR UPDATE;

  IF v_d.etat <> 'envoyee' THEN
    RETURN private.ge_reponse(false, 'demande_deja_traitee', pg_catalog.jsonb_build_object('etat', v_d.etat), '{}'::jsonb);
  ELSIF v_d.contre_proposition IS NULL THEN
    RETURN private.ge_reponse(false, 'aucune_contre_proposition', '{}'::jsonb, '{}'::jsonb);
  ELSIF v_d.contre_proposition_reponse IS NOT NULL THEN
    RETURN private.ge_reponse(v_d.contre_proposition_reponse = v_rep,
             CASE WHEN v_d.contre_proposition_reponse = v_rep THEN 'deja_fait' ELSE 'deja_repondu' END,
             pg_catalog.jsonb_build_object('reponse', v_d.contre_proposition_reponse), '{}'::jsonb);
  ELSIF v_d.contre_proposition_echeance < pg_catalog.now() THEN
    RETURN private.ge_reponse(false, 'echeance_depassee', '{}'::jsonb, '{}'::jsonb);
  END IF;

  v_cp := v_d.contre_proposition;
  IF p_accepte THEN
    IF v_cp ->> 'sorte' = 'classe' THEN
      v_classe := (v_cp ->> 'classe')::uuid;
      IF NOT EXISTS (SELECT 1 FROM public.groupes g WHERE g.id = v_classe AND g.ended_at IS NULL
                        AND (SELECT pg_catalog.count(*) FROM public.groupe_membres m
                              WHERE m.groupe_id = g.id AND m.left_at IS NULL) < g.seuil_max) THEN
        RETURN private.ge_reponse(false, 'plus_de_place', '{}'::jsonb, '{}'::jsonb);
      END IF;
    END IF;
    UPDATE public.demandes_horaires_famille
       SET jours = ARRAY(SELECT x::smallint FROM pg_catalog.jsonb_array_elements_text(v_cp -> 'jours') x),
           heures_locales = ARRAY(SELECT x::smallint FROM pg_catalog.jsonb_array_elements_text(v_cp -> 'heures_locales') x),
           fuseau_iana = v_cp ->> 'fuseau',
           -- CY-S2 : la minute du creneau propose (NULL quand toutes valent 0).
           minutes_locales = CASE WHEN pg_catalog.jsonb_typeof(v_cp -> 'minutes_locales') = 'array'
                                       AND EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements_text(v_cp -> 'minutes_locales') z
                                                    WHERE z <> '0')
                                  THEN ARRAY(SELECT z.v::smallint
                                               FROM pg_catalog.jsonb_array_elements_text(v_cp -> 'minutes_locales')
                                                    WITH ORDINALITY z(v, o) ORDER BY z.o) END,
           source = CASE WHEN v_classe IS NOT NULL THEN 'classe' ELSE 'personnalisee' END,
           offre_id = NULL,
           -- La famille accepte une classe a la place du cours individuel : la demande devient une demande de classe.
           format = CASE WHEN v_classe IS NOT NULL THEN 'classe' ELSE format END,
           duree_minutes = CASE WHEN v_classe IS NULL THEN duree_minutes END,
           seances_semaine = CASE WHEN v_classe IS NULL THEN seances_semaine END,
           prix_mineur = CASE WHEN v_classe IS NULL THEN prix_mineur END,
           groupe_souhaite_id = v_classe,
           contre_proposition_reponse = 'acceptee',
           contre_proposition_repondue_le = pg_catalog.now(),
           updated_at = pg_catalog.now()
     WHERE id = p_demande;
    -- La famille a pris une classe : le choix retenu pour l'eleve le dit aussi.
    IF v_classe IS NOT NULL THEN
      UPDATE public.student_profiles SET format_souhaite = 'classe'
       WHERE profile_id = v_d.eleve_id AND format_souhaite = 'individuel';
    END IF;
  ELSE
    UPDATE public.demandes_horaires_famille
       SET contre_proposition_reponse = 'refusee', contre_proposition_repondue_le = pg_catalog.now(),
           updated_at = pg_catalog.now()
     WHERE id = p_demande;
  END IF;

  INSERT INTO private.ge_journal (geste, acteur_id, cible_type, cible_id, foyer_id, issue, code, details)
  VALUES ('repondre_contre_proposition', v_acteur, 'demande', p_demande, v_foyer, 'fait', 'fait',
          pg_catalog.jsonb_build_object('reponse', v_rep, 'contre_proposition', v_cp));
  -- CY-S2 : une notification regroupee par membre de la direction (acceptees, refusees), plus une par reponse.
  PERFORM private.cy_notifier_groupe('creneaux_reponse_famille', p_demande,
    pg_catalog.jsonb_build_object(CASE WHEN p_accepte THEN 'acceptees' ELSE 'refusees' END, 1),
    pg_catalog.jsonb_build_object('reponse', v_rep));
  IF p_accepte THEN
    PERFORM private.cy_verifier_seuil(p_demande);
  END IF;

  v_reponse := private.ge_reponse(true, 'fait', '{}'::jsonb,
                 pg_catalog.jsonb_build_object('demande', p_demande, 'reponse', v_rep));
  INSERT INTO private.ge_idempotence (acteur_id, cle, geste, empreinte, reponse)
  VALUES (v_acteur, p_cle, 'repondre_contre_proposition', v_emp, v_reponse);
  RETURN v_reponse;
END;
$function$;
$charge$; BEGIN IF pg_catalog.md5(t) <> '2179bf3691845f94fe4ca575b513f293' THEN RAISE EXCEPTION 'morceau 9 : texte abime, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('public.contre_proposer(uuid,jsonb,text,uuid,integer)')) IS DISTINCT FROM 'ed1dc24f20a2b4593ed48266df494be8' THEN
  RAISE EXCEPTION 'morceau 9 : le morceau 8 n''est pas installe, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('public.repondre_contre_proposition(uuid,boolean,uuid)')) = '44dad6b34ab6a3224b300c53db60bd10' THEN
  RAISE EXCEPTION 'morceau 9 : deja installe, rien n''est refait'; END IF;
EXECUTE t; END $m$;
