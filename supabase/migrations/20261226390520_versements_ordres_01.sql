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
-- compare par son code : la base en ligne n'a pas tous les commentaires du dépôt. S'installe après les remboursements, en
-- quatre morceaux : tout ce que la suite retouche se vérifie dès le premier, chaque table et chaque fonction naît avec ses
-- droits, et « préparer » arrive en dernier : arrêtée avant, l'installation ne laisse aucun ordre possible.

DO $preflight$
DECLARE
  r record;
  v_def text;
  v_md5 text;
BEGIN
  IF pg_catalog.to_regprocedure('private.versement_voies()') IS NOT NULL THEN
    RAISE EXCEPTION 'versements : deja installe';
  END IF;
  IF pg_catalog.to_regprocedure('private.vt_remboursement_revenu()') IS NULL THEN
    RAISE EXCEPTION 'versements : installer d''abord les remboursements (20261226390300 a 390460), rien n''est installe';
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

-- === 1. Les voies et leurs réglages ===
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

-- === 2. Le reste dû du mois : un seul calcul, pour l'export Wise et pour les ordres ===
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

-- Un compte bancaire et la personne à qui il est, ensemble : un ordre ne pourra pas citer le compte d'une autre.
ALTER TABLE public.versement_coordonnees ADD CONSTRAINT versement_coordonnees_id_profil UNIQUE (id, profile_id);
$charge$; BEGIN IF pg_catalog.md5(t) <> '59927bfb8edff7588c8e5e4591ed0254' THEN RAISE EXCEPTION 'morceau 1 : texte abime, rien n''est installe'; END IF; EXECUTE t; END $m$;
