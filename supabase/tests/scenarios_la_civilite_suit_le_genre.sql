-- LA CIVILITE SUIT LE GENRE (directeur, 01/01/2027 ; 20261226402100) : titre choisi, sinon le genre, sinon rien ; jamais devine.
-- La garde de la fin echoue si une lecture du titre contourne private.titre_enseignant.
\set ON_ERROR_STOP on
BEGIN;
\ir _paiement_fixtures.sql
CREATE FUNCTION pg_temp.vrai(p boolean, l text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF p IS NOT TRUE THEN RAISE EXCEPTION 'ROUGE : %', l; END IF; RAISE NOTICE 'OK %', l; END $$;
SELECT pg_temp.vrai(private.titre_enseignant(NULL, 'female') = 'sayyida' AND private.titre_enseignant(NULL, 'male') = 'sayyid'
  AND private.titre_enseignant(NULL, NULL) IS NULL AND private.titre_enseignant('sayyida', 'male') = 'sayyida', 'la regle : choisi, sinon le genre, sinon rien');
SELECT essai.creer_foyer(1); SELECT essai.creer_eleve(1, 1, 'a_jour', 'ordinaire');
CREATE FUNCTION pg_temp.lu(p_qui uuid, p_role text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text; BEGIN PERFORM essai.qui(p_qui, p_role, essai.foyer(1)); SET LOCAL ROLE authenticated;
  SELECT coalesce(teacher_titre, 'aucun') || ' ' || coalesce(public.horloge_interlocuteurs(groupe_id) -> 'enseignant' ->> 'titre', 'aucun') INTO v FROM public.mes_groupes_famille_v; RESET ROLE; RETURN v; END $$;
SELECT pg_temp.vrai(pg_temp.lu(essai.eleve(1), 'student') = 'sayyida sayyida' AND pg_temp.lu(essai.titulaire(1), 'guardian') = 'sayyida sayyida', 'une enseignante sans titre saisi : Sayyida, chez l''eleve et sa famille');
UPDATE public.profiles SET gender = 'male' WHERE id = essai.prof(1);
SELECT pg_temp.vrai(pg_temp.lu(essai.eleve(1), 'student') = 'sayyid sayyid', 'un enseignant : Sayyid');
UPDATE public.profiles SET gender = NULL WHERE id = essai.prof(1);
SELECT pg_temp.vrai(pg_temp.lu(essai.eleve(1), 'student') = 'aucun aucun', 'genre inconnu : aucun titre');
SELECT pg_temp.vrai((SELECT reloptions::text FROM pg_class WHERE oid = 'public.mes_groupes_famille_v'::regclass) = '{security_barrier=true}', 'la vue garde sa protection');
DO $garde$
DECLARE v text;
BEGIN
  SELECT string_agg(p.oid::regprocedure::text, ', ') INTO v FROM pg_proc p
   WHERE p.prokind = 'f' AND p.pronamespace::regnamespace::text IN ('public', 'private', 'app_private')
     AND p.proname NOT IN ('titre_enseignant', 'mes_donnees_export')  -- l'export rend la donnee telle qu'elle est gardee
     AND p.prosrc ~ 'teacher_profiles' AND p.prosrc ~ '\m(tp|tpp|v_tp|ens|t|e)\.titre\M' AND p.prosrc !~ 'titre_enseignant\(';
  IF v IS NOT NULL THEN RAISE EXCEPTION 'ROUGE : le titre se lit sans private.titre_enseignant : %', v; END IF;
  SELECT string_agg(viewname, ', ') INTO v FROM pg_views
   WHERE schemaname IN ('public', 'private') AND definition ~ 'teacher_profiles' AND definition ~ '\.titre\M' AND definition !~ 'titre_enseignant\(' AND definition !~ 'COALESCE\(remplt\.titre';
  IF v IS NOT NULL THEN RAISE EXCEPTION 'ROUGE : une vue lit le titre sans la regle : %', v; END IF;
  RAISE NOTICE 'OK aucune lecture du titre ne contourne la regle';
END
$garde$;
ROLLBACK;
