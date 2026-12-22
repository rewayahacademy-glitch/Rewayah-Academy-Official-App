-- Visiteur sans compte, chaîne d'audit, vitrine et second appareil (20261222010000).
BEGIN;
CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN RAISE EXCEPTION 'VISITEUR ROUGE : %', p_label; END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;

SELECT pg_temp.vrai(NOT has_function_privilege('anon', 'public.app_config_int(text,integer)', 'EXECUTE'),
  'un visiteur ne lit aucun réglage');
SELECT pg_temp.vrai(has_function_privilege('authenticated', 'public.app_config_int(text,integer)', 'EXECUTE'),
  'un compte connecté garde la lecture');
INSERT INTO public.app_config (key, value) VALUES
  ('essai.visiteur.entier', '42'::jsonb), ('essai.visiteur.texte', '"USD"'::jsonb),
  ('essai.visiteur.decimal', '0.5'::jsonb), ('essai.visiteur.negatif', '-3'::jsonb);
SELECT pg_temp.vrai(public.app_config_int('essai.visiteur.entier', 1) = 42, 'un entier se lit');
SELECT pg_temp.vrai(public.app_config_int('essai.visiteur.negatif', 1) = -3, 'un entier négatif se lit');
SELECT pg_temp.vrai(public.app_config_int('essai.visiteur.texte', 7) = 7, 'un texte rend le défaut, sans erreur');
SELECT pg_temp.vrai(public.app_config_int('essai.visiteur.decimal', 7) = 7, 'un décimal rend le défaut, sans erreur');
SELECT pg_temp.vrai(public.app_config_int('essai.visiteur.absent', 9) = 9, 'un réglage absent rend le défaut');

SELECT pg_temp.vrai(NOT EXISTS (
  SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
   WHERE n.nspname = 'public'
     AND c.relname IN ('mes_appareils_v', 'mes_codes_appairage_v', 'presence_seance_v', 'verset', 'jetons_agent',
                       'video_token_grants', 'contract_acceptances', 'audit_logs_default', 'library_resource')
     AND has_table_privilege('anon', c.oid, 'SELECT,INSERT,UPDATE,DELETE')), 'aucun droit du visiteur sur ces tables');
SELECT pg_temp.vrai(has_table_privilege('authenticated', 'public.verset', 'SELECT'), 'le Coran se lit une fois connecté');

SELECT pg_temp.vrai(EXISTS (SELECT 1 FROM pg_indexes
   WHERE schemaname = 'app_private' AND indexname = 'audit_chaine_audit_cree_le_idx'), 'l''index de la chaîne existe');
SELECT pg_temp.vrai((SELECT count(*) FROM pg_proc
   WHERE proname IN ('vitrine_pour_eleve', 'apercu_vitrine_eleve', 'choisir_carte_vitrine')
     AND 'work_mem=32MB' = ANY (proconfig) AND 'search_path=""' = ANY (proconfig)) = 3,
  'la vitrine trie en mémoire et garde son chemin fermé');
SELECT pg_temp.vrai(public.app_config_int('salle.second_appareil.battement_perime_s', 0) = 15, 'un onglet muet se périme en 15 s');
ROLLBACK;
