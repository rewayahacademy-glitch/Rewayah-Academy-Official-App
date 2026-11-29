-- GE V1-FAMILLE-GESTES (29/11/2026) : la page Famille donne a la direction les gestes de chaque personne.
--
-- Directeur, 29/11/2026 : une titulaire voulait etre tutrice seulement ; l'arbre de sa famille la montrait "Apprend
-- aussi" avec, en dessous, une carte "Adulte qui apprend" sans nom. "Le systeme ne permet pas de changer son statut.
-- Il faut ajouter cette fonction [...] et vois ce qui manque pour que la direction puisse bien tout gerer. Et attention
-- au bricolage par-ci par-la."
--
-- Ce que le fichier pose :
--   1. K7 public.ajouter_profil_eleve_adulte(p_profil, p_langue_cours, p_niveau, p_motif, p_cle) : la direction ajoute
--      un profil d'eleve adulte a un tuteur d'une famille qui n'en a jamais eu ("Suit aussi des cours"). C'etait le
--      seul geste qui manquait : creer_profil_eleve_titulaire() est reserve au titulaire connecte, pour lui-meme. Meme
--      socle que K1 a K5 (private.ge_ouvrir, verrous foyer puis eleve, idempotence, private.corrections_comptes avant et
--      apres, journal, audit, notification compte_corrige de nature profil_eleve_ajoute). Un tuteur dont le profil
--      d'eleve a ete retire est refuse (a_retablir) : l'ecran propose alors "Retablir le profil d'eleve"
--      (retablir_profil_eleve, deja la), jamais deux gestes pour la meme chose.
--      titulaire_profile_id = p_profil : c'est la seule valeur non nulle que permet le CHECK
--      student_profiles_titulaire_meme_profil, celle de creer_profil_eleve_titulaire(), celle des 7 profils d'eleve
--      adultes actifs en production (releve du 29/11), et celle qui fait apparaitre le profil d'un tuteur qui apprend
--      dans public.profils_du_foyer_v (20261111100000).
--   2. public.apercu_correction connait K7 (retouche par ancre : une branche de plus, rien d'autre ne change ; la
--      fonction reste STABLE et n'ecrit rien).
--   3. public.lire_famille dit, pour CHAQUE adulte, ce que l'ecran doit savoir pour choisir les gestes (retouche par
--      ancres, la fonction reste VOLATILE : elle ecrit le journal des acces, consigne 13) :
--        * titulaire : role, profilRetire ;
--        * second adulte : matricule, genre, role, apprend, eleve (phase, signaux, classe), profilRetire (il n'avait
--          rien de son profil d'eleve : un second adulte qui apprend etait invisible comme eleve) ;
--        * autres adultes : role, apprend, eleve, profilRetire ; et les adultes dont le profil d'eleve adulte a ete
--          retire restent dans l'arbre (autrement, apres un retrait, la personne n'avait plus de carte ou la retrouver
--          pour "Retablir"), sans phase (nulle) ; aucun filtre de role n'est ajoute (tout profil autonome hors comptes
--          officiels, comme avant) ;
--        * le profil d'eleve d'un adulte est construit par UNE aide (private.ge_famille_eleve_adulte), la meme pour le
--          titulaire, le second adulte et les autres adultes : le bloc du titulaire est remplace par cet appel.
--
-- Rien n'est supprime ; aucune donnee existante n'est touchee a l'installation. Aucun caractere non ASCII dans le code
-- executable. FICHIER SANS MOT D'EFFACEMENT (compte : 0) ; sans BEGIN ni COMMIT de premier niveau.

-- ---------------------------------------------------------------------------
-- 0. Preflight : ce qui est attendu est la, ce lot n'est pas deja installe
-- ---------------------------------------------------------------------------
DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.ge_ouvrir(text,uuid,jsonb,text,boolean)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_refuser(text,jsonb,text,jsonb,text,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_verrouiller(text,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_foyer_de(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_notifier_personne(uuid,text,jsonb,text,text)') IS NULL
     OR pg_catalog.to_regprocedure('private.exiger_capacite(text)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_comptes_deja(text,jsonb,text,uuid,text[],jsonb)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_comptes_etat(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_comptes_conclure(text,uuid,jsonb,uuid,uuid,uuid,text,jsonb)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_est_officiel(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_phase(uuid,date)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_signaux(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('public.retirer_profil_eleve(uuid,text,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('public.retablir_profil_eleve(uuid,text,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('public.apercu_correction(text,uuid,jsonb)') IS NULL
     OR pg_catalog.to_regprocedure('public.lire_famille(uuid)') IS NULL
     OR pg_catalog.to_regclass('private.corrections_comptes') IS NULL
     OR pg_catalog.to_regclass('private.gestes_catalogue') IS NULL
     OR pg_catalog.to_regclass('public.langues_cours') IS NULL THEN
    RAISE EXCEPTION 'GE-FAMILLE-GESTES : installer d''abord le socle, V1-S-COMPTES, V1-S-PERSONNES et 20261210196000';
  END IF;
  IF (SELECT p.provolatile FROM pg_catalog.pg_proc p WHERE p.oid = 'public.lire_famille(uuid)'::pg_catalog.regprocedure) <> 'v' THEN
    RAISE EXCEPTION 'GE-FAMILLE-GESTES : public.lire_famille doit deja etre VOLATILE (20261210196000)';
  END IF;
  IF pg_catalog.to_regprocedure('public.ajouter_profil_eleve_adulte(uuid,text,text,text,uuid)') IS NOT NULL
     OR EXISTS (SELECT 1 FROM private.gestes_catalogue g WHERE g.nom = 'ajouter_profil_eleve_adulte') THEN
    RAISE EXCEPTION 'GE-FAMILLE-GESTES : le lot est deja installe';
  END IF;
  -- Les valeurs que le geste ecrit doivent etre celles que la base accepte.
  IF NOT EXISTS (SELECT 1 FROM public.cohortes_age c WHERE c.code = 'adulte_18_plus') THEN
    RAISE EXCEPTION 'GE-FAMILLE-GESTES : la cohorte adulte_18_plus manque';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint c
                  WHERE c.conrelid = 'public.student_profiles'::pg_catalog.regclass
                    AND c.conname = 'student_profiles_titulaire_meme_profil'
                    AND pg_catalog.pg_get_constraintdef(c.oid) LIKE '%titulaire_profile_id = profile_id%') THEN
    RAISE EXCEPTION 'GE-FAMILLE-GESTES : la contrainte student_profiles_titulaire_meme_profil a change, relire le choix de titulaire_profile_id';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint c
                  WHERE c.conrelid = 'public.student_profiles'::pg_catalog.regclass
                    AND c.conname = 'student_profiles_niveau_declare_check'
                    AND pg_catalog.pg_get_constraintdef(c.oid) LIKE '%debut_lettres%'
                    AND pg_catalog.pg_get_constraintdef(c.oid) LIKE '%lettres_avec_aide%'
                    AND pg_catalog.pg_get_constraintdef(c.oid) LIKE '%lecture_lente%'
                    AND pg_catalog.pg_get_constraintdef(c.oid) LIKE '%lecture_courante%'
                    AND pg_catalog.pg_get_constraintdef(c.oid) LIKE '%memorisation_partielle%') THEN
    RAISE EXCEPTION 'GE-FAMILLE-GESTES : la liste des niveaux declares a change, relire private.ge_famille_verif_profil_adulte';
  END IF;
END
$preflight$;

-- Retouche par ancre : une ancre trouvee exactement le nombre de fois attendu, sinon la migration s'arrete.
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
    RAISE EXCEPTION 'GE-FAMILLE-GESTES : ancre % trouvee % fois (% attendue)', p_nom, v_n, p_n;
  END IF;
  RETURN pg_catalog.replace(p_def, p_avant, p_apres);
END;
$f$;

-- L'empreinte F86 du commentaire d'une fonction suit sa definition (sans effet si le commentaire n'en porte pas).
CREATE OR REPLACE FUNCTION pg_temp.empreinte(p_f regprocedure)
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

-- ---------------------------------------------------------------------------
-- 1. Le catalogue des gestes (lu par l'ecran Equipe et par l'agent IA)
-- ---------------------------------------------------------------------------
INSERT INTO private.gestes_catalogue (nom, capacite, rubrique, description, parametres, lecture, agent, lot) VALUES
  ('ajouter_profil_eleve_adulte', 'comptes.corriger', 'comptes',
   'Ajouter un profil d''eleve adulte a un tuteur d''une famille qui n''en a jamais eu : il suit aussi des cours',
   '[{"nom":"p_profil","type":"uuid","requis":true,"sens":"le compte du tuteur"},{"nom":"p_langue_cours","type":"text","requis":true,"sens":"une langue active de langues_cours, celles que l''inscription propose"},{"nom":"p_niveau","type":"text","requis":false,"sens":"niveau declare ; vide : inconnu"},{"nom":"p_motif","type":"text","requis":true,"sens":"pourquoi, de 3 a 500 signes"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d''idempotence"}]'::jsonb,
   false, 'jamais', 'V1-FAMILLE-GESTES');

-- ---------------------------------------------------------------------------
-- 2. Aides privees (aucun droit pour les roles de l'API)
-- ---------------------------------------------------------------------------

-- Le profil d'eleve d'un adulte, tel que la page Famille le lit : nul s'il n'apprend pas. Une seule definition pour le
-- titulaire, le second adulte et les autres adultes (c'etait le bloc du titulaire de lire_famille, mot pour mot).
CREATE FUNCTION private.ge_famille_eleve_adulte(p_profil uuid, p_jour date)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT CASE WHEN EXISTS (SELECT 1 FROM public.student_profiles sp
                            WHERE sp.profile_id = p_profil AND sp.deleted_at IS NULL) THEN
    pg_catalog.jsonb_build_object(
      'id', p_profil,
      'phase', CASE WHEN private.ge_est_officiel(p_profil) THEN private.ge_phase(p_profil, p_jour) END,
      'signaux', pg_catalog.to_jsonb(private.ge_signaux(p_profil)),
      'classe', (SELECT pg_catalog.jsonb_build_object('id', g.id, 'libelle', g.libelle)
                   FROM public.groupe_membres m
                   JOIN public.groupes g ON g.id = m.groupe_id AND g.ended_at IS NULL
                  WHERE m.student_id = p_profil AND m.left_at IS NULL LIMIT 1))
  END;
$function$;

-- Un profil d'eleve adulte retire existe (il se retablit, il ne se recree pas). Faux pour un profil nul.
CREATE FUNCTION private.ge_famille_profil_retire(p_profil uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT EXISTS (SELECT 1 FROM public.student_profiles sp
                  WHERE sp.profile_id = p_profil AND sp.deleted_at IS NOT NULL
                    AND sp.student_type = 'autonomous');
$function$;

-- K7 : rend NULL si le geste est possible, sinon {code, params}. Ordre : la personne, son role, sa famille, son profil
-- d'eleve, puis les valeurs saisies.
CREATE FUNCTION private.ge_famille_verif_profil_adulte(p_profil uuid, p_langue text, p_niveau text)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_p public.profiles;
  v_langue text := nullif(pg_catalog.btrim(coalesce(p_langue, '')), '');
  v_niveau text := nullif(pg_catalog.btrim(coalesce(p_niveau, '')), '');
BEGIN
  SELECT p.* INTO v_p FROM public.profiles p WHERE p.id = p_profil;
  IF NOT FOUND OR v_p.deleted_at IS NOT NULL THEN
    RETURN pg_catalog.jsonb_build_object('code', 'introuvable', 'params', pg_catalog.jsonb_build_object('cible', 'profil'));
  END IF;
  IF v_p.account_status = 'disabled' THEN
    RETURN pg_catalog.jsonb_build_object('code', 'etat_incompatible', 'params', pg_catalog.jsonb_build_object('etat', 'compte_desactive'));
  END IF;
  -- Un mineur n'est jamais tuteur : il garde son profil d'enfant (K5 change le type, pas ce geste).
  IF EXISTS (SELECT 1 FROM public.student_profiles s WHERE s.profile_id = p_profil AND s.student_type = 'minor') THEN
    RETURN pg_catalog.jsonb_build_object('code', 'pas_adulte', 'params', '{}'::jsonb);
  END IF;
  IF v_p.role IS DISTINCT FROM 'guardian' THEN
    RETURN pg_catalog.jsonb_build_object('code', 'etat_incompatible', 'params', pg_catalog.jsonb_build_object('etat', 'role'));
  END IF;
  IF v_p.household_id IS NULL THEN
    RETURN pg_catalog.jsonb_build_object('code', 'etat_incompatible', 'params', pg_catalog.jsonb_build_object('etat', 'sans_foyer'));
  END IF;
  IF EXISTS (SELECT 1 FROM public.student_profiles s WHERE s.profile_id = p_profil AND s.deleted_at IS NULL) THEN
    RETURN pg_catalog.jsonb_build_object('code', 'deja_fait', 'params', '{}'::jsonb);
  END IF;
  IF EXISTS (SELECT 1 FROM public.student_profiles s WHERE s.profile_id = p_profil AND s.deleted_at IS NOT NULL) THEN
    RETURN pg_catalog.jsonb_build_object('code', 'a_retablir', 'params', '{}'::jsonb);
  END IF;
  -- Les langues que l'inscription propose : celles que publie public.langues_cours_publiques (langues actives).
  IF v_langue IS NULL OR NOT EXISTS (SELECT 1 FROM public.langues_cours l WHERE l.code = v_langue AND l.actif) THEN
    RETURN pg_catalog.jsonb_build_object('code', 'parametre_invalide', 'params', pg_catalog.jsonb_build_object('champ', 'langue_cours'));
  END IF;
  -- Les niveaux de student_profiles_niveau_declare_check (le preflight verifie la liste).
  IF v_niveau IS NOT NULL AND v_niveau <> ALL (ARRAY['debut_lettres', 'lettres_avec_aide', 'lecture_lente',
                                                    'lecture_courante', 'memorisation_partielle']) THEN
    RETURN pg_catalog.jsonb_build_object('code', 'parametre_invalide', 'params', pg_catalog.jsonb_build_object('champ', 'niveau'));
  END IF;
  IF EXISTS (SELECT 1 FROM private.comptes_officiels o WHERE o.profile_id = p_profil) THEN
    RETURN pg_catalog.jsonb_build_object('code', 'etat_incompatible', 'params', pg_catalog.jsonb_build_object('etat', 'role'));
  END IF;
  RETURN NULL;
END;
$function$;

-- ---------------------------------------------------------------------------
-- 3. K7 : le tuteur suit aussi des cours
-- ---------------------------------------------------------------------------
CREATE FUNCTION public.ajouter_profil_eleve_adulte(
  p_profil uuid, p_langue_cours text, p_niveau text, p_motif text, p_cle uuid)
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
  v_langue text := nullif(pg_catalog.btrim(coalesce(p_langue_cours, '')), '');
  v_niveau text := nullif(pg_catalog.btrim(coalesce(p_niveau, '')), '');
  v_foyer uuid;
  v_v jsonb;
  v_avant jsonb;
  v_id uuid := pg_catalog.gen_random_uuid();
BEGIN
  v_o := private.ge_ouvrir('ajouter_profil_eleve_adulte', p_cle,
    pg_catalog.jsonb_build_object('profil', p_profil, 'langue_cours', v_langue, 'niveau', v_niveau), p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  v_acteur := (v_o ->> 'acteur')::uuid;

  -- Verrous : foyer, puis profil. L'etat est relu apres.
  v_foyer := private.ge_foyer_de(p_profil);
  IF v_foyer IS NOT NULL THEN PERFORM private.ge_verrouiller('foyer', v_foyer); END IF;
  IF p_profil IS NOT NULL THEN PERFORM private.ge_verrouiller('eleve', p_profil); END IF;
  IF private.ge_foyer_de(p_profil) IS DISTINCT FROM v_foyer THEN
    v_foyer := private.ge_foyer_de(p_profil);
    IF v_foyer IS NOT NULL THEN PERFORM private.ge_verrouiller('foyer', v_foyer); END IF;
  END IF;

  v_v := private.ge_famille_verif_profil_adulte(p_profil, v_langue, v_niveau);
  IF v_v IS NOT NULL THEN
    IF v_v ->> 'code' = 'deja_fait' THEN
      RETURN private.ge_comptes_deja('ajouter_profil_eleve_adulte', v_o, 'eleve', p_profil,
        ARRAY['ajouter_profil_eleve_adulte', 'retablir_profil_eleve'], pg_catalog.jsonb_build_object('profil', p_profil));
    END IF;
    RETURN private.ge_refuser('ajouter_profil_eleve_adulte', v_o, v_v ->> 'code', v_v -> 'params', 'eleve', p_profil);
  END IF;

  v_avant := private.ge_comptes_etat(p_profil);

  -- Le profil d'eleve adulte, comme creer_profil_eleve_titulaire() le cree (meme type, interface, camera, cohorte,
  -- titulaire_profile_id = la personne elle-meme), avec la langue et le niveau dits par la direction.
  INSERT INTO public.student_profiles
    (profile_id, titulaire_profile_id, student_type, interface_mode, camera_policy, cohorte, langue_cours, niveau_declare)
  VALUES
    (p_profil, p_profil, 'autonomous', 'standard', 'forbidden', 'adulte_18_plus', v_langue, v_niveau);

  INSERT INTO private.corrections_comptes (id, geste, profile_id, foyer_id, acteur_id, cle, avant, apres)
  VALUES (v_id, 'ajouter_profil_eleve_adulte', p_profil, v_foyer, v_acteur, p_cle, v_avant,
          private.ge_comptes_etat(p_profil));

  PERFORM private.ge_notifier_personne(p_profil, 'compte_corrige',
    pg_catalog.jsonb_build_object('nature', 'profil_eleve_ajoute'), '/tuteur', 'compte_corrige:' || v_id::text);

  RETURN private.ge_comptes_conclure('ajouter_profil_eleve_adulte', p_cle, v_o, v_id, p_profil, v_foyer, v_motif,
    pg_catalog.jsonb_build_object('profil', p_profil, 'foyer', v_foyer, 'langueCours', v_langue, 'niveau', v_niveau));
END;
$function$;

-- ---------------------------------------------------------------------------
-- 4. apercu_correction connait K7 (une branche de plus, rien d'autre)
-- ---------------------------------------------------------------------------
DO $apercu$
DECLARE
  v_f constant regprocedure := 'public.apercu_correction(text,uuid,jsonb)'::regprocedure;
BEGIN
  EXECUTE pg_temp.remplacer(pg_catalog.pg_get_functiondef(v_f),
$a$    WHEN 'changer_type_eleve' THEN$a$,
$b$    WHEN 'ajouter_profil_eleve_adulte' THEN
      v_v := private.ge_famille_verif_profil_adulte(p_profil, v_par ->> 'langue_cours', v_par ->> 'niveau');
    WHEN 'changer_type_eleve' THEN$b$,
    1, 'apercu_correction');
  PERFORM pg_temp.empreinte(v_f);
END
$apercu$;

-- ---------------------------------------------------------------------------
-- 5. lire_famille : pour chaque adulte, son role, son profil d'eleve et s'il a ete retire
-- ---------------------------------------------------------------------------
DO $lire_famille$
DECLARE
  v_f constant regprocedure := 'public.lire_famille(uuid)'::regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  -- a. une variable pour le profil d'eleve du second adulte
  v_def := pg_temp.remplacer(v_def,
$a$  v_tit_eleve jsonb := NULL;
BEGIN$a$,
$b$  v_tit_eleve jsonb := NULL;
  v_second_eleve jsonb := NULL;
BEGIN$b$,
    1, 'lire_famille declaration');

  -- b. le profil d'eleve du titulaire : la meme aide que pour les autres adultes
  v_def := pg_temp.remplacer(v_def,
$a$  IF EXISTS (SELECT 1 FROM public.student_profiles sp WHERE sp.profile_id = v_tit AND sp.deleted_at IS NULL) THEN
    v_tit_eleve := pg_catalog.jsonb_build_object(
      'id', v_tit,
      'phase', CASE WHEN private.ge_est_officiel(v_tit) THEN private.ge_phase(v_tit, v_jour) END,
      'signaux', pg_catalog.to_jsonb(private.ge_signaux(v_tit)),
      'classe', (SELECT pg_catalog.jsonb_build_object('id', g.id, 'libelle', g.libelle)
                   FROM public.groupe_membres m
                   JOIN public.groupes g ON g.id = m.groupe_id AND g.ended_at IS NULL
                  WHERE m.student_id = v_tit AND m.left_at IS NULL LIMIT 1));
  END IF;$a$,
$b$  v_tit_eleve := private.ge_famille_eleve_adulte(v_tit, v_jour);$b$,
    1, 'lire_famille profil du titulaire');

  -- c. le titulaire : son role, et s'il a un profil d'eleve retire
  v_def := pg_temp.remplacer(v_def,
$a$    'apprend', v_tit_eleve IS NOT NULL,
    'eleve', v_tit_eleve);$a$,
$b$    'apprend', v_tit_eleve IS NOT NULL,
    'eleve', v_tit_eleve,
    'role', t.role::text,
    'profilRetire', private.ge_famille_profil_retire(v_tit));$b$,
    1, 'lire_famille titulaire');

  -- d. le second adulte : matricule, genre, role, profil d'eleve, profil retire
  v_def := pg_temp.remplacer(v_def,
$a$  IF v_second.id IS NOT NULL OR v_inv.id IS NOT NULL THEN
    v_second_json := pg_catalog.jsonb_build_object(
      'id', v_second.id,$a$,
$b$  v_second_eleve := private.ge_famille_eleve_adulte(v_second.id, v_jour);
  IF v_second.id IS NOT NULL OR v_inv.id IS NOT NULL THEN
    v_second_json := pg_catalog.jsonb_build_object(
      'id', v_second.id,
      'matricule', v_second.immutable_id,
      'genre', v_second.gender::text,
      'role', v_second.role::text,
      'apprend', v_second_eleve IS NOT NULL,
      'eleve', v_second_eleve,
      'profilRetire', private.ge_famille_profil_retire(v_second.id),$b$,
    1, 'lire_famille second adulte');

  -- e. les autres adultes : ceux qui apprennent, et ceux dont le profil d'eleve adulte a ete retire
  v_def := pg_temp.remplacer(v_def,
$a$           'signaux', pg_catalog.to_jsonb(private.ge_signaux(m.id))) ORDER BY m.created_at, m.id), '[]'::jsonb)
    INTO v_autres
    FROM public.profiles m
    JOIN public.student_profiles sp ON sp.profile_id = m.id AND sp.deleted_at IS NULL
   WHERE m.household_id = p_foyer AND m.deleted_at IS NULL AND m.id <> v_tit
     AND m.id IS DISTINCT FROM v_second.id AND sp.student_type = 'autonomous'$a$,
$b$           'signaux', pg_catalog.to_jsonb(private.ge_signaux(m.id)),
           'role', m.role::text,
           'apprend', sp.deleted_at IS NULL,
           'eleve', private.ge_famille_eleve_adulte(m.id, v_jour),
           'profilRetire', sp.deleted_at IS NOT NULL) ORDER BY m.created_at, m.id), '[]'::jsonb)
    INTO v_autres
    FROM public.profiles m
    JOIN public.student_profiles sp ON sp.profile_id = m.id
   WHERE m.household_id = p_foyer AND m.deleted_at IS NULL AND m.id <> v_tit
     AND m.id IS DISTINCT FROM v_second.id AND sp.student_type = 'autonomous'$b$,
    1, 'lire_famille autres adultes');

  EXECUTE v_def;
  PERFORM pg_temp.empreinte(v_f);
END
$lire_famille$;

COMMENT ON FUNCTION public.lire_famille(uuid) IS
  'V1-S-PERSONNES, retouchee par V1-FAMILLE-GESTES (20261210198000): guard_type=CAPACITE:eleves.voir; courriel et whatsapp : CAPACITE:eleves.voir_contact (lecture tracee); owner=postgres; search_path=""; VOLATILE (elle ecrit le journal des acces : 20261210196000); date=2026-11-29. L''arbre d''une famille (DECISIONS F5) ; pour chaque adulte : role, apprend, eleve, profilRetire.';

-- ---------------------------------------------------------------------------
-- 6. Proprietaire, droits, commentaires
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_f pg_catalog.regprocedure;
  v_role text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'private.ge_famille_eleve_adulte(uuid,date)'::pg_catalog.regprocedure,
    'private.ge_famille_profil_retire(uuid)'::pg_catalog.regprocedure,
    'private.ge_famille_verif_profil_adulte(uuid,text,text)'::pg_catalog.regprocedure
  ] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC', v_f);
    FOREACH v_role IN ARRAY ARRAY['anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
      IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
        EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM %I', v_f, v_role);
      END IF;
    END LOOP;
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v_f,
      'V1-FAMILLE-GESTES: guard_type=PRIVATE_HELPER; owner=postgres; search_path=""; aucun droit pour les roles de l''API; date=2026-11-29.');
  END LOOP;

  v_f := 'public.ajouter_profil_eleve_adulte(uuid,text,text,text,uuid)'::pg_catalog.regprocedure;
  EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
  EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC', v_f);
  FOREACH v_role IN ARRAY ARRAY['anon', 'service_role', 'agent_ro'] LOOP
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
      EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM %I', v_f, v_role);
    END IF;
  END LOOP;
  EXECUTE pg_catalog.format('GRANT EXECUTE ON FUNCTION %s TO authenticated', v_f);
  EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v_f,
    'V1-FAMILLE-GESTES (K7): signature=ajouter_profil_eleve_adulte(uuid,text,text,text,uuid); guard_type=CAPACITE:comptes.corriger; owner=postgres; search_path=""; VOLATILE; date=2026-11-29. Le tuteur suit aussi des cours : profil d''eleve adulte cree, transaction unique, motif, cle d''idempotence, reponse uniforme CONTRAT-V1 1.2, rien n''est supprime. Must-pass: supabase/tests/scenarios_ge_famille_gestes.sql.');
END
$droits$;

-- ---------------------------------------------------------------------------
-- 7. Postflight : proprietaire, search_path, volatilite, droits, ASCII, catalogue
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_f pg_catalog.regprocedure;
  v_role text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'private.ge_famille_eleve_adulte(uuid,date)'::pg_catalog.regprocedure,
    'private.ge_famille_profil_retire(uuid)'::pg_catalog.regprocedure,
    'private.ge_famille_verif_profil_adulte(uuid,text,text)'::pg_catalog.regprocedure,
    'public.ajouter_profil_eleve_adulte(uuid,text,text,text,uuid)'::pg_catalog.regprocedure,
    'public.apercu_correction(text,uuid,jsonb)'::pg_catalog.regprocedure,
    'public.lire_famille(uuid)'::pg_catalog.regprocedure
  ] LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                    WHERE p.oid = v_f AND p.prosecdef
                      AND p.proowner = 'postgres'::pg_catalog.regrole
                      AND p.proconfig @> ARRAY['search_path=""']) THEN
      RAISE EXCEPTION 'GE-FAMILLE-GESTES : % n''est pas SECURITY DEFINER, a postgres, search_path vide', v_f;
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_proc p WHERE p.oid = v_f AND p.prosrc ~ '[^[:ascii:]]') THEN
      RAISE EXCEPTION 'GE-FAMILLE-GESTES : % porte un caractere non ASCII dans son code', v_f;
    END IF;
    IF v_f::text LIKE 'private.%' THEN
      FOREACH v_role IN ARRAY ARRAY['public', 'anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
        IF (v_role = 'public' OR EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role))
           AND pg_catalog.has_function_privilege(v_role, v_f, 'EXECUTE') THEN
          RAISE EXCEPTION 'GE-FAMILLE-GESTES : % peut executer l''aide privee %', v_role, v_f;
        END IF;
      END LOOP;
    ELSE
      FOREACH v_role IN ARRAY ARRAY['public', 'anon', 'service_role', 'agent_ro'] LOOP
        IF (v_role = 'public' OR EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role))
           AND pg_catalog.has_function_privilege(v_role, v_f, 'EXECUTE') THEN
          RAISE EXCEPTION 'GE-FAMILLE-GESTES : % peut executer %', v_role, v_f;
        END IF;
      END LOOP;
      IF NOT pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE') THEN
        RAISE EXCEPTION 'GE-FAMILLE-GESTES : authenticated ne peut pas executer %', v_f;
      END IF;
    END IF;
  END LOOP;
  -- Une fonction qui ecrit n'est jamais STABLE (consigne 13) ; une lecture qui n'ecrit rien le reste.
  IF (SELECT p.provolatile FROM pg_catalog.pg_proc p
       WHERE p.oid = 'public.ajouter_profil_eleve_adulte(uuid,text,text,text,uuid)'::pg_catalog.regprocedure) <> 'v'
     OR (SELECT p.provolatile FROM pg_catalog.pg_proc p WHERE p.oid = 'public.lire_famille(uuid)'::pg_catalog.regprocedure) <> 'v' THEN
    RAISE EXCEPTION 'GE-FAMILLE-GESTES : ajouter_profil_eleve_adulte et lire_famille doivent etre VOLATILE';
  END IF;
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
              WHERE p.oid = 'public.apercu_correction(text,uuid,jsonb)'::pg_catalog.regprocedure
                AND (p.provolatile <> 's' OR p.prosrc ~* 'log_sensitive_access'
                     OR p.prosrc ~* '\m(insert\s+into|update\s+[a-z_.]+\s+set)\M')) THEN
    RAISE EXCEPTION 'GE-FAMILLE-GESTES : apercu_correction doit rester une lecture STABLE qui n''ecrit rien';
  END IF;
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.lire_famille(uuid)'::pg_catalog.regprocedure),
                       'private.ge_famille_eleve_adulte(v_tit, v_jour)') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.apercu_correction(text,uuid,jsonb)'::pg_catalog.regprocedure),
                          'ge_famille_verif_profil_adulte') = 0 THEN
    RAISE EXCEPTION 'GE-FAMILLE-GESTES : une retouche par ancre n''a pas pris';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM private.gestes_catalogue g
                  WHERE g.nom = 'ajouter_profil_eleve_adulte' AND g.capacite = 'comptes.corriger'
                    AND g.rubrique = 'comptes' AND g.agent = 'jamais' AND g.lot = 'V1-FAMILLE-GESTES') THEN
    RAISE EXCEPTION 'GE-FAMILLE-GESTES : la ligne du catalogue des gestes manque';
  END IF;
END
$postflight$;
