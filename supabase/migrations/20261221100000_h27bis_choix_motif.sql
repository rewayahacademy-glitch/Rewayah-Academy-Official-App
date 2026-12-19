-- H27-BIS (pilote, 19/12/2026) : deux restes de H27. Chaine de chaque point et preuves :
-- docs/current/HARMONISATION-2026-12-17/H27BIS-CHOIX-MOTIF.md.
--
-- Ce qui change, et rien d'autre :
--   1. Le choix de la personne est respecte (decision du pilote du 19/12/2026, regle 8 de CLAUDE.md ; H27 0 point 13).
--      Depuis H27, un enseignant qui a coupe la categorie de push "remplacements" recoit ses alertes par courriel (repli
--      H15, reglage courriels.repli_sans_push). Desormais :
--        - les offres envoyees a toute l'equipe (remplacement_pre_alerte, remplacement_propose ; nouveau reglage
--          courriels.repli_respecte_choix) : categorie coupee alors que son push marche (private.push_marche(p)), rien ne
--          part, ni push ni courriel (la cloche la garde) ; son push ne marche pas du tout (aucun appareil, dernier envoi
--          en echec), le repli par courriel de H15 reste ;
--        - les alertes qui la concernent elle-meme (remplacement_avertissement, remplacement_pris:remplacant,
--          remplacement_pris:remplacant_maintenant) et celles de la direction (remplacement_personne_en_salle,
--          enseignant_sorti_salle, seance_reportee_direction) : repli par courriel quand le push ne la joint pas,
--          categorie coupee comprise (H27, inchange).
--      Une seule fonction retouchee : private.courriel_repli_sans_push (lue par public.courriel_enfiler et
--      public.courriel_depuis_notification, qui ne changent pas). Le push lui-meme n'est jamais envoye quand la
--      categorie est coupee (private.push_depuis_notification, relue, inchangee).
--   2. Le courriel "seance annulee" dit pourquoi : rien a changer ici. La notification porte deja motif_annulation_code
--      et motif_annulation (H27, private.notifier_classe) et public.courriel_depuis_notification passe ses parametres
--      au courriel (NEW.params || destination) ; les textes sont dans supabase/functions/_shared/courriel/. Le scenario
--      du lot le verifie sur la file des courriels.
--
-- Fonction remplacee (CREATE OR REPLACE, corps de H27 recopie puis retouche), md5(prosrc) avant -> apres :
--   f8c400b0ff0a20d20b97db5cbad3ad91 -> ffabb6432301df9cc24787e23182af8e  private.courriel_repli_sans_push(text,uuid)
--
-- Mots d'effacement : aucun (ni suppression d'objet, ni effacement de lignes, ni vidage de table). Un INSERT d'un
-- reglage (public.app_config, cle nouvelle courriels.repli_respecte_choix, ON CONFLICT DO NOTHING) ; aucune donnee de
-- personne. ASCII seulement.
-- Sans BEGIN ni COMMIT de premier niveau. Rejouable.


-- ---------------------------------------------------------------------------------------------------------------------
-- 0. Preflight : H27 installee (20261221000000) ; le corps remplace est celui de H27 (md5 de prosrc, base locale apres
--    toutes les migrations, H27 comprise, 19/12/2026), ou deja celui de ce lot ; les reglages lus existent.
-- ---------------------------------------------------------------------------------------------------------------------
DO $preflight$
DECLARE
  v_md5 text;
BEGIN
  IF pg_catalog.to_regprocedure('private.push_marche(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.push_marche(uuid,text)') IS NULL
     OR pg_catalog.to_regprocedure('private.app_config_liste(text)') IS NULL
     OR pg_catalog.to_regprocedure('private.seance_motif_annulation(uuid)') IS NULL
     OR NOT EXISTS (SELECT 1 FROM public.app_config WHERE key = 'courriels.repli_sans_push'
                     AND pg_catalog.jsonb_typeof(value) = 'array') THEN
    RAISE EXCEPTION 'H27-BIS : H27 (20261221000000) ou H15 (20261218500000) n''est pas installee';
  END IF;
  SELECT pg_catalog.md5(p.prosrc) INTO v_md5 FROM pg_catalog.pg_proc p
   WHERE p.oid = pg_catalog.to_regprocedure('private.courriel_repli_sans_push(text,uuid)');
  IF v_md5 IS NULL OR v_md5 NOT IN ('f8c400b0ff0a20d20b97db5cbad3ad91', 'ffabb6432301df9cc24787e23182af8e') THEN
    RAISE EXCEPTION 'H27-BIS preflight : corps inattendu pour private.courriel_repli_sans_push(text,uuid) (md5 prosrc %), relire la production', v_md5;
  END IF;
END
$preflight$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 1. Reglage (jamais en dur dans le code) : les modeles du repli qui respectent la categorie coupee par la personne.
--    Les offres envoyees a toute l'equipe. Un modele nomme couvre toutes ses portees ("modele" ou "modele:portee").
-- ---------------------------------------------------------------------------------------------------------------------
INSERT INTO public.app_config (key, value) VALUES
  ('courriels.repli_respecte_choix', pg_catalog.to_jsonb(ARRAY[
     'remplacement_pre_alerte', 'remplacement_propose']::text[]))
ON CONFLICT (key) DO NOTHING;

-- ---------------------------------------------------------------------------------------------------------------------
-- 2. Le repli : ce modele, pour cette personne, part-il par courriel faute de push ?
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.courriel_repli_sans_push(p_modele text, p_profil uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  -- H27-BIS (19/12/2026).
  v_choix text[];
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
  -- H27-BIS (19/12/2026, decision du pilote) : une offre envoyee a toute l'equipe (reglage courriels.repli_respecte_choix)
  -- respecte le choix de la personne. Categorie coupee alors que son push marche : rien ne part, la cloche la garde. Son
  -- push ne marche pas du tout : le repli de H15.
  v_choix := private.app_config_liste('courriels.repli_respecte_choix');
  IF p_modele = ANY (v_choix) OR pg_catalog.split_part(p_modele, ':', 1) = ANY (v_choix) THEN
    RETURN NOT private.push_marche(p_profil);
  END IF;
  -- H27 (19/12/2026, H17 5.9) : une personne qui a coupe la categorie de cette alerte n'est pas joignable par push.
  RETURN NOT private.push_marche(p_profil, p_modele);
END;
$function$;
COMMENT ON FUNCTION private.courriel_repli_sans_push(text, uuid) IS
  'H15 (18/12/2026), H27, H27-BIS (19/12/2026) : vrai quand le modele est dans le reglage courriels.repli_sans_push, que la personne est un enseignant ou une personne de la direction au compte actif, et que le push ne la joint pas : pour un modele du reglage courriels.repli_respecte_choix (les offres a toute l''equipe), son push ne marche pas du tout (private.push_marche(uuid)) ; pour les autres, son push ne marche pas ou elle a coupe la categorie de l''alerte (private.push_marche(uuid, text)). Lue par public.courriel_enfiler et public.courriel_depuis_notification. Privee.';

-- ---------------------------------------------------------------------------------------------------------------------
-- 3. Droits : jamais a PUBLIC ni a anon ; agent_ro jamais ; aucun client (fonction privee, proprietaire seul).
-- ---------------------------------------------------------------------------------------------------------------------
ALTER FUNCTION private.courriel_repli_sans_push(text, uuid) OWNER TO postgres;
DO $droits$
DECLARE
  v_role text;
BEGIN
  REVOKE ALL ON FUNCTION private.courriel_repli_sans_push(text, uuid) FROM PUBLIC;
  FOREACH v_role IN ARRAY ARRAY['anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = v_role) THEN
      EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION private.courriel_repli_sans_push(text, uuid) FROM %I', v_role);
    END IF;
  END LOOP;
END
$droits$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 4. Postflight : le corps installe est celui de ce fichier ; aucun client n'execute la fonction ; SECURITY DEFINER et
--    search_path vide ; les deux portes qui la lisent l'appellent toujours ; le reglage nouveau ne nomme que des modeles
--    du repli.
--    apres :
--      ffabb6432301df9cc24787e23182af8e  private.courriel_repli_sans_push(text,uuid)
-- ---------------------------------------------------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_f text := 'private.courriel_repli_sans_push(text,uuid)';
  v_m text;
BEGIN
  IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p
       WHERE p.oid = pg_catalog.to_regprocedure(v_f)) IS DISTINCT FROM 'ffabb6432301df9cc24787e23182af8e' THEN
    RAISE EXCEPTION 'H27-BIS postflight : corps inattendu pour %', v_f;
  END IF;
  IF pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE')
     OR pg_catalog.has_function_privilege('service_role', v_f, 'EXECUTE')
     OR (EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro')
         AND pg_catalog.has_function_privilege('agent_ro', v_f, 'EXECUTE')) THEN
    RAISE EXCEPTION 'H27-BIS postflight : % ouverte a un client', v_f;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                  WHERE p.oid = pg_catalog.to_regprocedure(v_f) AND p.prosecdef
                    AND p.proconfig @> ARRAY['search_path=""']) THEN
    RAISE EXCEPTION 'H27-BIS postflight : % sans SECURITY DEFINER ou sans search_path vide', v_f;
  END IF;
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.courriel_depuis_notification()'::regprocedure),
                       'private.courriel_repli_sans_push(NEW.evenement, NEW.destinataire)') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef(
                            'public.courriel_enfiler(text,text,text,uuid,jsonb,text,text,uuid)'::regprocedure),
                          'private.courriel_repli_sans_push(p_modele, p_profil)') = 0 THEN
    RAISE EXCEPTION 'H27-BIS postflight : une porte des courriels ne lit plus le repli';
  END IF;
  IF pg_catalog.cardinality(private.app_config_liste('courriels.repli_respecte_choix')) = 0 THEN
    RAISE EXCEPTION 'H27-BIS postflight : reglage courriels.repli_respecte_choix absent ou vide';
  END IF;
  FOREACH v_m IN ARRAY private.app_config_liste('courriels.repli_respecte_choix') LOOP
    IF NOT (v_m = ANY (private.app_config_liste('courriels.repli_sans_push'))) THEN
      RAISE EXCEPTION 'H27-BIS postflight : % n''est pas un modele du repli (courriels.repli_sans_push)', v_m;
    END IF;
  END LOOP;
END
$postflight$;
