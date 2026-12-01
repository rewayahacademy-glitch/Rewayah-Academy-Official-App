-- VT-STOCK-S (3/3, 01/12/2026) : allumer le moteur de suggestion de la vitrine.
-- Directeur, 01/12/2026 : « ensuite tu actives le moteur de suggestion qui va toujours afficher les bonnes classes aux
-- familles par ordre de pertinence ». Ce fichier ne fait QU'UNE chose : vitrine.source_cellules passe a vrai.
-- Pour eteindre (retour exact au comportement d'avant VT-STOCK) : remettre ce reglage a faux, rien d'autre.
-- Aucune donnee de personne n'est touchee (app_config est la table des reglages). FICHIER SANS EFFACEMENT (compte : 0).
-- Sans BEGIN ni COMMIT de premier niveau.

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.vitrine_cellules(uuid,text,jsonb)') IS NULL
     OR pg_catalog.to_regprocedure('private.vitrine_completer(jsonb,uuid,text,jsonb)') IS NULL
     OR pg_catalog.to_regprocedure('public.renseigner_genre_eleve(uuid,text,uuid)') IS NULL THEN
    RAISE EXCEPTION 'VT-STOCK activer : installer d''abord 20261210205000 et 20261210205100';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.app_config c WHERE c.key = 'vitrine.source_cellules') THEN
    RAISE EXCEPTION 'VT-STOCK activer : le reglage vitrine.source_cellules manque';
  END IF;
END
$preflight$;

UPDATE public.app_config SET value = 'true'::jsonb, updated_at = pg_catalog.now()
 WHERE key = 'vitrine.source_cellules' AND value IS DISTINCT FROM 'true'::jsonb;

DO $postflight$
BEGIN
  IF (SELECT c.value FROM public.app_config c WHERE c.key = 'vitrine.source_cellules') IS DISTINCT FROM 'true'::jsonb THEN
    RAISE EXCEPTION 'VT-STOCK activer : le reglage n''est pas allume';
  END IF;
END
$postflight$;
