-- EQUIPE-UNE-ENTREE (30/11/2026) : une seule porte pour donner des droits a une personne de l'equipe.
-- Source : message du directeur du 30/11/2026 ("Inviter un collaborateur est un parcours de combattant [...] je pense
-- qu'il y a un doublon quelque part"), constat du pilote du 30/11 en production.
--
-- Le constat : la page Equipe avait deux formulaires. "Inviter une personne" (capacites, consentement) et "Accorder une
-- mission" (accorder_mission tout de suite, sans invitation ni acceptation ni notification). Un enseignant qui porte une
-- mission n'avait aucun chemin dans l'application pour s'en servir (mes_capacites ne parlait pas des missions).
--
-- Regles de ce lot :
--   1. les deux systemes de droits restent cote serveur : les capacites d'equipe, et la mission, seul droit sur les
--      candidatures des enseignants (CONTRAT-V1 2.3). Les barrieres des missions (mission_porteuse, mission_droit_dossier,
--      mission_acteur, et les portes de BE-2a) ne sont PAS retouchees : elles acceptent deja un porteur de mission quel
--      que soit son role (relu en production le 30/11 : lister_candidatures, voisins_candidature, lire_candidature,
--      lire_contact_candidature, capacites_candidatures ont la garde "(admin OU mission_porteuse) ET compte valide") ;
--   2. l'invitation porte aussi, si on le veut, une mission (mission non archivee, langues, etapes ; le cote est celui
--      de la personne, ecrit a l'accord). La mission choisie est gardee avec l'invitation
--      (private.invitations_equipe_mission) et accordee A L'ACCEPTATION (repondre_invitation_equipe) ou a la creation
--      du compte (chemin par adresse : declencheur sur invitations_associe), dans la meme transaction que les
--      capacites, avec mission_journal et log_sensitive_access comme accorder_mission ;
--   3. une invitation peut porter une mission SANS capacite (tableau de capacites vide) : la table des invitations d'un
--      compte exige au moins une capacite (CHECK) et ce lot n'efface rien ; une invitation "mission seule" d'un compte
--      existant vit donc dans private.invitations_equipe_mission, avec son propre etat. Les lectures et les reponses
--      d'avant la voient (mon_invitation_equipe, lister_invitations_comptes_existants, repondre_invitation_equipe,
--      revoquer_invitation_equipe_compte, chercher_invitables_equipe), par retouche ancree ;
--   4. la mission d'une invitation est reservee au super administrateur (comme accorder_mission) : `mission_reservee` ;
--   5. une personne deja dans l'equipe (capacite accordee ou mission active) ne s'invite plus (`deja_equipe`) : on change
--      ses droits depuis sa page ; la recherche le dit sur sa ligne. Les porteurs de mission entrent dans LA liste des
--      collaborateurs, avec le nom de leurs missions (lister_collaborateurs) ;
--   6. mes_capacites dit a l'application si la personne porte une mission active (`missionCandidatures`), sans fausse
--      capacite dans le catalogue ;
--   7. changer_mission : changer la mission ou le perimetre d'une attribution en un geste (retrait et accord dans la
--      meme transaction), reserve a la direction en double verification comme accorder_mission ;
--   8. (relecture du 30/11, R7) la mission d'une invitation n'est accordee que si la personne qui a invite est encore
--      direction au moment de l'accord (role admin, compte valide, non supprime, pas un compte officiel), comme la
--      garde de accorder_mission ; sinon rien n'est accorde et la reponse le dit (`invitant_indisponible`). De meme
--      (demande du pilote du 30/11), repondre_invitation_equipe ne pose les capacites d'une invitation acceptee que si
--      la personne qui a invite est encore direction : sinon rien n'est pose, l'invitation reste en attente (la personne
--      peut refuser, la direction revoquer) et la reponse dit pourquoi (`invitation_bloquee`, raison
--      `invitant_indisponible`) ;
--   9. (relecture du 30/11, R4) une mission qui ne peut pas etre accordee a l'acceptation (invitant qui n'est plus
--      direction, compte pas encore ouvert, mission archivee, genre inconnu) ne passe jamais a "acceptee" : rattachee a
--      une invitation de capacites ou par adresse, elle passe a "non_accordee" avec sa raison (la personne la lit dans la
--      reponse, la direction sur la liste des collaborateurs pendant 14 jours : `missionNonDonnee`) ; une invitation
--      "mission seule" reste en attente et la reponse le dit (`mission_non_donnee`, avec la raison) ;
--  10. (relecture du 30/11, R10) une attribution echue (fin passee) mais jamais retiree ne compte pas comme active : la
--      personne est invitable, et a l'acceptation l'attribution echue est retiree (journal "retrait", trace) puis la
--      mission accordee.
--
-- Fonctions creees : public.inviter_collaborateur_inscrit(uuid,text[],jsonb,text,uuid) et
-- public.inviter_collaborateur(text,text,text[],jsonb,text,uuid) (nouvelles signatures, sans valeur par defaut : les
-- anciennes restent pour l'ancien code, B6), public.changer_mission(uuid,uuid,jsonb,text,uuid), et des aides privees.
-- Fonctions retouchees par ancre (md5(prosrc) de production relus le 30/11, arret si l'un differe) : public.mes_capacites,
-- public.lister_collaborateurs, public.chercher_invitables_equipe, public.lister_invitations_comptes_existants,
-- public.revoquer_invitation_equipe_compte, public.mon_invitation_equipe, public.repondre_invitation_equipe,
-- private.ge_equipe_inviter_compte. Aucune n'est touchee par la PR #767 (20261210199500 a 199700).
--
-- MOTS D'EFFACEMENT : 0. Aucune donnee existante n'est modifiee a l'installation. Sans BEGIN ni COMMIT de premier
-- niveau. ASCII seulement.

-- ---------------------------------------------------------------------------
-- 0. Preflight
-- ---------------------------------------------------------------------------
DO $preflight$
DECLARE
  v_ligne record;
BEGIN
  IF pg_catalog.to_regclass('private.invitations_equipe_compte') IS NULL
     OR pg_catalog.to_regclass('private.mission_attributions') IS NULL
     OR pg_catalog.to_regclass('private.invitations_capacites') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_equipe_profil_par_courriel(text)') IS NULL
     OR pg_catalog.to_regprocedure('private.mission_perimetre_valide(jsonb,public.gender)') IS NULL
     OR pg_catalog.to_regprocedure('private.mission_porteuse()') IS NULL
     OR pg_catalog.to_regprocedure('public.inviter_associe(text,text,uuid)') IS NULL THEN
    RAISE EXCEPTION 'EQUIPE-UNE-ENTREE : installer d''abord BE-2a (20261129420000), GE-EQUIPE (20261210116000) et 20261210197000';
  END IF;
  IF pg_catalog.to_regclass('private.invitations_equipe_mission') IS NOT NULL
     OR pg_catalog.to_regprocedure('public.changer_mission(uuid,uuid,jsonb,text,uuid)') IS NOT NULL THEN
    RAISE EXCEPTION 'EQUIPE-UNE-ENTREE : deja installe';
  END IF;
  FOR v_ligne IN
    SELECT * FROM (VALUES
      ('public.mes_capacites()', '1208d9c965bd113bb5d6053bb7834451'),
      ('public.lister_collaborateurs()', '741d5d1938e4e8218d68cfac5006db36'),
      ('public.chercher_invitables_equipe(text)', '590df86d1524ac0b715660e8b32ec2a5'),
      ('public.lister_invitations_comptes_existants()', '630ac5c6048639d5331046e7286fd30c'),
      ('public.revoquer_invitation_equipe_compte(uuid,text,uuid)', '32d90da216d6cd08ddb5c858425c54ce'),
      ('public.mon_invitation_equipe()', 'b8562b6071e432327cfc828166c01d98'),
      ('public.repondre_invitation_equipe(uuid,boolean,uuid)', 'bde8f360c9637d24d849565f4e64b1e9'),
      ('private.ge_equipe_inviter_compte(jsonb,text,uuid,text[],text,uuid,boolean)', '73fbaa147df37ce4b32e1e60b93e766c'),
      -- Lues, non retouchees : la barriere des missions reste celle relue.
      ('private.mission_porteuse()', 'a4d664cfe69654a49dd006d265fd74e9'),
      ('private.mission_perimetre_valide(jsonb,public.gender)', '9fc6399e69c6bea509818d0adfd072b8'),
      ('public.accorder_mission(uuid,uuid,jsonb,timestamp with time zone,timestamp with time zone,uuid)', '8a37a49884e3453627ec787220cb1733')
    ) AS t(signature, empreinte)
  LOOP
    IF pg_catalog.to_regprocedure(v_ligne.signature) IS NULL THEN
      RAISE EXCEPTION 'EQUIPE-UNE-ENTREE : % est absente', v_ligne.signature;
    END IF;
    IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p
         WHERE p.oid = pg_catalog.to_regprocedure(v_ligne.signature))
       IS DISTINCT FROM v_ligne.empreinte THEN
      RAISE EXCEPTION 'EQUIPE-UNE-ENTREE : % n''est plus celle relue en production (md5 %), relire',
        v_ligne.signature, v_ligne.empreinte;
    END IF;
  END LOOP;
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
    RAISE EXCEPTION 'EQUIPE-UNE-ENTREE : ancre % trouvee % fois (% attendue)', p_nom, v_n, p_n;
  END IF;
  RETURN pg_catalog.replace(p_def, p_avant, p_apres);
END;
$f$;

-- L'empreinte du commentaire d'une fonction suit sa definition (si le commentaire en porte une, controle F86).
CREATE FUNCTION pg_temp.empreinte(p_f regprocedure)
RETURNS void
LANGUAGE plpgsql
AS $f$
DECLARE
  v_com text := coalesce(pg_catalog.obj_description(p_f, 'pg_proc'), '');
BEGIN
  IF v_com LIKE '%md5_functiondef=%' THEN
    v_com := pg_catalog.regexp_replace(v_com, 'md5_functiondef=[0-9A-Za-z_]+',
      'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(p_f)));
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', p_f, v_com);
  END IF;
END;
$f$;

-- Applique une definition retouchee, puis verifie que le proprietaire, les droits et les attributs n'ont pas bouge.
CREATE FUNCTION pg_temp.appliquer(p_f regprocedure, p_def text)
RETURNS void
LANGUAGE plpgsql
AS $f$
DECLARE
  v_avant record;
BEGIN
  SELECT p.prosecdef, p.proowner, p.proconfig, p.proacl, p.provolatile INTO v_avant
    FROM pg_catalog.pg_proc p WHERE p.oid = p_f;
  EXECUTE p_def;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                  WHERE p.oid = p_f AND p.prosecdef = v_avant.prosecdef AND p.proowner = v_avant.proowner
                    AND p.proconfig IS NOT DISTINCT FROM v_avant.proconfig
                    AND p.proacl IS NOT DISTINCT FROM v_avant.proacl
                    AND p.provolatile = v_avant.provolatile) THEN
    RAISE EXCEPTION 'EQUIPE-UNE-ENTREE : proprietaire, droits ou attributs modifies pour %', p_f;
  END IF;
  PERFORM pg_temp.empreinte(p_f);
END;
$f$;

-- ---------------------------------------------------------------------------
-- 1. La mission d'une invitation
-- ---------------------------------------------------------------------------
-- Une ligne par mission proposee. Trois cas, un seul a la fois :
--   * rattachee a une invitation de capacites d'un compte existant (invitation_compte) : son etat suit celui de
--     l'invitation (acceptee, refusee, revoquee, expiree), sauf une mission qui ne peut pas etre accordee a
--     l'acceptation : "non_accordee", avec sa raison, et aucune attribution ;
--   * rattachee a une invitation par adresse (invitation_associe) : accordee quand la personne cree son compte (ou
--     "non_accordee", avec sa raison) ;
--   * mission seule d'un compte existant (profile_id) : une invitation a part entiere, avec son expiration.
-- Le perimetre garde les langues et les etapes ; le cote n'y est jamais : il est ecrit a l'accord (celui de la personne).
CREATE TABLE private.invitations_equipe_mission (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  invitation_compte uuid UNIQUE REFERENCES private.invitations_equipe_compte (id),
  invitation_associe uuid UNIQUE REFERENCES public.invitations_associe (id),
  profile_id uuid REFERENCES public.profiles (id),
  mission_id uuid NOT NULL REFERENCES private.missions (id),
  perimetre jsonb NOT NULL CHECK (pg_catalog.jsonb_typeof(perimetre) = 'object' AND NOT (perimetre ? 'cote')),
  decide_par uuid NOT NULL REFERENCES public.profiles (id),
  motif text NOT NULL CHECK (pg_catalog.length(pg_catalog.btrim(motif)) BETWEEN 3 AND 500),
  cle uuid NOT NULL,
  cree_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  expire_le timestamptz,
  etat text NOT NULL DEFAULT 'en_attente'
    CHECK (etat IN ('en_attente', 'acceptee', 'refusee', 'revoquee', 'expiree', 'non_accordee')),
  resolue_le timestamptz,
  resolue_par uuid REFERENCES public.profiles (id),
  motif_resolution text,
  -- Pourquoi la mission n'a pas ete accordee (code stable, traduit par l'application), seulement pour "non_accordee".
  raison text CHECK (raison IS NULL OR raison ~ '^[a-z_]{1,40}$'),
  attribution_id uuid REFERENCES private.mission_attributions (id),
  UNIQUE (decide_par, cle),
  CONSTRAINT invitations_equipe_mission_un_cas
    CHECK (pg_catalog.num_nonnulls(invitation_compte, invitation_associe, profile_id) = 1),
  CONSTRAINT invitations_equipe_mission_resolution CHECK ((etat = 'en_attente') = (resolue_le IS NULL)),
  CONSTRAINT invitations_equipe_mission_expiration CHECK (profile_id IS NULL OR expire_le IS NOT NULL),
  CONSTRAINT invitations_equipe_mission_raison CHECK ((etat = 'non_accordee') = (raison IS NOT NULL))
);
-- Une seule invitation "mission seule" en attente par personne.
CREATE UNIQUE INDEX invitations_equipe_mission_attente
  ON private.invitations_equipe_mission (profile_id) WHERE etat = 'en_attente' AND profile_id IS NOT NULL;
CREATE INDEX invitations_equipe_mission_recentes ON private.invitations_equipe_mission (cree_le DESC);
-- Les missions non accordees d'une personne (resolue_par est la personne qui a accepte ou cree son compte).
CREATE INDEX invitations_equipe_mission_non_accordees
  ON private.invitations_equipe_mission (resolue_par, resolue_le DESC) WHERE etat = 'non_accordee';
ALTER TABLE private.invitations_equipe_mission ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.invitations_equipe_mission FROM PUBLIC, anon, authenticated, service_role, agent_ro;

-- ---------------------------------------------------------------------------
-- 2. Aides privees (aucun EXECUTE pour les roles de l'API)
-- ---------------------------------------------------------------------------

-- Vrai : la personne porte une mission active (attribution non retiree, non echue, mission non archivee).
CREATE FUNCTION private.ge_equipe_porte_mission(p_profil uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT EXISTS (
    SELECT 1
      FROM private.mission_attributions a
      JOIN private.missions m ON m.id = a.mission_id
     WHERE a.profile_id = p_profil AND a.retiree_le IS NULL AND m.archivee_le IS NULL
       AND (a.fin IS NULL OR a.fin > pg_catalog.now()));
$function$;

-- Vrai : la personne est deja dans l'equipe (une capacite accordee, ou une mission active).
CREATE FUNCTION private.ge_equipe_membre(p_profil uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT EXISTS (SELECT 1 FROM private.capacites_accordees g
                  WHERE g.profile_id = p_profil AND g.effet = 'accordee' AND g.close_le IS NULL)
      OR private.ge_equipe_porte_mission(p_profil);
$function$;

-- Le nom des missions actives d'une personne (pour la liste des collaborateurs).
CREATE FUNCTION private.ge_equipe_missions_noms(p_profil uuid)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce(pg_catalog.jsonb_agg(m.nom ORDER BY a.cree_le, a.id), '[]'::pg_catalog.jsonb)
    FROM private.mission_attributions a
    JOIN private.missions m ON m.id = a.mission_id
   WHERE a.profile_id = p_profil AND a.retiree_le IS NULL AND m.archivee_le IS NULL
     AND (a.fin IS NULL OR a.fin > pg_catalog.now());
$function$;

-- La derniere mission proposee a la personne et non accordee a son acceptation (relecture du 30/11, R4), lue pendant
-- 14 jours (comme une invitation refusee), et plus du tout des que la personne porte cette mission : {"nom", "raison",
-- "le"}, ou NULL.
CREATE FUNCTION private.ge_equipe_mission_non_donnee(p_profil uuid)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT pg_catalog.jsonb_build_object('nom', m.nom, 'raison', i.raison, 'le', i.resolue_le)
    FROM private.invitations_equipe_mission i
    JOIN private.missions m ON m.id = i.mission_id
   WHERE i.etat = 'non_accordee' AND i.resolue_par = p_profil
     AND i.resolue_le > pg_catalog.now() - pg_catalog.make_interval(days => 14)
     AND NOT EXISTS (SELECT 1 FROM private.mission_attributions a
                      WHERE a.mission_id = i.mission_id AND a.profile_id = p_profil AND a.retiree_le IS NULL
                        AND (a.fin IS NULL OR a.fin > pg_catalog.now()))
   ORDER BY i.resolue_le DESC, i.id
   LIMIT 1;
$function$;

-- La mission proposee par une ligne d'invitation : nom, gestes, langues, etapes (jamais de code montre tel quel).
CREATE FUNCTION private.ge_equipe_mission_json(p_id uuid)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT pg_catalog.jsonb_build_object(
           'id', i.id, 'mission', i.mission_id, 'nom', m.nom, 'gestes', pg_catalog.to_jsonb(m.gestes),
           'langues', coalesce(i.perimetre -> 'langues', '[]'::pg_catalog.jsonb),
           'etapes', coalesce(i.perimetre -> 'etapes', '[]'::pg_catalog.jsonb),
           'archivee', m.archivee_le IS NOT NULL)
    FROM private.invitations_equipe_mission i
    JOIN private.missions m ON m.id = i.mission_id
   WHERE i.id = p_id;
$function$;

-- La mission rattachee a une invitation de capacites (p_compte) ou par adresse (p_associe), ou NULL.
CREATE FUNCTION private.ge_equipe_mission_prevue(p_compte uuid, p_associe uuid)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT private.ge_equipe_mission_json(i.id)
    FROM private.invitations_equipe_mission i
   WHERE (p_compte IS NOT NULL AND i.invitation_compte = p_compte)
      OR (p_associe IS NOT NULL AND i.invitation_associe = p_associe)
   ORDER BY i.cree_le DESC
   LIMIT 1;
$function$;

-- Vrai : une invitation attend la reponse de la personne (capacites, ou mission seule).
CREATE FUNCTION private.ge_equipe_invitation_en_attente(p_profil uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT EXISTS (SELECT 1 FROM private.invitations_equipe_compte i
                  WHERE i.profile_id = p_profil AND i.etat = 'en_attente' AND i.expire_le > pg_catalog.now())
      OR EXISTS (SELECT 1 FROM private.invitations_equipe_mission m
                  WHERE m.profile_id = p_profil AND m.etat = 'en_attente' AND m.expire_le > pg_catalog.now());
$function$;

-- L'invitation "mission seule" en attente de la personne, de la forme de mon_invitation_equipe, ou NULL.
CREATE FUNCTION private.ge_equipe_ma_mission_seule(p_profil uuid)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT pg_catalog.jsonb_build_object(
           'id', i.id, 'expireLe', i.expire_le, 'capacites', '[]'::pg_catalog.jsonb,
           'invitePar', private.ge_equipe_prenom(i.decide_par), 'mission', private.ge_equipe_mission_json(i.id))
    FROM private.invitations_equipe_mission i
   WHERE i.profile_id = p_profil AND i.etat = 'en_attente' AND i.expire_le > pg_catalog.now()
   ORDER BY i.cree_le DESC
   LIMIT 1;
$function$;

-- Les invitations "mission seule", de la forme de lister_invitations_comptes_existants (en attente, ou refusees depuis
-- moins de 14 jours). Appelee seulement par cette lecture, apres sa garde.
CREATE FUNCTION private.ge_equipe_missions_seules_listees()
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
           'id', i.id, 'profil', i.profile_id, 'prenom', p.first_name, 'nom', p.last_name,
           'role', p.role::text, 'etat', i.etat, 'expireLe', i.expire_le, 'resolueLe', i.resolue_le,
           'capacitesPrevues', '[]'::pg_catalog.jsonb, 'mission', private.ge_equipe_mission_json(i.id))
         ORDER BY i.cree_le DESC, i.id), '[]'::pg_catalog.jsonb)
    FROM private.invitations_equipe_mission i
    JOIN public.profiles p ON p.id = i.profile_id
   WHERE i.profile_id IS NOT NULL
     AND ((i.etat = 'en_attente' AND i.expire_le > pg_catalog.now())
          OR (i.etat = 'refusee'
              AND i.resolue_le > pg_catalog.now() - pg_catalog.make_interval(days => 14)));
$function$;

-- Lit la mission demandee par l'ecran : {"mission": uuid, "langues": [...], "etapes": [...]} ; des listes vides valent
-- "sans limite". Rend {"mission": uuid, "perimetre": {...}} (sans cote), ou {"refus": code, "params": {...}}, ou NULL.
CREATE FUNCTION private.ge_equipe_mission_preparer(p_mission jsonb)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_id uuid;
  v_p jsonb := '{}'::pg_catalog.jsonb;
  v_k text;
  v_invalide jsonb := pg_catalog.jsonb_build_object('refus', 'parametre_invalide',
                        'params', pg_catalog.jsonb_build_object('champ', 'mission'));
BEGIN
  IF p_mission IS NULL OR pg_catalog.jsonb_typeof(p_mission) = 'null' THEN
    RETURN NULL;
  END IF;
  IF pg_catalog.jsonb_typeof(p_mission) <> 'object' THEN
    RETURN v_invalide;
  END IF;
  FOR v_k IN SELECT k FROM pg_catalog.jsonb_object_keys(p_mission) AS k LOOP
    IF v_k NOT IN ('mission', 'langues', 'etapes') THEN
      RETURN v_invalide;
    END IF;
  END LOOP;
  IF pg_catalog.jsonb_typeof(p_mission -> 'mission') IS DISTINCT FROM 'string'
     OR (p_mission ->> 'mission') !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    RETURN v_invalide;
  END IF;
  v_id := (p_mission ->> 'mission')::uuid;
  IF NOT EXISTS (SELECT 1 FROM private.missions m WHERE m.id = v_id AND m.archivee_le IS NULL) THEN
    RETURN pg_catalog.jsonb_build_object('refus', 'mission_indisponible', 'params', '{}'::pg_catalog.jsonb);
  END IF;
  FOREACH v_k IN ARRAY ARRAY['langues', 'etapes'] LOOP
    IF p_mission ? v_k THEN
      IF pg_catalog.jsonb_typeof(p_mission -> v_k) IS DISTINCT FROM 'array' THEN
        RETURN pg_catalog.jsonb_build_object('refus', 'parametre_invalide',
                 'params', pg_catalog.jsonb_build_object('champ', 'perimetre'));
      END IF;
      IF pg_catalog.jsonb_array_length(p_mission -> v_k) > 0 THEN
        v_p := v_p || pg_catalog.jsonb_build_object(v_k, p_mission -> v_k);
      END IF;
    END IF;
  END LOOP;
  -- Les valeurs se controlent comme a l'accord (le cote ajoute ici n'est pas garde).
  BEGIN
    PERFORM private.mission_perimetre_valide(v_p, 'male'::public.gender);
  EXCEPTION WHEN invalid_parameter_value THEN
    RETURN pg_catalog.jsonb_build_object('refus', 'parametre_invalide',
             'params', pg_catalog.jsonb_build_object('champ', 'perimetre'));
  END;
  RETURN pg_catalog.jsonb_build_object('mission', v_id, 'perimetre', v_p);
END;
$function$;

-- Pourquoi une personne ne peut pas etre invitee (code), ou NULL. Memes regles que private.ge_equipe_inviter_compte.
CREATE FUNCTION private.ge_equipe_refus_invitable(p_profil uuid, p_acteur uuid)
RETURNS text
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_p public.profiles;
BEGIN
  IF p_profil IS NULL THEN
    RETURN 'parametre_invalide';
  END IF;
  IF p_profil = p_acteur THEN
    RETURN 'soi_meme';
  END IF;
  SELECT p.* INTO v_p FROM public.profiles p
   WHERE p.id = p_profil AND p.deleted_at IS NULL
     AND NOT EXISTS (SELECT 1 FROM private.comptes_officiels o WHERE o.profile_id = p.id);
  IF NOT FOUND THEN
    RETURN 'introuvable';
  END IF;
  IF v_p.role::text IN ('guardian', 'student') THEN
    RETURN 'compte_famille';
  END IF;
  IF v_p.role::text NOT IN ('teacher', 'accountant') THEN
    RETURN 'compte_existant';
  END IF;
  IF v_p.account_status::text NOT IN ('active', 'provisional_active')
     OR (v_p.access_until IS NOT NULL AND v_p.access_until <= pg_catalog.now()) THEN
    IF EXISTS (SELECT 1 FROM public.candidatures c WHERE c.profile_id = p_profil AND c.etape <> 'confirmee') THEN
      RETURN 'candidat_pas_admis';
    END IF;
    RETURN 'compte_pas_actif';
  END IF;
  RETURN NULL;
END;
$function$;

-- Vrai : la personne est encore direction (role admin, compte valide, non supprime, pas un compte officiel), comme la
-- garde de accorder_mission et ge_acteur. Rien n'est pose a l'acceptation d'une invitation au nom d'une direction dont
-- le compte est ferme (relecture du 30/11 : R7, et les capacites de repondre_invitation_equipe).
CREATE FUNCTION private.ge_equipe_direction_valide(p_profil uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT EXISTS (SELECT 1 FROM public.profiles d
                  WHERE d.id = p_profil AND d.deleted_at IS NULL AND d.role = 'admin'::public.app_role
                    AND d.account_status IN ('active'::public.account_status,
                                             'provisional_active'::public.account_status)
                    AND (d.access_until IS NULL OR d.access_until > pg_catalog.now())
                    AND NOT EXISTS (SELECT 1 FROM private.comptes_officiels o WHERE o.profile_id = d.id));
$function$;

-- Accorde la mission d'une ligne d'invitation a la personne qui accepte (ou qui cree son compte), comme
-- accorder_mission : attribution, mission_journal (evenement "accord"), log_sensitive_access. L'auteur de l'accord est
-- la personne qui a invite (decide_par) : elle doit etre encore direction au moment de l'accord (role admin, compte
-- valide, non supprime, pas un compte officiel), comme la garde de accorder_mission (relecture du 30/11, R7). Une
-- attribution echue (fin passee) mais jamais retiree ne compte pas : elle est retiree ici, comme retirer_mission
-- (journal "retrait", trace), puis la mission est accordee (R10). Rend {"accordee": true, "attribution": id} ou
-- {"accordee": false, "raison": code} (rien n'est ecrit dans ce cas).
CREATE FUNCTION private.ge_equipe_mission_accorder(p_invitation uuid, p_profil uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_i private.invitations_equipe_mission;
  v_genre public.gender;
  v_perimetre jsonb;
  v_debut timestamptz := pg_catalog.clock_timestamp();
  v_motif_echue text := 'Attribution echue, retiree a l''acceptation d''une nouvelle invitation';
  v_echue private.mission_attributions%ROWTYPE;
  v_id uuid;
BEGIN
  SELECT i.* INTO v_i FROM private.invitations_equipe_mission i WHERE i.id = p_invitation;
  IF NOT FOUND THEN
    RETURN pg_catalog.jsonb_build_object('accordee', false, 'raison', 'introuvable');
  END IF;
  -- L'auteur de l'accord est encore direction, comme la garde de accorder_mission au moment de l'accord.
  IF NOT private.ge_equipe_direction_valide(v_i.decide_par) THEN
    RETURN pg_catalog.jsonb_build_object('accordee', false, 'raison', 'invitant_indisponible');
  END IF;
  IF NOT EXISTS (SELECT 1 FROM private.missions m WHERE m.id = v_i.mission_id AND m.archivee_le IS NULL) THEN
    RETURN pg_catalog.jsonb_build_object('accordee', false, 'raison', 'mission_indisponible');
  END IF;
  -- Memes comptes que accorder_mission : actif, role de personnel admis.
  SELECT p.gender INTO v_genre FROM public.profiles p
   WHERE p.id = p_profil AND p.deleted_at IS NULL AND p.account_status = 'active'::public.account_status
     AND p.role IN ('teacher'::public.app_role, 'accountant'::public.app_role, 'associe'::public.app_role);
  IF NOT FOUND THEN
    RETURN pg_catalog.jsonb_build_object('accordee', false, 'raison', 'compte_pas_actif');
  END IF;
  IF v_genre IS NULL THEN
    RETURN pg_catalog.jsonb_build_object('accordee', false, 'raison', 'genre_inconnu');
  END IF;
  BEGIN
    v_perimetre := private.mission_perimetre_valide(v_i.perimetre, v_genre);
  EXCEPTION WHEN invalid_parameter_value THEN
    RETURN pg_catalog.jsonb_build_object('accordee', false, 'raison', 'parametre_invalide');
  END;
  -- Deja porteuse de cette mission : une attribution active seulement (une attribution echue ne compte pas).
  IF EXISTS (SELECT 1 FROM private.mission_attributions a
              WHERE a.mission_id = v_i.mission_id AND a.profile_id = p_profil AND a.retiree_le IS NULL
                AND (a.fin IS NULL OR a.fin > v_debut)) THEN
    RETURN pg_catalog.jsonb_build_object('accordee', false, 'raison', 'deja_accordee');
  END IF;
  -- Une attribution echue mais jamais retiree occupe encore la place (index d'unicite) : elle est retiree ici, au nom
  -- de la direction qui accorde la nouvelle, comme retirer_mission.
  UPDATE private.mission_attributions
     SET retiree_le = v_debut, retiree_par = v_i.decide_par, motif_retrait = v_motif_echue, cle_retrait = v_i.id
   WHERE mission_id = v_i.mission_id AND profile_id = p_profil AND retiree_le IS NULL
     AND fin IS NOT NULL AND fin <= v_debut
  RETURNING * INTO v_echue;
  IF FOUND THEN
    INSERT INTO private.mission_journal (mission_id, attribution_id, evenement, acteur_id, payload)
    VALUES (v_echue.mission_id, v_echue.id, 'retrait', v_i.decide_par,
            pg_catalog.jsonb_build_object('profil', p_profil, 'motif', v_motif_echue, 'echue', true,
                                          'fin', v_echue.fin, 'invitation', v_i.id));
    PERFORM public.log_sensitive_access('mission_retiree', 'private.mission_attributions', v_echue.id::text,
      pg_catalog.jsonb_build_object('profil', p_profil, 'motif', v_motif_echue, 'echue', true,
                                    'invitation', v_i.id));
  END IF;
  INSERT INTO private.mission_attributions (mission_id, profile_id, accorde_par, debut, fin, perimetre, cle_accord)
  VALUES (v_i.mission_id, p_profil, v_i.decide_par, v_debut, NULL, v_perimetre, v_i.id)
  RETURNING id INTO v_id;
  INSERT INTO private.mission_journal (mission_id, attribution_id, evenement, acteur_id, payload)
  VALUES (v_i.mission_id, v_id, 'accord', v_i.decide_par,
          pg_catalog.jsonb_build_object('profil', p_profil, 'perimetre', v_perimetre, 'debut', v_debut, 'fin', NULL,
                                        'invitation', v_i.id, 'accepteePar', p_profil));
  PERFORM public.log_sensitive_access('mission_accordee', 'private.mission_attributions', v_id::text,
    pg_catalog.jsonb_build_object('profil', p_profil, 'mission', v_i.mission_id, 'perimetre', v_perimetre,
                                  'debut', v_debut, 'fin', NULL, 'invitation', v_i.id, 'accordePar', v_i.decide_par));
  UPDATE private.invitations_equipe_mission SET attribution_id = v_id WHERE id = v_i.id;
  RETURN pg_catalog.jsonb_build_object('accordee', true, 'attribution', v_id);
END;
$function$;

-- Resout la mission rattachee a une invitation (p_compte : capacites d'un compte existant ; p_associe : par adresse) :
-- refusee avec l'invitation ; a l'acceptation, "acceptee" seulement si la mission est accordee (ou deja portee), sinon
-- "non_accordee" avec sa raison, sans attribution (relecture du 30/11, R4). Rend NULL s'il n'y a pas de mission
-- rattachee en attente.
CREATE FUNCTION private.ge_equipe_mission_resoudre(p_compte uuid, p_associe uuid, p_accepter boolean, p_par uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_i private.invitations_equipe_mission;
  v_r jsonb;
  v_ok boolean := false;
BEGIN
  SELECT i.* INTO v_i FROM private.invitations_equipe_mission i
   WHERE ((p_compte IS NOT NULL AND i.invitation_compte = p_compte)
          OR (p_associe IS NOT NULL AND i.invitation_associe = p_associe))
     AND i.etat = 'en_attente'
   FOR UPDATE;
  IF NOT FOUND THEN
    RETURN NULL;
  END IF;
  IF p_accepter THEN
    v_r := private.ge_equipe_mission_accorder(v_i.id, p_par);
    v_ok := coalesce((v_r ->> 'accordee')::boolean, false) OR coalesce(v_r ->> 'raison' = 'deja_accordee', false);
  END IF;
  UPDATE private.invitations_equipe_mission
     SET etat = CASE WHEN NOT p_accepter THEN 'refusee' WHEN v_ok THEN 'acceptee' ELSE 'non_accordee' END,
         raison = CASE WHEN p_accepter AND NOT v_ok THEN coalesce(v_r ->> 'raison', 'etat_incompatible') END,
         resolue_le = pg_catalog.clock_timestamp(), resolue_par = p_par
   WHERE id = v_i.id;
  RETURN pg_catalog.jsonb_build_object('invitation', v_i.id, 'mission', v_i.mission_id,
                                       'nom', (SELECT m.nom FROM private.missions m WHERE m.id = v_i.mission_id))
         || coalesce(v_r, pg_catalog.jsonb_build_object('accordee', false));
END;
$function$;

-- La revocation d'une invitation de capacites revoque sa mission rattachee.
CREATE FUNCTION private.ge_equipe_mission_clore(p_compte uuid, p_par uuid, p_motif text)
RETURNS void
LANGUAGE sql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
  UPDATE private.invitations_equipe_mission
     SET etat = 'revoquee', resolue_le = pg_catalog.clock_timestamp(), resolue_par = p_par,
         motif_resolution = pg_catalog.btrim(p_motif)
   WHERE invitation_compte = p_compte AND etat = 'en_attente';
$function$;

-- La reponse de la personne a une invitation "mission seule" (appelee par repondre_invitation_equipe, geste deja ouvert
-- pour la personne elle-meme et verrou deja pris).
CREATE FUNCTION private.ge_equipe_repondre_mission_seule(
  p_geste text, p_o jsonb, p_moi uuid, p_invitation uuid, p_accepter boolean, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_i private.invitations_equipe_mission;
  v_r jsonb;
BEGIN
  SELECT i.* INTO v_i FROM private.invitations_equipe_mission i
   WHERE i.id = p_invitation AND i.profile_id = p_moi FOR UPDATE;
  IF NOT FOUND THEN
    RETURN private.ge_refuser(p_geste, p_o, 'introuvable', pg_catalog.jsonb_build_object('cible', 'invitation'),
                              'collaborateur', p_moi);
  END IF;
  IF v_i.etat <> 'en_attente' THEN
    RETURN private.ge_refuser(p_geste, p_o, 'invitation_close', pg_catalog.jsonb_build_object('etat', v_i.etat),
                              'collaborateur', p_moi);
  END IF;
  IF v_i.expire_le <= pg_catalog.now() THEN
    RETURN private.ge_refuser(p_geste, p_o, 'invitation_expiree', '{}'::pg_catalog.jsonb, 'collaborateur', p_moi);
  END IF;
  IF p_accepter THEN
    v_r := private.ge_equipe_mission_accorder(v_i.id, p_moi);
    -- Rien n'a pu etre accorde (invitant qui n'est plus direction, mission archivee entre-temps, compte pas encore
    -- ouvert...) : l'invitation reste en attente, la personne peut refuser, la direction peut revoquer ; la reponse dit
    -- pourquoi, d'un seul code (relecture du 30/11, R4 et R7). Deja porteuse de cette mission : l'acceptation vaut.
    IF NOT coalesce((v_r ->> 'accordee')::boolean, false) AND v_r ->> 'raison' IS DISTINCT FROM 'deja_accordee' THEN
      RETURN private.ge_refuser(p_geste, p_o, 'mission_non_donnee',
        pg_catalog.jsonb_build_object('raison', coalesce(v_r ->> 'raison', 'etat_incompatible')),
        'collaborateur', p_moi);
    END IF;
  END IF;
  UPDATE private.invitations_equipe_mission
     SET etat = CASE WHEN p_accepter THEN 'acceptee' ELSE 'refusee' END,
         resolue_le = pg_catalog.clock_timestamp(), resolue_par = p_moi
   WHERE id = v_i.id;
  PERFORM private.ge_notifier_personne(v_i.decide_par, 'capacites_changees',
    pg_catalog.jsonb_build_object(CASE WHEN p_accepter THEN 'invitation_acceptee' ELSE 'invitation_refusee' END, true,
                                  'invitation_id', v_i.id, 'mission', true),
    '/admin/equipe/collaborateurs/' || p_moi::text, p_cle::text);
  RETURN private.ge_conclure(p_geste, p_cle, p_o, 'fait', '{}'::pg_catalog.jsonb,
    pg_catalog.jsonb_build_object('invitation', v_i.id, 'accepter', p_accepter, 'accordees', 0,
                                  'mission', coalesce(v_r, pg_catalog.jsonb_build_object('accordee', false))),
    'collaborateur', p_moi, NULL, NULL,
    pg_catalog.jsonb_build_object('invitation', v_i.id, 'accepter', p_accepter, 'missionSeule', true));
END;
$function$;

-- La revocation d'une invitation "mission seule" (appelee par revoquer_invitation_equipe_compte, geste deja ouvert et
-- double verification deja controlee).
CREATE FUNCTION private.ge_equipe_revoquer_mission_seule(p_o jsonb, p_invitation uuid, p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_geste text := 'revoquer_invitation_equipe_compte';
  v_i private.invitations_equipe_mission;
BEGIN
  SELECT i.* INTO v_i FROM private.invitations_equipe_mission i
   WHERE i.id = p_invitation AND i.profile_id IS NOT NULL FOR UPDATE;
  IF NOT FOUND THEN
    RETURN private.ge_refuser(v_geste, p_o, 'introuvable', pg_catalog.jsonb_build_object('cible', 'invitation'),
                              'collaborateur', NULL);
  END IF;
  IF v_i.etat <> 'en_attente' THEN
    RETURN private.ge_refuser(v_geste, p_o, 'invitation_close', pg_catalog.jsonb_build_object('etat', v_i.etat),
                              'collaborateur', v_i.profile_id);
  END IF;
  UPDATE private.invitations_equipe_mission
     SET etat = 'revoquee', resolue_le = pg_catalog.clock_timestamp(),
         resolue_par = (p_o ->> 'acteur')::uuid, motif_resolution = pg_catalog.btrim(p_motif)
   WHERE id = v_i.id;
  RETURN private.ge_conclure(v_geste, p_cle, p_o, 'fait', '{}'::pg_catalog.jsonb,
    pg_catalog.jsonb_build_object('invitation', v_i.id), 'collaborateur', v_i.profile_id, NULL, p_motif,
    pg_catalog.jsonb_build_object('invitation', v_i.id, 'missionSeule', true));
END;
$function$;

-- Inviter un compte existant (enseignant, comptable) avec, si on le veut, une mission. `p_o` est l'ouverture du geste
-- (deja ouvert, double verification deja controlee). p_capacites : NULL = les valeurs par defaut ; tableau vide = aucune
-- capacite (permis seulement avec une mission). p_basculee : la personne a ete trouvee par son adresse.
CREATE FUNCTION private.ge_equipe_inviter_mission(
  p_o jsonb, p_geste text, p_profil uuid, p_capacites text[], p_mission jsonb, p_motif text, p_cle uuid,
  p_basculee boolean)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_acteur uuid := (p_o ->> 'acteur')::uuid;
  v_super boolean := coalesce((SELECT a.super_admin FROM private.ge_acteur() a), false);
  v_refus text;
  v_m jsonb;
  v_genre public.gender;
  v_role text;
  v_r jsonb;
  v_inv uuid;
  v_exp timestamptz;
  v_mi uuid;
BEGIN
  v_refus := private.ge_equipe_refus_invitable(p_profil, v_acteur);
  IF v_refus IS NOT NULL THEN
    RETURN private.ge_refuser(p_geste, p_o, v_refus,
      CASE v_refus WHEN 'introuvable' THEN pg_catalog.jsonb_build_object('cible', 'collaborateur')
                   WHEN 'parametre_invalide' THEN pg_catalog.jsonb_build_object('champ', 'profil')
                   ELSE '{}'::pg_catalog.jsonb END,
      'collaborateur', p_profil);
  END IF;
  PERFORM private.ge_equipe_verrouiller(p_profil);
  -- Une personne deja dans l'equipe : on change ses droits depuis sa page, on ne l'invite pas.
  IF private.ge_equipe_membre(p_profil) THEN
    RETURN private.ge_refuser(p_geste, p_o, 'deja_equipe', '{}'::pg_catalog.jsonb, 'collaborateur', p_profil);
  END IF;
  IF private.ge_equipe_invitation_en_attente(p_profil) THEN
    RETURN private.ge_refuser(p_geste, p_o, 'deja_invite', '{}'::pg_catalog.jsonb, 'collaborateur', p_profil);
  END IF;

  v_m := private.ge_equipe_mission_preparer(p_mission);
  IF v_m IS NULL THEN
    -- Sans mission : l'invitation des capacites d'avant, telle quelle. Une liste vide n'invite a rien.
    IF p_capacites IS NOT NULL AND pg_catalog.cardinality(p_capacites) = 0 THEN
      RETURN private.ge_refuser(p_geste, p_o, 'parametre_invalide', pg_catalog.jsonb_build_object('champ', 'capacites'),
                                'collaborateur', p_profil);
    END IF;
    RETURN private.ge_equipe_inviter_compte(p_o, p_geste, p_profil, p_capacites, p_motif, p_cle, p_basculee);
  END IF;
  -- La mission : le seul droit sur les candidatures, reserve au super administrateur (comme accorder_mission).
  IF NOT v_super THEN
    RETURN private.ge_refuser(p_geste, p_o, 'mission_reservee', '{}'::pg_catalog.jsonb, 'collaborateur', p_profil);
  END IF;
  IF v_m ? 'refus' THEN
    RETURN private.ge_refuser(p_geste, p_o, v_m ->> 'refus', coalesce(v_m -> 'params', '{}'::pg_catalog.jsonb),
                              'collaborateur', p_profil);
  END IF;
  SELECT p.gender, p.role::text INTO v_genre, v_role FROM public.profiles p WHERE p.id = p_profil;
  IF v_genre IS NULL THEN
    RETURN private.ge_refuser(p_geste, p_o, 'genre_inconnu', '{}'::pg_catalog.jsonb, 'collaborateur', p_profil);
  END IF;

  IF p_capacites IS NOT NULL AND pg_catalog.cardinality(p_capacites) = 0 THEN
    -- Mission seule : une invitation a part entiere (la table des capacites exige au moins une capacite).
    UPDATE private.invitations_equipe_mission
       SET etat = 'expiree', resolue_le = pg_catalog.clock_timestamp()
     WHERE profile_id = p_profil AND etat = 'en_attente' AND expire_le <= pg_catalog.now();
    v_exp := pg_catalog.now() + pg_catalog.make_interval(days =>
               greatest(1, public.app_config_int('recrutement.invitation_duree_jours', 14)));
    INSERT INTO private.invitations_equipe_mission (profile_id, mission_id, perimetre, decide_par, motif, cle, expire_le)
    VALUES (p_profil, (v_m ->> 'mission')::uuid, v_m -> 'perimetre', v_acteur, pg_catalog.btrim(p_motif), p_cle, v_exp)
    RETURNING id INTO v_mi;
    PERFORM private.ge_notifier_personne(p_profil, 'capacites_changees',
      pg_catalog.jsonb_build_object('invitation', true, 'invitation_id', v_mi, 'mission', true),
      CASE WHEN v_role = 'teacher' THEN '/enseignant/journee' ELSE '/comptable/tresorerie/paiements-familles' END,
      p_cle::text);
    RETURN private.ge_conclure(p_geste, p_cle, p_o, 'fait', '{}'::pg_catalog.jsonb,
      pg_catalog.jsonb_build_object('invitation', v_mi, 'expireLe', v_exp, 'profil', p_profil,
                                    'basculee', coalesce(p_basculee, false), 'mission', v_m -> 'mission'),
      'collaborateur', p_profil, NULL, p_motif,
      pg_catalog.jsonb_build_object('capacites', 0, 'compteExistant', true, 'basculee', coalesce(p_basculee, false),
                                    'invitation', v_mi, 'missionSeule', true, 'mission', v_m -> 'mission'));
  END IF;

  -- Des capacites ET une mission : l'invitation des capacites (inchangee, elle conclut le geste), puis la mission
  -- rattachee, dans la meme transaction.
  v_r := private.ge_equipe_inviter_compte(p_o, p_geste, p_profil, p_capacites, p_motif, p_cle, p_basculee);
  IF NOT coalesce((v_r ->> 'ok')::boolean, false) THEN
    RETURN v_r;
  END IF;
  v_inv := (v_r #>> '{donnees,invitation}')::uuid;
  INSERT INTO private.invitations_equipe_mission (invitation_compte, mission_id, perimetre, decide_par, motif, cle,
                                                  expire_le)
  SELECT v_inv, (v_m ->> 'mission')::uuid, v_m -> 'perimetre', v_acteur, pg_catalog.btrim(p_motif), p_cle, i.expire_le
    FROM private.invitations_equipe_compte i WHERE i.id = v_inv;
  RETURN v_r;
END;
$function$;

-- Le declencheur du chemin par adresse : quand la personne cree son compte (invitations_associe.utilisee_par est pose
-- par inscrire_associe_invite), la mission rattachee lui est accordee, dans la meme transaction. Une mission qui ne peut
-- plus etre accordee (archivee entre-temps, genre inconnu) n'empeche pas l'inscription : le journal le dit.
CREATE FUNCTION private.ge_equipe_invitation_mission_appliquer()
RETURNS trigger
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_r jsonb;
  v_par uuid;
  v_motif text;
BEGIN
  SELECT i.decide_par, i.motif INTO v_par, v_motif FROM private.invitations_equipe_mission i
   WHERE i.invitation_associe = NEW.id AND i.etat = 'en_attente';
  IF NOT FOUND THEN
    RETURN NULL;
  END IF;
  v_r := private.ge_equipe_mission_resoudre(NULL, NEW.id, true, NEW.utilisee_par);
  INSERT INTO private.ge_journal (geste, acteur_id, cible_type, cible_id, issue, code, motif, details)
  VALUES ('inviter_collaborateur', v_par, 'collaborateur', NEW.utilisee_par, 'fait',
          CASE WHEN coalesce((v_r ->> 'accordee')::boolean, false) THEN 'mission_posee' ELSE 'mission_non_posee' END,
          v_motif, coalesce(v_r, '{}'::pg_catalog.jsonb));
  RETURN NULL;
END;
$function$;

CREATE TRIGGER ge_equipe_invitation_mission
  AFTER UPDATE OF utilisee_par ON public.invitations_associe
  FOR EACH ROW
  WHEN (OLD.utilisee_par IS NULL AND NEW.utilisee_par IS NOT NULL)
  EXECUTE FUNCTION private.ge_equipe_invitation_mission_appliquer();

-- ---------------------------------------------------------------------------
-- 3. Les portes publiques
-- ---------------------------------------------------------------------------

-- 3.1 Inviter une personne deja inscrite, avec une mission facultative. Nouvelle signature (sans valeur par defaut, pour
-- que PostgREST ne confonde jamais les deux) ; l'ancienne reste pour l'ancien code.
CREATE FUNCTION public.inviter_collaborateur_inscrit(
  p_profil uuid, p_capacites text[], p_mission jsonb, p_motif text, p_cle uuid)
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
    SELECT coalesce(pg_catalog.array_agg(DISTINCT x ORDER BY x), ARRAY[]::text[]) INTO v_caps
      FROM pg_catalog.unnest(p_capacites) AS x WHERE x IS NOT NULL;
  END IF;
  v_o := private.ge_ouvrir('inviter_collaborateur_inscrit', p_cle,
           pg_catalog.jsonb_build_object('profil', p_profil, 'capacites', pg_catalog.to_jsonb(v_caps),
                                         'mission', p_mission), p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  IF coalesce(public.app_aal(), '') <> 'aal2' THEN
    RETURN private.ge_refuser('inviter_collaborateur_inscrit', v_o, 'double_verification_requise',
                              '{}'::pg_catalog.jsonb, 'collaborateur', p_profil);
  END IF;
  RETURN private.ge_equipe_inviter_mission(v_o, 'inviter_collaborateur_inscrit', p_profil, v_caps, p_mission, p_motif,
                                           p_cle, false);
END;
$function$;

-- 3.2 Inviter par adresse, avec une mission facultative. L'adresse d'un compte existant bascule vers l'invitation du
-- compte (comme avant). Une nouvelle personne recoit l'invitation par adresse (inviter_associe, comme avant) ; ses
-- capacites prevues (tableau vide : aucune) et sa mission lui sont posees a la creation de son compte.
CREATE FUNCTION public.inviter_collaborateur(
  p_courriel text, p_nom text, p_capacites text[], p_mission jsonb, p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_courriel text := pg_catalog.lower(pg_catalog.btrim(coalesce(p_courriel, '')));
  v_nom text := nullif(pg_catalog.btrim(coalesce(p_nom, '')), '');
  v_caps text[];
  v_o jsonb;
  v_acteur uuid;
  v_super boolean;
  v_profil uuid;
  v_m jsonb;
  v_c text;
  v_refus text;
  v_r jsonb;
  v_inv uuid;
BEGIN
  IF p_capacites IS NOT NULL THEN
    SELECT coalesce(pg_catalog.array_agg(DISTINCT x ORDER BY x), ARRAY[]::text[]) INTO v_caps
      FROM pg_catalog.unnest(p_capacites) AS x WHERE x IS NOT NULL;
  END IF;
  v_o := private.ge_ouvrir('inviter_collaborateur', p_cle,
           pg_catalog.jsonb_build_object('courriel', v_courriel, 'nom', v_nom,
                                         'capacites', pg_catalog.to_jsonb(v_caps), 'mission', p_mission),
           p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  v_acteur := (v_o ->> 'acteur')::uuid;
  v_super := coalesce((SELECT a.super_admin FROM private.ge_acteur() a), false);
  IF coalesce(public.app_aal(), '') <> 'aal2' THEN
    RETURN private.ge_refuser('inviter_collaborateur', v_o, 'double_verification_requise',
                              '{}'::pg_catalog.jsonb, 'collaborateur', NULL);
  END IF;

  -- L'adresse d'un compte existant : l'invitation du compte (consentement dans l'application).
  v_profil := private.ge_equipe_profil_par_courriel(v_courriel);
  IF v_profil IS NOT NULL THEN
    RETURN private.ge_equipe_inviter_mission(v_o, 'inviter_collaborateur', v_profil, v_caps, p_mission, p_motif,
                                             p_cle, true);
  END IF;

  -- Une nouvelle personne.
  v_m := private.ge_equipe_mission_preparer(p_mission);
  IF v_m IS NULL AND v_caps IS NOT NULL AND pg_catalog.cardinality(v_caps) = 0 THEN
    RETURN private.ge_refuser('inviter_collaborateur', v_o, 'parametre_invalide',
                              pg_catalog.jsonb_build_object('champ', 'capacites'), 'collaborateur', NULL);
  END IF;
  IF v_m IS NOT NULL THEN
    IF NOT v_super THEN
      RETURN private.ge_refuser('inviter_collaborateur', v_o, 'mission_reservee', '{}'::pg_catalog.jsonb,
                                'collaborateur', NULL);
    END IF;
    IF v_m ? 'refus' THEN
      RETURN private.ge_refuser('inviter_collaborateur', v_o, v_m ->> 'refus',
                                coalesce(v_m -> 'params', '{}'::pg_catalog.jsonb), 'collaborateur', NULL);
    END IF;
  END IF;
  IF v_caps IS NOT NULL THEN
    FOREACH v_c IN ARRAY v_caps LOOP
      v_refus := private.ge_equipe_capacite_refus(v_c);
      -- Une capacite reservee (indisponible) est toleree a l'invitation : aucun geste ne la lit encore.
      IF v_refus IN ('capacite_inconnue', 'capacite_non_delegable') THEN
        RETURN private.ge_refuser('inviter_collaborateur', v_o, v_refus,
                                  pg_catalog.jsonb_build_object('capacite', v_c), 'collaborateur', NULL);
      END IF;
    END LOOP;
  END IF;

  BEGIN
    v_r := public.inviter_associe(v_courriel, v_nom, p_cle);
  EXCEPTION WHEN insufficient_privilege THEN
    RETURN private.ge_refuser('inviter_collaborateur', v_o, 'etat_incompatible',
                              pg_catalog.jsonb_build_object('etat', 'invitation_reservee_super_admin'),
                              'collaborateur', NULL);
  END;
  IF v_r ->> 'statut' IS DISTINCT FROM 'creee' THEN
    RETURN private.ge_refuser('inviter_collaborateur', v_o,
      CASE v_r ->> 'statut' WHEN 'email_invalide' THEN 'courriel_invalide'
                            WHEN 'compte_existant' THEN 'compte_existant'
                            WHEN 'deja_invite' THEN 'deja_invite'
                            ELSE 'etat_incompatible' END,
      CASE WHEN v_r ->> 'statut' = 'deja_invite'
           THEN pg_catalog.jsonb_build_object('expireLe', v_r #>> '{invitation,expire_le}')
           WHEN v_r ->> 'statut' IN ('email_invalide', 'compte_existant') THEN '{}'::pg_catalog.jsonb
           ELSE pg_catalog.jsonb_build_object('etat', coalesce(v_r ->> 'statut', 'inconnu')) END,
      'collaborateur', NULL);
  END IF;

  v_inv := (v_r #>> '{invitation,id}')::uuid;
  -- Les capacites prevues : NULL = valeurs par defaut ; une liste (vide comprise) = exactement celles-la.
  INSERT INTO private.invitations_capacites (invitation_id, capacites, decide_par, motif)
  VALUES (v_inv, v_caps, v_acteur, pg_catalog.btrim(p_motif))
  ON CONFLICT (invitation_id) DO NOTHING;
  IF v_m IS NOT NULL THEN
    INSERT INTO private.invitations_equipe_mission (invitation_associe, mission_id, perimetre, decide_par, motif, cle,
                                                    expire_le)
    SELECT v_inv, (v_m ->> 'mission')::uuid, v_m -> 'perimetre', v_acteur, pg_catalog.btrim(p_motif), p_cle, i.expire_le
      FROM public.invitations_associe i WHERE i.id = v_inv
    ON CONFLICT (invitation_associe) DO NOTHING;
  END IF;

  RETURN private.ge_conclure('inviter_collaborateur', p_cle, v_o, 'fait', '{}'::pg_catalog.jsonb,
    pg_catalog.jsonb_build_object('invitation', v_inv, 'expireLe', v_r #>> '{invitation,expire_le}',
                                  'courrielEnFile', coalesce((v_r ->> 'courriel_en_file')::boolean, false),
                                  'mission', v_m -> 'mission'),
    'collaborateur', v_inv, NULL, p_motif,
    pg_catalog.jsonb_build_object('capacites', pg_catalog.cardinality(v_caps), 'parDefaut', v_caps IS NULL,
                                  'mission', v_m -> 'mission'));
END;
$function$;

-- 3.3 Changer la mission ou le perimetre d'une personne deja dans l'equipe, en un geste : l'attribution est retiree et
-- la nouvelle accordee dans la meme transaction (journal et trace comme accorder_mission et retirer_mission). Reserve a
-- la direction active en double verification. p_mission NULL : la meme mission, un autre perimetre.
CREATE FUNCTION public.changer_mission(
  p_attribution uuid, p_mission uuid, p_perimetre jsonb, p_motif text, p_cle uuid)
RETURNS uuid
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_motif text := pg_catalog.btrim(coalesce(p_motif, ''));
  v_a private.mission_attributions%ROWTYPE;
  v_ex private.mission_attributions%ROWTYPE;
  v_mission uuid;
  v_genre public.gender;
  v_perimetre jsonb;
  v_debut timestamptz := pg_catalog.clock_timestamp();
  v_id uuid;
BEGIN
  IF NOT coalesce(public.app_account_valid() AND public.app_role() = 'admin'
                  AND auth.jwt() ->> 'aal' = 'aal2', false) THEN
    RAISE EXCEPTION 'autorisation direction avec MFA requise' USING ERRCODE = '42501';
  END IF;
  IF p_attribution IS NULL OR p_cle IS NULL OR pg_catalog.length(v_motif) NOT BETWEEN 1 AND 240 THEN
    RAISE EXCEPTION 'parametres de changement invalides' USING ERRCODE = '22023';
  END IF;
  SELECT a.* INTO v_a FROM private.mission_attributions a WHERE a.id = p_attribution FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'parametres de changement invalides : attribution inconnue' USING ERRCODE = '22023';
  END IF;
  v_mission := coalesce(p_mission, v_a.mission_id);
  SELECT p.gender INTO v_genre FROM public.profiles p
   WHERE p.id = v_a.profile_id AND p.deleted_at IS NULL AND p.account_status = 'active'::public.account_status
     AND p.role IN ('teacher'::public.app_role, 'accountant'::public.app_role, 'associe'::public.app_role);
  IF NOT FOUND THEN
    RAISE EXCEPTION 'compte de personnel indisponible' USING ERRCODE = '22023';
  END IF;
  IF v_genre IS NULL THEN
    RAISE EXCEPTION 'genre du compte inconnu : une mission se porte du cote de la personne' USING ERRCODE = '22023';
  END IF;
  v_perimetre := private.mission_perimetre_valide(p_perimetre, v_genre);

  -- Le meme geste rejoue (meme cle) : la meme attribution, rien d'ecrit une seconde fois.
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('mission-accorder:' || p_cle::text, 0));
  SELECT a.* INTO v_ex FROM private.mission_attributions a WHERE a.accorde_par = auth.uid() AND a.cle_accord = p_cle;
  IF FOUND THEN
    IF v_ex.profile_id = v_a.profile_id AND v_ex.mission_id = v_mission AND v_ex.perimetre = v_perimetre
       AND v_a.cle_retrait IS NOT DISTINCT FROM p_cle THEN
      RETURN v_ex.id;
    END IF;
    RAISE EXCEPTION 'cle d''accord deja utilisee' USING ERRCODE = '22023';
  END IF;
  IF v_a.retiree_le IS NOT NULL OR (v_a.fin IS NOT NULL AND v_a.fin <= v_debut) THEN
    RAISE EXCEPTION 'parametres de changement invalides : attribution retiree ou echue' USING ERRCODE = '22023';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM private.missions m WHERE m.id = v_mission AND m.archivee_le IS NULL) THEN
    RAISE EXCEPTION 'mission inconnue ou archivee' USING ERRCODE = '22023';
  END IF;
  IF v_mission <> v_a.mission_id AND EXISTS (
       SELECT 1 FROM private.mission_attributions a
        WHERE a.mission_id = v_mission AND a.profile_id = v_a.profile_id AND a.retiree_le IS NULL) THEN
    RAISE EXCEPTION 'attribution active deja presente : la retirer d''abord' USING ERRCODE = '22023';
  END IF;

  UPDATE private.mission_attributions
     SET retiree_le = v_debut, retiree_par = auth.uid(), motif_retrait = v_motif, cle_retrait = p_cle
   WHERE id = v_a.id;
  INSERT INTO private.mission_journal (mission_id, attribution_id, evenement, acteur_id, payload)
  VALUES (v_a.mission_id, v_a.id, 'retrait', auth.uid(),
          pg_catalog.jsonb_build_object('profil', v_a.profile_id, 'motif', v_motif, 'changement', true));
  INSERT INTO private.mission_attributions (mission_id, profile_id, accorde_par, debut, fin, perimetre, cle_accord)
  VALUES (v_mission, v_a.profile_id, auth.uid(), v_debut, v_a.fin, v_perimetre, p_cle)
  RETURNING id INTO v_id;
  INSERT INTO private.mission_journal (mission_id, attribution_id, evenement, acteur_id, payload)
  VALUES (v_mission, v_id, 'accord', auth.uid(),
          pg_catalog.jsonb_build_object('profil', v_a.profile_id, 'perimetre', v_perimetre, 'debut', v_debut,
                                        'fin', v_a.fin, 'remplace', v_a.id));
  PERFORM public.log_sensitive_access('mission_changee', 'private.mission_attributions', v_id::text,
    pg_catalog.jsonb_build_object('profil', v_a.profile_id, 'mission', v_mission, 'perimetre', v_perimetre,
                                  'debut', v_debut, 'fin', v_a.fin, 'remplace', v_a.id, 'motif', v_motif));
  RETURN v_id;
END;
$function$;

-- ---------------------------------------------------------------------------
-- 4. Les retouches par ancre
-- ---------------------------------------------------------------------------
DO $retouches$
DECLARE
  v_f regprocedure;
  v_def text;
BEGIN
  -- 4.1 mes_capacites : la personne porte-t-elle une mission active ? (aucune fausse capacite au catalogue)
  v_f := 'public.mes_capacites()'::regprocedure;
  v_def := pg_catalog.pg_get_functiondef(v_f);
  v_def := pg_temp.remplacer(v_def,
    '''superAdministrateur'', v_a.super_admin, ''role'', v_a.role, ''capacites'', pg_catalog.to_jsonb(v_codes));',
    '''superAdministrateur'', v_a.super_admin, ''role'', v_a.role, ''capacites'', pg_catalog.to_jsonb(v_codes),
    -- EQUIPE-UNE-ENTREE : la mission (seul droit sur les candidatures) ouvre les Candidatures dans l''application.
    ''missionCandidatures'', coalesce(private.mission_porteuse(), false));',
    1, 'mes_capacites.reponse');
  PERFORM pg_temp.appliquer(v_f, v_def);

  -- 4.2 lister_collaborateurs : les porteurs de mission entrent dans LA liste, avec le nom de leurs missions et la
  -- mission proposee non accordee a l'acceptation (R4) ; la mission prevue d'une invitation par adresse.
  v_f := 'public.lister_collaborateurs()'::regprocedure;
  v_def := pg_catalog.pg_get_functiondef(v_f);
  v_def := pg_temp.remplacer(v_def,
    '           ''depuisLe'', p.created_at)',
    '           ''missionsNoms'', private.ge_equipe_missions_noms(p.id),
           ''missionNonDonnee'', private.ge_equipe_mission_non_donnee(p.id),
           ''depuisLe'', p.created_at)',
    1, 'lister_collaborateurs.noms');
  v_def := pg_temp.remplacer(v_def,
    '              AND EXISTS (SELECT 1 FROM private.capacites_accordees g',
    '              AND (private.ge_equipe_porte_mission(p.id) OR EXISTS (SELECT 1 FROM private.capacites_accordees g',
    1, 'lister_collaborateurs.porteurs');
  v_def := pg_temp.remplacer(v_def,
    'g.effet = ''accordee'' AND g.close_le IS NULL)));',
    'g.effet = ''accordee'' AND g.close_le IS NULL))));',
    1, 'lister_collaborateurs.parenthese');
  v_def := pg_temp.remplacer(v_def,
    '''id'', i.id, ''nom'', i.nom, ''courriel'', i.email, ''expireLe'', i.expire_le,',
    '''id'', i.id, ''nom'', i.nom, ''courriel'', i.email, ''expireLe'', i.expire_le,
           ''mission'', private.ge_equipe_mission_prevue(NULL, i.id),',
    1, 'lister_collaborateurs.invitation');
  PERFORM pg_temp.appliquer(v_f, v_def);

  -- 4.3 chercher_invitables_equipe : deja dans l'equipe, ou une invitation (capacites ou mission seule) en attente.
  v_f := 'public.chercher_invitables_equipe(text)'::regprocedure;
  v_def := pg_catalog.pg_get_functiondef(v_f);
  v_def := pg_temp.remplacer(v_def,
    '                    WHEN EXISTS (SELECT 1 FROM private.invitations_equipe_compte i',
    '                    WHEN private.ge_equipe_membre(p.id) THEN ''deja_equipe''
                    WHEN private.ge_equipe_invitation_en_attente(p.id) THEN ''deja_invite''
                    WHEN EXISTS (SELECT 1 FROM private.invitations_equipe_compte i',
    1, 'chercher_invitables_equipe.raisons');
  PERFORM pg_temp.appliquer(v_f, v_def);

  -- 4.4 lister_invitations_comptes_existants : la mission prevue, et les invitations "mission seule".
  v_f := 'public.lister_invitations_comptes_existants()'::regprocedure;
  v_def := pg_catalog.pg_get_functiondef(v_f);
  v_def := pg_temp.remplacer(v_def,
    '''capacitesPrevues'', pg_catalog.to_jsonb(i.capacites)) ORDER BY i.cree_le DESC, i.id)',
    '''capacitesPrevues'', pg_catalog.to_jsonb(i.capacites),
             ''mission'', private.ge_equipe_mission_prevue(i.id, NULL)) ORDER BY i.cree_le DESC, i.id)',
    1, 'lister_invitations.mission');
  v_def := pg_temp.remplacer(v_def,
    '''[]''::pg_catalog.jsonb);',
    '''[]''::pg_catalog.jsonb) || private.ge_equipe_missions_seules_listees();',
    1, 'lister_invitations.missions_seules');
  PERFORM pg_temp.appliquer(v_f, v_def);

  -- 4.5 revoquer_invitation_equipe_compte : une invitation "mission seule" se revoque aussi ; la mission rattachee a
  -- une invitation de capacites est revoquee avec elle.
  v_f := 'public.revoquer_invitation_equipe_compte(uuid,text,uuid)'::regprocedure;
  v_def := pg_catalog.pg_get_functiondef(v_f);
  v_def := pg_temp.remplacer(v_def,
    '  SELECT i.* INTO v_i FROM private.invitations_equipe_compte i WHERE i.id = p_invitation FOR UPDATE;
  IF NOT FOUND THEN',
    '  SELECT i.* INTO v_i FROM private.invitations_equipe_compte i WHERE i.id = p_invitation FOR UPDATE;
  IF NOT FOUND AND EXISTS (SELECT 1 FROM private.invitations_equipe_mission m
                            WHERE m.id = p_invitation AND m.profile_id IS NOT NULL) THEN
    RETURN private.ge_equipe_revoquer_mission_seule(v_o, p_invitation, p_motif, p_cle);
  END IF;
  IF NOT FOUND THEN',
    1, 'revoquer.mission_seule');
  v_def := pg_temp.remplacer(v_def,
    '  UPDATE private.invitations_equipe_compte
     SET etat = ''revoquee'',',
    '  PERFORM private.ge_equipe_mission_clore(p_invitation, (v_o ->> ''acteur'')::uuid, p_motif);
  UPDATE private.invitations_equipe_compte
     SET etat = ''revoquee'',',
    1, 'revoquer.mission_rattachee');
  PERFORM pg_temp.appliquer(v_f, v_def);

  -- 4.6 mon_invitation_equipe : la mission proposee se lit avant d'accepter ; une invitation "mission seule" aussi.
  v_f := 'public.mon_invitation_equipe()'::regprocedure;
  v_def := pg_catalog.pg_get_functiondef(v_f);
  v_def := pg_temp.remplacer(v_def,
    '  RETURN (
    SELECT pg_catalog.jsonb_build_object(',
    '  RETURN coalesce((
    SELECT pg_catalog.jsonb_build_object(',
    1, 'mon_invitation.debut');
  v_def := pg_temp.remplacer(v_def,
    '''invitePar'', private.ge_equipe_prenom(i.decide_par))',
    '''invitePar'', private.ge_equipe_prenom(i.decide_par),
             ''mission'', private.ge_equipe_mission_prevue(i.id, NULL))',
    1, 'mon_invitation.mission');
  v_def := pg_temp.remplacer(v_def,
    '     ORDER BY i.cree_le DESC LIMIT 1);',
    '     ORDER BY i.cree_le DESC LIMIT 1), private.ge_equipe_ma_mission_seule(v_uid));',
    1, 'mon_invitation.mission_seule');
  PERFORM pg_temp.appliquer(v_f, v_def);

  -- 4.7 repondre_invitation_equipe : la mission rattachee est accordee a l'acceptation (ou refusee avec l'invitation),
  -- dans la meme transaction que les capacites ; une invitation "mission seule" se repond aussi ; rien n'est pose au nom
  -- d'une direction dont le compte est ferme (relecture du 30/11).
  v_f := 'public.repondre_invitation_equipe(uuid,boolean,uuid)'::regprocedure;
  v_def := pg_catalog.pg_get_functiondef(v_f);
  v_def := pg_temp.remplacer(v_def,
    '  v_n integer := 0;
BEGIN',
    '  v_n integer := 0;
  v_mission jsonb;
BEGIN',
    1, 'repondre.declarer');
  v_def := pg_temp.remplacer(v_def,
    '   WHERE i.id = p_invitation AND i.profile_id = v_moi FOR UPDATE;
  IF NOT FOUND THEN',
    '   WHERE i.id = p_invitation AND i.profile_id = v_moi FOR UPDATE;
  IF NOT FOUND AND EXISTS (SELECT 1 FROM private.invitations_equipe_mission m
                            WHERE m.id = p_invitation AND m.profile_id = v_moi) THEN
    RETURN private.ge_equipe_repondre_mission_seule(v_geste, v_o, v_moi, p_invitation, p_accepter, p_cle);
  END IF;
  IF NOT FOUND THEN',
    1, 'repondre.mission_seule');
  v_def := pg_temp.remplacer(v_def,
    '  IF p_accepter THEN
    FOREACH v_c IN ARRAY v_i.capacites LOOP',
    '  -- EQUIPE-UNE-ENTREE, relecture du 30/11 : rien n''est pose au nom d''une direction dont le compte est ferme ;
  -- l''invitation reste en attente (la personne peut refuser, la direction revoquer) et la reponse dit pourquoi.
  IF p_accepter AND NOT private.ge_equipe_direction_valide(v_i.decide_par) THEN
    RETURN private.ge_refuser(v_geste, v_o, ''invitation_bloquee'',
      pg_catalog.jsonb_build_object(''raison'', ''invitant_indisponible''), ''collaborateur'', v_moi);
  END IF;
  IF p_accepter THEN
    FOREACH v_c IN ARRAY v_i.capacites LOOP',
    1, 'repondre.invitant_valide');
  v_def := pg_temp.remplacer(v_def,
    '  UPDATE private.invitations_equipe_compte
     SET etat = CASE WHEN p_accepter THEN ''acceptee'' ELSE ''refusee'' END,',
    '  v_mission := private.ge_equipe_mission_resoudre(v_i.id, NULL, p_accepter, v_moi);
  UPDATE private.invitations_equipe_compte
     SET etat = CASE WHEN p_accepter THEN ''acceptee'' ELSE ''refusee'' END,',
    1, 'repondre.mission_rattachee');
  v_def := pg_temp.remplacer(v_def,
    'pg_catalog.jsonb_build_object(''invitation'', v_i.id, ''accepter'', p_accepter, ''accordees'', v_n)',
    'pg_catalog.jsonb_build_object(''invitation'', v_i.id, ''accepter'', p_accepter, ''accordees'', v_n,
                                  ''mission'', v_mission)',
    2, 'repondre.reponse');
  PERFORM pg_temp.appliquer(v_f, v_def);

  -- 4.8 ge_equipe_inviter_compte : une invitation "mission seule" en attente compte aussi (deja_invite) ; une invitation
  -- echue emporte sa mission rattachee.
  v_f := 'private.ge_equipe_inviter_compte(jsonb,text,uuid,text[],text,uuid,boolean)'::regprocedure;
  v_def := pg_catalog.pg_get_functiondef(v_f);
  v_def := pg_temp.remplacer(v_def,
    '  PERFORM private.ge_equipe_verrouiller(p_profil);
  SELECT i.* INTO v_vieille FROM private.invitations_equipe_compte i',
    '  PERFORM private.ge_equipe_verrouiller(p_profil);
  IF EXISTS (SELECT 1 FROM private.invitations_equipe_mission m
              WHERE m.profile_id = p_profil AND m.etat = ''en_attente'' AND m.expire_le > pg_catalog.now()) THEN
    RETURN private.ge_refuser(p_geste, p_o, ''deja_invite'', ''{}''::pg_catalog.jsonb, ''collaborateur'', p_profil);
  END IF;
  SELECT i.* INTO v_vieille FROM private.invitations_equipe_compte i',
    1, 'inviter_compte.mission_seule');
  v_def := pg_temp.remplacer(v_def,
    '       SET etat = ''expiree'', resolue_le = pg_catalog.clock_timestamp()
     WHERE id = v_vieille.id;',
    '       SET etat = ''expiree'', resolue_le = pg_catalog.clock_timestamp()
     WHERE id = v_vieille.id;
    UPDATE private.invitations_equipe_mission
       SET etat = ''expiree'', resolue_le = pg_catalog.clock_timestamp()
     WHERE invitation_compte = v_vieille.id AND etat = ''en_attente'';',
    1, 'inviter_compte.echue');
  PERFORM pg_temp.appliquer(v_f, v_def);
END
$retouches$;

-- ---------------------------------------------------------------------------
-- 5. Droits, proprietaire, commentaires
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_sig text;
  v_oid pg_catalog.regprocedure;
BEGIN
  FOREACH v_sig IN ARRAY ARRAY[
    'private.ge_equipe_porte_mission(uuid)', 'private.ge_equipe_membre(uuid)', 'private.ge_equipe_missions_noms(uuid)',
    'private.ge_equipe_mission_non_donnee(uuid)', 'private.ge_equipe_direction_valide(uuid)',
    'private.ge_equipe_mission_json(uuid)', 'private.ge_equipe_mission_prevue(uuid,uuid)',
    'private.ge_equipe_invitation_en_attente(uuid)', 'private.ge_equipe_ma_mission_seule(uuid)',
    'private.ge_equipe_missions_seules_listees()', 'private.ge_equipe_mission_preparer(jsonb)',
    'private.ge_equipe_refus_invitable(uuid,uuid)', 'private.ge_equipe_mission_accorder(uuid,uuid)',
    'private.ge_equipe_mission_resoudre(uuid,uuid,boolean,uuid)', 'private.ge_equipe_mission_clore(uuid,uuid,text)',
    'private.ge_equipe_repondre_mission_seule(text,jsonb,uuid,uuid,boolean,uuid)',
    'private.ge_equipe_revoquer_mission_seule(jsonb,uuid,text,uuid)',
    'private.ge_equipe_inviter_mission(jsonb,text,uuid,text[],jsonb,text,uuid,boolean)',
    'private.ge_equipe_invitation_mission_appliquer()'] LOOP
    v_oid := v_sig::pg_catalog.regprocedure;
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_oid);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role, agent_ro', v_oid);
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v_oid,
      'EQUIPE-UNE-ENTREE: guard_type=SERVER_INTERNAL; interne (DEFINER); owner=postgres; search_path=""; date=2026-11-30. Must-pass: supabase/tests/scenarios_equipe_une_entree.sql.');
  END LOOP;
  FOREACH v_sig IN ARRAY ARRAY[
    'public.inviter_collaborateur_inscrit(uuid,text[],jsonb,text,uuid)',
    'public.inviter_collaborateur(text,text,text[],jsonb,text,uuid)'] LOOP
    v_oid := v_sig::pg_catalog.regprocedure;
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_oid);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, service_role, agent_ro', v_oid);
    EXECUTE pg_catalog.format('GRANT EXECUTE ON FUNCTION %s TO authenticated', v_oid);
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v_oid,
      'EQUIPE-UNE-ENTREE: guard_type=CAPACITE:equipe.inviter; la mission est reservee au super administrateur ; DEFINER ; reponse uniforme du contrat 1.2 ; owner=postgres; search_path=""; date=2026-11-30. Must-pass: supabase/tests/scenarios_equipe_une_entree.sql.');
  END LOOP;
  v_oid := 'public.changer_mission(uuid,uuid,jsonb,text,uuid)'::pg_catalog.regprocedure;
  EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_oid);
  EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, service_role, agent_ro', v_oid);
  EXECUTE pg_catalog.format('GRANT EXECUTE ON FUNCTION %s TO authenticated', v_oid);
  EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v_oid,
    'EQUIPE-UNE-ENTREE: guard_type=ROLE_POSITIVE_TEMPLATE; garde: direction active en double verification (comme accorder_mission) ; DEFINER ; owner=postgres; search_path=""; date=2026-11-30. Must-pass: supabase/tests/scenarios_equipe_une_entree.sql.');
END
$droits$;

-- ---------------------------------------------------------------------------
-- 6. Postflight
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_ligne record;
  v_oid pg_catalog.regprocedure;
BEGIN
  -- Les fonctions retouchees : retouche presente, empreinte changee, attributs gardes, aucun droit pour anon.
  FOR v_ligne IN
    SELECT * FROM (VALUES
      ('public.mes_capacites()', '1208d9c965bd113bb5d6053bb7834451', 'missionCandidatures'),
      ('public.lister_collaborateurs()', '741d5d1938e4e8218d68cfac5006db36', 'ge_equipe_mission_non_donnee'),
      ('public.chercher_invitables_equipe(text)', '590df86d1524ac0b715660e8b32ec2a5', 'deja_equipe'),
      ('public.lister_invitations_comptes_existants()', '630ac5c6048639d5331046e7286fd30c', 'ge_equipe_missions_seules_listees'),
      ('public.revoquer_invitation_equipe_compte(uuid,text,uuid)', '32d90da216d6cd08ddb5c858425c54ce', 'ge_equipe_mission_clore'),
      ('public.mon_invitation_equipe()', 'b8562b6071e432327cfc828166c01d98', 'ge_equipe_ma_mission_seule'),
      ('public.repondre_invitation_equipe(uuid,boolean,uuid)', 'bde8f360c9637d24d849565f4e64b1e9', 'ge_equipe_direction_valide'),
      ('private.ge_equipe_inviter_compte(jsonb,text,uuid,text[],text,uuid,boolean)', '73fbaa147df37ce4b32e1e60b93e766c', 'invitations_equipe_mission')
    ) AS t(signature, avant, marque)
  LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                    WHERE p.oid = pg_catalog.to_regprocedure(v_ligne.signature)
                      AND p.prosecdef AND p.proowner = 'postgres'::pg_catalog.regrole
                      AND p.proconfig @> ARRAY['search_path=""']
                      AND pg_catalog.md5(p.prosrc) <> v_ligne.avant
                      AND pg_catalog.strpos(p.prosrc, v_ligne.marque) > 0)
       OR pg_catalog.has_function_privilege('anon', pg_catalog.to_regprocedure(v_ligne.signature), 'EXECUTE') THEN
      RAISE EXCEPTION 'EQUIPE-UNE-ENTREE : % n''a pas la retouche ou les attributs attendus', v_ligne.signature;
    END IF;
  END LOOP;
  -- Les fonctions neuves : DEFINER, search_path vide, proprietaire postgres ; les aides privees n'ont aucun droit pour
  -- les roles de l'API ; les portes publiques sont a authenticated seulement.
  FOR v_oid IN
    SELECT p.oid::pg_catalog.regprocedure FROM pg_catalog.pg_proc p
      JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
     WHERE (n.nspname = 'private' AND p.proname IN ('ge_equipe_porte_mission', 'ge_equipe_membre',
              'ge_equipe_missions_noms', 'ge_equipe_mission_non_donnee', 'ge_equipe_direction_valide',
              'ge_equipe_mission_json', 'ge_equipe_mission_prevue',
              'ge_equipe_invitation_en_attente', 'ge_equipe_ma_mission_seule', 'ge_equipe_missions_seules_listees',
              'ge_equipe_mission_preparer', 'ge_equipe_refus_invitable', 'ge_equipe_mission_accorder',
              'ge_equipe_mission_resoudre', 'ge_equipe_mission_clore', 'ge_equipe_repondre_mission_seule',
              'ge_equipe_revoquer_mission_seule', 'ge_equipe_inviter_mission', 'ge_equipe_invitation_mission_appliquer'))
        OR (n.nspname = 'public' AND p.proname = 'changer_mission')
        OR p.oid IN (pg_catalog.to_regprocedure('public.inviter_collaborateur_inscrit(uuid,text[],jsonb,text,uuid)'),
                     pg_catalog.to_regprocedure('public.inviter_collaborateur(text,text,text[],jsonb,text,uuid)'))
  LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p WHERE p.oid = v_oid AND p.prosecdef
                     AND p.proowner = 'postgres'::pg_catalog.regrole
                     AND p.proconfig @> ARRAY['search_path=""'])
       OR pg_catalog.has_function_privilege('anon', v_oid, 'EXECUTE')
       OR pg_catalog.has_function_privilege('service_role', v_oid, 'EXECUTE')
       OR pg_catalog.has_function_privilege('agent_ro', v_oid, 'EXECUTE')
       OR pg_catalog.has_function_privilege('authenticated', v_oid, 'EXECUTE')
          <> (pg_catalog.obj_description(v_oid, 'pg_proc') NOT LIKE '%SERVER_INTERNAL%') THEN
      RAISE EXCEPTION 'EQUIPE-UNE-ENTREE : DEFINER, ACL ou commentaire invalide pour %', v_oid;
    END IF;
  END LOOP;
  IF (SELECT pg_catalog.count(*) FROM pg_catalog.pg_proc p JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
       WHERE (n.nspname = 'private' AND p.proname LIKE 'ge_equipe_%mission%') OR (n.nspname = 'public' AND p.proname = 'changer_mission')
          OR p.oid IN (pg_catalog.to_regprocedure('public.inviter_collaborateur_inscrit(uuid,text[],jsonb,text,uuid)'),
                       pg_catalog.to_regprocedure('public.inviter_collaborateur(text,text,text[],jsonb,text,uuid)'))) < 15 THEN
    RAISE EXCEPTION 'EQUIPE-UNE-ENTREE : des fonctions du lot manquent';
  END IF;
  -- Une fonction qui ecrit n'est jamais STABLE (consigne 13).
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_proc p JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
              WHERE ((n.nspname = 'private' AND p.proname IN ('ge_equipe_mission_accorder', 'ge_equipe_mission_resoudre',
                       'ge_equipe_mission_clore', 'ge_equipe_repondre_mission_seule', 'ge_equipe_revoquer_mission_seule',
                       'ge_equipe_inviter_mission', 'ge_equipe_invitation_mission_appliquer'))
                     OR (n.nspname = 'public' AND p.proname IN ('changer_mission', 'inviter_collaborateur',
                       'inviter_collaborateur_inscrit')))
                AND p.provolatile <> 'v') THEN
    RAISE EXCEPTION 'EQUIPE-UNE-ENTREE : une fonction qui ecrit n''est pas VOLATILE';
  END IF;
  -- La table : RLS active, aucun droit pour les roles de l'API.
  IF NOT (SELECT c.relrowsecurity FROM pg_catalog.pg_class c
           WHERE c.oid = 'private.invitations_equipe_mission'::pg_catalog.regclass)
     OR pg_catalog.has_table_privilege('authenticated', 'private.invitations_equipe_mission', 'SELECT')
     OR pg_catalog.has_table_privilege('anon', 'private.invitations_equipe_mission', 'SELECT')
     OR pg_catalog.has_table_privilege('agent_ro', 'private.invitations_equipe_mission', 'SELECT') THEN
    RAISE EXCEPTION 'EQUIPE-UNE-ENTREE : table ouverte ou sans RLS';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint c
                  WHERE c.conrelid = 'private.invitations_equipe_mission'::pg_catalog.regclass
                    AND c.conname = 'invitations_equipe_mission_raison') THEN
    RAISE EXCEPTION 'EQUIPE-UNE-ENTREE : la raison d''une mission non accordee n''est pas gardee';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t
                  WHERE t.tgname = 'ge_equipe_invitation_mission'
                    AND t.tgrelid = 'public.invitations_associe'::pg_catalog.regclass) THEN
    RAISE EXCEPTION 'EQUIPE-UNE-ENTREE : le declencheur du chemin par adresse est absent';
  END IF;
  -- Les anciennes signatures restent (ancien code, B6).
  IF pg_catalog.to_regprocedure('public.inviter_collaborateur_inscrit(uuid,text[],text,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('public.inviter_collaborateur(text,text,text[],text,uuid)') IS NULL THEN
    RAISE EXCEPTION 'EQUIPE-UNE-ENTREE : une ancienne signature a disparu';
  END IF;
END
$postflight$;
