DO $m$ DECLARE t text := $charge$
-- === 3. Le compte d'un enseignant chez un prestataire : des références, jamais un numéro de compte ===
CREATE TABLE public.versement_beneficiaires (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  enseignant_id uuid NOT NULL REFERENCES public.profiles (id),
  voie text NOT NULL CHECK (voie = ANY (private.versement_voies())),
  environnement text NOT NULL CHECK (environnement IN ('essai', 'reel')),
  reference_prestataire text,
  reference_moyen text,
  pays text CHECK (pays ~ '^[A-Z]{2}$'),
  devise text CHECK (devise ~ '^[A-Z]{3}$'),
  quatre_derniers text CHECK (quatre_derniers ~ '^[A-Za-z0-9]{4}$'),
  etat_prestataire text NOT NULL DEFAULT 'a_completer' CHECK (etat_prestataire IN ('a_completer', 'pret', 'bloque')),
  valide_par uuid REFERENCES public.profiles (id),
  valide_le timestamptz,
  actif boolean NOT NULL DEFAULT true,
  retire_le timestamptz,
  cree_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  UNIQUE (id, enseignant_id, voie),
  CHECK (actif = (retire_le IS NULL)),
  CHECK (NOT actif OR reference_prestataire IS NOT NULL),
  CHECK ((valide_par IS NULL) = (valide_le IS NULL)),
  CHECK (valide_par <> enseignant_id),
  -- Une référence contient une lettre et n'a pas la forme d'un IBAN.
  CHECK (reference_prestataire ~ '^(?=.*[A-Za-z])(?![A-Za-z]{2}[0-9]{2}[A-Za-z0-9]{10,30}$)[A-Za-z0-9_-]{6,120}$'),
  CHECK (reference_moyen ~ '^(?=.*[A-Za-z])(?![A-Za-z]{2}[0-9]{2}[A-Za-z0-9]{10,30}$)[A-Za-z0-9_-]{6,120}$')
);
CREATE UNIQUE INDEX versement_beneficiaires_un_actif
  ON public.versement_beneficiaires (enseignant_id, voie, environnement) WHERE actif;

-- Un compte validé ne change plus : un changement est une ligne neuve, à valider. Seul l'effacement vide les références.
CREATE FUNCTION private.versement_beneficiaire_garder() RETURNS trigger
LANGUAGE plpgsql SET search_path TO ''
AS $function$
DECLARE
  v_effacement boolean := NOT NEW.actif AND coalesce(NEW.reference_prestataire, NEW.reference_moyen, NEW.pays,
                                                     NEW.devise, NEW.quatre_derniers) IS NULL;
BEGIN
  IF (NEW.id, NEW.enseignant_id, NEW.voie, NEW.environnement, NEW.cree_le)
       IS DISTINCT FROM (OLD.id, OLD.enseignant_id, OLD.voie, OLD.environnement, OLD.cree_le)
     OR (NEW.actif AND NOT OLD.actif)
     OR (OLD.valide_le IS NOT NULL
         AND (NEW.valide_par, NEW.valide_le) IS DISTINCT FROM (OLD.valide_par, OLD.valide_le))
     OR (NOT v_effacement AND NEW.reference_prestataire IS DISTINCT FROM OLD.reference_prestataire)
     OR (NOT v_effacement AND OLD.valide_le IS NOT NULL
         AND (NEW.reference_moyen, NEW.pays, NEW.devise, NEW.quatre_derniers)
             IS DISTINCT FROM (OLD.reference_moyen, OLD.pays, OLD.devise, OLD.quatre_derniers)) THEN
    RAISE EXCEPTION 'versement_beneficiaire_fige' USING ERRCODE = '22023',
      HINT = 'Un compte qui change est un compte neuf : l''ancien est retiré, le nouveau se valide.';
  END IF;
  RETURN NEW;
END;
$function$;
REVOKE ALL ON FUNCTION private.versement_beneficiaire_garder() FROM PUBLIC, anon, authenticated, service_role;
CREATE TRIGGER versement_beneficiaires_garder BEFORE UPDATE ON public.versement_beneficiaires
  FOR EACH ROW EXECUTE FUNCTION private.versement_beneficiaire_garder();

-- === 4. L'ordre de versement ===
CREATE TABLE public.versement_ordres (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  enseignant_id uuid NOT NULL REFERENCES public.profiles (id),
  mois date NOT NULL CHECK (EXTRACT(day FROM mois) = 1),
  voie text NOT NULL CHECK (voie = ANY (private.versement_voies())),
  montant_minor bigint NOT NULL CHECK (montant_minor > 0),
  devise text NOT NULL CHECK (devise ~ '^[A-Z]{3}$'),
  etat text NOT NULL DEFAULT 'a_valider' CHECK (etat IN ('a_valider', 'valide', 'a_confirmer', 'envoye',
    'en_verification', 'parti', 'refuse', 'annule', 'echoue', 'retourne')),
  en_cours boolean NOT NULL GENERATED ALWAYS AS
    (etat IN ('a_valider', 'valide', 'a_confirmer', 'envoye', 'en_verification')) STORED,
  cle uuid NOT NULL UNIQUE,
  beneficiaire_id uuid,
  coordonnees_id uuid,
  validation_id uuid NOT NULL UNIQUE REFERENCES public.finance_validations (id),
  motif_autre_voie text CHECK (pg_catalog.length(motif_autre_voie) BETWEEN 3 AND 500),
  prepare_par uuid NOT NULL REFERENCES public.profiles (id),
  prepare_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  annule_par uuid REFERENCES public.profiles (id),
  annule_le timestamptz,
  annule_motif text CHECK (pg_catalog.length(annule_motif) BETWEEN 3 AND 500),
  -- Le suivi chez le prestataire : aucun geste de ce lot ne le remplit.
  versement_id uuid UNIQUE REFERENCES public.versements_paie (id),
  reference_prestataire text,
  montant_recu_minor bigint CHECK (montant_recu_minor > 0),
  devise_recue text CHECK (devise_recue ~ '^[A-Z]{3}$'),
  frais_minor bigint CHECK (frais_minor >= 0),
  taux numeric CHECK (taux > 0),
  motif_echec text,
  envoye_le timestamptz,
  parti_le timestamptz,
  FOREIGN KEY (beneficiaire_id, enseignant_id, voie)
    REFERENCES public.versement_beneficiaires (id, enseignant_id, voie),
  FOREIGN KEY (coordonnees_id, enseignant_id) REFERENCES public.versement_coordonnees (id, profile_id),
  CHECK ((beneficiaire_id IS NULL) <> (coordonnees_id IS NULL)),
  CHECK ((etat = 'annule') = (annule_le IS NOT NULL) AND (annule_le IS NULL) = (annule_motif IS NULL)),
  CHECK ((etat IN ('parti', 'retourne')) = (versement_id IS NOT NULL))
);
-- Un seul ordre en cours par enseignant et par mois, toutes voies confondues.
CREATE UNIQUE INDEX versement_ordres_un_en_cours ON public.versement_ordres (enseignant_id, mois) WHERE en_cours;
CREATE INDEX versement_ordres_mois ON public.versement_ordres (mois);

ALTER TABLE public.versement_beneficiaires ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.versement_ordres ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.versement_beneficiaires, public.versement_ordres FROM PUBLIC, anon, authenticated, service_role;

COMMENT ON TABLE public.versement_beneficiaires IS
  'Le compte d''un enseignant chez un prestataire de versement : des références opaques, jamais un numéro de compte. Lecture par les fonctions de la direction seulement.';
COMMENT ON TABLE public.versement_ordres IS
  'Un versement à un enseignant pour un mois, par une voie : préparé par une personne, validé par une autre (finance_validations). Prendre private.versement_verrou() avant toute écriture.';

-- === 5. La seconde personne : finance_validations accueille les versements ===
-- Une ligne « paiement_recu » (famille) garde exactement ses règles : même raison, trois états, décideur obligatoire.
ALTER TABLE public.finance_validations
  DROP CONSTRAINT finance_validations_nature_check,
  ADD CONSTRAINT finance_validations_nature_check CHECK (nature IN ('paiement_recu', 'versement'));
ALTER TABLE public.finance_validations
  DROP CONSTRAINT finance_validations_raison_check,
  ADD CONSTRAINT finance_validations_raison_check CHECK
    (raison = CASE nature WHEN 'paiement_recu' THEN 'paiement_hors_application' ELSE 'validation_requise' END);
ALTER TABLE public.finance_validations
  DROP CONSTRAINT finance_validations_etat_check,
  ADD CONSTRAINT finance_validations_etat_check CHECK
    (etat IN ('en_attente', 'validee', 'refusee') OR (etat = 'annulee' AND nature = 'versement'));
ALTER TABLE public.finance_validations
  DROP CONSTRAINT finance_validations_check,
  ADD CONSTRAINT finance_validations_check CHECK ((etat IN ('en_attente', 'annulee')) = (decideur IS NULL));

-- === 6. Le journal des versements : une ligne par étape d'un ordre, et qui était dans un fichier Wise ===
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

-- === 7. Où part l'argent, et les plafonds ===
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
$charge$; BEGIN IF pg_catalog.md5(t) <> 'ea2891e1b2f59a5f706cc9a0b48efb67' THEN RAISE EXCEPTION 'morceau 2 : texte abime, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('private.versement_reste_du(date)')) IS DISTINCT FROM '69fc733176ed5f04b5c91fbea68f0cfa' THEN
  RAISE EXCEPTION 'morceau 2 : le morceau 1 n''est pas installe, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('private.versement_plafonds_exiger(public.versement_ordres,boolean)')) = 'd299293d746a6d86d1a3eadcbbf33bfc' THEN
  RAISE EXCEPTION 'morceau 2 : deja installe, rien n''est refait'; END IF;
EXECUTE t; END $m$;
