-- Le code de conduite imprimable (20261223200000) a perdu en production sept espaces insécables pendant son installation :
-- les mots sont les mêmes, mais l'exemplaire doit être celui que l'enseignant a accepté, signe pour signe. Ils reviennent
-- ici, et l'empreinte du texte exact le prouve. Une base où le texte est déjà exact ne change pas. Aucun exemplaire de ce
-- texte n'avait encore été délivré.
UPDATE private.engagements_textes
   SET body = pg_catalog.replace(pg_catalog.replace(pg_catalog.replace(body,
         ' :', pg_catalog.chr(160) || ':'), '« ', '«' || pg_catalog.chr(160)), ' »', pg_catalog.chr(160) || '»')
 WHERE contract_kind = 'teacher_conduct_code' AND version = '2026-10-19' AND locale = 'fr'
   AND pg_catalog.md5(body) = '0c4f214312e613ecaccee8d54ca5d7fa';

DO $postflight$
BEGIN
  IF (SELECT pg_catalog.md5(t.body) FROM private.engagements_textes t
       WHERE t.contract_kind = 'teacher_conduct_code' AND t.version = '2026-10-19' AND t.locale = 'fr')
     IS DISTINCT FROM '15a6f87cd94d11c0c694d95a060070bc' THEN
    RAISE EXCEPTION 'code de conduite : le texte n''est pas celui accepte, rien n''est installe';
  END IF;
END
$postflight$;
