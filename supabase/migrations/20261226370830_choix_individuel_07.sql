DO $m$ DECLARE t text := $charge$
-- Le meme geste sur la page d'une demande.
CREATE OR REPLACE FUNCTION public.demande_creneau_direction(p_demande uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
 SET jit TO 'off'
AS $function$
DECLARE
  v_masque boolean := coalesce(public.agent_identite_masquee(), false);
  v_contact boolean;
  v_dossiers boolean;
  v_seuil integer := public.app_config_int('groupe.minimum_lancement', 4);
  v_alerte integer := public.app_config_int('demandes_creneaux.alerte_heures', 48);
  v_origine text;
  v_cree_le timestamptz;
  v_prec uuid;
  v_file jsonb;
  v_ligne jsonb;
  v_eleve uuid;
  v_foyer uuid;
  v_annee smallint;
  v_photo boolean;
  v_langue_cours text;
  v_tit uuid;
  t public.profiles%ROWTYPE;
  v_fuseau text;
  v_cand uuid;
  v_courriel text;
  v_whatsapp text;
  v_d public.demandes_horaires_famille%ROWTYPE;
  v_v record;
  v_groupe jsonb := NULL;
  v_creer boolean := false;
  v_historique jsonb;
  v_gestes jsonb := '[]'::jsonb;
BEGIN
  PERFORM private.moteur_garde('classes.voir');
  IF p_demande IS NULL THEN
    RAISE EXCEPTION 'DemandeParametresInvalides' USING ERRCODE = '22023';
  END IF;
  SELECT b.origine, b.cree_le INTO v_origine, v_cree_le FROM private.cy_base() b WHERE b.id = p_demande LIMIT 1;
  IF NOT FOUND THEN
    RETURN NULL;
  END IF;
  v_contact := coalesce(private.a_capacite('eleves.voir_contact'), false);
  v_dossiers := coalesce(private.a_capacite('eleves.voir'), false);

  -- La ligne de la file, calculee par la file elle-meme : UNE ligne, lue par un curseur juste avant la demande
  -- ((cree_le, id) > (cree_le, identifiant precedent) ; rien ne tient entre les deux).
  v_prec := private.cy_uuid_precedent(p_demande);
  v_file := public.demandes_creneaux_direction('toutes',
              CASE WHEN v_prec IS NULL
                   THEN private.cy_iso(v_cree_le - interval '1 microsecond') || '|ffffffff-ffff-ffff-ffff-ffffffffffff'
                   ELSE private.cy_iso(v_cree_le) || '|' || v_prec::text END, 1);
  SELECT l INTO v_ligne FROM pg_catalog.jsonb_array_elements(v_file -> 'lignes') l WHERE l ->> 'id' = p_demande::text LIMIT 1;
  IF v_ligne IS NULL THEN
    RETURN NULL;
  END IF;

  -- L'enfant.
  v_eleve := (v_ligne -> 'eleve' ->> 'id')::uuid;
  SELECT p.household_id, sp.annee_naissance,
         private.photo_eleve_cle(sp.avatar_storage_key, p.photo_storage_key) IS NOT NULL, sp.langue_cours
    INTO v_foyer, v_annee, v_photo, v_langue_cours
    FROM public.profiles p
    LEFT JOIN public.student_profiles sp ON sp.profile_id = p.id AND sp.deleted_at IS NULL
   WHERE p.id = v_eleve;

  -- La famille : titulaire, fuseau du foyer ; les coordonnees seulement avec le droit, jamais sous masquage, tracees.
  IF v_foyer IS NOT NULL THEN
    v_tit := private.ge_titulaire_du_foyer(v_foyer);
    SELECT h.timezone INTO v_fuseau FROM public.households h WHERE h.id = v_foyer;
  END IF;
  IF v_tit IS NOT NULL THEN
    SELECT * INTO t FROM public.profiles x WHERE x.id = v_tit;
    IF v_contact AND NOT v_masque THEN
      v_courriel := public.courriel_adresse_profil(v_tit);
      SELECT c.id INTO v_cand FROM public.candidatures c
       WHERE c.type_code IN ('famille', 'eleve_adulte') AND c.profile_id = v_tit
       ORDER BY c.recue_le DESC, c.id DESC LIMIT 1;
      IF v_cand IS NOT NULL THEN
        SELECT k.telephone INTO v_whatsapp FROM public.candidature_contacts k WHERE k.candidature_id = v_cand;
      END IF;
      IF v_courriel IS NOT NULL OR v_whatsapp IS NOT NULL THEN
        PERFORM public.log_sensitive_access('demande_creneau_contact_lu', 'households', v_foyer::text,
          pg_catalog.jsonb_build_object('demande', p_demande, 'champs', pg_catalog.jsonb_build_array('courriel', 'whatsapp')));
      END IF;
    END IF;
  END IF;

  -- L'historique : l'envoi, puis les gestes faits sur la demande (journal des gestes), du plus ancien au plus recent.
  SELECT pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('geste', 'envoyee', 'le', private.cy_iso(v_cree_le),
           'par', NULL, 'parAgent', false, 'issue', 'fait', 'motif', NULL))
         || coalesce(pg_catalog.jsonb_agg(private.ge_journal_json(j.id, v_masque)
              || pg_catalog.jsonb_build_object(
                   'le', private.cy_iso(j.cree_le),
                   'creneau', CASE WHEN j.geste = 'contre_proposer'
                                   THEN (j.details -> 'contre_proposition') - 'enseignants' - 'places_restantes' END,
                   'reponse', j.details ->> 'reponse')
              ORDER BY j.cree_le, j.id), '[]'::jsonb)
    INTO v_historique
    FROM private.ge_journal j
   WHERE j.cible_type = 'demande' AND j.cible_id = p_demande AND j.issue = 'fait';

  -- Le creneau compatible et les gestes permis.
  IF v_origine = 'avant_vitrine' THEN
    v_gestes := coalesce(v_ligne -> 'gestes', '[]'::jsonb);
  ELSE
    SELECT d.* INTO v_d FROM public.demandes_horaires_famille d WHERE d.id = p_demande;
    IF v_d.etat = 'envoyee' THEN
      -- La cle de la demande sans parcourir toutes les demandes vivantes (meme calcul que private.cy_vivantes).
      SELECT private.cy_cle_demande(p_demande) AS cle, v_d.type_public, v_d.langue_code AS langue, p.gender::text AS genre,
             sp.cohorte
        INTO v_v
        FROM public.profiles p
        LEFT JOIN public.student_profiles sp ON sp.profile_id = p.id AND sp.deleted_at IS NULL
       WHERE p.id = v_d.eleve_id AND p.deleted_at IS NULL;
      IF v_v.cle IS NOT NULL THEN
        SELECT pg_catalog.jsonb_build_object(
                 'cle', pg_catalog.md5(v_v.cle),
                 'nb_demandes', pg_catalog.count(*)::integer,
                 'familles', pg_catalog.count(DISTINCT coalesce(fp.household_id, w.eleve_id))::integer,
                 'seuil', v_seuil,
                 -- Les 50 plus anciennes seulement (le nombre total est nb_demandes) : la reponse reste bornee.
                 'demandes', coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                    'id', w.id, 'cree_le', private.cy_iso(w.cree_le), 'etat', w.etat_cy,
                    'eleve', pg_catalog.jsonb_build_object('id', w.eleve_id,
                      'prenom', CASE WHEN v_masque THEN NULL ELSE fp.first_name END))
                    ORDER BY w.cree_le, w.id) FILTER (WHERE w.rang <= 50), '[]'::jsonb),
                 'demandes_tronquees', pg_catalog.count(*) > 50)
          INTO v_groupe
          FROM (SELECT x.id, x.cree_le, x.etat_cy, x.eleve_id,
                       pg_catalog.row_number() OVER (ORDER BY x.cree_le, x.id) AS rang
                  FROM private.cy_vivantes(v_v.type_public, v_v.langue, v_v.genre, v_v.cohorte) x
                 WHERE x.cle = v_v.cle) w
          LEFT JOIN public.profiles fp ON fp.id = w.eleve_id;
        v_creer := (v_groupe ->> 'nb_demandes')::integer >= v_seuil AND (v_groupe ->> 'familles')::integer >= 2;
        v_groupe := v_groupe || pg_catalog.jsonb_build_object(
                      'seuil_atteint', (v_groupe ->> 'nb_demandes')::integer >= v_seuil, 'creer_possible', v_creer);
      END IF;
      v_gestes := CASE WHEN v_d.prise_en_charge_le IS NULL THEN '["prendre_en_charge"]'::jsonb ELSE '[]'::jsonb END
                  || CASE WHEN v_d.contre_proposition IS NULL OR v_d.contre_proposition_reponse IS NOT NULL
                          THEN '["contre_proposer"]'::jsonb ELSE '[]'::jsonb END
                  || '["fermer_demande"]'::jsonb
                  || CASE WHEN v_d.source = 'classe' THEN '["placer_choix_classe"]'::jsonb ELSE '[]'::jsonb END
                  || CASE WHEN v_creer THEN '["creer_classe_depuis_demandes"]'::jsonb ELSE '[]'::jsonb END
                  || CASE WHEN v_d.format = 'individuel' THEN '["creer_cours_individuel_depuis_demande"]'::jsonb
                          ELSE '[]'::jsonb END;
    END IF;
  END IF;

  RETURN v_ligne || pg_catalog.jsonb_build_object(
    'version', 1,
    'alerte_heures', v_alerte,
    'eleve', coalesce(v_ligne -> 'eleve', '{}'::jsonb) || pg_catalog.jsonb_build_object(
       'photo', coalesce(v_photo, false),
       'annee_naissance', v_annee,
       'age', CASE WHEN v_annee IS NOT NULL
                   THEN extract(year FROM pg_catalog.now() AT TIME ZONE 'Europe/Paris')::integer - v_annee END,
       'langue_cours', v_langue_cours),
    'famille', coalesce(v_ligne -> 'famille', '{}'::jsonb) || pg_catalog.jsonb_build_object(
       'fuseau', v_fuseau,
       'titulaire', CASE WHEN v_tit IS NULL THEN NULL ELSE pg_catalog.jsonb_build_object('id', t.id,
          'prenom', CASE WHEN v_masque THEN NULL ELSE t.first_name END,
          'nom', CASE WHEN v_masque THEN NULL ELSE t.last_name END,
          'langue', t.langue_communication,
          'courriel', v_courriel, 'whatsapp', v_whatsapp) END,
       'contact_permis', v_contact AND NOT v_masque),
    'a_la_minute', v_origine = 'demande' AND NOT private.cy_minutes_nulles(v_d.minutes_locales::integer[]),
    'creneau_groupe', v_groupe,
    'historique', v_historique,
    'gestes', v_gestes,
    'liens', pg_catalog.jsonb_build_object(
       'dossier_eleve', CASE WHEN v_dossiers THEN v_eleve END,
       'dossier_famille', CASE WHEN v_dossiers THEN v_foyer END));
END;
$function$;
$charge$; BEGIN IF pg_catalog.md5(t) <> '2b0fff5d53b3452555dd2a235ecce4a2' THEN RAISE EXCEPTION 'morceau 7 : texte abime, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('public.demandes_creneaux_direction(text,text,integer)')) IS DISTINCT FROM '86173b2a0915b3f51695d31eed6be29d' THEN
  RAISE EXCEPTION 'morceau 7 : le morceau 6 n''est pas installe, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('public.demande_creneau_direction(uuid)')) = 'e0ae2053a7fe99a58a26cfad76b1df34' THEN
  RAISE EXCEPTION 'morceau 7 : deja installe, rien n''est refait'; END IF;
EXECUTE t; END $m$;
