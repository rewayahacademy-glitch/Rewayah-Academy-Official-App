-- Les contrats complets : un texte entier, rempli par le serveur, daté et signé des deux côtés, imprimable et vérifiable.
--
-- Pourquoi des tables à part, et non contract_texts : l'activation d'un enseignant et la salle d'examen exigent la
-- version courante de contract_texts et celles de contract_required_versions. Y toucher bloquerait le jour même des
-- centaines de dossiers. Ici, un texte est posé prêt ; il n'est demandé que lorsque la direction le signe pour
-- l'académie, et personne ne perd un accès s'il ne signe pas.
--
-- Ce que la personne lit est ce qu'elle signe : le serveur remplit les jetons avec les réglages du moment, rend
-- l'empreinte, et refuse une signature dont l'empreinte n'est plus la bonne. Le texte rempli est gardé tel quel : un
-- réglage qui change ensuite ne change jamais un exemplaire signé.
--
-- Rien d'une signature ne part sur la page publique de vérification : elle garde sa fonction, qui n'est pas touchée ici.
--
-- À LIRE AVANT D'INSTALLER : le mot interdit figure une fois, dans une boucle exécutée trois fois : la réécriture de
-- trois CHECK (événements et destinations des notifications, types de documents), seule exception admise.

DO $preflight$
DECLARE
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'private.documents_inscrire(text,text,uuid,uuid,timestamptz,jsonb,uuid)', 'private.documents_droit(uuid)',
    'private.documents_espaces(uuid)', 'private.documents_toujours_membre(uuid,text)', 'private.documents_fuseau()',
    'private.documents_atteste_json(public.documents_emis)', 'private.pai_politique_au(date)',
    'private.fac_politique_au(date)', 'private.fac_aujourdhui()', 'private.bf1_fuseau_comptable()',
    'private.h13_enseignants_seance(uuid)', 'private.exiger_capacite(text)', 'private.nom_est_latin(text)',
    'private.push1_ajouter(uuid,text,jsonb,text,text)', 'private.plafond_horaire(text,integer)',
    'private.ge_jour()', 'public.app_config_int(text,integer)', 'public.log_sensitive_access(text,text,text,jsonb)'] LOOP
    IF pg_catalog.to_regprocedure(v_f) IS NULL THEN
      RAISE EXCEPTION 'contrats : % manque, rien n''est installe', v_f;
    END IF;
  END LOOP;
  IF pg_catalog.to_regclass('private.contrats_modeles') IS NOT NULL THEN
    RAISE EXCEPTION 'contrats : deja installe, rien n''est refait';
  END IF;
END
$preflight$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 1. Les délais propres au contrat : des réglages, comme les autres, lus au moment de signer.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE FUNCTION private.contrat_reglages_valider()
RETURNS trigger
LANGUAGE plpgsql
SET search_path TO ''
AS $function$
DECLARE
  v_min integer;
  v_max integer;
BEGIN
  SELECT b.mini, b.maxi INTO v_min, v_max
    FROM (VALUES ('contrat.preavis_fin_jours', 1, 90), ('contrat.preavis_taux_jours', 7, 180),
                 ('contrat.preavis_prix_jours', 7, 180), ('contrat.non_sollicitation_mois', 1, 12),
                 ('contrat.reponse_jours', 7, 60), ('contrat.signature_jours', 3, 60)) b(cle, mini, maxi)
   WHERE b.cle = NEW.key;
  IF v_min IS NULL THEN
    RAISE EXCEPTION 'reglage du contrat inconnu : %', NEW.key USING ERRCODE = '22023';
  END IF;
  IF pg_catalog.jsonb_typeof(NEW.value) IS DISTINCT FROM 'number' OR (NEW.value #>> '{}') !~ '^[0-9]{1,3}$'
     OR (NEW.value #>> '{}')::integer NOT BETWEEN v_min AND v_max THEN
    RAISE EXCEPTION 'reglage % : un entier de % a % est attendu', NEW.key, v_min, v_max USING ERRCODE = '22023';
  END IF;
  RETURN NEW;
END;
$function$;
REVOKE ALL ON FUNCTION private.contrat_reglages_valider() FROM PUBLIC, anon, authenticated, service_role;
CREATE TRIGGER app_config_contrat_valide BEFORE INSERT OR UPDATE ON public.app_config
  FOR EACH ROW WHEN (NEW.key LIKE 'contrat.%') EXECUTE FUNCTION private.contrat_reglages_valider();

INSERT INTO public.app_config (key, value) VALUES
  ('contrat.preavis_fin_jours', '14'::jsonb), ('contrat.preavis_taux_jours', '30'::jsonb),
  ('contrat.preavis_prix_jours', '30'::jsonb), ('contrat.non_sollicitation_mois', '6'::jsonb),
  ('contrat.reponse_jours', '30'::jsonb), ('contrat.signature_jours', '14'::jsonb)
ON CONFLICT (key) DO NOTHING;

-- ---------------------------------------------------------------------------------------------------------------------
-- 2. Les tables.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE TABLE private.contrats_modeles (
  sorte   text        NOT NULL CHECK (sorte IN ('teacher_service_contract', 'family_service_contract', 'teacher_conduct_code',
                                                'teacher_pay_conditions', 'recording_and_control_notice')),
  version text        NOT NULL CHECK (version ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'),
  langue  text        NOT NULL CHECK (langue IN ('fr', 'en', 'ar')),
  corps   text        NOT NULL CHECK (pg_catalog.length(corps) > 0),
  points  jsonb       NOT NULL DEFAULT '[]'::jsonb CHECK (pg_catalog.jsonb_typeof(points) = 'array'),
  pose_le timestamptz NOT NULL DEFAULT pg_catalog.now(),
  PRIMARY KEY (sorte, version, langue)
);
COMMENT ON TABLE private.contrats_modeles IS
  'Le texte des contrats et de leurs annexes, avec des jetons à la place des nombres. Jamais modifié : une correction est une nouvelle version.';

CREATE TABLE private.contrats_versions (
  sorte               text        NOT NULL CHECK (sorte IN ('teacher_service_contract', 'family_service_contract')),
  version             text        NOT NULL,
  version_cadre       text,
  pose_le             timestamptz NOT NULL DEFAULT pg_catalog.now(),
  en_vigueur_le       timestamptz,
  signee_par          uuid        REFERENCES public.profiles (id),
  signataire_nom      text        CHECK (pg_catalog.length(pg_catalog.btrim(signataire_nom)) BETWEEN 3 AND 120),
  signataire_fonction text        CHECK (signataire_fonction IN ('directeur', 'fondateur_directeur', 'representant')),
  signer_avant        date,
  remplacee_le        timestamptz,
  PRIMARY KEY (sorte, version),
  CONSTRAINT contrats_versions_signature CHECK (
    pg_catalog.num_nonnulls(en_vigueur_le, signee_par, signataire_nom, signataire_fonction, signer_avant) IN (0, 5)),
  CONSTRAINT contrats_versions_cadre CHECK (sorte <> 'teacher_service_contract' OR version_cadre IS NOT NULL)
);
CREATE UNIQUE INDEX contrats_versions_une_en_vigueur ON private.contrats_versions (sorte)
  WHERE en_vigueur_le IS NOT NULL AND remplacee_le IS NULL;
COMMENT ON TABLE private.contrats_versions IS
  'Une version de contrat : prête tant que la direction ne l''a pas signée pour l''académie, en vigueur ensuite, puis remplacée.';

CREATE TABLE private.contrats_signatures (
  id                  uuid        PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  profile_id          uuid        NOT NULL REFERENCES public.profiles (id),
  sorte               text        NOT NULL,
  version             text        NOT NULL,
  langue              text        NOT NULL CHECK (langue IN ('fr', 'en', 'ar')),
  nom                 text,
  matricule           text        NOT NULL,
  parties             jsonb       NOT NULL,
  chiffres            jsonb       NOT NULL,
  textes              jsonb       NOT NULL,
  empreintes          jsonb       NOT NULL,
  accords             jsonb       NOT NULL,
  academie_nom        text        NOT NULL,
  academie_fonction   text        NOT NULL,
  academie_signe_le   timestamptz NOT NULL,
  signe_le            timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  remplacee_le        timestamptz,
  efface_le           timestamptz,
  FOREIGN KEY (sorte, version) REFERENCES private.contrats_versions (sorte, version),
  UNIQUE (profile_id, sorte, version),
  CONSTRAINT contrats_signatures_nom CHECK ((nom IS NULL) = (efface_le IS NOT NULL))
);
CREATE UNIQUE INDEX contrats_signatures_courante ON private.contrats_signatures (profile_id, sorte) WHERE remplacee_le IS NULL;
COMMENT ON TABLE private.contrats_signatures IS
  'Un contrat signé : le texte exact dans la langue lue et en français, les nombres du jour, les deux signatures. Le texte et le nom s''effacent avec le compte ; les empreintes restent, pour reconnaître un exemplaire papier.';

CREATE TABLE private.contrats_identites (
  profile_id  uuid        PRIMARY KEY REFERENCES public.profiles (id),
  nom_latin   text        CHECK (nom_latin IS NULL OR (pg_catalog.length(nom_latin) BETWEEN 3 AND 120
                                  AND nom_latin = pg_catalog.btrim(nom_latin) AND nom_latin !~ '[{}<>[:cntrl:]]'
                                  AND private.nom_est_latin(nom_latin))),
  naissance   date        CHECK (naissance IS NULL OR naissance BETWEEN DATE '1920-01-01' AND DATE '2015-12-31'),
  nationalite text        CHECK (nationalite IS NULL OR nationalite ~ '^[A-Z]{2}$'),
  adresse     text        CHECK (adresse IS NULL OR (pg_catalog.length(pg_catalog.btrim(adresse)) BETWEEN 5 AND 200
                                  AND adresse !~ '[<>]')),
  piece_fin   text        CHECK (piece_fin IS NULL OR piece_fin ~ '^[A-Z0-9]{2,4}$'),
  modifie_le  timestamptz NOT NULL DEFAULT pg_catalog.now()
);
COMMENT ON TABLE private.contrats_identites IS
  'Ce que la personne choisit de donner pour ses papiers : son nom comme sur le passeport, et des informations facultatives. Jamais un numéro entier. Elle seule les lit et les vide ; elles s''effacent avec le compte.';

ALTER TABLE private.contrats_modeles ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.contrats_versions ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.contrats_signatures ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.contrats_identites ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE private.contrats_modeles, private.contrats_versions, private.contrats_signatures, private.contrats_identites
  FROM PUBLIC, anon, authenticated, service_role;

CREATE FUNCTION private.contrats_garde()
RETURNS trigger
LANGUAGE plpgsql
SET search_path TO ''
AS $function$
BEGIN
  IF TG_TABLE_NAME = 'contrats_signatures' THEN
    -- Deux changements seulement : la signature d'une version suivante, et l'effacement du compte.
    IF (NEW.id, NEW.profile_id, NEW.sorte, NEW.version, NEW.langue, NEW.matricule, NEW.chiffres, NEW.empreintes, NEW.accords,
        NEW.academie_nom, NEW.academie_fonction, NEW.academie_signe_le, NEW.signe_le)
       IS DISTINCT FROM
       (OLD.id, OLD.profile_id, OLD.sorte, OLD.version, OLD.langue, OLD.matricule, OLD.chiffres, OLD.empreintes, OLD.accords,
        OLD.academie_nom, OLD.academie_fonction, OLD.academie_signe_le, OLD.signe_le)
       OR (OLD.remplacee_le IS NOT NULL AND NEW.remplacee_le IS DISTINCT FROM OLD.remplacee_le)
       OR (OLD.efface_le IS NOT NULL AND NEW.efface_le IS DISTINCT FROM OLD.efface_le)
       OR ((NEW.nom, NEW.parties, NEW.textes) IS DISTINCT FROM (OLD.nom, OLD.parties, OLD.textes)
           AND NOT (OLD.efface_le IS NULL AND NEW.efface_le IS NOT NULL AND NEW.nom IS NULL
                    AND NEW.parties = '{}'::jsonb AND NEW.textes = '{}'::jsonb)) THEN
      RAISE EXCEPTION 'un contrat signe ne se modifie pas' USING ERRCODE = '42501';
    END IF;
    RETURN NEW;
  END IF;
  IF TG_TABLE_NAME = 'contrats_versions' THEN
    -- Une fois signée par l'académie, une version peut seulement être remplacée.
    IF (NEW.sorte, NEW.version, NEW.version_cadre, NEW.pose_le) IS DISTINCT FROM (OLD.sorte, OLD.version, OLD.version_cadre, OLD.pose_le)
       OR (OLD.en_vigueur_le IS NOT NULL
           AND (NEW.en_vigueur_le, NEW.signee_par, NEW.signataire_nom, NEW.signataire_fonction, NEW.signer_avant)
               IS DISTINCT FROM (OLD.en_vigueur_le, OLD.signee_par, OLD.signataire_nom, OLD.signataire_fonction, OLD.signer_avant))
       OR (OLD.remplacee_le IS NOT NULL AND NEW.remplacee_le IS DISTINCT FROM OLD.remplacee_le) THEN
      RAISE EXCEPTION 'une version de contrat signee ne se modifie pas' USING ERRCODE = '42501';
    END IF;
    RETURN NEW;
  END IF;
  RAISE EXCEPTION 'le texte d''un contrat ne se modifie pas : poser une nouvelle version' USING ERRCODE = '42501';
END;
$function$;
REVOKE ALL ON FUNCTION private.contrats_garde() FROM PUBLIC, anon, authenticated, service_role;
CREATE TRIGGER contrats_modeles_garde BEFORE UPDATE ON private.contrats_modeles
  FOR EACH ROW EXECUTE FUNCTION private.contrats_garde();
CREATE TRIGGER contrats_versions_garde BEFORE UPDATE ON private.contrats_versions
  FOR EACH ROW EXECUTE FUNCTION private.contrats_garde();
CREATE TRIGGER contrats_signatures_garde BEFORE UPDATE ON private.contrats_signatures
  FOR EACH ROW EXECUTE FUNCTION private.contrats_garde();

-- Le compte effacé : le nom, le texte (qui porte le nom) et l'identité partent ; les empreintes et le matricule restent.
CREATE FUNCTION private.contrats_effacer_si_anonymise()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
BEGIN
  IF NEW.account_status = 'disabled'
     AND (NEW.first_name, NEW.last_name) IS DISTINCT FROM (OLD.first_name, OLD.last_name)
     AND NEW.first_name = 'Compte' AND NEW.last_name = U&'supprim\00E9' THEN
    UPDATE private.contrats_signatures s
       SET nom = NULL, parties = '{}'::jsonb, textes = '{}'::jsonb, efface_le = pg_catalog.now()
     WHERE s.profile_id = NEW.id AND s.efface_le IS NULL;
    UPDATE private.contrats_identites i
       SET nom_latin = NULL, naissance = NULL, nationalite = NULL, adresse = NULL, piece_fin = NULL,
           modifie_le = pg_catalog.now()
     WHERE i.profile_id = NEW.id;
  END IF;
  RETURN NULL;
END;
$function$;
REVOKE ALL ON FUNCTION private.contrats_effacer_si_anonymise() FROM PUBLIC, anon, authenticated, service_role;
CREATE TRIGGER profiles_contrats_anonymisation AFTER UPDATE OF first_name, last_name, account_status ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION private.contrats_effacer_si_anonymise();

-- ---------------------------------------------------------------------------------------------------------------------
-- 3. Les notifications et le type de papier nouveau.
-- ---------------------------------------------------------------------------------------------------------------------
DO $contraintes$
DECLARE
  c record;
  v_def text;
BEGIN
  FOR c IN SELECT * FROM (VALUES
      ('public.notifications', 'notifications_evenement_check', '(evenement = ''contrat_a_signer'')', '''contrat_a_signer'''),
      ('public.notifications', 'notifications_destination_check', '(destination = ''/compte/contrat'')', '''/compte/contrat'''),
      ('public.documents_emis', 'documents_emis_type_check', '(type = ''releve_versements'')', '''releve_versements''')
    ) x(cible, nom, ajout, marque) LOOP
    v_def := (SELECT pg_catalog.pg_get_constraintdef(k.oid) FROM pg_catalog.pg_constraint k
               WHERE k.conrelid = c.cible::pg_catalog.regclass AND k.conname = c.nom);
    IF v_def IS NULL OR v_def !~ '^CHECK \(.*\)$' THEN
      RAISE EXCEPTION 'contrats : forme inattendue de %', c.nom;
    END IF;
    IF pg_catalog.strpos(v_def, c.marque) = 0 THEN
      EXECUTE pg_catalog.format('ALTER TABLE %s DROP CONSTRAINT %I, ADD CONSTRAINT %I CHECK (%s OR %s) NOT VALID',
        c.cible, c.nom, c.nom, pg_catalog.substr(v_def, 7), c.ajout);
      EXECUTE pg_catalog.format('ALTER TABLE %s VALIDATE CONSTRAINT %I', c.cible, c.nom);
    END IF;
  END LOOP;
END
$contraintes$;

INSERT INTO private.notification_courriel (evenement, portee, courriel, push) VALUES
  ('contrat_a_signer', '*', false, true)
ON CONFLICT (evenement, portee) DO NOTHING;
INSERT INTO private.push_evenements (evenement, categorie, tag) VALUES
  ('contrat_a_signer', 'suivi', NULL)
ON CONFLICT (evenement) DO NOTHING;

-- ---------------------------------------------------------------------------------------------------------------------
-- 4. Remplir un texte : des nombres lus dans les réglages, écrits dans la langue lue.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE FUNCTION private.contrat_duree(p_n integer, p_unite text, p_langue text)
RETURNS text
LANGUAGE sql
IMMUTABLE
SET search_path TO ''
AS $function$
  -- L'arabe compte en cinq formes : un, deux, de 3 à 10, de 11 à 99, le reste.
  SELECT CASE
           WHEN p_langue = 'ar' AND p_n IN (1, 2) THEN f.formes[p_n]
           WHEN p_langue = 'ar' THEN p_n::text || ' ' || f.formes[CASE WHEN p_n % 100 BETWEEN 3 AND 10 THEN 3
                                                                        WHEN p_n % 100 >= 11 THEN 4 ELSE 5 END]
           WHEN p_langue = 'fr' THEN p_n::text || ' ' || f.formes[CASE WHEN p_n > 1 THEN 2 ELSE 1 END]
           ELSE p_n::text || ' ' || f.formes[CASE WHEN p_n = 1 THEN 1 ELSE 2 END] END
    FROM (VALUES
      ('fr', 'jour', ARRAY['jour', 'jours']), ('fr', 'mois', ARRAY['mois', 'mois']),
      ('fr', 'minute', ARRAY['minute', 'minutes']), ('fr', 'seconde', ARRAY['seconde', 'secondes']),
      ('fr', 'seance', ARRAY['séance', 'séances']), ('fr', 'visite', ARRAY['visite', 'visites']),
      ('fr', 'avertissement', ARRAY['avertissement', 'avertissements']),
      ('en', 'jour', ARRAY['day', 'days']), ('en', 'mois', ARRAY['month', 'months']),
      ('en', 'minute', ARRAY['minute', 'minutes']), ('en', 'seconde', ARRAY['second', 'seconds']),
      ('en', 'seance', ARRAY['session', 'sessions']), ('en', 'visite', ARRAY['visit', 'visits']),
      ('en', 'avertissement', ARRAY['warning', 'warnings']),
      ('ar', 'jour', ARRAY['يوم واحد', 'يومين', 'أيام', 'يومًا', 'يوم']),
      ('ar', 'mois', ARRAY['شهر واحد', 'شهرين', 'أشهر', 'شهرًا', 'شهر']),
      ('ar', 'minute', ARRAY['دقيقة واحدة', 'دقيقتين', 'دقائق', 'دقيقة', 'دقيقة']),
      ('ar', 'seconde', ARRAY['ثانية واحدة', 'ثانيتين', 'ثوانٍ', 'ثانية', 'ثانية']),
      ('ar', 'seance', ARRAY['حصة واحدة', 'حصتان', 'حصص', 'حصة', 'حصة']),
      ('ar', 'visite', ARRAY['زيارة واحدة', 'زيارتان', 'زيارات', 'زيارة', 'زيارة']),
      ('ar', 'avertissement', ARRAY['إنذار واحد', 'إنذارين', 'إنذارات', 'إنذارًا', 'إنذار'])
    ) f(langue, unite, formes)
   WHERE f.langue = p_langue AND f.unite = p_unite;
$function$;

CREATE FUNCTION private.contrat_argent(p_centimes bigint, p_langue text)
RETURNS text
LANGUAGE sql
IMMUTABLE
SET search_path TO ''
AS $function$
  SELECT CASE p_langue
           WHEN 'en' THEN '$' || x.n
           WHEN 'fr' THEN pg_catalog.replace(x.n, '.', ',') || U&'\00A0$'
           ELSE x.n || ' $' END
    FROM (SELECT (p_centimes / 100)::text
                 || CASE WHEN p_centimes % 100 = 0 THEN ''
                         ELSE '.' || pg_catalog.lpad((p_centimes % 100)::text, 2, '0') END AS n) x;
$function$;

CREATE FUNCTION private.contrat_part(p_pour_mille integer, p_langue text)
RETURNS text
LANGUAGE sql
IMMUTABLE
SET search_path TO ''
AS $function$
  SELECT CASE p_langue
           WHEN 'en' THEN x.n || '%'
           WHEN 'fr' THEN pg_catalog.replace(x.n, '.', ',') || U&'\00A0%'
           ELSE x.n || ' %' END
    FROM (SELECT (p_pour_mille / 10)::text
                 || CASE WHEN p_pour_mille % 10 = 0 THEN '' ELSE '.' || (p_pour_mille % 10)::text END AS n) x;
$function$;

CREATE FUNCTION private.contrat_fonction(p_fonction text, p_langue text)
RETURNS text
LANGUAGE sql
IMMUTABLE
SET search_path TO ''
AS $function$
  SELECT CASE p_langue || ':' || p_fonction
           WHEN 'fr:directeur' THEN 'directeur' WHEN 'fr:fondateur_directeur' THEN 'fondateur et directeur'
           WHEN 'fr:representant' THEN 'représentant autorisé'
           WHEN 'en:directeur' THEN 'director' WHEN 'en:fondateur_directeur' THEN 'founder and director'
           WHEN 'en:representant' THEN 'authorised representative'
           WHEN 'ar:directeur' THEN 'المدير' WHEN 'ar:fondateur_directeur' THEN 'المؤسس والمدير'
           WHEN 'ar:representant' THEN 'الممثّل المفوَّض' END;
$function$;

-- Tous les nombres d'un contrat, lus une fois. Un réglage absent arrête tout : un contrat ne porte jamais une valeur devinée.
CREATE FUNCTION private.contrat_chiffres()
RETURNS jsonb
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_jour   date := private.fac_aujourdhui();
  v_paie   public.politiques_commerciales := private.pai_politique_au(v_jour);
  v_prix   public.politiques_commerciales := private.fac_politique_au(v_jour);
  v_part   public.politique_part_enseignant;
  v_regle  public.politique_regles_paie;
  v        jsonb;
  v_manque text;
BEGIN
  SELECT x.* INTO v_part FROM public.politique_part_enseignant x WHERE x.politique_version = v_paie.version;
  SELECT x.* INTO v_regle FROM public.politique_regles_paie x WHERE x.politique_version = v_paie.version;
  v := pg_catalog.jsonb_build_object(
      'politique_paie', v_paie.version, 'politique_prix', v_prix.version, 'devise', v_paie.devise,
      'part_enfant', v_part.part_enfant_pour_mille, 'part_adulte', v_part.part_adulte_pour_mille,
      'part_absent', v_regle.absent_mois_paye_pour_mille,
      'taux_enfant', v_paie.taux_eleve_heure_enfant_mineur, 'taux_adulte', v_paie.taux_eleve_heure_adulte_mineur,
      'prix_enfant', v_prix.tarif_enfant_mineur, 'prix_adulte', v_prix.tarif_adulte_mineur,
      'seances_mois', v_prix.seances_par_mois,
      'remise_2', coalesce((SELECT (r ->> 'pour_mille')::integer FROM pg_catalog.jsonb_array_elements(v_prix.remises_par_rang) r
                             WHERE (r ->> 'a_partir_du_rang')::integer = 2), 0),
      'remise_3', coalesce((SELECT (r ->> 'pour_mille')::integer FROM pg_catalog.jsonb_array_elements(v_prix.remises_par_rang) r
                             WHERE (r ->> 'a_partir_du_rang')::integer = 3), 0),
      'retractation', v_prix.remboursement_delai_jours, 'jour_suspension', v_prix.jour_suspension,
      'jour_place', v_prix.jours_conservation_place + 1,
      'jour_paie', (SELECT (c.value ->> 'jourFin')::integer FROM public.app_config c WHERE c.key = 'paie.fenetre_versement'),
      'contact', (SELECT c.value ->> 'adresse' FROM public.app_config c WHERE c.key = 'support_canal'))
    || (SELECT pg_catalog.jsonb_object_agg(r.nom, public.app_config_int(r.cle, NULL))
          FROM (VALUES
            ('duree_enfant', 'seance.duree_minutes_enfant'), ('duree_adulte', 'seance.duree_minutes_adulte'),
            ('capacite_enfant', 'groupe.capacite_enfant'), ('capacite_adulte', 'groupe.capacite_adulte'),
            ('seances_semaine', 'groupe.seances_par_semaine'),
            ('due_enfant', 'session_paid_minimum_minutes'), ('due_adulte', 'paie.duree_due_adulte_minutes'),
            ('presence_eleve', 'paie.presence_eleve_minutes'), ('classe_vide', 'paie.classe_vide_minutes'),
            ('contestation', 'paie.contestation_jours'), ('ouverture', 'salle_ouverture_enseignant_minutes'),
            ('avertissement', 'remplacement.avertissement_minutes'), ('perte', 'remplacement.perte_acces_minutes'),
            ('sortie', 'salle.sorties.delai_secondes'), ('avertissements', 'assiduite.avertissements_avant_perte'),
            ('fenetre', 'assiduite.fenetre_jours'), ('absence_preavis', 'absence_periode.preavis_jours'),
            ('absence_max', 'absence_periode.duree_max_jours'), ('conservation_son', 'recording_retention_days'),
            ('fermeture_ramadan', 'calendrier.ramadan_jours_max'), ('fermeture_aid', 'calendrier.aid_adha_jours_max'),
            ('visites_parent', 'observation.max_visits_per_session'),
            ('visite_parent_secondes', 'observation.max_seconds_per_visit'),
            ('premier_paiement', 'paiement.delai_jours'), ('mois_max', 'paiement.mois_max'),
            ('pause_preavis', 'pause.preavis_jours'), ('pause_max', 'pause.max_mois_fenetre'),
            ('pause_fenetre', 'pause.fenetre_mois'), ('preavis_fin', 'contrat.preavis_fin_jours'),
            ('preavis_taux', 'contrat.preavis_taux_jours'), ('preavis_prix', 'contrat.preavis_prix_jours'),
            ('non_sollicitation', 'contrat.non_sollicitation_mois'), ('reponse', 'contrat.reponse_jours')
          ) r(nom, cle));
  SELECT pg_catalog.string_agg(e.key, ', ' ORDER BY e.key) INTO v_manque
    FROM pg_catalog.jsonb_each(v) e WHERE e.value = 'null'::jsonb;
  IF v_manque IS NOT NULL THEN
    RAISE EXCEPTION 'contrat : reglage absent (%)', v_manque USING ERRCODE = 'P0002';
  END IF;
  RETURN v;
END;
$function$;

-- Les mêmes nombres, écrits comme on les lit.
CREATE FUNCTION private.contrat_valeurs(p_c jsonb, p_langue text)
RETURNS jsonb
LANGUAGE sql
IMMUTABLE
SET search_path TO ''
AS $function$
  SELECT pg_catalog.jsonb_build_object(
      'contact', p_c ->> 'contact', 'seances_mois', p_c ->> 'seances_mois', 'jour_paie', p_c ->> 'jour_paie',
      'capacite_enfant', p_c ->> 'capacite_enfant', 'capacite_adulte', p_c ->> 'capacite_adulte',
      'jour_suspension', p_c ->> 'jour_suspension', 'jour_place', p_c ->> 'jour_place',
      'devise', CASE WHEN p_c ->> 'devise' = 'USD'
                     THEN CASE p_langue WHEN 'fr' THEN 'dollars américains (USD)' WHEN 'en' THEN 'US dollars (USD)'
                                        ELSE 'الدولار الأمريكي (USD)' END
                     ELSE p_c ->> 'devise' END,
      'mois_enfant', private.contrat_argent(
        (p_c ->> 'taux_enfant')::bigint * (p_c ->> 'duree_enfant')::bigint * (p_c ->> 'seances_mois')::bigint / 6000 * 100, p_langue),
      'mois_adulte', private.contrat_argent(
        (p_c ->> 'taux_adulte')::bigint * (p_c ->> 'duree_adulte')::bigint * (p_c ->> 'seances_mois')::bigint / 6000 * 100, p_langue),
      'ex_enfant_plein', private.contrat_argent(pg_catalog.round((p_c ->> 'taux_enfant')::numeric
        * (p_c ->> 'capacite_enfant')::numeric * (p_c ->> 'duree_enfant')::numeric / 60)::bigint, p_langue),
      'ex_enfant_un_absent', private.contrat_argent(pg_catalog.round((p_c ->> 'taux_enfant')::numeric
        * (((p_c ->> 'capacite_enfant')::numeric - 1) * 1000 + (p_c ->> 'part_absent')::numeric)
        * (p_c ->> 'duree_enfant')::numeric / 60000)::bigint, p_langue),
      'ex_adulte_plein', private.contrat_argent(pg_catalog.round((p_c ->> 'taux_adulte')::numeric
        * (p_c ->> 'capacite_adulte')::numeric * (p_c ->> 'duree_adulte')::numeric / 60)::bigint, p_langue),
      'visite_parent_duree', CASE WHEN (p_c ->> 'visite_parent_secondes')::integer % 60 = 0
        THEN private.contrat_duree((p_c ->> 'visite_parent_secondes')::integer / 60, 'minute', p_langue)
        ELSE private.contrat_duree((p_c ->> 'visite_parent_secondes')::integer, 'seconde', p_langue) END)
    || (SELECT pg_catalog.jsonb_object_agg(k, private.contrat_part((p_c ->> k)::integer, p_langue))
          FROM pg_catalog.unnest(ARRAY['part_enfant', 'part_adulte', 'part_absent', 'remise_2', 'remise_3']) k)
    || (SELECT pg_catalog.jsonb_object_agg(k, private.contrat_argent((p_c ->> k)::bigint, p_langue))
          FROM pg_catalog.unnest(ARRAY['taux_enfant', 'taux_adulte', 'prix_enfant', 'prix_adulte']) k)
    || (SELECT pg_catalog.jsonb_object_agg(d.k, private.contrat_duree((p_c ->> d.k)::integer, d.u, p_langue))
          FROM (VALUES
            ('duree_enfant', 'minute'), ('duree_adulte', 'minute'), ('due_enfant', 'minute'), ('due_adulte', 'minute'),
            ('presence_eleve', 'minute'), ('classe_vide', 'minute'), ('ouverture', 'minute'), ('avertissement', 'minute'),
            ('perte', 'minute'), ('sortie', 'seconde'), ('avertissements', 'avertissement'), ('fenetre', 'jour'),
            ('absence_preavis', 'jour'), ('absence_max', 'jour'), ('contestation', 'jour'), ('conservation_son', 'jour'),
            ('fermeture_ramadan', 'jour'), ('fermeture_aid', 'jour'), ('visites_parent', 'visite'),
            ('seances_semaine', 'seance'), ('premier_paiement', 'jour'), ('retractation', 'jour'), ('mois_max', 'mois'),
            ('pause_preavis', 'jour'), ('pause_max', 'mois'), ('pause_fenetre', 'mois'), ('preavis_fin', 'jour'),
            ('preavis_taux', 'jour'), ('preavis_prix', 'jour'), ('non_sollicitation', 'mois'), ('reponse', 'jour')
          ) d(k, u));
$function$;

CREATE FUNCTION private.contrat_remplir(p_corps text, p_valeurs jsonb)
RETURNS text
LANGUAGE plpgsql
IMMUTABLE
SET search_path TO ''
AS $function$
DECLARE
  v_texte text := '';
  v_reste text := p_corps;
  v_debut integer;
  v_fin   integer;
  v_jeton text;
BEGIN
  -- Une seule lecture, de gauche à droite : ce qu'une personne a écrit n'est jamais relu comme un jeton.
  LOOP
    v_debut := pg_catalog.strpos(v_reste, '{');
    EXIT WHEN v_debut = 0;
    v_fin := pg_catalog.strpos(v_reste, '}');
    v_jeton := pg_catalog.substr(v_reste, v_debut + 1, v_fin - v_debut - 1);
    IF v_fin < v_debut OR v_jeton !~ '^[a-z_0-9]+$' OR p_valeurs ->> v_jeton IS NULL THEN
      RAISE EXCEPTION 'contrat : valeur absente (%)', v_jeton USING ERRCODE = 'P0002';
    END IF;
    v_texte := v_texte || pg_catalog.substr(v_reste, 1, v_debut - 1) || (p_valeurs ->> v_jeton);
    v_reste := pg_catalog.substr(v_reste, v_fin + 1);
  END LOOP;
  RETURN v_texte || v_reste;
END;
$function$;

CREATE FUNCTION private.contrat_empreinte(p_texte text)
RETURNS text
LANGUAGE sql
STABLE
SET search_path TO ''
AS $function$
  SELECT pg_catalog.encode(extensions.digest(pg_catalog.convert_to(p_texte, 'UTF8'), 'sha256'), 'hex');
$function$;

-- Le contrat et ses annexes, remplis. Sans nom ni signataire, des crochets disent ce qui viendra : c'est l'aperçu.
CREATE FUNCTION private.contrat_rendre(p_sorte text, p_version text, p_langue text, p_chiffres jsonb, p_nom text, p_matricule text)
RETURNS jsonb
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_v       private.contrats_versions;
  v_val     jsonb;
  v_pieces  jsonb;
  v_points  jsonb;
  v_attendu integer := CASE p_sorte WHEN 'teacher_service_contract' THEN 5 ELSE 1 END;
BEGIN
  SELECT v.* INTO v_v FROM private.contrats_versions v WHERE v.sorte = p_sorte AND v.version = p_version;
  IF v_v.version IS NULL OR p_langue IS NULL OR p_langue NOT IN ('fr', 'en', 'ar') THEN
    RAISE EXCEPTION 'contrat : version ou langue inconnue' USING ERRCODE = 'P0002';
  END IF;
  v_val := private.contrat_valeurs(p_chiffres, p_langue) || pg_catalog.jsonb_build_object(
    'signataire', coalesce(v_v.signataire_nom, CASE p_langue WHEN 'fr' THEN '[nom de la personne qui signe pour l''académie]'
      WHEN 'en' THEN '[name of the person signing for the academy]' ELSE '[اسم من يوقّع عن الأكاديمية]' END),
    'signataire_fonction', coalesce(private.contrat_fonction(v_v.signataire_fonction, p_langue),
      CASE p_langue WHEN 'fr' THEN '[sa fonction]' WHEN 'en' THEN '[their role]' ELSE '[صفته]' END),
    'nom', coalesce(p_nom, CASE p_langue WHEN 'fr' THEN '[nom complet]' WHEN 'en' THEN '[full name]' ELSE '[الاسم الكامل]' END),
    'matricule', coalesce(p_matricule,
      CASE p_langue WHEN 'fr' THEN '[matricule]' WHEN 'en' THEN '[registration number]' ELSE '[رقم التسجيل]' END),
    'version_conduite', p_version, 'version_remuneration', p_version, 'version_information', p_version,
    'version_cadre', coalesce(v_v.version_cadre, ''));
  SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('piece', x.piece, 'sorte', x.sorte, 'version', x.version,
           'texte', x.texte, 'empreinte', private.contrat_empreinte(x.texte)) ORDER BY x.rang)
    INTO v_pieces
    FROM (
      SELECT q.rang, q.piece, m.sorte, m.version, private.contrat_remplir(m.corps, v_val) AS texte
        FROM (VALUES (1, 'contrat', p_sorte), (2, 'conduite', 'teacher_conduct_code'),
                     (4, 'remuneration', 'teacher_pay_conditions'),
                     (5, 'information', 'recording_and_control_notice')) q(rang, piece, sorte)
        JOIN private.contrats_modeles m ON m.sorte = q.sorte AND m.version = p_version AND m.langue = p_langue
       WHERE q.rang = 1 OR p_sorte = 'teacher_service_contract'
      UNION ALL
      SELECT 3, 'cadre', t.contract_kind, t.version, pg_catalog.btrim(t.body, E' \n')
        FROM public.contract_texts t
       WHERE p_sorte = 'teacher_service_contract' AND t.contract_kind = 'teacher_religious_framework'
         AND t.version = v_v.version_cadre AND t.locale = p_langue
    ) x;
  IF coalesce(pg_catalog.jsonb_array_length(v_pieces), 0) <> v_attendu THEN
    RAISE EXCEPTION 'contrat : un texte manque pour cette version' USING ERRCODE = 'P0002';
  END IF;
  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
           'titre', private.contrat_remplir(p.v ->> 'titre', v_val),
           'texte', private.contrat_remplir(p.v ->> 'texte', v_val)) ORDER BY p.n), '[]'::jsonb)
    INTO v_points
    FROM private.contrats_modeles m
    CROSS JOIN LATERAL pg_catalog.jsonb_array_elements(m.points) WITH ORDINALITY AS p(v, n)
   WHERE m.sorte = p_sorte AND m.version = p_version AND m.langue = p_langue;
  RETURN pg_catalog.jsonb_build_object('points', v_points, 'pieces', v_pieces,
    'empreinte', private.contrat_empreinte((SELECT pg_catalog.string_agg(e.v ->> 'empreinte', E'\n' ORDER BY e.n)
                                              FROM pg_catalog.jsonb_array_elements(v_pieces) WITH ORDINALITY AS e(v, n))));
END;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 5. Qui signe quoi, et sous quel nom.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE FUNCTION private.contrat_sorte(p_personne uuid)
RETURNS text
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path TO ''
AS $function$
  -- Un candidat ne signe pas ici : son tour vient quand il est admis et que son compte est actif.
  SELECT CASE WHEN EXISTS (SELECT 1 FROM private.documents_espaces(p_personne) e WHERE e.espace = 'enseignant')
                THEN 'teacher_service_contract'
              WHEN EXISTS (SELECT 1 FROM public.profiles p JOIN public.households h ON h.primary_guardian_id = p.id AND h.deleted_at IS NULL
                            WHERE p.id = p_personne AND p.role = 'guardian')
               AND EXISTS (SELECT 1 FROM private.documents_espaces(p_personne) e WHERE e.espace IN ('eleve', 'tuteur'))
                THEN 'family_service_contract' END;
$function$;

CREATE FUNCTION private.contrat_partie(p_personne uuid, p_sorte text)
RETURNS jsonb
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path TO ''
AS $function$
  SELECT pg_catalog.jsonb_build_object(
    -- L'enseignant signe sous son nom en lettres latines, celui de ses papiers ; nul tant qu'il ne l'a pas donné.
    'nom', CASE WHEN p_sorte = 'teacher_service_contract'
                THEN coalesce(i.nom_latin,
                       (SELECT c.nom_latin FROM public.candidatures c
                         WHERE c.profile_id = p.id AND c.nom_latin IS NOT NULL AND c.nom_latin !~ '[{}<>[:cntrl:]]'
                         ORDER BY c.nom_latin_confirme_le DESC LIMIT 1),
                       CASE WHEN private.nom_est_latin(x.complet) AND x.complet !~ '[{}<>[:cntrl:]]' THEN x.complet END)
                ELSE nullif(x.complet, '') END,
    'matricule', p.immutable_id, 'genre', p.gender,
    'pays', coalesce((SELECT l.pays_code::text FROM public.lieux l WHERE l.profil_id = p.id),
                     (SELECT l.pays_code::text FROM public.lieux l WHERE l.foyer_id = p.household_id),
                     (SELECT t.pays_residence FROM public.teacher_profiles t WHERE t.profile_id = p.id)),
    'eleves', CASE WHEN p_sorte = 'family_service_contract' THEN coalesce((
                SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('prenom', e.first_name,
                         'matricule', e.immutable_id, 'mineur', s.student_type = 'minor') ORDER BY e.first_name, e.id)
                  FROM public.profiles e JOIN public.student_profiles s ON s.profile_id = e.id AND s.deleted_at IS NULL
                 WHERE (e.household_id = p.household_id OR e.id = p.id) AND e.deleted_at IS NULL
                   AND e.account_status IN ('active', 'provisional_active')
                   AND private.documents_toujours_membre(e.id, 'eleve')), '[]'::jsonb) END)
    FROM public.profiles p
    LEFT JOIN private.contrats_identites i ON i.profile_id = p.id
    CROSS JOIN LATERAL (SELECT pg_catalog.btrim(pg_catalog.regexp_replace(
           coalesce(p.first_name, '') || ' ' || coalesce(p.last_name, ''), '\s+', ' ', 'g')) AS complet) x
   WHERE p.id = p_personne;
$function$;

-- Une famille qui paie depuis longtemps n'a plus à dire si les cours commencent pendant le délai pour changer d'avis.
CREATE FUNCTION private.contrat_delai_ouvert(p_personne uuid, p_jours integer)
RETURNS boolean
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path TO ''
AS $function$
  SELECT NOT EXISTS (SELECT 1 FROM public.commandes_recharge c
                      WHERE c.titulaire = p_personne AND c.environnement = 'live'
                        AND c.confirme_le < pg_catalog.now() - pg_catalog.make_interval(days => p_jours));
$function$;

CREATE FUNCTION private.contrat_etat(p_contrat uuid)
RETURNS text
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path TO ''
AS $function$
  -- « fini » se lit sur la personne : plus enseignant actif, ou plus de famille inscrite.
  SELECT CASE WHEN s.remplacee_le IS NOT NULL THEN 'remplace'
              WHEN private.documents_toujours_membre(s.profile_id,
                     CASE s.sorte WHEN 'teacher_service_contract' THEN 'enseignant' ELSE 'tuteur' END) THEN 'en_cours'
              ELSE 'fini' END
    FROM private.contrats_signatures s WHERE s.id = p_contrat;
$function$;
COMMENT ON FUNCTION private.contrat_etat(uuid) IS
  'en_cours, remplace ou fini, lu aujourd''hui : le papier garde ce qui était vrai le jour où il a été créé.';

CREATE FUNCTION private.contrat_signature_json(s private.contrats_signatures)
RETURNS jsonb
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path TO ''
AS $function$
  SELECT pg_catalog.jsonb_build_object('id', s.id, 'sorte', s.sorte, 'version', s.version, 'langue', s.langue, 'nom', s.nom,
    'signe_le', s.signe_le, 'etat', private.contrat_etat(s.id), 'academie_nom', s.academie_nom,
    'academie_fonction', s.academie_fonction, 'academie_signe_le', s.academie_signe_le,
    'langues', (SELECT coalesce(pg_catalog.jsonb_agg(l ORDER BY l), '[]'::jsonb) FROM pg_catalog.jsonb_object_keys(s.textes) l),
    'pieces', (SELECT coalesce(pg_catalog.jsonb_agg(e.v ->> 'piece' ORDER BY e.n), '[]'::jsonb)
                 FROM pg_catalog.jsonb_array_elements(coalesce(s.textes -> s.langue, '[]'::jsonb)) WITH ORDINALITY AS e(v, n)));
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 6. Lire, donner son identité, signer.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE FUNCTION public.contrat_lire(p_langue text DEFAULT 'fr')
RETURNS jsonb
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_moi   uuid := auth.uid();
  v_sorte text;
  v_v     private.contrats_versions;
  v_s     private.contrats_signatures;
  v_moi_j jsonb;
  v_c     jsonb;
  v_base  jsonb;
BEGIN
  IF v_moi IS NULL OR NOT coalesce(public.app_account_valid(), false) THEN
    RAISE EXCEPTION 'contrat : acces refuse' USING ERRCODE = '42501';
  END IF;
  IF p_langue IS NULL OR p_langue NOT IN ('fr', 'en', 'ar') THEN
    RAISE EXCEPTION 'langue' USING ERRCODE = '22023';
  END IF;
  v_sorte := private.contrat_sorte(v_moi);
  SELECT s.* INTO v_s FROM private.contrats_signatures s
   WHERE s.profile_id = v_moi AND s.sorte = v_sorte AND s.remplacee_le IS NULL;
  SELECT v.* INTO v_v FROM private.contrats_versions v
   WHERE v.sorte = v_sorte AND v.en_vigueur_le IS NOT NULL AND v.remplacee_le IS NULL;
  v_base := pg_catalog.jsonb_build_object('sorte', v_sorte,
    'signature', CASE WHEN v_s.id IS NULL THEN NULL ELSE private.contrat_signature_json(v_s) END,
    'a_signer', v_v.version IS NOT NULL AND v_s.version IS DISTINCT FROM v_v.version);
  IF NOT (v_base ->> 'a_signer')::boolean THEN
    RETURN v_base;
  END IF;
  v_moi_j := private.contrat_partie(v_moi, v_sorte);
  v_c := private.contrat_chiffres();
  RETURN v_base || private.contrat_rendre(v_sorte, v_v.version, p_langue, v_c, v_moi_j ->> 'nom', v_moi_j ->> 'matricule')
    || pg_catalog.jsonb_build_object('version', v_v.version, 'langue', p_langue, 'signer_avant', v_v.signer_avant,
         'academie_nom', v_v.signataire_nom, 'academie_fonction', v_v.signataire_fonction,
         'academie_signe_le', v_v.en_vigueur_le, 'partie', v_moi_j, 'chiffres', v_c,
         'delai_ouvert', v_sorte = 'family_service_contract'
                         AND private.contrat_delai_ouvert(v_moi, (v_c ->> 'retractation')::integer));
END;
$function$;

CREATE FUNCTION public.contrat_identite()
RETURNS jsonb
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_i private.contrats_identites;
BEGIN
  IF NOT coalesce(auth.uid() IS NOT NULL AND public.app_account_valid() AND public.app_role() = 'teacher', false) THEN
    RAISE EXCEPTION 'identite : acces refuse' USING ERRCODE = '42501';
  END IF;
  SELECT i.* INTO v_i FROM private.contrats_identites i WHERE i.profile_id = auth.uid();
  RETURN pg_catalog.jsonb_build_object('nom', private.contrat_partie(auth.uid(), 'teacher_service_contract') ->> 'nom',
    'pays', private.contrat_partie(auth.uid(), 'teacher_service_contract') ->> 'pays',
    'naissance', v_i.naissance, 'nationalite', v_i.nationalite, 'adresse', v_i.adresse, 'piece_fin', v_i.piece_fin);
END;
$function$;

CREATE FUNCTION public.contrat_identite_enregistrer(p_identite jsonb)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_moi uuid := auth.uid();
  v_nom text := nullif(pg_catalog.regexp_replace(pg_catalog.btrim(coalesce(p_identite ->> 'nom', '')), '\s+', ' ', 'g'), '');
BEGIN
  IF NOT coalesce(v_moi IS NOT NULL AND public.app_account_valid() AND public.app_role() = 'teacher', false) THEN
    RAISE EXCEPTION 'identite : acces refuse' USING ERRCODE = '42501';
  END IF;
  IF pg_catalog.jsonb_typeof(p_identite) IS DISTINCT FROM 'object' OR v_nom IS NULL THEN
    RAISE EXCEPTION 'nom' USING ERRCODE = '22023';
  END IF;
  -- Un champ vide efface ce qui était gardé : la personne reprend ce qu'elle a donné quand elle veut.
  BEGIN
    INSERT INTO private.contrats_identites AS i (profile_id, nom_latin, naissance, nationalite, adresse, piece_fin)
    VALUES (v_moi, v_nom, nullif(p_identite ->> 'naissance', '')::date,
            nullif(pg_catalog.upper(pg_catalog.btrim(p_identite ->> 'nationalite')), ''),
            nullif(pg_catalog.btrim(p_identite ->> 'adresse'), ''),
            nullif(pg_catalog.upper(pg_catalog.btrim(p_identite ->> 'piece_fin')), ''))
    ON CONFLICT (profile_id) DO UPDATE
      SET nom_latin = EXCLUDED.nom_latin, naissance = EXCLUDED.naissance, nationalite = EXCLUDED.nationalite,
          adresse = EXCLUDED.adresse, piece_fin = EXCLUDED.piece_fin, modifie_le = pg_catalog.now();
  EXCEPTION WHEN check_violation OR invalid_datetime_format OR datetime_field_overflow THEN
    RAISE EXCEPTION 'identite : une valeur n''est pas valable' USING ERRCODE = '22023';
  END;
  RETURN public.contrat_identite();
END;
$function$;

CREATE FUNCTION public.contrat_signer(p_version text, p_langue text, p_nom text, p_empreinte text, p_accords jsonb)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_moi    uuid := auth.uid();
  v_sorte  text;
  v_v      private.contrats_versions;
  v_s      private.contrats_signatures;
  v_partie jsonb;
  v_c      jsonb;
  v_lu     jsonb;
  v_fr     jsonb;
  v_nom    text;
BEGIN
  IF v_moi IS NULL OR NOT coalesce(public.app_account_valid(), false) THEN
    RAISE EXCEPTION 'contrat : acces refuse' USING ERRCODE = '42501';
  END IF;
  v_sorte := private.contrat_sorte(v_moi);
  IF v_sorte IS NULL OR p_langue IS NULL OR p_langue NOT IN ('fr', 'en', 'ar') THEN
    RAISE EXCEPTION 'contrat : acces refuse' USING ERRCODE = '42501';
  END IF;
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('contrat:' || v_moi::text, 0));
  -- Partagé avec la mise en vigueur : une version ne change pas pendant qu'on la signe.
  SELECT v.* INTO v_v FROM private.contrats_versions v
   WHERE v.sorte = v_sorte AND v.en_vigueur_le IS NOT NULL AND v.remplacee_le IS NULL FOR SHARE;
  IF v_v.version IS DISTINCT FROM p_version THEN
    RAISE EXCEPTION 'version_perimee' USING ERRCODE = 'PT409';
  END IF;
  SELECT s.* INTO v_s FROM private.contrats_signatures s
   WHERE s.profile_id = v_moi AND s.sorte = v_sorte AND s.version = v_v.version;
  -- Un second toucher rend la première signature.
  IF v_s.id IS NOT NULL THEN
    RETURN private.contrat_signature_json(v_s);
  END IF;
  v_partie := private.contrat_partie(v_moi, v_sorte);
  v_c := private.contrat_chiffres();
  v_nom := v_partie ->> 'nom';
  IF v_nom IS NULL
     OR pg_catalog.lower(pg_catalog.regexp_replace(pg_catalog.btrim(coalesce(p_nom, '')), '\s+', ' ', 'g')) <> pg_catalog.lower(v_nom) THEN
    RAISE EXCEPTION 'nom' USING ERRCODE = '22023';
  END IF;
  -- L'accord sur la religion se donne à part, jamais noyé dans la signature.
  IF p_accords -> 'religion' IS DISTINCT FROM 'true'::jsonb
     OR (v_sorte = 'family_service_contract'
         AND pg_catalog.jsonb_typeof(p_accords -> 'debut_immediat') IS DISTINCT FROM 'boolean'
         AND private.contrat_delai_ouvert(v_moi, (v_c ->> 'retractation')::integer)) THEN
    RAISE EXCEPTION 'accord' USING ERRCODE = '22023';
  END IF;
  v_lu := private.contrat_rendre(v_sorte, v_v.version, p_langue, v_c, v_nom, v_partie ->> 'matricule');
  IF v_lu ->> 'empreinte' IS DISTINCT FROM p_empreinte THEN
    RAISE EXCEPTION 'texte_change' USING ERRCODE = 'PT409';
  END IF;
  v_fr := CASE p_langue WHEN 'fr' THEN v_lu
               ELSE private.contrat_rendre(v_sorte, v_v.version, 'fr', v_c, v_nom, v_partie ->> 'matricule') END;
  UPDATE private.contrats_signatures s SET remplacee_le = pg_catalog.now()
   WHERE s.profile_id = v_moi AND s.sorte = v_sorte AND s.remplacee_le IS NULL;
  UPDATE public.documents_emis d SET etat = 'remplace', clos_le = pg_catalog.now(), clos_par = v_moi
   WHERE d.titulaire_id = v_moi AND d.type = 'engagement_signe' AND d.etat = 'valide'
     AND d.imprime ->> 'contrat_id' IN (SELECT s.id::text FROM private.contrats_signatures s
                                         WHERE s.profile_id = v_moi AND s.sorte = v_sorte);
  INSERT INTO private.contrats_signatures (profile_id, sorte, version, langue, nom, matricule, parties, chiffres, textes,
      empreintes, accords, academie_nom, academie_fonction, academie_signe_le)
  VALUES (v_moi, v_sorte, v_v.version, p_langue, v_nom, v_partie ->> 'matricule', v_partie, v_c,
      pg_catalog.jsonb_build_object(p_langue, v_lu -> 'pieces', 'fr', v_fr -> 'pieces'),
      pg_catalog.jsonb_build_object(p_langue, v_lu ->> 'empreinte', 'fr', v_fr ->> 'empreinte'),
      pg_catalog.jsonb_build_object('religion', true) || CASE WHEN v_sorte = 'family_service_contract'
          AND pg_catalog.jsonb_typeof(p_accords -> 'debut_immediat') = 'boolean'
        THEN pg_catalog.jsonb_build_object('debut_immediat', p_accords -> 'debut_immediat') ELSE '{}'::jsonb END,
      v_v.signataire_nom, v_v.signataire_fonction, v_v.en_vigueur_le)
  RETURNING * INTO v_s;
  UPDATE public.notifications n SET geste_fait_le = pg_catalog.now()
   WHERE n.destinataire = v_moi AND n.evenement = 'contrat_a_signer' AND n.geste_fait_le IS NULL;
  PERFORM public.log_sensitive_access('contrat_signe', 'contrats_signatures', v_s.id::text,
    pg_catalog.jsonb_build_object('sorte', v_sorte, 'version', v_v.version, 'langue', p_langue));
  RETURN private.contrat_signature_json(v_s);
END;
$function$;

-- Relire un contrat signé : le texte gardé, jamais un texte recalculé.
CREATE FUNCTION public.contrat_relire(p_contrat uuid, p_langue text DEFAULT NULL)
RETURNS jsonb
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_s private.contrats_signatures;
  v_l text;
BEGIN
  SELECT s.* INTO v_s FROM private.contrats_signatures s WHERE s.id = p_contrat;
  IF coalesce(private.documents_droit(v_s.profile_id), '') NOT IN ('soi', 'direction') THEN
    RAISE EXCEPTION 'contrat : acces refuse' USING ERRCODE = '42501';
  END IF;
  v_l := coalesce(p_langue, v_s.langue);
  IF v_s.textes -> v_l IS NULL THEN
    RAISE EXCEPTION 'contrat : texte introuvable dans cette langue' USING ERRCODE = 'P0002';
  END IF;
  RETURN private.contrat_signature_json(v_s) || pg_catalog.jsonb_build_object('langue_lue', v_s.langue, 'langue', v_l,
    'partie', v_s.parties, 'chiffres', v_s.chiffres, 'textes', v_s.textes -> v_l, 'empreinte', v_s.empreintes ->> v_l);
END;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 7. L'exemplaire imprimé d'un contrat ou d'une annexe.
-- ---------------------------------------------------------------------------------------------------------------------
-- Ce que la personne ajoute à un papier. La direction n'imprime jamais ce que l'enseignant n'a donné que pour lui.
CREATE FUNCTION private.contrat_champs(p_personne uuid, p_champs text[], p_droit text)
RETURNS jsonb
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path TO ''
AS $function$
  SELECT pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
    'naissance', CASE WHEN 'naissance' = ANY (p_champs) THEN i.naissance END,
    'nationalite', CASE WHEN 'nationalite' = ANY (p_champs) THEN i.nationalite END,
    'adresse', CASE WHEN 'adresse' = ANY (p_champs) THEN i.adresse END,
    'piece_fin', CASE WHEN 'piece_fin' = ANY (p_champs) THEN i.piece_fin END))
    FROM (SELECT p_personne AS id) x
    LEFT JOIN private.contrats_identites i ON i.profile_id = x.id AND p_droit = 'soi';
$function$;

-- Le même papier garde son code ; un papier nouveau compte dans le plafond horaire de la personne qui le crée.
CREATE FUNCTION private.contrat_papier(p_type text, p_espace text, p_personne uuid, p_expire_le timestamptz, p_imprime jsonb, p_remplacer boolean)
RETURNS public.documents_emis
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_avant public.documents_emis;
  d       public.documents_emis;
BEGIN
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('papier:' || p_type || p_personne::text, 0));
  SELECT x.* INTO d FROM public.documents_emis x
   WHERE x.titulaire_id = p_personne AND x.type = p_type AND x.etat <> 'annule' AND x.imprime = p_imprime
   ORDER BY x.emis_le DESC LIMIT 1;
  IF d.id IS NOT NULL THEN
    RETURN d;
  END IF;
  IF NOT private.plafond_horaire('documents-emission:' || auth.uid()::text,
                                 public.app_config_int('documents.emissions_par_heure', 30)) THEN
    RAISE EXCEPTION 'trop de documents crees dans l''heure' USING ERRCODE = 'PT429';
  END IF;
  IF p_remplacer THEN
    SELECT x.* INTO v_avant FROM public.documents_emis x
     WHERE x.titulaire_id = p_personne AND x.type = p_type AND x.etat = 'valide' ORDER BY x.emis_le DESC LIMIT 1 FOR UPDATE;
    UPDATE public.documents_emis SET etat = 'remplace', clos_le = pg_catalog.now(), clos_par = auth.uid() WHERE id = v_avant.id;
  END IF;
  d := private.documents_inscrire(p_type, p_espace, p_personne, auth.uid(), p_expire_le, p_imprime, v_avant.id);
  PERFORM public.log_sensitive_access('papier_cree', 'documents_emis', d.id::text,
    pg_catalog.jsonb_build_object('profil_id', p_personne, 'type', p_type, 'sorte', p_imprime ->> 'sorte'));
  RETURN d;
END;
$function$;

CREATE FUNCTION public.contrat_imprimer(p_contrat uuid, p_piece text DEFAULT 'contrat', p_langue text DEFAULT NULL,
                                        p_champs text[] DEFAULT '{}'::text[])
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_s     private.contrats_signatures;
  v_droit text;
  v_l     text;
  v_piece jsonb;
  d       public.documents_emis;
BEGIN
  SELECT s.* INTO v_s FROM private.contrats_signatures s WHERE s.id = p_contrat;
  v_droit := private.documents_droit(v_s.profile_id);
  IF v_droit IS NULL OR v_droit NOT IN ('soi', 'direction') THEN
    RAISE EXCEPTION 'contrat : acces refuse' USING ERRCODE = '42501';
  END IF;
  v_l := coalesce(p_langue, v_s.langue);
  SELECT e.v INTO v_piece FROM pg_catalog.jsonb_array_elements(coalesce(v_s.textes -> v_l, '[]'::jsonb)) e(v)
   WHERE e.v ->> 'piece' = p_piece;
  IF v_piece IS NULL THEN
    RAISE EXCEPTION 'contrat : texte introuvable' USING ERRCODE = 'P0002';
  END IF;
  d := private.contrat_papier('engagement_signe', NULL, v_s.profile_id, NULL,
    pg_catalog.jsonb_build_object(
      'fait', CASE v_s.sorte WHEN 'teacher_service_contract' THEN 'enseignant' ELSE 'tuteur' END,
      'prenom', pg_catalog.split_part(v_s.nom, ' ', 1),
      'nom', nullif(pg_catalog.substr(v_s.nom, pg_catalog.length(pg_catalog.split_part(v_s.nom, ' ', 1)) + 2), ''),
      'nom_complet', v_s.nom, 'genre', v_s.parties ->> 'genre', 'matricule', v_s.matricule,
      'langue', v_l, 'langue_lue', v_s.langue, 'contrat_id', v_s.id, 'piece', p_piece,
      'sorte', v_piece ->> 'sorte', 'version', v_piece ->> 'version', 'contrat_version', v_s.version,
      'signe_le', pg_catalog.to_char(v_s.signe_le AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'),
      'date_effet', pg_catalog.to_char(v_s.signe_le AT TIME ZONE private.documents_fuseau(), 'YYYY-MM-DD'),
      'signataire', v_s.nom, 'academie_signataire', v_s.academie_nom, 'academie_fonction', v_s.academie_fonction,
      'academie_signe_le', pg_catalog.to_char(v_s.academie_signe_le AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'),
      'etat_contrat', private.contrat_etat(v_s.id),
      'remplace_version', (SELECT a.version FROM private.contrats_signatures a
                            WHERE a.profile_id = v_s.profile_id AND a.sorte = v_s.sorte AND a.signe_le < v_s.signe_le
                            ORDER BY a.signe_le DESC LIMIT 1),
      'empreinte_texte', v_piece ->> 'empreinte',
      'parties', pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object('pays', v_s.parties ->> 'pays',
                   'eleves', CASE v_s.sorte WHEN 'family_service_contract' THEN v_s.parties -> 'eleves' END))
                 || private.contrat_champs(v_s.profile_id, p_champs, v_droit),
      'chiffres', CASE WHEN p_piece IN ('contrat', 'remuneration') THEN v_s.chiffres END),
    false);
  -- Un contrat remplacé s'imprime encore, et son papier le dit dès sa création.
  IF v_s.remplacee_le IS NOT NULL AND d.etat = 'valide' THEN
    UPDATE public.documents_emis SET etat = 'remplace', clos_le = pg_catalog.now(), clos_par = auth.uid() WHERE id = d.id;
  END IF;
  RETURN private.documents_atteste_json(d) || pg_catalog.jsonb_build_object('texte', v_piece ->> 'texte');
END;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 8. Les papiers pour les démarches : seulement ce qui est mesuré ou noté.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE FUNCTION private.contrat_activite(p_personne uuid, p_debut timestamptz, p_fin timestamptz)
RETURNS TABLE(seance uuid, mois date, minutes bigint)
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path TO ''
AS $function$
  -- Les séances de cette personne seulement : mesurer celles de toute l'académie pour un papier coûterait trop.
  SELECT s.id, pg_catalog.date_trunc('month', s.started_at AT TIME ZONE private.bf1_fuseau_comptable())::date, x.minutes
    FROM public.sessions s
    CROSS JOIN LATERAL private.h13_enseignants_seance(s.id) x
   WHERE s.started_at >= p_debut AND s.started_at < p_fin AND s.groupe_id IS NOT NULL AND s.deleted_at IS NULL
     AND s.status = 'ended' AND x.enseignant = p_personne AND x.minutes > 0
     AND (s.teacher_id = p_personne
          OR EXISTS (SELECT 1 FROM public.remplacements_seance r
                      WHERE r.session_id = s.id AND r.enseignant_remplacant_id = p_personne)
          OR EXISTS (SELECT 1 FROM public.paie_seance_enseignants e
                      WHERE e.session_id = s.id AND e.enseignant_id = p_personne));
$function$;

CREATE FUNCTION private.contrat_papier_base(p_personne uuid, p_langue text, p_champs text[], p_droit text)
RETURNS jsonb
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v jsonb;
BEGIN
  IF p_droit IS NULL OR p_droit NOT IN ('soi', 'direction')
     OR NOT EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = p_personne AND p.role = 'teacher') THEN
    RAISE EXCEPTION 'papier : acces refuse' USING ERRCODE = '42501';
  END IF;
  IF p_langue IS NULL OR p_langue NOT IN ('fr', 'en', 'ar') THEN
    RAISE EXCEPTION 'langue' USING ERRCODE = '22023';
  END IF;
  v := private.contrat_partie(p_personne, 'teacher_service_contract');
  IF v ->> 'nom' IS NULL OR v ->> 'matricule' IS NULL THEN
    RAISE EXCEPTION 'nom' USING ERRCODE = 'P0002';
  END IF;
  RETURN pg_catalog.jsonb_build_object('fait', 'enseignant', 'langue', p_langue, 'nom_complet', v ->> 'nom',
    'prenom', pg_catalog.split_part(v ->> 'nom', ' ', 1),
    'nom', nullif(pg_catalog.substr(v ->> 'nom', pg_catalog.length(pg_catalog.split_part(v ->> 'nom', ' ', 1)) + 2), ''),
    'genre', v ->> 'genre', 'matricule', v ->> 'matricule',
    'parties', CASE WHEN 'pays' = ANY (p_champs) AND v ->> 'pays' IS NOT NULL
                    THEN pg_catalog.jsonb_build_object('pays', v ->> 'pays') ELSE '{}'::jsonb END
               || private.contrat_champs(p_personne, p_champs, p_droit));
END;
$function$;

CREATE FUNCTION public.emettre_attestation_collaboration(p_personne uuid, p_langue text DEFAULT 'fr', p_champs text[] DEFAULT '{}'::text[])
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_base    jsonb := private.contrat_papier_base(p_personne, p_langue, p_champs, private.documents_droit(p_personne));
  v_jour    date := private.ge_jour();
  v_depuis  date;
  v_du      date;
  v_classes integer;
  v_a       record;
  v_s       private.contrats_signatures;
BEGIN
  SELECT e.membre_depuis INTO v_depuis FROM private.documents_espaces(p_personne) e WHERE e.espace = 'enseignant';
  SELECT pg_catalog.count(*) INTO v_classes FROM public.groupes g WHERE g.teacher_id = p_personne AND g.ended_at IS NULL;
  v_du := greatest(v_depuis, (v_jour - interval '12 months')::date);
  SELECT pg_catalog.count(*)::integer AS seances, coalesce(pg_catalog.sum(a.minutes), 0)::integer AS minutes INTO v_a
    FROM private.contrat_activite(p_personne, v_du::timestamp AT TIME ZONE private.documents_fuseau(),
                                  (v_jour + 1)::timestamp AT TIME ZONE private.documents_fuseau()) a;
  -- Pas de collaboration à attester sans une classe confiée ou une séance donnée.
  IF v_depuis IS NULL OR (v_classes = 0 AND v_a.seances = 0) THEN
    RAISE EXCEPTION 'sans_activite' USING ERRCODE = 'P0002';
  END IF;
  SELECT s.* INTO v_s FROM private.contrats_signatures s
   WHERE s.profile_id = p_personne AND s.sorte = 'teacher_service_contract' AND s.remplacee_le IS NULL;
  RETURN private.documents_atteste_json(private.contrat_papier('attestation_activite', 'enseignant', p_personne,
    ((v_jour + interval '3 months')::date + 1)::timestamp AT TIME ZONE private.documents_fuseau(),
    v_base || pg_catalog.jsonb_build_object('sorte', 'attestation_collaboration', 'depuis', v_depuis, 'classes', v_classes,
      'du', v_du, 'au', v_jour, 'seances', v_a.seances, 'minutes', v_a.minutes,
      'contrat_signe_le', (v_s.signe_le AT TIME ZONE private.documents_fuseau())::date, 'contrat_version', v_s.version,
      'valable_jusqu_au', (v_jour + interval '3 months')::date), true));
END;
$function$;

CREATE FUNCTION private.contrat_periode(p_du date, p_au date)
RETURNS TABLE(du date, fin date)
LANGUAGE plpgsql
STABLE
SET search_path TO ''
AS $function$
BEGIN
  du := pg_catalog.date_trunc('month', p_du)::date;
  fin := (pg_catalog.date_trunc('month', p_au) + interval '1 month')::date;
  IF du IS NULL OR fin IS NULL OR fin <= du OR fin > (du + interval '24 months')::date
     OR pg_catalog.date_trunc('month', p_au)::date > private.ge_jour() THEN
    RAISE EXCEPTION 'periode' USING ERRCODE = '22023';
  END IF;
  RETURN NEXT;
END;
$function$;

CREATE FUNCTION public.emettre_releve_activite(p_personne uuid, p_du date, p_au date, p_langue text DEFAULT 'fr',
                                               p_champs text[] DEFAULT '{}'::text[])
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_base   jsonb := private.contrat_papier_base(p_personne, p_langue, p_champs, private.documents_droit(p_personne));
  v_p      record;
  v_zone   text := private.bf1_fuseau_comptable();
  v_lignes jsonb;
BEGIN
  SELECT x.* INTO v_p FROM private.contrat_periode(p_du, p_au) x;
  SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('mois', m.mois, 'seances', m.seances, 'minutes', m.minutes) ORDER BY m.mois)
    INTO v_lignes
    FROM (SELECT a.mois, pg_catalog.count(*)::integer AS seances, pg_catalog.sum(a.minutes)::integer AS minutes
            FROM private.contrat_activite(p_personne, v_p.du::timestamp AT TIME ZONE v_zone,
                                          v_p.fin::timestamp AT TIME ZONE v_zone) a GROUP BY a.mois) m;
  IF v_lignes IS NULL THEN
    RAISE EXCEPTION 'sans_seance' USING ERRCODE = 'P0002';
  END IF;
  RETURN private.documents_atteste_json(private.contrat_papier('releve_seances', 'enseignant', p_personne, NULL,
    v_base || pg_catalog.jsonb_build_object('sorte', 'releve_activite', 'du', v_p.du, 'au', v_p.fin - 1,
      'arrete_le', private.ge_jour(), 'lignes', v_lignes,
      'seances', (SELECT pg_catalog.sum((l ->> 'seances')::integer) FROM pg_catalog.jsonb_array_elements(v_lignes) l),
      'minutes', (SELECT pg_catalog.sum((l ->> 'minutes')::integer) FROM pg_catalog.jsonb_array_elements(v_lignes) l)), false));
END;
$function$;

CREATE FUNCTION public.emettre_releve_versements(p_personne uuid, p_du date, p_au date, p_langue text DEFAULT 'fr',
                                                 p_champs text[] DEFAULT '{}'::text[])
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_base   jsonb := private.contrat_papier_base(p_personne, p_langue, p_champs, private.documents_droit(p_personne));
  v_p      record;
  v_lignes jsonb;
BEGIN
  SELECT x.* INTO v_p FROM private.contrat_periode(p_du, p_au) x;
  SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('verse_le', v.verse_le, 'mois', v.mois, 'montant_mineur', v.montant_minor,
           'devise', v.devise, 'moyen', v.moyen, 'reference', v.reference) ORDER BY v.verse_le, v.saisi_le)
    INTO v_lignes
    FROM public.versements_paie v
   WHERE v.enseignant_id = p_personne AND v.annule_le IS NULL AND v.verse_le >= v_p.du AND v.verse_le < v_p.fin;
  IF v_lignes IS NULL THEN
    RAISE EXCEPTION 'sans_versement' USING ERRCODE = 'P0002';
  END IF;
  RETURN private.documents_atteste_json(private.contrat_papier('releve_versements', 'enseignant', p_personne, NULL,
    v_base || pg_catalog.jsonb_build_object('sorte', 'releve_versements', 'du', v_p.du, 'au', v_p.fin - 1,
      'arrete_le', private.ge_jour(), 'lignes', v_lignes,
      'totaux', (SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('devise', t.devise, 'montant_mineur', t.total) ORDER BY t.devise)
                   FROM (SELECT l ->> 'devise' AS devise, pg_catalog.sum((l ->> 'montant_mineur')::bigint) AS total
                           FROM pg_catalog.jsonb_array_elements(v_lignes) l GROUP BY 1) t)), false));
END;
$function$;

-- Ce qu'une personne peut relire et imprimer : lire n'écrit rien.
CREATE FUNCTION public.contrats_personne(p_personne uuid DEFAULT NULL)
RETURNS jsonb
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_personne uuid := coalesce(p_personne, auth.uid());
  v_droit    text := private.documents_droit(v_personne);
  v_prof     boolean := EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = v_personne AND p.role = 'teacher');
  v_depuis   date;
  v_premiere date;
BEGIN
  IF v_droit IS NULL OR v_droit NOT IN ('soi', 'direction') THEN
    RAISE EXCEPTION 'contrats : acces refuse' USING ERRCODE = '42501';
  END IF;
  IF v_prof THEN
    SELECT e.membre_depuis INTO v_depuis FROM private.documents_espaces(v_personne) e WHERE e.espace = 'enseignant';
    SELECT pg_catalog.date_trunc('month', pg_catalog.min(s.started_at) AT TIME ZONE private.bf1_fuseau_comptable())::date INTO v_premiere
      FROM public.sessions s
     WHERE s.status = 'ended' AND s.deleted_at IS NULL AND s.groupe_id IS NOT NULL
       AND (s.teacher_id = v_personne OR EXISTS (SELECT 1 FROM public.paie_seance_enseignants e
                                                  WHERE e.session_id = s.id AND e.enseignant_id = v_personne));
  END IF;
  RETURN pg_catalog.jsonb_build_object(
    'contrats', coalesce((SELECT pg_catalog.jsonb_agg(private.contrat_signature_json(s) ORDER BY s.signe_le DESC)
                            FROM private.contrats_signatures s
                           WHERE s.profile_id = v_personne AND s.efface_le IS NULL), '[]'::jsonb),
    'papiers', CASE WHEN v_prof THEN pg_catalog.jsonb_build_object(
      'nom', private.contrat_partie(v_personne, 'teacher_service_contract') ->> 'nom',
      'attestation', v_depuis IS NOT NULL AND (v_premiere IS NOT NULL
                       OR EXISTS (SELECT 1 FROM public.groupes g WHERE g.teacher_id = v_personne AND g.ended_at IS NULL)),
      'activite_depuis', v_premiere,
      'versements_depuis', (SELECT pg_catalog.date_trunc('month', pg_catalog.min(v.verse_le))::date FROM public.versements_paie v
                             WHERE v.enseignant_id = v_personne AND v.annule_le IS NULL)) END);
END;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 9. La direction : lire avant de signer, mettre en vigueur, voir qui a signé.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE FUNCTION private.contrat_concernes(p_sorte text)
RETURNS TABLE(profil_id uuid)
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path TO ''
AS $function$
  SELECT p.id FROM public.profiles p
   WHERE p.deleted_at IS NULL AND p.account_status IN ('active', 'provisional_active')
     AND p.role = CASE p_sorte WHEN 'teacher_service_contract' THEN 'teacher' ELSE 'guardian' END::public.app_role
     AND private.contrat_sorte(p.id) = p_sorte;
$function$;

CREATE FUNCTION public.contrats_direction()
RETURNS jsonb
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path TO ''
AS $function$
BEGIN
  PERFORM private.exiger_capacite('equipe.capacites');
  RETURN pg_catalog.jsonb_build_object(
    'versions', (SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('sorte', v.sorte, 'version', v.version,
          'etat', CASE WHEN v.remplacee_le IS NOT NULL THEN 'remplacee' WHEN v.en_vigueur_le IS NOT NULL THEN 'en_vigueur' ELSE 'prete' END,
          'pose_le', v.pose_le, 'en_vigueur_le', v.en_vigueur_le, 'signer_avant', v.signer_avant,
          'signataire_nom', v.signataire_nom, 'signataire_fonction', v.signataire_fonction,
          'signes', (SELECT pg_catalog.count(*) FROM private.contrats_signatures s WHERE s.sorte = v.sorte AND s.version = v.version))
          ORDER BY v.sorte DESC, v.version DESC), '[]'::jsonb) FROM private.contrats_versions v),
    'delai_signature_jours', public.app_config_int('contrat.signature_jours', NULL),
    'personnes', (SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('sorte', x.sorte, 'profil_id', p.id,
          'nom', pg_catalog.btrim(coalesce(p.first_name, '') || ' ' || coalesce(p.last_name, '')), 'matricule', p.immutable_id,
          'contrat_id', s.id, 'version', s.version, 'signe_le', s.signe_le, 'langue', s.langue,
          'attendre_delai', coalesce(s.accords -> 'debut_immediat' = 'false'::jsonb, false),
          'ancien_version', a.version, 'ancien_signe_le', a.accepted_at)
          ORDER BY x.sorte DESC, s.signe_le IS NOT NULL, p.first_name, p.id), '[]'::jsonb)
        FROM (SELECT DISTINCT v.sorte FROM private.contrats_versions v) x
        CROSS JOIN LATERAL private.contrat_concernes(x.sorte) k
        JOIN public.profiles p ON p.id = k.profil_id
        LEFT JOIN private.contrats_signatures s ON s.profile_id = p.id AND s.sorte = x.sorte AND s.remplacee_le IS NULL
        LEFT JOIN LATERAL (SELECT c.version, c.accepted_at FROM public.contract_acceptances c
                            WHERE c.profile_id = p.id
                              AND c.contract_kind = CASE x.sorte WHEN 'teacher_service_contract' THEN 'teacher_nda' ELSE 'guardian_terms' END
                            ORDER BY c.accepted_at DESC LIMIT 1) a ON true));
END;
$function$;

CREATE FUNCTION public.contrat_apercu(p_sorte text, p_version text, p_langue text DEFAULT 'fr')
RETURNS jsonb
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_c jsonb;
BEGIN
  PERFORM private.exiger_capacite('equipe.capacites');
  v_c := private.contrat_chiffres();
  RETURN private.contrat_rendre(p_sorte, p_version, p_langue, v_c, NULL, NULL)
    || pg_catalog.jsonb_build_object('sorte', p_sorte, 'version', p_version, 'langue', p_langue, 'chiffres', v_c);
END;
$function$;

CREATE FUNCTION public.contrat_mettre_en_vigueur(p_sorte text, p_version text, p_nom text, p_fonction text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_moi  uuid := private.exiger_capacite('equipe.capacites');
  v_nom  text := pg_catalog.regexp_replace(pg_catalog.btrim(coalesce(p_nom, '')), '\s+', ' ', 'g');
  v_jour integer := public.app_config_int('contrat.signature_jours', NULL);
  v_c    jsonb;
  v_v    private.contrats_versions;
  v_qui  record;
  v_n    integer := 0;
BEGIN
  IF auth.uid() IS NULL THEN
    -- Un assistant n'engage jamais l'académie.
    RAISE EXCEPTION 'contrat : une personne signe, jamais un agent' USING ERRCODE = '42501';
  END IF;
  IF pg_catalog.length(v_nom) NOT BETWEEN 3 AND 120 OR v_nom ~ '[{}<>[:cntrl:]]' OR NOT private.nom_est_latin(v_nom)
     OR p_fonction IS NULL OR p_fonction NOT IN ('directeur', 'fondateur_directeur', 'representant') THEN
    RAISE EXCEPTION 'nom' USING ERRCODE = '22023';
  END IF;
  SELECT v.* INTO v_v FROM private.contrats_versions v WHERE v.sorte = p_sorte AND v.version = p_version FOR UPDATE;
  IF v_v.version IS NULL THEN
    RAISE EXCEPTION 'contrat : version inconnue' USING ERRCODE = 'P0002';
  END IF;
  -- Deux touchers : la première mise en vigueur reste la seule.
  IF v_v.en_vigueur_le IS NOT NULL THEN
    RETURN public.contrats_direction();
  END IF;
  IF EXISTS (SELECT 1 FROM private.contrats_versions v WHERE v.sorte = p_sorte AND v.version > p_version AND v.en_vigueur_le IS NOT NULL) THEN
    RAISE EXCEPTION 'contrat : une version plus recente est deja en vigueur' USING ERRCODE = '22023';
  END IF;
  -- Le texte se remplit dans les trois langues, ou rien n'est mis en vigueur.
  v_c := private.contrat_chiffres();
  PERFORM private.contrat_rendre(p_sorte, p_version, l, v_c, NULL, NULL) FROM pg_catalog.unnest(ARRAY['fr', 'en', 'ar']) l;
  UPDATE private.contrats_versions v SET remplacee_le = pg_catalog.now()
   WHERE v.sorte = p_sorte AND v.en_vigueur_le IS NOT NULL AND v.remplacee_le IS NULL;
  UPDATE private.contrats_versions v
     SET en_vigueur_le = pg_catalog.clock_timestamp(), signee_par = v_moi, signataire_nom = v_nom, signataire_fonction = p_fonction,
         signer_avant = private.ge_jour() + v_jour
   WHERE v.sorte = p_sorte AND v.version = p_version
  RETURNING v.* INTO v_v;
  FOR v_qui IN SELECT c.profil_id FROM private.contrat_concernes(p_sorte) c LOOP
    v_n := v_n + private.push1_ajouter(v_qui.profil_id, 'contrat_a_signer',
      pg_catalog.jsonb_build_object('sorte', p_sorte, 'avant', v_v.signer_avant), '/compte/contrat',
      'contrat:' || p_sorte || ':' || p_version);
  END LOOP;
  PERFORM public.log_sensitive_access('contrat_mis_en_vigueur', 'contrats_versions', p_sorte || ':' || p_version,
    pg_catalog.jsonb_build_object('signataire', v_nom, 'fonction', p_fonction, 'signer_avant', v_v.signer_avant, 'prevenus', v_n));
  RETURN public.contrats_direction() || pg_catalog.jsonb_build_object('prevenus', v_n);
END;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 10. Les droits : rien pour un visiteur, rien d'interne pour un compte.
-- ---------------------------------------------------------------------------------------------------------------------
DO $droits$
DECLARE
  f record;
BEGIN
  FOR f IN SELECT p.oid::pg_catalog.regprocedure AS sig, n.nspname AS schema
             FROM pg_catalog.pg_proc p JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
            WHERE (n.nspname = 'private' AND p.proname ~ '^contrats?_')
               OR (n.nspname = 'public' AND p.proname IN ('contrat_lire', 'contrat_identite', 'contrat_identite_enregistrer',
                     'contrat_signer', 'contrat_relire', 'contrat_imprimer', 'emettre_attestation_collaboration',
                     'emettre_releve_activite', 'emettre_releve_versements', 'contrats_personne', 'contrats_direction',
                     'contrat_apercu', 'contrat_mettre_en_vigueur')) LOOP
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role', f.sig);
    IF f.schema = 'public' THEN
      EXECUTE pg_catalog.format('GRANT EXECUTE ON FUNCTION %s TO authenticated', f.sig);
    END IF;
  END LOOP;
END
$droits$;

COMMENT ON FUNCTION public.contrat_lire(text) IS 'Le contrat à signer de la personne connectée, rempli, et sa signature en cours. Lire n''écrit rien.';
COMMENT ON FUNCTION public.contrat_signer(text, text, text, text, jsonb) IS
  'Signer ce qui a été lu : version, langue, nom complet, empreinte rendue par contrat_lire, accords donnés à part.';
COMMENT ON FUNCTION public.contrat_mettre_en_vigueur(text, text, text, text) IS
  'La direction signe une version pour l''académie : elle devient demandée, sans rien couper à personne.';

DO $postflight$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_class c JOIN pg_catalog.pg_namespace n ON n.oid = c.relnamespace
              WHERE n.nspname = 'private' AND c.relname ~ '^contrats_' AND c.relkind = 'r'
                AND (NOT c.relrowsecurity OR pg_catalog.has_table_privilege('authenticated', c.oid, 'SELECT')
                     OR pg_catalog.has_table_privilege('anon', c.oid, 'SELECT'))) THEN
    RAISE EXCEPTION 'contrats : une table est lisible, rien n''est installe';
  END IF;
END
$postflight$;
