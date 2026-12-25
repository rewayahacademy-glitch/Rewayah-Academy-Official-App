-- Contrat de la famille, version 2026-12-25 : ce que les eleves d'une classe voient les uns des autres (article 14).
--
-- Le texte ne parlait que du prenom ; en arabe, il disait meme « rien que le prenom ». Or, depuis le 12/11/2026 (directeur),
-- ils voient aussi la photo, et l'image de celui qui recite ou qui a la parole. Il disait aussi que rien n'est montre aux
-- autres familles, juste avant de dire ce que les eleves voient : l'exception est maintenant dans la meme phrase. Ce passage
-- change dans chaque langue, et rien d'autre.
--
-- Un texte pose ne se modifie jamais (private.contrats_garde) : la version 2026-12-24, prete mais que personne n'a signee, se
-- copie en 2026-12-25 avec la phrase juste, puis elle est dite remplacee. Aucune autre version ne bouge. Poser une version ne
-- demande rien a personne : la direction la lit, puis la signe dans l'application.
--
-- Fichier genere par tool/contrats/generer.py : corriger la-bas. Rejouable : une fois posee, un second passage ne change rien.

DO $phrase$
DECLARE
  v_sorte  constant text := 'family_service_contract';
  v_neuve  boolean;
  v_avant  private.contrats_versions;
  v_autres jsonb;
  v_corps  text;
  c        record;
BEGIN
  IF pg_catalog.to_regclass('private.contrats_modeles') IS NULL THEN
    RAISE EXCEPTION 'contrat famille : 20261225100000 doit etre installee avant, rien n''est change';
  END IF;
  -- Une version ne se remplace que si la page de la direction, restee ouverte, ne peut plus la signer.
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.contrat_mettre_en_vigueur(text,text,text,text)'::pg_catalog.regprocedure),
       'version_remplacee') = 0 THEN
    RAISE EXCEPTION 'contrat famille : 20261226398900 doit etre installee avant, rien n''est change';
  END IF;
  v_neuve := NOT EXISTS (SELECT 1 FROM private.contrats_modeles m WHERE m.sorte = v_sorte AND m.version = '2026-12-25')
         AND NOT EXISTS (SELECT 1 FROM private.contrats_versions v WHERE v.sorte = v_sorte AND v.version = '2026-12-25');

  IF v_neuve THEN
    -- La ligne reste tenue jusqu'a la fin : la direction ne peut pas signer cette version pendant qu'on la remplace.
    SELECT v.* INTO v_avant FROM private.contrats_versions v WHERE v.sorte = v_sorte AND v.version = '2026-12-24' FOR UPDATE;
    IF v_avant.version IS NULL OR v_avant.en_vigueur_le IS NOT NULL OR v_avant.signee_par IS NOT NULL
       OR v_avant.remplacee_le IS NOT NULL THEN
      RAISE EXCEPTION 'contrat famille : la version 2026-12-24 n''est plus une version prete, rien n''est change';
    END IF;
    IF EXISTS (SELECT 1 FROM private.contrats_signatures s WHERE s.sorte = v_sorte AND s.version = '2026-12-24') THEN
      RAISE EXCEPTION 'contrat famille : la version 2026-12-24 porte une signature, rien n''est change';
    END IF;
    v_autres := (SELECT pg_catalog.jsonb_agg(pg_catalog.to_jsonb(v) ORDER BY v.sorte, v.version) FROM private.contrats_versions v
                  WHERE (v.sorte, v.version) <> (v_sorte, '2026-12-24'));
  END IF;

  FOR c IN SELECT * FROM (VALUES
      ('fr',
       $avant$Les informations d'un enfant ne sont jamais publiques, ni montrées aux autres familles. Dans une classe, les élèves voient le prénom des autres.$avant$,
       $apres$Les informations d'un enfant ne sont jamais publiques. Les autres familles ne les voient pas, sauf dans sa classe : les élèves y voient le prénom et la photo des autres, et l'image de celui qui récite ou qui a la parole.$apres$,
       '3eb2ab01d56a3ad49722fe3b2dc04b10' || 'c6103e4458e910766ffbff914e475ed8',
       'b0dc16ea91694f0ded7787b9c4dae738' || '500612d370e3336dee949653dddf09e4'),
      ('en',
       $avant$We never make a child's information public or show it to other families. Within a class, students see one another's first names.$avant$,
       $apres$We never make a child's information public. Other families do not see it, except in class, where students see one another's first names and photos, and the live video of whoever is reciting or has the floor.$apres$,
       '643fabdec84519b4189e8f1ee17e4d1f' || '9fb9900aaecebab77d3f7ee7ee679726',
       'bae3947a24b1f883d9a60c010def6c66' || '673b05a865601abd87070539f1db68c8'),
      ('ar',
       $avant$ولا تُنشر بيانات الطفل ولا تُعرض على أسر أخرى. ولا يرى طلاب الفصل من زملائهم إلا الاسم الأول.$avant$,
       $apres$ولا تُنشر بيانات الطفل أبدًا. ولا تطّلع عليها أسر أخرى إلا في حدود فصله، حيث يرى الطلاب الاسم الأول لكل زميل وصورته، ويرون عبر الكاميرا من يتلو أو من أُعطي الكلمة.$apres$,
       'b641a33472a5ca6d513eaa69fb8d4b82' || '056dd5bf8fe8279fa9adfba3383396df',
       'bbe95b566d6128a1d5fea8d83e68a55b' || '1f5d4833093d3ab013ac5f5f90dadfe3')
    ) x(langue, avant, apres, empreinte_avant, empreinte_apres) LOOP
    IF v_neuve THEN
      v_corps := (SELECT m.corps FROM private.contrats_modeles m
                   WHERE m.sorte = v_sorte AND m.version = '2026-12-24' AND m.langue = c.langue);
      IF pg_catalog.encode(pg_catalog.sha256(pg_catalog.convert_to(v_corps, 'UTF8')), 'hex') IS DISTINCT FROM c.empreinte_avant THEN
        RAISE EXCEPTION 'contrat famille : le texte 2026-12-24 (%) n''est pas celui attendu, rien n''est change', c.langue;
      END IF;
      IF pg_catalog.array_length(pg_catalog.string_to_array(v_corps, c.avant), 1) IS DISTINCT FROM 2 THEN
        RAISE EXCEPTION 'contrat famille : la phrase n''est pas une seule fois dans le texte (%), rien n''est change', c.langue;
      END IF;
      INSERT INTO private.contrats_modeles (sorte, version, langue, corps, points)
      SELECT m.sorte, '2026-12-25', m.langue, pg_catalog.replace(m.corps, c.avant, c.apres), m.points
        FROM private.contrats_modeles m
       WHERE m.sorte = v_sorte AND m.version = '2026-12-24' AND m.langue = c.langue;
    END IF;
    -- Au premier passage comme au second : le texte pose est celui qui a ete relu, et les points importants n'ont pas bouge.
    IF NOT EXISTS (SELECT 1 FROM private.contrats_modeles n
                     JOIN private.contrats_modeles a ON a.sorte = n.sorte AND a.langue = n.langue AND a.version = '2026-12-24'
                    WHERE n.sorte = v_sorte AND n.version = '2026-12-25' AND n.langue = c.langue AND n.points = a.points
                      AND pg_catalog.encode(pg_catalog.sha256(pg_catalog.convert_to(n.corps, 'UTF8')), 'hex') = c.empreinte_apres) THEN
      RAISE EXCEPTION 'contrat famille : le texte 2026-12-25 (%) n''est pas celui attendu, rien n''est change', c.langue;
    END IF;
  END LOOP;

  IF NOT v_neuve THEN
    RAISE NOTICE 'contrat famille : la version 2026-12-25 est deja posee, rien n''est change';
    RETURN;
  END IF;

  INSERT INTO private.contrats_versions (sorte, version, version_cadre) VALUES (v_sorte, '2026-12-25', NULL);
  UPDATE private.contrats_versions v SET remplacee_le = pg_catalog.now() WHERE v.sorte = v_sorte AND v.version = '2026-12-24';

  -- Chaque valeur du texte se remplit avec les reglages du jour, dans les trois langues ; sinon rien n'est change.
  PERFORM private.contrat_rendre(v_sorte, '2026-12-25', l, private.contrat_chiffres(), NULL, NULL)
     FROM pg_catalog.unnest(ARRAY['fr', 'en', 'ar']) l;
  IF v_autres IS DISTINCT FROM (SELECT pg_catalog.jsonb_agg(pg_catalog.to_jsonb(v) ORDER BY v.sorte, v.version)
       FROM private.contrats_versions v
      WHERE (v.sorte, v.version) <> (v_sorte, '2026-12-24') AND (v.sorte, v.version) <> (v_sorte, '2026-12-25')) THEN
    RAISE EXCEPTION 'contrat famille : une autre version a bouge, rien n''est change';
  END IF;
END
$phrase$;
