-- R-03 : le brouillon d'inscription gardé côté serveur.
BEGIN;

INSERT INTO auth.users(id,email) VALUES
 ('c3300000-0000-0000-0000-000000000001','r03-a@example.test'),
 ('c3300000-0000-0000-0000-000000000002','r03-b@example.test'),
 ('c3300000-0000-0000-0000-000000000003','r03-c@example.test');
INSERT INTO public.households(id) VALUES ('c3300000-0000-0000-0000-000000000011');

DO $scenario$
DECLARE
  v jsonb;
  v_refus boolean;
  n int;
BEGIN
  -- Sans session : refus typé 42501.
  PERFORM set_config('request.jwt.claim.sub','',true);
  v_refus := false;
  BEGIN
    PERFORM public.inscription_brouillon_ecrire('{"prenom":"A"}'::jsonb);
  EXCEPTION WHEN SQLSTATE '42501' THEN v_refus := true;
  END;
  IF NOT v_refus THEN RAISE EXCEPTION 'R-03: écriture sans session acceptée'; END IF;

  -- A écrit ; les clés inconnues et les valeurs trop longues sont écartées.
  PERFORM set_config('request.jwt.claim.sub','c3300000-0000-0000-0000-000000000001',true);
  PERFORM public.inscription_brouillon_ecrire(jsonb_build_object(
    'usage','moi','prenom','Alice','nom','Test','intrus','x',
    'numeroTelephone', repeat('9',300), 'sansCode', false));
  v := public.inscription_brouillon_lire();
  IF v IS NULL OR v->>'prenom' <> 'Alice' OR v->>'usage' <> 'moi' THEN
    RAISE EXCEPTION 'R-03: A ne retrouve pas ses réponses (%)', v;
  END IF;
  IF v ? 'intrus' OR v ? 'numeroTelephone' THEN
    RAISE EXCEPTION 'R-03: clé inconnue ou valeur trop longue gardée (%)', v;
  END IF;

  -- Remplacement, pas fusion.
  PERFORM public.inscription_brouillon_ecrire('{"prenom":"Alicia"}'::jsonb);
  v := public.inscription_brouillon_lire();
  IF v->>'prenom' <> 'Alicia' OR v ? 'usage' THEN
    RAISE EXCEPTION 'R-03: l''écriture n''a pas remplacé (%)', v;
  END IF;

  -- B ne voit rien de A (fonction) ni la ligne de A (table, RLS).
  PERFORM set_config('request.jwt.claim.sub','c3300000-0000-0000-0000-000000000002',true);
  IF public.inscription_brouillon_lire() IS NOT NULL THEN
    RAISE EXCEPTION 'R-03: B lit le brouillon de A';
  END IF;
  SET LOCAL ROLE authenticated;
  SELECT count(*) INTO n FROM public.inscription_brouillons;
  RESET ROLE;
  IF n <> 0 THEN RAISE EXCEPTION 'R-03: la RLS laisse B lire % ligne(s)', n; END IF;

  -- Des réponses vides valent « effacer ».
  PERFORM set_config('request.jwt.claim.sub','c3300000-0000-0000-0000-000000000001',true);
  PERFORM public.inscription_brouillon_ecrire('{}'::jsonb);
  IF public.inscription_brouillon_lire() IS NOT NULL THEN
    RAISE EXCEPTION 'R-03: des réponses vides sont lues';
  END IF;

  -- Plus de 30 jours : oublié.
  PERFORM public.inscription_brouillon_ecrire('{"prenom":"Alice"}'::jsonb);
  UPDATE public.inscription_brouillons SET mis_a_jour = now() - interval '31 days'
   WHERE user_id = 'c3300000-0000-0000-0000-000000000001';
  IF public.inscription_brouillon_lire() IS NOT NULL THEN
    RAISE EXCEPTION 'R-03: un brouillon de plus de 30 jours est lu';
  END IF;

  -- Profil existant : plus rien à reprendre, et plus d'écriture.
  PERFORM set_config('request.jwt.claim.sub','c3300000-0000-0000-0000-000000000003',true);
  PERFORM public.inscription_brouillon_ecrire('{"prenom":"Cleo"}'::jsonb);
  INSERT INTO public.profiles(id,immutable_id,role,household_id,first_name,last_name,account_status)
  VALUES ('c3300000-0000-0000-0000-000000000003','R03-GUARDIAN','guardian',
          'c3300000-0000-0000-0000-000000000011','Cleo','Martin','active');
  IF public.inscription_brouillon_lire() IS NOT NULL THEN
    RAISE EXCEPTION 'R-03: brouillon lu alors que le profil existe';
  END IF;
  PERFORM public.inscription_brouillon_ecrire('{"prenom":"Autre"}'::jsonb);
  IF (SELECT reponses->>'prenom' FROM public.inscription_brouillons
       WHERE user_id = 'c3300000-0000-0000-0000-000000000003') <> 'Cleo' THEN
    RAISE EXCEPTION 'R-03: écriture acceptée après la création du profil';
  END IF;
END
$scenario$;

ROLLBACK;
