-- Contrat de l'enseignant, version 2026-12-25 : ce que les familles et les eleves voient de lui dans l'application (article 20).
--
-- Le texte ne parlait que des familles de ses classes, de son nom et de sa photo. Or la page « Nos enseignants » montre a
-- toutes les familles et a tous les eleves son prenom, l'initiale de son nom, sa photo et sa fiche. Le contrat le dit avant
-- la premiere signature. Ce passage change dans chaque langue, et rien d'autre.
--
-- Un texte pose ne se modifie jamais (private.contrats_garde) : la version 2026-12-23 se copie en 2026-12-25 avec le passage juste,
-- et ses trois annexes se recopient sans changement, parce qu'une annexe porte le numero du contrat. La version 2026-12-23
-- reste celle qui se lit et se signe, jusqu'a ce que la direction signe la nouvelle dans l'application. Aucune version ne
-- bouge. Poser une version ne demande rien a personne.
--
-- A INSTALLER SEULEMENT quand la page « Mes demandes » de la famille ne montre plus que l'initiale du nom de l'enseignant, comme
-- la regle ecrite (docs/current/HARMONISATION-2026-12-17/H21-FICHE-ENSEIGNANT.md) : avant, ce passage ne serait pas exact.
--
-- Fichier genere par tool/contrats/generer.py : corriger la-bas. Rejouable : une fois posee, un second passage ne change rien.

DO $phrase$
DECLARE
  v_sorte  constant text := 'teacher_service_contract';
  v_neuve  boolean;
  v_avant  private.contrats_versions;
  v_autres jsonb;
  v_corps  text;
  c        record;
BEGIN
  IF pg_catalog.to_regclass('private.contrats_modeles') IS NULL THEN
    RAISE EXCEPTION 'contrat enseignant : 20261225100000 doit etre installee avant, rien n''est change';
  END IF;
  -- Quand la direction signera cette version, chacun ne gardera qu'une demande : la nouvelle.
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.contrat_mettre_en_vigueur(text,text,text,text)'::pg_catalog.regprocedure),
       'remplacee_par') = 0 THEN
    RAISE EXCEPTION 'contrat enseignant : 20261226398900 doit etre installee avant, rien n''est change';
  END IF;
  v_neuve := NOT EXISTS (SELECT 1 FROM private.contrats_modeles m WHERE m.version = '2026-12-25'
                            AND m.sorte IN ('teacher_service_contract', 'teacher_conduct_code', 'teacher_pay_conditions', 'recording_and_control_notice'))
         AND NOT EXISTS (SELECT 1 FROM private.contrats_versions v WHERE v.sorte = v_sorte AND v.version = '2026-12-25');

  IF v_neuve THEN
    -- Tenue jusqu'a la fin : la direction ne la remplace pas pendant la copie ; un enseignant peut la signer.
    SELECT v.* INTO v_avant FROM private.contrats_versions v WHERE v.sorte = v_sorte AND v.version = '2026-12-23' FOR SHARE;
    IF v_avant.version IS NULL OR v_avant.remplacee_le IS NOT NULL
       OR EXISTS (SELECT 1 FROM private.contrats_versions v WHERE v.sorte = v_sorte AND v.version > '2026-12-23') THEN
      RAISE EXCEPTION 'contrat enseignant : la version 2026-12-23 n''est plus la derniere, rien n''est change';
    END IF;
    v_autres := (SELECT pg_catalog.jsonb_agg(pg_catalog.to_jsonb(v) ORDER BY v.sorte, v.version) FROM private.contrats_versions v);
  END IF;

  FOR c IN SELECT * FROM (VALUES
      ('fr',
       $avant$Les familles de vos classes voient votre nom et votre photo. L'académie ne s'en sert pas pour sa publicité sans votre accord écrit.$avant$,
       $apres$Dans l'application, les familles et les élèves voient votre prénom, l'initiale de votre nom et votre photo, sur la page « Nos enseignants » et dans vos classes. Votre fiche, sur cette page, montre aussi votre bio, vos langues, le pays de votre fuseau horaire, votre parcours coranique, les âges auxquels vous enseignez et votre expérience avec les débutants ; vous pouvez la relire à tout moment. L'académie ne publie rien de cela hors de l'application, et ne s'en sert pas pour sa publicité, sans votre accord écrit.$apres$,
       '0b3866bd115f543e078000cfe3c52669' || 'cfaad9534a3c1d685323ef664796f19d',
       'ec3d1a1a3721a935d5edec3b6a5c976e' || '0b245762a293164a108348d660f73db9'),
      ('en',
       $avant$Families in your classes can see your name and photo. We will not use either in our advertising without your written consent.$avant$,
       $apres$In the app, families and students can see your first name, last initial and photo, on the "Our teachers" page and in your classes. Your profile on that page also shows your bio, your languages, the country of your time zone, your Quranic background, the ages you teach and your experience with beginners; you can read it at any time. We will not publish any of this outside the app, or use it in our advertising, without your written consent.$apres$,
       '0c966e3760b1e39a6c4ba8e77fbfe6a7' || '334a6c6b9104a97054eba7939b2af493',
       '91f3892327fccb0495f3e07c3585dec7' || '6f9b100811e37018240cd3d16bc5a76a'),
      ('ar',
       $avant$ويظهر اسم المعلم وصورته لأسر فصوله، ولا تستعملهما الأكاديمية في إعلاناتها إلا بموافقته المكتوبة.$avant$,
       $apres$وترى الأسر والطلاب داخل التطبيق الاسم الأول للمعلم والحرف الأول من اسم عائلته وصورته، في صفحة «معلّمونا» وفي فصوله. وتتضمّن بطاقته في الصفحة نفسها نبذته التعريفية ولغاته وبلد منطقته الزمنية ومساره القرآني والفئات العمرية التي يدرّسها وخبرته في تعليم المبتدئين، وله أن يطّلع عليها متى شاء. ولا تنشر الأكاديمية شيئًا من ذلك خارج التطبيق، ولا تستعمله في إعلاناتها، إلا بموافقته المكتوبة.$apres$,
       '2ad69421cf00b19d252beebcec11c44d' || 'b1c476aa0c36f6c04e1ec4552a6a2b21',
       'b161316418cf4166d3a99474c3e77ad5' || '617c1afb5be5660700b2372647ac2e48')
    ) x(langue, avant, apres, empreinte_avant, empreinte_apres) LOOP
    IF v_neuve THEN
      v_corps := (SELECT m.corps FROM private.contrats_modeles m
                   WHERE m.sorte = v_sorte AND m.version = '2026-12-23' AND m.langue = c.langue);
      IF pg_catalog.encode(pg_catalog.sha256(pg_catalog.convert_to(v_corps, 'UTF8')), 'hex') IS DISTINCT FROM c.empreinte_avant THEN
        RAISE EXCEPTION 'contrat enseignant : le texte 2026-12-23 (%) n''est pas celui attendu, rien n''est change', c.langue;
      END IF;
      IF pg_catalog.array_length(pg_catalog.string_to_array(v_corps, c.avant), 1) IS DISTINCT FROM 2 THEN
        RAISE EXCEPTION 'contrat enseignant : la phrase n''est pas une seule fois dans le texte (%), rien n''est change', c.langue;
      END IF;
      INSERT INTO private.contrats_modeles (sorte, version, langue, corps, points)
      SELECT m.sorte, '2026-12-25', m.langue, pg_catalog.replace(m.corps, c.avant, c.apres), m.points
        FROM private.contrats_modeles m
       WHERE m.sorte = v_sorte AND m.version = '2026-12-23' AND m.langue = c.langue;
    END IF;
    -- Au premier passage comme au second : le texte pose est celui qui a ete relu, et les points importants n'ont pas bouge.
    IF NOT EXISTS (SELECT 1 FROM private.contrats_modeles n
                     JOIN private.contrats_modeles a ON a.sorte = n.sorte AND a.langue = n.langue AND a.version = '2026-12-23'
                    WHERE n.sorte = v_sorte AND n.version = '2026-12-25' AND n.langue = c.langue AND n.points = a.points
                      AND pg_catalog.encode(pg_catalog.sha256(pg_catalog.convert_to(n.corps, 'UTF8')), 'hex') = c.empreinte_apres) THEN
      RAISE EXCEPTION 'contrat enseignant : le texte 2026-12-25 (%) n''est pas celui attendu, rien n''est change', c.langue;
    END IF;
  END LOOP;

  FOR c IN SELECT * FROM (VALUES
      ('teacher_conduct_code', 'fr',
       'e80c9158352a47ad017241ebc01e2e6d' || '104ac29f09d16540c70e2f5f63816ecd'),
      ('teacher_conduct_code', 'en',
       '98b1a41614db5cf6cc1f88591bc5e1ad' || 'b3ea7085e7f9a118ed337a71315df1c8'),
      ('teacher_conduct_code', 'ar',
       'ff69963d8764e4381149faa467c5bcdd' || 'e8a9eac6e357d09a904cc287593c117a'),
      ('teacher_pay_conditions', 'fr',
       '929587d7be167dd02552e0d07c235eb9' || '50792f58baa70d64539a91a143f8897a'),
      ('teacher_pay_conditions', 'en',
       'c20bf562ceaeb779311e88e8165c812c' || '53327eda0614d875d860bf323846613c'),
      ('teacher_pay_conditions', 'ar',
       'aae2b7ccc29952dcdf4fdf2d85feb284' || 'fdafbb38d83258ee00f460b3bdc84d63'),
      ('recording_and_control_notice', 'fr',
       '43ed8641ccbca69a2ed874cb3c53b0bc' || '5e96a761173630fd71c6369a3f672270'),
      ('recording_and_control_notice', 'en',
       '458a8fe6432fc8d0e4b1c6295ecfecab' || '128882baf4f6a837e9dad1d6b5a266ce'),
      ('recording_and_control_notice', 'ar',
       'b35e6d4ab32a0e6a523764c7a60c4f45' || 'a3104274073e3645d0cce37ac565742e')
    ) x(sorte, langue, empreinte) LOOP
    IF v_neuve THEN
      INSERT INTO private.contrats_modeles (sorte, version, langue, corps, points)
      SELECT m.sorte, '2026-12-25', m.langue, m.corps, m.points FROM private.contrats_modeles m
       WHERE m.sorte = c.sorte AND m.version = '2026-12-23' AND m.langue = c.langue;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM private.contrats_modeles n
                     JOIN private.contrats_modeles a ON a.sorte = n.sorte AND a.langue = n.langue AND a.version = '2026-12-23'
                    WHERE n.sorte = c.sorte AND n.version = '2026-12-25' AND n.langue = c.langue AND n.corps = a.corps AND n.points = a.points
                      AND pg_catalog.encode(pg_catalog.sha256(pg_catalog.convert_to(n.corps, 'UTF8')), 'hex') = c.empreinte) THEN
      RAISE EXCEPTION 'contrat enseignant : une annexe n''est pas recopiee sans changement (% %), rien n''est change', c.sorte, c.langue;
    END IF;
  END LOOP;

  IF v_neuve THEN
    INSERT INTO private.contrats_versions (sorte, version, version_cadre) VALUES (v_sorte, '2026-12-25', v_avant.version_cadre);
  END IF;
  -- Le cadre religieux est celui que l'enseignant signe aujourd'hui.
  IF NOT EXISTS (SELECT 1 FROM private.contrats_versions n
                   JOIN private.contrats_versions a ON a.sorte = n.sorte AND a.version = '2026-12-23' AND a.version_cadre = n.version_cadre
                  WHERE n.sorte = v_sorte AND n.version = '2026-12-25') THEN
    RAISE EXCEPTION 'contrat enseignant : la version 2026-12-25 n''est pas entiere, rien n''est change';
  END IF;
  IF NOT v_neuve THEN
    RAISE NOTICE 'contrat enseignant : la version 2026-12-25 est deja posee, rien n''est change';
    RETURN;
  END IF;

  -- Chaque valeur du texte se remplit avec les reglages du jour, dans les trois langues ; sinon rien n'est change.
  PERFORM private.contrat_rendre(v_sorte, '2026-12-25', l, private.contrat_chiffres(), NULL, NULL)
     FROM pg_catalog.unnest(ARRAY['fr', 'en', 'ar']) l;
  IF v_autres IS DISTINCT FROM (SELECT pg_catalog.jsonb_agg(pg_catalog.to_jsonb(v) ORDER BY v.sorte, v.version)
       FROM private.contrats_versions v WHERE (v.sorte, v.version) <> (v_sorte, '2026-12-25')) THEN
    RAISE EXCEPTION 'contrat enseignant : une autre version a bouge, rien n''est change';
  END IF;
END
$phrase$;
