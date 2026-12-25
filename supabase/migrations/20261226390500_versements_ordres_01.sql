DO $m$ DECLARE t text := $charge$-- VERSEMENTS AUX ENSEIGNANTS, LOT 1 : la base (24/12/2026).
-- Payer un enseignant par un autre prestataire que Wise, sans jamais payer deux fois le même mois.
--
-- Un ordre de versement porte un enseignant, un mois, une voie et un montant calculé ici. Une personne le prépare, une
-- autre le valide. RIEN N'ENVOIE D'ARGENT : « valide » est le dernier état que ce lot sait atteindre, chaque voie est
-- éteinte et aucun plafond n'est posé (réglage absent = refus). Les états suivants (à confirmer, envoyé, parti, revenu)
-- sont tenus par les mêmes gardes, pour la suite.
--
-- Réutilisé : finance_validations et finance_validation_decider (la seconde personne), releve_paie_mensuel (le dû),
-- versements_paie (le versé), versement_coordonnees et versement_champs_requis (les comptes bancaires),
-- versement_journal, app_config et son historique, versement_direction, bf1_fuseau_comptable, bf1_montant, h1s_nom.
-- Paiement des familles inchangé : mêmes contraintes pour « paiement_recu », même branche dans la décision.
-- Cinq contraintes CHECK réécrites (quatre de finance_validations, une de versement_journal). Aucune ligne existante
-- modifiée ni retirée. S'arrête, sans rien installer, si une fonction remplacée n'est pas celle qui a été lue ; elle se
-- compare par son code : la base en ligne n'a pas tous les commentaires du dépôt. S'installe en morceaux : tout ce que
-- la suite retouche se vérifie dès le premier, et chaque fonction naît avec ses droits.

DO $preflight$
DECLARE
  r record;
  v_def text;
  v_md5 text;
BEGIN
  IF pg_catalog.to_regclass('public.versement_ordres') IS NOT NULL THEN
    RAISE EXCEPTION 'versements : deja installe';
  END IF;
  SELECT pg_catalog.md5(pg_catalog.regexp_replace(pg_catalog.regexp_replace(p.prosrc, '--[^\n]*', '', 'g'), '\s+', '', 'g'))
    INTO v_md5 FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('public.versement_export_wise(date)');
  IF v_md5 IS DISTINCT FROM '5374d67fac56fc18df885f0266011301' THEN
    RAISE EXCEPTION 'versements : versement_export_wise a change (%), rien n''est installe', v_md5;
  END IF;
  FOR r IN SELECT * FROM (VALUES
    ('public.finance_validation_decider(uuid,text,text,uuid)',
     $ancre$  PERFORM public.log_sensitive_access('validation_finance_decidee'$ancre$),
    ('private.cpt_anonymiser_suite(uuid)', $ancre$                               v.adresse_ligne, v.code_postal, v.adresse_etat) IS NOT NULL);
  GET DIAGNOSTICS v_n = ROW_COUNT;
  v_total := v_total + v_n;
$ancre$)) AS x(fonction, ancre)
  LOOP
    v_def := coalesce(pg_catalog.pg_get_functiondef(pg_catalog.to_regprocedure(r.fonction)), '');
    IF pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, r.ancre, ''))
       <> pg_catalog.length(r.ancre) THEN
      RAISE EXCEPTION 'versements : % a change, rien n''est installe', r.fonction;
    END IF;
  END LOOP;
END;
$preflight$;

-- ------------------------------------------------------------------
-- 1. Les voies et leurs réglages
-- ------------------------------------------------------------------
CREATE FUNCTION private.versement_voies() RETURNS text[]
LANGUAGE sql IMMUTABLE SET search_path TO ''
AS $function$ SELECT ARRAY['wise', 'stripe', 'verto', 'payoneer', 'pawapay'] $function$;
REVOKE ALL ON FUNCTION private.versement_voies() FROM PUBLIC, anon, authenticated, service_role;

-- Un interrupteur est vrai ou faux ; un plafond, un entier en centimes ; un nom mal écrit est refusé, pas ignoré.
CREATE FUNCTION private.versement_reglages_valider() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  v_voie text := pg_catalog.substring(NEW.key, '^versement\.(.*)_actif$');
  v numeric;
BEGIN
  IF v_voie IS NOT NULL THEN
    IF v_voie = ANY (private.versement_voies()) AND pg_catalog.jsonb_typeof(NEW.value) = 'boolean' THEN
      RETURN NEW;
    END IF;
    RAISE EXCEPTION '% : une voie connue, vrai ou faux', NEW.key USING ERRCODE = '22023';
  END IF;
  IF NEW.key NOT LIKE 'versement.plafond%' THEN
    RETURN NEW;
  END IF;
  IF NEW.key IN ('versement.plafond_unitaire_mineur', 'versement.plafond_jour_mineur')
     AND pg_catalog.jsonb_typeof(NEW.value) = 'number' THEN
    v := (NEW.value #>> '{}')::numeric;
    IF v = pg_catalog.trunc(v) AND v BETWEEN 100 AND 10000000 THEN
      NEW.value := pg_catalog.to_jsonb(v::bigint);
      RETURN NEW;
    END IF;
  END IF;
  RAISE EXCEPTION '% : un plafond connu, un entier de 100 a 10000000 (de 1 a 100000 dans la devise)', NEW.key
    USING ERRCODE = '22023';
END;
$function$;
REVOKE ALL ON FUNCTION private.versement_reglages_valider() FROM PUBLIC, anon, authenticated, service_role;

CREATE TRIGGER app_config_versements BEFORE INSERT OR UPDATE ON public.app_config
  FOR EACH ROW WHEN (NEW.key LIKE 'versement.%') EXECUTE FUNCTION private.versement_reglages_valider();

INSERT INTO public.app_config (key, value)
SELECT 'versement.' || v || '_actif', 'false'::jsonb FROM pg_catalog.unnest(private.versement_voies()) AS v;

CREATE FUNCTION private.versement_voie_active(p_voie text) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$
  SELECT coalesce((SELECT c.value = 'true'::jsonb FROM public.app_config c
                    WHERE c.key = 'versement.' || p_voie || '_actif'), false);
$function$;
REVOKE ALL ON FUNCTION private.versement_voie_active(text) FROM PUBLIC, anon, authenticated, service_role;

-- p_nom : unitaire ou jour. Nul si le réglage est absent ou illisible. Centimes de la devise de référence, toutes voies.
CREATE FUNCTION private.versement_plafond(p_nom text) RETURNS bigint
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$
  SELECT CASE WHEN pg_catalog.jsonb_typeof(c.value) = 'number' AND (c.value #>> '{}') ~ '^[0-9]{1,15}$'
              THEN (c.value #>> '{}')::bigint END
    FROM public.app_config c WHERE c.key = 'versement.plafond_' || p_nom || '_mineur';
$function$;
REVOKE ALL ON FUNCTION private.versement_plafond(text) FROM PUBLIC, anon, authenticated, service_role;

CREATE FUNCTION private.versement_reglages_exiger(p_voie text) RETURNS void
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$
BEGIN
  IF NOT private.versement_voie_active(p_voie) THEN
    RAISE EXCEPTION 'versement_voie_eteinte' USING ERRCODE = '22023',
      HINT = 'Cette voie de versement est éteinte : la direction l''allume dans les réglages.';
  END IF;
  IF private.versement_plafond('unitaire') IS NULL OR private.versement_plafond('jour') IS NULL THEN
    RAISE EXCEPTION 'versement_plafond_absent' USING ERRCODE = '22023',
      HINT = 'Le plafond par versement et le plafond du jour doivent être réglés par la direction.';
  END IF;
END;
$function$;
REVOKE ALL ON FUNCTION private.versement_reglages_exiger(text) FROM PUBLIC, anon, authenticated, service_role;

-- Un seul geste de versement à la fois, export Wise compris : à prendre avant de lire ce qui est dû ou déjà engagé.
CREATE FUNCTION private.versement_verrou() RETURNS void
LANGUAGE sql SET search_path TO ''
AS $function$ SELECT pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('versements', 0)) $function$;
REVOKE ALL ON FUNCTION private.versement_verrou() FROM PUBLIC, anon, authenticated, service_role;

-- ------------------------------------------------------------------
-- 2. Le reste dû du mois : un seul calcul, pour l'export Wise et pour les ordres
-- ------------------------------------------------------------------
-- Le dû est celui du relevé, jamais recalculé ici ; on en retire les versements notés du mois, dans la même devise.
CREATE FUNCTION private.versement_reste_du(p_mois date) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  v_releve jsonb := public.releve_paie_mensuel(p_mois);
  v_mois date := (v_releve ->> 'debut')::date;
  v_devise text := v_releve ->> 'devise';
BEGIN
  RETURN pg_catalog.jsonb_build_object('mois', v_mois, 'devise', v_devise, 'enseignants', (
    SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
             'enseignantId', e.x ->> 'enseignantId',
             'nom', pg_catalog.btrim(coalesce(e.x ->> 'prenom', '') || ' ' || coalesce(e.x ->> 'nom', '')),
             'resteMineur', (e.x -> 'montant' ->> 'mineur')::bigint - coalesce(v.verse, 0),
             'autreDevise', coalesce(v.autre_devise, false),
             'attentePoint', coalesce(pg_catalog.jsonb_typeof(e.x -> 'attentePoint') = 'object', false))
             ORDER BY e.i), '[]'::jsonb)
      FROM pg_catalog.jsonb_array_elements(v_releve -> 'enseignants') WITH ORDINALITY AS e(x, i)
      CROSS JOIN LATERAL (
        SELECT pg_catalog.sum(p.montant_minor) FILTER (WHERE p.devise = v_devise) AS verse,
               pg_catalog.bool_or(p.devise <> v_devise) AS autre_devise
          FROM public.versements_paie p
         WHERE p.enseignant_id = (e.x ->> 'enseignantId')::uuid AND p.mois = v_mois AND p.annule_le IS NULL) v));
END;
$function$;
REVOKE ALL ON FUNCTION private.versement_reste_du(date) FROM PUBLIC, anon, authenticated, service_role;

-- ------------------------------------------------------------------
-- 3. Le compte d'un enseignant chez un prestataire : des références, jamais un numéro de compte
-- ------------------------------------------------------------------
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

-- ------------------------------------------------------------------
-- 4. L'ordre de versement
-- ------------------------------------------------------------------
ALTER TABLE public.versement_coordonnees ADD CONSTRAINT versement_coordonnees_id_profil UNIQUE (id, profile_id);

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

-- ------------------------------------------------------------------
-- 5. La seconde personne : finance_validations accueille les versements
-- ------------------------------------------------------------------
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
$charge$; BEGIN IF pg_catalog.md5(t) <> '94540a49b301e9bbe38d0ae403ec4118' THEN RAISE EXCEPTION 'morceau 1 : texte abime, rien n''est installe'; END IF; EXECUTE t; END $m$;
