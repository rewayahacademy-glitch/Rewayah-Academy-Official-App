-- D (31/12/2026) : la direction lit le jour et l'heure choisis, a la minute, dans le fuseau de la famille ; personne d'autre.
\set ON_ERROR_STOP on
BEGIN;
\ir _paiement_fixtures.sql
SELECT essai.creer_foyer(1);
SELECT essai.creer_eleve(1, 1, 'demande', 'ordinaire'), essai.creer_eleve(1, 2, 'demande', 'ordinaire'),
       essai.creer_eleve(1, 3, 'attente_classe', 'ordinaire');
UPDATE public.demandes_horaires_famille
   SET jours = ARRAY[2, 4]::smallint[], heures_locales = ARRAY[19, 20]::smallint[], minutes_locales = ARRAY[30, 0]::smallint[]
 WHERE eleve_id = essai.eleve(1, 1);
UPDATE public.demandes_horaires_famille SET etat = 'retiree', fermeture_raison = 'essai essai', fermee_le = now()
 WHERE eleve_id = essai.eleve(1, 2);
DO $$
DECLARE v jsonb; v_ids uuid[] := ARRAY[essai.eleve(1, 1), essai.eleve(1, 2), essai.eleve(1, 3)];
BEGIN
  PERFORM essai.qui('a0000000-0000-4000-8000-000000000001', 'admin');
  PERFORM set_config('request.jwt.claims', '{"aal":"aal2","app_metadata":{"role":"admin"}}', true);
  PERFORM set_config('test.jwt', '{"aal":"aal2","app_metadata":{"role":"admin"}}', true);
  SET LOCAL ROLE authenticated;
  v := public.creneaux_choisis_direction(v_ids);
  RESET ROLE;
  IF (SELECT count(*) FROM jsonb_object_keys(v)) <> 1
     OR v -> essai.eleve(1, 1)::text -> 'creneaux' IS DISTINCT FROM
        '[{"jour": 2, "heure": 19, "minute": 30}, {"jour": 4, "heure": 20, "minute": 0}]'::jsonb
     OR v -> essai.eleve(1, 1)::text ->> 'fuseau' <> 'Europe/Paris' THEN
    RAISE EXCEPTION 'creneaux choisis inattendus : %', v;
  END IF;
  -- La famille ne passe pas par cette porte.
  PERFORM essai.qui(essai.titulaire(1), 'guardian', essai.foyer(1));
  SET LOCAL ROLE authenticated;
  BEGIN
    PERFORM public.creneaux_choisis_direction(v_ids);
    RAISE EXCEPTION 'une famille a lu les creneaux de la direction';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  RESET ROLE;
  IF has_function_privilege('anon', 'public.creneaux_choisis_direction(uuid[])', 'EXECUTE') THEN
    RAISE EXCEPTION 'anon peut lire';
  END IF;
  RAISE NOTICE 'OK creneaux choisis';
END $$;
ROLLBACK;
