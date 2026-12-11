-- MIX-ACTIVER (03/12/2026) : la mixite des enfants de 6 a 13 ans est allumee par defaut.
-- Decision du directeur, 03/12/2026 : « pour les enfants de moins de 13 ans, ca doit etre active par defaut ». Elle remplace
-- V11 (28/11/2026, « un reglage desactive par defaut ») et repond a la question ouverte de
-- docs/current/DECISION-MIXITE-ENFANTS-2026-11-30.md (mixte par defaut, et pas seulement faute d'enseignante).
--
-- Ce que fait ce fichier : une seule ligne de reglage, `classes.mixite_enfants`, passe de faux a vrai. Rien d'autre.
-- La limite des 13 ans est deja aux portes et dans les moteurs (MIX-S1, 20261210204000 et 20261210204100) : une classe
-- d'enfants mixte n'accueille que les tranches enfant_6_9 et enfant_10_13 ; a partir de 14 ans, jamais de mixite, reglage
-- allume ou non. Le preflight refuse d'allumer si cette limite manque.
-- Aucun eleve n'est deplace, aucune classe n'est modifiee : le reglage ouvre seulement le droit de placer filles et garcons
-- de 6 a 13 ans dans une classe mixte. La direction pourra l'eteindre par le geste existant `regler_mixite_enfants`.
-- FICHIER SANS EFFACEMENT (compte : 0). Sans BEGIN ni COMMIT de premier niveau. Rejouable : sans effet si deja vrai.

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.mix_tranche_hors_limite(text)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_placement_refus(uuid,uuid)') IS NULL THEN
    RAISE EXCEPTION 'MIX-ACTIVER : la limite des 13 ans (MIX-S1) doit etre installee avant';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.app_config c WHERE c.key = 'classes.mixite_enfants') THEN
    RAISE EXCEPTION 'MIX-ACTIVER : le reglage classes.mixite_enfants est absent';
  END IF;
END
$preflight$;

UPDATE public.app_config
   SET value = 'true'::pg_catalog.jsonb,
       updated_at = pg_catalog.now()
 WHERE key = 'classes.mixite_enfants'
   AND value IS DISTINCT FROM 'true'::pg_catalog.jsonb;

DO $postflight$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.app_config c
                  WHERE c.key = 'classes.mixite_enfants' AND c.value = 'true'::pg_catalog.jsonb) THEN
    RAISE EXCEPTION 'MIX-ACTIVER : le reglage n''est pas allume';
  END IF;
END
$postflight$;
