DO $m$ DECLARE t text := $charge$-- === 8. Ce qui doit être vrai, et le dernier rempart ===
-- Ce qui doit être vrai pour préparer, et de nouveau pour valider. Rend l'ordre avec son montant et sa destination.
CREATE FUNCTION private.versement_ordre_controler(o public.versement_ordres) RETURNS public.versement_ordres
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  v_du jsonb;
  e jsonb;
BEGIN
  PERFORM private.versement_reglages_exiger(o.voie);
  IF NOT coalesce(o.mois + interval '1 month'
                  <= pg_catalog.clock_timestamp() AT TIME ZONE private.bf1_fuseau_comptable(), false) THEN
    RAISE EXCEPTION 'versement_mois_non_clos' USING ERRCODE = '22023',
      HINT = 'Le mois n''est pas terminé : son montant peut encore changer.';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.profiles p
                  WHERE p.id = o.enseignant_id AND p.role = 'teacher' AND p.deleted_at IS NULL) THEN
    RAISE EXCEPTION 'enseignant introuvable' USING ERRCODE = 'P0002';
  END IF;
  IF EXISTS (SELECT 1 FROM public.versement_ordres x WHERE x.enseignant_id = o.enseignant_id AND x.mois = o.mois
                AND x.en_cours AND x.id IS DISTINCT FROM o.id) THEN
    RAISE EXCEPTION 'versement_ordre_en_cours' USING ERRCODE = '22023',
      HINT = 'Un versement est déjà en cours pour cet enseignant et ce mois.';
  END IF;
  -- Jamais deux voies pour le même mois : ni après un départ, ni après un fichier Wise resté sans explication.
  IF EXISTS (SELECT 1 FROM public.versement_ordres x WHERE x.enseignant_id = o.enseignant_id AND x.mois = o.mois
                AND x.etat = 'parti' AND x.voie <> o.voie) THEN
    RAISE EXCEPTION 'versement_autre_voie' USING ERRCODE = '22023',
      HINT = 'Ce mois est déjà parti par une autre voie : le complément passe par la même.';
  END IF;
  IF o.voie <> 'wise' AND o.motif_autre_voie IS NULL
     AND EXISTS (SELECT 1 FROM public.versement_journal j WHERE j.objet = 'export_wise' AND j.mois = o.mois
                    AND (o.enseignant_id = ANY (j.enseignants) OR (j.enseignants IS NULL AND j.lignes > 0))) THEN
    RAISE EXCEPTION 'versement_deja_exporte_wise' USING ERRCODE = '22023',
      HINT = 'Ce mois est déjà dans un fichier Wise : écrire pourquoi il passe par une autre voie.';
  END IF;

  v_du := private.versement_reste_du(o.mois);
  SELECT x INTO e FROM pg_catalog.jsonb_array_elements(v_du -> 'enseignants') AS x
   WHERE x ->> 'enseignantId' = o.enseignant_id::text;
  IF (e ->> 'autreDevise')::boolean THEN
    RAISE EXCEPTION 'versement_autre_devise' USING ERRCODE = '22023',
      HINT = 'Un versement de ce mois est noté dans une autre monnaie : le reste ne se calcule pas seul.';
  END IF;
  IF NOT coalesce((e ->> 'resteMineur')::bigint > 0, false) THEN
    RAISE EXCEPTION 'versement_rien_a_verser' USING ERRCODE = '22023',
      HINT = 'Il ne reste rien à verser à cet enseignant pour ce mois.';
  END IF;
  -- Les plafonds sont en centimes de la devise de référence : un autre relevé ne se compare pas.
  IF NOT coalesce(pg_catalog.to_jsonb(v_du ->> 'devise')
                  = (SELECT c.value FROM public.app_config c WHERE c.key = 'devise_reference'), false) THEN
    RAISE EXCEPTION 'versement_devise_inattendue' USING ERRCODE = '22023',
      HINT = 'La paie de ce mois n''est pas dans la monnaie des plafonds.';
  END IF;
  IF (e ->> 'attentePoint')::boolean THEN
    RAISE EXCEPTION 'versement_attente_point' USING ERRCODE = '22023',
      HINT = 'Un point de fin de séance manque pour ce mois : le versement attend qu''il soit écrit.';
  END IF;
  o.montant_minor := (e ->> 'resteMineur')::bigint;
  o.devise := v_du ->> 'devise';
  RETURN private.versement_destination(o);
END;
$function$;
REVOKE ALL ON FUNCTION private.versement_ordre_controler(public.versement_ordres)
  FROM PUBLIC, anon, authenticated, service_role;

-- Le dernier rempart, pour toute écriture, même celle du propriétaire de la base : un ordre préparé ne change pas, ne
-- saute aucune étape, et n'avance vers l'envoi qu'avec la décision d'une autre personne, la voie allumée, le compte
-- vérifié inchangé et les plafonds respectés.
CREATE FUNCTION private.versement_ordre_garder() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  d public.versement_ordres;
  v_permis text[] := ARRAY['a_valider'];
BEGIN
  IF TG_OP = 'UPDATE' THEN
    IF (NEW.id, NEW.enseignant_id, NEW.mois, NEW.voie, NEW.montant_minor, NEW.devise, NEW.cle, NEW.beneficiaire_id,
        NEW.coordonnees_id, NEW.validation_id, NEW.motif_autre_voie, NEW.prepare_par, NEW.prepare_le,
        coalesce(OLD.versement_id, NEW.versement_id))
       IS DISTINCT FROM
       (OLD.id, OLD.enseignant_id, OLD.mois, OLD.voie, OLD.montant_minor, OLD.devise, OLD.cle, OLD.beneficiaire_id,
        OLD.coordonnees_id, OLD.validation_id, OLD.motif_autre_voie, OLD.prepare_par, OLD.prepare_le,
        NEW.versement_id) THEN
      RAISE EXCEPTION 'versement_ordre_fige' USING ERRCODE = '22023',
        HINT = 'Un ordre préparé ne change pas : l''annuler et en préparer un autre.';
    END IF;
    IF NEW.etat = OLD.etat THEN
      RETURN NEW;
    END IF;
    v_permis := CASE OLD.etat
      WHEN 'a_valider' THEN ARRAY['valide', 'refuse', 'annule']
      WHEN 'valide' THEN ARRAY['a_confirmer', 'annule']
      WHEN 'a_confirmer' THEN ARRAY['envoye', 'annule', 'echoue']
      WHEN 'envoye' THEN ARRAY['en_verification', 'parti', 'annule', 'echoue']
      WHEN 'en_verification' THEN ARRAY['parti', 'echoue']
      WHEN 'parti' THEN ARRAY['retourne'] END;
  END IF;
  IF NOT coalesce(NEW.etat = ANY (v_permis), false) THEN
    RAISE EXCEPTION 'versement_etat_interdit' USING ERRCODE = '22023',
      HINT = 'Cette étape ne suit pas la précédente.';
  END IF;
  IF NEW.etat IN ('a_valider', 'valide', 'a_confirmer', 'envoye') THEN
    IF NOT EXISTS (SELECT 1 FROM public.finance_validations v
                    WHERE v.id = NEW.validation_id AND v.nature = 'versement' AND v.objet_id = NEW.enseignant_id
                      AND v.demandeur = NEW.prepare_par AND v.montant_mineur = NEW.montant_minor
                      AND v.devise = NEW.devise
                      AND v.etat = CASE NEW.etat WHEN 'a_valider' THEN 'en_attente' ELSE 'validee' END) THEN
      RAISE EXCEPTION 'versement_sans_validation' USING ERRCODE = '22023',
        HINT = 'Une autre personne de la direction doit valider ce versement.';
    END IF;
    PERFORM private.versement_plafonds_exiger(NEW, NEW.etat <> 'a_valider');
    d := private.versement_destination(NEW);
    IF (d.beneficiaire_id, d.coordonnees_id) IS DISTINCT FROM (NEW.beneficiaire_id, NEW.coordonnees_id) THEN
      RAISE EXCEPTION 'versement_beneficiaire_change' USING ERRCODE = '22023',
        HINT = 'Le compte de cet enseignant a changé : annuler cet ordre et en préparer un autre.';
    END IF;
  ELSIF NEW.etat IN ('parti', 'retourne')
        AND NOT EXISTS (SELECT 1 FROM public.versements_paie p
                         WHERE p.id = NEW.versement_id AND p.enseignant_id = NEW.enseignant_id AND p.mois = NEW.mois
                           AND p.montant_minor = NEW.montant_minor AND p.devise = NEW.devise
                           AND (p.annule_le IS NOT NULL) = (NEW.etat = 'retourne')) THEN
    RAISE EXCEPTION 'versement_note_incoherente' USING ERRCODE = '22023',
      HINT = 'Le versement noté dans la paie ne correspond pas à cet ordre.';
  END IF;
  IF NEW.etat = 'envoye' THEN
    NEW.envoye_le := coalesce(NEW.envoye_le, pg_catalog.clock_timestamp());
  ELSIF NEW.etat = 'parti' THEN
    NEW.parti_le := coalesce(NEW.parti_le, pg_catalog.clock_timestamp());
  END IF;
  RETURN NEW;
END;
$function$;
REVOKE ALL ON FUNCTION private.versement_ordre_garder() FROM PUBLIC, anon, authenticated, service_role;
CREATE TRIGGER versement_ordres_garder BEFORE INSERT OR UPDATE ON public.versement_ordres
  FOR EACH ROW EXECUTE FUNCTION private.versement_ordre_garder();

-- === 9. Lire, annuler, décider ===
CREATE FUNCTION private.versement_ordre_json(p_id uuid) RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$
  SELECT pg_catalog.jsonb_build_object(
    'id', o.id, 'enseignantId', o.enseignant_id, 'nom', private.h1s_nom(o.enseignant_id), 'matricule', p.immutable_id,
    'mois', pg_catalog.to_char(o.mois, 'YYYY-MM-DD'), 'voie', o.voie,
    'montant', private.bf1_montant(o.montant_minor, o.devise), 'etat', o.etat, 'enCours', o.en_cours,
    'motifAutreVoie', o.motif_autre_voie, 'validationId', o.validation_id,
    'preparePar', private.h1s_nom(o.prepare_par), 'prepareLe', o.prepare_le,
    'decidePar', private.h1s_nom(v.decideur), 'decideLe', CASE WHEN v.decideur IS NOT NULL THEN v.decide_le END,
    'motifRefus', CASE WHEN v.etat = 'refusee' THEN v.motif END,
    'annulePar', private.h1s_nom(o.annule_par), 'annuleLe', o.annule_le, 'motifAnnulation', o.annule_motif)
    FROM public.versement_ordres o
    JOIN public.finance_validations v ON v.id = o.validation_id
    JOIN public.profiles p ON p.id = o.enseignant_id
   WHERE o.id = p_id;
$function$;
REVOKE ALL ON FUNCTION private.versement_ordre_json(uuid) FROM PUBLIC, anon, authenticated, service_role;

-- L'arrêt : possible voie éteinte et sans seconde étape. Verrous dans le même ordre que la décision, pour que valider et
-- annuler en même temps ne se bloquent jamais l'un l'autre.
CREATE FUNCTION public.versement_ordre_annuler(p_ordre uuid, p_motif text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  o public.versement_ordres;
  v_motif text := nullif(pg_catalog.btrim(p_motif), '');
BEGIN
  IF NOT private.versement_direction() THEN
    RAISE EXCEPTION 'reserve a la direction et a la comptabilite' USING ERRCODE = '42501';
  END IF;
  SELECT * INTO o FROM public.versement_ordres x WHERE x.id = p_ordre;
  IF o.id IS NULL THEN
    RAISE EXCEPTION 'ordre de versement introuvable' USING ERRCODE = 'P0002';
  END IF;
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('validation:' || o.validation_id::text, 0));
  PERFORM private.versement_verrou();
  SELECT * INTO o FROM public.versement_ordres x WHERE x.id = p_ordre FOR UPDATE;
  IF o.etat = 'annule' THEN
    RETURN private.versement_ordre_json(o.id);
  END IF;
  IF NOT coalesce(pg_catalog.length(v_motif) BETWEEN 3 AND 500, false) THEN
    RAISE EXCEPTION 'versement_motif_invalide' USING ERRCODE = '22023', HINT = 'Un motif de 3 à 500 caractères.';
  END IF;
  IF NOT coalesce(o.etat IN ('a_valider', 'valide'), false) THEN
    RAISE EXCEPTION 'versement_ordre_non_annulable' USING ERRCODE = '22023',
      HINT = 'Seul un ordre qui n''est pas encore parti vers le prestataire s''annule ici.';
  END IF;
  UPDATE public.finance_validations
     SET etat = 'annulee', motif = v_motif, decide_le = pg_catalog.clock_timestamp()
   WHERE id = o.validation_id AND etat = 'en_attente';
  UPDATE public.versement_ordres
     SET etat = 'annule', annule_par = auth.uid(), annule_le = pg_catalog.clock_timestamp(), annule_motif = v_motif
   WHERE id = o.id;
  RETURN private.versement_ordre_json(o.id);
END;
$function$;
REVOKE ALL ON FUNCTION public.versement_ordre_annuler(uuid, text) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.versement_ordre_annuler(uuid, text) TO authenticated;

-- Appelée par finance_validation_decider, dans la même transaction, une fois la décision écrite : si l'ordre ne peut pas
-- suivre, la décision n'a pas lieu.
CREATE FUNCTION private.versement_ordre_decider(p_validation uuid, p_decision text) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  o public.versement_ordres;
  a public.versement_ordres;
BEGIN
  PERFORM private.versement_verrou();
  SELECT * INTO o FROM public.versement_ordres x WHERE x.validation_id = p_validation FOR UPDATE;
  IF o.id IS NULL THEN
    RAISE EXCEPTION 'ordre de versement introuvable' USING ERRCODE = 'P0002';
  END IF;
  IF p_decision = 'refuser' THEN
    UPDATE public.versement_ordres SET etat = 'refuse' WHERE id = o.id;
    RETURN;
  END IF;
  IF NOT coalesce(public.app_aal() = 'aal2', false) THEN
    RAISE EXCEPTION 'validation reservee a une session en double verification' USING ERRCODE = '42501';
  END IF;
  a := private.versement_ordre_controler(o);
  IF NOT coalesce(o.montant_minor <= a.montant_minor, false) THEN
    RAISE EXCEPTION 'versement_montant_change' USING ERRCODE = '22023',
      HINT = 'Il reste moins à verser qu''au moment de la préparation : annuler cet ordre et en préparer un autre.';
  END IF;
  UPDATE public.versement_ordres SET etat = 'valide' WHERE id = o.id;
END;
$function$;
REVOKE ALL ON FUNCTION private.versement_ordre_decider(uuid, text) FROM PUBLIC, anon, authenticated, service_role;
$charge$; BEGIN IF pg_catalog.md5(t) <> 'e3cfa926c82d0457bdec5f0bcf5e75c0' THEN RAISE EXCEPTION 'morceau 3 : texte abime, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('private.versement_plafonds_exiger(public.versement_ordres,boolean)')) IS DISTINCT FROM 'd299293d746a6d86d1a3eadcbbf33bfc' THEN
  RAISE EXCEPTION 'morceau 3 : le morceau 2 n''est pas installe, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('private.versement_ordre_decider(uuid,text)')) = '755af7aaa2582f373b7a9fa456a3fade' THEN
  RAISE EXCEPTION 'morceau 3 : deja installe, rien n''est refait'; END IF;
EXECUTE t; END $m$;
