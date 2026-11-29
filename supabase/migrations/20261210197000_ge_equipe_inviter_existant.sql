-- GE-EQUIPE V1-EQUIPE-INVITER-EXISTANT (29/11/2026) : inviter dans l'equipe une personne DEJA inscrite.
-- Demande du directeur : "il faut que le backend permette d'inviter quelqu'un qui est deja inscrit comme un
-- enseignant ou candidat". Jusqu'ici `inviter_collaborateur` passait par `inviter_associe`, qui repond
-- `compte_existant` des que l'adresse appartient a un compte.
--
-- Regles (arbitrages du pilote, 29/11/2026) :
--   1. une personne inscrite comme enseignant ou comptable peut etre invitee ; elle garde son role et son espace ;
--      les capacites d'equipe sont posees sur SON compte (modele de 20261210116000), ni deuxieme compte ni changement
--      de role ;
--   2. un compte de famille (tuteur, eleve) est refuse (`compte_famille`) : il faut une autre adresse ;
--   3. consentement obligatoire : l'invitation d'un compte existant est RATTACHEE A SON PROFIL ; la personne la voit
--      dans son application (notification + ligne Accepter / Refuser) ; les capacites ne sont posees qu'a
--      l'acceptation, par un geste de la personne elle-meme ; la direction voit l'invitation "en attente" et peut
--      la revoquer ; l'invitation par adresse d'une personne sans compte garde son parcours ;
--   4. un candidat enseignant dont le compte n'est pas encore ouvert (avant la Salle des prets a enseigner) ne peut
--      ni voir ni accepter : le serveur refuse (`candidat_pas_admis`) au lieu de creer une invitation que personne
--      ne peut lire ; la personne est invitable des que son compte est actif ;
--   5. si l'adresse saisie dans "Une nouvelle personne" appartient a un compte existant, `inviter_collaborateur`
--      bascule vers l'invitation du compte au lieu de refuser (`donnees.basculee` = vrai) ;
--   6. chaque geste passe par le socle (ge_ouvrir ou, pour la personne elle-meme, son equivalent sans capacite,
--      puis ge_conclure) avec une cle d'idempotence ; la capacite `equipe.inviter` est exigee pour inviter et
--      revoquer ; une capacite non delegable est refusee a tous (private.ge_equipe_capacite_refus, reutilisee) et
--      un collaborateur ne donne que des capacites qu'il porte lui-meme (le super administrateur, toutes).
--
-- Ce que fait ce fichier (additif) :
--   a. la table `private.invitations_equipe_compte` ;
--   b. des aides privees (profil par courriel, ouverture "pour soi", invitation d'un compte) ;
--   c. cinq fonctions publiques : chercher_invitables_equipe, lister_invitations_comptes_existants,
--      inviter_collaborateur_inscrit, revoquer_invitation_equipe_compte, mon_invitation_equipe,
--      repondre_invitation_equipe ;
--   d. une retouche PAR ANCRE de `inviter_collaborateur` (la bascule) ;
--   e. les lignes de `private.gestes_catalogue`.
-- Aucun evenement ni destination de notification n'est ajoute : `capacites_changees` porte un parametre
-- (`invitation`, `invitation_acceptee`, `invitation_refusee`) que l'application lit pour dire la bonne phrase.
--
-- AUCUN MOT D'EFFACEMENT dans ce fichier. Sans BEGIN ni COMMIT de premier niveau. ASCII seulement.

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('public.inviter_collaborateur(text,text,text[],text,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_equipe_capacite_refus(text)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_equipe_poser(uuid,text,text,uuid,text,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_notifier_personne(uuid,text,jsonb,text,text)') IS NULL THEN
    RAISE EXCEPTION 'GE-INVITER-EXISTANT : installer d''abord 20261210116000_ge_equipe_capacites.sql';
  END IF;
  IF pg_catalog.to_regclass('private.invitations_equipe_compte') IS NOT NULL THEN
    RAISE EXCEPTION 'GE-INVITER-EXISTANT : deja installe';
  END IF;
END
$preflight$;

-- Retouche par ancre : l'ancre doit etre trouvee n fois exactement, sinon la migration s'arrete.
CREATE FUNCTION pg_temp.remplacer(p_def text, p_avant text, p_apres text, p_n integer, p_nom text)
RETURNS text
LANGUAGE plpgsql
AS $f$
DECLARE
  v_n integer;
BEGIN
  v_n := (pg_catalog.length(p_def) - pg_catalog.length(pg_catalog.replace(p_def, p_avant, '')))
         / pg_catalog.length(p_avant);
  IF v_n <> p_n THEN
    RAISE EXCEPTION 'GE-INVITER-EXISTANT : ancre % trouvee % fois (% attendue)', p_nom, v_n, p_n;
  END IF;
  RETURN pg_catalog.replace(p_def, p_avant, p_apres);
END;
$f$;

-- L'empreinte du commentaire d'une fonction suit sa definition (si le commentaire en porte une).
CREATE FUNCTION pg_temp.empreinte(p_f regprocedure, p_garde text)
RETURNS void
LANGUAGE plpgsql
AS $f$
DECLARE
  v_com text := coalesce(pg_catalog.obj_description(p_f, 'pg_proc'), '');
BEGIN
  IF v_com LIKE '%md5_functiondef=%' THEN
    v_com := pg_catalog.regexp_replace(v_com, 'md5_functiondef=[0-9A-Za-z_]+',
      'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(p_f)));
    IF p_garde IS NOT NULL THEN
      v_com := pg_catalog.regexp_replace(v_com, 'guard_type=[A-Za-z0-9_:.]+', 'guard_type=' || p_garde);
    END IF;
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', p_f, v_com);
  END IF;
END;
$f$;

-- ============================================================
-- a. La table des invitations d'un compte existant
-- ============================================================
CREATE TABLE private.invitations_equipe_compte (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  profile_id uuid NOT NULL REFERENCES public.profiles (id),
  capacites text[] NOT NULL CHECK (pg_catalog.cardinality(capacites) > 0),
  decide_par uuid NOT NULL REFERENCES public.profiles (id),
  motif text NOT NULL CHECK (pg_catalog.length(pg_catalog.btrim(motif)) BETWEEN 3 AND 500),
  cle uuid NOT NULL,
  cree_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  expire_le timestamptz NOT NULL,
  etat text NOT NULL DEFAULT 'en_attente' CHECK (etat IN ('en_attente', 'acceptee', 'refusee', 'revoquee', 'expiree')),
  resolue_le timestamptz,
  resolue_par uuid REFERENCES public.profiles (id),
  motif_resolution text,
  UNIQUE (decide_par, cle),
  CONSTRAINT invitations_equipe_compte_resolution CHECK ((etat = 'en_attente') = (resolue_le IS NULL))
);
-- Une seule invitation en attente par personne.
CREATE UNIQUE INDEX invitations_equipe_compte_attente
  ON private.invitations_equipe_compte (profile_id) WHERE etat = 'en_attente';
CREATE INDEX invitations_equipe_compte_recentes ON private.invitations_equipe_compte (cree_le DESC);
ALTER TABLE private.invitations_equipe_compte ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.invitations_equipe_compte FROM PUBLIC, anon, authenticated, service_role, agent_ro;

-- ============================================================
-- b. Aides privees (aucun EXECUTE pour les roles de l'API)
-- ============================================================

-- Le profil d'une adresse, ou NULL.
CREATE FUNCTION private.ge_equipe_profil_par_courriel(p_courriel text)
RETURNS uuid
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT p.id
    FROM auth.users u
    JOIN public.profiles p ON p.id = u.id
   WHERE pg_catalog.lower(u.email) = pg_catalog.lower(pg_catalog.btrim(coalesce(p_courriel, '')))
     AND p.deleted_at IS NULL
   LIMIT 1;
$function$;

-- Comme ge_ouvrir, pour un geste que la personne fait sur son propre compte : AUCUNE capacite exigee, la personne
-- elle-meme (compte valide) est l'acteur. Rend {"rejoue": reponse} ou l'ouverture.
CREATE FUNCTION private.ge_equipe_ouvrir_soi(p_geste text, p_cle uuid, p_parametres jsonb)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_emp text;
  v_i private.ge_idempotence;
BEGIN
  IF v_uid IS NULL OR NOT coalesce(public.app_account_valid(), false) THEN
    RAISE EXCEPTION 'compte valide requis' USING ERRCODE = '42501';
  END IF;
  IF p_cle IS NULL THEN
    RAISE EXCEPTION 'cle d''idempotence requise' USING ERRCODE = '22023';
  END IF;
  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('ge:cle:' || v_uid::text || ':' || p_cle::text, 0));
  v_emp := pg_catalog.md5(pg_catalog.jsonb_build_object(
    'p', coalesce(p_parametres, '{}'::pg_catalog.jsonb), 'm', NULL)::text);
  SELECT i.* INTO v_i FROM private.ge_idempotence i WHERE i.acteur_id = v_uid AND i.cle = p_cle;
  IF FOUND THEN
    IF v_i.geste = p_geste AND v_i.empreinte = v_emp THEN
      RETURN pg_catalog.jsonb_build_object(
        'rejoue', v_i.reponse || pg_catalog.jsonb_build_object('rejoue', true));
    END IF;
    RETURN pg_catalog.jsonb_build_object(
      'refus', private.ge_reponse(false, 'cle_deja_utilisee', '{}'::pg_catalog.jsonb, '{}'::pg_catalog.jsonb));
  END IF;
  RETURN pg_catalog.jsonb_build_object(
    'acteur', v_uid, 'par_agent', false, 'agent_cle', NULL, 'empreinte', v_emp, 'motif', NULL);
END;
$function$;

-- Invite un compte existant (enseignant ou comptable). `p_o` est l'ouverture de ge_ouvrir (le geste est deja ouvert,
-- la double verification deja controlee par l'appelant). p_basculee : vrai quand la personne a ete trouvee par son
-- adresse dans "Une nouvelle personne".
CREATE FUNCTION private.ge_equipe_inviter_compte(
  p_o jsonb, p_geste text, p_profil uuid, p_capacites text[], p_motif text, p_cle uuid, p_basculee boolean)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_acteur uuid := (p_o ->> 'acteur')::uuid;
  v_super boolean := coalesce((SELECT a.super_admin FROM private.ge_acteur() a), false);
  v_p public.profiles;
  v_caps text[];
  v_c text;
  v_refus text;
  v_inv uuid;
  v_exp timestamptz;
  v_dest text;
  v_vieille private.invitations_equipe_compte;
BEGIN
  IF p_profil IS NULL THEN
    RETURN private.ge_refuser(p_geste, p_o, 'parametre_invalide', pg_catalog.jsonb_build_object('champ', 'profil'),
                              'collaborateur', NULL);
  END IF;
  IF p_profil = v_acteur THEN
    RETURN private.ge_refuser(p_geste, p_o, 'soi_meme', '{}'::pg_catalog.jsonb, 'collaborateur', p_profil);
  END IF;
  SELECT p.* INTO v_p FROM public.profiles p
   WHERE p.id = p_profil AND p.deleted_at IS NULL
     AND NOT EXISTS (SELECT 1 FROM private.comptes_officiels o WHERE o.profile_id = p.id);
  IF NOT FOUND THEN
    RETURN private.ge_refuser(p_geste, p_o, 'introuvable', pg_catalog.jsonb_build_object('cible', 'collaborateur'),
                              'collaborateur', p_profil);
  END IF;
  IF v_p.role::text IN ('guardian', 'student') THEN
    RETURN private.ge_refuser(p_geste, p_o, 'compte_famille', '{}'::pg_catalog.jsonb, 'collaborateur', p_profil);
  END IF;
  IF v_p.role::text NOT IN ('teacher', 'accountant') THEN
    -- Direction, associe, controleur : le refus d'avant (un compte existe deja pour cette adresse).
    RETURN private.ge_refuser(p_geste, p_o, 'compte_existant', '{}'::pg_catalog.jsonb, 'collaborateur', p_profil);
  END IF;
  IF v_p.account_status::text NOT IN ('active', 'provisional_active')
     OR (v_p.access_until IS NOT NULL AND v_p.access_until <= pg_catalog.now()) THEN
    IF pg_catalog.to_regclass('public.candidatures') IS NOT NULL
       AND EXISTS (SELECT 1 FROM public.candidatures c WHERE c.profile_id = p_profil AND c.etape <> 'confirmee') THEN
      RETURN private.ge_refuser(p_geste, p_o, 'candidat_pas_admis', '{}'::pg_catalog.jsonb, 'collaborateur', p_profil);
    END IF;
    RETURN private.ge_refuser(p_geste, p_o, 'compte_pas_actif', '{}'::pg_catalog.jsonb, 'collaborateur', p_profil);
  END IF;

  -- Les capacites : NULL = les valeurs par defaut du catalogue (celles que l'invitant porte lui-meme) ; une liste
  -- explicite est controlee une a une. Une capacite reservee (indisponible) est tolere : aucun geste ne la lit encore.
  IF p_capacites IS NULL THEN
    SELECT pg_catalog.array_agg(k.code ORDER BY k.rubrique, k.ordre) INTO v_caps
      FROM private.capacites_catalogue k
     WHERE k.defaut_collaborateur AND k.delegable AND (v_super OR coalesce(private.a_capacite(k.code), false));
  ELSE
    SELECT pg_catalog.array_agg(DISTINCT x ORDER BY x) INTO v_caps FROM pg_catalog.unnest(p_capacites) AS x;
  END IF;
  IF v_caps IS NULL OR pg_catalog.cardinality(v_caps) = 0 THEN
    RETURN private.ge_refuser(p_geste, p_o, 'parametre_invalide', pg_catalog.jsonb_build_object('champ', 'capacites'),
                              'collaborateur', p_profil);
  END IF;
  FOREACH v_c IN ARRAY v_caps LOOP
    v_refus := private.ge_equipe_capacite_refus(v_c);
    IF v_refus IN ('capacite_inconnue', 'capacite_non_delegable') THEN
      RETURN private.ge_refuser(p_geste, p_o, v_refus, pg_catalog.jsonb_build_object('capacite', v_c),
                                'collaborateur', p_profil);
    END IF;
    IF NOT v_super AND NOT coalesce(private.a_capacite(v_c), false) THEN
      RETURN private.ge_refuser(p_geste, p_o, 'capacite_non_detenue', pg_catalog.jsonb_build_object('capacite', v_c),
                                'collaborateur', p_profil);
    END IF;
  END LOOP;

  PERFORM private.ge_equipe_verrouiller(p_profil);
  SELECT i.* INTO v_vieille FROM private.invitations_equipe_compte i
   WHERE i.profile_id = p_profil AND i.etat = 'en_attente';
  IF FOUND THEN
    IF v_vieille.expire_le > pg_catalog.now() THEN
      RETURN private.ge_refuser(p_geste, p_o, 'deja_invite',
        pg_catalog.jsonb_build_object('expireLe', v_vieille.expire_le), 'collaborateur', p_profil);
    END IF;
    UPDATE private.invitations_equipe_compte
       SET etat = 'expiree', resolue_le = pg_catalog.clock_timestamp()
     WHERE id = v_vieille.id;
  END IF;

  v_exp := pg_catalog.now() + pg_catalog.make_interval(days =>
             greatest(1, public.app_config_int('recrutement.invitation_duree_jours', 14)));
  INSERT INTO private.invitations_equipe_compte (profile_id, capacites, decide_par, motif, cle, expire_le)
  VALUES (p_profil, v_caps, v_acteur, pg_catalog.btrim(p_motif), p_cle, v_exp)
  RETURNING id INTO v_inv;

  -- Une enseignante voit l'invitation sur sa journee ; un comptable sur l'accueil de sa page de paiements.
  v_dest := CASE WHEN v_p.role::text = 'teacher' THEN '/enseignant/journee'
                 ELSE '/comptable/tresorerie/paiements-familles' END;
  PERFORM private.ge_notifier_personne(p_profil, 'capacites_changees',
    pg_catalog.jsonb_build_object('invitation', true, 'invitation_id', v_inv), v_dest, p_cle::text);

  RETURN private.ge_conclure(p_geste, p_cle, p_o, 'fait', '{}'::pg_catalog.jsonb,
    pg_catalog.jsonb_build_object('invitation', v_inv, 'expireLe', v_exp, 'profil', p_profil,
                                  'basculee', coalesce(p_basculee, false)),
    'collaborateur', p_profil, NULL, p_motif,
    pg_catalog.jsonb_build_object('capacites', pg_catalog.cardinality(v_caps), 'compteExistant', true,
                                  'basculee', coalesce(p_basculee, false), 'invitation', v_inv));
END;
$function$;

-- ============================================================
-- c. Les fonctions publiques
-- ============================================================

-- c.1 Chercher une personne deja inscrite (enseignant ou comptable, candidat compris) : nom, matricule, ou adresse
-- EXACTE. Aucune adresse n'est rendue. Dix lignes au plus.
CREATE FUNCTION public.chercher_invitables_equipe(p_q text)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_q text := pg_catalog.lower(pg_catalog.btrim(coalesce(p_q, '')));
  v_motif text;
  v_acteur uuid;
BEGIN
  v_acteur := private.exiger_capacite('equipe.inviter');
  IF pg_catalog.length(v_q) < 2 THEN
    RETURN '[]'::pg_catalog.jsonb;
  END IF;
  v_motif := '%' || pg_catalog.replace(pg_catalog.replace(pg_catalog.replace(v_q, '\', '\\'), '%', '\%'), '_', '\_') || '%';
  RETURN coalesce((
    SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
             'id', r.id, 'prenom', r.first_name, 'nom', r.last_name, 'role', r.role,
             'matricule', r.immutable_id, 'compte', r.account_status,
             'invitable', r.raison IS NULL, 'raison', r.raison) ORDER BY r.last_name, r.first_name, r.id)
      FROM (
        SELECT p.id, p.first_name, p.last_name, p.role::text AS role, p.immutable_id,
               p.account_status::text AS account_status,
               CASE WHEN p.id = v_acteur THEN 'soi_meme'
                    WHEN p.account_status::text NOT IN ('active', 'provisional_active')
                         OR (p.access_until IS NOT NULL AND p.access_until <= pg_catalog.now())
                      THEN CASE WHEN EXISTS (SELECT 1 FROM public.candidatures c
                                              WHERE c.profile_id = p.id AND c.etape <> 'confirmee')
                                THEN 'candidat_pas_admis' ELSE 'compte_pas_actif' END
                    WHEN EXISTS (SELECT 1 FROM private.invitations_equipe_compte i
                                  WHERE i.profile_id = p.id AND i.etat = 'en_attente'
                                    AND i.expire_le > pg_catalog.now()) THEN 'deja_invite'
                    ELSE NULL END AS raison
          FROM public.profiles p
          LEFT JOIN auth.users u ON u.id = p.id
         WHERE p.role::text IN ('teacher', 'accountant')
           AND p.deleted_at IS NULL
           AND NOT EXISTS (SELECT 1 FROM private.comptes_officiels o WHERE o.profile_id = p.id)
           AND (pg_catalog.lower(pg_catalog.btrim(coalesce(p.first_name, '') || ' ' || coalesce(p.last_name, '')))
                  LIKE v_motif ESCAPE '\'
                OR pg_catalog.lower(pg_catalog.btrim(coalesce(p.last_name, '') || ' ' || coalesce(p.first_name, '')))
                  LIKE v_motif ESCAPE '\'
                OR pg_catalog.lower(p.immutable_id) LIKE v_motif ESCAPE '\'
                OR pg_catalog.lower(u.email) = v_q)
         ORDER BY p.last_name, p.first_name, p.id
         LIMIT 10) r), '[]'::pg_catalog.jsonb);
END;
$function$;

-- c.2 Les invitations des comptes existants : en attente, et refusees depuis moins de 14 jours.
CREATE FUNCTION public.lister_invitations_comptes_existants()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  PERFORM private.exiger_capacite('equipe.voir');
  RETURN coalesce((
    SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
             'id', i.id, 'profil', i.profile_id, 'prenom', p.first_name, 'nom', p.last_name,
             'role', p.role::text, 'etat', i.etat, 'expireLe', i.expire_le, 'resolueLe', i.resolue_le,
             'capacitesPrevues', pg_catalog.to_jsonb(i.capacites)) ORDER BY i.cree_le DESC, i.id)
      FROM private.invitations_equipe_compte i
      JOIN public.profiles p ON p.id = i.profile_id
     WHERE (i.etat = 'en_attente' AND i.expire_le > pg_catalog.now())
        OR (i.etat = 'refusee' AND i.resolue_le > pg_catalog.now() - pg_catalog.make_interval(days => 14))), '[]'::pg_catalog.jsonb);
END;
$function$;

-- c.3 Inviter une personne deja inscrite (chemin "Une personne deja inscrite").
CREATE FUNCTION public.inviter_collaborateur_inscrit(p_profil uuid, p_capacites text[], p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_caps text[];
  v_o jsonb;
BEGIN
  IF p_capacites IS NOT NULL THEN
    SELECT pg_catalog.array_agg(DISTINCT x ORDER BY x) INTO v_caps FROM pg_catalog.unnest(p_capacites) AS x;
  END IF;
  v_o := private.ge_ouvrir('inviter_collaborateur_inscrit', p_cle,
           pg_catalog.jsonb_build_object('profil', p_profil, 'capacites', pg_catalog.to_jsonb(v_caps)), p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  IF coalesce(public.app_aal(), '') <> 'aal2' THEN
    RETURN private.ge_refuser('inviter_collaborateur_inscrit', v_o, 'double_verification_requise',
                              '{}'::pg_catalog.jsonb, 'collaborateur', p_profil);
  END IF;
  RETURN private.ge_equipe_inviter_compte(v_o, 'inviter_collaborateur_inscrit', p_profil, v_caps, p_motif, p_cle, false);
END;
$function$;

-- c.4 Revoquer une invitation d'un compte existant, tant qu'elle est en attente.
CREATE FUNCTION public.revoquer_invitation_equipe_compte(p_invitation uuid, p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_o jsonb;
  v_i private.invitations_equipe_compte;
BEGIN
  v_o := private.ge_ouvrir('revoquer_invitation_equipe_compte', p_cle,
           pg_catalog.jsonb_build_object('invitation', p_invitation), p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  IF coalesce(public.app_aal(), '') <> 'aal2' THEN
    RETURN private.ge_refuser('revoquer_invitation_equipe_compte', v_o, 'double_verification_requise',
                              '{}'::pg_catalog.jsonb, 'collaborateur', NULL);
  END IF;
  SELECT i.* INTO v_i FROM private.invitations_equipe_compte i WHERE i.id = p_invitation FOR UPDATE;
  IF NOT FOUND THEN
    RETURN private.ge_refuser('revoquer_invitation_equipe_compte', v_o, 'introuvable',
      pg_catalog.jsonb_build_object('cible', 'invitation'), 'collaborateur', NULL);
  END IF;
  IF v_i.etat <> 'en_attente' THEN
    RETURN private.ge_refuser('revoquer_invitation_equipe_compte', v_o, 'invitation_close',
      pg_catalog.jsonb_build_object('etat', v_i.etat), 'collaborateur', v_i.profile_id);
  END IF;
  UPDATE private.invitations_equipe_compte
     SET etat = 'revoquee', resolue_le = pg_catalog.clock_timestamp(),
         resolue_par = (v_o ->> 'acteur')::uuid, motif_resolution = pg_catalog.btrim(p_motif)
   WHERE id = p_invitation;
  RETURN private.ge_conclure('revoquer_invitation_equipe_compte', p_cle, v_o, 'fait', '{}'::pg_catalog.jsonb,
    pg_catalog.jsonb_build_object('invitation', p_invitation), 'collaborateur', v_i.profile_id, NULL, p_motif,
    pg_catalog.jsonb_build_object('invitation', p_invitation));
END;
$function$;

-- c.5 La personne invitee lit SA propre invitation en attente (ou rien).
CREATE FUNCTION public.mon_invitation_equipe()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
BEGIN
  IF v_uid IS NULL OR NOT coalesce(public.app_account_valid(), false) THEN
    RETURN NULL;
  END IF;
  RETURN (
    SELECT pg_catalog.jsonb_build_object(
             'id', i.id, 'expireLe', i.expire_le, 'capacites', pg_catalog.to_jsonb(i.capacites),
             'invitePar', private.ge_equipe_prenom(i.decide_par))
      FROM private.invitations_equipe_compte i
     WHERE i.profile_id = v_uid AND i.etat = 'en_attente' AND i.expire_le > pg_catalog.now()
     ORDER BY i.cree_le DESC LIMIT 1);
END;
$function$;

-- c.6 La personne accepte (les capacites sont posees sur son compte) ou refuse (rien n'est pose).
CREATE FUNCTION public.repondre_invitation_equipe(p_invitation uuid, p_accepter boolean, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_geste text := 'repondre_invitation_equipe';
  v_o jsonb;
  v_moi uuid;
  v_i private.invitations_equipe_compte;
  v_c text;
  v_n integer := 0;
BEGIN
  -- Seule une enseignante ou un comptable a une invitation a lire : un tuteur, un eleve, une direction n'entrent pas.
  IF coalesce(public.app_role()::text, '') NOT IN ('teacher', 'accountant') THEN
    RAISE EXCEPTION 'reponse reservee a la personne invitee' USING ERRCODE = '42501';
  END IF;
  v_o := private.ge_equipe_ouvrir_soi(v_geste, p_cle,
           pg_catalog.jsonb_build_object('invitation', p_invitation, 'accepter', p_accepter));
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  v_moi := (v_o ->> 'acteur')::uuid;
  IF p_invitation IS NULL OR p_accepter IS NULL THEN
    RETURN private.ge_refuser(v_geste, v_o, 'parametre_invalide', pg_catalog.jsonb_build_object('champ', 'invitation'),
                              'collaborateur', v_moi);
  END IF;
  PERFORM private.ge_equipe_verrouiller(v_moi);
  IF NOT private.ge_equipe_collaborateur_valide(v_moi) THEN
    RETURN private.ge_refuser(v_geste, v_o, 'pas_collaborateur', '{}'::pg_catalog.jsonb, 'collaborateur', v_moi);
  END IF;
  SELECT i.* INTO v_i FROM private.invitations_equipe_compte i
   WHERE i.id = p_invitation AND i.profile_id = v_moi FOR UPDATE;
  IF NOT FOUND THEN
    RETURN private.ge_refuser(v_geste, v_o, 'introuvable', pg_catalog.jsonb_build_object('cible', 'invitation'),
                              'collaborateur', v_moi);
  END IF;
  IF v_i.etat <> 'en_attente' THEN
    RETURN private.ge_refuser(v_geste, v_o, 'invitation_close', pg_catalog.jsonb_build_object('etat', v_i.etat),
                              'collaborateur', v_moi);
  END IF;
  IF v_i.expire_le <= pg_catalog.now() THEN
    RETURN private.ge_refuser(v_geste, v_o, 'invitation_expiree', '{}'::pg_catalog.jsonb, 'collaborateur', v_moi);
  END IF;

  IF p_accepter THEN
    FOREACH v_c IN ARRAY v_i.capacites LOOP
      -- Controle refait a l'acceptation : une capacite devenue inconnue ou non delegable n'est jamais posee.
      IF private.ge_equipe_capacite_refus(v_c) IN ('capacite_inconnue', 'capacite_non_delegable') THEN
        CONTINUE;
      END IF;
      IF private.ge_equipe_poser(v_moi, v_c, 'accordee', v_i.decide_par, v_i.motif, pg_catalog.gen_random_uuid()) THEN
        v_n := v_n + 1;
      END IF;
    END LOOP;
  END IF;
  UPDATE private.invitations_equipe_compte
     SET etat = CASE WHEN p_accepter THEN 'acceptee' ELSE 'refusee' END,
         resolue_le = pg_catalog.clock_timestamp(), resolue_par = v_moi
   WHERE id = v_i.id;

  PERFORM private.ge_notifier_personne(v_i.decide_par, 'capacites_changees',
    pg_catalog.jsonb_build_object(CASE WHEN p_accepter THEN 'invitation_acceptee' ELSE 'invitation_refusee' END, true,
                                  'invitation_id', v_i.id),
    '/admin/equipe/collaborateurs/' || v_moi::text, p_cle::text);

  RETURN private.ge_conclure(v_geste, p_cle, v_o, 'fait', '{}'::pg_catalog.jsonb,
    pg_catalog.jsonb_build_object('invitation', v_i.id, 'accepter', p_accepter, 'accordees', v_n),
    'collaborateur', v_moi, NULL, NULL,
    pg_catalog.jsonb_build_object('invitation', v_i.id, 'accepter', p_accepter, 'accordees', v_n));
END;
$function$;

-- ============================================================
-- d. La bascule dans inviter_collaborateur (retouche par ancre)
-- ============================================================
DO $retouche$
DECLARE
  v_f regprocedure := 'public.inviter_collaborateur(text,text,text[],text,uuid)'::regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
  v_avant record;
BEGIN
  IF pg_catalog.strpos(v_def, 'ge_equipe_inviter_compte') > 0 THEN
    RAISE NOTICE 'GE-INVITER-EXISTANT : inviter_collaborateur deja retouchee';
    RETURN;
  END IF;
  SELECT p.prosecdef, p.proowner, p.proconfig, p.proacl, p.provolatile INTO v_avant
    FROM pg_catalog.pg_proc p WHERE p.oid = v_f;
  v_def := pg_temp.remplacer(v_def,
    'v_r := public.inviter_associe(v_courriel, v_nom, p_cle);',
    'IF private.ge_equipe_profil_par_courriel(v_courriel) IS NOT NULL THEN
      RETURN private.ge_equipe_inviter_compte(v_o, ''inviter_collaborateur'',
               private.ge_equipe_profil_par_courriel(v_courriel), v_caps, p_motif, p_cle, true);
    END IF;
    v_r := public.inviter_associe(v_courriel, v_nom, p_cle);',
    1, 'appel de inviter_associe');
  EXECUTE v_def;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                  WHERE p.oid = v_f AND p.prosecdef = v_avant.prosecdef AND p.proowner = v_avant.proowner
                    AND p.proconfig IS NOT DISTINCT FROM v_avant.proconfig
                    AND p.proacl IS NOT DISTINCT FROM v_avant.proacl
                    AND p.provolatile = v_avant.provolatile) THEN
    RAISE EXCEPTION 'GE-INVITER-EXISTANT : proprietaire, droits ou attributs modifies pour inviter_collaborateur';
  END IF;
  PERFORM pg_temp.empreinte(v_f, NULL);
END
$retouche$;

-- ============================================================
-- e. Le catalogue des gestes
-- ============================================================
INSERT INTO private.gestes_catalogue (nom, capacite, rubrique, description, parametres, lecture, agent, lot) VALUES
 ('chercher_invitables_equipe', 'equipe.inviter', 'equipe',
  'Chercher une personne deja inscrite (enseignant, comptable, candidat) par nom, matricule ou adresse',
  '[{"nom":"p_q","type":"text","requis":true,"sens":"nom, matricule ou adresse exacte"}]'::pg_catalog.jsonb,
  true, 'agir', 'V1-EQUIPE-INVITER-EXISTANT'),
 ('lister_invitations_comptes_existants', 'equipe.voir', 'equipe',
  'Lister les invitations des comptes deja inscrits : en attente, ou refusees depuis moins de 14 jours',
  '[]'::pg_catalog.jsonb, true, 'agir', 'V1-EQUIPE-INVITER-EXISTANT'),
 ('inviter_collaborateur_inscrit', 'equipe.inviter', 'equipe',
  'Inviter dans l''equipe une personne deja inscrite ; elle doit accepter pour recevoir les capacites',
  '[{"nom":"p_profil","type":"uuid","requis":true,"sens":"la personne deja inscrite"},{"nom":"p_capacites","type":"text[]","requis":false,"sens":"les capacites prevues ; vide pour les valeurs par defaut"},{"nom":"p_motif","type":"text","requis":true,"sens":"la raison de l''invitation"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d''idempotence"}]'::pg_catalog.jsonb,
  false, 'jamais', 'V1-EQUIPE-INVITER-EXISTANT'),
 ('revoquer_invitation_equipe_compte', 'equipe.inviter', 'equipe',
  'Revoquer l''invitation en attente d''une personne deja inscrite',
  '[{"nom":"p_invitation","type":"uuid","requis":true,"sens":"l''invitation"},{"nom":"p_motif","type":"text","requis":true,"sens":"la raison"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d''idempotence"}]'::pg_catalog.jsonb,
  false, 'jamais', 'V1-EQUIPE-INVITER-EXISTANT')
ON CONFLICT (nom) DO NOTHING;

-- ============================================================
-- f. Droits, proprietaire, commentaires, postflight
-- ============================================================
DO $droits$
DECLARE
  v_sig text;
  v_oid pg_catalog.regprocedure;
  v_cap text;
BEGIN
  FOREACH v_sig IN ARRAY ARRAY[
    'private.ge_equipe_profil_par_courriel(text)', 'private.ge_equipe_ouvrir_soi(text,uuid,jsonb)',
    'private.ge_equipe_inviter_compte(jsonb,text,uuid,text[],text,uuid,boolean)'] LOOP
    v_oid := v_sig::pg_catalog.regprocedure;
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_oid);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role, agent_ro', v_oid);
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v_oid,
      'V1-EQUIPE-INVITER-EXISTANT: guard_type=SERVER_INTERNAL; interne (DEFINER); owner=postgres; search_path=""; date=2026-11-29.');
  END LOOP;
  FOR v_sig, v_cap IN SELECT * FROM (VALUES
    ('public.chercher_invitables_equipe(text)', 'equipe.inviter'),
    ('public.lister_invitations_comptes_existants()', 'equipe.voir'),
    ('public.inviter_collaborateur_inscrit(uuid,text[],text,uuid)', 'equipe.inviter'),
    ('public.revoquer_invitation_equipe_compte(uuid,text,uuid)', 'equipe.inviter')) AS t(s, c) LOOP
    v_oid := v_sig::pg_catalog.regprocedure;
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_oid);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, service_role, agent_ro', v_oid);
    EXECUTE pg_catalog.format('GRANT EXECUTE ON FUNCTION %s TO authenticated', v_oid);
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v_oid, pg_catalog.format(
      'V1-EQUIPE-INVITER-EXISTANT: guard_type=CAPACITE:%s; DEFINER ; reponse uniforme du contrat 1.2 ; owner=postgres; search_path=""; date=2026-11-29. Must-pass: supabase/tests/scenarios_equipe_inviter_existant.sql.', v_cap));
  END LOOP;
  -- La personne invitee agit sur SON compte : aucune capacite, compte valide exige dans la fonction.
  FOREACH v_sig IN ARRAY ARRAY[
    'public.mon_invitation_equipe()', 'public.repondre_invitation_equipe(uuid,boolean,uuid)'] LOOP
    v_oid := v_sig::pg_catalog.regprocedure;
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_oid);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, service_role, agent_ro', v_oid);
    EXECUTE pg_catalog.format('GRANT EXECUTE ON FUNCTION %s TO authenticated', v_oid);
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v_oid,
      'V1-EQUIPE-INVITER-EXISTANT: guard_type=SELF_COMPTE_VALIDE (auth.uid() et app_account_valid(), ne lit et n''ecrit que l''invitation de la personne) ; DEFINER ; owner=postgres; search_path=""; date=2026-11-29. Must-pass: supabase/tests/scenarios_equipe_inviter_existant.sql.');
  END LOOP;
END
$droits$;

DO $postflight$
DECLARE
  v_oid pg_catalog.regprocedure;
BEGIN
  FOR v_oid IN
    SELECT p.oid::pg_catalog.regprocedure FROM pg_catalog.pg_proc p
      JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
     WHERE (n.nspname = 'private' AND p.proname IN ('ge_equipe_profil_par_courriel', 'ge_equipe_ouvrir_soi',
                                                    'ge_equipe_inviter_compte'))
        OR (n.nspname = 'public' AND p.proname IN ('chercher_invitables_equipe',
             'lister_invitations_comptes_existants', 'inviter_collaborateur_inscrit',
             'revoquer_invitation_equipe_compte', 'mon_invitation_equipe', 'repondre_invitation_equipe'))
  LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p WHERE p.oid = v_oid AND p.prosecdef
                     AND p.proowner = 'postgres'::pg_catalog.regrole
                     AND p.proconfig @> ARRAY['search_path=""'])
       OR pg_catalog.has_function_privilege('anon', v_oid, 'EXECUTE')
       OR pg_catalog.has_function_privilege('service_role', v_oid, 'EXECUTE')
       OR pg_catalog.has_function_privilege('agent_ro', v_oid, 'EXECUTE')
       OR pg_catalog.has_function_privilege('authenticated', v_oid, 'EXECUTE')
          <> (pg_catalog.obj_description(v_oid, 'pg_proc') NOT LIKE '%SERVER_INTERNAL%') THEN
      RAISE EXCEPTION 'GE-INVITER-EXISTANT : DEFINER, ACL ou commentaire invalide pour %', v_oid;
    END IF;
  END LOOP;
  -- Une fonction qui ecrit n'est jamais STABLE (consigne 13).
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
              WHERE p.proname IN ('inviter_collaborateur_inscrit', 'revoquer_invitation_equipe_compte',
                                  'repondre_invitation_equipe', 'ge_equipe_inviter_compte', 'ge_equipe_ouvrir_soi')
                AND p.provolatile <> 'v') THEN
    RAISE EXCEPTION 'GE-INVITER-EXISTANT : une fonction qui ecrit n''est pas VOLATILE';
  END IF;
  IF NOT (SELECT c.relrowsecurity FROM pg_catalog.pg_class c
           WHERE c.oid = 'private.invitations_equipe_compte'::pg_catalog.regclass)
     OR pg_catalog.has_table_privilege('authenticated', 'private.invitations_equipe_compte', 'SELECT')
     OR pg_catalog.has_table_privilege('anon', 'private.invitations_equipe_compte', 'SELECT') THEN
    RAISE EXCEPTION 'GE-INVITER-EXISTANT : table ouverte ou sans RLS';
  END IF;
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef(
       'public.inviter_collaborateur(text,text,text[],text,uuid)'::pg_catalog.regprocedure),
       'ge_equipe_inviter_compte') = 0 THEN
    RAISE EXCEPTION 'GE-INVITER-EXISTANT : la bascule de inviter_collaborateur est absente';
  END IF;
END
$postflight$;
