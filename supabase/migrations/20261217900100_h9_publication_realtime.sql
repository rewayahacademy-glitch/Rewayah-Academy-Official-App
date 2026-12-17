-- H9 BASE (17/12/2026) : la publication supabase_realtime ne garde que les tables qu'un ecran ecoute.
--
-- MESURE (production, lecture seule, 17/12/2026) : la lecture du journal des changements par Realtime
-- (requete « SELECT wal->>... », extensions.pg_stat_statements) est la premiere charge de la base :
-- 4 595 403 appels, 39 480 s depuis le 15/11/2026. Chaque ligne ecrite dans une table publiee est decodee,
-- puis verifiee pour chaque abonne.
--
-- Les neuf tables publiees le 17/12/2026, et l'ecran qui ecoute chacune (lib/, recherche de « .stream( »,
-- « .channel( », « onPostgresChanges », « PostgresChangeEvent ») :
--   groupes, groupe_membres, groupe_creneaux, sessions, notifications : la veille de fraicheur
--     (lib/core/fraicheur/veille_supabase.dart, tablesVeillees de port_veille.dart), branchee dans lib/main.dart
--     pour tous les roles ; elle relit classes, seances et notifications ;
--   com_signaux : la veille des messages (lib/core/communications/veille_messages_supabase.dart), liste des
--     conversations et non-lus ;
--   demande_evenements : la frise des demandes de la famille (lib/core/offres/frise_demandes_supabase.dart) et
--     l'attente d'une classe (lib/core/attente_classe/attente_supabase.dart) ;
--   annotation_layer : les annotations de la salle (lib/core/tc_outils/annotations_supabase.dart, suivre()) ;
--   session_shared_content : AUCUN. Elle avait ete publiee pour l'adaptateur du support actif
--     (migration 20261016101000), retire de lib/ par le lot M1-A8 (« retrait de l'adaptateur du support actif,
--     sans lecteur ») ; lib/core/tc_etat_partage/etat_partage_supabase.dart la lit une fois (select) et l'ecrit
--     par la fonction publier_etat_partage, sans abonnement. Elle sort de la publication.
--
-- CE QUI CHANGE : la liste des tables de supabase_realtime devient les huit tables ecoutees (ALTER PUBLICATION
-- ... SET TABLE), seulement si elle est exactement la liste attendue des neuf, ou deja celle des huit (rejeu) ;
-- toute autre liste arrete la migration sans rien changer. Aucune table, colonne ni ligne touchee ; la RLS de
-- session_shared_content et ses lectures restent les memes. Sans publication supabase_realtime (Postgres nu de
-- la CI, rejeu local), rien ne se passe.
--
-- Mots d'effacement : DROP 0, DELETE 0, TRUNCATE 0. Sans BEGIN ni COMMIT de premier niveau. Rejouable.
DO $publication$
DECLARE
  v_attendues text[] := ARRAY['annotation_layer', 'com_signaux', 'demande_evenements', 'groupe_creneaux',
                              'groupe_membres', 'groupes', 'notifications', 'session_shared_content', 'sessions'];
  v_ecoutees text[] := ARRAY['annotation_layer', 'com_signaux', 'demande_evenements', 'groupe_creneaux',
                             'groupe_membres', 'groupes', 'notifications', 'sessions'];
  v_actuelles text[];
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_publication p WHERE p.pubname = 'supabase_realtime') THEN
    RAISE NOTICE 'H9 : pas de publication supabase_realtime, rien a faire';
    RETURN;
  END IF;
  IF (SELECT p.puballtables FROM pg_catalog.pg_publication p WHERE p.pubname = 'supabase_realtime') THEN
    RAISE EXCEPTION 'H9 : supabase_realtime publie toutes les tables, liste inattendue';
  END IF;
  SELECT coalesce(pg_catalog.array_agg(t.tablename::text ORDER BY t.tablename::text), ARRAY[]::text[])
    INTO v_actuelles
    FROM pg_catalog.pg_publication_tables t
   WHERE t.pubname = 'supabase_realtime';
  IF v_actuelles = v_ecoutees THEN
    RAISE NOTICE 'H9 : publication deja reduite aux tables ecoutees';
    RETURN;
  END IF;
  IF v_actuelles IS DISTINCT FROM v_attendues
     OR EXISTS (SELECT 1 FROM pg_catalog.pg_publication_tables t
                 WHERE t.pubname = 'supabase_realtime' AND t.schemaname <> 'public') THEN
    RAISE EXCEPTION 'H9 : liste inattendue dans supabase_realtime : %', v_actuelles;
  END IF;
  -- SET TABLE reecrit chaque entree : il effacerait un filtre de lignes ou une liste de colonnes.
  -- Le 17/12 il n'y en a aucun ; s'il en apparait un, on s'arrete.
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_publication_rel r
               JOIN pg_catalog.pg_publication p ON p.oid = r.prpubid
              WHERE p.pubname = 'supabase_realtime'
                AND (r.prqual IS NOT NULL OR r.prattrs IS NOT NULL)) THEN
    RAISE EXCEPTION 'H9 : une table de supabase_realtime porte un filtre ou une liste de colonnes';
  END IF;
  ALTER PUBLICATION supabase_realtime SET TABLE
    public.annotation_layer, public.com_signaux, public.demande_evenements, public.groupe_creneaux,
    public.groupe_membres, public.groupes, public.notifications, public.sessions;
END
$publication$;

-- Apres : les huit tables ecoutees, session_shared_content hors de la publication.
DO $postflight$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_publication p WHERE p.pubname = 'supabase_realtime')
     AND (SELECT pg_catalog.array_agg(t.tablename::text ORDER BY t.tablename::text)
            FROM pg_catalog.pg_publication_tables t WHERE t.pubname = 'supabase_realtime')
         IS DISTINCT FROM ARRAY['annotation_layer', 'com_signaux', 'demande_evenements', 'groupe_creneaux',
                                'groupe_membres', 'groupes', 'notifications', 'sessions'] THEN
    RAISE EXCEPTION 'H9 : la publication supabase_realtime n''a pas la liste attendue';
  END IF;
END
$postflight$;
