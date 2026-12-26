-- La demande de contrat à signer va dans « À faire », et signer ferme la ligne (25/12/2026).
--
-- 1. L'écran prévoit déjà son bouton « Lire et signer » dans « À faire ». Mais la règle de la base ne connaissait pas cette
-- demande : elle restait dans « Nouvelles », et disparaissait dès qu'on l'avait lue, sans signature.
-- 2. Signer depuis le Compte, sans ouvrir la cloche, laissait « signez-le avant le… » non lu. Signer ferme maintenant la
-- ligne : la demande est faite, et lue.
-- 3. Signer la nouvelle version disait « faite » aussi l'ancienne demande, que cette version avait remplacée
-- (20261226398900). Elle garde maintenant sa propre trace : remplacée, jamais signée.
-- 4. Les demandes déjà parties et encore ouvertes passent dans « À faire ». Aucune autre notification ne change de place.
-- Aucun courriel ni aucun envoi au téléphone : ils ne partent qu'à la naissance d'une notification.
--
-- Deux fonctions changent, chacune d'un seul morceau, droits inchangés. La règle « à faire » reçoit une ligne à sa place, sans
-- être réécrite : une autre migration y ajoute la sienne, et leur ordre ne compte pas. La signature est reprise telle qu'elle
-- est en production (empreintes avant et après). Rejouable : une fois posée, un second passage ne change rien.

DO $retouche$
DECLARE
  v_sig    pg_catalog.regprocedure;
  v_def    text;
  v_droits text;
  v_envois bigint := (SELECT pg_catalog.count(*) FROM public.push_sortants s WHERE s.evenement = 'contrat_a_signer')
                   + (SELECT pg_catalog.count(*) FROM public.courriels_sortants s WHERE s.modele = 'contrat_a_signer');
  c        record;
BEGIN
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.contrat_mettre_en_vigueur(text,text,text,text)'::pg_catalog.regprocedure),
       'remplacee_par') = 0 THEN
    RAISE EXCEPTION 'contrat a faire : 20261226398900 doit etre installee avant, rien n''est change';
  END IF;
  FOR c IN SELECT * FROM (VALUES
      ('private.notification_geste_requis(text,jsonb)', NULL, NULL,
       $a$           'message_recu')
$a$, $b$           'message_recu',
           -- 25/12/2026 : lire et signer le contrat.
           'contrat_a_signer')
$b$),
      ('public.contrat_signer(text,text,text,text,jsonb)', 'fa530b31670fbd6841dd61096c254d3e', '6b6ea2b76768feac471934df3ce1e6b2',
       $a$  UPDATE public.notifications n SET geste_fait_le = pg_catalog.now()
   WHERE n.destinataire = v_moi AND n.evenement = 'contrat_a_signer' AND n.geste_fait_le IS NULL;
$a$, $b$  -- Signé, d'où que la personne soit venue : la demande est faite, et lue. Celle qu'une version a remplacée garde sa trace.
  UPDATE public.notifications n SET geste_fait_le = pg_catalog.now(), lu_le = coalesce(n.lu_le, pg_catalog.now())
   WHERE n.destinataire = v_moi AND n.evenement = 'contrat_a_signer' AND n.geste_fait_le IS NULL AND NOT n.params ? 'remplacee_par';
$b$)
    ) x(fonction, avant, apres, ancre, texte) LOOP
    v_sig := c.fonction::pg_catalog.regprocedure;
    v_def := pg_catalog.pg_get_functiondef(v_sig);
    CONTINUE WHEN pg_catalog.strpos(v_def, c.texte) > 0;
    IF pg_catalog.md5(v_def) <> c.avant THEN
      RAISE EXCEPTION 'contrat a faire : % a change (md5 %), rien n''est change', c.fonction, pg_catalog.md5(v_def);
    END IF;
    IF pg_catalog.array_length(pg_catalog.string_to_array(v_def, c.ancre), 1) IS DISTINCT FROM 2 THEN
      RAISE EXCEPTION 'contrat a faire : ancre inattendue dans %, rien n''est change', c.fonction;
    END IF;
    v_droits := (SELECT p.proacl::text || ' ' || p.proowner::text FROM pg_catalog.pg_proc p WHERE p.oid = v_sig);
    EXECUTE pg_catalog.replace(v_def, c.ancre, c.texte);
    -- Le morceau ajouté, et rien d'autre.
    IF pg_catalog.replace(pg_catalog.pg_get_functiondef(v_sig), c.texte, c.ancre) IS DISTINCT FROM v_def
       OR pg_catalog.md5(pg_catalog.pg_get_functiondef(v_sig)) <> c.apres THEN
      RAISE EXCEPTION 'contrat a faire : % n''est pas celle attendue (md5 %), rien n''est change', c.fonction,
        pg_catalog.md5(pg_catalog.pg_get_functiondef(v_sig));
    END IF;
    IF v_droits IS DISTINCT FROM (SELECT p.proacl::text || ' ' || p.proowner::text FROM pg_catalog.pg_proc p WHERE p.oid = v_sig) THEN
      RAISE EXCEPTION 'contrat a faire : les droits de % ont bouge, rien n''est change', c.fonction;
    END IF;
  END LOOP;

  IF NOT private.notification_geste_requis('contrat_a_signer', '{}'::jsonb) THEN
    RAISE EXCEPTION 'contrat a faire : la regle ne connait pas la demande, rien n''est change';
  END IF;

  -- Les demandes déjà parties. Deux gestes séparés : nommer lu_le dans le premier marquerait tout comme lu
  -- (public.notifications_accuse_serveur).
  UPDATE public.notifications n SET geste_requis = true
   WHERE n.evenement = 'contrat_a_signer' AND NOT n.geste_requis AND n.geste_fait_le IS NULL AND n.ecartee_le IS NULL;
  UPDATE public.notifications n SET lu_le = pg_catalog.now()
   WHERE n.evenement = 'contrat_a_signer' AND n.geste_fait_le IS NOT NULL AND n.lu_le IS NULL;

  IF v_envois <> (SELECT pg_catalog.count(*) FROM public.push_sortants s WHERE s.evenement = 'contrat_a_signer')
              + (SELECT pg_catalog.count(*) FROM public.courriels_sortants s WHERE s.modele = 'contrat_a_signer') THEN
    RAISE EXCEPTION 'contrat a faire : un envoi est parti, rien n''est change';
  END IF;
END
$retouche$;
