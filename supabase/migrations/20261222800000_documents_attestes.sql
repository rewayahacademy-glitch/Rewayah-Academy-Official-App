-- DOCUMENTS-ATTESTES (directeur, 22/12/2026 : « les contrats doivent être imprimables » ; « des certificats, des
-- documents utilisables pour des démarches légales, infalsifiables »).
--
-- Trois documents de plus au registre des documents émis (20261222300000), avec le même sceau, le même code et la même
-- vérification publique :
--   1. l'exemplaire d'un engagement signé : le texte exact de la version signée, le nom écrit à la signature et sa date ;
--      la personne imprime le sien, la direction celui d'une personne ;
--   2. le certificat d'inscription d'un élève qui a une classe, valable trois mois : l'élève adulte pour lui, le tuteur
--      pour son enfant mineur, la direction (directeur, 22/12/2026 : « n'oublie pas que les users aussi doivent pouvoir
--      télécharger des documents ») ;
--   3. le reçu d'un paiement confirmé par le prestataire : le titulaire du foyer, pour le paiement entier.
-- L'écran n'envoie que des choix ; chaque fait est lu ici. Un fait qui manque : pas de document (P0002).
-- Le registre, sa garde et `verifier_document` ne changent pas.

DO $preflight$
BEGIN
  IF pg_catalog.to_regclass('public.documents_emis') IS NULL
     OR pg_catalog.to_regprocedure('private.documents_droit(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.documents_inscrire(text,text,uuid,uuid,timestamptz,jsonb,uuid)') IS NULL
     OR pg_catalog.to_regclass('public.contract_acceptances') IS NULL
     OR pg_catalog.to_regclass('public.contract_texts') IS NULL
     OR pg_catalog.to_regclass('public.commandes_recharge_allocations') IS NULL
     OR pg_catalog.to_regprocedure('private.bf1_est_titulaire()') IS NULL
     OR pg_catalog.to_regprocedure('private.h1s_remboursement_json(bigint)') IS NULL
     OR pg_catalog.to_regprocedure('public.paiements_foyer(bigint)') IS NULL THEN
    RAISE EXCEPTION 'documents attestes : le registre (20261222300000) manque, rien n''est installe';
  END IF;
END
$preflight$;

-- La classe d'un élève aujourd'hui : son rythme et depuis quand. Aucune ligne : pas de certificat.
CREATE FUNCTION private.documents_classe(p_eleve uuid)
RETURNS TABLE (classe text, depuis date, seances integer, minutes integer, individuel boolean)
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT g.libelle, (m.joined_at AT TIME ZONE private.documents_fuseau())::date,
         (SELECT pg_catalog.count(*)::integer FROM public.groupe_creneaux c WHERE c.groupe_id = g.id),
         (SELECT pg_catalog.max(coalesce(c.duree_minutes::integer,
                   CASE g.type_public WHEN 'adulte' THEN public.app_config_int('seance.duree_minutes_adulte', 90)
                                      ELSE public.app_config_int('seance.duree_minutes_enfant', 60) END))
            FROM public.groupe_creneaux c WHERE c.groupe_id = g.id),
         g.format = 'individuel'
    FROM public.groupe_membres m
    JOIN public.groupes g ON g.id = m.groupe_id AND g.ended_at IS NULL
   WHERE m.student_id = p_eleve AND m.left_at IS NULL
   ORDER BY m.joined_at LIMIT 1;
$function$;

-- Ce qui peut s'imprimer pour une personne. Lire n'écrit rien.
CREATE FUNCTION public.documents_personne(p_personne uuid DEFAULT NULL)
RETURNS jsonb
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_personne uuid := coalesce(p_personne, auth.uid());
  v_droit    text := private.documents_droit(v_personne);
BEGIN
  IF v_droit IS NULL THEN
    RAISE EXCEPTION 'documents : acces refuse' USING ERRCODE = '42501';
  END IF;
  RETURN pg_catalog.jsonb_build_object(
    -- Les engagements d'une personne ne regardent qu'elle et la direction.
    'engagements', CASE WHEN v_droit IN ('soi', 'direction') THEN coalesce((
      SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
               'sorte', a.contract_kind, 'version', a.version, 'signe_le', a.accepted_at,
               -- Vide : le texte de cette version n'est pas gardé au serveur, aucun exemplaire ne se crée.
               'langues', coalesce((SELECT pg_catalog.jsonb_agg(x.locale ORDER BY x.locale) FROM public.contract_texts x
                                     WHERE x.contract_kind = a.contract_kind AND x.version = a.version
                                       AND x.locale IN ('fr', 'en', 'ar')), '[]'::pg_catalog.jsonb))
             ORDER BY a.accepted_at DESC, a.contract_kind)
        FROM public.contract_acceptances a WHERE a.profile_id = v_personne), '[]'::pg_catalog.jsonb)
      ELSE '[]'::pg_catalog.jsonb END,
    -- Le certificat. Nul quand la personne n'est pas élève ou que c'est un mineur qui lit ; « classe » nulle sans classe.
    'certificat', CASE WHEN v_droit IN ('soi', 'tuteur', 'direction')
        AND EXISTS (SELECT 1 FROM private.documents_espaces(v_personne) e WHERE e.espace = 'eleve') THEN
      pg_catalog.jsonb_build_object('classe', (SELECT c.classe FROM private.documents_classe(v_personne) c)) END);
END;
$function$;

-- La forme commune de ce que l'application dessine.
CREATE FUNCTION private.documents_atteste_json(d public.documents_emis)
RETURNS jsonb
LANGUAGE sql
STABLE
SET search_path = ''
AS $function$
  SELECT pg_catalog.jsonb_build_object('code', d.code, 'emis_le', d.emis_le, 'expire_le', d.expire_le,
                                       'imprime', d.imprime);
$function$;

CREATE FUNCTION public.emettre_engagement(p_personne uuid, p_sorte text, p_version text, p_langue text DEFAULT 'fr')
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_droit   text := private.documents_droit(p_personne);
  v_p       public.profiles;
  v_a       public.contract_acceptances;
  v_texte   text;
  v_imprime jsonb;
  d         public.documents_emis;
BEGIN
  IF v_droit IS NULL OR v_droit NOT IN ('soi', 'direction') THEN
    RAISE EXCEPTION 'engagement : acces refuse' USING ERRCODE = '42501';
  END IF;
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('engagement:' || p_personne::text, 0));
  SELECT a.* INTO v_a FROM public.contract_acceptances a
   WHERE a.profile_id = p_personne AND a.contract_kind = p_sorte AND a.version = p_version
   ORDER BY a.accepted_at LIMIT 1;
  SELECT x.body INTO v_texte FROM public.contract_texts x
   WHERE x.contract_kind = p_sorte AND x.version = p_version AND x.locale = p_langue AND x.locale IN ('fr', 'en', 'ar');
  SELECT p.* INTO v_p FROM public.profiles p WHERE p.id = p_personne;
  IF v_a.id IS NULL OR v_texte IS NULL OR coalesce(pg_catalog.btrim(v_p.first_name), '') = '' THEN
    RAISE EXCEPTION 'engagement : signature ou texte introuvable' USING ERRCODE = 'P0002';
  END IF;
  v_imprime := pg_catalog.jsonb_build_object(
    'fait', CASE v_p.role::text WHEN 'teacher' THEN 'enseignant' WHEN 'guardian' THEN 'tuteur' WHEN 'student' THEN 'eleve'
                                WHEN 'admin' THEN 'direction' ELSE 'equipe' END,
    'prenom', v_p.first_name, 'nom', v_p.last_name, 'genre', v_p.gender, 'matricule', v_p.immutable_id,
    'langue', p_langue, 'sorte', p_sorte, 'version', p_version,
    'signe_le', pg_catalog.to_char(v_a.accepted_at AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'),
    -- Le nom écrit au moment de signer ; nul pour un accord donné d'un bouton.
    'signataire', v_a.signer_name,
    'empreinte_texte', pg_catalog.encode(extensions.digest(pg_catalog.convert_to(v_texte, 'UTF8'), 'sha256'), 'hex'));
  -- Le même exemplaire garde son code.
  SELECT x.* INTO d FROM public.documents_emis x
   WHERE x.titulaire_id = p_personne AND x.type = 'engagement_signe' AND x.etat = 'valide' AND x.imprime = v_imprime
   LIMIT 1;
  IF d.id IS NULL THEN
    IF NOT private.plafond_horaire('documents-emission:' || auth.uid()::text,
                                   public.app_config_int('documents.emissions_par_heure', 30)) THEN
      RAISE EXCEPTION 'engagement : trop de documents crees dans l''heure' USING ERRCODE = 'PT429';
    END IF;
    d := private.documents_inscrire('engagement_signe', NULL, p_personne, auth.uid(), NULL, v_imprime, NULL);
    PERFORM public.log_sensitive_access('engagement_imprime', 'documents_emis', d.id::text,
      pg_catalog.jsonb_build_object('profil_id', p_personne, 'sorte', p_sorte, 'version', p_version, 'par', v_droit));
  END IF;
  RETURN private.documents_atteste_json(d) || pg_catalog.jsonb_build_object('texte', v_texte);
END;
$function$;

CREATE FUNCTION public.emettre_certificat_inscription(p_eleve uuid, p_langue text DEFAULT 'fr')
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_p       public.profiles;
  v_e       record;
  v_c       record;
  v_fin     date := (private.ge_jour() + interval '3 months')::date;
  v_avant   public.documents_emis;
  v_imprime jsonb;
  d         public.documents_emis;
BEGIN
  IF coalesce(private.documents_droit(p_eleve), '') NOT IN ('soi', 'tuteur', 'direction') THEN
    RAISE EXCEPTION 'certificat : acces refuse' USING ERRCODE = '42501';
  END IF;
  IF p_langue IS NULL OR p_langue NOT IN ('fr', 'en', 'ar') THEN
    RAISE EXCEPTION 'langue' USING ERRCODE = '22023';
  END IF;
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('certificat:' || p_eleve::text, 0));
  SELECT e.* INTO v_e FROM private.documents_espaces(p_eleve) e WHERE e.espace = 'eleve';
  SELECT c.* INTO v_c FROM private.documents_classe(p_eleve) c;
  SELECT p.* INTO v_p FROM public.profiles p WHERE p.id = p_eleve;
  IF v_e.espace IS NULL OR v_c.classe IS NULL OR coalesce(v_c.seances, 0) = 0
     OR coalesce(pg_catalog.btrim(v_p.first_name), '') = '' OR coalesce(pg_catalog.btrim(v_p.last_name), '') = ''
     OR coalesce(v_p.immutable_id, '') = '' THEN
    RAISE EXCEPTION 'certificat : cet eleve n''a pas de classe, ou son nom est incomplet' USING ERRCODE = 'P0002';
  END IF;
  v_imprime := pg_catalog.jsonb_build_object(
    'fait', 'eleve', 'prenom', v_p.first_name, 'nom', v_p.last_name, 'genre', v_p.gender, 'matricule', v_p.immutable_id,
    'langue', p_langue, 'membre_depuis', v_e.membre_depuis, 'classe', v_c.classe, 'classe_depuis', v_c.depuis,
    'seances_semaine', v_c.seances, 'minutes', v_c.minutes, 'individuel', v_c.individuel, 'valable_jusqu_au', v_fin);
  SELECT x.* INTO v_avant FROM public.documents_emis x
   WHERE x.titulaire_id = p_eleve AND x.type = 'certificat_inscription' AND x.etat = 'valide'
   ORDER BY x.emis_le DESC LIMIT 1 FOR UPDATE;
  -- Deux touchers le même jour rendent le même certificat.
  IF v_avant.id IS NOT NULL AND v_avant.imprime = v_imprime THEN
    RETURN private.documents_atteste_json(v_avant);
  END IF;
  IF NOT private.plafond_horaire('documents-emission:' || auth.uid()::text,
                                 public.app_config_int('documents.emissions_par_heure', 30)) THEN
    RAISE EXCEPTION 'certificat : trop de documents crees dans l''heure' USING ERRCODE = 'PT429';
  END IF;
  IF v_avant.id IS NOT NULL THEN
    UPDATE public.documents_emis SET etat = 'remplace', clos_le = pg_catalog.now(), clos_par = auth.uid()
     WHERE id = v_avant.id;
  END IF;
  d := private.documents_inscrire('certificat_inscription', 'eleve', p_eleve, auth.uid(),
    ((v_fin + 1)::timestamp AT TIME ZONE private.documents_fuseau()), v_imprime, v_avant.id);
  PERFORM public.log_sensitive_access('certificat_inscription_emis', 'documents_emis', d.id::text,
    pg_catalog.jsonb_build_object('profil_id', p_eleve, 'remplace', v_avant.id));
  RETURN private.documents_atteste_json(d);
END;
$function$;

-- Le paiement (une commande entière) auquel appartient une ligne du portefeuille du foyer connecté, s'il a droit à un
-- reçu : confirmé, terminé, réel, et jamais remboursé, même en partie. Nul sinon.
CREATE FUNCTION private.documents_commande_du_recu(p_paiement bigint)
RETURNS uuid
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT c.id
    FROM public.commandes_recharge_allocations a
    JOIN public.commandes_recharge c ON c.id = a.commande_id
   WHERE a.entry_id = p_paiement
     AND private.bf1_est_titulaire()
     AND c.household_id = public.app_household_id()
     AND c.etat = 'completed' AND c.confirme_le IS NOT NULL AND c.environnement = 'live'
     AND coalesce(c.dette_famille_rembourse_mineur, 0) = 0
     AND NOT EXISTS (SELECT 1 FROM public.commandes_recharge_allocations b
                      WHERE b.commande_id = c.id AND private.h1s_remboursement_json(b.entry_id) IS NOT NULL);
$function$;

CREATE FUNCTION public.emettre_recu(p_paiement bigint, p_langue text DEFAULT 'fr')
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_c       public.commandes_recharge;
  v_p       public.profiles;
  v_imprime jsonb;
  d         public.documents_emis;
BEGIN
  IF NOT private.bf1_est_titulaire() THEN
    RAISE EXCEPTION 'recu : acces refuse' USING ERRCODE = '42501';
  END IF;
  IF p_langue IS NULL OR p_langue NOT IN ('fr', 'en', 'ar') THEN
    RAISE EXCEPTION 'langue' USING ERRCODE = '22023';
  END IF;
  SELECT c.* INTO v_c FROM public.commandes_recharge c WHERE c.id = private.documents_commande_du_recu(p_paiement);
  SELECT p.* INTO v_p FROM public.profiles p WHERE p.id = v_c.titulaire;
  IF v_c.id IS NULL OR coalesce(pg_catalog.btrim(v_p.first_name), '') = '' THEN
    RAISE EXCEPTION 'recu : ce paiement n''a pas de recu' USING ERRCODE = 'P0002';
  END IF;
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('recu:' || v_c.id::text, 0));
  v_imprime := pg_catalog.jsonb_build_object(
    'fait', 'tuteur', 'prenom', v_p.first_name, 'nom', v_p.last_name, 'genre', v_p.gender, 'matricule', v_p.immutable_id,
    'langue', p_langue, 'reference', v_c.reference, 'devise', v_c.devise, 'total_mineur', v_c.total_mineur,
    'paye_le', pg_catalog.to_char(v_c.confirme_le AT TIME ZONE private.documents_fuseau(), 'YYYY-MM-DD'),
    'frais_mineur', nullif(coalesce(v_c.dette_famille_mineur, 0), 0),
    'lignes', (SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                        'prenom', e.first_name, 'nom', e.last_name, 'montant_mineur', a.montant_mineur,
                        'mois_debut', a.mois_debut, 'nb_mois', a.nb_mois) ORDER BY a.rang), '[]'::pg_catalog.jsonb)
                 FROM public.commandes_recharge_allocations a JOIN public.profiles e ON e.id = a.profile_id
                WHERE a.commande_id = v_c.id));
  -- Le même reçu garde son code.
  SELECT x.* INTO d FROM public.documents_emis x
   WHERE x.titulaire_id = v_c.titulaire AND x.type = 'recu_paiement' AND x.etat = 'valide' AND x.imprime = v_imprime
   LIMIT 1;
  IF d.id IS NULL THEN
    IF NOT private.plafond_horaire('documents-emission:' || auth.uid()::text,
                                   public.app_config_int('documents.emissions_par_heure', 30)) THEN
      RAISE EXCEPTION 'recu : trop de documents crees dans l''heure' USING ERRCODE = 'PT429';
    END IF;
    d := private.documents_inscrire('recu_paiement', NULL, v_c.titulaire, auth.uid(), NULL, v_imprime, NULL);
    PERFORM public.log_sensitive_access('recu_emis', 'documents_emis', d.id::text,
      pg_catalog.jsonb_build_object('commande', v_c.id));
  END IF;
  RETURN private.documents_atteste_json(d);
END;
$function$;

-- La page Paiements dit pour quelle ligne un reçu existe. Un seul mot change dans la fonction en place, quelle que soit
-- la migration qui l'a écrite en dernier ; introuvable ou répété : rien n'est installé.
DO $recu$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef('public.paiements_foyer(bigint)'::regprocedure);
  c_avant constant text := $a$'justificatifDisponible', false)$a$;
  c_apres constant text := $b$'justificatifDisponible', private.documents_commande_du_recu(x.id) IS NOT NULL)$b$;
BEGIN
  IF (pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, c_avant, ''))) <> pg_catalog.length(c_avant) THEN
    RAISE EXCEPTION 'documents attestes : paiements_foyer n''est pas celle attendue, rien n''est installe';
  END IF;
  EXECUTE pg_catalog.replace(v_def, c_avant, c_apres);
END
$recu$;

REVOKE ALL ON FUNCTION private.documents_commande_du_recu(bigint) FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON FUNCTION public.emettre_recu(bigint, text) FROM PUBLIC, anon, service_role;
GRANT EXECUTE ON FUNCTION public.emettre_recu(bigint, text) TO authenticated;
REVOKE ALL ON FUNCTION private.documents_classe(uuid) FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON FUNCTION private.documents_atteste_json(public.documents_emis) FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON FUNCTION public.documents_personne(uuid) FROM PUBLIC, anon, service_role;
REVOKE ALL ON FUNCTION public.emettre_engagement(uuid, text, text, text) FROM PUBLIC, anon, service_role;
REVOKE ALL ON FUNCTION public.emettre_certificat_inscription(uuid, text) FROM PUBLIC, anon, service_role;
GRANT EXECUTE ON FUNCTION public.documents_personne(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.emettre_engagement(uuid, text, text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.emettre_certificat_inscription(uuid, text) TO authenticated;

COMMENT ON FUNCTION public.documents_personne(uuid) IS
  'Ce qui peut s''imprimer pour une personne : ses engagements signes (elle ou la direction), et si un certificat '
  'd''inscription peut se creer (l''eleve adulte, le tuteur d''un mineur, la direction). N''ecrit rien.';
COMMENT ON FUNCTION public.emettre_recu(bigint, text) IS
  'Le recu d''un paiement entier, confirme par le prestataire et jamais rembourse ; le titulaire du foyer seul. '
  'Journal : recu_emis.';
COMMENT ON FUNCTION public.emettre_engagement(uuid, text, text, text) IS
  'L''exemplaire d''un engagement signe, avec le texte exact de la version signee et un code de verification. Journal : '
  'engagement_imprime.';
COMMENT ON FUNCTION public.emettre_certificat_inscription(uuid, text) IS
  'Le certificat d''inscription d''un eleve qui a une classe : lui-meme s''il est adulte, le tuteur de son enfant '
  'mineur, ou la direction ; valable trois mois ; le precedent '
  'devient remplace. Journal : certificat_inscription_emis.';
