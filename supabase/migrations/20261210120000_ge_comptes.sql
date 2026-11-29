-- GE COMPTES (V1-S-COMPTES, 29/11/2026) : les corrections de comptes K1 a K5 de la gestion des eleves.
-- Sources : DECISIONS-ARBITREES-2026-11-28 §K et G1, CONTRAT-V1 §1 et §3.1, rapports/V0-DIAG-COMPTES.md,
-- precedent PE-A4 (20261130984000_pe_a4_comptes_egares.sql).
--
-- Directeur, 28/11/2026 : « la correction doit jouer de leur cote et pas seulement en apparence » ;
-- « il ne faut pas supprimer les donnees existantes, la plupart sont des eleves reels ».
--
-- Ce que le fichier pose (aucune donnee existante n'est touchee a l'installation : pas d'application aux cas
-- reels ici ; la direction applique chaque correction elle-meme, geste par geste, avec un motif) :
--   * private.corrections_comptes : l'etat d'avant et d'apres de chaque correction (pour la defaire a la main) ;
--   * sept lignes de private.gestes_catalogue (capacite comptes.corriger) ;
--   * des aides privees (verifications, effets), sans aucun droit pour les roles de l'API ;
--   * huit fonctions publiques (sept gestes et une lecture) :
--       K1  changer_eleve_en_tuteur(p_profil, p_motif, p_cle)
--       K2  retirer_profil_eleve(p_profil, p_motif, p_cle)   et   retablir_profil_eleve(p_profil, p_motif, p_cle)
--       K3  corriger_identite(p_profil, p_prenom, p_nom, p_genre, p_annee_naissance, p_motif, p_cle)
--       K4a ajouter_enfant_famille(p_foyer, p_prenom, p_nom, p_genre, p_annee_naissance, p_niveau, p_motif, p_cle)
--       K4b rattacher_enfant_famille(p_eleve, p_foyer, p_motif, p_cle)
--       K5  changer_type_eleve(p_eleve, p_type, p_annee_naissance, p_preuve, p_motif, p_cle)
--       et la lecture apercu_correction(p_geste, p_profil, p_parametres), qui dit ce que le geste ferait.
--
-- Regles communes (CONTRAT-V1 §1) : une transaction par geste ; garde de capacite unique (comptes.corriger) ;
-- motif de 3 a 500 signes ; cle d'idempotence ; reponse uniforme {ok, code, message, params, donnees, rejoue} ;
-- verrous foyer puis profil ; etat relu apres le verrou ; deja_fait (rien n'est ecrit) ou deja_decide (une autre
-- personne a decide) ; journal du socle et audit_logs ; la personne est prevenue dans l'application.
-- Rien n'est supprime : un profil d'eleve retire garde sa ligne (deleted_at), une facture a venir est annulee
-- (statut annulee), une classe est quittee (left_at), la demande d'admission garde sa ligne (retire_le). Le
-- matricule (profiles.immutable_id et private.person_registrations) n'est jamais touche.
--
-- Fonctions existantes : appelees sans modification (creer_profil_enfant, private.admission_compte_enfant).
-- Aucune n'est reecrite. Le changement de role ou de foyer fait monter authorization_version (declencheur
-- existant) : l'ancien jeton est refuse par rech_session_autorisee, la personne se reconnecte et voit son
-- nouvel espace. Fichier sans aucun mot d'effacement, sans transaction de premier niveau.
-- Les evenements compte_corrige et enfant_ajoute sont admis par le CHECK des notifications du socle (20261210115500).

-- ---------------------------------------------------------------------------
-- 0. Preflight : le socle est la, ce lot n'est pas deja installe
-- ---------------------------------------------------------------------------
DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.ge_ouvrir(text,uuid,jsonb,text,boolean)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_refuser(text,jsonb,text,jsonb,text,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_conclure(text,uuid,jsonb,text,jsonb,jsonb,text,uuid,uuid,text,jsonb)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_reponse(boolean,text,jsonb,jsonb)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_verrouiller(text,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_dernier_decideur(text,uuid,text[])') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_foyer_de(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_sortir_de_classe(uuid,text,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_endosser(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_rendre(jsonb)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_notifier_famille(uuid,text,jsonb,text,text)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_notifier_personne(uuid,text,jsonb,text,text)') IS NULL
     OR pg_catalog.to_regprocedure('private.exiger_capacite(text)') IS NULL
     OR pg_catalog.to_regclass('private.ge_journal') IS NULL
     OR pg_catalog.to_regclass('private.gestes_catalogue') IS NULL
     OR pg_catalog.to_regclass('public.eleve_departs') IS NULL
     OR pg_catalog.to_regprocedure('private.admission_compte_enfant(uuid,text)') IS NULL
     OR pg_catalog.to_regprocedure('public.creer_profil_enfant(uuid,uuid,text,text,integer,text,text)') IS NULL
     OR pg_catalog.to_regprocedure('private.fac_mois_courant()') IS NULL
     OR pg_catalog.to_regprocedure('private.jour_academie()') IS NULL
     OR pg_catalog.to_regprocedure('private.dette_famille_ouverte(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.push1_ajouter(uuid,text,jsonb,text,text)') IS NULL THEN
    RAISE EXCEPTION 'GE-COMPTES : installer d''abord le socle 20261210115000 (ge_socle) et ses dependances';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM private.capacites_catalogue c WHERE c.code = 'comptes.corriger') THEN
    RAISE EXCEPTION 'GE-COMPTES : la capacite comptes.corriger manque au catalogue du socle';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_attribute a
                  WHERE a.attrelid = 'public.student_profiles'::pg_catalog.regclass AND a.attname = 'annee_naissance'
                    AND NOT a.attisdropped)
     OR NOT EXISTS (SELECT 1 FROM pg_catalog.pg_attribute a
                     WHERE a.attrelid = 'public.candidature_apprenants'::pg_catalog.regclass AND a.attname = 'retire_le'
                       AND NOT a.attisdropped) THEN
    RAISE EXCEPTION 'GE-COMPTES : les colonnes du socle (annee_naissance, retire_le) manquent';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint c
                  WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass
                    AND c.conname = 'notifications_evenement_check'
                    AND pg_catalog.pg_get_constraintdef(c.oid) LIKE '%compte_corrige%'
                    AND pg_catalog.pg_get_constraintdef(c.oid) LIKE '%enfant_ajoute%')
     OR NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint c
                     WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass
                       AND c.conname = 'notifications_destination_check'
                       AND pg_catalog.pg_get_constraintdef(c.oid) LIKE '%admin/eleves%') THEN
    RAISE EXCEPTION 'GE-COMPTES : installer d''abord 20261210115500 (evenements compte_corrige, enfant_ajoute et adresses /admin/eleves)';
  END IF;
  IF pg_catalog.to_regprocedure('public.changer_eleve_en_tuteur(uuid,text,uuid)') IS NOT NULL
     OR pg_catalog.to_regclass('private.corrections_comptes') IS NOT NULL THEN
    RAISE EXCEPTION 'GE-COMPTES : le lot est deja installe';
  END IF;
END
$preflight$;

-- ---------------------------------------------------------------------------
-- 1. La table des corrections : l'avant et l'apres de chaque geste
-- ---------------------------------------------------------------------------
CREATE TABLE private.corrections_comptes (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  geste text NOT NULL,
  profile_id uuid NOT NULL REFERENCES public.profiles (id),
  foyer_id uuid,
  acteur_id uuid NOT NULL REFERENCES public.profiles (id),
  cle uuid NOT NULL,
  avant jsonb NOT NULL DEFAULT '{}'::jsonb,
  apres jsonb NOT NULL DEFAULT '{}'::jsonb,
  preuve text,
  journal_id bigint,
  cree_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp()
);
CREATE INDEX corrections_comptes_profil_idx ON private.corrections_comptes (profile_id, cree_le DESC);
ALTER TABLE private.corrections_comptes ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE private.corrections_comptes FROM PUBLIC, anon, authenticated, service_role, agent_ro;
COMMENT ON TABLE private.corrections_comptes IS
  'GE-COMPTES (29/11/2026) : l''etat d''avant et d''apres de chaque correction de compte (K1 a K5), pour la defaire a la main. A ajout seul, aucune politique : lue par les fonctions du lot seulement.';

-- ---------------------------------------------------------------------------
-- 2. Le catalogue des gestes (lu par l'ecran Equipe et par l'agent IA)
-- ---------------------------------------------------------------------------
INSERT INTO private.gestes_catalogue (nom, capacite, rubrique, description, parametres, lecture, agent, lot) VALUES
  ('changer_eleve_en_tuteur', 'comptes.corriger', 'comptes',
   'Changer un adulte inscrit comme eleve en tuteur de sa famille, sans toucher a son matricule',
   '[{"nom":"p_profil","type":"uuid","requis":true,"sens":"le compte adulte a corriger"},{"nom":"p_motif","type":"text","requis":true,"sens":"pourquoi, de 3 a 500 signes"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d''idempotence"}]'::jsonb,
   false, 'jamais', 'V1-S-COMPTES'),
  ('retirer_profil_eleve', 'comptes.corriger', 'comptes',
   'Retirer le profil d''eleve d''une personne et garder son compte adulte',
   '[{"nom":"p_profil","type":"uuid","requis":true,"sens":"le compte adulte"},{"nom":"p_motif","type":"text","requis":true,"sens":"pourquoi, de 3 a 500 signes"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d''idempotence"}]'::jsonb,
   false, 'jamais', 'V1-S-COMPTES'),
  ('retablir_profil_eleve', 'comptes.corriger', 'comptes',
   'Rouvrir le profil d''eleve d''une personne retire par erreur',
   '[{"nom":"p_profil","type":"uuid","requis":true,"sens":"le compte"},{"nom":"p_motif","type":"text","requis":true,"sens":"pourquoi, de 3 a 500 signes"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d''idempotence"}]'::jsonb,
   false, 'jamais', 'V1-S-COMPTES'),
  ('corriger_identite', 'comptes.corriger', 'comptes',
   'Corriger le prenom, le nom, le genre ou l''annee de naissance d''un compte, tuteur compris',
   '[{"nom":"p_profil","type":"uuid","requis":true,"sens":"le compte"},{"nom":"p_prenom","type":"text","requis":false,"sens":"vide : inchange"},{"nom":"p_nom","type":"text","requis":false,"sens":"vide : inchange"},{"nom":"p_genre","type":"text","requis":false,"sens":"male ou female ; vide : inchange"},{"nom":"p_annee_naissance","type":"integer","requis":false,"sens":"vide : inchange"},{"nom":"p_motif","type":"text","requis":true,"sens":"pourquoi, de 3 a 500 signes"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d''idempotence"}]'::jsonb,
   false, 'jamais', 'V1-S-COMPTES'),
  ('ajouter_enfant_famille', 'comptes.corriger', 'comptes',
   'Ajouter un enfant a une famille depuis la console',
   '[{"nom":"p_foyer","type":"uuid","requis":true,"sens":"la famille"},{"nom":"p_prenom","type":"text","requis":true,"sens":"prenom de l''enfant"},{"nom":"p_nom","type":"text","requis":false,"sens":"vide : le nom du titulaire"},{"nom":"p_genre","type":"text","requis":true,"sens":"male ou female"},{"nom":"p_annee_naissance","type":"integer","requis":true,"sens":"annee de naissance (6 a 17 ans)"},{"nom":"p_niveau","type":"text","requis":false,"sens":"niveau declare"},{"nom":"p_motif","type":"text","requis":true,"sens":"pourquoi, de 3 a 500 signes"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d''idempotence"}]'::jsonb,
   false, 'jamais', 'V1-S-COMPTES'),
  ('rattacher_enfant_famille', 'comptes.corriger', 'comptes',
   'Rattacher un enfant a la bonne famille',
   '[{"nom":"p_eleve","type":"uuid","requis":true,"sens":"le profil de l''enfant"},{"nom":"p_foyer","type":"uuid","requis":true,"sens":"la famille d''accueil"},{"nom":"p_motif","type":"text","requis":true,"sens":"pourquoi, de 3 a 500 signes"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d''idempotence"}]'::jsonb,
   false, 'jamais', 'V1-S-COMPTES'),
  ('changer_type_eleve', 'comptes.corriger', 'comptes',
   'Changer un eleve de mineur a adulte, ou d''adulte a mineur, avec la preuve verifiee',
   '[{"nom":"p_eleve","type":"uuid","requis":true,"sens":"le profil de l''eleve"},{"nom":"p_type","type":"text","requis":true,"sens":"minor ou autonomous"},{"nom":"p_annee_naissance","type":"integer","requis":false,"sens":"obligatoire pour un adulte"},{"nom":"p_preuve","type":"text","requis":true,"sens":"ce que la direction a verifie, jamais un document"},{"nom":"p_motif","type":"text","requis":true,"sens":"pourquoi, de 3 a 500 signes"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d''idempotence"}]'::jsonb,
   false, 'jamais', 'V1-S-COMPTES'),
  ('apercu_correction', 'comptes.corriger', 'comptes',
   'Voir ce qu''une correction de compte ferait, sans rien ecrire',
   '[{"nom":"p_geste","type":"text","requis":true,"sens":"le nom du geste"},{"nom":"p_profil","type":"uuid","requis":true,"sens":"le compte vise"},{"nom":"p_parametres","type":"jsonb","requis":false,"sens":"les autres parametres du geste"}]'::jsonb,
   true, 'agir', 'V1-S-COMPTES')
ON CONFLICT (nom) DO NOTHING;

-- ---------------------------------------------------------------------------
-- 3. Aides privees (aucun droit pour les roles de l'API)
-- ---------------------------------------------------------------------------

-- Un nom compare sans casse, sans accents latins courants ni espaces doubles (meme regle que creer_profil_enfant).
CREATE FUNCTION private.ge_comptes_nom_cle(p_texte text)
RETURNS text
LANGUAGE sql
IMMUTABLE
SET search_path = ''
AS $function$
  SELECT pg_catalog.regexp_replace(pg_catalog.lower(pg_catalog.translate(
           pg_catalog.btrim(coalesce(p_texte, '')),
           'ÀÁÂÃÄÅàáâãäåÇçÈÉÊËèéêëÌÍÎÏìíîïÑñÒÓÔÕÖòóôõöÙÚÛÜùúûüÝýÿ',
           'AAAAAAaaaaaaCcEEEEeeeeIIIIiiiiNnOOOOOoooooUUUUuuuuYyy')), '\s+', ' ', 'g');
$function$;

-- Ce que le compte perdrait ou verrait changer : un seul calcul, pour l'apercu et pour les gestes.
CREATE FUNCTION private.ge_comptes_effets(p_profil uuid)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT pg_catalog.jsonb_build_object(
    'classesQuittees', (SELECT pg_catalog.count(*) FROM public.groupe_membres m
                         WHERE m.student_id = p_profil AND m.left_at IS NULL),
    'seancesAVenirQuittees', (SELECT pg_catalog.count(*) FROM public.session_participants sp
                               JOIN public.sessions s ON s.id = sp.session_id
                              WHERE sp.profile_id = p_profil AND sp.deleted_at IS NULL
                                AND s.started_at > pg_catalog.now() AND s.deleted_at IS NULL),
    'pausesAnnulees', (SELECT pg_catalog.count(*) FROM public.pauses_eleve x
                        WHERE x.student_id = p_profil AND x.statut IN ('demandee', 'acceptee')
                          AND x.fin >= private.jour_academie()),
    'facturesAnnulees', (SELECT pg_catalog.count(*) FROM public.factures_mensuelles f
                          WHERE f.profile_id = p_profil AND f.statut = 'a_financer'
                            AND f.mois > private.fac_mois_courant()),
    'facturesFuturesFinancees', (SELECT pg_catalog.count(*) FROM public.factures_mensuelles f
                                  WHERE f.profile_id = p_profil AND f.statut = 'financee'
                                    AND f.mois > private.fac_mois_courant()),
    'factureMoisCourant', (SELECT pg_catalog.jsonb_build_object(
                                    'id', f.id, 'statut', f.statut, 'totalMineur', f.total_mineur, 'devise', f.devise)
                             FROM public.factures_mensuelles f
                            WHERE f.profile_id = p_profil AND f.mois = private.fac_mois_courant()
                              AND f.statut <> 'annulee'
                            ORDER BY f.emise_le DESC LIMIT 1));
$function$;

-- K1 (p_tuteur vrai) et K2 : le compte et son profil d'eleve. Rend NULL si le geste est possible, sinon {code, params}.
CREATE FUNCTION private.ge_comptes_verif_retrait(p_profil uuid, p_tuteur boolean)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_p public.profiles;
  v_sp public.student_profiles;
  v_h public.households;
BEGIN
  SELECT p.* INTO v_p FROM public.profiles p WHERE p.id = p_profil;
  IF NOT FOUND OR v_p.deleted_at IS NOT NULL THEN
    RETURN pg_catalog.jsonb_build_object('code', 'introuvable', 'params', pg_catalog.jsonb_build_object('cible', 'profil'));
  END IF;
  IF v_p.role NOT IN ('guardian', 'student') THEN
    RETURN pg_catalog.jsonb_build_object('code', 'etat_incompatible', 'params', pg_catalog.jsonb_build_object('etat', 'role'));
  END IF;
  IF v_p.account_status = 'disabled' THEN
    RETURN pg_catalog.jsonb_build_object('code', 'etat_incompatible', 'params', pg_catalog.jsonb_build_object('etat', 'compte_desactive'));
  END IF;
  IF v_p.household_id IS NULL THEN
    RETURN pg_catalog.jsonb_build_object('code', 'etat_incompatible', 'params', pg_catalog.jsonb_build_object('etat', 'sans_foyer'));
  END IF;
  SELECT s.* INTO v_sp FROM public.student_profiles s WHERE s.profile_id = p_profil AND s.deleted_at IS NULL;
  IF NOT FOUND THEN
    IF EXISTS (SELECT 1 FROM public.student_profiles s WHERE s.profile_id = p_profil AND s.deleted_at IS NOT NULL)
       AND (NOT p_tuteur
            OR (v_p.role = 'guardian' AND EXISTS (SELECT 1 FROM public.households h
                                                   WHERE h.id = v_p.household_id AND h.primary_guardian_id = p_profil))) THEN
      RETURN pg_catalog.jsonb_build_object('code', 'deja_fait', 'params', '{}'::jsonb);
    END IF;
    RETURN pg_catalog.jsonb_build_object('code', 'pas_eleve', 'params', '{}'::jsonb);
  END IF;
  IF v_sp.student_type = 'minor' THEN
    RETURN pg_catalog.jsonb_build_object('code', 'pas_adulte', 'params', '{}'::jsonb);
  END IF;
  IF p_tuteur AND v_p.household_id IS NOT NULL THEN
    SELECT h.* INTO v_h FROM public.households h WHERE h.id = v_p.household_id;
    IF v_h.primary_guardian_id IS NOT NULL AND v_h.primary_guardian_id <> p_profil THEN
      RETURN pg_catalog.jsonb_build_object('code', 'autre_titulaire', 'params', '{}'::jsonb);
    END IF;
  END IF;
  IF EXISTS (SELECT 1 FROM public.session_participants sp
               JOIN public.sessions s ON s.id = sp.session_id
              WHERE sp.profile_id = p_profil AND sp.deleted_at IS NULL AND s.deleted_at IS NULL
                AND s.status IN ('preflight', 'in_progress')) THEN
    RETURN pg_catalog.jsonb_build_object('code', 'seance_en_cours', 'params', '{}'::jsonb);
  END IF;
  RETURN NULL;
END;
$function$;

-- K2 inverse : rouvrir le profil d'eleve.
CREATE FUNCTION private.ge_comptes_verif_retablir(p_profil uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_p public.profiles;
BEGIN
  SELECT p.* INTO v_p FROM public.profiles p WHERE p.id = p_profil;
  IF NOT FOUND OR v_p.deleted_at IS NOT NULL THEN
    RETURN pg_catalog.jsonb_build_object('code', 'introuvable', 'params', pg_catalog.jsonb_build_object('cible', 'profil'));
  END IF;
  IF v_p.role NOT IN ('guardian', 'student') OR v_p.account_status = 'disabled' THEN
    RETURN pg_catalog.jsonb_build_object('code', 'etat_incompatible', 'params', pg_catalog.jsonb_build_object('etat', 'role'));
  END IF;
  IF EXISTS (SELECT 1 FROM public.student_profiles s WHERE s.profile_id = p_profil AND s.deleted_at IS NULL) THEN
    RETURN pg_catalog.jsonb_build_object('code', 'deja_fait', 'params', '{}'::jsonb);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.student_profiles s WHERE s.profile_id = p_profil) THEN
    RETURN pg_catalog.jsonb_build_object('code', 'pas_eleve', 'params', '{}'::jsonb);
  END IF;
  RETURN NULL;
END;
$function$;

-- K3 : l'identite. Les parametres vides sont inchanges.
CREATE FUNCTION private.ge_comptes_verif_identite(
  p_profil uuid, p_prenom text, p_nom text, p_genre text, p_annee integer)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_p public.profiles;
  v_sp public.student_profiles;
  v_prenom text := nullif(pg_catalog.btrim(coalesce(p_prenom, '')), '');
  v_nom text := nullif(pg_catalog.btrim(coalesce(p_nom, '')), '');
  v_genre text := nullif(pg_catalog.btrim(coalesce(p_genre, '')), '');
  v_annee_courante integer := pg_catalog.date_part('year', pg_catalog.now())::integer;
  v_classe uuid;
BEGIN
  SELECT p.* INTO v_p FROM public.profiles p WHERE p.id = p_profil;
  IF NOT FOUND OR v_p.deleted_at IS NOT NULL THEN
    RETURN pg_catalog.jsonb_build_object('code', 'introuvable', 'params', pg_catalog.jsonb_build_object('cible', 'profil'));
  END IF;
  IF v_p.role NOT IN ('guardian', 'student') OR v_p.account_status = 'disabled' THEN
    RETURN pg_catalog.jsonb_build_object('code', 'etat_incompatible', 'params', pg_catalog.jsonb_build_object('etat', 'role'));
  END IF;
  IF (p_prenom IS NOT NULL AND (v_prenom IS NULL OR pg_catalog.length(v_prenom) > 80)) THEN
    RETURN pg_catalog.jsonb_build_object('code', 'parametre_invalide', 'params', pg_catalog.jsonb_build_object('champ', 'prenom'));
  END IF;
  IF (p_nom IS NOT NULL AND (v_nom IS NULL OR pg_catalog.length(v_nom) > 80)) THEN
    RETURN pg_catalog.jsonb_build_object('code', 'parametre_invalide', 'params', pg_catalog.jsonb_build_object('champ', 'nom'));
  END IF;
  IF p_genre IS NOT NULL AND (v_genre IS NULL OR v_genre NOT IN ('male', 'female')) THEN
    RETURN pg_catalog.jsonb_build_object('code', 'parametre_invalide', 'params', pg_catalog.jsonb_build_object('champ', 'genre'));
  END IF;
  SELECT s.* INTO v_sp FROM public.student_profiles s WHERE s.profile_id = p_profil AND s.deleted_at IS NULL;
  IF p_annee IS NOT NULL AND (p_annee < 1900 OR p_annee > v_annee_courante OR NOT FOUND) THEN
    -- Aucune valeur n'est devinee : sans profil d'eleve actif, il n'y a nulle part ou ranger l'annee.
    RETURN pg_catalog.jsonb_build_object('code', 'parametre_invalide', 'params', pg_catalog.jsonb_build_object('champ', 'annee_naissance'));
  END IF;
  IF p_annee IS NOT NULL AND ((v_sp.student_type = 'minor' AND (v_annee_courante - p_annee) NOT BETWEEN 3 AND 17)
                              OR (v_sp.student_type = 'autonomous' AND (v_annee_courante - p_annee) < 18)) THEN
    -- L'annee doit rester celle d'un enfant pour un mineur, d'un adulte pour un adulte (le type se change par K5).
    RETURN pg_catalog.jsonb_build_object('code', 'parametre_invalide', 'params', pg_catalog.jsonb_build_object('champ', 'annee_naissance'));
  END IF;
  IF v_prenom IS NOT DISTINCT FROM NULL AND v_nom IS NULL AND v_genre IS NULL AND p_annee IS NULL THEN
    RETURN pg_catalog.jsonb_build_object('code', 'rien_a_changer', 'params', '{}'::jsonb);
  END IF;
  IF (v_prenom IS NULL OR v_prenom = v_p.first_name)
     AND (v_nom IS NULL OR v_nom = v_p.last_name)
     AND (v_genre IS NULL OR v_genre = v_p.gender::text)
     AND (p_annee IS NULL OR p_annee = v_sp.annee_naissance) THEN
    RETURN pg_catalog.jsonb_build_object('code', 'rien_a_changer', 'params', '{}'::jsonb);
  END IF;
  -- Un nouveau genre ne contredit pas la classe active (classe d'hommes ou de femmes, hors classe mixte).
  IF v_genre IS NOT NULL AND v_genre IS DISTINCT FROM v_p.gender::text THEN
    SELECT g.id INTO v_classe
      FROM public.groupe_membres m
      JOIN public.groupes g ON g.id = m.groupe_id
     WHERE m.student_id = p_profil AND m.left_at IS NULL AND g.ended_at IS NULL AND NOT g.mixte
       AND ((g.genre_public = 'hommes' AND v_genre = 'female') OR (g.genre_public = 'femmes' AND v_genre = 'male'))
     LIMIT 1;
    IF v_classe IS NOT NULL THEN
      RETURN pg_catalog.jsonb_build_object('code', 'classe_incompatible',
                                           'params', pg_catalog.jsonb_build_object('classe', v_classe));
    END IF;
  END IF;
  RETURN NULL;
END;
$function$;

-- K4a : un enfant a ajouter.
CREATE FUNCTION private.ge_comptes_verif_ajout(
  p_foyer uuid, p_prenom text, p_nom text, p_genre text, p_annee integer, p_niveau text)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_h public.households;
  v_t public.profiles;
  v_prenom text := nullif(pg_catalog.btrim(coalesce(p_prenom, '')), '');
  v_nom text := nullif(pg_catalog.btrim(coalesce(p_nom, '')), '');
  v_age integer;
  v_doublon uuid;
BEGIN
  SELECT h.* INTO v_h FROM public.households h WHERE h.id = p_foyer AND h.deleted_at IS NULL;
  IF NOT FOUND THEN
    RETURN pg_catalog.jsonb_build_object('code', 'introuvable', 'params', pg_catalog.jsonb_build_object('cible', 'foyer'));
  END IF;
  IF v_prenom IS NULL OR pg_catalog.length(v_prenom) > 80 THEN
    RETURN pg_catalog.jsonb_build_object('code', 'parametre_invalide', 'params', pg_catalog.jsonb_build_object('champ', 'prenom'));
  END IF;
  IF p_nom IS NOT NULL AND (v_nom IS NULL OR pg_catalog.length(v_nom) > 80) THEN
    RETURN pg_catalog.jsonb_build_object('code', 'parametre_invalide', 'params', pg_catalog.jsonb_build_object('champ', 'nom'));
  END IF;
  IF p_genre IS NULL OR pg_catalog.btrim(p_genre) NOT IN ('male', 'female') THEN
    RETURN pg_catalog.jsonb_build_object('code', 'parametre_invalide', 'params', pg_catalog.jsonb_build_object('champ', 'genre'));
  END IF;
  IF p_annee IS NULL THEN
    RETURN pg_catalog.jsonb_build_object('code', 'parametre_invalide', 'params', pg_catalog.jsonb_build_object('champ', 'annee_naissance'));
  END IF;
  IF p_niveau IS NOT NULL AND p_niveau NOT IN
       ('debut_lettres', 'lettres_avec_aide', 'lecture_lente', 'lecture_courante', 'memorisation_partielle') THEN
    RETURN pg_catalog.jsonb_build_object('code', 'parametre_invalide', 'params', pg_catalog.jsonb_build_object('champ', 'niveau'));
  END IF;
  SELECT t.* INTO v_t FROM public.profiles t WHERE t.id = v_h.primary_guardian_id;
  IF v_h.primary_guardian_id IS NULL OR NOT FOUND OR v_t.deleted_at IS NOT NULL OR v_t.role <> 'guardian'
     OR v_t.household_id IS DISTINCT FROM p_foyer THEN
    RETURN pg_catalog.jsonb_build_object('code', 'foyer_sans_titulaire', 'params', '{}'::jsonb);
  END IF;
  IF v_t.account_status NOT IN ('active', 'provisional_active') THEN
    RETURN pg_catalog.jsonb_build_object('code', 'etat_incompatible', 'params', pg_catalog.jsonb_build_object('etat', 'tuteur_non_actif'));
  END IF;
  v_age := pg_catalog.date_part('year', pg_catalog.now())::integer - p_annee;
  IF v_age < 6 OR v_age > 17 THEN
    RETURN pg_catalog.jsonb_build_object('code', 'age_hors_bornes', 'params', '{}'::jsonb);
  END IF;
  IF private.ge_comptes_nom_cle(v_prenom || ' ' || coalesce(v_nom, v_t.last_name))
     = private.ge_comptes_nom_cle(v_t.first_name || ' ' || v_t.last_name) THEN
    RETURN pg_catalog.jsonb_build_object('code', 'prenom_du_titulaire', 'params', '{}'::jsonb);
  END IF;
  IF private.dette_famille_ouverte(p_foyer) > 0 THEN
    RETURN pg_catalog.jsonb_build_object('code', 'dette_famille', 'params', '{}'::jsonb);
  END IF;
  SELECT e.id INTO v_doublon
    FROM public.profiles e
   WHERE e.household_id = p_foyer AND e.role = 'student' AND e.deleted_at IS NULL
     AND private.ge_comptes_nom_cle(e.first_name) = private.ge_comptes_nom_cle(v_prenom)
   LIMIT 1;
  IF v_doublon IS NOT NULL THEN
    RETURN pg_catalog.jsonb_build_object('code', 'doublon_probable', 'params', pg_catalog.jsonb_build_object('eleve', v_doublon));
  END IF;
  RETURN NULL;
END;
$function$;

-- K4b : un enfant a rattacher a une autre famille.
CREATE FUNCTION private.ge_comptes_verif_rattachement(p_eleve uuid, p_foyer uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_e public.profiles;
  v_sp public.student_profiles;
  v_h public.households;
  v_t public.profiles;
BEGIN
  SELECT e.* INTO v_e FROM public.profiles e WHERE e.id = p_eleve;
  IF NOT FOUND OR v_e.deleted_at IS NOT NULL THEN
    RETURN pg_catalog.jsonb_build_object('code', 'introuvable', 'params', pg_catalog.jsonb_build_object('cible', 'eleve'));
  END IF;
  SELECT s.* INTO v_sp FROM public.student_profiles s WHERE s.profile_id = p_eleve AND s.deleted_at IS NULL;
  IF v_e.role <> 'student' OR NOT FOUND OR v_sp.student_type <> 'minor' THEN
    RETURN pg_catalog.jsonb_build_object('code', 'pas_enfant', 'params', '{}'::jsonb);
  END IF;
  SELECT h.* INTO v_h FROM public.households h WHERE h.id = p_foyer AND h.deleted_at IS NULL;
  IF NOT FOUND THEN
    RETURN pg_catalog.jsonb_build_object('code', 'introuvable', 'params', pg_catalog.jsonb_build_object('cible', 'foyer'));
  END IF;
  IF v_e.household_id IS NOT DISTINCT FROM p_foyer THEN
    RETURN pg_catalog.jsonb_build_object('code', 'deja_fait', 'params', '{}'::jsonb);
  END IF;
  IF EXISTS (SELECT 1 FROM public.session_participants sp
               JOIN public.sessions s ON s.id = sp.session_id
              WHERE sp.profile_id = p_eleve AND sp.deleted_at IS NULL AND s.deleted_at IS NULL
                AND s.status IN ('preflight', 'in_progress')) THEN
    RETURN pg_catalog.jsonb_build_object('code', 'seance_en_cours', 'params', '{}'::jsonb);
  END IF;
  SELECT t.* INTO v_t FROM public.profiles t WHERE t.id = v_h.primary_guardian_id;
  IF v_h.primary_guardian_id IS NULL OR NOT FOUND OR v_t.deleted_at IS NOT NULL OR v_t.role <> 'guardian'
     OR v_t.household_id IS DISTINCT FROM p_foyer
     OR v_t.account_status NOT IN ('active', 'provisional_active') THEN
    RETURN pg_catalog.jsonb_build_object('code', 'foyer_sans_titulaire', 'params', '{}'::jsonb);
  END IF;
  IF private.dette_famille_ouverte(p_foyer) > 0 THEN
    RETURN pg_catalog.jsonb_build_object('code', 'dette_famille', 'params', '{}'::jsonb);
  END IF;
  -- Deux enfants d'une meme famille ne partagent pas une classe : sa classe active ne compte pas deja un enfant
  -- de la famille d'accueil.
  IF EXISTS (SELECT 1
               FROM public.groupe_membres m
               JOIN public.groupes g ON g.id = m.groupe_id AND g.ended_at IS NULL
               JOIN public.groupe_membres autre ON autre.groupe_id = m.groupe_id AND autre.left_at IS NULL
                                               AND autre.student_id <> p_eleve
               JOIN public.profiles pa ON pa.id = autre.student_id AND pa.household_id = p_foyer
              WHERE m.student_id = p_eleve AND m.left_at IS NULL) THEN
    RETURN pg_catalog.jsonb_build_object('code', 'fratrie_meme_classe', 'params', '{}'::jsonb);
  END IF;
  RETURN NULL;
END;
$function$;

-- K5 : mineur ou adulte.
CREATE FUNCTION private.ge_comptes_verif_type(p_eleve uuid, p_type text, p_annee integer)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_e public.profiles;
  v_sp public.student_profiles;
  v_h public.households;
  v_t public.profiles;
  v_annee_courante integer := pg_catalog.date_part('year', pg_catalog.now())::integer;
BEGIN
  IF p_type IS NULL OR p_type NOT IN ('minor', 'autonomous') THEN
    RETURN pg_catalog.jsonb_build_object('code', 'parametre_invalide', 'params', pg_catalog.jsonb_build_object('champ', 'type'));
  END IF;
  SELECT e.* INTO v_e FROM public.profiles e WHERE e.id = p_eleve;
  IF NOT FOUND OR v_e.deleted_at IS NOT NULL THEN
    RETURN pg_catalog.jsonb_build_object('code', 'introuvable', 'params', pg_catalog.jsonb_build_object('cible', 'eleve'));
  END IF;
  IF v_e.role NOT IN ('guardian', 'student') OR v_e.account_status = 'disabled' THEN
    RETURN pg_catalog.jsonb_build_object('code', 'etat_incompatible', 'params', pg_catalog.jsonb_build_object('etat', 'role'));
  END IF;
  SELECT s.* INTO v_sp FROM public.student_profiles s WHERE s.profile_id = p_eleve AND s.deleted_at IS NULL;
  IF NOT FOUND THEN
    RETURN pg_catalog.jsonb_build_object('code', 'pas_eleve', 'params', '{}'::jsonb);
  END IF;
  IF p_annee IS NOT NULL AND (p_annee < 1900 OR p_annee > v_annee_courante) THEN
    RETURN pg_catalog.jsonb_build_object('code', 'parametre_invalide', 'params', pg_catalog.jsonb_build_object('champ', 'annee_naissance'));
  END IF;
  IF p_type = 'autonomous' AND (p_annee IS NULL OR v_annee_courante - p_annee < 18) THEN
    -- Un adulte a une annee de naissance qui le prouve (age en annees civiles : 18 ans ou plus).
    RETURN pg_catalog.jsonb_build_object('code', 'parametre_invalide', 'params', pg_catalog.jsonb_build_object('champ', 'annee_naissance'));
  END IF;
  IF p_type = 'minor' AND p_annee IS NOT NULL AND (v_annee_courante - p_annee < 6 OR v_annee_courante - p_annee > 17) THEN
    RETURN pg_catalog.jsonb_build_object('code', 'parametre_invalide', 'params', pg_catalog.jsonb_build_object('champ', 'annee_naissance'));
  END IF;
  IF v_sp.student_type::text = p_type AND (p_annee IS NULL OR p_annee IS NOT DISTINCT FROM v_sp.annee_naissance) THEN
    RETURN pg_catalog.jsonb_build_object('code', 'deja_fait', 'params', '{}'::jsonb);
  END IF;
  IF p_type = 'autonomous' AND v_sp.student_type::text = 'minor' THEN
    -- Vague 1 : un mineur ne devient pas adulte ici. La vraie bascule (identite de connexion propre, titulaire,
    -- interface, appareils, messagerie) est un lot de la vague 2 ; l'ecrire a moitie creerait un compte qui n'existe pas.
    RETURN pg_catalog.jsonb_build_object('code', 'majorite_vague_2', 'params', '{}'::jsonb);
  END IF;
  IF p_type = 'minor' AND v_sp.student_type::text <> 'minor' THEN
    IF EXISTS (SELECT 1 FROM public.households h WHERE h.primary_guardian_id = p_eleve AND h.deleted_at IS NULL) THEN
      RETURN pg_catalog.jsonb_build_object('code', 'est_titulaire', 'params', '{}'::jsonb);
    END IF;
    IF v_e.role = 'guardian' THEN
      RETURN pg_catalog.jsonb_build_object('code', 'est_tuteur', 'params', '{}'::jsonb);
    END IF;
    SELECT h.* INTO v_h FROM public.households h WHERE h.id = v_e.household_id AND h.deleted_at IS NULL;
    SELECT t.* INTO v_t FROM public.profiles t WHERE t.id = v_h.primary_guardian_id;
    IF v_e.household_id IS NULL OR NOT FOUND OR v_h.primary_guardian_id IS NULL OR v_h.primary_guardian_id = p_eleve
       OR v_t.deleted_at IS NOT NULL OR v_t.role <> 'guardian'
       OR v_t.account_status NOT IN ('active', 'provisional_active') THEN
      RETURN pg_catalog.jsonb_build_object('code', 'tuteur_requis', 'params', '{}'::jsonb);
    END IF;
  END IF;
  IF v_sp.student_type::text <> p_type AND EXISTS (
       SELECT 1 FROM public.groupe_membres m
         JOIN public.groupes g ON g.id = m.groupe_id AND g.ended_at IS NULL
        WHERE m.student_id = p_eleve AND m.left_at IS NULL
          AND g.type_public <> CASE p_type WHEN 'minor' THEN 'enfant' ELSE 'adulte' END) THEN
    RETURN pg_catalog.jsonb_build_object('code', 'classe_incompatible', 'params', '{}'::jsonb);
  END IF;
  RETURN NULL;
END;
$function$;

-- L'etat voulu est deja la : deja_fait (rien n'est ecrit) si c'est la meme personne ou personne, deja_decide si une
-- autre personne a decide (CONTRAT-V1 §1.6).
CREATE FUNCTION private.ge_comptes_deja(
  p_geste text, p_ouverture jsonb, p_cible_type text, p_cible uuid, p_gestes text[], p_donnees jsonb)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_acteur uuid := (p_ouverture ->> 'acteur')::uuid;
  v_dernier uuid;
BEGIN
  SELECT j.acteur_id INTO v_dernier
    FROM private.ge_journal j
   WHERE j.cible_type = p_cible_type AND j.cible_id = p_cible AND j.geste = ANY (p_gestes) AND j.issue = 'fait'
   ORDER BY j.id DESC LIMIT 1;
  IF FOUND AND v_dernier IS DISTINCT FROM v_acteur THEN
    RETURN private.ge_refuser(p_geste, p_ouverture, 'deja_decide',
                              private.ge_dernier_decideur(p_cible_type, p_cible, p_gestes), p_cible_type, p_cible);
  END IF;
  RETURN private.ge_reponse(true, 'deja_fait', '{}'::jsonb, p_donnees);
END;
$function$;

-- Annule les pauses, les factures a venir et ferme les classes d'un compte qui n'est plus eleve ; ecrit une ligne
-- de depart. Rend les comptes ET de quoi tout defaire a la main (identifiants et statuts d'avant). Aucune ligne
-- n'est supprimee.
CREATE FUNCTION private.ge_comptes_sortir(p_profil uuid, p_foyer uuid, p_acteur uuid, p_motif text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_membres uuid[];
  v_classes integer;
  v_pauses jsonb;
  v_n_pauses integer;
  v_factures uuid[];
  v_financees integer;
  v_depart uuid;
  v_apprenants uuid[];
BEGIN
  SELECT pg_catalog.array_agg(m.id) INTO v_membres
    FROM public.groupe_membres m WHERE m.student_id = p_profil AND m.left_at IS NULL;
  v_classes := private.ge_sortir_de_classe(p_profil, 'correction_compte', p_acteur);
  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('id', x.id, 'statut', x.statut)), '[]'::jsonb)
    INTO v_pauses
    FROM public.pauses_eleve x
   WHERE x.student_id = p_profil AND x.statut IN ('demandee', 'acceptee') AND x.fin >= private.jour_academie();
  UPDATE public.pauses_eleve x
     SET statut = 'annulee'
   WHERE x.student_id = p_profil AND x.statut IN ('demandee', 'acceptee') AND x.fin >= private.jour_academie();
  GET DIAGNOSTICS v_n_pauses = ROW_COUNT;
  -- Les factures a venir, pas encore financees : annulees, jamais supprimees. Celle du mois courant et celles deja
  -- financees ne sont pas touchees (aucune regle d'argent nouvelle) : la direction les voit dans la reponse.
  WITH u AS (
    UPDATE public.factures_mensuelles f
       SET statut = 'annulee', annulee_le = pg_catalog.clock_timestamp(), annulee_par = p_acteur,
           motif_annulation = 'correction_compte'
     WHERE f.profile_id = p_profil AND f.statut = 'a_financer' AND f.mois > private.fac_mois_courant()
    RETURNING f.id)
  SELECT pg_catalog.array_agg(u.id) INTO v_factures FROM u;
  SELECT pg_catalog.count(*) INTO v_financees
    FROM public.factures_mensuelles f
   WHERE f.profile_id = p_profil AND f.statut = 'financee' AND f.mois > private.fac_mois_courant();
  INSERT INTO public.eleve_departs (eleve_id, foyer_id, nature, date_effet, motif, enregistre_par)
  VALUES (p_profil, p_foyer, 'correction_compte', private.jour_academie(), p_motif, p_acteur)
  ON CONFLICT (eleve_id) WHERE annule_le IS NULL AND reinscrit_le IS NULL DO NOTHING
  RETURNING id INTO v_depart;
  WITH u AS (
    UPDATE public.candidature_apprenants a
       SET retire_le = pg_catalog.clock_timestamp(), retire_motif = p_motif
     WHERE a.profil_eleve_id = p_profil AND a.retire_le IS NULL
    RETURNING a.id)
  SELECT pg_catalog.array_agg(u.id) INTO v_apprenants FROM u;
  RETURN pg_catalog.jsonb_build_object(
    'classesQuittees', v_classes, 'pausesAnnulees', v_n_pauses,
    'facturesAnnulees', coalesce(pg_catalog.cardinality(v_factures), 0),
    'facturesFuturesFinancees', v_financees,
    'defaire', pg_catalog.jsonb_build_object(
      'appartenances', coalesce(pg_catalog.to_jsonb(v_membres), '[]'::jsonb),
      'pauses', v_pauses,
      'factures', coalesce(pg_catalog.to_jsonb(v_factures), '[]'::jsonb),
      'depart', pg_catalog.to_jsonb(v_depart),
      'apprenants', coalesce(pg_catalog.to_jsonb(v_apprenants), '[]'::jsonb)));
END;
$function$;

-- Une correction : l'avant et l'apres, dans la table du lot.
CREATE FUNCTION private.ge_comptes_etat(p_profil uuid)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT pg_catalog.jsonb_build_object(
    'role', p.role, 'foyer', p.household_id, 'statut_compte', p.account_status,
    'prenom', p.first_name, 'nom', p.last_name, 'genre', p.gender,
    'authorization_version', p.authorization_version,
    'matricule', p.immutable_id,
    'titulaire_du_foyer', (SELECT h.primary_guardian_id FROM public.households h WHERE h.id = p.household_id),
    'usage_inscription', (SELECT h.usage_inscription FROM public.households h WHERE h.id = p.household_id),
    'profil_eleve', (SELECT pg_catalog.jsonb_build_object(
                              'type', s.student_type, 'annee_naissance', s.annee_naissance,
                              'niveau_declare', s.niveau_declare, 'retire_le', s.deleted_at)
                       FROM public.student_profiles s WHERE s.profile_id = p.id))
    FROM public.profiles p WHERE p.id = p_profil;
$function$;

-- ---------------------------------------------------------------------------
-- 4. K1 et K2 : l'adulte n'est plus eleve
-- ---------------------------------------------------------------------------
CREATE FUNCTION public.changer_eleve_en_tuteur(p_profil uuid, p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_o jsonb;
  v_acteur uuid;
  v_motif text := pg_catalog.btrim(coalesce(p_motif, ''));
  v_foyer uuid;
  v_v jsonb;
  v_avant jsonb;
  v_p public.profiles;
  v_sortie jsonb;
  v_id uuid := pg_catalog.gen_random_uuid();
  v_donnees jsonb;
BEGIN
  v_o := private.ge_ouvrir('changer_eleve_en_tuteur', p_cle, pg_catalog.jsonb_build_object('profil', p_profil), p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  v_acteur := (v_o ->> 'acteur')::uuid;

  -- Verrous : foyer, puis profil. L'etat est relu apres.
  v_foyer := private.ge_foyer_de(p_profil);
  IF v_foyer IS NOT NULL THEN PERFORM private.ge_verrouiller('foyer', v_foyer); END IF;
  PERFORM private.ge_verrouiller('eleve', p_profil);
  PERFORM 1 FROM public.profiles p WHERE p.id = p_profil FOR UPDATE;
  IF private.ge_foyer_de(p_profil) IS DISTINCT FROM v_foyer THEN
    v_foyer := private.ge_foyer_de(p_profil);
    IF v_foyer IS NOT NULL THEN PERFORM private.ge_verrouiller('foyer', v_foyer); END IF;
  END IF;

  v_v := private.ge_comptes_verif_retrait(p_profil, true);
  IF v_v IS NOT NULL THEN
    IF v_v ->> 'code' = 'deja_fait' THEN
      RETURN private.ge_comptes_deja('changer_eleve_en_tuteur', v_o, 'eleve', p_profil,
        ARRAY['changer_eleve_en_tuteur', 'retirer_profil_eleve'], pg_catalog.jsonb_build_object('profil', p_profil));
    END IF;
    RETURN private.ge_refuser('changer_eleve_en_tuteur', v_o, v_v ->> 'code', v_v -> 'params', 'eleve', p_profil);
  END IF;

  v_avant := private.ge_comptes_etat(p_profil);
  SELECT p.* INTO v_p FROM public.profiles p WHERE p.id = p_profil;
  v_donnees := private.ge_comptes_effets(p_profil);

  -- 1. Le profil d'eleve est retire, daté, jamais efface.
  UPDATE public.student_profiles s SET deleted_at = pg_catalog.clock_timestamp()
   WHERE s.profile_id = p_profil AND s.deleted_at IS NULL;

  -- 2. La famille : celle de la personne (un compte tuteur ou eleve a toujours un foyer, contrainte
  --    profiles_household_required) ; elle en devient la titulaire.
  UPDATE public.households h
     SET primary_guardian_id = p_profil, usage_inscription = 'famille'
   WHERE h.id = v_p.household_id;
  v_foyer := v_p.household_id;

  -- 3. Le compte : le role de tuteur et le foyer. Le declencheur du jeton fait monter authorization_version.
  UPDATE public.profiles p
     SET role = 'guardian', household_id = v_foyer, updated_at = pg_catalog.now()
   WHERE p.id = p_profil AND (p.role IS DISTINCT FROM 'guardian' OR p.household_id IS DISTINCT FROM v_foyer);

  -- 4. Classes, pauses, factures a venir, depart, demande.
  v_sortie := private.ge_comptes_sortir(p_profil, v_foyer, v_acteur, v_motif);
  v_donnees := pg_catalog.jsonb_build_object(
    'profil', p_profil, 'foyer', v_foyer,
    'classesQuittees', v_sortie -> 'classesQuittees', 'facturesAnnulees', v_sortie -> 'facturesAnnulees',
    'factureMoisCourant', v_donnees -> 'factureMoisCourant',
    'pausesAnnulees', v_sortie -> 'pausesAnnulees',
    'facturesFuturesFinancees', v_sortie -> 'facturesFuturesFinancees');

  INSERT INTO private.corrections_comptes (id, geste, profile_id, foyer_id, acteur_id, cle, avant, apres)
  VALUES (v_id, 'changer_eleve_en_tuteur', p_profil, v_foyer, v_acteur, p_cle,
          v_avant || pg_catalog.jsonb_build_object('annule', v_sortie -> 'defaire'), private.ge_comptes_etat(p_profil));

  PERFORM private.ge_notifier_personne(p_profil, 'compte_corrige',
    pg_catalog.jsonb_build_object('nature', 'eleve_en_tuteur'), '/tuteur', 'compte_corrige:' || v_id::text);

  RETURN private.ge_comptes_conclure('changer_eleve_en_tuteur', p_cle, v_o, v_id, p_profil, v_foyer, v_motif, v_donnees);
END;
$function$;

CREATE FUNCTION public.retirer_profil_eleve(p_profil uuid, p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_o jsonb;
  v_acteur uuid;
  v_motif text := pg_catalog.btrim(coalesce(p_motif, ''));
  v_foyer uuid;
  v_v jsonb;
  v_avant jsonb;
  v_p public.profiles;
  v_sortie jsonb;
  v_id uuid := pg_catalog.gen_random_uuid();
  v_donnees jsonb;
BEGIN
  v_o := private.ge_ouvrir('retirer_profil_eleve', p_cle, pg_catalog.jsonb_build_object('profil', p_profil), p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  v_acteur := (v_o ->> 'acteur')::uuid;

  v_foyer := private.ge_foyer_de(p_profil);
  IF v_foyer IS NOT NULL THEN PERFORM private.ge_verrouiller('foyer', v_foyer); END IF;
  PERFORM private.ge_verrouiller('eleve', p_profil);
  PERFORM 1 FROM public.profiles p WHERE p.id = p_profil FOR UPDATE;

  v_v := private.ge_comptes_verif_retrait(p_profil, false);
  IF v_v IS NOT NULL THEN
    IF v_v ->> 'code' = 'deja_fait' THEN
      RETURN private.ge_comptes_deja('retirer_profil_eleve', v_o, 'eleve', p_profil,
        ARRAY['changer_eleve_en_tuteur', 'retirer_profil_eleve'], pg_catalog.jsonb_build_object('profil', p_profil));
    END IF;
    RETURN private.ge_refuser('retirer_profil_eleve', v_o, v_v ->> 'code', v_v -> 'params', 'eleve', p_profil);
  END IF;

  v_avant := private.ge_comptes_etat(p_profil);
  SELECT p.* INTO v_p FROM public.profiles p WHERE p.id = p_profil;
  v_donnees := private.ge_comptes_effets(p_profil);

  UPDATE public.student_profiles s SET deleted_at = pg_catalog.clock_timestamp()
   WHERE s.profile_id = p_profil AND s.deleted_at IS NULL;

  -- Un compte adulte sans profil d'eleve et sans foyer propre n'a pas d'autre role possible que tuteur.
  IF v_p.role = 'student' THEN
    UPDATE public.profiles p SET role = 'guardian', updated_at = pg_catalog.now() WHERE p.id = p_profil;
  END IF;

  v_sortie := private.ge_comptes_sortir(p_profil, v_foyer, v_acteur, v_motif);
  v_donnees := pg_catalog.jsonb_build_object(
    'profil', p_profil, 'foyer', v_foyer,
    'classesQuittees', v_sortie -> 'classesQuittees', 'facturesAnnulees', v_sortie -> 'facturesAnnulees',
    'factureMoisCourant', v_donnees -> 'factureMoisCourant',
    'pausesAnnulees', v_sortie -> 'pausesAnnulees',
    'facturesFuturesFinancees', v_sortie -> 'facturesFuturesFinancees');

  INSERT INTO private.corrections_comptes (id, geste, profile_id, foyer_id, acteur_id, cle, avant, apres)
  VALUES (v_id, 'retirer_profil_eleve', p_profil, v_foyer, v_acteur, p_cle,
          v_avant || pg_catalog.jsonb_build_object('annule', v_sortie -> 'defaire'), private.ge_comptes_etat(p_profil));

  PERFORM private.ge_notifier_personne(p_profil, 'compte_corrige',
    pg_catalog.jsonb_build_object('nature', 'profil_eleve_retire'), '/tuteur', 'compte_corrige:' || v_id::text);

  RETURN private.ge_comptes_conclure('retirer_profil_eleve', p_cle, v_o, v_id, p_profil, v_foyer, v_motif, v_donnees);
END;
$function$;

CREATE FUNCTION public.retablir_profil_eleve(p_profil uuid, p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_o jsonb;
  v_acteur uuid;
  v_motif text := pg_catalog.btrim(coalesce(p_motif, ''));
  v_foyer uuid;
  v_v jsonb;
  v_avant jsonb;
  v_annule jsonb;
  v_id uuid := pg_catalog.gen_random_uuid();
BEGIN
  v_o := private.ge_ouvrir('retablir_profil_eleve', p_cle, pg_catalog.jsonb_build_object('profil', p_profil), p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  v_acteur := (v_o ->> 'acteur')::uuid;

  v_foyer := private.ge_foyer_de(p_profil);
  IF v_foyer IS NOT NULL THEN PERFORM private.ge_verrouiller('foyer', v_foyer); END IF;
  PERFORM private.ge_verrouiller('eleve', p_profil);
  PERFORM 1 FROM public.profiles p WHERE p.id = p_profil FOR UPDATE;

  v_v := private.ge_comptes_verif_retablir(p_profil);
  IF v_v IS NOT NULL THEN
    IF v_v ->> 'code' = 'deja_fait' THEN
      RETURN private.ge_comptes_deja('retablir_profil_eleve', v_o, 'eleve', p_profil,
        ARRAY['retablir_profil_eleve'], pg_catalog.jsonb_build_object('profil', p_profil));
    END IF;
    RETURN private.ge_refuser('retablir_profil_eleve', v_o, v_v ->> 'code', v_v -> 'params', 'eleve', p_profil);
  END IF;

  v_avant := private.ge_comptes_etat(p_profil);
  UPDATE public.student_profiles s SET deleted_at = NULL WHERE s.profile_id = p_profil AND s.deleted_at IS NOT NULL;
  -- Ce que la derniere correction de retrait avait ecrit (private.corrections_comptes.avant.annule) : seulement
  -- ces lignes sont rouvertes, jamais celles retirees par un autre geste. Leur motif reste lu.
  SELECT c.avant -> 'annule' INTO v_annule
    FROM private.corrections_comptes c
   WHERE c.profile_id = p_profil AND c.geste IN ('changer_eleve_en_tuteur', 'retirer_profil_eleve')
   ORDER BY c.cree_le DESC LIMIT 1;
  -- Le depart de correction est annule (la personne reparait dans les listes) ; les classes quittees et les
  -- factures annulees ne reviennent pas toutes seules : ce sont les gestes ordinaires de la direction.
  UPDATE public.eleve_departs d
     SET annule_le = pg_catalog.clock_timestamp(), annule_par = v_acteur, annule_motif = v_motif
   WHERE d.eleve_id = p_profil AND d.nature = 'correction_compte' AND d.annule_le IS NULL AND d.reinscrit_le IS NULL
     AND (v_annule ->> 'depart') IS NOT NULL AND d.id = (v_annule ->> 'depart')::uuid;
  UPDATE public.candidature_apprenants a SET retire_le = NULL
   WHERE a.profil_eleve_id = p_profil AND a.retire_le IS NOT NULL
     AND a.id IN (SELECT pg_catalog.jsonb_array_elements_text(coalesce(v_annule -> 'apprenants', '[]'::jsonb))::uuid);

  INSERT INTO private.corrections_comptes (id, geste, profile_id, foyer_id, acteur_id, cle, avant, apres)
  VALUES (v_id, 'retablir_profil_eleve', p_profil, v_foyer, v_acteur, p_cle, v_avant, private.ge_comptes_etat(p_profil));

  PERFORM private.ge_notifier_personne(p_profil, 'compte_corrige',
    pg_catalog.jsonb_build_object('nature', 'profil_eleve_retabli'), '/tuteur', 'compte_corrige:' || v_id::text);

  RETURN private.ge_comptes_conclure('retablir_profil_eleve', p_cle, v_o, v_id, p_profil, v_foyer, v_motif,
                                     pg_catalog.jsonb_build_object('profil', p_profil));
END;
$function$;

-- Conclusion commune : le journal du socle, puis la reference du journal dans la table du lot.
CREATE FUNCTION private.ge_comptes_conclure(
  p_geste text, p_cle uuid, p_ouverture jsonb, p_correction uuid, p_cible uuid, p_foyer uuid, p_motif text,
  p_donnees jsonb)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_r jsonb;
  v_cible_type text := CASE WHEN p_geste = 'ajouter_enfant_famille' THEN 'foyer' ELSE 'eleve' END;
BEGIN
  v_r := private.ge_conclure(p_geste, p_cle, p_ouverture, 'fait', '{}'::jsonb, p_donnees, v_cible_type, p_cible,
                             p_foyer, p_motif, pg_catalog.jsonb_build_object('correction', p_correction));
  UPDATE private.corrections_comptes c
     SET journal_id = (SELECT j.id FROM private.ge_journal j
                        WHERE j.geste = p_geste AND j.cible_id = p_cible AND j.issue = 'fait'
                          AND j.acteur_id = (p_ouverture ->> 'acteur')::uuid
                        ORDER BY j.id DESC LIMIT 1)
   WHERE c.id = p_correction;
  RETURN v_r;
END;
$function$;

-- ---------------------------------------------------------------------------
-- 5. K3 : corriger l'identite
-- ---------------------------------------------------------------------------
CREATE FUNCTION public.corriger_identite(
  p_profil uuid, p_prenom text, p_nom text, p_genre text, p_annee_naissance integer, p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_o jsonb;
  v_acteur uuid;
  v_motif text := pg_catalog.btrim(coalesce(p_motif, ''));
  v_foyer uuid;
  v_v jsonb;
  v_avant jsonb;
  v_p public.profiles;
  v_sp public.student_profiles;
  v_prenom text := nullif(pg_catalog.btrim(coalesce(p_prenom, '')), '');
  v_nom text := nullif(pg_catalog.btrim(coalesce(p_nom, '')), '');
  v_genre text := nullif(pg_catalog.btrim(coalesce(p_genre, '')), '');
  v_champs text[] := ARRAY[]::text[];
  v_id uuid := pg_catalog.gen_random_uuid();
  v_nouveau_nom text;
BEGIN
  v_o := private.ge_ouvrir('corriger_identite', p_cle,
    pg_catalog.jsonb_build_object('profil', p_profil, 'prenom', v_prenom, 'nom', v_nom, 'genre', v_genre,
                                  'annee', p_annee_naissance), p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  v_acteur := (v_o ->> 'acteur')::uuid;

  v_foyer := private.ge_foyer_de(p_profil);
  IF v_foyer IS NOT NULL THEN PERFORM private.ge_verrouiller('foyer', v_foyer); END IF;
  PERFORM private.ge_verrouiller('eleve', p_profil);
  PERFORM 1 FROM public.profiles p WHERE p.id = p_profil FOR UPDATE;

  v_v := private.ge_comptes_verif_identite(p_profil, p_prenom, p_nom, p_genre, p_annee_naissance);
  IF v_v IS NOT NULL THEN
    RETURN private.ge_refuser('corriger_identite', v_o, v_v ->> 'code', v_v -> 'params', 'eleve', p_profil);
  END IF;

  v_avant := private.ge_comptes_etat(p_profil);
  SELECT p.* INTO v_p FROM public.profiles p WHERE p.id = p_profil;
  SELECT s.* INTO v_sp FROM public.student_profiles s WHERE s.profile_id = p_profil AND s.deleted_at IS NULL;

  IF v_prenom IS NOT NULL AND v_prenom IS DISTINCT FROM v_p.first_name THEN v_champs := pg_catalog.array_append(v_champs, 'prenom'::text); END IF;
  IF v_nom IS NOT NULL AND v_nom IS DISTINCT FROM v_p.last_name THEN v_champs := pg_catalog.array_append(v_champs, 'nom'::text); END IF;
  IF v_genre IS NOT NULL AND v_genre IS DISTINCT FROM v_p.gender::text THEN v_champs := pg_catalog.array_append(v_champs, 'genre'::text); END IF;
  IF p_annee_naissance IS NOT NULL AND p_annee_naissance IS DISTINCT FROM v_sp.annee_naissance THEN
    v_champs := pg_catalog.array_append(v_champs, 'annee_naissance'::text);
  END IF;

  -- Le profil d'abord : les lignes de la demande lisent le genre du compte (declencheur existant).
  UPDATE public.profiles p
     SET first_name = coalesce(v_prenom, p.first_name),
         last_name = coalesce(v_nom, p.last_name),
         gender = coalesce(v_genre::public.gender, p.gender),
         updated_at = pg_catalog.now()
   WHERE p.id = p_profil;
  IF 'annee_naissance' = ANY (v_champs) THEN
    UPDATE public.student_profiles s SET annee_naissance = p_annee_naissance::smallint
     WHERE s.profile_id = p_profil AND s.deleted_at IS NULL;
  END IF;

  -- Les noms et le genre derives de la demande : la recherche et les listes les lisent.
  IF 'prenom' = ANY (v_champs) OR 'nom' = ANY (v_champs) THEN
    v_nouveau_nom := pg_catalog.btrim(coalesce(v_prenom, v_p.first_name) || ' ' || coalesce(v_nom, v_p.last_name));
    UPDATE public.candidatures c SET nom_complet = v_nouveau_nom
     WHERE c.profile_id = p_profil AND c.type_code IN ('famille', 'eleve_adulte');
  END IF;
  IF 'prenom' = ANY (v_champs) THEN
    UPDATE public.candidature_apprenants a SET prenom = v_prenom WHERE a.profil_eleve_id = p_profil;
  END IF;
  IF 'genre' = ANY (v_champs) THEN
    UPDATE public.candidature_apprenants a SET genre = v_genre::public.gender WHERE a.profil_eleve_id = p_profil;
    UPDATE public.candidatures c SET genre = v_genre::public.gender
     WHERE c.profile_id = p_profil AND c.type_code IN ('famille', 'eleve_adulte');
    -- Le compte d'identite d'un enfant porte aussi son genre.
    UPDATE auth.users u
       SET raw_app_meta_data = pg_catalog.jsonb_set(coalesce(u.raw_app_meta_data, '{}'::jsonb), '{gender}',
                                                    pg_catalog.to_jsonb(v_genre))
     WHERE u.id = p_profil AND coalesce(u.raw_app_meta_data, '{}'::jsonb) ? 'child_of';
  END IF;
  IF 'annee_naissance' = ANY (v_champs) THEN
    -- L'age declare a la demande suit l'annee, dans les bornes de la demande (6 a 17 ans, enfants seulement).
    UPDATE public.candidature_apprenants a
       SET age = (pg_catalog.date_part('year', pg_catalog.now())::integer - p_annee_naissance)::smallint
     WHERE a.profil_eleve_id = p_profil AND NOT a.est_titulaire
       AND pg_catalog.date_part('year', pg_catalog.now())::integer - p_annee_naissance BETWEEN 6 AND 17;
  END IF;

  INSERT INTO private.corrections_comptes (id, geste, profile_id, foyer_id, acteur_id, cle, avant, apres)
  VALUES (v_id, 'corriger_identite', p_profil, v_foyer, v_acteur, p_cle, v_avant, private.ge_comptes_etat(p_profil));

  IF v_p.role = 'guardian' THEN
    PERFORM private.ge_notifier_personne(p_profil, 'compte_corrige',
      pg_catalog.jsonb_build_object('nature', 'identite'), '/tuteur', 'compte_corrige:' || v_id::text);
  ELSE
    PERFORM private.ge_notifier_famille(p_profil, 'compte_corrige',
      pg_catalog.jsonb_build_object('nature', 'identite', 'prenom', coalesce(v_prenom, v_p.first_name)),
      '/tuteur', 'compte_corrige:' || v_id::text);
  END IF;

  RETURN private.ge_comptes_conclure('corriger_identite', p_cle, v_o, v_id, p_profil, v_foyer, v_motif,
    pg_catalog.jsonb_build_object('profil', p_profil, 'champsChanges', pg_catalog.to_jsonb(v_champs)));
END;
$function$;

-- ---------------------------------------------------------------------------
-- 6. K4 : les enfants d'une famille
-- ---------------------------------------------------------------------------
CREATE FUNCTION public.ajouter_enfant_famille(
  p_foyer uuid, p_prenom text, p_nom text, p_genre text, p_annee_naissance integer, p_niveau text,
  p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_o jsonb;
  v_acteur uuid;
  v_motif text := pg_catalog.btrim(coalesce(p_motif, ''));
  v_v jsonb;
  v_titulaire uuid;
  v_t public.profiles;
  v_prenom text := nullif(pg_catalog.btrim(coalesce(p_prenom, '')), '');
  v_nom text := nullif(pg_catalog.btrim(coalesce(p_nom, '')), '');
  v_genre text := nullif(pg_catalog.btrim(coalesce(p_genre, '')), '');
  v_eleve uuid;
  v_sauv jsonb;
  v_erreur text;
  v_code text;
  v_id uuid := pg_catalog.gen_random_uuid();
  v_matricule text;
BEGIN
  v_o := private.ge_ouvrir('ajouter_enfant_famille', p_cle,
    pg_catalog.jsonb_build_object('foyer', p_foyer, 'prenom', v_prenom, 'nom', v_nom, 'genre', v_genre,
                                  'annee', p_annee_naissance, 'niveau', p_niveau), p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  v_acteur := (v_o ->> 'acteur')::uuid;

  IF p_foyer IS NOT NULL THEN PERFORM private.ge_verrouiller('foyer', p_foyer); END IF;
  v_v := private.ge_comptes_verif_ajout(p_foyer, p_prenom, p_nom, p_genre, p_annee_naissance, p_niveau);
  IF v_v IS NOT NULL THEN
    RETURN private.ge_refuser('ajouter_enfant_famille', v_o, v_v ->> 'code', v_v -> 'params', 'foyer', p_foyer);
  END IF;

  SELECT t.* INTO v_t FROM public.profiles t
   WHERE t.id = (SELECT h.primary_guardian_id FROM public.households h WHERE h.id = p_foyer);
  v_titulaire := v_t.id;

  -- Le compte d'identite, puis la fiche par la fonction existante, au nom du titulaire (ses regles s'appliquent
  -- sans copie). Un refus de la fonction est rendu en code nomme ; rien n'est alors cree.
  v_sauv := private.ge_endosser(v_titulaire);
  BEGIN
    v_eleve := private.admission_compte_enfant(v_titulaire, v_genre);
    PERFORM public.creer_profil_enfant(v_eleve, v_titulaire, v_prenom, coalesce(v_nom, v_t.last_name),
      (pg_catalog.date_part('year', pg_catalog.now())::integer - p_annee_naissance), NULL::text, NULL::text);
  EXCEPTION WHEN OTHERS THEN
    v_erreur := SQLERRM;
    v_eleve := NULL;
  END;
  PERFORM private.ge_rendre(v_sauv);
  IF v_eleve IS NULL THEN
    v_code := CASE
      WHEN v_erreur LIKE 'DETTE_FAMILLE%' THEN 'dette_famille'
      WHEN v_erreur LIKE 'profil du titulaire%' THEN 'prenom_du_titulaire'
      WHEN v_erreur LIKE 'age%' OR v_erreur LIKE '%ge minimum%' THEN 'age_hors_bornes'
      ELSE NULL END;
    -- Le message de la fonction existante va au journal (jamais a l'ecran) ; l'ecran recoit un code nomme.
    INSERT INTO private.ge_journal (geste, acteur_id, cible_type, cible_id, foyer_id, issue, code, details)
    VALUES ('ajouter_enfant_famille', v_acteur, 'foyer', p_foyer, p_foyer, 'refuse',
            coalesce(v_code, 'creation_refusee'), pg_catalog.jsonb_build_object('erreur', v_erreur));
    IF v_code IS NULL THEN
      RETURN private.ge_reponse(false, 'etat_incompatible', pg_catalog.jsonb_build_object('etat', 'creation_refusee'), '{}'::jsonb);
    END IF;
    RETURN private.ge_reponse(false, v_code, '{}'::jsonb, '{}'::jsonb);
  END IF;

  UPDATE public.student_profiles s
     SET annee_naissance = p_annee_naissance::smallint,
         niveau_declare = coalesce(p_niveau, s.niveau_declare)
   WHERE s.profile_id = v_eleve;
  SELECT p.immutable_id INTO v_matricule FROM public.profiles p WHERE p.id = v_eleve;

  INSERT INTO private.corrections_comptes (id, geste, profile_id, foyer_id, acteur_id, cle, avant, apres)
  VALUES (v_id, 'ajouter_enfant_famille', v_eleve, p_foyer, v_acteur, p_cle, '{}'::jsonb, private.ge_comptes_etat(v_eleve));

  PERFORM private.ge_notifier_famille(v_eleve, 'enfant_ajoute',
    pg_catalog.jsonb_build_object('prenom', v_prenom), '/tuteur', 'enfant_ajoute:' || v_id::text);

  RETURN private.ge_comptes_conclure('ajouter_enfant_famille', p_cle, v_o, v_id, p_foyer, p_foyer, v_motif,
    pg_catalog.jsonb_build_object('eleve', v_eleve, 'matricule', v_matricule, 'foyer', p_foyer));
END;
$function$;

CREATE FUNCTION public.rattacher_enfant_famille(p_eleve uuid, p_foyer uuid, p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_o jsonb;
  v_acteur uuid;
  v_motif text := pg_catalog.btrim(coalesce(p_motif, ''));
  v_ancien uuid;
  v_v jsonb;
  v_avant jsonb;
  v_e public.profiles;
  v_titulaire uuid;
  v_factures integer;
  v_id uuid := pg_catalog.gen_random_uuid();
  v_lien uuid;
  v_ancien_titulaire uuid;
  v_effets jsonb;
  v_annulees uuid[];
  v_appareils integer;
BEGIN
  v_o := private.ge_ouvrir('rattacher_enfant_famille', p_cle,
    pg_catalog.jsonb_build_object('eleve', p_eleve, 'foyer', p_foyer), p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  v_acteur := (v_o ->> 'acteur')::uuid;

  -- Verrous : les deux foyers par identifiant croissant, puis l'enfant.
  v_ancien := private.ge_foyer_de(p_eleve);
  IF v_ancien IS NOT NULL AND p_foyer IS NOT NULL THEN
    PERFORM private.ge_verrouiller('foyer', least(v_ancien, p_foyer));
    IF v_ancien <> p_foyer THEN PERFORM private.ge_verrouiller('foyer', greatest(v_ancien, p_foyer)); END IF;
  ELSIF p_foyer IS NOT NULL THEN
    PERFORM private.ge_verrouiller('foyer', p_foyer);
  ELSIF v_ancien IS NOT NULL THEN
    PERFORM private.ge_verrouiller('foyer', v_ancien);
  END IF;
  PERFORM private.ge_verrouiller('eleve', p_eleve);
  PERFORM 1 FROM public.profiles p WHERE p.id = p_eleve FOR UPDATE;

  v_v := private.ge_comptes_verif_rattachement(p_eleve, p_foyer);
  IF v_v IS NOT NULL THEN
    IF v_v ->> 'code' = 'deja_fait' THEN
      RETURN private.ge_comptes_deja('rattacher_enfant_famille', v_o, 'eleve', p_eleve,
        ARRAY['rattacher_enfant_famille'],
        pg_catalog.jsonb_build_object('eleve', p_eleve, 'ancienFoyer', p_foyer, 'foyer', p_foyer));
    END IF;
    RETURN private.ge_refuser('rattacher_enfant_famille', v_o, v_v ->> 'code', v_v -> 'params', 'eleve', p_eleve);
  END IF;

  v_avant := private.ge_comptes_etat(p_eleve);
  v_effets := private.ge_comptes_effets(p_eleve);
  SELECT e.* INTO v_e FROM public.profiles e WHERE e.id = p_eleve;
  v_ancien := v_e.household_id;
  SELECT h.primary_guardian_id INTO v_titulaire FROM public.households h WHERE h.id = p_foyer;

  -- 1. Le foyer du profil : le declencheur du jeton fait monter authorization_version (le jeton de l'enfant change).
  UPDATE public.profiles p SET household_id = p_foyer, updated_at = pg_catalog.now() WHERE p.id = p_eleve;
  -- 2. Le compte d'identite de l'enfant est emis par son tuteur : il suit.
  UPDATE auth.users u
     SET raw_app_meta_data = pg_catalog.jsonb_set(coalesce(u.raw_app_meta_data, '{}'::jsonb), '{child_of}',
                                                  pg_catalog.to_jsonb(v_titulaire::text))
   WHERE u.id = p_eleve AND coalesce(u.raw_app_meta_data, '{}'::jsonb) ? 'child_of';
  -- 3. Les factures a venir, pas encore financees, sont annulees : elles sont figees a leur foyer et seront
  --    emises de nouveau, au foyer d'accueil, a la prochaine emission. Celle du mois courant ne bouge pas.
  WITH u AS (
    UPDATE public.factures_mensuelles f
       SET statut = 'annulee', annulee_le = pg_catalog.clock_timestamp(), annulee_par = v_acteur,
           motif_annulation = 'correction_compte'
     WHERE f.profile_id = p_eleve AND f.statut = 'a_financer' AND f.mois > private.fac_mois_courant()
    RETURNING f.id)
  SELECT pg_catalog.array_agg(u.id) INTO v_annulees FROM u;
  v_factures := coalesce(pg_catalog.cardinality(v_annulees), 0);
  -- Les appareils appaires de l'enfant (la tablette de l'ancienne famille) ne rouvrent plus sa session : revoques
  -- (mise a jour, rien n'est supprime) ; la nouvelle famille en appaire un autre.
  UPDATE public.devices d SET revoked_at = pg_catalog.now(), token_hash = NULL
   WHERE d.profile_id = p_eleve AND d.revoked_at IS NULL AND d.deleted_at IS NULL;
  GET DIAGNOSTICS v_appareils = ROW_COUNT;
  -- 4. Les notifications non lues de l'enfant suivent sa famille.
  UPDATE public.notifications n SET foyer_id = p_foyer
   WHERE n.destinataire = p_eleve AND n.foyer_id IS NOT DISTINCT FROM v_ancien AND n.lu_le IS NULL;
  -- 5. La ligne de la demande de la famille d'accueil, quand un seul apprenant non lie porte ce prenom.
  SELECT pg_catalog.min(a.id::text)::uuid INTO v_lien
    FROM public.candidature_apprenants a
    JOIN public.candidatures c ON c.id = a.candidature_id
   WHERE c.profile_id = v_titulaire AND c.type_code IN ('famille', 'eleve_adulte')
     AND a.profil_eleve_id IS NULL AND NOT a.est_titulaire
     AND private.ge_comptes_nom_cle(a.prenom) = private.ge_comptes_nom_cle(v_e.first_name)
  HAVING pg_catalog.count(*) = 1;
  IF v_lien IS NOT NULL THEN
    UPDATE public.candidature_apprenants a SET profil_eleve_id = p_eleve WHERE a.id = v_lien;
  END IF;

  INSERT INTO private.corrections_comptes (id, geste, profile_id, foyer_id, acteur_id, cle, avant, apres)
  VALUES (v_id, 'rattacher_enfant_famille', p_eleve, p_foyer, v_acteur, p_cle,
          v_avant || pg_catalog.jsonb_build_object('annule', pg_catalog.jsonb_build_object(
            'factures', coalesce(pg_catalog.to_jsonb(v_annulees), '[]'::jsonb), 'appareils_revoques', v_appareils,
            'ancien_foyer', v_ancien)),
          private.ge_comptes_etat(p_eleve));

  -- Les tuteurs des deux foyers sont prevenus ; jamais un mineur.
  PERFORM private.ge_notifier_famille(p_eleve, 'compte_corrige',
    pg_catalog.jsonb_build_object('nature', 'famille', 'prenom', v_e.first_name), '/tuteur',
    'compte_corrige:' || v_id::text);
  -- La direction voit qu'un enfant a ete deplace.
  PERFORM private.ge_notifier_responsables('compte_corrige', p_foyer,
    pg_catalog.jsonb_build_object('nature', 'famille', 'prenom', v_e.first_name), '/admin/eleves/' || p_eleve::text,
    'compte_corrige_direction:' || v_id::text);
  IF v_ancien IS NOT NULL THEN
    FOR v_ancien_titulaire IN
      SELECT t.id FROM public.profiles t
       WHERE t.household_id = v_ancien AND t.role = 'guardian' AND t.deleted_at IS NULL
         AND t.account_status IN ('active', 'provisional_active')
    LOOP
      PERFORM private.ge_notifier_personne(v_ancien_titulaire, 'compte_corrige',
        pg_catalog.jsonb_build_object('nature', 'famille', 'prenom', v_e.first_name), '/tuteur',
        'compte_corrige:' || v_id::text);
    END LOOP;
  END IF;

  RETURN private.ge_comptes_conclure('rattacher_enfant_famille', p_cle, v_o, v_id, p_eleve, p_foyer, v_motif,
    pg_catalog.jsonb_build_object('eleve', p_eleve, 'ancienFoyer', v_ancien, 'foyer', p_foyer,
                                  'facturesAnnulees', v_factures, 'appareilsRevoques', v_appareils,
                                  'apprenantLie', v_lien IS NOT NULL,
                                  'factureMoisCourant', v_effets -> 'factureMoisCourant',
                                  'facturesFuturesFinancees', v_effets -> 'facturesFuturesFinancees'));
END;
$function$;

-- ---------------------------------------------------------------------------
-- 7. K5 : mineur ou adulte
-- ---------------------------------------------------------------------------
CREATE FUNCTION public.changer_type_eleve(
  p_eleve uuid, p_type text, p_annee_naissance integer, p_preuve text, p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_o jsonb;
  v_acteur uuid;
  v_motif text := pg_catalog.btrim(coalesce(p_motif, ''));
  v_preuve text := pg_catalog.btrim(coalesce(p_preuve, ''));
  v_foyer uuid;
  v_v jsonb;
  v_avant jsonb;
  v_e public.profiles;
  v_id uuid := pg_catalog.gen_random_uuid();
BEGIN
  v_o := private.ge_ouvrir('changer_type_eleve', p_cle,
    pg_catalog.jsonb_build_object('eleve', p_eleve, 'type', p_type, 'annee', p_annee_naissance, 'preuve', v_preuve),
    p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  v_acteur := (v_o ->> 'acteur')::uuid;

  IF pg_catalog.length(v_preuve) NOT BETWEEN 3 AND 500 THEN
    RETURN private.ge_refuser('changer_type_eleve', v_o, 'parametre_invalide',
                              pg_catalog.jsonb_build_object('champ', 'preuve'), 'eleve', p_eleve);
  END IF;

  v_foyer := private.ge_foyer_de(p_eleve);
  IF v_foyer IS NOT NULL THEN PERFORM private.ge_verrouiller('foyer', v_foyer); END IF;
  PERFORM private.ge_verrouiller('eleve', p_eleve);
  PERFORM 1 FROM public.profiles p WHERE p.id = p_eleve FOR UPDATE;

  v_v := private.ge_comptes_verif_type(p_eleve, p_type, p_annee_naissance);
  IF v_v IS NOT NULL THEN
    IF v_v ->> 'code' = 'deja_fait' THEN
      RETURN private.ge_comptes_deja('changer_type_eleve', v_o, 'eleve', p_eleve,
        ARRAY['changer_type_eleve'],
        pg_catalog.jsonb_build_object('eleve', p_eleve, 'type', p_type, 'effetPrix', 'prochaine_facture'));
    END IF;
    RETURN private.ge_refuser('changer_type_eleve', v_o, v_v ->> 'code', v_v -> 'params', 'eleve', p_eleve);
  END IF;

  v_avant := private.ge_comptes_etat(p_eleve);
  SELECT e.* INTO v_e FROM public.profiles e WHERE e.id = p_eleve;
  UPDATE public.student_profiles s
     SET student_type = p_type::public.student_type,
         annee_naissance = coalesce(p_annee_naissance::smallint, s.annee_naissance)
   WHERE s.profile_id = p_eleve AND s.deleted_at IS NULL;

  INSERT INTO private.corrections_comptes (id, geste, profile_id, foyer_id, acteur_id, cle, avant, apres, preuve)
  VALUES (v_id, 'changer_type_eleve', p_eleve, v_foyer, v_acteur, p_cle, v_avant, private.ge_comptes_etat(p_eleve),
          v_preuve);

  IF v_e.role = 'guardian' THEN
    PERFORM private.ge_notifier_personne(p_eleve, 'compte_corrige',
      pg_catalog.jsonb_build_object('nature', 'type'), '/tuteur', 'compte_corrige:' || v_id::text);
  ELSE
    PERFORM private.ge_notifier_famille(p_eleve, 'compte_corrige',
      pg_catalog.jsonb_build_object('nature', 'type', 'prenom', v_e.first_name), '/tuteur',
      'compte_corrige:' || v_id::text);
  END IF;

  PERFORM private.ge_notifier_responsables('compte_corrige', v_foyer,
    pg_catalog.jsonb_build_object('nature', 'type', 'prenom', v_e.first_name), '/admin/eleves/' || p_eleve::text,
    'compte_corrige_direction:' || v_id::text);

  RETURN private.ge_comptes_conclure('changer_type_eleve', p_cle, v_o, v_id, p_eleve, v_foyer, v_motif,
    pg_catalog.jsonb_build_object('eleve', p_eleve, 'type', p_type, 'effetPrix', 'prochaine_facture'));
END;
$function$;

-- ---------------------------------------------------------------------------
-- 8. La lecture : ce que le geste ferait
-- ---------------------------------------------------------------------------
CREATE FUNCTION public.apercu_correction(p_geste text, p_profil uuid, p_parametres jsonb DEFAULT '{}'::jsonb)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_v jsonb;
  v_par jsonb := coalesce(p_parametres, '{}'::jsonb);
  v_effets jsonb := '{}'::jsonb;
BEGIN
  PERFORM private.exiger_capacite('comptes.corriger');
  CASE p_geste
    WHEN 'changer_eleve_en_tuteur' THEN
      v_v := private.ge_comptes_verif_retrait(p_profil, true);
      v_effets := private.ge_comptes_effets(p_profil);
    WHEN 'retirer_profil_eleve' THEN
      v_v := private.ge_comptes_verif_retrait(p_profil, false);
      v_effets := private.ge_comptes_effets(p_profil);
    WHEN 'retablir_profil_eleve' THEN
      v_v := private.ge_comptes_verif_retablir(p_profil);
    WHEN 'corriger_identite' THEN
      v_v := private.ge_comptes_verif_identite(p_profil, v_par ->> 'prenom', v_par ->> 'nom', v_par ->> 'genre',
                                               nullif(v_par ->> 'annee_naissance', '')::integer);
    WHEN 'ajouter_enfant_famille' THEN
      v_v := private.ge_comptes_verif_ajout(p_profil, v_par ->> 'prenom', v_par ->> 'nom', v_par ->> 'genre',
                                            nullif(v_par ->> 'annee_naissance', '')::integer, v_par ->> 'niveau');
    WHEN 'rattacher_enfant_famille' THEN
      v_v := private.ge_comptes_verif_rattachement(p_profil, nullif(v_par ->> 'foyer', '')::uuid);
      v_effets := pg_catalog.jsonb_build_object(
        'facturesAnnulees', (private.ge_comptes_effets(p_profil) -> 'facturesAnnulees'),
        'factureMoisCourant', (private.ge_comptes_effets(p_profil) -> 'factureMoisCourant'),
        'facturesFuturesFinancees', (private.ge_comptes_effets(p_profil) -> 'facturesFuturesFinancees'));
    WHEN 'changer_type_eleve' THEN
      v_v := private.ge_comptes_verif_type(p_profil, v_par ->> 'type', nullif(v_par ->> 'annee_naissance', '')::integer);
    ELSE
      RETURN pg_catalog.jsonb_build_object('geste', p_geste, 'profil', p_profil, 'possible', false,
        'blocage', pg_catalog.jsonb_build_object('code', 'parametre_invalide',
                                                 'params', pg_catalog.jsonb_build_object('champ', 'geste')),
        'effets', '{}'::jsonb);
  END CASE;
  RETURN pg_catalog.jsonb_build_object(
    'geste', p_geste, 'profil', p_profil,
    'possible', v_v IS NULL,
    'blocage', coalesce(v_v, 'null'::jsonb),
    'effets', v_effets);
END;
$function$;

-- ---------------------------------------------------------------------------
-- 9. Proprietaire, droits, commentaires
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_f pg_catalog.regprocedure;
  v_role text;
BEGIN
  -- Aides privees : aucun droit pour aucun role de l'API.
  FOREACH v_f IN ARRAY ARRAY[
    'private.ge_comptes_nom_cle(text)'::pg_catalog.regprocedure,
    'private.ge_comptes_effets(uuid)'::pg_catalog.regprocedure,
    'private.ge_comptes_verif_retrait(uuid,boolean)'::pg_catalog.regprocedure,
    'private.ge_comptes_verif_retablir(uuid)'::pg_catalog.regprocedure,
    'private.ge_comptes_verif_identite(uuid,text,text,text,integer)'::pg_catalog.regprocedure,
    'private.ge_comptes_verif_ajout(uuid,text,text,text,integer,text)'::pg_catalog.regprocedure,
    'private.ge_comptes_verif_rattachement(uuid,uuid)'::pg_catalog.regprocedure,
    'private.ge_comptes_verif_type(uuid,text,integer)'::pg_catalog.regprocedure,
    'private.ge_comptes_deja(text,jsonb,text,uuid,text[],jsonb)'::pg_catalog.regprocedure,
    'private.ge_comptes_sortir(uuid,uuid,uuid,text)'::pg_catalog.regprocedure,
    'private.ge_comptes_etat(uuid)'::pg_catalog.regprocedure,
    'private.ge_comptes_conclure(text,uuid,jsonb,uuid,uuid,uuid,text,jsonb)'::pg_catalog.regprocedure
  ] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC', v_f);
    FOREACH v_role IN ARRAY ARRAY['anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
      IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
        EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM %I', v_f, v_role);
      END IF;
    END LOOP;
  END LOOP;

  -- Gestes et lecture : authenticated seulement.
  FOREACH v_f IN ARRAY ARRAY[
    'public.changer_eleve_en_tuteur(uuid,text,uuid)'::pg_catalog.regprocedure,
    'public.retirer_profil_eleve(uuid,text,uuid)'::pg_catalog.regprocedure,
    'public.retablir_profil_eleve(uuid,text,uuid)'::pg_catalog.regprocedure,
    'public.corriger_identite(uuid,text,text,text,integer,text,uuid)'::pg_catalog.regprocedure,
    'public.ajouter_enfant_famille(uuid,text,text,text,integer,text,text,uuid)'::pg_catalog.regprocedure,
    'public.rattacher_enfant_famille(uuid,uuid,text,uuid)'::pg_catalog.regprocedure,
    'public.changer_type_eleve(uuid,text,integer,text,text,uuid)'::pg_catalog.regprocedure,
    'public.apercu_correction(text,uuid,jsonb)'::pg_catalog.regprocedure
  ] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC', v_f);
    FOREACH v_role IN ARRAY ARRAY['anon', 'service_role', 'agent_ro'] LOOP
      IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
        EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM %I', v_f, v_role);
      END IF;
    END LOOP;
    EXECUTE pg_catalog.format('GRANT EXECUTE ON FUNCTION %s TO authenticated', v_f);
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v_f, pg_catalog.format(
      'V1-S-COMPTES: signature=%s; guard_type=CAPACITE:comptes.corriger; owner=postgres; search_path=""; reviewer=Fable a relire; date=2026-11-29. Correction de compte, transaction unique, motif, cle d''idempotence, reponse uniforme CONTRAT-V1 1.2, rien n''est supprime. Must-pass: supabase/tests/scenarios_ge_comptes.sql.',
      v_f::text));
  END LOOP;
END
$droits$;

-- ---------------------------------------------------------------------------
-- 10. Postflight : proprietaire, search_path, droits, RLS, catalogue
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_f pg_catalog.regprocedure;
  v_role text;
  v_n integer := 0;
BEGIN
  FOR v_f IN
    SELECT p.oid::pg_catalog.regprocedure
      FROM pg_catalog.pg_proc p
     WHERE p.pronamespace IN ('public'::pg_catalog.regnamespace, 'private'::pg_catalog.regnamespace)
       AND (p.proname LIKE 'ge\_comptes\_%'
            OR p.proname IN ('changer_eleve_en_tuteur', 'retirer_profil_eleve', 'retablir_profil_eleve',
                             'corriger_identite', 'ajouter_enfant_famille', 'rattacher_enfant_famille',
                             'changer_type_eleve', 'apercu_correction'))
  LOOP
    v_n := v_n + 1;
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p WHERE p.oid = v_f
                     AND p.proowner = 'postgres'::pg_catalog.regrole
                     AND (p.proconfig @> ARRAY['search_path=""'])) THEN
      RAISE EXCEPTION 'GE-COMPTES : % n''est pas a postgres ou n''a pas un search_path vide', v_f;
    END IF;
    IF v_f::text LIKE 'private.%' OR v_f::text LIKE '%nom_cle%' THEN
      FOREACH v_role IN ARRAY ARRAY['public', 'anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
        IF (v_role = 'public' OR EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role))
           AND pg_catalog.has_function_privilege(v_role, v_f, 'EXECUTE') THEN
          RAISE EXCEPTION 'GE-COMPTES : % peut executer l''aide privee %', v_role, v_f;
        END IF;
      END LOOP;
    ELSE
      FOREACH v_role IN ARRAY ARRAY['public', 'anon', 'service_role', 'agent_ro'] LOOP
        IF (v_role = 'public' OR EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role))
           AND pg_catalog.has_function_privilege(v_role, v_f, 'EXECUTE') THEN
          RAISE EXCEPTION 'GE-COMPTES : % peut executer %', v_role, v_f;
        END IF;
      END LOOP;
      IF NOT pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE') THEN
        RAISE EXCEPTION 'GE-COMPTES : authenticated ne peut pas executer %', v_f;
      END IF;
    END IF;
  END LOOP;
  IF v_n <> 20 THEN
    RAISE EXCEPTION 'GE-COMPTES : % fonctions trouvees au lieu de 20', v_n;
  END IF;
  IF NOT (SELECT c.relrowsecurity FROM pg_catalog.pg_class c WHERE c.oid = 'private.corrections_comptes'::pg_catalog.regclass) THEN
    RAISE EXCEPTION 'GE-COMPTES : RLS absente sur private.corrections_comptes';
  END IF;
  IF (SELECT pg_catalog.count(*) FROM private.gestes_catalogue g WHERE g.lot = 'V1-S-COMPTES') <> 8 THEN
    RAISE EXCEPTION 'GE-COMPTES : le catalogue des gestes n''a pas ses 8 lignes';
  END IF;
END
$postflight$;
