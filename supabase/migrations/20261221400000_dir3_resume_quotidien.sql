-- DIR-3 RESUME QUOTIDIEN DE LA DIRECTION (19/12/2026).
-- Objectif du directeur (plan d'harmonisation du 17/12/2026, DIR-3) : "Courriels recus par la direction : 1 resume par
-- jour au plus ; l'urgent arrive en push." Compte rendu : docs/current/HARMONISATION-2026-12-17/DIR3-RESUME-QUOTIDIEN.md.
--
-- Decisions du pilote du 19/12/2026 (regle 8 du CLAUDE.md), appliquees ici :
--   - Chaque personne de la direction (role admin, compte actif, acces valide) recoit au plus un courriel automatique non
--     urgent par jour : son resume, et seulement s'il s'est passe quelque chose depuis le precedent ; sinon rien.
--   - A son heure locale (fuseau de son foyer, sinon de son profil d'enseignant, sinon l'heure de l'academie,
--     private.fuseau_academie(), La Mecque par defaut). L'heure se lit dans le reglage courriels.resume_direction.heure
--     (cree ici a 7) ; le nombre de lignes avant "Lire la suite" dans courriels.resume_direction.lignes (cree a 5).
--   - Contenu : les faits des dernieres 24 h tels que la cloche de la direction les a recus, groupes par sorte, une ligne
--     chacun (un nombre et un lien vers la page ou la direction agit). Jamais un montant, jamais un nom : des nombres et
--     des liens. Les six evenements qui ne partent jamais par courriel (signalements, contacts masques, fuites, messages
--     ecrits par une personne : COURRIELS-COMPLETS, 11/12/2026) et les avis qui sont deja un resume ou un essai
--     (creneaux_resume_matin, push_essai) n'y entrent pas.
--   - Le resume n'agit jamais (regle 3) : il ne marque rien comme lu, il ne fait aucun geste.
--   - L'urgent reste en push et dans la cloche ; le repli H15 (courriel quand le push ne marche pas) ne change pas.
--
-- Ce qui change, et rien d'autre :
--   1. Deux reglages et leur garde (courriels.resume_direction.heure de 0 a 23, courriels.resume_direction.lignes de 1
--      a 20). Le modele direction_resume_quotidien peut etre coupe par le reglage existant courriels.modeles_jamais.
--   2. private.dir3_resume_fuseau, private.dir3_resume_sortes, private.dir3_resume_passer : le passage horaire qui enfile
--      le resume de chaque personne dont c'est l'heure, une fois par personne et par jour local (cle d'idempotence
--      "dir3-resume:<personne>:<jour local>"), par la porte unique public.courriel_enfiler (categorie compte,
--      essentielle : jamais de lien de desinscription sur un courriel de travail ; origine auto).
--   3. public.courriel_enfiler (corps de la production du 18/12, md5 de prosrc 4a9c5defff9d2c589d02f05994e9fb0c, relu
--      le 19/12 en production, recopie a l'identique hors le seul bloc DIR-3). Conflit avec la limite H3 "un courriel
--      automatique par 24 h" : tranche dans le sens "jamais deux courriels non urgents par jour". Une personne de la
--      direction (role admin) ne recoit plus AUCUN courriel automatique d'information par fait (categories classes,
--      recrutement, inscription, nouvelles) : le fait reste dans sa cloche et son push, puis entre dans le resume.
--      Inchanges : les categories compte, facturation et direction (securite, argent, message ecrit par une personne),
--      les rappels d'entretien (entretien_*, a l'heure pres), le repli H15, et la limite H3 d'un courriel automatique par
--      24 h pour le controle et la comptabilite (qui ne recoivent pas le resume).
--   4. Une tache planifiee nouvelle, direction-resume-quotidien, a la minute 3 de chaque heure (si pg_cron est la).
--      Aucune tache existante n'est remplacee ni retiree.
-- public.courriel_depuis_notification, private.courriel_repli_sans_push, le push et les notifications ne sont pas
-- touches.
--
-- Mots d'effacement : aucun. Deux INSERT dans une table de reglage (public.app_config, ON CONFLICT
-- DO NOTHING) ; aucune donnee de personne.
-- Sans BEGIN ni COMMIT de premier niveau. Rejouable.

-- ---------------------------------------------------------------------------------------------------------------------
-- 0. Preflight : ce que le lot lit existe ; la porte des courriels est celle de la production du 19/12 (md5 de prosrc),
--    ou deja celle de ce lot.
-- ---------------------------------------------------------------------------------------------------------------------
DO $preflight$
DECLARE
  v_md5 text;
BEGIN
  IF pg_catalog.to_regprocedure('private.courriel_repli_sans_push(text,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.app_config_liste(text)') IS NULL
     OR pg_catalog.to_regprocedure('private.courriel_refuse_vers_application(text,uuid,jsonb)') IS NULL
     OR pg_catalog.to_regprocedure('public.app_config_int(text,integer)') IS NULL
     OR pg_catalog.to_regprocedure('public.courriel_adresse_profil(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.fuseau_academie()') IS NULL
     OR pg_catalog.to_regprocedure('app_private.fuseau_connu(text)') IS NULL THEN
    RAISE EXCEPTION 'DIR-3 : H3 ou H15 n''est pas installee';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.courriel_categories c WHERE c.code = 'compte' AND c.essentielle AND c.active) THEN
    RAISE EXCEPTION 'DIR-3 : la categorie compte n''est plus essentielle et active, relire la production';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t
                  WHERE t.tgrelid = 'public.notifications'::regclass AND t.tgname = 'courriel_notification'
                    AND t.tgfoid = 'public.courriel_depuis_notification()'::regprocedure) THEN
    RAISE EXCEPTION 'DIR-3 : le pont des notifications vers les courriels n''est plus en place';
  END IF;
  SELECT pg_catalog.md5(p.prosrc) INTO v_md5 FROM pg_catalog.pg_proc p
   WHERE p.oid = pg_catalog.to_regprocedure('public.courriel_enfiler(text,text,text,uuid,jsonb,text,text,uuid)');
  IF v_md5 IS NULL OR v_md5 NOT IN ('4a9c5defff9d2c589d02f05994e9fb0c', 'ef4ca4eb9a1793c5d808ba4546fa6696') THEN
    RAISE EXCEPTION 'DIR-3 preflight : corps inattendu pour public.courriel_enfiler (md5 prosrc %), relire la production',
      v_md5;
  END IF;
END
$preflight$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 1. Les reglages (regle 1 : jamais en dur) et leur garde.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.dir3_resume_reglages_valider()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
BEGIN
  IF NEW.key = 'courriels.resume_direction.heure' THEN
    IF pg_catalog.jsonb_typeof(NEW.value) IS DISTINCT FROM 'number'
       OR (NEW.value #>> '{}') !~ '^[0-9]{1,2}$'
       OR (NEW.value #>> '{}')::integer > 23 THEN
      RAISE EXCEPTION 'resume de la direction : une heure entiere de 0 a 23 est attendue' USING ERRCODE = '22023';
    END IF;
  ELSIF NEW.key = 'courriels.resume_direction.lignes' THEN
    IF pg_catalog.jsonb_typeof(NEW.value) IS DISTINCT FROM 'number'
       OR (NEW.value #>> '{}') !~ '^[0-9]{1,2}$'
       OR (NEW.value #>> '{}')::integer NOT BETWEEN 1 AND 20 THEN
      RAISE EXCEPTION 'resume de la direction : un nombre de lignes de 1 a 20 est attendu' USING ERRCODE = '22023';
    END IF;
  END IF;
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE TRIGGER app_config_dir3_resume
  BEFORE INSERT OR UPDATE OF value ON public.app_config
  FOR EACH ROW
  WHEN (NEW.key LIKE 'courriels.resume\_direction.%')
  EXECUTE FUNCTION private.dir3_resume_reglages_valider();

INSERT INTO public.app_config (key, value) VALUES
  ('courriels.resume_direction.heure', '7'::jsonb),
  ('courriels.resume_direction.lignes', '5'::jsonb)
ON CONFLICT (key) DO NOTHING;

-- ---------------------------------------------------------------------------------------------------------------------
-- 2. L'heure locale d'une personne de la direction : son foyer, sinon son profil d'enseignant, sinon l'academie.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.dir3_resume_fuseau(p_profil uuid)
 RETURNS text
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  SELECT coalesce(
    (SELECT h.timezone FROM public.profiles p
       JOIN public.households h ON h.id = p.household_id
      WHERE p.id = p_profil AND h.deleted_at IS NULL AND app_private.fuseau_connu(h.timezone)),
    (SELECT tp.timezone_iana FROM public.teacher_profiles tp
      WHERE tp.profile_id = p_profil AND tp.deleted_at IS NULL AND app_private.fuseau_connu(tp.timezone_iana)),
    private.fuseau_academie());
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 3. Les sortes du resume : evenement de la cloche, sorte, rang d'affichage, page ou la direction agit. "compte" faux :
--    jamais dans un courriel. Un evenement absent de la liste va dans "autres" (la cloche).
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.dir3_resume_sortes()
 RETURNS TABLE (evenement text, sorte text, rang integer, page text, compte boolean)
 LANGUAGE sql
 IMMUTABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  SELECT x.evenement, x.sorte, x.rang, x.page, x.compte
    FROM (VALUES
      ('seance_reportee',                  'seances_reportees',  10, '/admin/operations/planning', true),
      ('seance_reportee_sans_date',        'seances_reportees',  10, '/admin/operations/planning', true),
      ('seance_reportee_fixee',            'seances_reportees',  10, '/admin/operations/planning', true),
      ('seance_annulee',                   'seances_annulees',   15, '/admin/operations/planning', true),
      ('remplacement_personne_en_salle',   'sans_enseignant',    20, '/admin/operations/planning', true),
      ('enseignant_sorti_salle',           'sorties_salle',      30, '/admin/operations/planning', true),
      ('titulaire_en_retard',              'retards',            40, '/admin/operations/planning', true),
      ('absence_periode',                  'absences',           50, '/admin/operations/planning', true),
      ('enseignante_absente',              'absences',           50, '/admin/operations/planning', true),
      ('remplacement_pris',                'remplacements',      60, '/admin/operations/planning', true),
      ('remplacant_arrive',                'remplacements',      60, '/admin/operations/planning', true),
      ('assiduite_classe_a_retirer',       'classes_a_confier',  70, '/admin/operations/planning', true),
      ('paiement_echoue',                  'argent',             80, '/admin/finance/paiements', true),
      ('paiement_en_retard',               'argent',             80, '/admin/finance/paiements', true),
      ('remboursement_du',                 'argent',             80, '/admin/finance/paiements', true),
      ('remboursement_demande',            'argent',             80, '/admin/finance/paiements', true),
      ('remboursement_echec',              'argent',             80, '/admin/finance/paiements', true),
      ('litige_ouvert',                    'argent',             80, '/admin/finance/paiements', true),
      ('paie_versement_manquant',          'paie',               85, '/admin/finance/paie', true),
      ('paie_contestation_deposee',        'paie',               85, '/admin/finance/paie', true),
      ('versement_coordonnees_a_valider',  'paie',               85, '/admin/finance/paie', true),
      ('admission_recue',                  'admissions',         90, '/admin/personnes/demandes', true),
      ('creneaux_nouvelles_demandes',      'demandes_creneaux', 100, '/admin/operations/demandes-creneaux', true),
      ('demande_horaire_recue',            'demandes_creneaux', 100, '/admin/operations/demandes-creneaux', true),
      ('creneau_personnalise_demande',     'demandes_creneaux', 100, '/admin/operations/demandes-creneaux', true),
      ('creneaux_demande_attend',          'demandes_creneaux', 100, '/admin/operations/demandes-creneaux', true),
      ('creneaux_reponse_famille',         'demandes_creneaux', 100, '/admin/operations/demandes-creneaux', true),
      ('creneaux_demande_annulee',         'demandes_creneaux', 100, '/admin/operations/demandes-creneaux', true),
      ('creneaux_classe_peut_ouvrir',      'demandes_creneaux', 100, '/admin/operations/demandes-creneaux', true),
      ('candidature_enseignant_a_examiner', 'candidatures',     110, '/admin/personnes/candidatures', true),
      ('piece_identite_deposee',           'pieces_identite',   120, '/admin/personnes/dossiers', true),
      ('message_candidat_recu',            'messages_candidats', 130, '/admin/operations/communications/messages', true),
      ('entretien_annule',                 'entretiens',        140, '/admin/personnes/candidatures', true),
      ('entretien_reserve',                'entretiens',        140, '/admin/personnes/candidatures', true),
      ('entretien_rappel',                 'entretiens',        140, '/admin/personnes/candidatures', true),
      ('entretien_tenu',                   'entretiens',        140, '/admin/personnes/candidatures', true),
      ('entretien_a_replanifier',          'entretiens',        140, '/admin/personnes/candidatures', true),
      ('suppression_compte_demandee',      'suppressions',      150, '/admin/personnes/suppressions', true),
      -- Jamais dans un courriel : la securite d'un enfant, un texte ecrit par une personne (COURRIELS-COMPLETS,
      -- 11/12/2026), un avis qui est deja un resume, un essai du push.
      ('signalement_eleve_recu',           NULL, NULL, NULL, false),
      ('signalement_depose',               NULL, NULL, NULL, false),
      ('contact_masque',                   NULL, NULL, NULL, false),
      ('fuite_signalee',                   NULL, NULL, NULL, false),
      ('message_academie_eleve',           NULL, NULL, NULL, false),
      ('annonce_direction',                NULL, NULL, NULL, false),
      ('creneaux_resume_matin',            NULL, NULL, NULL, false),
      ('push_essai',                       NULL, NULL, NULL, false)
    ) AS x(evenement, sorte, rang, page, compte);
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 4. Le passage horaire : le resume de chaque personne de la direction dont c'est l'heure locale.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.dir3_resume_passer(p_maintenant timestamp with time zone DEFAULT pg_catalog.now())
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_heure integer := public.app_config_int('courriels.resume_direction.heure', 7);
  v_lignes integer := public.app_config_int('courriels.resume_direction.lignes', 5);
  v_p record;
  v_fuseau text;
  v_local timestamp;
  v_jour date;
  v_cle text;
  v_dernier timestamptz;
  v_depuis timestamptz;
  v_groupes jsonb;
  v_total integer;
  v_id uuid;
  v_n integer := 0;
BEGIN
  IF v_heure IS NULL OR v_heure NOT BETWEEN 0 AND 23 THEN
    v_heure := 7;
  END IF;
  IF v_lignes IS NULL OR v_lignes NOT BETWEEN 1 AND 20 THEN
    v_lignes := 5;
  END IF;
  FOR v_p IN
    SELECT p.id
      FROM public.profiles p
     WHERE p.role = 'admin'
       AND p.account_status = 'active'
       AND p.deleted_at IS NULL
       AND (p.access_until IS NULL OR p.access_until > p_maintenant)
     ORDER BY p.id
  LOOP
    BEGIN
      v_fuseau := private.dir3_resume_fuseau(v_p.id);
      v_local := p_maintenant AT TIME ZONE v_fuseau;
      v_jour := v_local::date;
      v_cle := 'dir3-resume:' || v_p.id::text || ':' || pg_catalog.to_char(v_jour, 'YYYY-MM-DD');
      -- A l'heure dite seulement : jamais un resume qui arrive plus tard dans la journee parce qu'un fait est arrive
      -- apres l'heure (un passage manque est un resume manque ce jour-la ; la cloche garde tout).
      IF pg_catalog.date_part('hour', v_local)::integer = v_heure
         AND NOT EXISTS (SELECT 1 FROM public.courriels_sortants s WHERE s.cle_idempotence = v_cle) THEN
        v_dernier := NULL;
        SELECT (s.donnees ->> 'jusqua')::timestamptz INTO v_dernier
          FROM public.courriels_sortants s
         WHERE s.destinataire_profil = v_p.id
           AND s.modele = 'direction_resume_quotidien'
           AND s.donnees ? 'jusqua'
         ORDER BY s.donnees ->> 'jusqua' DESC
         LIMIT 1;
        -- La fenetre part du resume precedent s'il date de moins de 48 h (aucun fait compte deux fois, aucun trou
        -- quand l'heure du reglage change), sinon des dernieres 24 h.
        v_depuis := CASE WHEN v_dernier > p_maintenant - interval '48 hours' AND v_dernier < p_maintenant
                         THEN v_dernier ELSE p_maintenant - interval '24 hours' END;
        SELECT pg_catalog.jsonb_agg(
                 pg_catalog.jsonb_build_object('sorte', g.sorte, 'nombre', g.nombre, 'lien', g.lien)
                 ORDER BY g.rang, g.sorte),
               coalesce(pg_catalog.sum(g.nombre), 0)::integer
          INTO v_groupes, v_total
          FROM (SELECT coalesce(m.sorte, 'autres') AS sorte,
                       coalesce(m.rang, 999) AS rang,
                       pg_catalog.count(*)::integer AS nombre,
                       -- Un seul lieu pour tout le groupe (une seule conversation, un seul dossier) : on y va ; sinon la
                       -- page de la sorte.
                       CASE WHEN pg_catalog.count(DISTINCT n.destination) = 1 THEN pg_catalog.min(n.destination)
                            ELSE coalesce(m.page, '/admin/notifications') END AS lien
                  FROM public.notifications n
                  LEFT JOIN private.dir3_resume_sortes() m ON m.evenement = n.evenement
                 WHERE n.destinataire = v_p.id
                   AND n.cree_le > v_depuis
                   AND n.cree_le <= p_maintenant
                   AND coalesce(m.compte, true)
                 GROUP BY 1, 2, m.page) g;
        IF v_total > 0 THEN
          v_id := public.courriel_enfiler(
            'compte', 'direction_resume_quotidien', public.courriel_adresse_profil(v_p.id), v_p.id,
            pg_catalog.jsonb_build_object(
              'groupes', v_groupes,
              'total', v_total,
              'lignes_max', v_lignes,
              'depuis', pg_catalog.to_char(v_depuis AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"'),
              'jusqua', pg_catalog.to_char(p_maintenant AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"'),
              'jour', pg_catalog.to_char(v_jour, 'YYYY-MM-DD'),
              'destination', '/admin/notifications'),
            v_cle, 'auto');
          IF v_id IS NOT NULL THEN
            v_n := v_n + 1;
          END IF;
        END IF;
      END IF;
    EXCEPTION WHEN OTHERS THEN
      -- Une personne en echec n'empeche jamais le resume des autres.
      RAISE WARNING 'DIR-3 : resume non enfile pour %, %', v_p.id, SQLSTATE;
    END;
  END LOOP;
  RETURN v_n;
END;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 5. La porte des courriels : la direction ne recoit plus de courriel automatique d'information par fait.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.courriel_enfiler(p_categorie text, p_modele text, p_adresse text, p_profil uuid, p_donnees jsonb, p_cle text, p_origine text DEFAULT 'auto'::text, p_auteur uuid DEFAULT NULL::uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_adresse text := pg_catalog.lower(pg_catalog.btrim(p_adresse));
  v_cat public.courriel_categories%ROWTYPE;
  v_donnees jsonb := coalesce(p_donnees, '{}'::jsonb);
  v_jeton text;
  v_prenom text;
  v_id uuid;
  v_role text;
  -- H15 (18/12/2026).
  v_repli boolean;
  v_existant uuid;
  v_session text;
  v_cycle text;
BEGIN
  -- H15 (18/12/2026) : une alerte de remplacement ou un incident de seance, pour une personne dont le push ne marche
  -- pas, part par courriel (private.courriel_repli_sans_push, reglage courriels.repli_sans_push).
  v_repli := private.courriel_repli_sans_push(p_modele, p_profil)
  -- H17 (18/12/2026) : ou la ligne du reglage qui ne vise qu'une portee ("modele:portee"), lue dans les donnees : le
  -- remplacant retenu, et lui seul parmi les destinataires de remplacement_pris, recoit "la seance vous est confiee"
  -- par courriel quand son push ne marche pas.
             OR (nullif(v_donnees ->> 'portee', '') IS NOT NULL
                 AND private.courriel_repli_sans_push(p_modele || ':' || (v_donnees ->> 'portee'), p_profil));

  -- H3 (17/12/2026) : la porte unique. Un modele "jamais de courriel" ne cree aucune ligne, d'ou qu'il vienne,
  -- sauf repli (H15). L'incident de la direction est toujours pose dans l'application.
  IF p_modele = ANY (private.app_config_liste('courriels.modeles_jamais')) THEN
    PERFORM private.courriel_refuse_vers_application(p_modele, p_profil, v_donnees);
    IF NOT v_repli THEN
      RETURN NULL;
    END IF;
  END IF;

  SELECT * INTO v_cat FROM public.courriel_categories WHERE code = p_categorie;
  IF NOT FOUND OR NOT v_cat.active OR v_adresse IS NULL OR v_adresse = '' THEN
    RETURN NULL;
  END IF;

  IF p_profil IS NOT NULL THEN
    -- Un mineur n'est jamais destinataire d'un courriel, quel que soit le modele
    -- (SUIVI-ATTENTE, 13/11/2026) : son tuteur est prevenu par la portee "foyer".
    IF private.com_est_mineur(p_profil) THEN
      RETURN NULL;
    END IF;
    -- Un compte enfant a une adresse technique : on ne lui ecrit jamais.
    IF EXISTS (SELECT 1 FROM auth.users u
                WHERE u.id = p_profil AND u.raw_app_meta_data ? 'child_of') THEN
      RETURN NULL;
    END IF;
    SELECT p.first_name, p.role::text INTO v_prenom, v_role FROM public.profiles p WHERE p.id = p_profil;
    IF v_prenom IS NOT NULL AND NOT v_donnees ? 'prenom' THEN
      v_donnees := v_donnees || pg_catalog.jsonb_build_object('prenom', v_prenom);
    END IF;
  END IF;

  -- DIR-3 (19/12/2026, decision du pilote : "jamais deux courriels non urgents par jour") : une personne de la
  -- direction (role admin) ne recoit plus aucun courriel automatique d'information par fait. Le fait reste dans sa
  -- cloche et son push, puis entre dans son resume quotidien (private.dir3_resume_passer, modele
  -- direction_resume_quotidien, categorie compte), seul courriel non urgent de sa journee. Ne sont pas vises : les
  -- categories compte, facturation et direction (securite, argent, message ecrit par une personne), les rappels
  -- d'entretien (entretien_*, a l'heure pres) et le repli H15 (l'urgent quand le push ne marche pas).
  IF p_origine = 'auto' AND v_role = 'admin' AND NOT v_repli
     AND p_categorie IN ('classes', 'recrutement', 'inscription', 'nouvelles')
     AND p_modele NOT LIKE 'entretien\_%' THEN
    RETURN NULL;
  END IF;

  -- H3, DIR-3 : le controle et la comptabilite recoivent au plus un courriel automatique par 24 h et par adresse ;
  -- l'urgent est en push. Memes exceptions que ci-dessus.
  IF p_origine = 'auto' AND v_role IN ('controller', 'accountant') AND NOT v_repli
     AND p_categorie IN ('classes', 'recrutement', 'inscription', 'nouvelles')
     AND p_modele NOT LIKE 'entretien\_%'
     AND EXISTS (SELECT 1 FROM public.courriels_sortants s
                  WHERE s.destinataire_adresse = v_adresse
                    AND s.cree_le > pg_catalog.now() - interval '24 hours'
                    AND s.origine = 'auto' AND s.statut <> 'echec'
                    AND s.modele NOT LIKE 'entretien\_%'
                    AND s.categorie IN ('classes', 'recrutement', 'inscription', 'nouvelles')) THEN
    RETURN NULL;
  END IF;

  -- H3, NOT-2 : un modele d'information n'ecrit qu'un courriel par adresse et par 24 h.
  IF p_origine = 'auto' AND NOT v_repli AND p_modele = ANY (private.app_config_liste('courriels.modeles_une_par_jour'))
     AND EXISTS (SELECT 1 FROM public.courriels_sortants s
                  WHERE s.destinataire_adresse = v_adresse
                    AND s.cree_le > pg_catalog.now() - interval '24 hours'
                    AND s.statut <> 'echec'
                    AND s.modele = ANY (private.app_config_liste('courriels.modeles_une_par_jour'))) THEN
    RETURN NULL;
  END IF;

  -- H15 : un courriel de repli par personne et par alerte (meme modele, meme seance, meme cycle) ; quand la meme alerte
  -- arrive par un second chemin (la notification, puis l'appel direct qui porte la classe), elle complete la ligne en
  -- attente. Au plus notifications.seuil_diffusion courriels de repli par alerte (arbitrage du 17/12 : une diffusion a
  -- plus de 50 personnes n'envoie jamais un courriel par personne).
  IF v_repli THEN
    v_session := v_donnees ->> 'session_id';
    v_cycle := v_donnees ->> 'cycle';
    SELECT s.id INTO v_existant
      FROM public.courriels_sortants s
     WHERE s.destinataire_profil = p_profil AND s.modele = p_modele AND s.donnees ? 'repli'
       AND s.cree_le > pg_catalog.now() - interval '24 hours'
       AND (s.donnees ->> 'session_id') IS NOT DISTINCT FROM v_session
       AND (s.donnees ->> 'cycle') IS NOT DISTINCT FROM v_cycle
     ORDER BY s.cree_le DESC
     LIMIT 1;
    IF v_existant IS NOT NULL THEN
      UPDATE public.courriels_sortants s
         SET donnees = s.donnees || v_donnees
       WHERE s.id = v_existant AND s.statut = 'en_attente';
      RETURN v_existant;
    END IF;
    IF (SELECT pg_catalog.count(*) FROM public.courriels_sortants s
         WHERE s.modele = p_modele AND s.donnees ? 'repli'
           AND s.cree_le > pg_catalog.now() - interval '24 hours'
           AND (s.donnees ->> 'session_id') IS NOT DISTINCT FROM v_session
           AND (s.donnees ->> 'cycle') IS NOT DISTINCT FROM v_cycle)
       >= public.app_config_int('notifications.seuil_diffusion', 50) THEN
      RETURN NULL;
    END IF;
    v_donnees := v_donnees || pg_catalog.jsonb_build_object('repli', true);
  END IF;

  IF NOT v_cat.essentielle THEN
    IF EXISTS (SELECT 1 FROM public.courriel_desinscriptions d
                WHERE d.adresse = v_adresse AND d.categorie = p_categorie) THEN
      RETURN NULL;
    END IF;
    v_jeton := pg_catalog.translate(
                 pg_catalog.encode(extensions.gen_random_bytes(24), 'base64'), '+/=', '-_');
    INSERT INTO public.courriel_jetons_desinscription (empreinte, adresse, categorie)
    VALUES (extensions.digest(v_jeton, 'sha256'), v_adresse, p_categorie);
    v_donnees := v_donnees || pg_catalog.jsonb_build_object('jeton_desinscription', v_jeton);
  END IF;

  INSERT INTO public.courriels_sortants
    (categorie, modele, destinataire_adresse, destinataire_profil, donnees, origine, cree_par, cle_idempotence)
  VALUES (p_categorie, p_modele, v_adresse, p_profil, v_donnees, p_origine, p_auteur, p_cle)
  ON CONFLICT (cle_idempotence) DO NOTHING
  RETURNING id INTO v_id;
  RETURN v_id;
END;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 6. La tache planifiee : chaque heure, a la minute 3 (aucune tache existante remplacee).
-- ---------------------------------------------------------------------------------------------------------------------
DO $planification$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_extension WHERE extname = 'pg_cron') THEN
    EXECUTE $cron$SELECT cron.schedule('direction-resume-quotidien', '3 * * * *', 'SELECT private.dir3_resume_passer()')$cron$;
  ELSE
    RAISE NOTICE 'DIR-3 : pg_cron absente, rien n''est planifie (private.dir3_resume_passer reste appelable par postgres)';
  END IF;
END
$planification$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 7. Commentaires et droits : rien pour anon ni pour authenticated ; tout depuis le serveur.
-- ---------------------------------------------------------------------------------------------------------------------
COMMENT ON FUNCTION private.dir3_resume_reglages_valider() IS
  'DIR-3 (19/12/2026) : garde des reglages courriels.resume_direction.heure (0 a 23) et courriels.resume_direction.lignes (1 a 20). Privee.';
COMMENT ON FUNCTION private.dir3_resume_fuseau(uuid) IS
  'DIR-3 (19/12/2026) : le fuseau d''une personne de la direction pour son resume quotidien : son foyer, sinon son profil d''enseignant, sinon private.fuseau_academie() (La Mecque par defaut). Privee.';
COMMENT ON FUNCTION private.dir3_resume_sortes() IS
  'DIR-3 (19/12/2026) : evenement de la cloche, sorte du resume quotidien de la direction, rang, page ou la direction agit ; compte faux : jamais dans un courriel. Un evenement absent va dans autres. Privee.';
COMMENT ON FUNCTION private.dir3_resume_passer(timestamp with time zone) IS
  'DIR-3 (19/12/2026) : passage horaire (tache direction-resume-quotidien). Pour chaque personne de la direction au compte actif dont c''est l''heure locale (reglage courriels.resume_direction.heure), enfile au plus un resume par jour local (cle dir3-resume:<personne>:<jour>) des faits de sa cloche depuis le resume precedent (24 h au plus, 48 h si l''heure a change), groupes par sorte : nombres et liens seulement. Rien quand rien. N''agit jamais (ne marque rien comme lu). Rend le nombre de resumes enfiles. Privee.';
COMMENT ON FUNCTION public.courriel_enfiler(text, text, text, uuid, jsonb, text, text, uuid) IS
  'Porte unique de la file des courriels. H3 : modeles jamais, limite NOT-2. H15/H17 : repli quand le push ne marche pas. DIR-3 (19/12/2026) : une personne de la direction ne recoit plus de courriel automatique d''information par fait (classes, recrutement, inscription, nouvelles ; hors entretien_* et repli) : son resume quotidien les reprend ; le controle et la comptabilite gardent la limite d''un par 24 h.';

ALTER FUNCTION private.dir3_resume_reglages_valider() OWNER TO postgres;
ALTER FUNCTION private.dir3_resume_fuseau(uuid) OWNER TO postgres;
ALTER FUNCTION private.dir3_resume_sortes() OWNER TO postgres;
ALTER FUNCTION private.dir3_resume_passer(timestamp with time zone) OWNER TO postgres;
ALTER FUNCTION public.courriel_enfiler(text, text, text, uuid, jsonb, text, text, uuid) OWNER TO postgres;
DO $droits$
DECLARE
  v_role text;
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY['private.dir3_resume_reglages_valider()', 'private.dir3_resume_fuseau(uuid)',
                             'private.dir3_resume_sortes()', 'private.dir3_resume_passer(timestamp with time zone)',
                             'public.courriel_enfiler(text, text, text, uuid, jsonb, text, text, uuid)'] LOOP
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC', v_f);
    FOREACH v_role IN ARRAY ARRAY['anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
      IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = v_role) THEN
        EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM %I', v_f, v_role);
      END IF;
    END LOOP;
  END LOOP;
END
$droits$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 8. Postflight.
-- ---------------------------------------------------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY['private.dir3_resume_reglages_valider()', 'private.dir3_resume_fuseau(uuid)',
                             'private.dir3_resume_sortes()', 'private.dir3_resume_passer(timestamp with time zone)',
                             'public.courriel_enfiler(text,text,text,uuid,jsonb,text,text,uuid)',
                             'public.courriel_depuis_notification()'] LOOP
    IF has_function_privilege('anon', v_f, 'EXECUTE') OR has_function_privilege('authenticated', v_f, 'EXECUTE') THEN
      RAISE EXCEPTION 'DIR-3 : % ouverte au client', v_f;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                    WHERE p.oid = pg_catalog.to_regprocedure(v_f)
                      AND p.prosecdef
                      AND p.proconfig @> ARRAY['search_path=""']) THEN
      RAISE EXCEPTION 'DIR-3 : % sans SECURITY DEFINER ou sans search_path vide', v_f;
    END IF;
  END LOOP;
  IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p
       WHERE p.oid = 'public.courriel_enfiler(text,text,text,uuid,jsonb,text,text,uuid)'::regprocedure)
     IS DISTINCT FROM 'ef4ca4eb9a1793c5d808ba4546fa6696' THEN
    RAISE EXCEPTION 'DIR-3 : la porte des courriels n''est pas celle de ce lot';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t
                  WHERE t.tgrelid = 'public.notifications'::regclass AND t.tgname = 'courriel_notification'
                    AND t.tgfoid = 'public.courriel_depuis_notification()'::regprocedure)
     OR NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t
                     WHERE t.tgrelid = 'public.app_config'::regclass AND t.tgname = 'app_config_dir3_resume'
                       AND t.tgfoid = 'private.dir3_resume_reglages_valider()'::regprocedure) THEN
    RAISE EXCEPTION 'DIR-3 : un declencheur n''appelle plus sa fonction';
  END IF;
  IF public.app_config_int('courriels.resume_direction.heure', -1) NOT BETWEEN 0 AND 23
     OR public.app_config_int('courriels.resume_direction.lignes', -1) NOT BETWEEN 1 AND 20 THEN
    RAISE EXCEPTION 'DIR-3 : reglages du resume absents';
  END IF;
  IF (SELECT pg_catalog.count(*) FROM private.dir3_resume_sortes()) <> 46
     OR EXISTS (SELECT 1 FROM private.dir3_resume_sortes() s
                 WHERE s.compte AND (s.page IS NULL OR s.page !~ '^/admin/[a-z0-9/_-]+$')) THEN
    RAISE EXCEPTION 'DIR-3 : table des sortes incomplete';
  END IF;
END
$postflight$;
