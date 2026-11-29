-- GESTION-CLASSES CL-S1 CORRECTIFS (29/11/2026) : trois correctifs serveur de l'etude des classes
-- (docs/current/GESTION-CLASSES/ETUDE-DOMAINE.md, "Ce qui est faux" 1 et 2, section 7 bis AR2 et AR3).
--
-- 1. AR2, eligibilite des enseignants. La porte app_private.verifier_affectation_enseignant et les lectures qui
--    proposent des enseignants ne regardaient que le compte, la piece et l'acces : un candidat en cours de recrutement
--    dont la piece est approuvee pouvait recevoir une classe. Regle, ecrite une seule fois dans l'aide
--    private.enseignant_recrute(profil) : n'est pas eligible celui qui a une candidature d'enseignant qui n'est pas
--    "en cours et confirmee" (meme test que private.lp_phase quand elle rend la phase "candidat" : les phases
--    "disponible", "en poste" et les suivantes supposent la confirmation). Un enseignant sans candidature (importe)
--    reste eligible. Branchee dans :
--      - la porte (apres les refus de la base, qui gardent leur message ; avant le plafond de classes) ; elle couvre donc
--        creer_classe_creneaux_admin, creer_groupe, affecter_enseignant_classe(_c11bis), enseignants_pour_classe et
--        enseignants_pour_reaffectation (par private.verifier_reaffectation) ;
--      - enseignants_conseilles (blocage CANDIDAT_EN_RECRUTEMENT, dans tous les modes), enseignants_pour_public,
--        enseignants_pour ;
--      - private.remplacant_eligible_sans_genre et public.remplacement_enseignant_compatible, qui servent
--        remplacants_possibles_seance, prendre_remplacement, designer_remplacant_admin, offres_remplacement,
--        remplacement_candidat et les alertes (remplacements_seance_notifier_enseignants).
--    NON retouche, volontairement : app_private.verifier_affectation_enseignant_base, appelee par les declencheurs
--    d'horaire et par regler_genre_classe_admin pour un enseignant DEJA attitre. Aucune classe deja tenue n'est
--    retiree ni bloquee (G1) : l'aide permet au lot de lectures (CL-S2) d'en faire un signal.
-- 2. Photo : une seule regle, la vraie source. La photo d'un enfant est ecrite dans student_profiles.avatar_storage_key
--    (public.poser_photo_eleve pour le tuteur, public.poser_ma_photo pour l'eleve adulte ; private.photo_source la lit
--    la, private.photo_foyer_reprise y deplace les photos) ; profiles.photo_storage_key n'est jamais ecrit pour un
--    mineur (le declencheur garde_photo_profil l'interdit au client). La porte du placement, les signaux et la vitrine
--    lisaient pourtant profiles.photo_storage_key : en production, elle refusait tout mineur (photo_manquante), meme
--    ceux qui ont une photo. La premiere version de ce lot alignait le moteur sur cette mauvaise source ; corrige.
--    Nouvelle aide private.photo_eleve_cle(avatar, photo) : la cle de la photo (avatar non vide, sinon repli sur la
--    photo du profil, sinon NULL). Lue par private.ge_placement_refus, private.ge_signaux, private.ge_signalees,
--    private.vitrine_cartes, private.moteur_sujets, et par les badges "photo" de lister_eleves, lister_arrivees et
--    lire_famille.
-- 3. AR3, nom de la banque. Quand le premier eleve fixe le genre d'une classe vide (private.ge_fixer_genre_classe),
--    un nom de la banque (groupes.nom_banque_id non nul : le declencheur groupes_nommer_trg l'efface des qu'un nom est
--    saisi ou change) d'un autre genre est remplace, dans la meme transaction, par le premier nom libre du bon genre
--    (private.nom_classe_choisir), avec une ligne au journal des gestes. Un nom saisi par la direction n'est jamais
--    touche (nom_banque_id nul). Si aucun nom du bon genre n'est libre, le nom reste et le journal le dit.
--    Aucun changement de schema : le marqueur existe deja.
--
-- Preflight : md5(prosrc) de production des fonctions retouchees (lus le 29/11) ; arret si l'un differe.
-- Memes attributs et memes droits (CREATE OR REPLACE sur la definition lue, retouche par ancre comptee).
-- Aucune donnee touchee a l'installation. Aucun caractere non ASCII. Mots d'effacement : 0 ; sans BEGIN ni COMMIT
-- de premier niveau.

-- ---------------------------------------------------------------------------
-- 0. Preflight
-- ---------------------------------------------------------------------------
DO $preflight$
DECLARE
  v_ligne record;
BEGIN
  IF pg_catalog.to_regprocedure('private.lp_phase(public.candidatures)') IS NULL
     OR pg_catalog.to_regprocedure('private.nom_classe_choisir(text)') IS NULL
     OR pg_catalog.to_regclass('private.noms_classes') IS NULL
     OR pg_catalog.to_regclass('private.ge_journal') IS NULL THEN
    RAISE EXCEPTION 'CL-S1 : installer d''abord lp1 (20261129400000), noms de classes (20261121100000) et le socle GE';
  END IF;
  IF pg_catalog.to_regprocedure('private.enseignant_recrute(uuid)') IS NOT NULL
     OR pg_catalog.to_regprocedure('private.photo_eleve_cle(text,text)') IS NOT NULL THEN
    RAISE EXCEPTION 'CL-S1 : une aide de ce lot existe deja';
  END IF;
  FOR v_ligne IN
    SELECT * FROM (VALUES
      ('app_private.verifier_affectation_enseignant(uuid,uuid,boolean)', '4f196a970e58a7bb54f0ea6ef14c0ad5'),
      ('public.enseignants_conseilles(uuid,uuid,jsonb,text,boolean,jsonb,text,integer)', '53935679643a96e3b8bd7dc29fe80f81'),
      ('public.enseignants_pour(uuid)', '0ff7544e5b3da500e46a28a2803e2087'),
      ('public.enseignants_pour_public(text)', '64e6985bf0f7665d4f041859431cd603'),
      ('private.moteur_sujets(text,uuid[],uuid[])', 'f61626d200deb48939a768544002f9c6'),
      ('private.ge_fixer_genre_classe(uuid,uuid)', '8ed65e2bafcf7b7694e3d9de173b27b6'),
      ('private.ge_placement_refus(uuid,uuid)', '65c14439eaa450cec3c23423fa35b917'),
      ('private.ge_signaux(uuid)', 'ae9efdbc9d32520de265d850cb5b5b8b'),
      ('private.ge_signalees(date)', '4263b148e254cc33e450415f7da3f248'),
      ('private.vitrine_cartes(uuid,text,jsonb)', '4dc5a2c9cc9deabd24916bdb72732d35'),
      ('public.lister_eleves(text,text,jsonb,text,text,integer)', 'babb29310ab3cd936583f76b82b01bc4'),
      ('public.lister_arrivees(text,text,jsonb,text,integer)', 'c43d641cfce63388a42ed8c8bb349a32'),
      ('public.lire_famille(uuid)', 'f334a1898007ba805f89d8d707d2452a'),
      ('private.remplacant_eligible_sans_genre(uuid,uuid)', 'f8c80f095e50ba8b96595ef51af92bb5'),
      ('public.remplacement_enseignant_compatible(uuid,uuid)', 'c47f855f5ddd2a53298e1576cf785522')
    ) AS t(signature, empreinte)
  LOOP
    IF pg_catalog.to_regprocedure(v_ligne.signature) IS NULL THEN
      RAISE EXCEPTION 'CL-S1 : % est absente', v_ligne.signature;
    END IF;
    IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p
         WHERE p.oid = pg_catalog.to_regprocedure(v_ligne.signature))
       IS DISTINCT FROM v_ligne.empreinte THEN
      RAISE EXCEPTION 'CL-S1 : % n''est plus celle relue en production (md5 %), relire', v_ligne.signature, v_ligne.empreinte;
    END IF;
  END LOOP;
END
$preflight$;

CREATE OR REPLACE FUNCTION pg_temp.remplacer(p_def text, p_avant text, p_apres text, p_n integer, p_nom text)
RETURNS text
LANGUAGE plpgsql
AS $f$
DECLARE
  v_n integer;
BEGIN
  v_n := (pg_catalog.length(p_def) - pg_catalog.length(pg_catalog.replace(p_def, p_avant, '')))
         / pg_catalog.length(p_avant);
  IF v_n <> p_n THEN
    RAISE EXCEPTION 'CL-S1 : ancre % trouvee % fois (% attendue)', p_nom, v_n, p_n;
  END IF;
  RETURN pg_catalog.replace(p_def, p_avant, p_apres);
END;
$f$;

-- ---------------------------------------------------------------------------
-- 1. L'aide unique de l'eligibilite d'un enseignant (AR2)
-- ---------------------------------------------------------------------------
CREATE FUNCTION private.enseignant_recrute(p_profil uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  -- Vrai : aucune candidature d'enseignant (compte importe), ou une candidature en cours ET confirmee (celles dont
  -- private.lp_phase rend une phase autre que "candidat"). Faux : une candidature en prequalification, en
  -- verifications, refusee ou retiree. Un identifiant nul n'est pas recrute.
  SELECT p_profil IS NOT NULL AND (
    NOT EXISTS (SELECT 1 FROM public.candidatures c
                 WHERE c.profile_id = p_profil AND c.type_code = 'enseignant')
    OR EXISTS (SELECT 1 FROM public.candidatures c
                WHERE c.profile_id = p_profil AND c.type_code = 'enseignant'
                  AND c.issue = 'en_cours' AND c.etape = 'confirmee'));
$function$;

-- ---------------------------------------------------------------------------
-- 1 bis. La regle unique de la photo d'un eleve
-- ---------------------------------------------------------------------------
CREATE FUNCTION private.photo_eleve_cle(p_avatar text, p_photo text)
RETURNS text
LANGUAGE sql
IMMUTABLE
SET search_path = ''
AS $function$
  -- La cle de la photo : l'avatar de student_profiles (la ou l'application l'ecrit), sinon la photo du profil
  -- (adultes importes), sinon NULL. Une cle vide ou faite d'espaces n'est pas une photo.
  SELECT coalesce(nullif(pg_catalog.btrim(p_avatar), ''), nullif(pg_catalog.btrim(p_photo), ''));
$function$;

-- ---------------------------------------------------------------------------
-- 2. Retouches par ancre comptee, sur la definition installee
-- ---------------------------------------------------------------------------
DO $retouches$
DECLARE
  v_f regprocedure;
  v_def text;
BEGIN
  -- 2.1 La porte : le recrutement, apres les refus de la base (le premier refus garde son message d'avant), avant le
  -- plafond de classes. Un compte qui passe tout le reste et n'est pas recrute est le cas dangereux : il est refuse ici.
  v_f := 'app_private.verifier_affectation_enseignant(uuid,uuid,boolean)'::regprocedure;
  v_def := pg_catalog.pg_get_functiondef(v_f);
  v_def := pg_temp.remplacer(v_def,
$a$    p_groupe_id, p_teacher_id, p_exiger_disponibilites);$a$,
$b$    p_groupe_id, p_teacher_id, p_exiger_disponibilites);
  -- CL-S1 (AR2) : un candidat pas encore recrute ne recoit pas de classe.
  IF NOT coalesce(private.enseignant_recrute(p_teacher_id), false) THEN
    RAISE EXCEPTION 'enseignant pas encore recrute (candidature en cours avant la confirmation)'
      USING ERRCODE = 'P0001', DETAIL = 'CL-S1 AR2 : private.enseignant_recrute est faux pour ce compte.';
  END IF;$b$,
    1, 'porte');
  EXECUTE v_def;

  -- 2.2 Le moteur d'enseignants : un blocage de plus, dans tous les modes.
  v_f := 'public.enseignants_conseilles(uuid,uuid,jsonb,text,boolean,jsonb,text,integer)'::regprocedure;
  v_def := pg_catalog.pg_get_functiondef(v_f);
  v_def := pg_temp.remplacer(v_def,
$a$(p.access_until IS NOT NULL AND p.access_until <= pg_catalog.now()) AS expire,$a$,
$b$(p.access_until IS NOT NULL AND p.access_until <= pg_catalog.now()) AS expire,
           NOT private.enseignant_recrute(p.id) AS non_recrute,$b$,
    1, 'moteur-colonne');
  v_def := pg_temp.remplacer(v_def,
$a$    IF v_t.expire THEN v_bloc := v_bloc || pg_catalog.jsonb_build_object('code', 'ACCES_EXPIRE', 'valeurs', '{}'::jsonb); END IF;$a$,
$b$    IF v_t.expire THEN v_bloc := v_bloc || pg_catalog.jsonb_build_object('code', 'ACCES_EXPIRE', 'valeurs', '{}'::jsonb); END IF;
    IF v_t.non_recrute THEN v_bloc := v_bloc || pg_catalog.jsonb_build_object('code', 'CANDIDAT_EN_RECRUTEMENT', 'valeurs', '{}'::jsonb); END IF;$b$,
    1, 'moteur-blocage');
  EXECUTE v_def;

  -- 2.3 Les autres lectures qui proposent des enseignants.
  v_f := 'public.enseignants_pour_public(text)'::regprocedure;
  v_def := pg_catalog.pg_get_functiondef(v_f);
  v_def := pg_temp.remplacer(v_def,
$a$AND tp.deleted_at IS NULL AND tp.kyc_status = 'approved'
  ),$a$,
$b$AND tp.deleted_at IS NULL AND tp.kyc_status = 'approved'
      AND private.enseignant_recrute(p.id)
  ),$b$,
    1, 'pour-public');
  EXECUTE v_def;

  v_f := 'public.enseignants_pour(uuid)'::regprocedure;
  v_def := pg_catalog.pg_get_functiondef(v_f);
  v_def := pg_temp.remplacer(v_def,
$a$    AND ens.account_status IN ('active', 'provisional_active')
  ORDER BY$a$,
$b$    AND ens.account_status IN ('active', 'provisional_active')
    AND private.enseignant_recrute(ens.id)
  ORDER BY$b$,
    1, 'pour');
  EXECUTE v_def;

  -- 2.4 La photo : la regle unique, partout ou elle est lue.
  v_f := 'private.moteur_sujets(text,uuid[],uuid[])'::regprocedure;
  v_def := pg_catalog.pg_get_functiondef(v_f);
  v_def := pg_temp.remplacer(v_def,
$a$(sp.avatar_storage_key IS NOT NULL) AS photo,$a$,
$b$(private.photo_eleve_cle(sp.avatar_storage_key, p.photo_storage_key) IS NOT NULL) AS photo,$b$,
    1, 'photo-moteur');
  EXECUTE v_def;

  v_f := 'private.ge_placement_refus(uuid,uuid)'::regprocedure;
  v_def := pg_catalog.pg_get_functiondef(v_f);
  v_def := pg_temp.remplacer(v_def,
$a$IF v_photo_obligatoire AND v_type = 'minor' AND coalesce(pg_catalog.btrim(v_p.photo_storage_key), '') = '' THEN$a$,
$b$IF v_photo_obligatoire AND v_type = 'minor'
     AND (SELECT private.photo_eleve_cle(sp.avatar_storage_key, v_p.photo_storage_key)
            FROM public.student_profiles sp
           WHERE sp.profile_id = p_eleve AND sp.deleted_at IS NULL) IS NULL THEN$b$,
    1, 'photo-porte');
  EXECUTE v_def;

  v_f := 'private.ge_signaux(uuid)'::regprocedure;
  v_def := pg_catalog.pg_get_functiondef(v_f);
  v_def := pg_temp.remplacer(v_def,
$a$AND p.photo_storage_key IS NULL)),$a$,
$b$AND private.photo_eleve_cle(sp.avatar_storage_key, p.photo_storage_key) IS NULL)),$b$,
    1, 'photo-signaux');
  EXECUTE v_def;

  v_f := 'private.ge_signalees(date)'::regprocedure;
  v_def := pg_catalog.pg_get_functiondef(v_f);
  v_def := pg_temp.remplacer(v_def,
$a$WHERE sp.student_type = 'minor' AND p.photo_storage_key IS NULL$a$,
$b$WHERE sp.student_type = 'minor' AND private.photo_eleve_cle(sp.avatar_storage_key, p.photo_storage_key) IS NULL$b$,
    1, 'photo-signalees');
  EXECUTE v_def;

  v_f := 'private.vitrine_cartes(uuid,text,jsonb)'::regprocedure;
  v_def := pg_catalog.pg_get_functiondef(v_f);
  v_def := pg_temp.remplacer(v_def,
$a$-- La photo : celle que lit la porte du placement (profiles.photo_storage_key), pas celle du moteur : la famille ne doit$a$,
$b$-- La photo : la regle unique private.photo_eleve_cle, la meme que la porte et le moteur ; la famille ne doit$b$,
    1, 'photo-vitrine-commentaire');
  v_def := pg_temp.remplacer(v_def,
$a$v_photo := EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = p_eleve AND pg_catalog.btrim(coalesce(p.photo_storage_key, '')) <> '');$a$,
$b$v_photo := EXISTS (SELECT 1 FROM public.profiles p
                         LEFT JOIN public.student_profiles sp ON sp.profile_id = p.id AND sp.deleted_at IS NULL
                        WHERE p.id = p_eleve
                          AND private.photo_eleve_cle(sp.avatar_storage_key, p.photo_storage_key) IS NOT NULL);$b$,
    1, 'photo-vitrine');
  EXECUTE v_def;

  v_f := 'public.lister_eleves(text,text,jsonb,text,text,integer)'::regprocedure;
  v_def := pg_catalog.pg_get_functiondef(v_f);
  v_def := pg_temp.remplacer(v_def,
$a$p.immutable_id, p.photo_storage_key, sp.annee_naissance,$a$,
$b$p.immutable_id, private.photo_eleve_cle(sp.avatar_storage_key, p.photo_storage_key) AS photo_storage_key, sp.annee_naissance,$b$,
    1, 'photo-lister-eleves');
  EXECUTE v_def;

  v_f := 'public.lister_arrivees(text,text,jsonb,text,integer)'::regprocedure;
  v_def := pg_catalog.pg_get_functiondef(v_f);
  v_def := pg_temp.remplacer(v_def,
$a$'photo', coalesce((SELECT pr.photo_storage_key IS NOT NULL FROM public.profiles pr$a$,
$b$'photo', coalesce((SELECT private.photo_eleve_cle(sp0.avatar_storage_key, pr.photo_storage_key) IS NOT NULL
                                               FROM public.profiles pr
                                               LEFT JOIN public.student_profiles sp0 ON sp0.profile_id = pr.id$b$,
    1, 'photo-lister-arrivees');
  EXECUTE v_def;

  v_f := 'public.lire_famille(uuid)'::regprocedure;
  v_def := pg_catalog.pg_get_functiondef(v_f);
  v_def := pg_temp.remplacer(v_def,
$a$'photo', m.photo_storage_key IS NOT NULL,$a$,
$b$'photo', private.photo_eleve_cle(sp.avatar_storage_key, m.photo_storage_key) IS NOT NULL,$b$,
    1, 'photo-lire-famille');
  EXECUTE v_def;

  -- 2.4 bis Le recrutement dans l'eligibilite du remplacement (AR2).
  v_f := 'private.remplacant_eligible_sans_genre(uuid,uuid)'::regprocedure;
  v_def := pg_catalog.pg_get_functiondef(v_f);
  v_def := pg_temp.remplacer(v_def,
$a$AND tp.kyc_status = 'approved'$a$,
$b$AND tp.kyc_status = 'approved'
       AND private.enseignant_recrute(p.id)$b$,
    1, 'remplacant-eligible');
  EXECUTE v_def;

  v_f := 'public.remplacement_enseignant_compatible(uuid,uuid)'::regprocedure;
  v_def := pg_catalog.pg_get_functiondef(v_f);
  v_def := pg_temp.remplacer(v_def,
$a$AND tp.kyc_status = 'approved'$a$,
$b$AND tp.kyc_status = 'approved'
       AND private.enseignant_recrute(p.id)$b$,
    1, 'remplacement-compatible');
  EXECUTE v_def;

  -- 2.5 Le nom de la banque quand le premier eleve fixe le genre (AR3).
  v_f := 'private.ge_fixer_genre_classe(uuid,uuid)'::regprocedure;
  v_def := pg_catalog.pg_get_functiondef(v_f);
  v_def := pg_temp.remplacer(v_def,
$a$  v_genre text;
BEGIN$a$,
$b$  v_genre text;
  v_genre_nom text;
  v_nom_id smallint;
  v_nom text;
  v_acteur uuid;
BEGIN$b$,
    1, 'declarations');
  v_def := pg_temp.remplacer(v_def,
$a$  RETURN v_genre;$a$,
$b$  -- CL-S1 (AR3) : un nom de la banque d'un autre genre est remplace dans la meme transaction. Marqueur : nom_banque_id
  -- non nul ET nom inchange (groupes_nommer_trg l'efface des qu'un nom est saisi). Un nom saisi n'est jamais touche.
  IF v_g.nom_banque_id IS NOT NULL THEN
    SELECT b.genre INTO v_genre_nom
      FROM private.noms_classes b
     WHERE b.id = v_g.nom_banque_id AND b.nom_fr = v_g.libelle;
    IF v_genre_nom IN ('hommes', 'femmes') AND v_genre_nom <> v_genre THEN
      v_acteur := (SELECT a.profile_id FROM private.ge_acteur() a LIMIT 1);
      -- Le meme verrou que le declencheur de nommage (reentrant) : deux gestes ne prennent pas le meme nom libre.
      PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('noms-classes', 0));
      SELECT c.o_id, c.o_nom INTO v_nom_id, v_nom FROM private.nom_classe_choisir(v_genre) AS c;
      IF v_nom_id IS NOT NULL THEN
        UPDATE public.groupes SET libelle = v_nom, nom_banque_id = v_nom_id WHERE id = p_classe;
        INSERT INTO private.ge_journal (geste, acteur_id, cible_type, cible_id, issue, code, motif, details)
        VALUES ('nom_banque_rectifie', v_acteur, 'classe', p_classe, 'fait', 'nom_banque_rectifie',
                'nom de la banque rectifie au genre fixe par le premier eleve',
                pg_catalog.jsonb_build_object('eleve', p_eleve, 'genre', v_genre,
                  'nomAvant', v_g.libelle, 'nomApres', v_nom));
      ELSE
        INSERT INTO private.ge_journal (geste, acteur_id, cible_type, cible_id, issue, code, motif, details)
        VALUES ('nom_banque_rectifie', v_acteur, 'classe', p_classe, 'refuse', 'aucun_nom_libre',
                'aucun nom libre du bon genre dans la banque : le nom reste',
                pg_catalog.jsonb_build_object('eleve', p_eleve, 'genre', v_genre, 'nom', v_g.libelle));
      END IF;
    END IF;
  END IF;
  RETURN v_genre;$b$,
    1, 'nom-banque');
  EXECUTE v_def;
END
$retouches$;

-- ---------------------------------------------------------------------------
-- 2 bis. Les commentaires qui portent l'empreinte md5_functiondef d'une fonction retouchee (20261023000000) la suivent
-- ---------------------------------------------------------------------------
DO $empreintes$
DECLARE
  v_f regprocedure;
  v_com text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'app_private.verifier_affectation_enseignant(uuid,uuid,boolean)'::regprocedure,
    'public.enseignants_conseilles(uuid,uuid,jsonb,text,boolean,jsonb,text,integer)'::regprocedure,
    'public.enseignants_pour(uuid)'::regprocedure,
    'public.enseignants_pour_public(text)'::regprocedure,
    'private.moteur_sujets(text,uuid[],uuid[])'::regprocedure,
    'private.ge_fixer_genre_classe(uuid,uuid)'::regprocedure,
    'private.ge_placement_refus(uuid,uuid)'::regprocedure,
    'private.ge_signaux(uuid)'::regprocedure,
    'private.ge_signalees(date)'::regprocedure,
    'private.vitrine_cartes(uuid,text,jsonb)'::regprocedure,
    'public.lister_eleves(text,text,jsonb,text,text,integer)'::regprocedure,
    'public.lister_arrivees(text,text,jsonb,text,integer)'::regprocedure,
    'public.lire_famille(uuid)'::regprocedure,
    'private.remplacant_eligible_sans_genre(uuid,uuid)'::regprocedure,
    'public.remplacement_enseignant_compatible(uuid,uuid)'::regprocedure
  ] LOOP
    v_com := pg_catalog.obj_description(v_f::oid, 'pg_proc');
    IF v_com LIKE '%md5_functiondef=%' THEN
      EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v_f,
        pg_catalog.regexp_replace(v_com, 'md5_functiondef=[0-9a-f]{32}',
          'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(v_f)), 'g'));
    END IF;
  END LOOP;
END
$empreintes$;

-- ---------------------------------------------------------------------------
-- 3. Proprietaire, droits, commentaire de l'aide (les retouchees gardent les leurs : CREATE OR REPLACE)
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_role text;
  v_aide regprocedure;
BEGIN
  FOREACH v_aide IN ARRAY ARRAY['private.enseignant_recrute(uuid)'::regprocedure, 'private.photo_eleve_cle(text,text)'::regprocedure] LOOP
  EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_aide);
  EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC', v_aide);
  FOREACH v_role IN ARRAY ARRAY['anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
      EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM %I', v_aide, v_role);
    END IF;
  END LOOP;
  END LOOP;
  EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', 'private.enseignant_recrute(uuid)'::regprocedure,
    'CL-S1 (AR2) : un compte enseignant est-il recrute ? Faux pour une candidature d''enseignant qui n''est pas en cours et confirmee ; vrai sans candidature (importe). guard_type=PRIVATE_HELPER; owner=postgres; search_path=""; STABLE; aucun droit pour les roles de l''API; date=2026-11-29.');
  EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', 'private.photo_eleve_cle(text,text)'::regprocedure,
    'CL-S1 : la regle unique de la photo d''un eleve (avatar de student_profiles, repli sur la photo du profil, sinon NULL). guard_type=PRIVATE_HELPER; owner=postgres; search_path=""; IMMUTABLE; aucun droit pour les roles de l''API; date=2026-11-29.');
END
$droits$;

-- ---------------------------------------------------------------------------
-- 4. Postflight : attributs, droits, ASCII, ancres, fonctions retouchees
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_ligne record;
  v_role text;
BEGIN
  FOR v_ligne IN
    SELECT * FROM (VALUES
      ('app_private.verifier_affectation_enseignant(uuid,uuid,boolean)', '4f196a970e58a7bb54f0ea6ef14c0ad5', 'v', false, 'private.enseignant_recrute('),
      ('public.enseignants_conseilles(uuid,uuid,jsonb,text,boolean,jsonb,text,integer)', '53935679643a96e3b8bd7dc29fe80f81', 's', true, 'CANDIDAT_EN_RECRUTEMENT'),
      ('public.enseignants_pour(uuid)', '0ff7544e5b3da500e46a28a2803e2087', 'v', true, 'private.enseignant_recrute('),
      ('public.enseignants_pour_public(text)', '64e6985bf0f7665d4f041859431cd603', 's', true, 'private.enseignant_recrute('),
      ('private.moteur_sujets(text,uuid[],uuid[])', 'f61626d200deb48939a768544002f9c6', 's', true, 'private.photo_eleve_cle('),
      ('private.ge_placement_refus(uuid,uuid)', '65c14439eaa450cec3c23423fa35b917', 's', true, 'private.photo_eleve_cle('),
      ('private.ge_signaux(uuid)', 'ae9efdbc9d32520de265d850cb5b5b8b', 's', true, 'private.photo_eleve_cle('),
      ('private.ge_signalees(date)', '4263b148e254cc33e450415f7da3f248', 's', true, 'private.photo_eleve_cle('),
      ('private.vitrine_cartes(uuid,text,jsonb)', '4dc5a2c9cc9deabd24916bdb72732d35', 's', true, 'private.photo_eleve_cle('),
      ('public.lister_eleves(text,text,jsonb,text,text,integer)', 'babb29310ab3cd936583f76b82b01bc4', 's', true, 'private.photo_eleve_cle('),
      ('public.lister_arrivees(text,text,jsonb,text,integer)', 'c43d641cfce63388a42ed8c8bb349a32', 's', true, 'private.photo_eleve_cle('),
      ('public.lire_famille(uuid)', 'f334a1898007ba805f89d8d707d2452a', 'v', true, 'private.photo_eleve_cle('),
      ('private.remplacant_eligible_sans_genre(uuid,uuid)', 'f8c80f095e50ba8b96595ef51af92bb5', 's', true, 'private.enseignant_recrute('),
      ('public.remplacement_enseignant_compatible(uuid,uuid)', 'c47f855f5ddd2a53298e1576cf785522', 's', true, 'private.enseignant_recrute('),
      ('private.photo_eleve_cle(text,text)', '', 'i', false, 'btrim'),
      ('private.ge_fixer_genre_classe(uuid,uuid)', '8ed65e2bafcf7b7694e3d9de173b27b6', 'v', true, 'nom_banque_rectifie'),
      ('private.enseignant_recrute(uuid)', '', 's', true, 'type_code = ''enseignant''')
    ) AS t(signature, avant, volatilite, definer, marque)
  LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                    WHERE p.oid = pg_catalog.to_regprocedure(v_ligne.signature)
                      AND p.provolatile = v_ligne.volatilite
                      AND p.prosecdef = v_ligne.definer
                      AND p.proowner = 'postgres'::pg_catalog.regrole
                      AND p.proconfig @> ARRAY['search_path=""']
                      AND pg_catalog.md5(p.prosrc) <> v_ligne.avant
                      AND pg_catalog.strpos(p.prosrc, v_ligne.marque) > 0) THEN
      RAISE EXCEPTION 'CL-S1 : % n''a pas les attributs ou la retouche attendus', v_ligne.signature;
    END IF;
    FOREACH v_role IN ARRAY ARRAY['public', 'anon', 'service_role', 'agent_ro'] LOOP
      IF (v_role = 'public' OR EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role))
         AND v_ligne.signature NOT LIKE 'public.%'
         AND pg_catalog.has_function_privilege(v_role, pg_catalog.to_regprocedure(v_ligne.signature), 'EXECUTE') THEN
        RAISE EXCEPTION 'CL-S1 : % peut executer %', v_role, v_ligne.signature;
      END IF;
    END LOOP;
  END LOOP;
  -- Les lectures publiques gardent leur droit pour authenticated, et jamais anon.
  IF pg_catalog.has_function_privilege('anon', 'public.enseignants_conseilles(uuid,uuid,jsonb,text,boolean,jsonb,text,integer)'::pg_catalog.regprocedure, 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.enseignants_pour_public(text)'::pg_catalog.regprocedure, 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.enseignants_pour(uuid)'::pg_catalog.regprocedure, 'EXECUTE') THEN
    RAISE EXCEPTION 'CL-S1 : anon ne doit executer aucune lecture d''enseignants';
  END IF;
  IF pg_catalog.has_function_privilege('authenticated', 'private.enseignant_recrute(uuid)'::pg_catalog.regprocedure, 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.photo_eleve_cle(text,text)'::pg_catalog.regprocedure, 'EXECUTE') THEN
    RAISE EXCEPTION 'CL-S1 : authenticated ne doit pas executer les aides privees';
  END IF;
  -- L'aide est ASCII et n'ecrit rien (les fonctions retouchees gardent leurs accents d'origine ; le fichier est ASCII).
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
              WHERE p.oid = 'private.enseignant_recrute(uuid)'::pg_catalog.regprocedure
                AND p.prosrc ~ '[^[:ascii:]]') THEN
    RAISE EXCEPTION 'CL-S1 : private.enseignant_recrute porte un caractere non ASCII';
  END IF;
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
              WHERE p.oid = 'private.enseignant_recrute(uuid)'::pg_catalog.regprocedure
                AND p.prosrc ~* '\m(insert\s+into|update\s+[a-z_.]+\s+set|log_sensitive_access|ge_journal)\M') THEN
    RAISE EXCEPTION 'CL-S1 : private.enseignant_recrute ne doit rien ecrire';
  END IF;
  -- L'ancien marqueur de la photo a disparu du moteur (il lit la regle unique).
  IF pg_catalog.strpos((SELECT p.prosrc FROM pg_catalog.pg_proc p
                         WHERE p.oid = 'private.moteur_sujets(text,uuid[],uuid[])'::pg_catalog.regprocedure),
                       'sp.avatar_storage_key IS NOT NULL') > 0 THEN
    RAISE EXCEPTION 'CL-S1 : le moteur lit encore avatar_storage_key pour la photo';
  END IF;
END
$postflight$;
