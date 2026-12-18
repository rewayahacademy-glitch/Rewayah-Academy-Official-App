-- H23 REMPLACEMENT JUSTE (pilote, 18/12/2026) : « L'alerte de remplacement ne va qu'a qui peut remplacer, et le
-- remplacant voit sa classe. » Une seule verite : ce qui est propose peut etre pris.
-- Constat du 18/12 (production, lecture seule ; carte des consequences et preuves :
-- docs/current/HARMONISATION-2026-12-17/H23-REMPLACEMENT-JUSTE.md) :
--   - la proposition a l'equipe (public.remplacements_seance_notifier_enseignants) partait a tout enseignant eligible,
--     sans lire s'il etait libre a l'heure de la seance : un enseignant qui donne son propre cours a cette heure
--     recevait l'alerte, puis le geste (public.prendre_remplacement, private.remplacant_libre_a_l_heure) le refusait ;
--   - une absence declaree pour une seance dont aucun eleve ne peut entrer (H18-BIS, private.seance_sans_eleve) etait
--     proposee a toute l'equipe ;
--   - le choix du remplacant (private.remplacement_choisir, private.remplacement_choisir_pret) retenait un enseignant
--     qui avait accepte, sans relire s'il etait encore libre : il pouvait etre pris deux fois a la meme heure ;
--   - le remplacant qui ouvrait « Voir la classe » lisait « Cette classe n'est pas l'une des votres » : la liste des
--     eleves (public.mon_groupe_detail) ne s'ouvrait qu'au titulaire ;
--   - la cloche et le push disaient « Un remplacement vous est propose » sans le jour ni l'heure.
--
-- Ce qui change :
--   1. private.remplacement_proposable(seance, enseignant) : la seule definition de « on peut le lui proposer » ;
--      private.remplacement_candidat (pas le titulaire, eligible, libre a l'heure de la seance par
--      private.remplacant_libre_a_l_heure, la fonction meme du geste) et un eleve au moins peut entrer
--      (private.seance_sans_eleve). La proposition (cloche, push, liste « Remplacements ») la lit ; aucune regle
--      recopiee.
--   2. Une absence declaree pour une seance sans eleve qui peut entrer reste ecrite sur la seance (qui, quoi, depuis
--      quand : remplacements_seance) et n'est proposee a personne ; la seance suit H18-BIS (annulee a son heure avec
--      sa phrase, sans report). public.declarer_absence_seance le rend au titulaire (« sansEleve »), qui le lit sur
--      sa seance. Aucune notification : ni a l'equipe, ni a la famille, ni a la direction
--      (private.notifier_classe_remplacements).
--   3. Le choix du remplacant ne retient que les enseignants encore candidats (private.remplacement_candidat) ;
--      « en tete » (public.prendre_remplacement) se lit sur le meme ordre.
--   4. « Le remplacement est attribue » ne va qu'aux enseignants a qui la seance avait ete proposee (proposition ou
--      pre-alerte) ; les propositions de la seance sont closes par une seule fonction
--      (private.remplacement_clore_propositions), y compris celle du remplacant lui-meme.
--   5. Le remplacant d'une seance a venir ou en cours lit les eleves de la classe (public.mon_groupe_detail,
--      private.remplacant_de_la_classe) ; un autre enseignant, toujours pas.
--   6. La proposition et « le remplacement est attribue » portent l'heure de la seance chez la personne
--      (« debut_local », fuseau de l'enseignant par private.absence_fuseau) ; public.push_reserver la rend au push.
-- Rien ne change des regles decidees : rang par genre puis langue, fenetre, aucun courriel pour ces alertes.
--
-- Aucun mot d'effacement. Aucune donnee de personne ecrite. Sans BEGIN ni COMMIT de premier niveau. Rejouable.

-- ---------------------------------------------------------------------------------------------------------------------
-- 0. Preflight : H18-BIS installee ; les corps remplaces ou lus sont ceux de la production du 18/12/2026 apres H18-BIS
--    (md5 de prosrc), ou deja ceux de ce lot ; les fonctions et tables appelees existent.
-- ---------------------------------------------------------------------------------------------------------------------
DO $preflight$
DECLARE
  v_attendu record;
  v_md5 text;
BEGIN
  IF pg_catalog.to_regclass('public.seances_sans_eleve') IS NULL
     OR pg_catalog.to_regprocedure('private.seance_sans_eleve(uuid)') IS NULL THEN
    RAISE EXCEPTION 'H23 : H18-BIS (20261220100000) n''est pas installee';
  END IF;
  IF pg_catalog.to_regclass('private.remplacements_acceptations') IS NULL
     OR pg_catalog.to_regclass('private.remplacements_prets_candidats') IS NULL
     OR pg_catalog.to_regclass('public.push_sortants') IS NULL
     OR pg_catalog.to_regprocedure('private.remplacement_cycle(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.remplacement_rang(uuid,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.session_en_fermeture(timestamptz,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.push_hote_autorise(text)') IS NULL
     OR pg_catalog.to_regprocedure('app_private.classes_numerotees()') IS NULL
     OR pg_catalog.to_regprocedure('public.log_sensitive_access(text,text,text,jsonb)') IS NULL THEN
    RAISE EXCEPTION 'H23 : une fonction ou une table appelee manque, relire la production';
  END IF;
  FOR v_attendu IN
    SELECT v.column1 AS f, v.column2 AS avant, v.column3 AS apres
      FROM (VALUES
        -- Lues, pas remplacees : la regle s'appuie sur elles telles qu'elles sont.
        ('private.remplacant_libre_a_l_heure(uuid,uuid)',
         '1187d58dcaa2d3ce85de75aa0299a7b9', '1187d58dcaa2d3ce85de75aa0299a7b9'),
        ('private.remplacement_candidat(uuid,uuid)',
         'fe5102cdfffc19facc4433255470dad0', 'fe5102cdfffc19facc4433255470dad0'),
        ('private.remplacant_eligible_sans_genre(uuid,uuid)',
         '08b7965f43e7398ab096c1a1f6792929', '08b7965f43e7398ab096c1a1f6792929'),
        ('private.c29_enseignant_effectif_session(uuid)',
         '129bdb7209368834a5e7019454f8d3c8', '129bdb7209368834a5e7019454f8d3c8'),
        ('private.seance_sans_eleve(uuid)',
         '0c5be2c9ccbf0766ab19caef32255556', '0c5be2c9ccbf0766ab19caef32255556'),
        ('private.absence_fuseau(uuid)',
         'a5511e2107dae5ba896b67ff910d82b5', 'a5511e2107dae5ba896b67ff910d82b5'),
        ('private.remplacement_ordre(uuid[],smallint[],timestamptz[])',
         '53e106dcafa7655805e9aa1976dcd262', '53e106dcafa7655805e9aa1976dcd262'),
        -- La pre-alerte (H18-BIS) lit deja private.remplacement_candidat et private.seance_sans_eleve : lue, pas
        -- remplacee.
        ('private.remplacement_auto_passer(timestamptz)',
         '3b5e3bb9053341deb00dfdedcf31c41e', '3b5e3bb9053341deb00dfdedcf31c41e'),
        -- Remplacees.
        ('public.remplacements_seance_notifier_enseignants()',
         '26b4dd2affe2d6f856f8d905f64894af', '210585c5fb481e836fedf17f076968e3'),
        ('public.offres_remplacement()',
         'c03979dec9c079e2c56ab109b4b05797', '6d9c580a960d0705488622ac78fb4a13'),
        ('private.remplacement_choisir(uuid)',
         '5dee39860167c312f92a33188dc099a1', '5a44abfb08fc7f4fcce3a5c0e96d959b'),
        ('private.remplacement_choisir_pret(uuid)',
         '0dff5e6462d4852558e64f18357420db', '278da7122c6ef54700708520b127d564'),
        ('public.prendre_remplacement(uuid,uuid)',
         '304f9ad5c54fb66d0b01b40720f39dd6', '9108df1fd44faeae7c3ea77f4cd2d2cf'),
        ('private.notifications_clore_gestes()',
         '31c0291da1267ad7daa8fca556ce2fbd', 'fa8be74a2afcd70448a077ea5f8e6845'),
        ('public.mon_groupe_detail(uuid)',
         'e5ce8db3efdacf49a9662fa8b50813c7', '0cccc70385f4e3cb3c4256a2a0301925'),
        ('public.push_reserver(integer)',
         '829a116dd5d4ecce8a54251206b47846', 'eb3d560b2977dce94c3b5b01e7a3efaa'),
        ('public.declarer_absence_seance(uuid,uuid)',
         'ecfecd0658612aa2a4ee84c543390c37', '4aff8bf3736bd5b8abf0aa440f321c57'),
        ('private.notifier_classe_remplacements()',
         '4c49fa0031b60504bae78aefcc3e60c7', '2729cedf5e16db0679de03cc81c72f55')
      ) AS v
  LOOP
    SELECT pg_catalog.md5(p.prosrc) INTO v_md5 FROM pg_catalog.pg_proc p
     WHERE p.oid = pg_catalog.to_regprocedure(v_attendu.f);
    IF v_md5 IS NULL OR v_md5 NOT IN (v_attendu.avant, v_attendu.apres) THEN
      RAISE EXCEPTION 'H23 preflight : corps inattendu pour % (md5 prosrc %), relire la production', v_attendu.f, v_md5;
    END IF;
  END LOOP;
END
$preflight$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 1. La seule definition de « on peut lui proposer ce remplacement » : candidat (pas le titulaire, eligible, libre a
--    l'heure de la seance, la fonction meme du geste) et un eleve au moins peut entrer dans la seance.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.remplacement_proposable(p_session_id uuid, p_enseignant uuid)
RETURNS boolean
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce(private.remplacement_candidat(p_session_id, p_enseignant), false)
     AND private.seance_sans_eleve(p_session_id) IS NULL;
$function$;
COMMENT ON FUNCTION private.remplacement_proposable(uuid, uuid) IS
  'H23 : vrai quand le remplacement de la seance peut etre propose a cet enseignant : private.remplacement_candidat '
  '(pas le titulaire, eligible, libre a l''heure de la seance) et un eleve au moins peut entrer '
  '(private.seance_sans_eleve). Lue par la proposition (cloche, push) et par la liste « Remplacements ».';
REVOKE ALL ON FUNCTION private.remplacement_proposable(uuid, uuid) FROM PUBLIC, anon, authenticated, agent_ro;

-- ---------------------------------------------------------------------------------------------------------------------
-- 2. L'heure de la seance chez l'enseignant, telle que la cloche la lit (« debut_local », sans decalage) : le fuseau
--    de l'enseignant (private.absence_fuseau : son fuseau enregistre, La Mecque sinon).
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.seance_debut_local(p_session_id uuid, p_enseignant uuid)
RETURNS text
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT pg_catalog.to_char(s.started_at AT TIME ZONE private.absence_fuseau(p_enseignant),
                            'YYYY-MM-DD"T"HH24:MI:SS')
    FROM public.sessions s
   WHERE s.id = p_session_id;
$function$;
COMMENT ON FUNCTION private.seance_debut_local(uuid, uuid) IS
  'H23 : le debut de la seance a l''heure murale de l''enseignant (private.absence_fuseau), au format lu par la '
  'cloche et le push (« debut_local »).';
REVOKE ALL ON FUNCTION private.seance_debut_local(uuid, uuid) FROM PUBLIC, anon, authenticated, agent_ro;

-- ---------------------------------------------------------------------------------------------------------------------
-- 3. Clore les propositions d'une seance (proposition et pre-alerte), quel que soit leur destinataire : une seule
--    fonction, appelee quand la seance est prise ou designee et quand « le remplacement est attribue » ou « n'est plus
--    necessaire » est pose.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.remplacement_clore_propositions(p_session_id text)
RETURNS void
LANGUAGE sql
SECURITY DEFINER
SET search_path = ''
AS $function$
  UPDATE public.notifications n
     SET geste_fait_le = pg_catalog.now()
   WHERE n.evenement IN ('remplacement_propose', 'remplacement_pre_alerte')
     AND n.params ->> 'session_id' = p_session_id
     AND n.geste_requis
     AND n.geste_fait_le IS NULL;
$function$;
COMMENT ON FUNCTION private.remplacement_clore_propositions(text) IS
  'H23 : le geste des propositions (remplacement_propose, remplacement_pre_alerte) de la seance est fait : la seance '
  'est prise, designee ou n''a plus besoin de remplacant. La seance se lit en texte, comme dans les parametres d''une '
  'notification : aucune conversion qui pourrait refuser une notification.';
REVOKE ALL ON FUNCTION private.remplacement_clore_propositions(text) FROM PUBLIC, anon, authenticated, agent_ro;

-- Corps de production du 18/12 (md5 verifie), recopie ; la branche du remplacement lit la fonction commune.
CREATE OR REPLACE FUNCTION private.notifications_clore_gestes()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF NEW.evenement IN ('paiement_recu', 'acces_retabli_paiement') THEN
    UPDATE public.notifications n
       SET geste_fait_le = pg_catalog.now()
     WHERE n.destinataire = NEW.destinataire
       AND n.evenement IN ('paiement_relance', 'acces_suspendu_paiement')
       AND n.geste_requis
       AND n.geste_fait_le IS NULL
       AND n.id <> NEW.id;
  ELSIF NEW.evenement IN ('remplacement_pris', 'remplacement_inutile')
        AND NEW.params ? 'session_id' THEN
    -- Toutes les propositions de la seance, quel que soit leur destinataire (H23 : une seule fonction).
    PERFORM private.remplacement_clore_propositions(NEW.params ->> 'session_id');
  ELSIF NEW.evenement = 'litige_clos'
        AND coalesce(NEW.params ->> 'portee', '') = 'direction'
        AND NEW.params ? 'commande_id' THEN
    UPDATE public.notifications n
       SET geste_fait_le = pg_catalog.now()
     WHERE n.destinataire = NEW.destinataire
       AND n.evenement = 'litige_ouvert'
       AND coalesce(n.params ->> 'portee', '') = 'direction'
       AND n.params ->> 'commande_id' = NEW.params ->> 'commande_id'
       AND n.geste_requis
       AND n.geste_fait_le IS NULL;
  END IF;
  RETURN NULL;
END;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 4. Les destinataires (corps de production du 18/12, md5 verifie, recopie puis corrige).
--    a. Une absence declaree par une personne : la proposition va a chaque enseignant actif a qui le remplacement peut
--       etre propose (private.remplacement_proposable) ; personne quand aucun eleve ne peut entrer. Elle porte l'heure
--       de la seance chez lui.
--    b. Pris ou designe : « le remplacement est attribue » va aux enseignants a qui la seance avait ete proposee
--       (proposition ou pre-alerte), jamais a celui qui ne l'a pas recue ; le remplacant a sa phrase (H17) ; toutes
--       les propositions de la seance sont closes, celle du remplacant comprise.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.remplacements_seance_notifier_enseignants()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $function$
DECLARE
  v_portee text;
BEGIN
  IF NEW.evenement = 'absence_declaree' THEN
    -- H17 (18/12/2026) : une absence posee par le serveur (origine « auto », etape c de
    -- private.remplacement_auto_passer) est suivie, dans la meme transaction, du remplacement pris par l'enseignant
    -- pret. La proposer a l'equipe (« J'accepte ») serait une fausse alerte pour une seance deja confiee : push, cloche
    -- et, depuis H15, courriel de repli a chaque enseignant sans push. Seule l'absence declaree par une personne
    -- (origine « manuelle ») ouvre la proposition.
    IF NEW.origine = 'auto' THEN
      RETURN NEW;
    END IF;
    -- H23 : la proposition ne va qu'a qui peut la prendre (pas le titulaire, eligible, libre a l'heure de la seance),
    -- et a personne quand aucun eleve ne peut entrer (H18-BIS : la seance sera annulee a son heure, sans report).
    INSERT INTO public.notifications (destinataire, evenement, params, destination)
    SELECT p.id, 'remplacement_propose',
           pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
             'session_id', NEW.session_id,
             'debut_local', private.seance_debut_local(NEW.session_id, p.id))),
           '/enseignant/journee/remplacements'
      FROM public.profiles p
      JOIN public.teacher_profiles tp ON tp.profile_id = p.id
     WHERE p.role = 'teacher'
       AND p.id <> NEW.enseignant_titulaire_id
       AND p.account_status = 'active'
       AND p.deleted_at IS NULL
       AND (p.access_until IS NULL OR p.access_until > pg_catalog.now())
       AND tp.deleted_at IS NULL
       AND tp.kyc_status = 'approved'
       AND private.remplacement_proposable(NEW.session_id, p.id);
    RETURN NEW;
  END IF;

  -- Pris ou designe. H23 : « le remplacement est attribue » ne va qu'aux enseignants a qui la seance avait ete
  -- proposee ; le remplacant a sa propre notification, ci-dessous (H17), jamais la phrase generale de l'equipe.
  INSERT INTO public.notifications (destinataire, evenement, params, destination)
  SELECT d.destinataire, 'remplacement_pris',
         pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
           'session_id', NEW.session_id,
           'debut_local', private.seance_debut_local(NEW.session_id, d.destinataire))),
         '/enseignant/journee/remplacements'
    FROM (SELECT DISTINCT n.destinataire
            FROM public.notifications n
           WHERE n.evenement IN ('remplacement_propose', 'remplacement_pre_alerte')
             AND n.params ->> 'session_id' = NEW.session_id::text) d
    JOIN public.profiles p ON p.id = d.destinataire
   WHERE p.role = 'teacher'
     AND p.deleted_at IS NULL
     AND d.destinataire <> NEW.enseignant_titulaire_id
     AND (NEW.enseignant_remplacant_id IS NULL OR d.destinataire <> NEW.enseignant_remplacant_id);
  -- H17 (18/12/2026) : le remplacant apprend que la seance lui est confiee. Avant ce lot, personne ne le lui disait
  -- quand le serveur decidait (echeance de la pre-alerte, fin de la fenetre de priorite) : l'ecran lui avait dit
  -- « Restez disponible ». Portee « remplacant_maintenant » si la seance a commence (le push dit d'entrer dans la salle),
  -- « remplacant » sinon. Rien quand il a decide lui-meme dans son propre appel : son ecran le lui dit deja.
  IF NEW.enseignant_remplacant_id IS NOT NULL
     AND auth.uid() IS DISTINCT FROM NEW.enseignant_remplacant_id THEN
    SELECT CASE WHEN s.started_at <= pg_catalog.now() THEN 'remplacant_maintenant' ELSE 'remplacant' END
      INTO v_portee
      FROM public.sessions s
     WHERE s.id = NEW.session_id;
    INSERT INTO public.notifications (destinataire, evenement, params, destination)
    VALUES (NEW.enseignant_remplacant_id, 'remplacement_pris',
            pg_catalog.jsonb_build_object('session_id', NEW.session_id,
                                          'portee', coalesce(v_portee, 'remplacant')),
            '/enseignant/journee');
  END IF;
  -- H23 : la seance est confiee ; aucune proposition n'attend plus de geste, pas meme celle du remplacant.
  PERFORM private.remplacement_clore_propositions(NEW.session_id::text);
  RETURN NEW;
END;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 5. La liste « Remplacements » (corps de production du 18/12, md5 verifie, recopie puis corrige) : une absence ouverte
--    ne s'y lit que si elle peut etre proposee a l'appelant (la meme fonction que la cloche).
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.offres_remplacement()
RETURNS jsonb
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_moi uuid := auth.uid();
BEGIN
  IF NOT coalesce(public.app_account_valid() AND public.app_role() = 'teacher', false) THEN
    RAISE EXCEPTION 'RemplacementNonAutorise' USING ERRCODE = '42501';
  END IF;
  RETURN coalesce((
    SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
             'seance_id', o.session_id, 'groupe_id', o.groupe_id, 'classe', o.libelle,
             'numero_dans_famille', o.numero, 'debut', o.started_at, 'fin', o.ended_at,
             'nb_eleves', o.nb_eleves, 'etat', o.etat)
           ORDER BY o.started_at, o.session_id)
    FROM (
      -- Les offres : le dernier evenement de remplacements_seance.
      SELECT s.id AS session_id, g.id AS groupe_id, g.libelle, n.numero, s.started_at, s.ended_at,
             (SELECT count(*)::integer FROM public.session_participants sp
               WHERE sp.session_id = s.id AND sp.role = 'student' AND sp.deleted_at IS NULL) AS nb_eleves,
             CASE WHEN dernier.evenement = 'absence_declaree' THEN 'ouverte'
                  WHEN dernier.enseignant_remplacant_id = v_moi THEN 'prise_par_moi'
                  ELSE 'prise_par_un_collegue' END AS etat
      FROM public.sessions s
      JOIN public.groupes g ON g.id = s.groupe_id AND g.ended_at IS NULL
      LEFT JOIN app_private.classes_numerotees() n ON n.groupe_id = g.id
      CROSS JOIN LATERAL (
        SELECT r.evenement, r.enseignant_titulaire_id, r.enseignant_remplacant_id
        FROM public.remplacements_seance r
        WHERE r.session_id = s.id
        ORDER BY r.cree_le DESC, r.id DESC LIMIT 1
      ) dernier
      WHERE s.deleted_at IS NULL AND s.status IN ('planned', 'preflight', 'in_progress')
        AND s.ended_at > pg_catalog.now()
        AND dernier.enseignant_titulaire_id <> v_moi
        AND CASE WHEN dernier.evenement = 'absence_declaree'
                 -- H23 : ouverte, seulement si elle peut etre proposee a l'appelant.
                 THEN private.remplacement_proposable(s.id, v_moi)
                 ELSE dernier.enseignant_remplacant_id = v_moi
                      OR (private.remplacant_eligible_sans_genre(s.id, v_moi)
                          AND private.remplacant_libre_a_l_heure(s.id, v_moi)) END
      UNION ALL
      -- La preparation : pre-alerte du cycle courant ouverte (H2, 17/12/2026), aucun evenement de remplacement.
      SELECT s.id, g.id, g.libelle, n.numero, s.started_at, s.ended_at,
             (SELECT count(*)::integer FROM public.session_participants sp
               WHERE sp.session_id = s.id AND sp.role = 'student' AND sp.deleted_at IS NULL),
             CASE WHEN pret.enseignant_id IS NULL THEN 'preparation'
                  WHEN pret.enseignant_id = v_moi THEN 'pret_moi'
                  ELSE 'pret_collegue' END
      FROM public.sessions s
      JOIN public.groupes g ON g.id = s.groupe_id AND g.ended_at IS NULL
      JOIN public.remplacements_preparation pa ON pa.session_id = s.id AND pa.evenement = 'pre_alerte'
           AND pa.cycle = (SELECT pg_catalog.max(m.cycle) FROM public.remplacements_preparation m
                            WHERE m.session_id = s.id)
      LEFT JOIN public.remplacements_preparation pret
             ON pret.session_id = s.id AND pret.evenement = 'pret' AND pret.cycle = pa.cycle
      LEFT JOIN app_private.classes_numerotees() n ON n.groupe_id = g.id
      WHERE s.deleted_at IS NULL AND s.status IN ('planned', 'preflight', 'in_progress')
        AND s.ended_at > pg_catalog.now()
        AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation x
                         WHERE x.session_id = s.id AND x.evenement = 'remplacement_inutile'
                           AND x.cycle = pa.cycle)
        AND NOT EXISTS (SELECT 1 FROM public.remplacements_seance r WHERE r.session_id = s.id)
        AND s.teacher_id <> v_moi
        AND (pret.enseignant_id = v_moi OR private.remplacement_candidat(s.id, v_moi))
    ) o), '[]'::jsonb);
END;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 6. L'ordre des acceptations d'une absence, seulement parmi les enseignants encore candidats (un enseignant qui a
--    accepte puis pris une autre seance a la meme heure n'est plus retenu). Le choix et « en tete » le lisent.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.remplacement_ordre_absence(
  p_absence_id uuid,
  OUT meilleur uuid, OUT meilleur_rang smallint, OUT fin_fenetre timestamptz, OUT tranche boolean)
RETURNS record
LANGUAGE sql
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT o.meilleur, o.meilleur_rang, o.fin_fenetre, o.tranche
    FROM (SELECT pg_catalog.array_agg(a.enseignant_id) AS e, pg_catalog.array_agg(a.rang) AS r,
                 pg_catalog.array_agg(a.recu_le) AS t
            FROM private.remplacements_acceptations a
           WHERE a.absence_id = p_absence_id
             AND private.remplacement_candidat(a.session_id, a.enseignant_id)) c
    CROSS JOIN LATERAL private.remplacement_ordre(c.e, c.r, c.t) o;
$function$;
COMMENT ON FUNCTION private.remplacement_ordre_absence(uuid) IS
  'H23 : private.remplacement_ordre sur les acceptations de l''absence dont l''enseignant est encore candidat '
  '(private.remplacement_candidat).';
REVOKE ALL ON FUNCTION private.remplacement_ordre_absence(uuid) FROM PUBLIC, anon, authenticated, agent_ro;

-- Corps de production du 18/12 (md5 verifie), recopie ; l'ordre se lit sur les seuls candidats.
CREATE OR REPLACE FUNCTION private.remplacement_choisir(p_absence_id uuid)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_absence public.remplacements_seance%ROWTYPE;
  v_dernier uuid;
  v_o record;
  v_cle uuid;
BEGIN
  SELECT * INTO v_absence FROM public.remplacements_seance WHERE id = p_absence_id;
  IF NOT FOUND OR v_absence.evenement <> 'absence_declaree' THEN
    RETURN NULL;
  END IF;
  -- CALENDRIER-ET-PAUSES (13/11/2026) : une seance mise de cote par une fermeture ne se remplace pas.
  IF EXISTS (SELECT 1 FROM public.sessions s
              WHERE s.id = v_absence.session_id
                AND (s.deleted_at IS NOT NULL OR private.session_en_fermeture(s.started_at, s.groupe_id))) THEN
    RETURN NULL;
  END IF;
  -- L'absence doit etre le dernier evenement de la seance : sinon, deja prise.
  SELECT r.id INTO v_dernier FROM public.remplacements_seance r
   WHERE r.session_id = v_absence.session_id ORDER BY r.cree_le DESC, r.id DESC LIMIT 1;
  IF v_dernier IS DISTINCT FROM p_absence_id THEN
    RETURN NULL;
  END IF;
  -- HARMONISATION-A : l'ordre et la fenetre communs (absence et pre-alerte). H23 : parmi les seuls enseignants encore
  -- candidats (libres a l'heure de la seance).
  SELECT o.* INTO v_o FROM private.remplacement_ordre_absence(p_absence_id) o;
  IF NOT coalesce(v_o.tranche, false) THEN
    RETURN NULL;
  END IF;
  SELECT a.cle_idempotence INTO v_cle FROM private.remplacements_acceptations a
   WHERE a.absence_id = p_absence_id AND a.enseignant_id = v_o.meilleur;
  INSERT INTO public.remplacements_seance
    (session_id, evenement, enseignant_titulaire_id, enseignant_remplacant_id,
     acteur_id, cle_idempotence)
  VALUES (v_absence.session_id, 'remplacement_pris', v_absence.enseignant_titulaire_id,
          v_o.meilleur, v_o.meilleur, v_cle);
  PERFORM public.log_sensitive_access('replacement_claimed', 'remplacements_seance',
    v_absence.session_id::text,
    pg_catalog.jsonb_build_object('session_id', v_absence.session_id, 'rang', v_o.meilleur_rang));
  RETURN v_o.meilleur;
END;
$function$;

-- Corps de production du 18/12 (md5 verifie), recopie ; l'ordre se lit sur les seuls candidats.
CREATE OR REPLACE FUNCTION private.remplacement_choisir_pret(p_session_id uuid)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_deja uuid;
  v_o record;
  v_cycle smallint;
BEGIN
  -- CALENDRIER-ET-PAUSES (13/11/2026) : une seance mise de cote par une fermeture ne se remplace pas.
  IF EXISTS (SELECT 1 FROM public.sessions s
              WHERE s.id = p_session_id
                AND (s.deleted_at IS NOT NULL OR private.session_en_fermeture(s.started_at, s.groupe_id))) THEN
    RETURN NULL;
  END IF;
  -- H2 (17/12/2026) : tout se lit au cycle courant.
  v_cycle := private.remplacement_cycle(p_session_id);
  SELECT p.enseignant_id INTO v_deja FROM public.remplacements_preparation p
   WHERE p.session_id = p_session_id AND p.evenement = 'pret' AND p.cycle = v_cycle;
  IF v_deja IS NOT NULL THEN
    RETURN v_deja;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.remplacements_preparation p
                  WHERE p.session_id = p_session_id AND p.evenement = 'pre_alerte' AND p.cycle = v_cycle)
     OR EXISTS (SELECT 1 FROM public.remplacements_preparation p
                 WHERE p.session_id = p_session_id AND p.evenement = 'remplacement_inutile' AND p.cycle = v_cycle)
     OR EXISTS (SELECT 1 FROM public.remplacements_seance r WHERE r.session_id = p_session_id) THEN
    RETURN NULL;
  END IF;
  -- H23 : parmi les seuls enseignants encore candidats (libres a l'heure de la seance).
  SELECT o.* INTO v_o
    FROM (SELECT pg_catalog.array_agg(c.enseignant_id) AS e, pg_catalog.array_agg(c.rang) AS r,
                 pg_catalog.array_agg(c.recu_le) AS t
            FROM private.remplacements_prets_candidats c
           WHERE c.session_id = p_session_id AND c.cycle = v_cycle
             AND private.remplacement_candidat(c.session_id, c.enseignant_id)) c
    CROSS JOIN LATERAL private.remplacement_ordre(c.e, c.r, c.t) o;
  IF NOT coalesce(v_o.tranche, false) THEN
    RETURN NULL;
  END IF;
  INSERT INTO public.remplacements_preparation (session_id, evenement, enseignant_id, cycle)
  VALUES (p_session_id, 'pret', v_o.meilleur, v_cycle);
  PERFORM public.log_sensitive_access('replacement_ready', 'remplacements_preparation',
    p_session_id::text,
    pg_catalog.jsonb_build_object('session_id', p_session_id, 'rang', v_o.meilleur_rang, 'cycle', v_cycle));
  RETURN v_o.meilleur;
END;
$function$;

-- Corps de production du 18/12 (md5 verifie), recopie ; « en tete » se lit sur le meme ordre que le choix.
CREATE OR REPLACE FUNCTION public.prendre_remplacement(p_session_id uuid, p_cle_idempotence uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_session public.sessions%ROWTYPE;
  v_existing public.remplacements_seance%ROWTYPE;
  v_moi uuid := auth.uid();
  v_rang smallint;
  v_tete uuid;
  v_ouverture timestamptz;
BEGIN
  IF NOT coalesce(public.app_account_valid() AND public.app_role() = 'teacher', false) THEN
    RAISE EXCEPTION 'RemplacementNonAutorise' USING ERRCODE = '42501';
  END IF;
  IF p_session_id IS NULL OR p_cle_idempotence IS NULL THEN
    RAISE EXCEPTION 'RemplacementParametresInvalides' USING ERRCODE = '22023';
  END IF;
  SELECT * INTO v_existing FROM public.remplacements_seance
   WHERE acteur_id = v_moi AND cle_idempotence = p_cle_idempotence;
  IF FOUND THEN
    IF v_existing.session_id <> p_session_id OR v_existing.evenement <> 'remplacement_pris' THEN
      RAISE EXCEPTION 'CleIdempotenceDejaUtilisee' USING ERRCODE = '23505';
    END IF;
    RETURN jsonb_build_object('etat', 'acceptee', 'sessionId', p_session_id);
  END IF;
  SELECT * INTO v_session FROM public.sessions WHERE id = p_session_id FOR UPDATE;
  -- A3 (31/10/2026) : une absence reste a prendre jusqu'a la fin prevue de
  -- la seance, seance prevue, en preparation ou deja ouverte.
  IF NOT FOUND OR v_session.deleted_at IS NOT NULL
     OR v_session.status NOT IN ('planned', 'preflight', 'in_progress')
     OR v_session.ended_at <= pg_catalog.now() OR v_session.groupe_id IS NULL THEN
    RETURN jsonb_build_object('etat', 'dejaPrise');
  END IF;
  -- REMPLACEMENT-TEMPS-REEL : toute l'equipe peut accepter ; le genre et la
  -- langue ne font que le rang.
  IF NOT private.remplacant_eligible_sans_genre(p_session_id, v_moi) THEN
    RETURN jsonb_build_object('etat', 'dejaPrise');
  END IF;
  -- Le titulaire ne prend jamais sa propre absence ; un enseignant n'est
  -- jamais pris pendant son propre cours (R12, memes refus que la direction).
  IF v_session.teacher_id = v_moi THEN
    RAISE EXCEPTION 'RemplacantIncompatible' USING ERRCODE = '22023';
  END IF;
  IF NOT private.remplacant_libre_a_l_heure(p_session_id, v_moi) THEN
    RAISE EXCEPTION 'RemplacantOccupe' USING ERRCODE = '22023';
  END IF;
  SELECT * INTO v_existing FROM public.remplacements_seance
   WHERE session_id = p_session_id ORDER BY cree_le DESC, id DESC LIMIT 1;
  IF NOT FOUND OR v_existing.evenement <> 'absence_declaree' THEN
    IF FOUND AND v_existing.enseignant_remplacant_id = v_moi
       AND v_existing.evenement = 'remplacement_pris' THEN
      RETURN jsonb_build_object('etat', 'acceptee', 'sessionId', p_session_id);
    END IF;
    RETURN jsonb_build_object('etat', 'dejaPrise');
  END IF;
  -- REMPLACEMENT-TEMPS-REEL (07/11/2026) : l'acceptation, avec son rang ; un
  -- second appel (fin du compte a rebours) n'ecrit rien de plus.
  v_rang := private.remplacement_rang(p_session_id, v_moi);
  INSERT INTO private.remplacements_acceptations
    (absence_id, session_id, enseignant_id, rang, cle_idempotence)
  VALUES (v_existing.id, p_session_id, v_moi, v_rang, p_cle_idempotence)
  ON CONFLICT (absence_id, enseignant_id) DO NOTHING;
  IF private.remplacement_choisir(v_existing.id) IS NOT NULL THEN
    SELECT * INTO v_existing FROM public.remplacements_seance
     WHERE session_id = p_session_id ORDER BY cree_le DESC, id DESC LIMIT 1;
    IF v_existing.enseignant_remplacant_id = v_moi THEN
      RETURN jsonb_build_object('etat', 'acceptee', 'sessionId', p_session_id);
    END IF;
    RETURN jsonb_build_object('etat', 'dejaPrise');
  END IF;
  -- En tete : celui que le choix retiendrait maintenant (HARMONISATION-A :
  -- l'ordre et la fenetre communs ; H23 : le meme ordre que le choix, parmi les
  -- seuls candidats).
  SELECT o.meilleur, o.fin_fenetre INTO v_tete, v_ouverture
    FROM private.remplacement_ordre_absence(v_existing.id) o;
  RETURN jsonb_build_object('etat', 'enAttente', 'sessionId', p_session_id,
    'finFenetre', v_ouverture,
    'enTete', v_tete = v_moi);
END;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 7. Le remplacant lit sa classe : un enseignant qui est l'enseignant effectif d'une seance a venir ou en cours de la
--    classe (private.c29_enseignant_effectif_session : le remplacant pris ou designe), sans en etre le titulaire.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.remplacant_de_la_classe(p_groupe_id uuid, p_enseignant uuid)
RETURNS boolean
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT p_enseignant IS NOT NULL AND EXISTS (
    SELECT 1
      FROM public.sessions s
     WHERE s.groupe_id = p_groupe_id
       AND s.deleted_at IS NULL
       AND s.status IN ('planned', 'preflight', 'in_progress')
       AND s.ended_at > pg_catalog.now()
       AND s.teacher_id <> p_enseignant
       AND EXISTS (SELECT 1 FROM public.remplacements_seance r
                    WHERE r.session_id = s.id
                      AND r.enseignant_remplacant_id = p_enseignant)
       AND private.c29_enseignant_effectif_session(s.id) = p_enseignant);
$function$;
COMMENT ON FUNCTION private.remplacant_de_la_classe(uuid, uuid) IS
  'H23 : vrai quand l''enseignant remplace le titulaire d''une seance a venir ou en cours de la classe (enseignant '
  'effectif, private.c29_enseignant_effectif_session). Ouvre au remplacant la liste des eleves de la classe.';
REVOKE ALL ON FUNCTION private.remplacant_de_la_classe(uuid, uuid) FROM PUBLIC, anon, authenticated, agent_ro;

-- Corps de production du 18/12 (md5 verifie), recopie ; le remplacant y entre.
CREATE OR REPLACE FUNCTION public.mon_groupe_detail(p_groupe_id uuid)
RETURNS TABLE(student_id uuid, identifiant_immuable text, prenom text, niveau text, riwaya text,
              joined_at timestamp with time zone)
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
  select
    p.id,
    p.immutable_id,
    case when public.agent_identite_masquee() then null else p.first_name end,
    sp.level,
    sp.riwaya,
    m.joined_at
  from public.groupe_membres m
    join public.groupes g on g.id = m.groupe_id
    join public.profiles p on p.id = m.student_id
    left join public.student_profiles sp on sp.profile_id = p.id
  where m.groupe_id = p_groupe_id
    and m.left_at is null
    and p.deleted_at is null
    and g.ended_at is null
    -- H23 : le titulaire, ou le remplacant d'une seance a venir ou en cours de la classe.
    and (g.teacher_id = auth.uid() or private.remplacant_de_la_classe(g.id, auth.uid()))
    and public.app_account_valid()
  order by m.joined_at asc;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 8. La declaration d'absence (corps de production du 18/12, md5 verifie, recopie) : la reponse dit au titulaire quand
--    aucun eleve ne peut entrer (la proposition ne part pas ; la seance suit H18-BIS). Rien d'autre ne change.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.declarer_absence_seance(p_session_id uuid, p_cle_idempotence uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE v_session public.sessions%ROWTYPE; v_existing public.remplacements_seance%ROWTYPE;
BEGIN
  IF NOT coalesce(public.app_account_valid() AND public.app_role() = 'teacher', false) THEN
    RAISE EXCEPTION 'RemplacementNonAutorise' USING ERRCODE = '42501';
  END IF;
  IF p_session_id IS NULL OR p_cle_idempotence IS NULL THEN
    RAISE EXCEPTION 'RemplacementParametresInvalides' USING ERRCODE = '22023';
  END IF;
  SELECT * INTO v_existing FROM public.remplacements_seance
   WHERE acteur_id = auth.uid() AND cle_idempotence = p_cle_idempotence;
  IF FOUND THEN
    IF v_existing.session_id <> p_session_id OR v_existing.evenement <> 'absence_declaree' THEN
      RAISE EXCEPTION 'CleIdempotenceDejaUtilisee' USING ERRCODE = '23505';
    END IF;
    RETURN jsonb_build_object('etat', 'absence_declaree', 'sessionId', p_session_id,
      'sansEleve', private.seance_sans_eleve(p_session_id) IS NOT NULL);
  END IF;
  SELECT * INTO v_session FROM public.sessions WHERE id = p_session_id FOR UPDATE;
  IF NOT FOUND OR v_session.deleted_at IS NOT NULL OR v_session.status <> 'planned'
     OR v_session.started_at <= pg_catalog.now() OR v_session.groupe_id IS NULL THEN
    RAISE EXCEPTION 'SeanceIndisponible' USING ERRCODE = 'P0002';
  END IF;
  IF v_session.teacher_id <> auth.uid() THEN
    RAISE EXCEPTION 'RemplacementNonAutorise' USING ERRCODE = '42501';
  END IF;
  SELECT * INTO v_existing FROM public.remplacements_seance
   WHERE session_id = p_session_id ORDER BY cree_le DESC, id DESC LIMIT 1;
  IF FOUND THEN
    IF v_existing.acteur_id = auth.uid() AND v_existing.cle_idempotence = p_cle_idempotence THEN
      RETURN jsonb_build_object('etat', v_existing.evenement, 'sessionId', p_session_id);
    END IF;
    RAISE EXCEPTION 'RemplacementDejaDeclare' USING ERRCODE = '23505';
  END IF;
  INSERT INTO public.remplacements_seance
    (session_id, evenement, enseignant_titulaire_id, acteur_id, cle_idempotence)
  VALUES (p_session_id, 'absence_declaree', v_session.teacher_id, auth.uid(), p_cle_idempotence);
  PERFORM public.log_sensitive_access('replacement_absence_declared', 'remplacements_seance',
    p_session_id::text, jsonb_build_object('session_id', p_session_id));
  -- H23 : « sansEleve » vrai quand aucun eleve ne peut entrer : l'absence est ecrite, la proposition ne part pas.
  RETURN jsonb_build_object('etat', 'absence_declaree', 'sessionId', p_session_id,
    'sansEleve', private.seance_sans_eleve(p_session_id) IS NOT NULL);
END;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 8 bis. L'annonce de l'absence a la famille et a la direction (corps de production du 18/12 apres H18-BIS, md5
--    verifie, recopie) : rien quand aucun eleve ne peut entrer. Rien d'autre ne change.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.notifier_classe_remplacements()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_groupe uuid;
  v_debut timestamptz;
BEGIN
  SELECT s.groupe_id, s.started_at INTO v_groupe, v_debut
    FROM public.sessions s
   WHERE s.id = NEW.session_id AND s.deleted_at IS NULL;
  IF v_groupe IS NULL
     OR NOT EXISTS (SELECT 1 FROM public.groupes g WHERE g.id = v_groupe AND g.ended_at IS NULL) THEN
    RETURN NULL;
  END IF;
  -- H23 (18/12/2026) : une absence declaree pour une seance dont aucun eleve ne peut entrer (H18-BIS) n'est annoncee
  -- a personne, ni a la famille ni a la direction : elle reste ecrite sur la seance, qui suit H18-BIS.
  IF NEW.evenement = 'absence_declaree' AND private.seance_sans_eleve(NEW.session_id) IS NOT NULL THEN
    RETURN NULL;
  END IF;
  -- A3 (31/10/2026) : seance deja commencee, les mots changent (restez dans
  -- la salle) et la direction est prevenue du retard.
  IF v_debut <= pg_catalog.now() THEN
    -- H18 (18/12/2026) : une seule phrase par fait pour la famille. L'absence automatique n'existe qu'avec un remplacant
    -- pret, pris dans la meme transaction : la famille lit « un remplacant arrive », jamais d'abord « personne ».
    -- L'absence declaree a la main ne previent la famille qu'une fois par seance (private.seance_attente_prevenir,
    -- le meme marqueur que l'echeance sans remplacant pret).
    IF NEW.evenement <> 'absence_declaree' THEN
      PERFORM private.notifier_classe(
        v_groupe, 'remplacant_arrive',
        p_session := NEW.session_id, p_instant := v_debut,
        p_sans_enseignant := true);
    ELSIF NEW.origine IS DISTINCT FROM 'auto' THEN
      PERFORM private.seance_attente_prevenir(NEW.session_id);
    END IF;
    IF NEW.evenement = 'absence_declaree' THEN
      INSERT INTO public.notifications (destinataire, evenement, params, destination)
      SELECT p.id, 'titulaire_en_retard',
             pg_catalog.jsonb_build_object('session_id', NEW.session_id,
               'groupe_id', v_groupe, 'portee', 'direction'),
             '/admin/operations/planning'
        FROM public.profiles p
       WHERE p.role = 'admin' AND p.deleted_at IS NULL
         AND p.account_status = 'active'
         AND (p.access_until IS NULL OR p.access_until > pg_catalog.now());
    END IF;
    RETURN NULL;
  END IF;
  PERFORM private.notifier_classe(
    v_groupe,
    CASE WHEN NEW.evenement = 'absence_declaree' THEN 'enseignante_absente'
         ELSE 'remplacement_pris' END,
    p_session := NEW.session_id, p_instant := v_debut,
    p_sans_enseignant := true);
  RETURN NULL;
END;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 9. Le push (corps de production du 18/12, md5 verifie, recopie) : la ligne porte l'heure de la seance chez la
--    personne quand sa notification la porte (« debut_local ») ; le texte du push la dit.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.push_reserver(p_lot integer DEFAULT 20)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_ids uuid[];
BEGIN
  -- Plus d'appareil actif : la ligne sort de la file, sans envoi.
  UPDATE public.push_sortants s
     SET statut = 'sans_appareil'
   WHERE s.statut = 'en_attente'
     AND NOT EXISTS (SELECT 1 FROM public.abonnements_push a
                      WHERE a.profile_id = s.destinataire AND a.retire_le IS NULL);

  WITH choisis AS (
    SELECT s.id FROM public.push_sortants s
     WHERE (s.statut = 'en_attente' AND s.prochaine_tentative <= pg_catalog.now())
        OR (s.statut = 'envoi' AND s.reserve_le < pg_catalog.now() - interval '10 minutes')
     -- H3 : une diffusion (annonce) passe apres toute alerte.
     ORDER BY (s.evenement = 'annonce_direction'), s.prochaine_tentative
     LIMIT LEAST(GREATEST(coalesce(p_lot, 20), 1), 100)
     FOR UPDATE SKIP LOCKED
  ), pris AS (
    UPDATE public.push_sortants s
       SET statut = 'envoi', reserve_le = pg_catalog.now(), tentatives = s.tentatives + 1
      FROM choisis WHERE s.id = choisis.id
    RETURNING s.id
  )
  SELECT pg_catalog.array_agg(pris.id) INTO v_ids FROM pris;

  RETURN coalesce((
    SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
             'id', s.id,
             'evenement', s.evenement,
             'portee', s.portee,
             'destination', s.destination,
             'tag', s.tag,
             'langue', coalesce(pr.langue_communication, 'fr'),
             -- H23 : l'heure de la seance chez la personne, quand la notification la porte.
             'debut_local', n0.params ->> 'debut_local',
             -- Le nombre d'alertes ouvertes sous la meme etiquette.
             'nombre', CASE WHEN s.tag IS NULL THEN 1 ELSE GREATEST(1, (
               SELECT pg_catalog.count(*)::integer FROM public.notifications n
                 JOIN private.push_evenements e ON e.evenement = n.evenement
                WHERE n.destinataire = s.destinataire AND e.tag = s.tag
                  AND n.geste_requis AND n.geste_fait_le IS NULL AND n.ecartee_le IS NULL)) END,
             'abonnements', (
               SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                        'id', a.id, 'endpoint', a.endpoint, 'p256dh', a.p256dh, 'auth', a.auth)),
                      '[]'::jsonb)
                 FROM public.abonnements_push a
                WHERE a.profile_id = s.destinataire AND a.retire_le IS NULL
                  AND private.push_hote_autorise(a.endpoint)))
             ORDER BY (s.evenement = 'annonce_direction'), s.prochaine_tentative)
      FROM public.push_sortants s
      JOIN public.profiles pr ON pr.id = s.destinataire
      LEFT JOIN public.notifications n0 ON n0.id = s.notification_id
     WHERE s.id = ANY (v_ids)), '[]'::jsonb);
END;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 10. Empreintes : un commentaire de fonction qui porte md5_functiondef (F86) suit le corps installe (meme bloc que H2).
-- ---------------------------------------------------------------------------------------------------------------------
DO $empreinte$
DECLARE
  v_f pg_catalog.regprocedure;
  v_com text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'public.remplacements_seance_notifier_enseignants()'::pg_catalog.regprocedure,
    'public.offres_remplacement()'::pg_catalog.regprocedure,
    'private.remplacement_choisir(uuid)'::pg_catalog.regprocedure,
    'private.remplacement_choisir_pret(uuid)'::pg_catalog.regprocedure,
    'public.prendre_remplacement(uuid,uuid)'::pg_catalog.regprocedure,
    'private.notifications_clore_gestes()'::pg_catalog.regprocedure,
    'public.mon_groupe_detail(uuid)'::pg_catalog.regprocedure,
    'public.push_reserver(integer)'::pg_catalog.regprocedure,
    'public.declarer_absence_seance(uuid,uuid)'::pg_catalog.regprocedure,
    'private.notifier_classe_remplacements()'::pg_catalog.regprocedure
  ] LOOP
    v_com := pg_catalog.obj_description(v_f, 'pg_proc');
    IF v_com ~ 'md5_functiondef=[0-9a-f]{32}' THEN
      EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v_f,
        pg_catalog.regexp_replace(v_com, 'md5_functiondef=[0-9a-f]{32}',
          'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(v_f))));
    END IF;
  END LOOP;
END
$empreinte$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 11. Postflight : les corps installes sont ceux de ce lot ; les fonctions nouvelles sont fermees aux clients ; les
--     fonctions publiques gardent leurs droits.
-- ---------------------------------------------------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_attendu record;
  v_md5 text;
BEGIN
  FOR v_attendu IN
    SELECT v.column1 AS f, v.column2 AS apres
      FROM (VALUES
        ('private.remplacement_proposable(uuid,uuid)', 'e050bf2f4d5751f5f88bab3a57ee013c'),
        ('private.seance_debut_local(uuid,uuid)', '7a9c467ddc75507e81ddc36d998bb046'),
        ('private.remplacement_clore_propositions(text)', '626a368ba07d2f359cc49685ea13e3ad'),
        ('private.remplacement_ordre_absence(uuid)', '5de2082b7a9ac3eeef0686a3a404b082'),
        ('private.remplacant_de_la_classe(uuid,uuid)', '50908ba25059a914b8346b3e56c35961'),
        ('public.remplacements_seance_notifier_enseignants()', '210585c5fb481e836fedf17f076968e3'),
        ('public.offres_remplacement()', '6d9c580a960d0705488622ac78fb4a13'),
        ('private.remplacement_choisir(uuid)', '5a44abfb08fc7f4fcce3a5c0e96d959b'),
        ('private.remplacement_choisir_pret(uuid)', '278da7122c6ef54700708520b127d564'),
        ('public.prendre_remplacement(uuid,uuid)', '9108df1fd44faeae7c3ea77f4cd2d2cf'),
        ('private.notifications_clore_gestes()', 'fa8be74a2afcd70448a077ea5f8e6845'),
        ('public.mon_groupe_detail(uuid)', '0cccc70385f4e3cb3c4256a2a0301925'),
        ('public.push_reserver(integer)', 'eb3d560b2977dce94c3b5b01e7a3efaa'),
        ('public.declarer_absence_seance(uuid,uuid)', '4aff8bf3736bd5b8abf0aa440f321c57'),
        ('private.notifier_classe_remplacements()', '2729cedf5e16db0679de03cc81c72f55')
      ) AS v
  LOOP
    SELECT pg_catalog.md5(p.prosrc) INTO v_md5 FROM pg_catalog.pg_proc p
     WHERE p.oid = pg_catalog.to_regprocedure(v_attendu.f);
    IF v_md5 IS DISTINCT FROM v_attendu.apres THEN
      RAISE EXCEPTION 'H23 postflight : % (md5 prosrc %) n''est pas le corps de ce lot', v_attendu.f, v_md5;
    END IF;
  END LOOP;
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
              WHERE p.oid IN ('public.offres_remplacement()'::pg_catalog.regprocedure,
                              'public.prendre_remplacement(uuid,uuid)'::pg_catalog.regprocedure,
                              'public.declarer_absence_seance(uuid,uuid)'::pg_catalog.regprocedure,
                              'public.mon_groupe_detail(uuid)'::pg_catalog.regprocedure,
                              'public.push_reserver(integer)'::pg_catalog.regprocedure,
                              'private.remplacement_choisir(uuid)'::pg_catalog.regprocedure,
                              'private.remplacement_choisir_pret(uuid)'::pg_catalog.regprocedure)
                AND coalesce(pg_catalog.obj_description(p.oid, 'pg_proc'), '') ~ 'md5_functiondef=[0-9a-f]{32}'
                AND pg_catalog.strpos(pg_catalog.obj_description(p.oid, 'pg_proc'),
                      'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(p.oid))) = 0) THEN
    RAISE EXCEPTION 'H23 postflight : une empreinte F86 ne suit pas le corps installe';
  END IF;
  IF pg_catalog.has_function_privilege('anon', 'private.remplacement_proposable(uuid,uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.remplacement_proposable(uuid,uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.seance_debut_local(uuid,uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.remplacement_clore_propositions(text)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.remplacement_ordre_absence(uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.remplacant_de_la_classe(uuid,uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.mon_groupe_detail(uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.offres_remplacement()', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.prendre_remplacement(uuid,uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.declarer_absence_seance(uuid,uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.push_reserver(integer)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'public.push_reserver(integer)', 'EXECUTE') THEN
    RAISE EXCEPTION 'H23 postflight : un droit d''execution est ouvert a un client';
  END IF;
  IF NOT pg_catalog.has_function_privilege('authenticated', 'public.mon_groupe_detail(uuid)', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.offres_remplacement()', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.prendre_remplacement(uuid,uuid)', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.declarer_absence_seance(uuid,uuid)', 'EXECUTE') THEN
    RAISE EXCEPTION 'H23 postflight : un enseignant ne peut plus appeler un geste de remplacement';
  END IF;
END
$postflight$;
