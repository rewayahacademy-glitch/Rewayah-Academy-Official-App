-- H1-TER (18/12/2026), point 2 : jamais de suspension le jour meme d'une facture, sans avis d'abord.
-- Chaine des consequences : docs/current/HARMONISATION-2026-12-17/H1-TER.md §2.
--
-- La regle ecrite (docs/current/DECISION-TARIFS-2026-10-18.md, « Renouvellement le 1er ; relances J-7,
-- J-3, J-1 ; grace du 1er au 3 ; suspension le 4 ») : une echeance, des avis avant elle, puis seulement
-- la suspension, a la fin de la grace. Les reglages qui la portent existent deja et restent la seule
-- source : `jours_relance` et `jour_suspension` de la politique commerciale de la facture
-- (politiques_commerciales), et `paiement.delai_jours` (app_config) pour une premiere facture. Aucun
-- reglage nouveau, aucune valeur en dur.
--
-- Constat en production (lecture du 18/12) : la facture de novembre d'une vraie famille, emise le 15/11
-- a 04:04 UTC par l'emission du mois lancee a la main (emettre_factures_mois), a suspendu l'acces le
-- meme jour a 05:15 UTC, sans aucun avis. Cause prouvee : private.fac_traiter_relances ne relance une
-- facture qu'AVANT le 1er de son mois (`x.mois >= p_jour`), et suspend toute facture du mois des le
-- jour `jour_suspension` (`date_part('day', p_jour) >= jour_suspension`), sans regarder ni son
-- emission ni un avis. Une facture emise apres le 4 n'a donc jamais d'avis et suspend a la premiere
-- tache. Le delai de premiere facture (PAIEMENT-UNIFIE, `paiement.delai_jours`) a ete installe le 23/11,
-- apres ce cas ; il ne couvre pas une famille qui a deja paye une fois.
--
-- Ce fichier, par remplacements ANCRES de private.fac_traiter_relances(date) :
--   1. (nouveau pas 2 bis) une facture a payer dont l'echeance est passee ou tombe aujourd'hui, et qui
--      n'a recu aucun avis, en recoit un (l'avis `paiement_relance`, `jours_avant` 0 : « arrive a
--      echeance aujourd'hui »), journalise comme une relance (relances_paiement, jours_avant 0) ; memes
--      exclusions que la suspension (paiement en attente, remise qui couvre, sans adhesion, deja suspendu) ;
--   2. (pas 3) la suspension exige au moins un avis journalise, et n'arrive qu'a la fin de la grace,
--      comptee depuis l'echeance (le 1er + `jour_suspension` - 1 : le 4, comme avant) ou depuis le
--      premier avis s'il est venu apres (premier avis + `jour_suspension` - 1, au moins un jour). Une
--      facture a l'heure ne change pas : avis J-7, J-3, J-1, suspension le 4. Le delai de premiere
--      facture reste en plus, inchange.
-- Et l'avis que la direction envoie elle-meme (« demander le paiement maintenant ») ou celui de l'entree
-- en classe (premier paiement) est journalise de la meme facon (jours_avant 0) : la tache du matin n'en
-- envoie pas un second, et la grace se compte depuis lui (remplacements ANCRES de
-- public.demander_paiement_maintenant(uuid) et private.fac_premier_paiement_a_l_entree()).
--
-- Rien n'est ecrit a l'installation : ni avis, ni suspension, ni retablissement. Les suspensions en cours
-- ne changent pas (consigne du lot : aucune suspension d'une vraie famille levee ni changee ; le code
-- corrige vaut pour les suivantes). UPDATE 0, INSERT 0, aucun effacement (ni objet, ni ligne).
--
-- Empreintes relues en production le 18/12/2026 (lecture seule), identiques sur une base rejouee :
--   md5(prosrc) private.fac_traiter_relances            = 3cb5d6df2216e496a28716716415eafb
--   md5(prosrc) public.demander_paiement_maintenant     = f7c551df48635864a85590b1b2309120
--   md5(prosrc) private.fac_premier_paiement_a_l_entree = af27f7b9e0a42b43f59b37f1e32573e4
--
-- Sans BEGIN ni COMMIT de premier niveau. Rejouable. Must-pass : supabase/tests/scenarios_h1ter_facturation.sql.

-- ---------------------------------------------------------------------------
-- 0. Preflight
-- ---------------------------------------------------------------------------
DO $preflight$
DECLARE
  v_md5 text;
  v_f text;
  v_attendu text;
BEGIN
  IF pg_catalog.to_regclass('public.relances_paiement') IS NULL
     OR pg_catalog.to_regclass('public.politiques_commerciales') IS NULL
     OR pg_catalog.to_regprocedure('private.fac_notifier_paiement(uuid,text,jsonb)') IS NULL
     OR pg_catalog.to_regprocedure('private.fac_eleve_suspendu(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.fac_aujourdhui()') IS NULL THEN
    RAISE EXCEPTION 'H1-TER : relances de la facturation absentes';
  END IF;
  FOR v_f, v_attendu IN
    SELECT x.f, x.md5 FROM (VALUES
      ('private.fac_traiter_relances(date)', '3cb5d6df2216e496a28716716415eafb'),
      ('public.demander_paiement_maintenant(uuid)', 'f7c551df48635864a85590b1b2309120'),
      ('private.fac_premier_paiement_a_l_entree()', 'af27f7b9e0a42b43f59b37f1e32573e4')) AS x(f, md5)
  LOOP
    IF pg_catalog.strpos(pg_catalog.pg_get_functiondef(v_f::pg_catalog.regprocedure), 'H1-TER (18/12/2026)') > 0 THEN
      CONTINUE;  -- deja retouchee (rejeu)
    END IF;
    SELECT pg_catalog.md5(p.prosrc) INTO v_md5 FROM pg_catalog.pg_proc p
     WHERE p.oid = v_f::pg_catalog.regprocedure;
    IF v_md5 IS DISTINCT FROM v_attendu THEN
      RAISE EXCEPTION 'H1-TER : % a change (md5 %), migration a revoir', v_f, v_md5;
    END IF;
  END LOOP;
END
$preflight$;

CREATE OR REPLACE FUNCTION pg_temp.remplacer(p_f pg_catalog.regprocedure, p_avant text, p_apres text, p_n integer)
RETURNS void
LANGUAGE plpgsql
AS $function$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef(p_f);
  v_n integer;
BEGIN
  IF pg_catalog.strpos(v_def, p_apres) > 0 THEN
    RETURN;  -- deja remplace (rejeu)
  END IF;
  v_n := (pg_catalog.length(v_def)
          - pg_catalog.length(pg_catalog.replace(v_def, p_avant, '')))
         / pg_catalog.length(p_avant);
  IF v_n <> p_n THEN
    RAISE EXCEPTION '% : passage trouve % fois au lieu de %, migration a revoir : %',
      p_f, v_n, p_n, pg_catalog.left(p_avant, 120);
  END IF;
  EXECUTE pg_catalog.replace(v_def, p_avant, p_apres);
END;
$function$;

-- ---------------------------------------------------------------------------
-- 1. L'avis d'echeance d'une facture qui n'en a recu aucun (pas 2 bis, avant la suspension)
-- ---------------------------------------------------------------------------
SELECT pg_temp.remplacer('private.fac_traiter_relances(date)'::pg_catalog.regprocedure,
$a$  -- 3. La suspension : au jour de suspension de la politique de la facture,$a$,
$b$  -- 2 bis. H1-TER (18/12/2026) : une facture a payer dont l'echeance est passee ou tombe aujourd'hui, et
  -- qui n'a recu aucun avis (emise le jour de son echeance ou apres), en recoit un aujourd'hui,
  -- journalise comme une relance (jours_avant 0) : la suspension ne vient qu'apres lui.
  BEGIN
    FOR f IN SELECT x.* FROM public.factures_mensuelles x
               JOIN public.politiques_commerciales p ON p.version = x.politique_version
              WHERE x.statut = 'a_financer' AND x.total_mineur > 0
                AND x.mois <= p_jour
                AND p.jour_suspension IS NOT NULL
                AND NOT EXISTS (SELECT 1 FROM public.relances_paiement r
                                 WHERE r.facture_id = x.id AND r.action = 'relance')
              ORDER BY x.mois, x.emise_le, x.id LOOP
      IF private.fac_paiement_en_attente(f.profile_id)
         OR private.fac_bourse_couvre(f.profile_id, f.mois)
         OR (private.fac_adhesion(f.profile_id, f.mois)).id IS NULL
         OR private.fac_eleve_suspendu(f.profile_id) THEN
        CONTINUE;
      END IF;
      v_id := NULL;
      INSERT INTO public.relances_paiement (facture_id, profile_id, action, jours_avant, jour)
      VALUES (f.id, f.profile_id, 'relance', 0, p_jour)
      ON CONFLICT (facture_id, jours_avant) WHERE action = 'relance' DO NOTHING
      RETURNING id INTO v_id;
      IF v_id IS NULL THEN
        CONTINUE;
      END IF;
      v_n := private.fac_notifier_paiement(f.profile_id, 'paiement_relance',
        pg_catalog.jsonb_build_object('jours_avant', 0));
      UPDATE public.relances_paiement SET destinataires = v_n WHERE id = v_id;
      PERFORM public.log_sensitive_access('paiement_relance', 'factures_mensuelles', f.id::text,
        pg_catalog.jsonb_build_object('profile_id', f.profile_id, 'jours_avant', 0,
          'destinataires', v_n, 'avis_echeance', true));
      v_relances := v_relances + 1;
    END LOOP;
  END;

  -- 3. La suspension : au jour de suspension de la politique de la facture,$b$,
1);

-- ---------------------------------------------------------------------------
-- 2. La suspension : un avis d'abord, puis la fin de la grace
-- ---------------------------------------------------------------------------
SELECT pg_temp.remplacer('private.fac_traiter_relances(date)'::pg_catalog.regprocedure,
$a$                AND (x.mois < v_mois_courant
                     OR (x.mois = v_mois_courant
                         AND pg_catalog.date_part('day', p_jour) >= p.jour_suspension))$a$,
$b$                -- H1-TER : jamais sans un avis journalise ; la grace (jour_suspension - 1 jours) se
                -- compte depuis l'echeance (le 1er du mois) ou depuis le premier avis s'il est venu apres.
                AND x.mois <= p_jour
                AND EXISTS (SELECT 1 FROM public.relances_paiement r
                             WHERE r.facture_id = x.id AND r.action = 'relance')
                AND p_jour >= GREATEST(x.mois + (p.jour_suspension - 1),
                                       (SELECT pg_catalog.min(r.jour) FROM public.relances_paiement r
                                         WHERE r.facture_id = x.id AND r.action = 'relance')
                                       + GREATEST(p.jour_suspension - 1, 1))$b$,
1);

-- ---------------------------------------------------------------------------
-- 3. L'avis de la direction (« demander le paiement maintenant ») est journalise
-- ---------------------------------------------------------------------------
SELECT pg_temp.remplacer('public.demander_paiement_maintenant(uuid)'::pg_catalog.regprocedure,
$a$         WHERE c.key = 'paiement.delai_jours'), 3)));
  END IF;
  PERFORM public.log_sensitive_access('paiement_demande'$a$,
$b$         WHERE c.key = 'paiement.delai_jours'), 3)));
    -- H1-TER (18/12/2026) : cet avis est l'avis d'echeance des factures deja dues (jours_avant 0) ; la
    -- tache du matin n'en envoie pas un second et la grace se compte depuis lui.
    INSERT INTO public.relances_paiement (facture_id, profile_id, action, jours_avant, jour, destinataires)
    SELECT f.id, f.profile_id, 'relance', 0, private.fac_aujourdhui(), v_avertis
      FROM public.factures_mensuelles f
     WHERE f.profile_id = p_profil AND f.statut = 'a_financer' AND f.total_mineur > 0
       AND f.mois <= private.fac_aujourdhui()
    ON CONFLICT (facture_id, jours_avant) WHERE action = 'relance' DO NOTHING;
  END IF;
  PERFORM public.log_sensitive_access('paiement_demande'$b$,
1);

-- ---------------------------------------------------------------------------
-- 4. L'avis de l'entree en classe (premier paiement) est journalise
-- ---------------------------------------------------------------------------
SELECT pg_temp.remplacer('private.fac_premier_paiement_a_l_entree()'::pg_catalog.regprocedure,
$a$             WHERE c.key = 'paiement.delai_jours'), 3)));
      END IF;
    END IF;
  EXCEPTION WHEN OTHERS THEN$a$,
$b$             WHERE c.key = 'paiement.delai_jours'), 3)));
        -- H1-TER (18/12/2026) : cet avis est l'avis d'echeance (jours_avant 0) : la tache du matin n'en
        -- envoie pas un second et la grace se compte depuis lui.
        INSERT INTO public.relances_paiement (facture_id, profile_id, action, jours_avant, jour)
        SELECT f.id, f.profile_id, 'relance', 0, private.fac_aujourdhui()
          FROM public.factures_mensuelles f
         WHERE f.profile_id = NEW.student_id AND f.statut = 'a_financer' AND f.total_mineur > 0
           AND f.mois <= private.fac_aujourdhui()
        ON CONFLICT (facture_id, jours_avant) WHERE action = 'relance' DO NOTHING;
      END IF;
    END IF;
  EXCEPTION WHEN OTHERS THEN$b$,
1);

-- ---------------------------------------------------------------------------
-- Postflight
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef('private.fac_traiter_relances(date)'::pg_catalog.regprocedure);
BEGIN
  IF pg_catalog.strpos(v_def, '2 bis. H1-TER (18/12/2026)') = 0
     OR pg_catalog.strpos(v_def, 'date_part(''day'', p_jour) >= p.jour_suspension') > 0 THEN
    RAISE EXCEPTION 'H1-TER : fac_traiter_relances non retouchee';
  END IF;
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.demander_paiement_maintenant(uuid)'::pg_catalog.regprocedure),
                       'H1-TER (18/12/2026)') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.fac_premier_paiement_a_l_entree()'::pg_catalog.regprocedure),
                       'H1-TER (18/12/2026)') = 0 THEN
    RAISE EXCEPTION 'H1-TER : avis des emetteurs non journalises';
  END IF;
  -- Droits inchanges : la porte de la direction reste fermee a anon, ouverte a authenticated.
  IF pg_catalog.has_function_privilege('anon', 'public.demander_paiement_maintenant(uuid)', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.demander_paiement_maintenant(uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'private.fac_traiter_relances(date)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.fac_traiter_relances(date)', 'EXECUTE') THEN
    RAISE EXCEPTION 'H1-TER : droits inattendus apres remplacement';
  END IF;
END
$postflight$;
