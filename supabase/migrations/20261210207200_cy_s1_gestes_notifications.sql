-- CY-S1 (3/3, 01/12/2026) : la direction TRAITE les demandes et les ENTEND, sans bruit ; la famille suit chaque etape.
-- Contrat : docs/current/GESTION-CLASSES/CYCLE-DEMANDE-CRENEAU.md, sections 1, 2, 4 et 7.
--
-- Ce que pose ce fichier :
--   1. Les destinataires de la direction : toute personne qui a la capacite classes.placer (private.cy_direction), dans
--      l'application seulement (aucun courriel : 20261210207000), adresse /admin/operations/demandes-creneaux.
--   2. Les notifications de la direction :
--        * creneaux_nouvelles_demandes : UNE notification regroupee par personne ; tant qu'elle n'est pas lue, chaque
--          demande nouvelle la met a jour (nb, derniere demande, cree_le) au lieu d'en ajouter une ;
--        * creneaux_classe_peut_ouvrir : une par creneau compatible quand le seuil d'ouverture est atteint (private.cy_seuils :
--          une seule fois tant que le creneau reste au-dessus du seuil ; rearmee quand il repasse dessous) ;
--        * creneaux_demande_attend : une par demande « a traiter » depuis plus de demandes_creneaux.alerte_heures (48 h),
--          une seule fois (tache horaire) ;
--        * creneaux_resume_matin : un resume par jour a demandes_creneaux.resume_heure (8 h, heure de Paris), s'il y a
--          quelque chose a dire (tache horaire) ;
--        * creneaux_reponse_famille (la famille accepte ou refuse une contre-proposition) et creneaux_demande_annulee (la
--          famille retire une demande deja prise en charge).
--      La demande nouvelle ne cree plus demande_horaire_recue (une par demande, vers l'ancienne page) : private.
--      push1_depuis_demande_horaire est retouchee par ancre ; les notifications demande_horaire_recue deja posees pointent
--      vers la page nouvelle (UPDATE de la seule colonne destination).
--   3. La famille, dans l'application : demande_prise_en_charge, creneau_contre_propose, places_disponibles (vitrine de
--      l'enfant) ; demande_close porte la raison ecrite de la fermeture (retouche par ancre de
--      public.tc_notification_demande_horaire_famille). Aucun courriel.
--   4. Les gestes de la direction, au style de 20261210198000 (capacite, motif, cle d'idempotence, reponse uniforme,
--      journal, catalogue) : prendre_en_charge, contre_proposer, fermer_demande, creer_classe_depuis_demandes (reprend
--      public.creer_classe et private.ge_pl_placer ; sans enseignant, la classe attend son enseignant), inviter_vitrine
--      (les demandes « aucun horaire ne convenait » d'avant la vitrine). Le geste de la famille :
--      repondre_contre_proposition.
--   5. private.cy_tache_horaire (alerte de 48 h, resume du matin), planifiee chaque heure a la minute 7 si pg_cron existe.
--
-- CE QUI EST FAUX, INCONNU OU NON PROUVE
--   * La page /admin/operations/demandes-creneaux n'existe pas encore (lot CY-E1) : installer ce fichier APRES ou AVEC
--     CY-E1, sinon les notifications de la direction ouvrent une adresse vide.
--   * Les textes des evenements nouveaux (cloche, panneau, push) sont a ecrire cote application (CY-E1, CY-E2).
--   * Le rappel du premier cours (courriel de « debut des cours ») n'a aucun emetteur dans le depot : il n'est pas cree ici.
--   * Une contre-proposition dont l'echeance passe n'est pas fermee d'office : la ligne le dit (echeance_depassee).
-- MOTS D'EFFACEMENT : 0. Sans BEGIN ni COMMIT de premier niveau. Aucun caractere non ASCII dans le code executable.

DO $preflight$
DECLARE
  v_attendu text;
BEGIN
  FOREACH v_attendu IN ARRAY ARRAY[
    'private.cy_vivantes(text,text,text,text)',
    'private.cy_base()',
    'private.cy_iso(timestamptz)',
    'private.ge_notifier_famille(uuid,text,jsonb,text,text)',
    'private.ge_notifier_personne(uuid,text,jsonb,text,text)',
    'private.ge_placement_refus(uuid,uuid)',
    'private.ge_pl_placer(uuid,uuid,text)',
    'private.ge_verrouiller(text,uuid)',
    'private.ge_foyer_de(uuid)',
    'private.ge_reponse(boolean,text,jsonb,jsonb)',
    'private.push1_clore(text[],text)',
    'private.push1_depuis_demande_horaire()',
    'public.tc_notification_demande_horaire_famille()',
    'public.creer_classe(text,jsonb,text,uuid)',
    'public.peut_decrire_apprenant(uuid)'
  ] LOOP
    IF pg_catalog.to_regprocedure(v_attendu) IS NULL THEN
      RAISE EXCEPTION 'CY-S1 gestes : % est absente (installer d''abord 20261210207100)', v_attendu;
    END IF;
  END LOOP;
  IF pg_catalog.to_regprocedure('public.prendre_en_charge(uuid,uuid,text)') IS NOT NULL THEN
    RAISE EXCEPTION 'CY-S1 gestes : deja installe';
  END IF;
END
$preflight$;

CREATE FUNCTION pg_temp.remplacer(p_def text, p_avant text, p_apres text, p_nom text)
RETURNS text
LANGUAGE plpgsql
AS $f$
DECLARE
  v_n integer := (pg_catalog.length(p_def) - pg_catalog.length(pg_catalog.replace(p_def, p_avant, '')))
                 / pg_catalog.length(p_avant);
BEGIN
  IF v_n <> 1 THEN
    RAISE EXCEPTION 'CY-S1 : ancre % trouvee % fois (une attendue)', p_nom, v_n;
  END IF;
  RETURN pg_catalog.replace(p_def, p_avant, p_apres);
END;
$f$;

-- ---------------------------------------------------------------------------
-- 1. La direction qui traite les demandes, et sa notification
-- ---------------------------------------------------------------------------
CREATE FUNCTION private.cy_direction()
RETURNS SETOF uuid
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT x.id FROM (
    SELECT p.id FROM public.profiles p
     WHERE p.role IN ('admin', 'associe') AND p.deleted_at IS NULL
    UNION
    SELECT g.profile_id FROM private.capacites_accordees g
     WHERE g.capacite = 'classes.placer' AND g.effet = 'accordee' AND g.close_le IS NULL) x
   WHERE private.ge_equipe_a_capacite(x.id, 'classes.placer')
   ORDER BY x.id;
$function$;

CREATE FUNCTION private.cy_notifier_direction(p_evenement text, p_params jsonb, p_source_id text)
RETURNS integer
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_p uuid;
  v_n integer := 0;
BEGIN
  FOR v_p IN SELECT d FROM private.cy_direction() d LOOP
    v_n := v_n + private.push1_ajouter(v_p, p_evenement,
             coalesce(p_params, '{}'::jsonb) || pg_catalog.jsonb_build_object('portee', 'direction'),
             '/admin/operations/demandes-creneaux', p_source_id);
  END LOOP;
  RETURN v_n;
END;
$function$;

-- La cle du creneau compatible d'une demande, quel que soit son etat (null sans eleve, cohorte ou fuseau lisibles).
CREATE FUNCTION private.cy_cle_demande(p_demande uuid)
RETURNS text
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT CASE WHEN private.moteur_fuseau_valide(d.fuseau_iana) IS NULL THEN NULL ELSE
    private.cy_cle(d.type_public, p.gender::text, d.langue_code, sp.cohorte,
      private.moteur_plat(private.moteur_lundis(), d.jours::integer[], d.heures_locales::integer[],
                          pg_catalog.array_fill(d.fuseau_iana, ARRAY[pg_catalog.cardinality(d.jours)]))) END
    FROM public.demandes_horaires_famille d
    JOIN public.profiles p ON p.id = d.eleve_id
    LEFT JOIN public.student_profiles sp ON sp.profile_id = d.eleve_id AND sp.deleted_at IS NULL
   WHERE d.id = p_demande;
$function$;

-- Une demande nouvelle : la notification regroupee de chaque personne de la direction est mise a jour (non lue), sinon
-- une seule est posee.
CREATE FUNCTION private.cy_nouvelle_demande(p_demande uuid)
RETURNS integer
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_p uuid;
  v_id uuid;
  v_n integer := 0;
BEGIN
  FOR v_p IN SELECT d FROM private.cy_direction() d LOOP
    PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('cy_nouvelles:' || v_p::text, 0));
    SELECT n.id INTO v_id
      FROM public.notifications n
     WHERE n.destinataire = v_p AND n.evenement = 'creneaux_nouvelles_demandes'
       AND n.lu_le IS NULL AND n.ecartee_le IS NULL
     ORDER BY n.cree_le DESC LIMIT 1;
    IF v_id IS NOT NULL THEN
      UPDATE public.notifications n
         SET params = n.params || pg_catalog.jsonb_build_object(
                        'nb', coalesce((n.params ->> 'nb')::integer, 1) + 1,
                        'derniere_id', p_demande, 'derniere_le', private.cy_iso(pg_catalog.now())),
             cree_le = pg_catalog.now()
       WHERE n.id = v_id;
      v_n := v_n + 1;
    ELSE
      v_n := v_n + private.push1_ajouter(v_p, 'creneaux_nouvelles_demandes',
               pg_catalog.jsonb_build_object('nb', 1, 'depuis', private.cy_iso(pg_catalog.now()),
                 'derniere_id', p_demande, 'derniere_le', private.cy_iso(pg_catalog.now()), 'portee', 'direction'),
               '/admin/operations/demandes-creneaux', 'cy_nouvelles:' || pg_catalog.gen_random_uuid()::text);
    END IF;
  END LOOP;
  RETURN v_n;
END;
$function$;

-- Le seuil d'ouverture du creneau d'une demande : alerte une fois quand il est atteint, rearme quand il ne l'est plus.
CREATE FUNCTION private.cy_verifier_seuil(p_demande uuid)
RETURNS integer
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_cle text := private.cy_cle_demande(p_demande);
  v_seuil integer := public.app_config_int('demandes_creneaux.seuil_ouverture', 2);
  v_d record;
  v_nb integer;
  v_actif boolean;
BEGIN
  IF v_cle IS NULL THEN
    RETURN 0;
  END IF;
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('cy_seuil:' || v_cle, 0));
  SELECT d.type_public, d.langue_code, p.gender::text AS genre, sp.cohorte, d.jours::integer[] AS jours,
         d.heures_locales::integer[] AS heures, d.fuseau_iana
    INTO v_d
    FROM public.demandes_horaires_famille d
    JOIN public.profiles p ON p.id = d.eleve_id
    LEFT JOIN public.student_profiles sp ON sp.profile_id = d.eleve_id AND sp.deleted_at IS NULL
   WHERE d.id = p_demande;
  SELECT pg_catalog.count(*)::integer INTO v_nb
    FROM private.cy_vivantes(v_d.type_public, v_d.langue_code, v_d.genre, v_d.cohorte) v WHERE v.cle = v_cle;
  SELECT s.actif INTO v_actif FROM private.cy_seuils s WHERE s.cle = v_cle;
  IF v_nb >= v_seuil THEN
    IF coalesce(v_actif, false) THEN
      UPDATE private.cy_seuils SET nb = v_nb, modifie_le = pg_catalog.now() WHERE cle = v_cle;
      RETURN 0;
    END IF;
    INSERT INTO private.cy_seuils (cle, actif, nb) VALUES (v_cle, true, v_nb)
    ON CONFLICT (cle) DO UPDATE SET actif = true, nb = excluded.nb, signale_le = pg_catalog.now(), modifie_le = pg_catalog.now();
    RETURN private.cy_notifier_direction('creneaux_classe_peut_ouvrir',
      pg_catalog.jsonb_build_object('cle', pg_catalog.md5(v_cle), 'nb', v_nb, 'seuil', v_seuil,
        'type_public', v_d.type_public, 'cote', private.of_cote(v_d.genre, v_d.type_public), 'tranche', v_d.cohorte,
        'langue', v_d.langue_code, 'creneau_paris', private.cy_creneau_paris(v_d.jours, v_d.heures, v_d.fuseau_iana)),
      'cy_ouvrir:' || pg_catalog.md5(v_cle) || ':' || pg_catalog.gen_random_uuid()::text);
  END IF;
  IF coalesce(v_actif, false) THEN
    UPDATE private.cy_seuils SET actif = false, nb = v_nb, modifie_le = pg_catalog.now() WHERE cle = v_cle;
  END IF;
  RETURN 0;
END;
$function$;

-- ---------------------------------------------------------------------------
-- 2. Les declencheurs existants, retouches par ancre
-- ---------------------------------------------------------------------------
DO $demande$
DECLARE
  v_f pg_catalog.regprocedure := 'private.push1_depuis_demande_horaire()'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  v_def := pg_temp.remplacer(v_def,
    E'      IF TG_OP = ''INSERT'' THEN\n' ||
    E'        PERFORM private.notifier_direction(''demande_horaire_recue'',\n' ||
    E'          pg_catalog.jsonb_build_object(''demande_id'', NEW.id),\n' ||
    E'          ''/admin/operations/demandes'', NULL, NEW.id::text);\n' ||
    E'      END IF;\n',
    E'      -- CY-S1 (01/12/2026) : une notification regroupee pour la direction (plus une par demande, ni l''ancienne page),\n' ||
    E'      -- et l''alerte « la classe peut ouvrir » quand le creneau atteint le seuil.\n' ||
    E'      IF TG_OP = ''INSERT'' THEN\n' ||
    E'        PERFORM private.cy_nouvelle_demande(NEW.id);\n' ||
    E'        PERFORM private.cy_verifier_seuil(NEW.id);\n' ||
    E'      END IF;\n',
    'push1:insertion');
  v_def := pg_temp.remplacer(v_def,
    E'      PERFORM private.push1_clore(ARRAY[''demande_horaire_recue''], NEW.id::text);\n',
    E'      PERFORM private.push1_clore(ARRAY[''demande_horaire_recue''], NEW.id::text);\n' ||
    E'      -- CY-S1 : le creneau repasse sous le seuil (alerte rearmee) ; la famille retire une demande deja prise en charge.\n' ||
    E'      PERFORM private.cy_verifier_seuil(NEW.id);\n' ||
    E'      IF TG_OP = ''UPDATE'' AND OLD.etat = ''envoyee'' AND NEW.etat = ''retiree'' AND OLD.prise_en_charge_le IS NOT NULL THEN\n' ||
    E'        PERFORM private.cy_notifier_direction(''creneaux_demande_annulee'',\n' ||
    E'          pg_catalog.jsonb_build_object(''demande_id'', NEW.id), ''cy_annulee:'' || NEW.id::text);\n' ||
    E'      END IF;\n',
    'push1:sortie');
  EXECUTE v_def;
END
$demande$;

DO $famille$
DECLARE
  v_f pg_catalog.regprocedure := 'public.tc_notification_demande_horaire_famille()'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  v_def := pg_temp.remplacer(v_def,
    E'           ''motif'', CASE WHEN TG_OP = ''UPDATE'' THEN NEW.motif END\n',
    E'           ''motif'', CASE WHEN TG_OP = ''UPDATE'' THEN NEW.motif END,\n' ||
    E'           ''raison'', CASE WHEN TG_OP = ''UPDATE'' THEN NEW.fermeture_raison END\n',
    'famille:raison');
  EXECUTE v_def;
END
$famille$;

-- Les notifications demande_horaire_recue deja posees ouvrent la page nouvelle (seule la colonne destination change).
UPDATE public.notifications
   SET destination = '/admin/operations/demandes-creneaux'
 WHERE evenement = 'demande_horaire_recue' AND destination = '/admin/operations/demandes';

-- ---------------------------------------------------------------------------
-- 3. Les gestes de la direction
-- ---------------------------------------------------------------------------

-- Prendre en charge (ouvrir la demande suffit). Deja prise : deja_fait, la personne et l'instant.
CREATE FUNCTION public.prendre_en_charge(p_demande uuid, p_cle uuid, p_motif text DEFAULT NULL)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_o jsonb;
  v_acteur uuid;
  v_d public.demandes_horaires_famille%ROWTYPE;
  v_foyer uuid;
BEGIN
  v_o := private.ge_ouvrir('prendre_en_charge', p_cle, pg_catalog.jsonb_build_object('demande', p_demande), p_motif, false);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  v_acteur := (v_o ->> 'acteur')::uuid;
  SELECT d.* INTO v_d FROM public.demandes_horaires_famille d WHERE d.id = p_demande;
  IF NOT FOUND THEN
    RETURN private.ge_refuser('prendre_en_charge', v_o, 'introuvable',
             pg_catalog.jsonb_build_object('cible', 'demande'), 'demande', p_demande);
  END IF;
  v_foyer := private.ge_foyer_de(v_d.eleve_id);
  PERFORM private.ge_verrouiller('foyer', coalesce(v_foyer, v_d.eleve_id));
  PERFORM private.ge_verrouiller('eleve', v_d.eleve_id);
  SELECT d.* INTO v_d FROM public.demandes_horaires_famille d WHERE d.id = p_demande FOR UPDATE;
  IF v_d.etat <> 'envoyee' THEN
    RETURN private.ge_refuser('prendre_en_charge', v_o, 'demande_deja_traitee',
             pg_catalog.jsonb_build_object('etat', v_d.etat), 'demande', p_demande);
  END IF;
  IF v_d.prise_en_charge_le IS NOT NULL THEN
    RETURN private.ge_conclure('prendre_en_charge', p_cle, v_o, 'deja_fait', '{}'::jsonb,
             pg_catalog.jsonb_build_object('demande', p_demande, 'pris_en_charge', pg_catalog.jsonb_build_object(
               'par', private.cy_personne(v_d.prise_en_charge_par), 'le', private.cy_iso(v_d.prise_en_charge_le))),
             'demande', p_demande, v_foyer, v_o ->> 'motif', '{}'::jsonb);
  END IF;
  UPDATE public.demandes_horaires_famille
     SET prise_en_charge_par = v_acteur, prise_en_charge_le = pg_catalog.now(), updated_at = pg_catalog.now()
   WHERE id = p_demande;
  PERFORM private.push1_clore(ARRAY['demande_horaire_recue'], p_demande::text);
  PERFORM private.ge_notifier_famille(v_d.eleve_id, 'demande_prise_en_charge',
    pg_catalog.jsonb_build_object('demande_id', p_demande, 'eleve_id', v_d.eleve_id), '/tuteur/demandes',
    'cy_prise:' || p_demande::text);
  RETURN private.ge_conclure('prendre_en_charge', p_cle, v_o, 'fait', '{}'::jsonb,
           pg_catalog.jsonb_build_object('demande', p_demande, 'etat', 'prise_en_charge',
             'pris_en_charge', pg_catalog.jsonb_build_object('par', private.cy_personne(v_acteur),
               'le', private.cy_iso(pg_catalog.now()))),
           'demande', p_demande, v_foyer, v_o ->> 'motif', '{}'::jsonb);
END;
$function$;

-- Contre-proposer un creneau REEL : une cellule de la vitrine qui a un enseignant et une place, ou une classe qui a de la
-- place et accepte l'eleve.
CREATE FUNCTION public.contre_proposer(p_demande uuid, p_creneau jsonb, p_motif text, p_cle uuid,
                                       p_delai_heures integer DEFAULT 72)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
SET jit = 'off'
AS $function$
DECLARE
  v_o jsonb;
  v_acteur uuid;
  v_d public.demandes_horaires_famille%ROWTYPE;
  v_foyer uuid;
  v_k integer := public.app_config_int('groupe.seances_par_semaine', 3);
  v_jours integer[];
  v_heures integer[];
  v_heure integer;
  v_fz text;
  v_classe uuid;
  v_g public.groupes%ROWTYPE;
  v_raisons text[];
  v_prop jsonb;
  v_nb jsonb;
  v_ens integer;
  v_genre text;
  v_cohorte text;
  v_niveau text;
  v_dem integer;
  v_places integer;
  v_echeance timestamptz;
BEGIN
  v_o := private.ge_ouvrir('contre_proposer', p_cle,
           pg_catalog.jsonb_build_object('demande', p_demande, 'creneau', p_creneau, 'delai', p_delai_heures), p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  v_acteur := (v_o ->> 'acteur')::uuid;
  IF p_delai_heures IS NULL OR p_delai_heures NOT BETWEEN 1 AND 336 THEN
    RETURN private.ge_refuser('contre_proposer', v_o, 'parametre_invalide',
             pg_catalog.jsonb_build_object('champ', 'p_delai_heures'), 'demande', p_demande);
  END IF;
  SELECT d.* INTO v_d FROM public.demandes_horaires_famille d WHERE d.id = p_demande;
  IF NOT FOUND THEN
    RETURN private.ge_refuser('contre_proposer', v_o, 'introuvable',
             pg_catalog.jsonb_build_object('cible', 'demande'), 'demande', p_demande);
  END IF;
  v_foyer := private.ge_foyer_de(v_d.eleve_id);
  PERFORM private.ge_verrouiller('foyer', coalesce(v_foyer, v_d.eleve_id));
  PERFORM private.ge_verrouiller('eleve', v_d.eleve_id);
  SELECT d.* INTO v_d FROM public.demandes_horaires_famille d WHERE d.id = p_demande FOR UPDATE;
  IF v_d.etat <> 'envoyee' THEN
    RETURN private.ge_refuser('contre_proposer', v_o, 'demande_deja_traitee',
             pg_catalog.jsonb_build_object('etat', v_d.etat), 'demande', p_demande);
  END IF;
  IF v_d.contre_proposition IS NOT NULL AND v_d.contre_proposition_reponse IS NULL THEN
    RETURN private.ge_refuser('contre_proposer', v_o, 'etat_incompatible',
             pg_catalog.jsonb_build_object('etat', 'contre_proposee'), 'demande', p_demande);
  END IF;
  SELECT p.gender::text, sp.cohorte, coalesce(v_d.niveau_declare, sp.niveau_declare) INTO v_genre, v_cohorte, v_niveau
    FROM public.profiles p LEFT JOIN public.student_profiles sp ON sp.profile_id = p.id AND sp.deleted_at IS NULL
   WHERE p.id = v_d.eleve_id;

  IF pg_catalog.jsonb_typeof(p_creneau) IS DISTINCT FROM 'object' THEN
    RETURN private.ge_refuser('contre_proposer', v_o, 'parametre_invalide',
             pg_catalog.jsonb_build_object('champ', 'p_creneau'), 'demande', p_demande);
  END IF;

  IF p_creneau ? 'classe' THEN
    -- Une classe existante : ouverte, du meme public et de la meme langue, avec de la place, qui accepte l'eleve.
    IF coalesce(p_creneau ->> 'classe', '') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
      RETURN private.ge_refuser('contre_proposer', v_o, 'parametre_invalide',
               pg_catalog.jsonb_build_object('champ', 'classe'), 'demande', p_demande);
    END IF;
    v_classe := (p_creneau ->> 'classe')::uuid;
    SELECT g.* INTO v_g FROM public.groupes g WHERE g.id = v_classe;
    IF NOT FOUND OR v_g.ended_at IS NOT NULL THEN
      RETURN private.ge_refuser('contre_proposer', v_o, 'introuvable',
               pg_catalog.jsonb_build_object('cible', 'classe'), 'demande', p_demande);
    END IF;
    IF v_g.type_public <> v_d.type_public OR coalesce(v_g.langue_code, v_d.langue_code) <> v_d.langue_code THEN
      RETURN private.ge_refuser('contre_proposer', v_o, 'classe_incompatible',
               pg_catalog.jsonb_build_object('classe', v_classe), 'demande', p_demande);
    END IF;
    IF (SELECT pg_catalog.count(*) FROM public.groupe_membres m WHERE m.groupe_id = v_classe AND m.left_at IS NULL) >= v_g.seuil_max THEN
      RETURN private.ge_refuser('contre_proposer', v_o, 'classe_complete',
               pg_catalog.jsonb_build_object('classe', v_classe), 'demande', p_demande);
    END IF;
    v_raisons := private.ge_placement_refus(v_d.eleve_id, v_classe);
    IF pg_catalog.cardinality(v_raisons) > 0 THEN
      RETURN private.ge_refuser('contre_proposer', v_o, 'placement_impossible',
               pg_catalog.jsonb_build_object('raisons', pg_catalog.to_jsonb(v_raisons)), 'demande', p_demande);
    END IF;
    SELECT pg_catalog.array_agg(c.weekday::integer ORDER BY c.weekday, c.hour_local),
           pg_catalog.array_agg(c.hour_local::integer ORDER BY c.weekday, c.hour_local)
      INTO v_jours, v_heures
      FROM (SELECT gc.weekday, gc.hour_local FROM public.groupe_creneaux gc WHERE gc.groupe_id = v_classe
            UNION SELECT v_g.weekday, v_g.hour_local
             WHERE NOT EXISTS (SELECT 1 FROM public.groupe_creneaux gc WHERE gc.groupe_id = v_classe)) c;
    v_prop := pg_catalog.jsonb_build_object('sorte', 'classe', 'classe', v_classe,
                'jours', pg_catalog.to_jsonb(v_jours), 'heures_locales', pg_catalog.to_jsonb(v_heures), 'fuseau', v_g.timezone_iana);
  ELSE
    -- Une cellule : v_k jours distincts, une heure, un fuseau ; un enseignant au moins et une place au moins.
    IF pg_catalog.jsonb_typeof(p_creneau -> 'jours') IS DISTINCT FROM 'array'
       OR EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements_text(p_creneau -> 'jours') j WHERE j !~ '^[1-7]$')
       OR coalesce(p_creneau ->> 'heure', '') !~ '^[0-9]{1,2}$' OR (p_creneau ->> 'heure')::integer > 23 THEN
      RETURN private.ge_refuser('contre_proposer', v_o, 'creneaux_invalides',
               pg_catalog.jsonb_build_object('champ', 'p_creneau'), 'demande', p_demande);
    END IF;
    SELECT pg_catalog.array_agg(DISTINCT j::integer ORDER BY j::integer) INTO v_jours
      FROM pg_catalog.jsonb_array_elements_text(p_creneau -> 'jours') j;
    v_heure := (p_creneau ->> 'heure')::integer;
    v_fz := coalesce(private.moteur_fuseau_valide(p_creneau ->> 'fuseau'), v_d.fuseau_iana);
    IF pg_catalog.cardinality(v_jours) <> v_k
       OR pg_catalog.cardinality(v_jours) <> pg_catalog.jsonb_array_length(p_creneau -> 'jours')
       OR (p_creneau ? 'fuseau' AND private.moteur_fuseau_valide(p_creneau ->> 'fuseau') IS NULL) THEN
      RETURN private.ge_refuser('contre_proposer', v_o, 'creneaux_invalides',
               pg_catalog.jsonb_build_object('champ', 'p_creneau', 'jours_attendus', v_k), 'demande', p_demande);
    END IF;
    IF v_fz = v_d.fuseau_iana AND v_jours = v_d.jours::integer[]
       AND pg_catalog.array_fill(v_heure, ARRAY[v_k]) = v_d.heures_locales::integer[] THEN
      RETURN private.ge_refuser('contre_proposer', v_o, 'creneau_identique', '{}'::jsonb, 'demande', p_demande);
    END IF;
    v_nb := private.of_nombres_cartes(v_d.eleve_id, pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object(
              'jeton', 'cy', 'langue', v_d.langue_code, 'groupe', NULL,
              'creneaux', (SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('jour', j, 'heure', v_heure,
                             'duree', app_private.duree_seance_minutes(NULL, v_d.type_public), 'fuseau', v_fz))
                             FROM pg_catalog.unnest(v_jours) j))));
    v_ens := coalesce((v_nb -> 'cy' ->> 'nb_enseignants')::integer, 0);
    IF v_ens < 1 THEN
      RETURN private.ge_refuser('contre_proposer', v_o, 'aucun_enseignant', '{}'::jsonb, 'demande', p_demande);
    END IF;
    SELECT coalesce(pg_catalog.sum(x.n), 0)::integer INTO v_dem
      FROM private.cy_demandes_par_jeton(v_d.type_public, v_d.langue_code, v_genre, v_cohorte, v_d.eleve_id) x
     WHERE x.jeton = pg_catalog.md5(v_d.type_public || '|' || v_d.langue_code || '|' || private.moteur_signature(
             private.moteur_plat(private.moteur_lundis(), v_jours, pg_catalog.array_fill(v_heure, ARRAY[v_k]),
                                 pg_catalog.array_fill(v_fz, ARRAY[v_k]))));
    v_places := v_ens * private.cy_taille(v_d.type_public, v_niveau) - v_dem;
    IF v_places < 1 THEN
      RETURN private.ge_refuser('contre_proposer', v_o, 'creneau_complet',
               pg_catalog.jsonb_build_object('enseignants', v_ens, 'demandes', v_dem), 'demande', p_demande);
    END IF;
    v_prop := pg_catalog.jsonb_build_object('sorte', 'cellule', 'jours', pg_catalog.to_jsonb(v_jours),
                'heures_locales', pg_catalog.to_jsonb(pg_catalog.array_fill(v_heure, ARRAY[v_k])), 'fuseau', v_fz,
                'enseignants', v_ens, 'places_restantes', v_places);
  END IF;

  v_echeance := pg_catalog.now() + pg_catalog.make_interval(hours => p_delai_heures);
  UPDATE public.demandes_horaires_famille
     SET contre_proposition = v_prop,
         contre_proposee_le = pg_catalog.now(),
         contre_proposition_echeance = v_echeance,
         contre_proposition_reponse = NULL,
         contre_proposition_repondue_le = NULL,
         prise_en_charge_par = coalesce(prise_en_charge_par, v_acteur),
         prise_en_charge_le = coalesce(prise_en_charge_le, pg_catalog.now()),
         updated_at = pg_catalog.now()
   WHERE id = p_demande;
  PERFORM private.push1_clore(ARRAY['demande_horaire_recue'], p_demande::text);
  PERFORM private.ge_notifier_famille(v_d.eleve_id, 'creneau_contre_propose',
    pg_catalog.jsonb_build_object('demande_id', p_demande, 'eleve_id', v_d.eleve_id,
      'echeance', private.cy_iso(v_echeance), 'creneau', v_prop - 'enseignants' - 'places_restantes'),
    '/tuteur/demandes', 'cy_cp:' || p_demande::text || ':' || pg_catalog.gen_random_uuid()::text);
  RETURN private.ge_conclure('contre_proposer', p_cle, v_o, 'fait', '{}'::jsonb,
           pg_catalog.jsonb_build_object('demande', p_demande, 'etat', 'contre_proposee', 'contre_proposition', v_prop,
             'echeance', private.cy_iso(v_echeance)),
           'demande', p_demande, v_foyer, v_o ->> 'motif', pg_catalog.jsonb_build_object('contre_proposition', v_prop));
END;
$function$;

-- Fermer avec une raison ecrite (lue par la famille) : une demande de creneau (etat refusee, jamais effacee) ou une
-- demande « aucun horaire ne convenait » d'avant la vitrine (statut rejected).
CREATE FUNCTION public.fermer_demande(p_demande uuid, p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_o jsonb;
  v_acteur uuid;
  v_motif text;
  v_d public.demandes_horaires_famille%ROWTYPE;
  v_m public.matching_requests%ROWTYPE;
  v_foyer uuid;
BEGIN
  v_o := private.ge_ouvrir('fermer_demande', p_cle, pg_catalog.jsonb_build_object('demande', p_demande), p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  v_acteur := (v_o ->> 'acteur')::uuid;
  v_motif := v_o ->> 'motif';

  SELECT d.* INTO v_d FROM public.demandes_horaires_famille d WHERE d.id = p_demande;
  IF FOUND THEN
    v_foyer := private.ge_foyer_de(v_d.eleve_id);
    PERFORM private.ge_verrouiller('foyer', coalesce(v_foyer, v_d.eleve_id));
    PERFORM private.ge_verrouiller('eleve', v_d.eleve_id);
    SELECT d.* INTO v_d FROM public.demandes_horaires_famille d WHERE d.id = p_demande FOR UPDATE;
    IF v_d.etat <> 'envoyee' THEN
      RETURN private.ge_refuser('fermer_demande', v_o, 'demande_deja_traitee',
               pg_catalog.jsonb_build_object('etat', v_d.etat), 'demande', p_demande);
    END IF;
    -- Le code refus_direction est celui que l'application de la famille lit deja ; la raison est a cote.
    UPDATE public.demandes_horaires_famille
       SET etat = 'refusee', motif = 'refus_direction', fermeture_raison = v_motif, fermee_par = v_acteur,
           fermee_le = pg_catalog.now(), updated_at = pg_catalog.now()
     WHERE id = p_demande;
    RETURN private.ge_conclure('fermer_demande', p_cle, v_o, 'fait', '{}'::jsonb,
             pg_catalog.jsonb_build_object('demande', p_demande, 'origine', 'demande', 'etat', 'fermee'),
             'demande', p_demande, v_foyer, v_motif, pg_catalog.jsonb_build_object('origine', 'demande'));
  END IF;

  SELECT m.* INTO v_m FROM public.matching_requests m WHERE m.id = p_demande AND m.kind = 'horaire_insatisfait';
  IF NOT FOUND THEN
    RETURN private.ge_refuser('fermer_demande', v_o, 'introuvable',
             pg_catalog.jsonb_build_object('cible', 'demande'), 'demande', p_demande);
  END IF;
  v_foyer := private.ge_foyer_de(v_m.subject_profile_id);
  PERFORM private.ge_verrouiller('foyer', coalesce(v_foyer, v_m.subject_profile_id));
  PERFORM private.ge_verrouiller('eleve', v_m.subject_profile_id);
  SELECT m.* INTO v_m FROM public.matching_requests m WHERE m.id = p_demande FOR UPDATE;
  IF v_m.status <> 'pending' THEN
    RETURN private.ge_refuser('fermer_demande', v_o, 'demande_deja_traitee',
             pg_catalog.jsonb_build_object('etat', v_m.status), 'demande', p_demande);
  END IF;
  UPDATE public.matching_requests
     SET status = 'rejected', decided_by = v_acteur, decided_at = pg_catalog.now(), decision_reason = v_motif
   WHERE id = p_demande;
  PERFORM private.ge_notifier_famille(v_m.subject_profile_id, 'demande_close',
    pg_catalog.jsonb_build_object('demande_id', p_demande, 'motif', 'refus_direction', 'raison', v_motif),
    '/tuteur/demandes', 'cy_ferme:' || p_demande::text);
  RETURN private.ge_conclure('fermer_demande', p_cle, v_o, 'fait', '{}'::jsonb,
           pg_catalog.jsonb_build_object('demande', p_demande, 'origine', 'avant_vitrine', 'etat', 'fermee'),
           'demande', p_demande, v_foyer, v_motif, pg_catalog.jsonb_build_object('origine', 'avant_vitrine'));
END;
$function$;

-- Inviter une famille d'avant la vitrine a choisir une place : notification « De nouvelles places sont disponibles pour
-- <prenom> » vers la vitrine de l'enfant ; la demande ancienne est traitee (statut approved, jamais effacee).
CREATE FUNCTION public.inviter_vitrine(p_demande uuid, p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_o jsonb;
  v_acteur uuid;
  v_m public.matching_requests%ROWTYPE;
  v_foyer uuid;
  v_prenom text;
  v_n integer;
BEGIN
  v_o := private.ge_ouvrir('inviter_vitrine', p_cle, pg_catalog.jsonb_build_object('demande', p_demande), p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  v_acteur := (v_o ->> 'acteur')::uuid;
  SELECT m.* INTO v_m FROM public.matching_requests m WHERE m.id = p_demande AND m.kind = 'horaire_insatisfait';
  IF NOT FOUND THEN
    RETURN private.ge_refuser('inviter_vitrine', v_o, 'introuvable',
             pg_catalog.jsonb_build_object('cible', 'demande'), 'demande', p_demande);
  END IF;
  v_foyer := private.ge_foyer_de(v_m.subject_profile_id);
  PERFORM private.ge_verrouiller('foyer', coalesce(v_foyer, v_m.subject_profile_id));
  PERFORM private.ge_verrouiller('eleve', v_m.subject_profile_id);
  SELECT m.* INTO v_m FROM public.matching_requests m WHERE m.id = p_demande FOR UPDATE;
  IF v_m.status <> 'pending' THEN
    RETURN private.ge_refuser('inviter_vitrine', v_o, 'demande_deja_traitee',
             pg_catalog.jsonb_build_object('etat', v_m.status), 'demande', p_demande);
  END IF;
  -- La vitrine ne montre rien a un eleve deja en classe : l'inviter serait une promesse vide.
  IF EXISTS (SELECT 1 FROM public.groupe_membres gm WHERE gm.student_id = v_m.subject_profile_id AND gm.left_at IS NULL) THEN
    RETURN private.ge_refuser('inviter_vitrine', v_o, 'deja_en_classe', '{}'::jsonb, 'demande', p_demande);
  END IF;
  SELECT p.first_name INTO v_prenom FROM public.profiles p WHERE p.id = v_m.subject_profile_id;
  v_n := private.ge_notifier_famille(v_m.subject_profile_id, 'places_disponibles',
           pg_catalog.jsonb_build_object('demande_id', p_demande, 'eleve_id', v_m.subject_profile_id, 'prenom', v_prenom),
           '/tuteur/parcours/' || v_m.subject_profile_id::text, 'cy_invite:' || p_demande::text);
  IF coalesce(v_n, 0) = 0 THEN
    RETURN private.ge_refuser('inviter_vitrine', v_o, 'famille_injoignable', '{}'::jsonb, 'demande', p_demande);
  END IF;
  UPDATE public.matching_requests
     SET status = 'approved', decided_by = v_acteur, decided_at = pg_catalog.now(), decision_reason = v_o ->> 'motif'
   WHERE id = p_demande;
  RETURN private.ge_conclure('inviter_vitrine', p_cle, v_o, 'fait', '{}'::jsonb,
           pg_catalog.jsonb_build_object('demande', p_demande, 'origine', 'avant_vitrine', 'etat', 'fermee',
             'notifications', v_n),
           'demande', p_demande, v_foyer, v_o ->> 'motif',
           pg_catalog.jsonb_build_object('origine', 'avant_vitrine', 'eleve', v_m.subject_profile_id));
END;
$function$;

-- Creer la classe avec des demandes du meme creneau compatible. Avec un enseignant : public.creer_classe (origine
-- proposition), qui place les eleves. Sans enseignant : la classe attend son enseignant (etat en_attente_enseignant), les
-- eleves sont places par private.ge_pl_placer. Les demandes passent a classe_validee (puis enseignant_affecte si la
-- classe a deja son enseignant).
CREATE FUNCTION public.creer_classe_depuis_demandes(p_demandes uuid[], p_enseignant uuid, p_libelle text, p_motif text,
                                                    p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
SET jit = 'off'
AS $function$
DECLARE
  v_o jsonb;
  v_ids uuid[];
  v_v record;
  v_cle text;
  v_n integer;
  v_taille integer;
  v_niveaux text[];
  v_niveau text;
  v_eleves uuid[];
  v_foyers uuid[];
  v_x uuid;
  v_res jsonb;
  v_classe uuid;
  v_dur integer;
  v_i integer;
  v_msg text;
  v_attente boolean := p_enseignant IS NULL;
BEGIN
  SELECT coalesce(pg_catalog.array_agg(DISTINCT x ORDER BY x), ARRAY[]::uuid[]) INTO v_ids
    FROM pg_catalog.unnest(p_demandes) x WHERE x IS NOT NULL;
  v_o := private.ge_ouvrir('creer_classe_depuis_demandes', p_cle,
           pg_catalog.jsonb_build_object('demandes', pg_catalog.to_jsonb(v_ids), 'enseignant', p_enseignant,
             'libelle', nullif(pg_catalog.btrim(p_libelle), '')), p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  IF p_demandes IS NULL OR pg_catalog.cardinality(v_ids) NOT BETWEEN 1 AND 6
     OR pg_catalog.cardinality(v_ids) <> pg_catalog.cardinality(p_demandes) THEN
    RETURN private.ge_refuser('creer_classe_depuis_demandes', v_o, 'parametre_invalide',
             pg_catalog.jsonb_build_object('champ', 'p_demandes'), 'demande', NULL);
  END IF;
  -- Les eleves places ici doivent pouvoir l'etre par cette personne.
  PERFORM private.exiger_capacite('classes.placer');

  -- Verrous : foyers, puis eleves (ordre du socle), puis les demandes.
  SELECT pg_catalog.array_agg(DISTINCT coalesce(private.ge_foyer_de(d.eleve_id), d.eleve_id)),
         pg_catalog.array_agg(DISTINCT d.eleve_id)
    INTO v_foyers, v_eleves
    FROM public.demandes_horaires_famille d WHERE d.id = ANY (v_ids);
  FOREACH v_x IN ARRAY coalesce(v_foyers, ARRAY[]::uuid[]) LOOP
    PERFORM private.ge_verrouiller('foyer', v_x);
  END LOOP;
  FOREACH v_x IN ARRAY coalesce(v_eleves, ARRAY[]::uuid[]) LOOP
    PERFORM private.ge_verrouiller('eleve', v_x);
  END LOOP;
  PERFORM 1 FROM public.demandes_horaires_famille d WHERE d.id = ANY (v_ids) ORDER BY d.id FOR UPDATE;

  SELECT pg_catalog.count(*)::integer, pg_catalog.count(DISTINCT v.cle)::integer,
         pg_catalog.min(private.cy_taille(v.type_public, v.niveau)),
         pg_catalog.array_agg(DISTINCT coalesce(v.niveau, '?'))
    INTO v_n, v_i, v_taille, v_niveaux
    FROM private.cy_vivantes(NULL, NULL, NULL, NULL) v WHERE v.id = ANY (v_ids);
  IF v_n <> pg_catalog.cardinality(v_ids) THEN
    RETURN private.ge_refuser('creer_classe_depuis_demandes', v_o, 'demande_deja_traitee',
             pg_catalog.jsonb_build_object('vivantes', v_n), 'demande', v_ids[1]);
  END IF;
  IF v_i <> 1 OR EXISTS (SELECT 1 FROM private.cy_vivantes(NULL, NULL, NULL, NULL) v WHERE v.id = ANY (v_ids) AND v.cle IS NULL) THEN
    RETURN private.ge_refuser('creer_classe_depuis_demandes', v_o, 'creneaux_differents', '{}'::jsonb, 'demande', v_ids[1]);
  END IF;
  IF v_n > v_taille THEN
    RETURN private.ge_refuser('creer_classe_depuis_demandes', v_o, 'trop_de_demandes',
             pg_catalog.jsonb_build_object('taille', v_taille), 'demande', v_ids[1]);
  END IF;
  v_niveau := CASE WHEN pg_catalog.cardinality(v_niveaux) = 1 AND v_niveaux[1] <> '?' THEN v_niveaux[1] END;
  SELECT v.* INTO v_v FROM private.cy_vivantes(NULL, NULL, NULL, NULL) v WHERE v.id = ANY (v_ids)
   ORDER BY v.cree_le, v.id LIMIT 1;
  v_cle := v_v.cle;
  v_dur := app_private.duree_seance_minutes(NULL, v_v.type_public);
  SELECT pg_catalog.array_agg(DISTINCT v.eleve_id ORDER BY v.eleve_id) INTO v_eleves
    FROM private.cy_vivantes(NULL, NULL, NULL, NULL) v WHERE v.id = ANY (v_ids);

  IF NOT v_attente THEN
    v_res := public.creer_classe('proposition',
      pg_catalog.jsonb_build_object(
        'type_public', v_v.type_public,
        'genre', CASE v_v.genre WHEN 'male' THEN 'hommes' ELSE 'femmes' END,
        'langue', v_v.langue,
        'niveau', v_niveau,
        'fuseau', v_v.fuseau,
        'libelle', nullif(pg_catalog.btrim(p_libelle), ''),
        'enseignant', p_enseignant,
        'capacite', v_taille,
        'creneaux', (SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('jour', v_v.jours[i], 'heure', v_v.heures[i],
                                                                               'duree', v_dur))
                       FROM pg_catalog.generate_subscripts(v_v.jours, 1) i),
        'eleves', pg_catalog.to_jsonb(v_eleves)),
      p_motif, pg_catalog.md5(p_cle::text || ':creer_classe')::uuid);
    IF NOT coalesce((v_res ->> 'ok')::boolean, false) THEN
      RETURN private.ge_refuser('creer_classe_depuis_demandes', v_o, coalesce(v_res ->> 'code', 'creation_impossible'),
               coalesce(v_res -> 'params', '{}'::jsonb), 'demande', v_ids[1]);
    END IF;
    v_classe := (v_res -> 'donnees' -> 'classe' ->> 'id')::uuid;
  ELSE
    BEGIN
      INSERT INTO public.groupes
        (teacher_id, etat, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana, langue_code,
         genre_public, niveau)
      VALUES
        (NULL, 'en_attente_enseignant', v_v.type_public, v_taille, nullif(pg_catalog.btrim(p_libelle), ''),
         v_v.jours[1], v_v.heures[1], v_v.fuseau, v_v.langue,
         CASE v_v.genre WHEN 'male' THEN 'hommes' ELSE 'femmes' END, v_niveau)
      RETURNING id INTO v_classe;
      FOR v_i IN 1 .. pg_catalog.cardinality(v_v.jours) LOOP
        INSERT INTO public.groupe_creneaux (groupe_id, weekday, hour_local, duree_minutes)
        VALUES (v_classe, v_v.jours[v_i], v_v.heures[v_i], v_dur)
        ON CONFLICT (groupe_id, weekday, hour_local) DO NOTHING;
      END LOOP;
      PERFORM private.ge_verrouiller('classe', v_classe);
      FOREACH v_x IN ARRAY v_eleves LOOP
        v_res := private.ge_pl_placer(v_x, v_classe, p_motif);
        IF NOT (v_res ->> 'ok')::boolean THEN
          RAISE EXCEPTION 'placement refuse : %', v_res ->> 'code' USING ERRCODE = 'P0001';
        END IF;
      END LOOP;
    EXCEPTION WHEN OTHERS THEN
      IF SQLSTATE IN ('42501', '40001', '40P01', '55P03', '57014') THEN
        RAISE;
      END IF;
      GET STACKED DIAGNOSTICS v_msg = MESSAGE_TEXT;
      RETURN private.ge_refuser('creer_classe_depuis_demandes', v_o, 'creation_impossible',
               pg_catalog.jsonb_build_object('detail', pg_catalog.left(v_msg, 300), 'sqlstate', SQLSTATE),
               'demande', v_ids[1]);
    END;
  END IF;

  UPDATE public.demandes_horaires_famille
     SET etat = 'classe_validee', groupe_id = v_classe, updated_at = pg_catalog.now()
   WHERE id = ANY (v_ids) AND etat = 'envoyee';
  IF EXISTS (SELECT 1 FROM public.groupes g WHERE g.id = v_classe AND g.teacher_id IS NOT NULL AND g.etat = 'active') THEN
    UPDATE public.demandes_horaires_famille
       SET etat = 'enseignant_affecte', updated_at = pg_catalog.now()
     WHERE id = ANY (v_ids) AND etat = 'classe_validee';
  END IF;
  -- La famille (le tuteur titulaire, ou l'eleve adulte titulaire), dans l'application.
  PERFORM private.ge_notifier_personne(h.primary_guardian_id, 'classe_validee',
            pg_catalog.jsonb_build_object('groupe_id', v_classe, 'demande_id', d.id), '/tuteur/demandes',
            'cy_classe:' || d.id::text)
     FROM public.demandes_horaires_famille d
     JOIN public.profiles p ON p.id = d.eleve_id
     JOIN public.households h ON h.id = p.household_id
    WHERE d.id = ANY (v_ids) AND h.primary_guardian_id IS NOT NULL;

  RETURN private.ge_conclure('creer_classe_depuis_demandes', p_cle, v_o, 'fait', '{}'::jsonb,
           pg_catalog.jsonb_build_object('classe', private.ge_pl_classe_json(v_classe), 'demandes', pg_catalog.to_jsonb(v_ids),
             'enseignant', p_enseignant, 'attend_enseignant', v_attente, 'taille', v_taille),
           'classe', v_classe, NULL, v_o ->> 'motif',
           pg_catalog.jsonb_build_object('demandes', pg_catalog.to_jsonb(v_ids), 'enseignant', p_enseignant,
             'cle', pg_catalog.md5(v_cle)));
END;
$function$;

-- ---------------------------------------------------------------------------
-- 4. Le geste de la famille : accepter ou refuser la contre-proposition
-- ---------------------------------------------------------------------------
CREATE FUNCTION public.repondre_contre_proposition(p_demande uuid, p_accepte boolean, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_acteur uuid := auth.uid();
  v_d public.demandes_horaires_famille%ROWTYPE;
  v_emp text;
  v_i private.ge_idempotence;
  v_foyer uuid;
  v_rep text := CASE WHEN p_accepte THEN 'acceptee' ELSE 'refusee' END;
  v_cp jsonb;
  v_classe uuid;
  v_reponse jsonb;
BEGIN
  IF p_demande IS NULL OR p_accepte IS NULL OR p_cle IS NULL THEN
    RAISE EXCEPTION 'ContrePropositionParametresInvalides' USING ERRCODE = '22023';
  END IF;
  SELECT d.* INTO v_d FROM public.demandes_horaires_famille d WHERE d.id = p_demande;
  IF NOT FOUND
     OR NOT coalesce(public.app_account_valid() AND public.app_role() IN ('guardian', 'student'), false)
     OR NOT coalesce(public.peut_decrire_apprenant(v_d.eleve_id), false) THEN
    RAISE EXCEPTION 'ContrePropositionNonAutorisee' USING ERRCODE = '42501';
  END IF;

  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('ge:cle:' || v_acteur::text || ':' || p_cle::text, 0));
  v_emp := pg_catalog.md5(pg_catalog.jsonb_build_object('d', p_demande, 'a', p_accepte)::text);
  SELECT i.* INTO v_i FROM private.ge_idempotence i WHERE i.acteur_id = v_acteur AND i.cle = p_cle;
  IF FOUND THEN
    IF v_i.geste = 'repondre_contre_proposition' AND v_i.empreinte = v_emp THEN
      RETURN v_i.reponse || pg_catalog.jsonb_build_object('rejoue', true);
    END IF;
    RETURN private.ge_reponse(false, 'cle_deja_utilisee', '{}'::jsonb, '{}'::jsonb);
  END IF;

  v_foyer := private.ge_foyer_de(v_d.eleve_id);
  PERFORM private.ge_verrouiller('foyer', coalesce(v_foyer, v_d.eleve_id));
  PERFORM private.ge_verrouiller('eleve', v_d.eleve_id);
  SELECT d.* INTO v_d FROM public.demandes_horaires_famille d WHERE d.id = p_demande FOR UPDATE;

  IF v_d.etat <> 'envoyee' THEN
    RETURN private.ge_reponse(false, 'demande_deja_traitee', pg_catalog.jsonb_build_object('etat', v_d.etat), '{}'::jsonb);
  ELSIF v_d.contre_proposition IS NULL THEN
    RETURN private.ge_reponse(false, 'aucune_contre_proposition', '{}'::jsonb, '{}'::jsonb);
  ELSIF v_d.contre_proposition_reponse IS NOT NULL THEN
    RETURN private.ge_reponse(v_d.contre_proposition_reponse = v_rep,
             CASE WHEN v_d.contre_proposition_reponse = v_rep THEN 'deja_fait' ELSE 'deja_repondu' END,
             pg_catalog.jsonb_build_object('reponse', v_d.contre_proposition_reponse), '{}'::jsonb);
  ELSIF v_d.contre_proposition_echeance < pg_catalog.now() THEN
    RETURN private.ge_reponse(false, 'echeance_depassee', '{}'::jsonb, '{}'::jsonb);
  END IF;

  v_cp := v_d.contre_proposition;
  IF p_accepte THEN
    IF v_cp ->> 'sorte' = 'classe' THEN
      v_classe := (v_cp ->> 'classe')::uuid;
      IF NOT EXISTS (SELECT 1 FROM public.groupes g WHERE g.id = v_classe AND g.ended_at IS NULL
                        AND (SELECT pg_catalog.count(*) FROM public.groupe_membres m
                              WHERE m.groupe_id = g.id AND m.left_at IS NULL) < g.seuil_max) THEN
        RETURN private.ge_reponse(false, 'plus_de_place', '{}'::jsonb, '{}'::jsonb);
      END IF;
    END IF;
    UPDATE public.demandes_horaires_famille
       SET jours = ARRAY(SELECT x::smallint FROM pg_catalog.jsonb_array_elements_text(v_cp -> 'jours') x),
           heures_locales = ARRAY(SELECT x::smallint FROM pg_catalog.jsonb_array_elements_text(v_cp -> 'heures_locales') x),
           fuseau_iana = v_cp ->> 'fuseau',
           source = CASE WHEN v_classe IS NOT NULL THEN 'classe' ELSE 'personnalisee' END,
           offre_id = NULL,
           groupe_souhaite_id = v_classe,
           contre_proposition_reponse = 'acceptee',
           contre_proposition_repondue_le = pg_catalog.now(),
           updated_at = pg_catalog.now()
     WHERE id = p_demande;
  ELSE
    UPDATE public.demandes_horaires_famille
       SET contre_proposition_reponse = 'refusee', contre_proposition_repondue_le = pg_catalog.now(),
           updated_at = pg_catalog.now()
     WHERE id = p_demande;
  END IF;

  INSERT INTO private.ge_journal (geste, acteur_id, cible_type, cible_id, foyer_id, issue, code, details)
  VALUES ('repondre_contre_proposition', v_acteur, 'demande', p_demande, v_foyer, 'fait', 'fait',
          pg_catalog.jsonb_build_object('reponse', v_rep, 'contre_proposition', v_cp));
  PERFORM private.cy_notifier_direction('creneaux_reponse_famille',
    pg_catalog.jsonb_build_object('demande_id', p_demande, 'reponse', v_rep),
    'cy_rep:' || p_demande::text || ':' || pg_catalog.gen_random_uuid()::text);
  IF p_accepte THEN
    PERFORM private.cy_verifier_seuil(p_demande);
  END IF;

  v_reponse := private.ge_reponse(true, 'fait', '{}'::jsonb,
                 pg_catalog.jsonb_build_object('demande', p_demande, 'reponse', v_rep));
  INSERT INTO private.ge_idempotence (acteur_id, cle, geste, empreinte, reponse)
  VALUES (v_acteur, p_cle, 'repondre_contre_proposition', v_emp, v_reponse);
  RETURN v_reponse;
END;
$function$;

-- ---------------------------------------------------------------------------
-- 5. La tache horaire : l'alerte d'attente et le resume du matin
-- ---------------------------------------------------------------------------
CREATE FUNCTION private.cy_tache_horaire()
RETURNS integer
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
SET jit = 'off'
AS $function$
DECLARE
  v_alerte integer := public.app_config_int('demandes_creneaux.alerte_heures', 48);
  v_heure integer := public.app_config_int('demandes_creneaux.resume_heure', 8);
  v_seuil integer := public.app_config_int('demandes_creneaux.seuil_ouverture', 2);
  v_jour date := (pg_catalog.now() AT TIME ZONE 'Europe/Paris')::date;
  v_n integer := 0;
  r record;
  v_res jsonb;
BEGIN
  FOR r IN
    SELECT b.id, b.origine, b.cree_le FROM private.cy_base() b
     WHERE b.etat_cy = 'a_traiter' AND b.cree_le < pg_catalog.now() - pg_catalog.make_interval(hours => v_alerte)
       AND NOT EXISTS (SELECT 1 FROM public.notifications n
                        WHERE n.evenement = 'creneaux_demande_attend' AND n.params ->> 'source_id' = 'cy_attente:' || b.id::text)
     ORDER BY b.cree_le, b.id
  LOOP
    v_n := v_n + private.cy_notifier_direction('creneaux_demande_attend',
             pg_catalog.jsonb_build_object('demande_id', r.id, 'origine', r.origine,
               'heures', (extract(epoch FROM (pg_catalog.now() - r.cree_le)) / 3600)::integer),
             'cy_attente:' || r.id::text);
  END LOOP;

  IF extract(hour FROM (pg_catalog.now() AT TIME ZONE 'Europe/Paris'))::integer = v_heure
     AND NOT EXISTS (SELECT 1 FROM public.notifications n
                      WHERE n.evenement = 'creneaux_resume_matin' AND n.params ->> 'source_id' = 'cy_resume:' || v_jour::text) THEN
    SELECT pg_catalog.jsonb_build_object(
             'jour', v_jour,
             'nouvelles_24h', pg_catalog.count(*) FILTER (WHERE b.cree_le > pg_catalog.now() - interval '24 hours'),
             'a_traiter', pg_catalog.count(*) FILTER (WHERE b.etat_cy = 'a_traiter'),
             'prise_en_charge', pg_catalog.count(*) FILTER (WHERE b.etat_cy = 'prise_en_charge'),
             'contre_proposee', pg_catalog.count(*) FILTER (WHERE b.etat_cy = 'contre_proposee'),
             'avant_vitrine', pg_catalog.count(*) FILTER (WHERE b.origine = 'avant_vitrine' AND b.etat_cy = 'a_traiter'),
             'attente_depassee', pg_catalog.count(*) FILTER (WHERE b.etat_cy = 'a_traiter'
                                   AND b.cree_le < pg_catalog.now() - pg_catalog.make_interval(hours => v_alerte)),
             'plus_ancienne_le', private.cy_iso(pg_catalog.min(b.cree_le) FILTER (
                                   WHERE b.etat_cy IN ('a_traiter', 'prise_en_charge', 'contre_proposee'))),
             'creneaux_seuil_atteint', (SELECT pg_catalog.count(*) FROM (
                                          SELECT v.cle FROM private.cy_vivantes(NULL, NULL, NULL, NULL) v
                                           WHERE v.cle IS NOT NULL GROUP BY v.cle HAVING pg_catalog.count(*) >= v_seuil) s))
      INTO v_res
      FROM private.cy_base() b;
    IF (v_res ->> 'a_traiter')::integer + (v_res ->> 'prise_en_charge')::integer + (v_res ->> 'contre_proposee')::integer
       + (v_res ->> 'nouvelles_24h')::integer > 0 THEN
      v_n := v_n + private.cy_notifier_direction('creneaux_resume_matin', v_res, 'cy_resume:' || v_jour::text);
    END IF;
  END IF;
  RETURN v_n;
END;
$function$;

DO $planification$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_extension WHERE extname = 'pg_cron') THEN
    EXECUTE $cron$SELECT cron.schedule('cy-demandes-creneaux', '7 * * * *', 'SELECT private.cy_tache_horaire()')$cron$;
  ELSE
    RAISE NOTICE 'CY-S1 : pg_cron absente, rien n''est planifie (private.cy_tache_horaire reste appelable par postgres)';
  END IF;
END
$planification$;

-- ---------------------------------------------------------------------------
-- 6. Droits, proprietaire et commentaires
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_f pg_catalog.regprocedure;
  v_role text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'private.cy_direction()'::pg_catalog.regprocedure,
    'private.cy_notifier_direction(text,jsonb,text)'::pg_catalog.regprocedure,
    'private.cy_cle_demande(uuid)'::pg_catalog.regprocedure,
    'private.cy_nouvelle_demande(uuid)'::pg_catalog.regprocedure,
    'private.cy_verifier_seuil(uuid)'::pg_catalog.regprocedure,
    'private.cy_tache_horaire()'::pg_catalog.regprocedure
  ] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC', v_f);
    FOREACH v_role IN ARRAY ARRAY['anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
      IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
        EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM %I', v_f, v_role);
      END IF;
    END LOOP;
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v_f,
      'CY-S1: guard_type=PRIVATE_HELPER; owner=postgres; search_path=""; aucun droit pour les roles de l''API; date=2026-12-01.');
  END LOOP;

  FOREACH v_f IN ARRAY ARRAY[
    'public.prendre_en_charge(uuid,uuid,text)'::pg_catalog.regprocedure,
    'public.contre_proposer(uuid,jsonb,text,uuid,integer)'::pg_catalog.regprocedure,
    'public.fermer_demande(uuid,text,uuid)'::pg_catalog.regprocedure,
    'public.inviter_vitrine(uuid,text,uuid)'::pg_catalog.regprocedure,
    'public.creer_classe_depuis_demandes(uuid[],uuid,text,text,uuid)'::pg_catalog.regprocedure,
    'public.repondre_contre_proposition(uuid,boolean,uuid)'::pg_catalog.regprocedure
  ] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC', v_f);
    FOREACH v_role IN ARRAY ARRAY['anon', 'service_role', 'agent_ro'] LOOP
      IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
        EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM %I', v_f, v_role);
      END IF;
    END LOOP;
    EXECUTE pg_catalog.format('GRANT EXECUTE ON FUNCTION %s TO authenticated', v_f);
  END LOOP;
END
$droits$;

COMMENT ON FUNCTION public.prendre_en_charge(uuid,uuid,text) IS
  'CY-S1: guard_type=CAPACITE:classes.placer; owner=postgres; search_path=""; VOLATILE; date=2026-12-01. Prend une demande de creneau en charge ; deja prise : deja_fait.';
COMMENT ON FUNCTION public.contre_proposer(uuid,jsonb,text,uuid,integer) IS
  'CY-S1: guard_type=CAPACITE:classes.placer; owner=postgres; search_path=""; VOLATILE; date=2026-12-01. Propose a la famille un creneau reel (cellule avec enseignant et place, ou classe avec place).';
COMMENT ON FUNCTION public.fermer_demande(uuid,text,uuid) IS
  'CY-S1: guard_type=CAPACITE:classes.placer; owner=postgres; search_path=""; VOLATILE; date=2026-12-01. Ferme une demande avec une raison ecrite ; jamais effacee.';
COMMENT ON FUNCTION public.inviter_vitrine(uuid,text,uuid) IS
  'CY-S1: guard_type=CAPACITE:classes.placer; owner=postgres; search_path=""; VOLATILE; date=2026-12-01. Invite une famille d''avant la vitrine (aucun horaire ne convenait) a choisir une place.';
COMMENT ON FUNCTION public.creer_classe_depuis_demandes(uuid[],uuid,text,text,uuid) IS
  'CY-S1: guard_type=CAPACITE:classes.gerer (et classes.placer); owner=postgres; search_path=""; VOLATILE; date=2026-12-01. Cree la classe avec des demandes du meme creneau ; enseignant facultatif.';
COMMENT ON FUNCTION public.repondre_contre_proposition(uuid,boolean,uuid) IS
  'CY-S1: guard_type=FAMILLE:peut_decrire_apprenant; owner=postgres; search_path=""; VOLATILE; date=2026-12-01. La famille accepte ou refuse la contre-proposition.';

DO $postflight$
DECLARE
  v_f pg_catalog.regprocedure;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'public.prendre_en_charge(uuid,uuid,text)'::pg_catalog.regprocedure,
    'public.contre_proposer(uuid,jsonb,text,uuid,integer)'::pg_catalog.regprocedure,
    'public.fermer_demande(uuid,text,uuid)'::pg_catalog.regprocedure,
    'public.inviter_vitrine(uuid,text,uuid)'::pg_catalog.regprocedure,
    'public.creer_classe_depuis_demandes(uuid[],uuid,text,text,uuid)'::pg_catalog.regprocedure,
    'public.repondre_contre_proposition(uuid,boolean,uuid)'::pg_catalog.regprocedure
  ] LOOP
    IF pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE')
       OR (SELECT p.provolatile FROM pg_catalog.pg_proc p WHERE p.oid = v_f) <> 'v'
       OR NOT coalesce((SELECT p.proconfig @> ARRAY['search_path=""'] FROM pg_catalog.pg_proc p WHERE p.oid = v_f), false) THEN
      RAISE EXCEPTION 'CY-S1 : % mal posee (anon, VOLATILE ou search_path)', v_f;
    END IF;
  END LOOP;
  IF pg_catalog.has_function_privilege('authenticated', 'private.cy_tache_horaire()', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.cy_notifier_direction(text,jsonb,text)', 'EXECUTE') THEN
    RAISE EXCEPTION 'CY-S1 : une aide privee est executable par authenticated';
  END IF;
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.push1_depuis_demande_horaire()'::pg_catalog.regprocedure),
                       'cy_nouvelle_demande') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.tc_notification_demande_horaire_famille()'::pg_catalog.regprocedure),
                          'fermeture_raison') = 0 THEN
    RAISE EXCEPTION 'CY-S1 : une retouche par ancre n''a pas pris';
  END IF;
END
$postflight$;
