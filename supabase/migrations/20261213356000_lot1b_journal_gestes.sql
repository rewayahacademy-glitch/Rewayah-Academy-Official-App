-- LOT 1-B (13/12/2026) : le journal du dossier (private.ge_journal) ecrit par les gestes qui ne l'ecrivaient pas
-- (inventaire ligne 84 ; CARTE-CONSEQUENCES : « Plusieurs gestes n'ecrivent pas ge_journal »).
--
-- Gestes raccordes, chacun une ligne « fait » apres sa reussite (jamais avant, jamais sur un refus : le refus leve une
-- exception et la ligne s'annule avec le geste) :
--   ajouter_eleve_groupe (ajout direct depuis la page Classe, et publication d'une classe depuis une offre)
--                                  -> geste ajouter_eleve_groupe, cible eleve, details {classe}
--   app_private.deplacer_membre_classe (transferer_eleve et fusionner_classes passent par lui)
--                                  -> geste deplacer_membre_classe, cible eleve, code transfert ou fusion,
--                                     details {source, cible}
--   pause_exception_accorder      -> cible eleve, details {pause, debut, fin}
--   pause_decider                 -> cible eleve, code pause_acceptee ou pause_refusee, details {pause}
--   pause_exception_terminer      -> cible eleve, details {pause, fin}
--   donner_niveau_classe          -> cible classe, details {ancien_niveau, niveau, eleves_places, eleves_en_attente}
--   definir_mon_whatsapp          -> cible foyer, details vides : le numero n'est JAMAIS ecrit au journal
-- Le motif du geste est garde dans la colonne motif (comme les autres gestes) ; le dossier ne l'affiche pas.
--
-- Pas de double ligne : le placement par private.ge_pl_placer (placer_eleve, accepter_et_placer, placer_plusieurs,
-- placer_choix_classe) ecrit deja sa propre ligne (ge_conclure) ; il appelle ajouter_eleve_groupe sous le reglage de
-- transaction rewayah.ge_journal_appelant = on, que private.ge_journal_noter lit pour se taire.
--
-- L'auteur : private.ge_acteur() (une personne de l'equipe, ou l'agent IA avec sa cle) ; a defaut, le compte connecte
-- (la famille pour son numero WhatsApp).
--
-- Retouches PAR ANCRAGE (corps relus en production le 13/12/2026, empreintes verifiees). Additive, sans effacement,
-- sans BEGIN ni COMMIT.

DO $preflight$
DECLARE
  v record;
BEGIN
  FOR v IN SELECT * FROM (VALUES
    ('public.ajouter_eleve_groupe(uuid,uuid,text)', '10d79fb677278ec3300ab458cba30b0a'),
    ('private.ge_pl_placer(uuid,uuid,text)', '5f21c4cdfe03917300822a758b6e0554'),
    ('app_private.deplacer_membre_classe(uuid,uuid,uuid,text)', 'c03f8198327d0b40f98f4370d63479f4'),
    ('public.pause_exception_accorder(uuid,date,date,text)', '9c8385acf14d3b2e4c37426fb739eccc'),
    ('public.pause_decider(uuid,boolean,text)', '1c62adcec8bc33510fdeb5ae8b28eba8'),
    ('public.pause_exception_terminer(uuid,date)', '7c8ecd2b14d861be8aa1881459dd7be8'),
    ('public.donner_niveau_classe(uuid,uuid,text)', 'a53336ed821fd492657f9e9685f3ea7a'),
    ('public.definir_mon_whatsapp(text)', '0fa41ed55a533e91e4c57e11894b0eff')) t(signature, empreinte)
  LOOP
    IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure(v.signature))
       IS DISTINCT FROM v.empreinte THEN
      RAISE EXCEPTION 'LOT1B : % a change depuis la relecture du 13/12 (attendu md5 %), relire', v.signature, v.empreinte;
    END IF;
  END LOOP;
END
$preflight$;

CREATE OR REPLACE FUNCTION pg_temp.remplacer(p_def text, p_avant text, p_apres text, p_n integer, p_nom text)
RETURNS text
LANGUAGE plpgsql
AS $f$
DECLARE
  v_n integer;
BEGIN
  v_n := (pg_catalog.length(p_def) - pg_catalog.length(pg_catalog.replace(p_def, p_avant, '')))
         / pg_catalog.length(p_avant);
  IF v_n <> p_n THEN
    RAISE EXCEPTION 'LOT1B : ancre % trouvee % fois (% attendue)', p_nom, v_n, p_n;
  END IF;
  RETURN pg_catalog.replace(p_def, p_avant, p_apres);
END;
$f$;

CREATE OR REPLACE FUNCTION private.ge_journal_noter(p_geste text, p_cible_type text, p_cible_id uuid, p_foyer uuid,
  p_code text, p_motif text, p_details jsonb DEFAULT '{}'::jsonb)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_acteur uuid;
  v_agent boolean := false;
  v_cle uuid;
BEGIN
  -- Un geste qui ecrit deja sa ligne (placement) appelle sous ce reglage : pas de double ligne.
  IF coalesce(pg_catalog.current_setting('rewayah.ge_journal_appelant', true), '') = 'on' THEN
    RETURN;
  END IF;
  SELECT a.profile_id, a.par_agent, a.agent_cle_id INTO v_acteur, v_agent, v_cle FROM private.ge_acteur() a LIMIT 1;
  IF v_acteur IS NULL THEN
    SELECT p.id INTO v_acteur FROM public.profiles p WHERE p.id = auth.uid();
  END IF;
  INSERT INTO private.ge_journal
    (geste, acteur_id, par_agent, agent_cle_id, cible_type, cible_id, foyer_id, issue, code, motif, details)
  VALUES
    (p_geste, v_acteur, coalesce(v_agent, false), v_cle, p_cible_type, p_cible_id, p_foyer, 'fait',
     coalesce(nullif(p_code, ''), 'fait'), nullif(pg_catalog.btrim(coalesce(p_motif, '')), ''),
     coalesce(p_details, '{}'::jsonb));
END;
$function$;
REVOKE ALL ON FUNCTION private.ge_journal_noter(text, text, uuid, uuid, text, text, jsonb) FROM PUBLIC, anon, authenticated;
COMMENT ON FUNCTION private.ge_journal_noter(text, text, uuid, uuid, text, text, jsonb) IS
  'LOT1B : une ligne « fait » au journal des gestes, pour les gestes qui ne passent pas par ge_conclure. Se tait sous rewayah.ge_journal_appelant = on.';

DO $patch$
DECLARE
  v_def text;
BEGIN
  -- ajouter_eleve_groupe
  v_def := pg_catalog.pg_get_functiondef('public.ajouter_eleve_groupe(uuid,uuid,text)'::pg_catalog.regprocedure);
  v_def := pg_temp.remplacer(v_def,
    '    jsonb_build_object(''student_id'', p_student_profile_id, ''motif'', p_motif)
  );
end;',
    '    jsonb_build_object(''student_id'', p_student_profile_id, ''motif'', p_motif)
  );
  -- LOT 1-B : le journal du dossier.
  perform private.ge_journal_noter(''ajouter_eleve_groupe'', ''eleve'', p_student_profile_id,
    private.ge_foyer_de(p_student_profile_id), ''fait'', p_motif, pg_catalog.jsonb_build_object(''classe'', p_groupe_id));
end;', 1, 'ajouter');
  EXECUTE v_def;

  -- ge_pl_placer : sa ligne est ecrite par ge_conclure ; l'ajout se tait.
  v_def := pg_catalog.pg_get_functiondef('private.ge_pl_placer(uuid,uuid,text)'::pg_catalog.regprocedure);
  v_def := pg_temp.remplacer(v_def,
    '    PERFORM public.ajouter_eleve_groupe(p_classe, p_eleve, p_motif);',
    '    PERFORM pg_catalog.set_config(''rewayah.ge_journal_appelant'', ''on'', true);
    PERFORM public.ajouter_eleve_groupe(p_classe, p_eleve, p_motif);
    PERFORM pg_catalog.set_config(''rewayah.ge_journal_appelant'', '''', true);', 1, 'placer');
  EXECUTE v_def;

  -- deplacer_membre_classe
  v_def := pg_catalog.pg_get_functiondef('app_private.deplacer_membre_classe(uuid,uuid,uuid,text)'::pg_catalog.regprocedure);
  v_def := pg_temp.remplacer(v_def,
    '  WHERE eleve.id = p_eleve_id;
END;',
    '  WHERE eleve.id = p_eleve_id;

  -- LOT 1-B : le journal du dossier.
  PERFORM private.ge_journal_noter(''deplacer_membre_classe'', ''eleve'', p_eleve_id, private.ge_foyer_de(p_eleve_id),
    CASE WHEN p_motif LIKE ''fusion%'' THEN ''fusion'' ELSE ''transfert'' END, p_motif,
    pg_catalog.jsonb_build_object(''source'', p_source_id, ''cible'', p_cible_id));
END;', 1, 'deplacer');
  EXECUTE v_def;

  -- pause_exception_accorder
  v_def := pg_catalog.pg_get_functiondef('public.pause_exception_accorder(uuid,date,date,text)'::pg_catalog.regprocedure);
  v_def := pg_temp.remplacer(v_def,
    '  RETURNING id INTO v_id;
  RETURN v_id;',
    '  RETURNING id INTO v_id;
  -- LOT 1-B : le journal du dossier.
  PERFORM private.ge_journal_noter(''pause_exception_accorder'', ''eleve'', p_eleve_id, private.ge_foyer_de(p_eleve_id),
    ''fait'', v_motif, pg_catalog.jsonb_build_object(''pause'', v_id, ''debut'', v_debut, ''fin'', p_fin));
  RETURN v_id;', 1, 'accorder');
  EXECUTE v_def;

  -- pause_decider
  v_def := pg_catalog.pg_get_functiondef('public.pause_decider(uuid,boolean,text)'::pg_catalog.regprocedure);
  v_def := pg_temp.remplacer(v_def,
    '  PERFORM private.pause_notifier_reponse(p.id);
END;',
    '  PERFORM private.pause_notifier_reponse(p.id);
  -- LOT 1-B : le journal du dossier.
  PERFORM private.ge_journal_noter(''pause_decider'', ''eleve'', p.student_id, private.ge_foyer_de(p.student_id),
    CASE WHEN p_accepter THEN ''pause_acceptee'' ELSE ''pause_refusee'' END, v_motif,
    pg_catalog.jsonb_build_object(''pause'', p.id));
END;', 1, 'decider');
  EXECUTE v_def;

  -- pause_exception_terminer
  v_def := pg_catalog.pg_get_functiondef('public.pause_exception_terminer(uuid,date)'::pg_catalog.regprocedure);
  v_def := pg_temp.remplacer(v_def,
    '         terminee_le = pg_catalog.now()
   WHERE id = p.id;
END;',
    '         terminee_le = pg_catalog.now()
   WHERE id = p.id;
  -- LOT 1-B : le journal du dossier.
  PERFORM private.ge_journal_noter(''pause_exception_terminer'', ''eleve'', p.student_id, private.ge_foyer_de(p.student_id),
    ''fait'', NULL, pg_catalog.jsonb_build_object(''pause'', p.id, ''fin'', p_fin));
END;', 1, 'terminer');
  EXECUTE v_def;

  -- donner_niveau_classe
  v_def := pg_catalog.pg_get_functiondef('public.donner_niveau_classe(uuid,uuid,text)'::pg_catalog.regprocedure);
  v_def := pg_temp.remplacer(v_def,
    '  RETURN pg_catalog.jsonb_build_object(''eleves_places'', v_places, ''eleves_en_attente'', v_attente);',
    '  -- LOT 1-B : le journal de la classe.
  PERFORM private.ge_journal_noter(''donner_niveau_classe'', ''classe'', p_groupe_id, NULL, ''fait'', p_motif,
    pg_catalog.jsonb_build_object(''ancien_niveau'', v_ancien, ''niveau'', p_niveau_id,
                                  ''eleves_places'', v_places, ''eleves_en_attente'', v_attente));
  RETURN pg_catalog.jsonb_build_object(''eleves_places'', v_places, ''eleves_en_attente'', v_attente);', 1, 'niveau');
  EXECUTE v_def;

  -- definir_mon_whatsapp : jamais le numero au journal.
  v_def := pg_catalog.pg_get_functiondef('public.definir_mon_whatsapp(text)'::pg_catalog.regprocedure);
  v_def := pg_temp.remplacer(v_def,
    '    SET telephone = EXCLUDED.telephone, telephone_brut = NULL;
END;',
    '    SET telephone = EXCLUDED.telephone, telephone_brut = NULL;
  -- LOT 1-B : le journal de la famille, sans le numero.
  PERFORM private.ge_journal_noter(''definir_mon_whatsapp'', ''foyer'', private.ge_foyer_de(auth.uid()),
    private.ge_foyer_de(auth.uid()), ''fait'', NULL, ''{}''::jsonb);
END;', 1, 'whatsapp');
  EXECUTE v_def;
END
$patch$;
