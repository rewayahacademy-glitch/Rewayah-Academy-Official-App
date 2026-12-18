-- H9 (17/12/2026) : ramene la messagerie de la fixture PERF-S (perf_s_volume.sql, volume d'ouverture : 5 000 fils,
-- 50 000 messages) a son volume de production lu le 17/12/2026 (agregats seulement) : 620 fils, dont 613 de
-- candidature et 7 de classe ; environ 1 700 messages ; 1 100 lectures ; une trentaine d'images ; une centaine de
-- coeurs. Sert a mesurer la liste des conversations de la direction (scenarios_h9_equivalence.sql, mesures du lot H9).
--
-- A charger APRES perf_s_volume.sql, sur une base locale jetable seulement (jamais en production) : elle retire des
-- lignes fictives de cette base de mesure. Declencheurs coupes pendant le retrait (session_replication_role).
\set ON_ERROR_STOP on
SET session_replication_role = replica;

-- Les fils gardes : candidatures 701..1 313 (non recrutees, comme en production), classes 4 501..4 507.
CREATE TEMP TABLE h9_fils_gardes AS
SELECT f.id FROM public.com_fils f
 WHERE f.id IN (SELECT ('a8000000-0000-4000-8000-' || pg_catalog.lpad(n::text, 12, '0'))::uuid
                  FROM pg_catalog.generate_series(701, 1313) n
                UNION ALL
                SELECT ('a8000000-0000-4000-8000-' || pg_catalog.lpad(n::text, 12, '0'))::uuid
                  FROM pg_catalog.generate_series(4501, 4507) n);

DELETE FROM public.com_message_coeurs c
 WHERE NOT EXISTS (SELECT 1 FROM public.com_messages m JOIN h9_fils_gardes g ON g.id = m.fil_id
                    WHERE m.id = c.message_id);
DELETE FROM public.com_message_images i WHERE i.fil_id NOT IN (SELECT id FROM h9_fils_gardes);
DELETE FROM public.com_lectures l WHERE l.fil_id NOT IN (SELECT id FROM h9_fils_gardes);
DELETE FROM public.com_messages m WHERE m.fil_id NOT IN (SELECT id FROM h9_fils_gardes);
DELETE FROM public.com_fils f WHERE f.id NOT IN (SELECT id FROM h9_fils_gardes);
-- Trois messages par fil (les trois derniers ; environ 1 860, la production en compte 1 709).
DELETE FROM public.com_message_coeurs c
 USING public.com_messages m
 WHERE m.id = c.message_id AND pg_catalog.right(m.cle_idempotence::text, 2)::int BETWEEN 1 AND 7;
DELETE FROM public.com_message_images i
 USING public.com_messages m
 WHERE m.id = i.message_id AND pg_catalog.right(m.cle_idempotence::text, 2)::int BETWEEN 1 AND 7;
DELETE FROM public.com_messages m WHERE pg_catalog.right(m.cle_idempotence::text, 2)::int BETWEEN 1 AND 7;
-- Des images et des coeurs comme en production (environ 35 et 100).
INSERT INTO public.com_message_images (message_id, fil_id, auteur, cle_r2, cle_miniature, mime, mime_miniature, largeur, hauteur, octets, octets_miniature, etat, confirmee_le, cree_le, expire_le)
SELECT m.id, m.fil_id, m.auteur_id, 'fils/' || m.fil_id || '/h9.jpg', 'fils/' || m.fil_id || '/h9m.jpg', 'image/jpeg', 'image/jpeg',
       800, 600, 1000, 100, 'confirmee', m.envoye_le, m.envoye_le, m.envoye_le + interval '90 days'
  FROM public.com_messages m
 WHERE pg_catalog.right(m.cle_idempotence::text, 2) = '09'
   AND (pg_catalog.right(m.cle_idempotence::text, 5)::int / 100) % 18 = 0
   AND NOT EXISTS (SELECT 1 FROM public.com_message_images x WHERE x.message_id = m.id);
INSERT INTO public.com_message_coeurs (message_id, auteur, cree_le)
SELECT m.id, 'af000000-0000-4000-8000-0000000000d1', m.envoye_le
  FROM public.com_messages m
 WHERE pg_catalog.right(m.cle_idempotence::text, 2) IN ('09', '10')
   AND (pg_catalog.right(m.cle_idempotence::text, 5)::int / 100) % 12 = 0
   AND m.auteur_id <> 'af000000-0000-4000-8000-0000000000d1'
ON CONFLICT DO NOTHING;

SET session_replication_role = origin;
ANALYZE;
SELECT 'fils' AS t, pg_catalog.count(*) FROM public.com_fils
UNION ALL SELECT 'messages', pg_catalog.count(*) FROM public.com_messages
UNION ALL SELECT 'lectures', pg_catalog.count(*) FROM public.com_lectures
UNION ALL SELECT 'images', pg_catalog.count(*) FROM public.com_message_images
UNION ALL SELECT 'coeurs', pg_catalog.count(*) FROM public.com_message_coeurs;
