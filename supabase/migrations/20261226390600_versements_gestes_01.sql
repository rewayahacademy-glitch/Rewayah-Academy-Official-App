DO $m$ DECLARE t text := $charge$-- VERSEMENTS AUX ENSEIGNANTS, LOT 2 : les gestes (24/12/2026). Suite de versements_ordres (20261226390500 à 390510).
--
-- Une personne fait le virement elle-même, sur le site du prestataire ; l'application le note une seule fois, et sait
-- dire qu'il est revenu. RIEN N'ENVOIE D'ARGENT : aucune voie allumée, aucun plafond posé, aucun appel à l'extérieur.
--
-- Suite d'un ordre : validé, puis « à confirmer » (quelqu'un fait le virement), puis « parti » (noté dans la paie),
-- puis peut-être « revenu » (versement annulé). Les gardes du lot 1 ne changent pas.
--
-- Réutilisé : versement_paie_noter et versement_paie_annuler, qui passent dans « private » sans un mot changé et
-- restent seules à écrire un versement ; versement_coordonnees, versement_masque, versement_journal, app_config et son
-- historique, log_sensitive_access. « public » garde deux gestes du même nom, mêmes paramètres, même réponse : ils
-- regardent d'abord les ordres et ce qui reste dû.
-- Aucune ligne existante modifiée ni retirée, aucune contrainte réécrite, paie calculée et export Wise inchangés.
-- S'arrête, sans rien installer, si une fonction reprise n'est pas celle qui a été lue (son code, sans les commentaires).
-- S'installe en morceaux : tout ce que la suite retouche se vérifie dès le premier, et chaque fonction naît avec ses
-- droits.

DO $preflight$
DECLARE
  r record;
  v_def text;
  v_md5 text;
BEGIN
  IF pg_catalog.to_regclass('public.versement_ordres') IS NULL THEN
    RAISE EXCEPTION 'versements : installer d''abord versements_ordres (20261226390500 a 390510)';
  END IF;
  IF pg_catalog.to_regprocedure('public.versement_ordre_commencer(uuid,boolean)') IS NOT NULL THEN
    RAISE EXCEPTION 'versements : deja installe';
  END IF;
  FOR r IN SELECT * FROM (VALUES
    ('public.versement_paie_noter(uuid,bigint,text,date,text,text,date,text,uuid)', '5eea48393514d12ab608a60f7290338f'),
    ('public.versement_paie_annuler(uuid,text)', '4468715d73eac8c978ccd50b1c7aaf81'),
    ('public.versement_ordre_annuler(uuid,text)', 'a2967a08068ffa9c9b55a409a5582229'),
    ('private.versement_destination(public.versement_ordres)', 'f0d54a1d9b6286295a1eae6a896801d0'),
    ('private.versement_ordre_controler(public.versement_ordres)', '00d915e63fe3bc626f563f6241916eb5'),
    ('private.versement_ordre_json(uuid)', 'c70e60ddab5a346b9100bded24a07722'),
    ('public.versement_export_wise(date)', '262bd5a7db474d90171bd9c3e99fde96')) AS x(fonction, empreinte)
  LOOP
    SELECT pg_catalog.md5(pg_catalog.regexp_replace(pg_catalog.regexp_replace(p.prosrc, '--[^\n]*', '', 'g'), '\s+', '', 'g'))
      INTO v_md5 FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure(r.fonction);
    IF v_md5 IS DISTINCT FROM r.empreinte THEN
      RAISE EXCEPTION 'versements : % a change (%), rien n''est installe', r.fonction, v_md5;
    END IF;
  END LOOP;
  v_def := coalesce(pg_catalog.pg_get_functiondef(pg_catalog.to_regprocedure('private.fv_json(uuid)')), '');
  IF pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def,
       $ancre$THEN '{"approuver": "auto_paiement"}'::jsonb ELSE '{}'::jsonb END)$ancre$, ''))
     <> pg_catalog.length($ancre$THEN '{"approuver": "auto_paiement"}'::jsonb ELSE '{}'::jsonb END)$ancre$) THEN
    RAISE EXCEPTION 'versements : private.fv_json(uuid) a change, rien n''est installe';
  END IF;
END;
$preflight$;

-- ------------------------------------------------------------------
-- 1. Où part l'argent : le compte vérifié chez le prestataire s'il existe, sinon le compte bancaire de l'enseignant
-- ------------------------------------------------------------------
-- Une personne qui paie depuis le site de Verto, Payoneer ou Stripe vire sur le même compte que Wise : celui que
-- l'enseignant a donné et que la direction a validé. PawaPay paie un téléphone, que l'application ne demande pas encore.
CREATE OR REPLACE FUNCTION private.versement_destination(o public.versement_ordres) RETURNS public.versement_ordres
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  b public.versement_beneficiaires;
  c public.versement_coordonnees;
  v_refus text;
BEGIN
  SELECT * INTO b FROM public.versement_beneficiaires x
   WHERE x.enseignant_id = o.enseignant_id AND x.voie = o.voie AND x.environnement = 'reel' AND x.actif;
  IF b.id IS NOT NULL THEN
    v_refus := CASE WHEN b.etat_prestataire <> 'pret' THEN 'incomplet' WHEN b.valide_le IS NULL THEN 'a_valider' END;
  ELSE
    SELECT * INTO c FROM public.versement_coordonnees x
     WHERE x.profile_id = o.enseignant_id AND x.active AND (x.prestataire = 'pawapay') = (o.voie = 'pawapay');
    v_refus := CASE WHEN c.id IS NULL THEN 'absent'
                    WHEN pg_catalog.cardinality(private.versement_champs_manquants(c)) > 0
                         OR NOT EXISTS (SELECT 1 FROM public.versement_champs_requis r
                                         WHERE r.prestataire = c.prestataire AND r.devise_cible = c.devise_cible AND r.obligatoire)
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

-- ------------------------------------------------------------------
-- 2. Les contrôles : ceux du lot 1, lisibles aussi pour tout un mois
-- ------------------------------------------------------------------
CREATE FUNCTION private.versement_mois_clos(p_mois date) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$
  SELECT coalesce(p_mois + interval '1 month'
                  <= pg_catalog.clock_timestamp() AT TIME ZONE private.bf1_fuseau_comptable(), false);
$function$;
REVOKE ALL ON FUNCTION private.versement_mois_clos(date) FROM PUBLIC, anon, authenticated, service_role;

-- Le dernier fichier Wise où figure cette personne pour ce mois ; un fichier d'avant le 24/12/2026 ne dit pas qui il contient.
CREATE FUNCTION private.versement_fichier_wise_le(p_enseignant uuid, p_mois date) RETURNS timestamptz
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$
  SELECT max(j.le) FROM public.versement_journal j
   WHERE j.objet = 'export_wise' AND j.mois = p_mois
     AND (p_enseignant = ANY (j.enseignants) OR (j.enseignants IS NULL AND j.lignes > 0));
$function$;
REVOKE ALL ON FUNCTION private.versement_fichier_wise_le(uuid, date) FROM PUBLIC, anon, authenticated, service_role;

-- Le corps de versement_ordre_controler (lot 1). p_du : le reste dû du mois s'il est déjà lu, pour ne pas refaire le
-- relevé à chaque personne ; nul, il est lu ici.
CREATE FUNCTION private.versement_ordre_examiner(o public.versement_ordres, p_du jsonb) RETURNS public.versement_ordres
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  v_du jsonb;
  e jsonb;
BEGIN
  PERFORM private.versement_reglages_exiger(o.voie);
  IF NOT private.versement_mois_clos(o.mois) THEN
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
     AND private.versement_fichier_wise_le(o.enseignant_id, o.mois) IS NOT NULL THEN
    RAISE EXCEPTION 'versement_deja_exporte_wise' USING ERRCODE = '22023',
      HINT = 'Ce mois est déjà dans un fichier Wise : écrire pourquoi il passe par une autre voie.';
  END IF;

  v_du := coalesce(p_du, private.versement_reste_du(o.mois));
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
REVOKE ALL ON FUNCTION private.versement_ordre_examiner(public.versement_ordres, jsonb)
  FROM PUBLIC, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION private.versement_ordre_controler(o public.versement_ordres) RETURNS public.versement_ordres
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$ SELECT private.versement_ordre_examiner(o, NULL) $function$;

-- Ce que « préparer » répondrait, sans rien écrire : nul si c'est possible, sinon la clé du refus.
CREATE FUNCTION private.versement_ordre_refus(o public.versement_ordres, p_du jsonb) RETURNS text
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$
BEGIN
  o := private.versement_ordre_examiner(o, p_du);
  PERFORM private.versement_plafonds_exiger(o, false);
  RETURN NULL;
EXCEPTION WHEN invalid_parameter_value THEN
  RETURN SQLERRM;
END;
$function$;
REVOKE ALL ON FUNCTION private.versement_ordre_refus(public.versement_ordres, jsonb)
  FROM PUBLIC, anon, authenticated, service_role;

-- Ce qui doit être vrai juste avant que l'argent parte : rejoué quand on lit le compte à payer, puis quand on note l'envoi.
CREATE FUNCTION private.versement_ordre_pret(o public.versement_ordres, p_etats text[]) RETURNS void
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  a public.versement_ordres;
BEGIN
  IF o.versement_id IS NOT NULL THEN
    RAISE EXCEPTION 'versement_deja_parti' USING ERRCODE = '22023',
      HINT = 'Ce virement est déjà noté : sa date et sa référence sont sur le versement.';
  END IF;
  IF o.etat = 'a_valider' THEN
    RAISE EXCEPTION 'versement_sans_validation' USING ERRCODE = '22023',
      HINT = 'Une autre personne de la direction doit valider ce versement.';
  END IF;
  IF NOT coalesce(o.etat = ANY (p_etats), false) THEN
    RAISE EXCEPTION 'versement_etat_interdit' USING ERRCODE = '22023',
      HINT = 'Cette étape ne suit pas la précédente.';
  END IF;
  a := private.versement_ordre_controler(o);
  IF NOT coalesce(o.montant_minor <= a.montant_minor, false) THEN
    RAISE EXCEPTION 'versement_montant_change' USING ERRCODE = '22023',
      HINT = 'Il reste moins à verser qu''au moment de la préparation : annuler cet ordre et en préparer un autre.';
  END IF;
  IF (a.beneficiaire_id, a.coordonnees_id) IS DISTINCT FROM (o.beneficiaire_id, o.coordonnees_id) THEN
    RAISE EXCEPTION 'versement_beneficiaire_change' USING ERRCODE = '22023',
      HINT = 'Le compte de cet enseignant a changé : annuler cet ordre et en préparer un autre.';
  END IF;
  PERFORM private.versement_plafonds_exiger(o, true);
END;
$function$;
REVOKE ALL ON FUNCTION private.versement_ordre_pret(public.versement_ordres, text[])
  FROM PUBLIC, anon, authenticated, service_role;

-- ------------------------------------------------------------------
-- 3. L'ordre dit tout : qui, quoi, depuis quand, sur quel compte (numéro masqué)
-- ------------------------------------------------------------------
CREATE INDEX versement_journal_ordre ON public.versement_journal (ordre_id, le) WHERE ordre_id IS NOT NULL;

CREATE OR REPLACE FUNCTION private.versement_ordre_json(p_id uuid) RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$
  SELECT pg_catalog.jsonb_build_object(
    'id', o.id, 'enseignantId', o.enseignant_id, 'nom', private.h1s_nom(o.enseignant_id), 'matricule', p.immutable_id,
    'mois', pg_catalog.to_char(o.mois, 'YYYY-MM-DD'), 'voie', o.voie,
    'montant', private.bf1_montant(o.montant_minor, o.devise), 'etat', o.etat, 'enCours', o.en_cours,
    'compte', pg_catalog.jsonb_build_object('titulaire', c.titulaire, 'lienTitulaire', c.lien_titulaire,
      'numeroMasque', coalesce(private.versement_masque(coalesce(c.numero_compte, c.iban)), '••••' || b.quatre_derniers),
      'pays', coalesce(c.adresse_pays, b.pays)),
    'motifAutreVoie', o.motif_autre_voie, 'fichierWiseLe', private.versement_fichier_wise_le(o.enseignant_id, o.mois),
    'validationId', o.validation_id, 'preparePar', private.h1s_nom(o.prepare_par), 'prepareLe', o.prepare_le,
    'decidePar', private.h1s_nom(v.decideur), 'decideLe', CASE WHEN v.decideur IS NOT NULL THEN v.decide_le END,
    'motifRefus', CASE WHEN v.etat = 'refusee' THEN v.motif END,
    'annulePar', private.h1s_nom(o.annule_par), 'annuleLe', o.annule_le, 'motifAnnulation', o.annule_motif,
    'commencePar', private.h1s_nom(d.auteur), 'commenceLe', d.le, 'commenceParMoi', coalesce(d.auteur = auth.uid(), false),
    'verseLe', n.verse_le, 'reference', n.reference, 'notePar', private.h1s_nom(n.saisi_par), 'noteLe', n.saisi_le,
    'retourPar', private.h1s_nom(n.annule_par), 'retourLe', n.annule_le, 'motifRetour', n.annule_motif,
    -- Un premier virement du même mois est revenu, ou a été commencé puis annulé : la seconde personne le lit avant de
    -- valider le nouveau.
    'precedent', (
      SELECT pg_catalog.jsonb_build_object('etat', x.etat, 'voie', x.voie,
               'montant', private.bf1_montant(x.montant_minor, x.devise),
               'par', private.h1s_nom(coalesce(r.annule_par, x.annule_par)), 'le', coalesce(r.annule_le, x.annule_le),
               'motif', coalesce(r.annule_motif, x.annule_motif))
        FROM public.versement_ordres x LEFT JOIN public.versements_paie r ON r.id = x.versement_id
       WHERE x.enseignant_id = o.enseignant_id AND x.mois = o.mois AND x.id <> o.id
         AND coalesce(r.annule_le, x.annule_le) <= o.prepare_le
         AND (x.etat = 'retourne' OR x.etat = 'annule' AND EXISTS (
               SELECT 1 FROM public.versement_journal j WHERE j.ordre_id = x.id AND j.etat_ordre = 'a_confirmer'))
       ORDER BY coalesce(r.annule_le, x.annule_le) DESC LIMIT 1))
    FROM public.versement_ordres o
    JOIN public.finance_validations v ON v.id = o.validation_id
    JOIN public.profiles p ON p.id = o.enseignant_id
    LEFT JOIN public.versement_coordonnees c ON c.id = o.coordonnees_id
    LEFT JOIN public.versement_beneficiaires b ON b.id = o.beneficiaire_id
    LEFT JOIN public.versements_paie n ON n.id = o.versement_id
    LEFT JOIN LATERAL (SELECT j.auteur, j.le FROM public.versement_journal j
                        WHERE j.ordre_id = o.id AND j.etat_ordre = 'a_confirmer' ORDER BY j.le DESC LIMIT 1) d ON true
   WHERE o.id = p_id;
$function$;
$charge$; BEGIN IF pg_catalog.md5(t) <> '6bd0d9cc3a2bb047fcd8047004743823' THEN RAISE EXCEPTION 'morceau 1 : texte abime, rien n''est installe'; END IF; EXECUTE t; END $m$;
