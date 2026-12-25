-- Mettre un contrat en vigueur : une version remplacée est refusée, et la nouvelle ne laisse qu'une cloche (25/12/2026).
--
-- 1. Une version remplacée ne se signe plus. La page des contrats de la direction peut rester ouverte pendant qu'une version
-- est remplacée. La signer depuis cette page était accepté : la version en vigueur s'arrêtait, la version signée restait
-- « remplacée », et plus aucun contrat n'était en vigueur, alors que chaque personne recevait une demande. C'est refusé
-- maintenant, avec une phrase qui dit laquelle signer. PT409, comme les autres refus de version : l'écran d'aujourd'hui dit
-- alors de recharger la page. Le détail porte le numéro de la version à lire et l'indice dit la raison, pour que l'écran
-- puisse le dire dans sa langue.
--
-- 2. Une seule cloche. Une personne qui n'avait pas signé gardait l'ancienne demande à côté de la nouvelle, avec deux dates
-- limites. L'ancienne est maintenant rangée, jamais effacée : écartée et lue, les deux marques que l'application pose quand
-- une personne écarte une demande. Elle dit quelle version la remplace (« remplacee_par ») et si la personne l'avait lue
-- avant (« deja_lue »). Son envoi au téléphone, s'il attendait encore, ne part plus. Une demande signée, ou que la personne a
-- écartée elle-même, ne bouge pas.
--
-- Une seule fonction change : public.contrat_mettre_en_vigueur, reprise telle qu'elle est en production (empreinte avant et
-- après). Ses droits ne bougent pas. Rejouable : une fois retouchée, un second passage ne change rien.

DO $retouche$
DECLARE
  v_sig    constant pg_catalog.regprocedure := 'public.contrat_mettre_en_vigueur(text,text,text,text)'::pg_catalog.regprocedure;
  v_avant  constant text := 'afd4f9132c04d1e4f326eae249dc7c55';
  v_apres  constant text := '154a1d121bf005ec9b20ad4b81a9f087';
  v_droits constant text := (SELECT p.proacl::text || ' ' || p.proowner::text FROM pg_catalog.pg_proc p WHERE p.oid = v_sig);
  v_def    text := pg_catalog.pg_get_functiondef(v_sig);
  c        record;
BEGIN
  IF pg_catalog.md5(v_def) = v_apres THEN
    RAISE NOTICE 'contrat : contrat_mettre_en_vigueur est deja a jour, rien n''est change';
    RETURN;
  END IF;
  IF pg_catalog.md5(v_def) <> v_avant THEN
    RAISE EXCEPTION 'contrat : contrat_mettre_en_vigueur a change (md5 %), rien n''est change', pg_catalog.md5(v_def);
  END IF;
  FOR c IN SELECT * FROM (VALUES
      ($a$  v_v    private.contrats_versions;
$a$, $b$  v_v    private.contrats_versions;
  v_lire private.contrats_versions;
$b$),
      ($a$  IF EXISTS (SELECT 1 FROM private.contrats_versions v WHERE v.sorte = p_sorte AND v.version > p_version AND v.en_vigueur_le IS NOT NULL) THEN
$a$, $b$  -- Une page restée ouverte propose encore une version remplacée : elle dit laquelle lire, et rien n'est signé.
  IF v_v.remplacee_le IS NOT NULL THEN
    SELECT v.* INTO v_lire FROM private.contrats_versions v
     WHERE v.sorte = p_sorte AND v.remplacee_le IS NULL ORDER BY v.version DESC LIMIT 1;
    RAISE EXCEPTION '%', CASE
        WHEN v_lire.version IS NULL THEN 'Cette version a été remplacée. Rechargez la page.'
        WHEN v_lire.en_vigueur_le IS NULL
          THEN pg_catalog.format('Cette version a été remplacée. Rechargez la page et signez la version %s.', v_lire.version)
        ELSE pg_catalog.format('Cette version a été remplacée. Rechargez la page : la version %s est déjà en vigueur.', v_lire.version) END
      USING ERRCODE = 'PT409', DETAIL = coalesce(v_lire.version, ''), HINT = 'version_remplacee';
  END IF;
  IF EXISTS (SELECT 1 FROM private.contrats_versions v WHERE v.sorte = p_sorte AND v.version > p_version AND v.en_vigueur_le IS NOT NULL) THEN
$b$),
      ($a$  FOR v_qui IN SELECT c.profil_id FROM private.contrat_concernes(p_sorte) c LOOP
$a$, $b$  -- Une seule cloche. Ici, toute demande de ce contrat vient d'une version d'avant. Son envoi au téléphone, s'il attend
  -- encore, sort de la file : « sans_appareil » est le seul état de sortie qui ne fasse pas croire à private.push_marche que
  -- ce téléphone ne reçoit plus rien.
  UPDATE public.push_sortants s SET statut = 'sans_appareil'
    FROM public.notifications n
   WHERE n.id = s.notification_id AND s.statut IN ('en_attente', 'envoi')
     AND n.evenement = 'contrat_a_signer' AND n.params ->> 'sorte' = p_sorte;
  FOR v_qui IN SELECT c.profil_id FROM private.contrat_concernes(p_sorte) c LOOP
    -- La demande restée sans signature est rangée, jamais effacée : elle dit quelle version la remplace, et si la personne
    -- l'avait lue avant.
    UPDATE public.notifications n
       SET ecartee_le = pg_catalog.now(), lu_le = coalesce(n.lu_le, pg_catalog.now()),
           params = n.params || pg_catalog.jsonb_build_object('remplacee_par', p_version, 'deja_lue', n.lu_le IS NOT NULL)
     WHERE n.destinataire = v_qui.profil_id AND n.evenement = 'contrat_a_signer' AND n.params ->> 'sorte' = p_sorte
       AND n.geste_fait_le IS NULL AND n.ecartee_le IS NULL;
$b$)
    ) x(ancre, texte) LOOP
    IF pg_catalog.array_length(pg_catalog.string_to_array(v_def, c.ancre), 1) IS DISTINCT FROM 2 THEN
      RAISE EXCEPTION 'contrat : ancre inattendue dans contrat_mettre_en_vigueur, rien n''est change';
    END IF;
    v_def := pg_catalog.replace(v_def, c.ancre, c.texte);
  END LOOP;
  EXECUTE v_def;
  IF pg_catalog.md5(pg_catalog.pg_get_functiondef(v_sig)) <> v_apres THEN
    RAISE EXCEPTION 'contrat : la fonction posee n''est pas celle attendue (md5 %), rien n''est change',
      pg_catalog.md5(pg_catalog.pg_get_functiondef(v_sig));
  END IF;
  IF v_droits IS DISTINCT FROM (SELECT p.proacl::text || ' ' || p.proowner::text FROM pg_catalog.pg_proc p WHERE p.oid = v_sig) THEN
    RAISE EXCEPTION 'contrat : les droits de contrat_mettre_en_vigueur ont bouge, rien n''est change';
  END IF;
END
$retouche$;
