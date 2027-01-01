-- CANAL-SUPPORTS (migrations 20261226100000 et 20261226110000) : ce que rejoue ce scénario.
--   1. droits d'appel et tables fermées ; 2. la direction : partenaire, offre, mise en vente ; 3. avant l'achat : rien ne
--   s'ouvre, l'enfant ne voit pas le prix ; 4. l'achat : titulaire seul, accord exigé, prix du serveur, même clé même
--   commande ; 5. le paiement : montant faux refusé, un événement un effet, toute la famille ouverte, l'autre famille
--   fermée, un mois impayé n'y change rien ; 6. remboursement et contestation ; 7. les ventes par partenaire, et rien chez
--   les cours ; 8. un support vendu ne se retire pas. Données fictives. Tout est annulé à la fin.
\o /dev/null
BEGIN;
CREATE FUNCTION pg_temp.u(s text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT md5('supports-payants-' || s)::uuid $$;
CREATE FUNCTION pg_temp.vrai(p boolean, p_label text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF p IS NOT TRUE THEN RAISE EXCEPTION 'ROUGE : %', p_label; END IF; END $$;
CREATE FUNCTION pg_temp.qui(p uuid) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('request.jwt.claim.sub', coalesce(p::text, ''), true);
  PERFORM set_config('request.jwt.claims',
    CASE WHEN p IS NULL THEN '{}' ELSE (SELECT json_build_object('sub', p, 'role', 'authenticated', 'app_metadata',
      json_build_object('role', x.role, 'household_id', x.household_id))::text FROM public.profiles x WHERE x.id = p) END, true);
END $$;
CREATE FUNCTION pg_temp.refus(p_sql text) RETURNS text LANGUAGE plpgsql AS $$
BEGIN EXECUTE p_sql; RETURN 'aucun'; EXCEPTION WHEN OTHERS THEN RETURN SQLSTATE; END $$;
CREATE FUNCTION pg_temp.fichier(s text) RETURNS text LANGUAGE sql AS $$
  SELECT pg_temp.refus(format('SELECT public.autoriser_lecture_version(%L::uuid)', pg_temp.u('v-' || s))) $$;
CREATE FUNCTION pg_temp.liste(s text) RETURNS boolean LANGUAGE sql AS $$ SELECT private.n4_ressource_lisible(pg_temp.u('r-' || s)) $$;
CREATE FUNCTION pg_temp.evt(p_id text, p_type text, p_cmd uuid, p_session text, p_pi text, p_statut text, p_montant bigint)
RETURNS text LANGUAGE sql AS $$
  SELECT public.support_evenement_stripe('sp-' || p_id, p_type, 'live', p_cmd, p_session, p_pi, p_statut, p_montant, 'usd') $$;

INSERT INTO auth.users (id, email) SELECT pg_temp.u(n), 'sp-' || n || '@test.invalid'
  FROM unnest(ARRAY['adm', 'mere', 'pere', 'enfant', 'voisine', 'prof', 'compta']) n;
INSERT INTO public.households (id, timezone) VALUES (pg_temp.u('f1'), 'Europe/Paris'), (pg_temp.u('f2'), 'Europe/Paris');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
  (pg_temp.u('adm'), 'SP-ADM-0001', 'admin', NULL, 'Direction', 'SP', 'active', 'female'),
  (pg_temp.u('compta'), 'SP-CPT-0001', 'accountant', NULL, 'Compta', 'SP', 'active', 'female'),
  (pg_temp.u('mere'), 'SP-TUT-0001', 'guardian', pg_temp.u('f1'), 'Amina', 'SP', 'active', 'female'),
  (pg_temp.u('pere'), 'SP-TUT-0002', 'guardian', pg_temp.u('f1'), 'Idris', 'SP', 'active', 'male'),
  (pg_temp.u('enfant'), 'SP-ELV-0001', 'student', pg_temp.u('f1'), 'Nour', 'SP', 'active', 'female'),
  (pg_temp.u('voisine'), 'SP-TUT-0003', 'guardian', pg_temp.u('f2'), 'Awa', 'SP', 'active', 'female'),
  (pg_temp.u('prof'), 'SP-ENS-0001', 'teacher', NULL, 'Omar', 'SP', 'provisional_active', 'male');
INSERT INTO public.student_profiles (profile_id, student_type, interface_mode, cohorte)
VALUES (pg_temp.u('enfant'), 'minor', 'child', 'enfant_6_9');
UPDATE public.households SET primary_guardian_id = pg_temp.u('mere') WHERE id = pg_temp.u('f1');
UPDATE public.households SET primary_guardian_id = pg_temp.u('voisine') WHERE id = pg_temp.u('f2');

-- Quatre documents publiés : deux supports, un extrait ouvert à tous, un brouillon jamais publié à part.
SET LOCAL session_replication_role = 'replica';
INSERT INTO public.library_resource (id, title, short_title, resource_type, access_policy, offline_policy, current_version_id, vignette_cle)
SELECT pg_temp.u('r-' || n), 'Support ' || n, n, 'pdf', 'inscrits', 'jamais', pg_temp.u('v-' || n),
       'supports/' || pg_temp.u('vg-' || n) || '/1/v.webp' FROM unnest(ARRAY['a', 'b', 'extrait']) n;
INSERT INTO public.library_resource (id, title, short_title, resource_type, access_policy, offline_policy)
VALUES (pg_temp.u('r-brouillon'), 'Brouillon', 'brouillon', 'pdf', 'admin', 'jamais');
INSERT INTO public.resource_version (id, resource_id, numero_version, statut, publiee_le, publiee_par, download_asset_id, empreinte)
SELECT pg_temp.u('v-' || n), pg_temp.u('r-' || n), 1, 'publiee', now(), pg_temp.u('adm'), pg_temp.u('d-' || n), repeat('a', 64)
  FROM unnest(ARRAY['a', 'b', 'extrait']) n;
INSERT INTO public.download_asset (id, resource_version_id, format, cle_stockage, taille_octets, empreinte, origine)
SELECT pg_temp.u('d-' || n), pg_temp.u('v-' || n), (enum_range(NULL::public.format_artefact))[1],
       'supports/' || pg_temp.u('d-' || n) || '/1/doc.pdf', 1000, repeat('a', 64), (enum_range(NULL::public.origine_artefact))[1]
  FROM unnest(ARRAY['a', 'b', 'extrait']) n;
INSERT INTO public.library_version_rights (resource_version_id, source_titre, titulaire, usages, attribution, approuve, revu_par, revu_le)
SELECT pg_temp.u('v-' || n), 'S', 'T', ARRAY['application'], 'A', true, pg_temp.u('adm'), now() FROM unnest(ARRAY['a', 'b', 'extrait']) n;
SET LOCAL session_replication_role = 'origin';

-- 1. Droits.
SELECT pg_temp.vrai(bool_and(c.relrowsecurity AND NOT has_table_privilege('authenticated', c.oid, 'SELECT')
    AND NOT has_table_privilege('anon', c.oid, 'SELECT') AND NOT has_table_privilege('service_role', c.oid, 'SELECT'))
    AND count(*) = 6, '1. six tables fermées')
  FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
 WHERE n.nspname = 'private' AND c.relkind = 'r' AND c.relname LIKE 'supports\_%';
SELECT pg_temp.vrai(NOT bool_or(has_function_privilege('anon', p.oid, 'EXECUTE')), '1. rien pour un visiteur')
  FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace WHERE n.nspname = 'public' AND p.proname ~ '^supports?_';
SELECT pg_temp.vrai(NOT has_function_privilege('authenticated',
    'public.support_evenement_stripe(text,text,text,uuid,text,text,text,bigint,text)', 'EXECUTE')
  AND NOT has_function_privilege('authenticated', 'public.support_attacher_session(uuid,uuid,text,text,text)', 'EXECUTE')
  AND NOT has_function_privilege('authenticated', 'public.support_commande_service(uuid,uuid)', 'EXECUTE'),
  '1. personne ne se déclare payé');

-- 2. La direction.
SELECT pg_temp.qui(pg_temp.u('mere'));
SELECT pg_temp.vrai(pg_temp.refus('SELECT public.supports_direction()') = '42501'
  AND pg_temp.refus($s$SELECT public.support_partenaire_enregistrer(NULL, 'X', 10)$s$) = '42501'
  AND pg_temp.refus($s$SELECT public.support_offre_enregistrer(NULL, '{}')$s$) = '42501'
  AND pg_temp.refus('SELECT public.support_offre_etat(gen_random_uuid(), true)') = '42501'
  AND pg_temp.refus($s$SELECT public.supports_ventes('2026-01-01', '2027-12-31')$s$) = '42501', '2. une famille ne gère rien');
SELECT pg_temp.qui(pg_temp.u('adm'));
SELECT set_config('sp.partenaire', public.support_partenaire_enregistrer(NULL, ' Atelier Exemple ', 60)::text, true);
SELECT pg_temp.vrai(pg_temp.refus($s$SELECT public.support_partenaire_enregistrer(NULL, 'X', 101)$s$) = '23514', '2. pas plus de 100 %');
SELECT set_config('sp.seul', public.support_offre_enregistrer(NULL, jsonb_build_object('titre', 'Support A', 'prixMineur', 900,
  'partenaireId', current_setting('sp.partenaire'), 'contenu', jsonb_build_array(jsonb_build_object('id', pg_temp.u('r-a'),
  'extraitId', pg_temp.u('r-extrait')))))::text, true);
SELECT set_config('sp.pack', public.support_offre_enregistrer(NULL, jsonb_build_object('titre', 'Le pack', 'prixMineur', 1500,
  'partenaireId', current_setting('sp.partenaire'), 'contenu', jsonb_build_array(jsonb_build_object('id', pg_temp.u('r-a')),
  jsonb_build_object('id', pg_temp.u('r-b')))))::text, true);
SELECT set_config('sp.vide', public.support_offre_enregistrer(NULL, jsonb_build_object('titre', 'Pas prêt', 'prixMineur', 500,
  'contenu', jsonb_build_array(jsonb_build_object('id', pg_temp.u('r-brouillon')))))::text, true);
SELECT pg_temp.vrai(pg_temp.refus(format($s$SELECT public.support_offre_enregistrer(NULL, '{"titre":"x","prixMineur":50,"contenu":[{"id":"%s"}]}')$s$,
  pg_temp.u('r-a'))) = '22023', '2. un prix trop bas est refusé');
SELECT pg_temp.vrai((SELECT access_policy = 'inscrits' FROM public.library_resource WHERE id = pg_temp.u('r-a')),
  '2. un brouillon d''offre ne ferme rien');
SELECT pg_temp.vrai(pg_temp.refus(format('SELECT public.support_offre_etat(%L, true)', current_setting('sp.vide'))) = '55000',
  '2. un support pas publié ne se vend pas');
SELECT public.support_offre_etat(current_setting('sp.seul')::uuid, true), public.support_offre_etat(current_setting('sp.pack')::uuid, true);
SELECT pg_temp.vrai((SELECT bool_and(access_policy = 'achat') FROM public.library_resource
  WHERE id IN (pg_temp.u('r-a'), pg_temp.u('r-b'))), '2. en vente, le support devient payant');
SELECT pg_temp.vrai(pg_temp.refus(format($s$SELECT public.support_offre_enregistrer(%L, '{"titre":"x","prixMineur":900,"contenu":[{"id":"%s"}]}')$s$,
  current_setting('sp.pack'), pg_temp.u('r-a'))) = '55000', '2. le contenu d''une offre en vente ne change pas');
SELECT pg_temp.vrai(pg_temp.refus(format($s$UPDATE public.library_resource SET access_policy = 'publique' WHERE id = %L$s$,
  pg_temp.u('r-a'))) = '55000', '2. un support en vente ne devient pas gratuit par erreur');

-- 3. Avant l'achat.
SELECT pg_temp.qui(pg_temp.u('mere'));
SELECT pg_temp.vrai(NOT pg_temp.liste('a') AND pg_temp.fichier('a') = '42501' AND pg_temp.liste('extrait')
  AND pg_temp.fichier('extrait') = 'aucun', '3. le support est fermé, l''extrait est ouvert');
SELECT pg_temp.vrai((SELECT jsonb_array_length(o) = 2 AND o -> 0 ->> 'titre' = 'Le pack' AND o -> 0 ->> 'prixMineur' = '1500'
    AND (o -> 1 -> 'contenu' -> 0 ->> 'extrait')::uuid = pg_temp.u('r-extrait') AND NOT (o -> 0 ->> 'possede')::boolean
  FROM (SELECT public.supports_en_vente() o) x), '3. la titulaire voit les offres, le prix et l''extrait');
SELECT pg_temp.vrai(jsonb_array_length(public.bibliotheque_vignettes_autorisees(ARRAY[pg_temp.u('r-a')])) = 1,
  '3. la vignette se montre avant l''achat');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai((SELECT count(*) = 0 FROM public.library_resource WHERE id = pg_temp.u('r-a')), '3. la table reste fermée');
RESET ROLE;
SELECT pg_temp.qui(pg_temp.u('enfant'));
SELECT pg_temp.vrai((SELECT o -> 0 ->> 'prixMineur' IS NULL AND NOT (o -> 0 ->> 'peutAcheter')::boolean
  FROM (SELECT public.supports_en_vente() o) x), '3. l''enfant ne voit aucun prix');
SELECT pg_temp.qui(pg_temp.u('prof'));
SELECT pg_temp.vrai(NOT pg_temp.liste('a') AND pg_temp.fichier('a') = '42501'
  AND pg_temp.refus('SELECT public.supports_en_vente()') = '42501', '3. un enseignant sans classe attribuée ne lit pas');

-- 4. L'achat.
SELECT pg_temp.qui(pg_temp.u('enfant'));
SELECT pg_temp.vrai(pg_temp.refus(format('SELECT public.support_commander(%L, gen_random_uuid(), true)', current_setting('sp.seul')))
  = '42501', '4. un enfant n''achète pas');
SELECT pg_temp.qui(pg_temp.u('mere'));
SELECT pg_temp.vrai(pg_temp.refus(format('SELECT public.support_commander(%L, gen_random_uuid(), false)', current_setting('sp.seul')))
  = '22023', '4. l''accord d''accès immédiat est exigé');
SELECT pg_temp.vrai(pg_temp.refus(format('SELECT public.support_commander(%L, gen_random_uuid(), true)', current_setting('sp.vide')))
  = 'P0002', '4. une offre pas en vente ne s''achète pas');
SELECT set_config('sp.cmd', public.support_commander(current_setting('sp.seul')::uuid, pg_temp.u('cle1'), true) ->> 'commandeId', true);
SELECT pg_temp.vrai(public.support_commander(current_setting('sp.seul')::uuid, pg_temp.u('cle1'), true) ->> 'commandeId'
  = current_setting('sp.cmd'), '4. même clé, même commande');
SELECT pg_temp.vrai((SELECT prix_mineur = 900 AND part_pct = 60 AND etat = 'preparation' AND acces_immediat_le IS NOT NULL
  FROM private.supports_commandes WHERE id = current_setting('sp.cmd')::uuid), '4. le prix et la part viennent du serveur');
SELECT pg_temp.vrai(public.support_commande_service(current_setting('sp.cmd')::uuid, pg_temp.u('voisine')) IS NULL,
  '4. la commande d''une autre famille est introuvable');
SELECT public.support_attacher_session(current_setting('sp.cmd')::uuid, pg_temp.u('mere'), NULL, 'cs_live_1', 'live');
SELECT pg_temp.vrai(pg_temp.refus(format($s$SELECT public.support_attacher_session(%L, %L, 'cs_live_autre', 'cs_live_2', 'live')$s$,
  current_setting('sp.cmd'), pg_temp.u('mere'))) = 'P0002', '4. une session ne se remplace que par celle qui la suit');

-- 5. Le paiement.
SELECT pg_temp.qui(NULL);
SELECT pg_temp.vrai(pg_temp.evt('evt_0', 'checkout.session.completed', current_setting('sp.cmd')::uuid, 'cs_live_faux', 'pi_1', 'paid', 900)
  = 'commande_inconnue', '5. une autre session n''ouvre rien');
SELECT pg_temp.vrai(pg_temp.evt('evt_1', 'checkout.session.completed', current_setting('sp.cmd')::uuid, 'cs_live_1', 'pi_1', 'unpaid', 900)
  = 'paiement_en_attente', '5. pas payé, pas ouvert');
SELECT pg_temp.vrai(pg_temp.evt('evt_2', 'checkout.session.completed', current_setting('sp.cmd')::uuid, 'cs_live_1', 'pi_1', 'paid', 900)
  = 'ouvert', '5. payé, ouvert');
SELECT pg_temp.vrai(pg_temp.evt('evt_2', 'checkout.session.completed', current_setting('sp.cmd')::uuid, 'cs_live_1', 'pi_1', 'paid', 900)
  = 'doublon' AND pg_temp.evt('evt_3', 'checkout.session.completed', current_setting('sp.cmd')::uuid, 'cs_live_1', 'pi_1', 'paid', 900)
  = 'deja_ouvert', '5. un événement rejoué ne fait rien');
SELECT pg_temp.vrai((SELECT count(*) = 1 FROM private.supports_droits), '5. un paiement, un seul droit');
SELECT pg_temp.qui(pg_temp.u('mere'));
SELECT pg_temp.vrai(pg_temp.liste('a') AND pg_temp.fichier('a') = 'aucun' AND NOT pg_temp.liste('b'), '5. la titulaire lit, rien de plus');
SELECT pg_temp.vrai((SELECT o -> 1 ->> 'possede' = 'true' AND o -> 0 ->> 'dejaEus' = '1' FROM (SELECT public.supports_en_vente() o) x),
  '5. l''offre dit ce que la famille a déjà');
SELECT pg_temp.vrai(jsonb_array_length(public.supports_mes_achats()) = 1, '5. l''achat est dans ses achats');
SELECT pg_temp.vrai(pg_temp.refus(format('SELECT public.support_commander(%L, gen_random_uuid(), true)', current_setting('sp.seul')))
  = '23505', '5. on ne paie pas deux fois la même chose');
SELECT pg_temp.qui(pg_temp.u('enfant'));
SELECT pg_temp.vrai(pg_temp.liste('a') AND pg_temp.fichier('a') = 'aucun', '5. l''enfant lit');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai((SELECT count(*) = 1 FROM public.library_resource WHERE id = pg_temp.u('r-a')), '5. la table s''ouvre au foyer');
RESET ROLE;
SELECT pg_temp.qui(pg_temp.u('pere'));
SELECT pg_temp.vrai(pg_temp.liste('a'), '5. le second parent lit');
SELECT pg_temp.qui(pg_temp.u('voisine'));
SELECT pg_temp.vrai(NOT pg_temp.liste('a') AND pg_temp.fichier('a') = '42501', '5. l''autre famille ne lit pas');
SET LOCAL session_replication_role = 'replica';
INSERT INTO public.acces_suspensions_paiement (profile_id, facture_id, jour) VALUES (pg_temp.u('enfant'), pg_temp.u('fact'), current_date);
SET LOCAL session_replication_role = 'origin';
SELECT pg_temp.qui(pg_temp.u('enfant'));
SELECT pg_temp.vrai(pg_temp.liste('a') AND pg_temp.fichier('a') = 'aucun' AND pg_temp.liste('extrait')
  AND pg_temp.fichier('extrait') = 'aucun', '5. un mois de cours impayé ne ferme ni un support acheté, ni un livre des cours');

-- Un montant qui ne correspond pas n'ouvre rien.
SELECT pg_temp.qui(pg_temp.u('voisine'));
SELECT set_config('sp.cmd2', public.support_commander(current_setting('sp.pack')::uuid, pg_temp.u('cle2'), true) ->> 'commandeId', true);
SELECT public.support_attacher_session(current_setting('sp.cmd2')::uuid, pg_temp.u('voisine'), NULL, 'cs_live_3', 'live');
SELECT pg_temp.vrai(pg_temp.evt('evt_4', 'checkout.session.completed', current_setting('sp.cmd2')::uuid, 'cs_live_3', 'pi_2', 'paid', 100)
  = 'montant_incoherent', '5. un montant faux est vu');
SELECT pg_temp.vrai(NOT pg_temp.liste('b'), '5. un montant faux n''ouvre rien');
SELECT set_config('sp.cmd3', public.support_commander(current_setting('sp.pack')::uuid, pg_temp.u('cle3'), true) ->> 'commandeId', true);
SELECT public.support_attacher_session(current_setting('sp.cmd3')::uuid, pg_temp.u('voisine'), NULL, 'cs_live_4', 'live');
SELECT pg_temp.vrai(pg_temp.evt('evt_5', 'checkout.session.expired', current_setting('sp.cmd3')::uuid, 'cs_live_4', NULL, 'unpaid', 1500)
  = 'perime', '5. une session abandonnée se périme');
SELECT public.support_attacher_session(current_setting('sp.cmd3')::uuid, pg_temp.u('voisine'), 'cs_live_4', 'cs_live_5', 'live');
SELECT pg_temp.vrai(pg_temp.evt('evt_6', 'checkout.session.completed', current_setting('sp.cmd3')::uuid, 'cs_live_5', 'pi_3', 'paid', 1500)
  = 'ouvert', '5. la session qui remplace est payée');
SELECT pg_temp.vrai(pg_temp.liste('a') AND pg_temp.liste('b'), '5. le pack ouvre tous ses supports');

-- 6. Remboursement et contestation.
SELECT pg_temp.vrai(pg_temp.evt('evt_7', 'charge.refunded', NULL, NULL, 'pi_3', NULL, 500) = 'rembourse_en_partie', '6. un geste partiel');
SELECT pg_temp.vrai(pg_temp.liste('b'), '6. un geste partiel laisse le support ouvert');
SELECT pg_temp.vrai(pg_temp.evt('evt_8', 'charge.dispute.created', NULL, NULL, 'pi_3', 'needs_response', 1500) = 'conteste',
  '6. une contestation');
SELECT pg_temp.vrai(NOT pg_temp.liste('b'), '6. une contestation ferme');
SELECT pg_temp.vrai(pg_temp.evt('evt_9', 'charge.dispute.closed', NULL, NULL, 'pi_3', 'won', 1500) = 'contestation_gagnee',
  '6. une contestation gagnée');
SELECT pg_temp.vrai(pg_temp.liste('b'), '6. gagnée, elle rouvre');

-- Une demande de la banque laisse l'acces ouvert ; perdue, elle ferme (relu apres, puis annule : les ventes du 7 n'en
-- tiennent pas compte).
SAVEPOINT perdue;
SELECT pg_temp.vrai(pg_temp.evt('evt_10', 'charge.dispute.created', NULL, NULL, 'pi_3', 'warning_needs_response', 1500) = 'enquete',
  '6. une demande de la banque');
SELECT pg_temp.vrai(pg_temp.liste('b'), '6. une demande laisse le support ouvert');
SELECT pg_temp.vrai(pg_temp.evt('evt_11', 'charge.dispute.closed', NULL, NULL, 'pi_3', 'lost', 1500) = 'contestation_perdue',
  '6. la demande devient une contestation perdue');
SELECT pg_temp.vrai(NOT pg_temp.liste('b'), '6. perdue, elle ferme le support');
ROLLBACK TO SAVEPOINT perdue;

-- 7. Les ventes : 900 à 60 %, puis 1500 dont 500 rendus à 60 %.
SELECT pg_temp.qui(pg_temp.u('compta'));
SELECT pg_temp.vrai((SELECT jsonb_array_length(v) = 1 AND v -> 0 ->> 'partenaire' = 'Atelier Exemple' AND v -> 0 ->> 'ventes' = '2'
    AND v -> 0 ->> 'payeMineur' = '2400' AND v -> 0 ->> 'rembourseMineur' = '500'
    AND v -> 0 ->> 'partPartenaireMineur' = '1140' AND v -> 0 ->> 'partAcademieMineur' = '760'
  FROM (SELECT public.supports_ventes((now() - interval '2 days')::date, (now() + interval '2 days')::date) v) x),
  '7. la part de chacun');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.commandes_recharge WHERE titulaire IN (pg_temp.u('mere'), pg_temp.u('voisine')))
  AND NOT EXISTS (SELECT 1 FROM public.wallets w WHERE w.household_id IN (pg_temp.u('f1'), pg_temp.u('f2')))
  AND NOT EXISTS (SELECT 1 FROM public.paiement_webhooks WHERE evenement_id LIKE 'sp-evt\_%'), '7. rien n''est entré chez les cours');
SELECT pg_temp.vrai(pg_temp.evt('evt_10', 'charge.refunded', NULL, NULL, 'pi_1', NULL, 900) = 'rembourse', '7. tout rendu');
SELECT pg_temp.qui(pg_temp.u('mere'));
SELECT pg_temp.vrai(NOT pg_temp.liste('a') AND pg_temp.fichier('a') = '42501', '7. tout rendu, le support se ferme');

-- 8. Un support vendu.
SELECT pg_temp.qui(pg_temp.u('adm'));
SELECT public.support_offre_etat(current_setting('sp.seul')::uuid, false), public.support_offre_etat(current_setting('sp.pack')::uuid, false);
SELECT pg_temp.vrai(pg_temp.refus(format('UPDATE public.library_resource SET archived_at = now() WHERE id = %L', pg_temp.u('r-b'))) = '55000',
  '8. un support payé par une famille ne se retire pas');
SELECT public.support_offre_enregistrer(current_setting('sp.pack')::uuid, jsonb_build_object('titre', 'Le pack', 'prixMineur', 1500,
  'contenu', jsonb_build_array(jsonb_build_object('id', pg_temp.u('r-a')))));
SELECT pg_temp.vrai((SELECT jsonb_array_length(o -> 'contenu') = 1 FROM jsonb_array_elements(public.supports_direction() -> 'offres') o
  WHERE o ->> 'id' = current_setting('sp.pack')), '8. hors vente, le contenu se change');
SELECT pg_temp.qui(pg_temp.u('voisine'));
SELECT pg_temp.vrai(pg_temp.liste('b') AND jsonb_array_length(public.supports_en_vente()) = 0,
  '8. hors vente, la famille qui a payé garde son support');
\o
SELECT 'CANAL-SUPPORTS : tout est vert' AS resultat;
ROLLBACK;
