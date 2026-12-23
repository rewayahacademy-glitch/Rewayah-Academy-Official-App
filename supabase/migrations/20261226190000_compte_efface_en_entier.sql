-- DONNEES-1223, 0 (directeur, 23/12/2026 : « je veux la sécurité, la performance, et la légalité ») : un compte supprimé
-- l'est en entier. La page Confidentialité promet : « Après une demande de suppression et un délai de réflexion de
-- 14 jours, le nom, l'adresse e-mail et les coordonnées sont effacés. »
--
-- Ce qui manquait : private.cpt_anonymiser (20261018150000) date d'avant les candidatures, les contrats et la file des
-- courriels. Le nom, l'adresse et le téléphone d'une personne effacée restaient dans ces tables (écart connu, écrit dans
-- CANDIDATURES/SPEC_CONSOLIDEE, 8.4 ; règle décidée CAND-Q21 : « anonymisation sur le modèle existant »).
--
-- Ce que fait ce fichier :
--   * private.comptes_effaces() : les comptes dont la suppression est allée au bout, par les deux chemins existants ;
--   * private.cpt_anonymiser_suite(p) : vide ces restes. Aucune ligne n'est retirée : la valeur personnelle est
--     remplacée. Rejouable : zéro ligne changée au second passage ;
--   * private.cpt_anonymiser l'appelle, avant d'effacer l'adresse de connexion.
-- GARDÉS, comme avant : factures, paiements, contrats et accords signés (obligation comptable et preuve), journal
-- d'audit, numéro d'inscription, messages (leur auteur est anonyme). La liste des adresses qui ne veulent plus de
-- courriels reste aussi : elle sert à ne plus écrire.
--
-- À L'INSTALLATION, aucune donnée ne change. Les comptes déjà effacés sont complétés par la tâche de nuit de la
-- migration 20261226200000, quand la direction l'active. Aucun mot d'effacement SQL dans ce texte ; la fonction
-- cpt_anonymiser, reprise en base avec une phrase de plus, garde ses propres effacements d'avant, inchangés.

CREATE OR REPLACE FUNCTION private.comptes_effaces()
RETURNS TABLE (profil uuid)
LANGUAGE sql STABLE SET search_path = '' AS $function$
  SELECT r.profile_id FROM private.retraits_comptes r WHERE r.anonymise_le IS NOT NULL
  UNION
  SELECT d.profile_id FROM public.demandes_suppression_compte d WHERE d.statut = 'traitee';
$function$;

-- Rend le nombre de lignes changées.
CREATE OR REPLACE FUNCTION private.cpt_anonymiser_suite(p uuid)
RETURNS integer
LANGUAGE plpgsql VOLATILE SET search_path = '' AS $function$
DECLARE
  v_nom constant text := 'Compte supprimé';
  v_adresse constant text := 'efface-' || p::text || '@invalide.rewayah.invalid';
  v_ancienne text;
  v_candidatures uuid[];
  v_total integer := 0;
  v_n integer;
BEGIN
  IF p IS NULL THEN
    RETURN 0;
  END IF;
  SELECT pg_catalog.array_agg(c.id) INTO v_candidatures FROM public.candidatures c WHERE c.profile_id = p;
  v_candidatures := coalesce(v_candidatures, ARRAY[]::uuid[]);

  -- La candidature : nom, coordonnées, réponses, photo figée.
  UPDATE public.candidatures c
     SET nom_complet = v_nom, nom_latin = NULL, nom_latin_confirme_le = NULL, photo_cle_figee = NULL, photo_figee_le = NULL
   WHERE c.id = ANY (v_candidatures)
     AND (c.nom_complet <> v_nom OR c.nom_latin IS NOT NULL OR c.photo_cle_figee IS NOT NULL);
  GET DIAGNOSTICS v_n = ROW_COUNT;
  v_total := v_total + v_n;

  UPDATE public.candidature_contacts k
     SET courriel = NULL, courriel_brut = NULL, telephone = NULL, telephone_brut = NULL
   WHERE k.candidature_id = ANY (v_candidatures)
     AND coalesce(k.courriel, k.courriel_brut, k.telephone, k.telephone_brut) IS NOT NULL;
  GET DIAGNOSTICS v_n = ROW_COUNT;
  v_total := v_total + v_n;

  UPDATE public.candidature_reponses r SET reponses = '{}'::jsonb
   WHERE r.candidature_id = ANY (v_candidatures) AND r.reponses <> '{}'::jsonb;
  GET DIAGNOSTICS v_n = ROW_COUNT;
  v_total := v_total + v_n;

  UPDATE public.candidature_autres_competences a
     SET autre_texte = CASE WHEN a.autre_texte IS NOT NULL THEN 'Effacé' END, accord_contact = false, accord_le = NULL
   WHERE a.candidature_id = ANY (v_candidatures) AND (a.accord_contact OR a.autre_texte <> 'Effacé');
  GET DIAGNOSTICS v_n = ROW_COUNT;
  v_total := v_total + v_n;

  UPDATE public.formulaires_reponses f
     SET nom_affiche = v_nom, courriel = NULL, courriel_brut = NULL, telephone = NULL, telephone_brut = NULL,
         reponses = '{}'::jsonb, creneaux_libelle = NULL, consentement_whatsapp = false
   WHERE (f.candidature_id = ANY (v_candidatures) OR f.suivi_id = ANY (v_candidatures))
     AND (f.nom_affiche <> v_nom OR f.reponses <> '{}'::jsonb
          OR coalesce(f.courriel, f.courriel_brut, f.telephone, f.telephone_brut) IS NOT NULL);
  GET DIAGNOSTICS v_n = ROW_COUNT;
  v_total := v_total + v_n;

  -- Une demande de famille : les prénoms et noms écrits pour les apprenants.
  UPDATE public.candidature_apprenants x
     SET prenom = v_nom, nom = NULL, lien_titulaire = NULL, lien_titulaire_precision = NULL
   WHERE x.candidature_id = ANY (v_candidatures) AND x.prenom <> v_nom;
  GET DIAGNOSTICS v_n = ROW_COUNT;
  v_total := v_total + v_n;

  UPDATE private.preinscription_persons q SET first_name = NULL, last_name = NULL, birth_date = NULL
   WHERE q.profile_id = p AND (q.first_name IS NOT NULL OR q.last_name IS NOT NULL OR q.birth_date IS NOT NULL);
  GET DIAGNOSTICS v_n = ROW_COUNT;
  v_total := v_total + v_n;

  -- L'enseignant : présentation publique, identité pour ses papiers, coordonnées de versement.
  UPDATE public.teacher_profiles t
     SET mot_presentation = NULL, pays_origine = NULL, pays_residence = NULL, montre_aux_familles = false
   WHERE t.profile_id = p
     AND (t.montre_aux_familles OR coalesce(t.mot_presentation, t.pays_origine, t.pays_residence) IS NOT NULL);
  GET DIAGNOSTICS v_n = ROW_COUNT;
  v_total := v_total + v_n;

  UPDATE private.contrats_identites i
     SET nom_latin = NULL, naissance = NULL, nationalite = NULL, adresse = NULL, piece_fin = NULL,
         modifie_le = pg_catalog.clock_timestamp()
   WHERE i.profile_id = p
     AND (i.naissance IS NOT NULL OR coalesce(i.nom_latin, i.nationalite, i.adresse, i.piece_fin) IS NOT NULL);
  GET DIAGNOSTICS v_n = ROW_COUNT;
  v_total := v_total + v_n;

  UPDATE public.versement_coordonnees v
     SET titulaire = NULL, numero_compte = NULL, iban = NULL, swift = NULL, adresse_pays = NULL, adresse_ville = NULL,
         adresse_ligne = NULL, code_postal = NULL, adresse_etat = NULL,
         active = false, retire_le = coalesce(v.retire_le, pg_catalog.clock_timestamp())
   WHERE v.profile_id = p
     AND (v.active OR coalesce(v.titulaire, v.numero_compte, v.iban, v.swift, v.adresse_pays, v.adresse_ville,
                               v.adresse_ligne, v.code_postal, v.adresse_etat) IS NOT NULL);
  GET DIAGNOSTICS v_n = ROW_COUNT;
  v_total := v_total + v_n;

  -- Les courriels déjà partis (ou annulés) : l'adresse et ce que le message portait. Un courriel encore à envoyer part
  -- d'abord ; la tâche de nuit y revient.
  UPDATE public.courriels_sortants s SET destinataire_adresse = v_adresse, donnees = '{}'::jsonb
   WHERE s.destinataire_profil = p AND s.statut IN ('envoye', 'annule', 'echec') AND s.destinataire_adresse <> v_adresse;
  GET DIAGNOSTICS v_n = ROW_COUNT;
  v_total := v_total + v_n;

  UPDATE public.invitations_enseignant e SET email = v_adresse WHERE e.utilisee_par = p AND e.email <> v_adresse;
  GET DIAGNOSTICS v_n = ROW_COUNT;
  v_total := v_total + v_n;

  -- Deux tables ne connaissent que l'adresse : possible tant que l'adresse de connexion n'est pas encore effacée.
  SELECT pg_catalog.lower(pg_catalog.btrim(u.email)) INTO v_ancienne FROM auth.users u WHERE u.id = p;
  IF v_ancienne IS NOT NULL AND v_ancienne <> '' AND v_ancienne <> v_adresse THEN
    UPDATE app_private.codes_invitation_candidat k SET adresse = v_adresse WHERE k.adresse = v_ancienne;
    GET DIAGNOSTICS v_n = ROW_COUNT;
    v_total := v_total + v_n;
    UPDATE public.courriel_jetons_desinscription j SET adresse = v_adresse WHERE j.adresse = v_ancienne;
    GET DIAGNOSTICS v_n = ROW_COUNT;
    v_total := v_total + v_n;
  END IF;
  RETURN v_total;
END;
$function$;

DO $acl$
DECLARE
  f text;
BEGIN
  FOREACH f IN ARRAY ARRAY['private.comptes_effaces()', 'private.cpt_anonymiser_suite(uuid)'] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role', f);
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
      EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM agent_ro', f);
    END IF;
  END LOOP;
END
$acl$;

-- Le corps lu en base est repris avec une phrase de plus ; une définition différente arrête le fichier.
DO $brancher$
DECLARE
  v_f constant pg_catalog.regprocedure := 'private.cpt_anonymiser(uuid)'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
  v_ancre constant text := E'  -- Le compte de connexion : courriel, telephone, identite du fournisseur, sessions.\n';
BEGIN
  IF pg_catalog.strpos(v_def, 'private.cpt_anonymiser_suite(p)') > 0 THEN
    RETURN;
  END IF;
  IF pg_catalog.md5(v_def) <> '42dd54a4f5c7b5d207004e6f5f7cc883' THEN
    RAISE EXCEPTION 'cpt_anonymiser a changé (md5 %), rien n''est changé', pg_catalog.md5(v_def);
  END IF;
  IF pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, v_ancre, '')) <> pg_catalog.length(v_ancre) THEN
    RAISE EXCEPTION 'cpt_anonymiser : phrase d''ancrage introuvable ou répétée';
  END IF;
  EXECUTE pg_catalog.replace(v_def, v_ancre,
    E'  -- DONNEES-1223 : candidature, contrats, courriels ; avant l''adresse de connexion, qui sert à les retrouver.\n'
    || E'  PERFORM private.cpt_anonymiser_suite(p);\n\n' || v_ancre);
END
$brancher$;
