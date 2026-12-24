DO $m$ DECLARE t text := $charge$
-- L'inscription garde le choix fait pour chaque eleve.
CREATE OR REPLACE FUNCTION public.inscrire_titulaire(p_usage text, p_first_name text, p_last_name text, p_gender gender DEFAULT NULL::gender, p_timezone text DEFAULT 'Europe/Paris'::text, p_suit_des_cours boolean DEFAULT false, p_apprenants jsonb DEFAULT NULL::jsonb, p_source text DEFAULT NULL::text, p_langue text DEFAULT NULL::text, p_whatsapp text DEFAULT NULL::text)
 RETURNS profiles
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_profile public.profiles;
  v_numero text;
  v_candidature uuid;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'aucune session'; END IF;
  -- Refuse avant toute ecriture : un numero mal forme ne cree rien.
  v_numero := private.whatsapp_normaliser(p_whatsapp);
  v_profile := private.inscrire_titulaire_avant_whatsapp(
    p_usage, p_first_name, p_last_name, p_gender, p_timezone, p_suit_des_cours,
    p_apprenants, p_source, p_langue);
  -- V1-NOMS-DOUBLES : le nom et le lien de chaque enfant, tels que la famille les a donnes.
  PERFORM private.apprenants_nom_lien(v_profile.id, p_apprenants);
  -- Le choix "En classe" ou "Cours individuel", quand le questionnaire l'a demande.
  PERFORM private.apprenants_format(v_profile.id, p_apprenants);
  IF v_numero IS NOT NULL THEN
    SELECT c.id INTO v_candidature
      FROM public.candidatures c
     WHERE c.profile_id = v_profile.id AND c.type_code IN ('famille', 'eleve_adulte');
    IF v_candidature IS NOT NULL THEN
      INSERT INTO public.candidature_contacts (candidature_id, telephone)
      VALUES (v_candidature, v_numero)
      ON CONFLICT (candidature_id) DO UPDATE
        SET telephone = EXCLUDED.telephone, telephone_brut = NULL;
    END IF;
  END IF;
  RETURN v_profile;
END;
$function$;

-- Creer un cours individuel : le cours nait sans enseignant, devient individuel, puis recoit son enseignant. Ainsi le maximum
-- de classes d'un enseignant ne le refuse plus, et ses heures comptent.
CREATE FUNCTION private.ind_creer(p_enseignant uuid, p_type_public text, p_libelle text, p_fuseau text, p_creneaux jsonb,
  p_genre text, p_prix_mineur bigint, p_couleur smallint, p_langue text, p_niveau text)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_classe uuid;
BEGIN
  IF p_prix_mineur IS NULL OR p_prix_mineur NOT BETWEEN 1000 AND 100000 THEN
    RAISE EXCEPTION 'PrixInvalide' USING ERRCODE = '22023';
  END IF;
  v_classe := public.creer_classe_creneaux_admin(NULL, p_type_public, p_libelle, 1::smallint, p_fuseau, p_creneaux, p_genre,
                p_couleur);
  UPDATE public.groupes
     SET format = 'individuel', langue_code = coalesce(p_langue, langue_code), niveau = coalesce(p_niveau, niveau)
   WHERE id = v_classe;
  INSERT INTO private.prix_cours_individuel (groupe_id, effet_le, prix_mineur, pose_par)
  VALUES (v_classe, pg_catalog.date_trunc('month', pg_catalog.now())::date, p_prix_mineur, auth.uid());
  IF p_enseignant IS NOT NULL THEN
    PERFORM app_private.verifier_affectation_enseignant(v_classe, p_enseignant, false);
    BEGIN
      UPDATE public.groupes SET teacher_id = p_enseignant, etat = 'active' WHERE id = v_classe;
    EXCEPTION WHEN exclusion_violation THEN
      -- Comme creer_classe_creneaux_admin (C1) : le refus nomme le cours et l'heure du conflit.
      UPDATE public.groupes SET teacher_id = p_enseignant WHERE id = v_classe;
      PERFORM app_private.verifier_horaire_contre_seances_planifiees(v_classe);
      RAISE;
    END;
    PERFORM public.materialiser_seances_groupe(v_classe);
  END IF;
  PERFORM public.log_sensitive_access('cours_individuel_cree', 'groupes', v_classe::text,
    pg_catalog.jsonb_build_object('prix_mineur', p_prix_mineur));
  RETURN v_classe;
END;
$function$;
REVOKE ALL ON FUNCTION private.ind_creer(uuid, text, text, text, jsonb, text, bigint, smallint, text, text)
  FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.creer_cours_individuel(p_teacher_profile_id uuid, p_type_public text, p_libelle text,
  p_timezone_iana text, p_creneaux jsonb, p_genre text, p_prix_mineur bigint, p_couleur_jeton smallint DEFAULT NULL::smallint)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF NOT private.ind_direction() THEN
    RAISE EXCEPTION 'reserve a la direction' USING ERRCODE = '42501';
  END IF;
  RETURN private.ind_creer(p_teacher_profile_id, p_type_public, p_libelle, p_timezone_iana, p_creneaux, p_genre,
           p_prix_mineur, p_couleur_jeton, NULL, NULL);
END;
$function$;

-- Le choix fait a l'inscription, apprenant par apprenant (meme ordre que la liste envoyee). Une valeur inconnue est ignoree :
-- elle ne fait jamais echouer une inscription.
CREATE FUNCTION private.apprenants_format(p_profil uuid, p_apprenants jsonb)
RETURNS void
LANGUAGE sql
SECURITY DEFINER
SET search_path = ''
AS $function$
  UPDATE public.candidature_apprenants a
     SET format_souhaite = x.e ->> 'format'
    FROM pg_catalog.jsonb_array_elements(CASE WHEN pg_catalog.jsonb_typeof(p_apprenants) = 'array' THEN p_apprenants
                                              ELSE '[]'::jsonb END) WITH ORDINALITY x(e, rang),
         public.candidatures c
   WHERE c.profile_id = p_profil AND c.type_code IN ('famille', 'eleve_adulte')
     AND a.candidature_id = c.id AND a.rang = x.rang AND x.e ->> 'format' IN ('classe', 'individuel');
$function$;
REVOKE ALL ON FUNCTION private.apprenants_format(uuid, jsonb) FROM PUBLIC, anon, authenticated;

-- Changer ce choix ensuite. Il ne demande rien a la direction : il range l'ecran des creneaux.
CREATE FUNCTION public.choisir_format_cours(p_eleve_id uuid, p_format text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF NOT coalesce(public.app_account_valid() AND public.app_role() IN ('guardian', 'student'), false)
     OR p_eleve_id IS NULL OR NOT coalesce(public.peut_decrire_apprenant(p_eleve_id), false) THEN
    RAISE EXCEPTION 'FormatNonAutorise' USING ERRCODE = '42501';
  END IF;
  IF NOT coalesce(p_format IN ('classe', 'individuel'), false) THEN
    RAISE EXCEPTION 'FormatInvalide' USING ERRCODE = '22023';
  END IF;
  UPDATE public.student_profiles SET format_souhaite = p_format
   WHERE profile_id = p_eleve_id AND deleted_at IS NULL;
  IF NOT FOUND THEN
    RETURN private.ge_reponse(false, 'introuvable', '{}'::jsonb, '{}'::jsonb);
  END IF;
  RETURN private.ge_reponse(true, 'fait', '{}'::jsonb, pg_catalog.jsonb_build_object('format', p_format));
END;
$function$;
REVOKE ALL ON FUNCTION public.choisir_format_cours(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.choisir_format_cours(uuid, text) TO authenticated;

-- L'application ne propose le cours individuel que si le serveur sait le recevoir. Elle le demande ici, avant meme qu'un compte
-- existe : tant que cette migration n'est pas installee, la fonction manque et seule la classe se propose. Une fonction a part, et
-- non une cle de plus dans tarifs_publics() : le site public refuse une reponse dont les cles ne sont pas exactement les siennes.
CREATE FUNCTION public.cours_individuel_ouvert()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT private.offre_individuelle() IS NOT NULL;
$function$;
REVOKE ALL ON FUNCTION public.cours_individuel_ouvert() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.cours_individuel_ouvert() TO anon, authenticated;
COMMENT ON FUNCTION public.cours_individuel_ouvert() IS
  'CHOIX-DU-COURS (24/12/2026) : guard_type=PUBLIC_READ_WHITELIST ; owner=postgres ; search_path="" ; lecture publique voulue, un booleen sans donnee de personne.';

-- Demander un cours individuel : les jours et l'heure de la famille, la duree et le prix du reglage, ecrits sur la demande.
-- [p_lu] : ce que la famille avait sous les yeux (duree_minutes, seances_semaine, prix_mineur ; un prix null quand l'ecran n'en
-- montre aucun, la version des magasins). Si le reglage a change depuis, rien n'est ecrit : la famille relit, puis confirme.
CREATE FUNCTION public.demander_cours_individuel(p_eleve_id uuid, p_fuseau text, p_cle uuid, p_voeu jsonb, p_lu jsonb)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
SET jit = off
AS $function$
DECLARE
  v_acteur uuid := auth.uid();
  v_emp text;
  v_i private.ge_idempotence;
  v_foyer uuid;
  v_voeu jsonb;
  v_int jsonb;
  v_sujet jsonb;
  v_codes text[];
  v_code text;
  v_fz text;
  v_offre jsonb := private.offre_individuelle();
  v_seances integer := (v_offre ->> 'seancesParSemaine')::integer;
  v_duree integer := (v_offre ->> 'dureeMinutes')::integer;
  v_prix bigint;
  v_jours smallint[]; v_heures smallint[]; v_minutes smallint[];
  v_d public.demandes_horaires_famille%ROWTYPE;
  v_remplace uuid;
  v_nouveau uuid;
  v_reponse jsonb;
BEGIN
  IF NOT coalesce(public.app_account_valid() AND public.app_role() IN ('guardian', 'student'), false)
     OR p_eleve_id IS NULL OR NOT coalesce(public.peut_decrire_apprenant(p_eleve_id), false) THEN
    RAISE EXCEPTION 'VitrineNonAutorisee' USING ERRCODE = '42501';
  END IF;
  IF p_cle IS NULL OR (p_fuseau IS NOT NULL AND private.moteur_fuseau_valide(p_fuseau) IS NULL) THEN
    RAISE EXCEPTION 'VitrineParametresInvalides' USING ERRCODE = '22023';
  END IF;
  v_voeu := private.vitrine_voeu_valide(p_voeu);

  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('ge:cle:' || v_acteur::text || ':' || p_cle::text, 0));
  v_emp := pg_catalog.md5(pg_catalog.jsonb_build_object('e', p_eleve_id, 'f', p_fuseau, 'v', v_voeu, 'l', p_lu)::text);
  SELECT i.* INTO v_i FROM private.ge_idempotence i WHERE i.acteur_id = v_acteur AND i.cle = p_cle;
  IF FOUND THEN
    IF v_i.geste = 'demander_cours_individuel' AND v_i.empreinte = v_emp THEN
      RETURN v_i.reponse || pg_catalog.jsonb_build_object('rejoue', true);
    END IF;
    RETURN private.ge_reponse(false, 'cle_deja_utilisee', '{}'::jsonb, '{}'::jsonb);
  END IF;

  v_foyer := private.ge_foyer_de(p_eleve_id);
  PERFORM private.ge_verrouiller('foyer', coalesce(v_foyer, p_eleve_id));
  PERFORM private.ge_verrouiller('eleve', p_eleve_id);

  -- Les memes conditions que pour une classe, lues au meme endroit.
  v_int := private.vitrine_cartes(p_eleve_id, p_fuseau, NULL);
  v_sujet := v_int -> 'sujet';
  v_fz := coalesce(private.moteur_fuseau_valide(v_voeu ->> 'fuseau'), v_sujet ->> 'fuseau');
  SELECT coalesce(pg_catalog.array_agg(e.x ->> 'code'), '{}'::text[]) INTO v_codes
    FROM pg_catalog.jsonb_array_elements(v_int -> 'prerequis') e(x);
  v_code := CASE
    WHEN 'ELEVE_NON_OFFICIEL' = ANY (v_codes) THEN 'eleve_non_officiel'
    WHEN 'DEJA_EN_CLASSE' = ANY (v_codes) THEN 'deja_en_classe'
    WHEN 'COMPTE_NON_VALIDE' = ANY (v_codes) THEN 'compte_non_valide'
    WHEN coalesce(private.dette_famille_ouverte(v_foyer), 0) > 0 THEN 'famille_en_dette'
    WHEN 'PHOTO_ENFANT_MANQUANTE' = ANY (v_codes) THEN 'photo_manquante'
    WHEN v_fz IS NULL THEN 'fuseau_inconnu'
    WHEN v_sujet ->> 'langue' IS NULL THEN 'langue_inconnue'
    WHEN v_voeu IS NULL THEN 'creneau_manquant'
    END;
  IF v_code IS NOT NULL THEN
    RETURN private.vitrine_refuser(v_acteur, p_eleve_id, v_foyer, v_code, 'individuel');
  END IF;

  v_prix := CASE v_sujet ->> 'type_public' WHEN 'adulte' THEN (v_offre ->> 'prixAdulteMineur')::bigint
                                           ELSE (v_offre ->> 'prixEnfantMineur')::bigint END;
  -- L'offre lue doit etre celle d'aujourd'hui : jamais un prix, une duree ou un nombre de seances que la famille n'a pas vus.
  IF p_lu IS NULL OR pg_catalog.jsonb_typeof(p_lu) <> 'object'
     OR p_lu -> 'duree_minutes' IS DISTINCT FROM pg_catalog.to_jsonb(v_duree)
     OR p_lu -> 'seances_semaine' IS DISTINCT FROM pg_catalog.to_jsonb(v_seances)
     OR (coalesce(p_lu -> 'prix_mineur', 'null'::jsonb) <> 'null'::jsonb
         AND p_lu -> 'prix_mineur' IS DISTINCT FROM pg_catalog.to_jsonb(v_prix)) THEN
    RETURN private.vitrine_refuser(v_acteur, p_eleve_id, v_foyer, 'offre_changee', 'individuel');
  END IF;

  SELECT pg_catalog.array_agg(q.jour::smallint ORDER BY q.jour), pg_catalog.array_agg(q.heure::smallint ORDER BY q.jour),
         pg_catalog.array_agg(q.minute::smallint ORDER BY q.jour)
    INTO v_jours, v_heures, v_minutes
    FROM (SELECT DISTINCT ON ((x ->> 'jour')::integer) (x ->> 'jour')::integer AS jour, (x ->> 'heure')::integer AS heure,
                 coalesce((x ->> 'minute')::integer, 0) AS minute
            FROM pg_catalog.jsonb_array_elements(v_voeu -> 'creneaux') x
           ORDER BY (x ->> 'jour')::integer, (x ->> 'heure')::integer, coalesce((x ->> 'minute')::integer, 0)) q;
  IF pg_catalog.cardinality(v_jours) <> v_seances
     OR pg_catalog.jsonb_array_length(v_voeu -> 'creneaux') <> v_seances THEN
    RETURN private.vitrine_refuser(v_acteur, p_eleve_id, v_foyer, 'nombre_de_jours', 'individuel');
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.unnest(v_minutes) x WHERE x <> 0) THEN
    v_minutes := NULL;
  END IF;

  -- Une seule demande vivante par eleve, comme pour une classe.
  SELECT d.* INTO v_d FROM public.demandes_horaires_famille d
   WHERE d.eleve_id = p_eleve_id AND d.etat IN ('envoyee', 'classe_validee', 'enseignant_affecte') FOR UPDATE;
  IF FOUND THEN
    IF v_d.etat <> 'envoyee' THEN
      RETURN private.vitrine_refuser(v_acteur, p_eleve_id, v_foyer, 'demande_en_cours', 'individuel');
    END IF;
    IF v_d.format = 'individuel' AND v_d.jours = v_jours AND v_d.heures_locales = v_heures
       AND v_d.minutes_locales IS NOT DISTINCT FROM v_minutes AND v_d.fuseau_iana = v_fz THEN
      v_reponse := private.ge_reponse(true, 'deja_fait', '{}'::jsonb, pg_catalog.jsonb_build_object('demande', v_d.id));
      INSERT INTO private.ge_idempotence (acteur_id, cle, geste, empreinte, reponse)
      VALUES (v_acteur, p_cle, 'demander_cours_individuel', v_emp, v_reponse);
      RETURN v_reponse;
    END IF;
    PERFORM public.retirer_demande_horaire(p_eleve_id, 'remplacee_par_un_nouveau_choix');
    v_remplace := v_d.id;
  END IF;

  INSERT INTO public.demandes_horaires_famille
    (eleve_id, type_public, langue_code, fuseau_iana, jours, heures_locales, minutes_locales, source, format, duree_minutes,
     seances_semaine, prix_mineur)
  VALUES
    (p_eleve_id, v_sujet ->> 'type_public', v_sujet ->> 'langue', v_fz, v_jours, v_heures, v_minutes, 'personnalisee',
     'individuel', v_duree::smallint, v_seances::smallint, v_prix)
  RETURNING id INTO v_nouveau;
  UPDATE public.student_profiles
     SET format_souhaite = 'individuel',
         diagnostic_statut = CASE WHEN diagnostic_statut = 'non_requis' THEN 'a_planifier' ELSE diagnostic_statut END
   WHERE profile_id = p_eleve_id;

  INSERT INTO private.ge_journal (geste, acteur_id, cible_type, cible_id, foyer_id, issue, code, details)
  VALUES ('demander_cours_individuel', v_acteur, 'eleve', p_eleve_id, v_foyer, 'fait', 'demande_envoyee',
          pg_catalog.jsonb_build_object('demande', v_nouveau, 'remplace', v_remplace, 'duree_minutes', v_duree,
            'seances_semaine', v_seances, 'prix_mineur', v_prix));
  PERFORM public.log_sensitive_access('cours_individuel_demande', 'demandes_horaires_famille', v_nouveau::text,
            pg_catalog.jsonb_build_object('eleve_id', p_eleve_id));
  v_reponse := private.ge_reponse(true, 'demande_envoyee', '{}'::jsonb,
                 pg_catalog.jsonb_build_object('demande', v_nouveau));
  INSERT INTO private.ge_idempotence (acteur_id, cle, geste, empreinte, reponse)
  VALUES (v_acteur, p_cle, 'demander_cours_individuel', v_emp, v_reponse);
  RETURN v_reponse;
END;
$function$;
REVOKE ALL ON FUNCTION public.demander_cours_individuel(uuid, text, uuid, jsonb, jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.demander_cours_individuel(uuid, text, uuid, jsonb, jsonb) TO authenticated;

-- Ce que la famille a choisi, eleve par eleve, et sa demande individuelle vivante (en attente, ou devenue un cours). Lecture seule.
-- Ce que coute un mois a ce prix-la, avec ce que la direction a accorde a l'eleve (prix special, bourse, acces offert) ; null
-- quand elle n'a rien accorde. Le meme calcul que private.fac_mensualite, sur un prix que l'eleve n'a pas encore : le
-- scenario du choix compare les deux au centime.
CREATE FUNCTION private.fac_prix_accorde(p_profil uuid, p_mois date, p_devise text, p_tarif bigint)
RETURNS bigint
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT CASE
           WHEN b.id IS NULL THEN NULL
           WHEN b.montant_mineur IS NOT NULL
             THEN CASE WHEN b.devise = p_devise THEN least(b.montant_mineur, p_tarif) ELSE p_tarif END
           ELSE greatest(p_tarif - ((p_tarif * b.pour_mille + 500) / 1000), 0)
         END
    FROM private.fac_bourse(p_profil, p_mois) b;
$function$;
REVOKE ALL ON FUNCTION private.fac_prix_accorde(uuid, date, text, bigint) FROM PUBLIC, anon, authenticated, service_role;
$charge$; BEGIN IF pg_catalog.md5(t) <> 'acd511b65a1443c6a07eb55282037310' THEN RAISE EXCEPTION 'morceau 12 : texte abime, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('private.suivi_attente_notifier_pret(uuid)')) IS DISTINCT FROM '088f8687d646f67e37f74b1689fbb822' THEN
  RAISE EXCEPTION 'morceau 12 : le morceau 11 n''est pas installe, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('private.fac_prix_accorde(uuid,date,text,bigint)')) = 'e569d48ae3a0f6b63b2acb421ae4aae6' THEN
  RAISE EXCEPTION 'morceau 12 : deja installe, rien n''est refait'; END IF;
EXECUTE t; END $m$;
