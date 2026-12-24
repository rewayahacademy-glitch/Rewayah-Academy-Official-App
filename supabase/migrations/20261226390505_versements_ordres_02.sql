DO $m$ DECLARE t text := $charge$
-- ------------------------------------------------------------------
-- 6. Le journal des versements : une ligne par étape d'un ordre, et qui était dans un fichier Wise
-- ------------------------------------------------------------------
ALTER TABLE public.versement_journal
  ADD COLUMN ordre_id uuid REFERENCES public.versement_ordres (id),
  ADD COLUMN etat_ordre text,
  ADD COLUMN enseignants uuid[],
  DROP CONSTRAINT versement_journal_objet_check,
  ADD CONSTRAINT versement_journal_objet_check CHECK (objet IN ('coordonnees_enregistrees', 'coordonnees_retirees',
    'coordonnees_validees', 'export_wise', 'modele_wise_pose', 'ordre_versement')),
  ADD CONSTRAINT versement_journal_ordre_check CHECK
    ((objet = 'ordre_versement') = (ordre_id IS NOT NULL) AND (ordre_id IS NULL) = (etat_ordre IS NULL));
COMMENT ON COLUMN public.versement_journal.enseignants IS
  'Les enseignants présents dans un fichier Wise ; nul pour un fichier fait avant le 24/12/2026.';

-- ------------------------------------------------------------------
-- 7. Les contrôles
-- ------------------------------------------------------------------
-- Où part l'argent : le compte vérifié de l'enseignant pour cette voie. Wise et Verto virent sur le même compte bancaire ;
-- une voie bancaire sans champs exigés connus est refusée.
CREATE FUNCTION private.versement_destination(o public.versement_ordres) RETURNS public.versement_ordres
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  b public.versement_beneficiaires;
  c public.versement_coordonnees;
  v_refus text;
BEGIN
  IF o.voie IN ('stripe', 'payoneer') THEN
    SELECT * INTO b FROM public.versement_beneficiaires x
     WHERE x.enseignant_id = o.enseignant_id AND x.voie = o.voie AND x.environnement = 'reel' AND x.actif;
    v_refus := CASE WHEN b.id IS NULL THEN 'absent' WHEN b.etat_prestataire <> 'pret' THEN 'incomplet'
                    WHEN b.valide_le IS NULL THEN 'a_valider' END;
  ELSE
    SELECT * INTO c FROM public.versement_coordonnees x
     WHERE x.profile_id = o.enseignant_id AND x.active
       AND (x.prestataire = o.voie OR (x.prestataire IN ('wise', 'verto') AND o.voie IN ('wise', 'verto')));
    c.prestataire := o.voie;
    v_refus := CASE WHEN c.id IS NULL THEN 'absent'
                    WHEN pg_catalog.cardinality(private.versement_champs_manquants(c)) > 0
                         OR NOT EXISTS (SELECT 1 FROM public.versement_champs_requis r
                                         WHERE r.prestataire = o.voie AND r.devise_cible = c.devise_cible AND r.obligatoire)
                      THEN 'incomplet'
                    WHEN c.valide_le IS NULL THEN 'a_valider' END;
  END IF;
  IF v_refus IS NOT NULL THEN
    RAISE EXCEPTION '%', 'versement_beneficiaire_' || v_refus USING ERRCODE = '22023',
      HINT = CASE v_refus WHEN 'absent' THEN 'Cet enseignant n''a pas de compte pour cette voie.'
                          WHEN 'incomplet' THEN 'Le compte de cet enseignant n''est pas prêt pour cette voie.'
                          ELSE 'Le compte de cet enseignant attend la validation de la direction.' END;
  END IF;
  o.beneficiaire_id := b.id;
  o.coordonnees_id := c.id;
  RETURN o;
END;
$function$;
REVOKE ALL ON FUNCTION private.versement_destination(public.versement_ordres)
  FROM PUBLIC, anon, authenticated, service_role;

-- p_engager : compter aussi ce qui est déjà engagé aujourd'hui (jour comptable), cet ordre à part.
CREATE FUNCTION private.versement_plafonds_exiger(o public.versement_ordres, p_engager boolean) RETURNS void
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  v_fuseau text := private.bf1_fuseau_comptable();
  v_jour bigint := o.montant_minor;
BEGIN
  PERFORM private.versement_reglages_exiger(o.voie);
  IF NOT coalesce(o.montant_minor <= private.versement_plafond('unitaire'), false) THEN
    RAISE EXCEPTION 'versement_plafond_unitaire' USING ERRCODE = '22023',
      HINT = 'Ce montant dépasse le plafond par versement.';
  END IF;
  IF p_engager THEN
    SELECT v_jour + coalesce(pg_catalog.sum(x.montant_minor), 0) INTO v_jour
      FROM public.versement_ordres x JOIN public.finance_validations v ON v.id = x.validation_id
     WHERE x.id <> o.id AND x.etat IN ('valide', 'a_confirmer', 'envoye', 'en_verification', 'parti', 'retourne')
       AND (coalesce(x.envoye_le, v.decide_le) AT TIME ZONE v_fuseau)::date
           = (pg_catalog.clock_timestamp() AT TIME ZONE v_fuseau)::date;
  END IF;
  IF NOT coalesce(v_jour <= private.versement_plafond('jour'), false) THEN
    RAISE EXCEPTION 'versement_plafond_jour' USING ERRCODE = '22023',
      HINT = 'Avec ce versement, le plafond du jour serait dépassé.';
  END IF;
END;
$function$;
REVOKE ALL ON FUNCTION private.versement_plafonds_exiger(public.versement_ordres, boolean)
  FROM PUBLIC, anon, authenticated, service_role;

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

CREATE FUNCTION private.versement_ordre_journaliser() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
BEGIN
  IF TG_OP = 'UPDATE' THEN
    IF NEW.etat = OLD.etat THEN
      RETURN NULL;
    END IF;
  END IF;
  INSERT INTO public.versement_journal (objet, profile_id, auteur, mois, total_minor, devise, ordre_id, etat_ordre, le)
  VALUES ('ordre_versement', NEW.enseignant_id, auth.uid(), NEW.mois, NEW.montant_minor, NEW.devise, NEW.id, NEW.etat,
          pg_catalog.clock_timestamp());
  RETURN NULL;
END;
$function$;
REVOKE ALL ON FUNCTION private.versement_ordre_journaliser() FROM PUBLIC, anon, authenticated, service_role;
CREATE TRIGGER versement_ordres_journal AFTER INSERT OR UPDATE ON public.versement_ordres
  FOR EACH ROW EXECUTE FUNCTION private.versement_ordre_journaliser();

-- ------------------------------------------------------------------
-- 8. Préparer, décider, annuler, lire
-- ------------------------------------------------------------------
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
$charge$; BEGIN IF pg_catalog.md5(t) <> 'c0c771f3c8e97dcc79cbc2cd58f6ff51' THEN RAISE EXCEPTION 'morceau 2 : texte abime, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('private.versement_beneficiaire_garder()')) IS DISTINCT FROM '654833e696e1556bdc18b35897f4296a' THEN
  RAISE EXCEPTION 'morceau 2 : le morceau 1 n''est pas installe, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('private.versement_ordre_json(uuid)')) = '0a42d7ff9dab0e9c6b24e6148fcdfdf9' THEN
  RAISE EXCEPTION 'morceau 2 : deja installe, rien n''est refait'; END IF;
EXECUTE t; END $m$;
