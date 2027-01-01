-- LA CIVILITE SUIT LE GENRE (directeur, 01/01/2027 : « C'est une femme. »). L'eleve lisait « Avec Sayyid … » pour une enseignante :
-- teacher_profiles.titre est vide pour tous, et l'application mettait alors « Sayyid ». La regle, ecrite une fois : le titre
-- choisi, sinon le genre du profil, sinon aucun titre ; jamais devine. Aucune donnee n'est ecrite. Rejouable, 0 effacement.
SET LOCAL lock_timeout = '5s';

CREATE OR REPLACE FUNCTION private.titre_enseignant(p_titre text, p_genre public.gender)
RETURNS text
LANGUAGE sql IMMUTABLE SET search_path = ''
AS $$
  SELECT coalesce(p_titre, CASE p_genre WHEN 'female' THEN 'sayyida' WHEN 'male' THEN 'sayyid' END);
$$;
REVOKE ALL ON FUNCTION private.titre_enseignant(text, public.gender) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.titre_enseignant(text, public.gender) TO authenticated, service_role;
DO $agent$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = 'agent_ro') THEN
    GRANT EXECUTE ON FUNCTION private.titre_enseignant(text, public.gender) TO agent_ro;
  END IF;
END
$agent$;

-- La Classe de la famille et de l'eleve (accueils, Ma classe, salle, messages) : la vue, avec ses options d'avant.
DO $vue$
DECLARE
  v_def text := pg_catalog.pg_get_viewdef('public.mes_groupes_famille_v'::pg_catalog.regclass);
  v_opt text := (SELECT pg_catalog.array_to_string(c.reloptions, ', ') FROM pg_catalog.pg_class c WHERE c.oid = 'public.mes_groupes_famille_v'::pg_catalog.regclass);
BEGIN
  IF pg_catalog.strpos(v_def, 'titre_enseignant(') > 0 THEN
    RETURN;
  END IF;
  IF pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, 'tp.titre AS teacher_titre', '')) <> pg_catalog.length('tp.titre AS teacher_titre')
     OR pg_catalog.strpos(v_def, 'tp_p.first_name, tp.titre,') = 0 THEN
    RAISE EXCEPTION 'mes_groupes_famille_v : le titre est introuvable';
  END IF;
  v_def := pg_catalog.replace(v_def, 'tp.titre AS teacher_titre', 'private.titre_enseignant(tp.titre, tp_p.gender) AS teacher_titre');
  v_def := pg_catalog.replace(v_def, 'tp_p.first_name, tp.titre,', 'tp_p.first_name, tp_p.gender, tp.titre,');
  EXECUTE 'CREATE OR REPLACE VIEW public.mes_groupes_famille_v' || coalesce(' WITH (' || v_opt || ')', '') || ' AS ' || v_def;
END
$vue$;

-- Les autres lectures du titre : mission du controleur, listes et dossier des classes, enseignants conseilles, heures de chacun.
SELECT private.lot1_inserer('public.ma_mission_controle()'::regprocedure, '''enseignant_titre'', tp.titre,', '''enseignant_titre'', private.titre_enseignant(tp.titre, t.gender),');
SELECT private.lot1_inserer((SELECT p.oid::regprocedure FROM pg_catalog.pg_proc p WHERE p.proname = 'moteur_classes' AND p.pronamespace = 'private'::regnamespace),
  'tp.first_name, tp.last_name, tpp.titre', 'tp.first_name, tp.last_name, private.titre_enseignant(tpp.titre, tp.gender)');
SELECT private.lot1_inserer('private.cl_lignes_json(uuid[],date,boolean)'::regprocedure, '''titre'', tp.titre,', '''titre'', private.titre_enseignant(tp.titre, t.gender),');
SELECT private.lot1_inserer('public.lister_classes(text,text,jsonb,text,text,integer)'::regprocedure, 'tp.titre AS ens_titre', 'private.titre_enseignant(tp.titre, t.gender) AS ens_titre');
SELECT private.lot1_inserer('public.dossier_classe(uuid)'::regprocedure, '''titre'', tp.titre, ''photo''', '''titre'', private.titre_enseignant(tp.titre, t.gender), ''photo''');
SELECT private.lot1_inserer('public.enseignants_conseilles(uuid,uuid,jsonb,text,boolean,jsonb,text,integer)'::regprocedure, 'd.fuseau, tp.titre, coalesce(', 'd.fuseau, private.titre_enseignant(tp.titre, p.gender) AS titre, coalesce(');
SELECT private.lot1_inserer('public.horloge_interlocuteurs(uuid)'::regprocedure, '''titre'', v_tp.titre,', '''titre'', private.titre_enseignant(v_tp.titre, v_prof.gender),');

-- L'empreinte F86 de l'horloge suit son nouveau texte.
DO $empreinte$
DECLARE
  v_com text := pg_catalog.obj_description('public.horloge_interlocuteurs(uuid)'::regprocedure, 'pg_proc');
BEGIN
  IF v_com LIKE '%md5_functiondef=%' THEN
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION public.horloge_interlocuteurs(uuid) IS %L', pg_catalog.regexp_replace(v_com,
      'md5_functiondef=[0-9A-Za-z_]+', 'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef('public.horloge_interlocuteurs(uuid)'::regprocedure))));
  END IF;
END
$empreinte$;
