-- P6-MICRO-PAUSE : `pause_seance_en_cours` dit vrai pendant la pause, et
-- seulement pour la cle de service.
BEGIN;

DO $$
DECLARE v_s uuid; v_ok boolean;
BEGIN
  -- Droits : la cle de service seule.
  IF has_function_privilege('anon', 'public.pause_seance_en_cours(uuid)', 'EXECUTE')
     OR has_function_privilege('authenticated', 'public.pause_seance_en_cours(uuid)', 'EXECUTE') THEN
    RAISE EXCEPTION 'P6 : EXECUTE ouvert a anon ou authenticated';
  END IF;
  IF NOT has_function_privilege('service_role', 'public.pause_seance_en_cours(uuid)', 'EXECUTE') THEN
    RAISE EXCEPTION 'P6 : service_role sans EXECUTE';
  END IF;
  -- Une seance inconnue n'est pas en pause.
  IF public.pause_seance_en_cours(gen_random_uuid()) THEN
    RAISE EXCEPTION 'P6 : une seance inconnue ne peut pas etre en pause';
  END IF;
  -- Une seance reelle en cours, avec pause en_cours puis prise.
  SELECT s.id INTO v_s FROM public.sessions s
   WHERE s.status = 'in_progress' AND s.deleted_at IS NULL LIMIT 1;
  IF v_s IS NOT NULL THEN
    INSERT INTO public.pause_seances(seance_id, statut, duree_prevue_minutes, debut_prevu_utc, debut_utc)
    VALUES (v_s, 'en_cours', 5, now(), now())
    ON CONFLICT (seance_id) DO UPDATE SET statut = 'en_cours', debut_utc = now(), fin_utc = NULL;
    IF NOT public.pause_seance_en_cours(v_s) THEN
      RAISE EXCEPTION 'P6 : la pause en_cours doit etre lue vraie';
    END IF;
    UPDATE public.pause_seances SET statut = 'prise', fin_utc = now() WHERE seance_id = v_s;
    IF public.pause_seance_en_cours(v_s) THEN
      RAISE EXCEPTION 'P6 : la pause prise ne doit plus etre lue vraie';
    END IF;
  END IF;
END $$;

ROLLBACK;
