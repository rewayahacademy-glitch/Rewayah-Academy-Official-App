-- GESTION-ELEVES V1-S-PERSONNES (29/11/2026, CONTRAT-V1 §3.2) : la phase et les signaux de l'eleve, l'etat de la
-- famille, les listes Arrivees, Eleves et Familles a curseur, l'arbre d'une famille, les compteurs en un appel, le
-- journal des gestes, et l'enveloppe `dossier_eleve`. LECTURES SEULEMENT (STABLE), plus trois retouches de garde par
-- ancrage sur des fonctions existantes : `fiche_eleve_direction`, `whatsapp_famille_direction`, et le commentaire de
-- `lister_demandes_admission`.
--
-- CE QUI EST FAUX, INCONNU OU NON PROUVE (a lire d'abord)
--  1. Le socle `20261210115000_ge_socle.sql` n'existait pas quand ce fichier a ete ecrit : il a ete rejoue contre une
--     copie PROVISOIRE du socle (CONTRAT §1.3 et §1.10), non commitee. A rejouer contre le vrai socle avant fusion.
--  2. `ge_signaux` : `signalement_ouvert` = une ligne `student_concern` dont le statut n'est pas `clos` (valeurs
--     relevees en production : ouvert, en_examen, transmis, clos) ; `demande_famille` = une pause `demandee` ou une
--     demande d'horaire `envoyee` (valeurs relevees en production).
--  3. « demande de precisions ouverte » (`a_completer`) = `etape = 'prequalification'` et `etat = 'a_completer'` avec
--     `issue = 'en_cours'` : c'est ce que ecrit la regle `preciser_admission` (admission lot C), relue dans le depot.
--  4. `decision` d'une demande : lue dans `private.ge_journal` ; tant que PLACEMENT n'ecrit pas ses gestes dans ce
--     journal, elle reste nulle pour les decisions d'avant.
--  5. Choix du lot, non decides par le contrat (a defaire en une ligne si le directeur veut autre chose) :
--     `famille.nom` = prenom et nom du titulaire ; `compteurs.eleves.aSuivre` = eleves non partis portant au moins
--     un signal ; `apprenants[].eleve` = `{id, phase}` du profil lie, `apprenants[].phase` repete la phase ;
--     `entreLe` = date de creation de la fiche d'eleve ; un eleve dont la famille n'est pas acceptee n'a pas de
--     phase (`null`) dans `lire_famille`.
--
-- Aucune donnee n'est ecrite a l'installation. Aucun mot d'effacement. Sans BEGIN ni COMMIT de premier niveau.
-- Fonctions privees : aucun EXECUTE pour les roles de l'API. Fonctions publiques : `authenticated` seulement.

-- ---------------------------------------------------------------------------
-- 0. Preflight
-- ---------------------------------------------------------------------------
DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.ge_acteur()') IS NULL
     OR pg_catalog.to_regprocedure('private.a_capacite(text)') IS NULL
     OR pg_catalog.to_regprocedure('private.exiger_capacite(text)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_dernier_decideur(text,uuid,text[])') IS NULL
     OR pg_catalog.to_regclass('private.gestes_catalogue') IS NULL
     OR pg_catalog.to_regclass('private.ge_journal') IS NULL
     OR pg_catalog.to_regclass('private.foyer_responsables') IS NULL
     OR pg_catalog.to_regclass('public.eleve_departs') IS NULL THEN
    RAISE EXCEPTION 'PERSONNES : installer d''abord le socle (20261210115000_ge_socle.sql)';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_attribute a
                  WHERE a.attrelid = 'public.student_profiles'::pg_catalog.regclass
                    AND a.attname = 'annee_naissance' AND NOT a.attisdropped)
     OR NOT EXISTS (SELECT 1 FROM pg_catalog.pg_attribute a
                     WHERE a.attrelid = 'public.candidature_apprenants'::pg_catalog.regclass
                       AND a.attname = 'retire_le' AND NOT a.attisdropped) THEN
    RAISE EXCEPTION 'PERSONNES : les colonnes du socle (annee_naissance, retire_le) manquent';
  END IF;
  IF pg_catalog.to_regprocedure('private.acces_paye(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.fac_etat_paiement(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.cand_normaliser(text)') IS NULL
     OR pg_catalog.to_regprocedure('public.courriel_adresse_profil(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('public.agent_identite_masquee()') IS NULL
     OR pg_catalog.to_regprocedure('app_private.classes_numerotees()') IS NULL
     OR pg_catalog.to_regclass('private.comptes_officiels') IS NULL
     OR pg_catalog.to_regclass('public.pauses_eleve') IS NULL
     OR pg_catalog.to_regclass('public.dettes_famille') IS NULL THEN
    RAISE EXCEPTION 'PERSONNES : une dependance du depot manque (acces_paye, fac_etat_paiement, cand_normaliser, classes_numerotees...)';
  END IF;
  IF pg_catalog.to_regprocedure('public.lire_famille(uuid)') IS NOT NULL THEN
    RAISE EXCEPTION 'PERSONNES : deja installee';
  END IF;
END
$preflight$;

CREATE FUNCTION pg_temp.remplacer(p_def text, p_avant text, p_apres text, p_nom text)
RETURNS text
LANGUAGE plpgsql
AS $f$
DECLARE
  v_n integer;
BEGIN
  v_n := (pg_catalog.length(p_def) - pg_catalog.length(pg_catalog.replace(p_def, p_avant, '')))
         / pg_catalog.length(p_avant);
  IF v_n <> 1 THEN
    RAISE EXCEPTION 'PERSONNES : ancre % trouvee % fois (une attendue)', p_nom, v_n;
  END IF;
  RETURN pg_catalog.replace(p_def, p_avant, p_apres);
END;
$f$;

-- ---------------------------------------------------------------------------
-- 1. Definitions privees : la seule verite (CONTRAT §3.2)
-- ---------------------------------------------------------------------------

-- La date du jour dans le fuseau de l'academie.
CREATE FUNCTION private.ge_jour()
RETURNS date
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $f$
  SELECT (pg_catalog.now() AT TIME ZONE coalesce(
           (SELECT c.value #>> '{}' FROM public.app_config c WHERE c.key = 'fuseau_academie'), 'UTC'))::date;
$f$;

-- Le titulaire d'un foyer : le titulaire declare, sinon le premier adulte-tuteur.
CREATE FUNCTION private.ge_titulaire_du_foyer(p_foyer uuid)
RETURNS uuid
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $f$
  SELECT coalesce(h.primary_guardian_id,
                  (SELECT p.id FROM public.profiles p
                    WHERE p.household_id = h.id AND p.role = 'guardian' AND p.deleted_at IS NULL
                    ORDER BY p.created_at, p.id LIMIT 1))
    FROM public.households h
   WHERE h.id = p_foyer AND h.deleted_at IS NULL;
$f$;

-- La famille d'un titulaire est-elle acceptee ? La derniere demande famille ou eleve adulte doit etre confirmee et
-- en cours ; sans demande (comptes d'avant les admissions, importes), oui.
CREATE FUNCTION private.ge_foyer_accepte(p_titulaire uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $f$
  SELECT coalesce((SELECT c.etape = 'confirmee' AND c.issue = 'en_cours'
                     FROM public.candidatures c
                    WHERE c.type_code IN ('famille', 'eleve_adulte') AND c.profile_id = p_titulaire
                    ORDER BY c.recue_le DESC, c.id DESC
                    LIMIT 1), true);
$f$;

-- L'effectif : un eleve est une ligne student_profiles non retiree d'un profil non supprime ; « officiel » si son
-- compte est valide et si la derniere demande de sa famille est acceptee (ou n'existe pas).
CREATE FUNCTION private.ge_eleves_base()
RETURNS TABLE (eleve_id uuid, foyer_id uuid, titulaire_id uuid, type public.student_type, officiel boolean)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $f$
  SELECT p.id, p.household_id, coalesce(h.primary_guardian_id, p.id), sp.student_type,
         p.account_status IN ('active', 'provisional_active')
         AND private.ge_foyer_accepte(coalesce(h.primary_guardian_id, p.id))
    FROM public.student_profiles sp
    JOIN public.profiles p ON p.id = sp.profile_id AND p.deleted_at IS NULL
    LEFT JOIN public.households h ON h.id = p.household_id AND h.deleted_at IS NULL
   WHERE sp.deleted_at IS NULL
     AND NOT EXISTS (SELECT 1 FROM private.comptes_officiels o WHERE o.profile_id = p.id);
$f$;

-- Le meme calcul pour UN eleve (sans parcourir l'effectif entier).
CREATE FUNCTION private.ge_est_officiel(p_eleve uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $f$
  SELECT coalesce((
    SELECT p.account_status IN ('active', 'provisional_active')
           AND private.ge_foyer_accepte(coalesce(h.primary_guardian_id, p.id))
      FROM public.student_profiles sp
      JOIN public.profiles p ON p.id = sp.profile_id AND p.deleted_at IS NULL
      LEFT JOIN public.households h ON h.id = p.household_id AND h.deleted_at IS NULL
     WHERE sp.profile_id = p_eleve AND sp.deleted_at IS NULL
       AND NOT EXISTS (SELECT 1 FROM private.comptes_officiels o WHERE o.profile_id = p.id)), false);
$f$;

-- Le retard de paiement d'un eleve, au meme sens que `private.fac_etat_paiement(p) = 'en_retard'` (et donc que
-- `NOT private.acces_paye(p)`, qui en est la negation plus la suspension, elle-meme comptee « en retard » par
-- fac_etat_paiement). Le calcul complet de fac_etat_paiement est couteux (0,5 ms) : il n'est lance que si l'un des
-- deux faits dont il depend existe, une suspension ouverte ou une facture `a_financer` (les seuls cas ou la
-- fonction peut rendre `en_retard`, relu dans 20261204100000). Si fac_etat_paiement gagne un troisieme cas de
-- retard, ce raccourci est a revoir : le scenario scenarios_ge_personnes.sql compare les deux sur tous les eleves.
CREATE FUNCTION private.ge_en_retard(p_eleve uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $f$
  SELECT (EXISTS (SELECT 1 FROM public.acces_suspensions_paiement s
                   WHERE s.profile_id = p_eleve AND s.retabli_le IS NULL)
          OR EXISTS (SELECT 1 FROM public.factures_mensuelles f
                      WHERE f.profile_id = p_eleve AND f.statut = 'a_financer' AND f.total_mineur > 0))
         AND private.fac_etat_paiement(p_eleve) = 'en_retard';
$f$;

-- La phase : une seule valeur (priorite : Parti, Suspendu, En pause, En classe, Accepte sans classe).
CREATE FUNCTION private.ge_phase(p_eleve uuid, p_jour date)
RETURNS text
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $f$
  SELECT CASE
    WHEN EXISTS (SELECT 1 FROM public.eleve_departs d
                  WHERE d.eleve_id = p_eleve AND d.annule_le IS NULL AND d.reinscrit_le IS NULL
                    AND d.date_effet <= p_jour)                                   THEN 'parti'
    WHEN m.en_classe AND private.ge_en_retard(p_eleve)                           THEN 'suspendu'
    WHEN EXISTS (SELECT 1 FROM public.pauses_eleve pa
                  WHERE pa.student_id = p_eleve AND pa.statut = 'acceptee'
                    AND p_jour BETWEEN pa.debut AND pa.fin)                       THEN 'en_pause'
    WHEN m.en_classe                                                              THEN 'en_classe'
    ELSE 'accepte_sans_classe'
  END
  FROM (SELECT EXISTS (SELECT 1 FROM public.groupe_membres gm
                         JOIN public.groupes g ON g.id = gm.groupe_id AND g.ended_at IS NULL
                        WHERE gm.student_id = p_eleve AND gm.left_at IS NULL) AS en_classe) m;
$f$;

-- Les signaux : plusieurs a la fois, liste fermee de la vague 1.
CREATE FUNCTION private.ge_signaux(p_eleve uuid)
RETURNS text[]
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $f$
  SELECT coalesce(pg_catalog.array_agg(s.code ORDER BY s.ordre) FILTER (WHERE s.actif), '{}'::text[])
    FROM (VALUES
      (1, 'paiement_retard', private.ge_en_retard(p_eleve)),
      (2, 'photo_manquante', EXISTS (SELECT 1 FROM public.student_profiles sp
                                       JOIN public.profiles p ON p.id = sp.profile_id
                                      WHERE sp.profile_id = p_eleve AND sp.student_type = 'minor'
                                        AND p.photo_storage_key IS NULL)),
      (3, 'dossier_incomplet', EXISTS (SELECT 1 FROM public.student_profiles sp
                                        WHERE sp.profile_id = p_eleve AND sp.onboarding_fait_le IS NULL)),
      (4, 'signalement_ouvert', EXISTS (SELECT 1 FROM public.student_concern sc
                                         WHERE sc.student_id = p_eleve AND sc.statut <> 'clos')),
      (5, 'demande_famille', EXISTS (SELECT 1 FROM public.pauses_eleve pa
                                      WHERE pa.student_id = p_eleve AND pa.statut = 'demandee')
                             OR EXISTS (SELECT 1 FROM public.demandes_horaires_famille d
                                         WHERE d.eleve_id = p_eleve AND d.etat = 'envoyee')),
      (6, 'depart_prevu', EXISTS (SELECT 1 FROM public.eleve_departs d
                                   WHERE d.eleve_id = p_eleve AND d.annule_le IS NULL AND d.reinscrit_le IS NULL
                                     AND d.date_effet > private.ge_jour()))
    ) AS s(ordre, code, actif);
$f$;

-- L'etat d'une famille : premier cas vrai (CONTRAT §3.2).
CREATE FUNCTION private.ge_etat_famille(p_foyer uuid, p_jour date)
RETURNS text
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $f$
DECLARE
  v_tit uuid := private.ge_titulaire_du_foyer(p_foyer);
  d public.candidatures%ROWTYPE;
  v_a_completer boolean;
  v_eleves integer := 0;
  v_officiels integer := 0;
  v_actifs integer := 0;
  v_signales integer := 0;
  v_dette boolean;
  e record;
  v_phase text;
BEGIN
  IF v_tit IS NULL THEN
    RETURN NULL;
  END IF;
  SELECT c.* INTO d
    FROM public.candidatures c
   WHERE c.type_code IN ('famille', 'eleve_adulte') AND c.profile_id = v_tit
   ORDER BY c.recue_le DESC, c.id DESC
   LIMIT 1;
  v_a_completer := d.id IS NOT NULL AND d.etape = 'prequalification' AND d.etat = 'a_completer';

  FOR e IN
    SELECT b.eleve_id, b.officiel
      FROM public.profiles p
      JOIN public.student_profiles sp ON sp.profile_id = p.id AND sp.deleted_at IS NULL
      CROSS JOIN LATERAL (SELECT p.id AS eleve_id, private.ge_est_officiel(p.id) AS officiel) b
     WHERE p.household_id = p_foyer AND p.deleted_at IS NULL
       AND NOT EXISTS (SELECT 1 FROM private.comptes_officiels o WHERE o.profile_id = p.id)
  LOOP
    v_eleves := v_eleves + 1;
    IF e.officiel THEN
      v_officiels := v_officiels + 1;
      v_phase := private.ge_phase(e.eleve_id, p_jour);
      IF v_phase <> 'parti' THEN
        v_actifs := v_actifs + 1;
        IF v_phase = 'suspendu' OR private.ge_en_retard(e.eleve_id) THEN
          v_signales := v_signales + 1;
        END IF;
      END IF;
    END IF;
  END LOOP;
  v_dette := EXISTS (SELECT 1 FROM public.dettes_famille df
                      WHERE df.household_id = p_foyer AND df.reglee_le IS NULL);

  RETURN CASE
    WHEN d.id IS NOT NULL AND d.issue = 'refusee' AND v_officiels = 0                 THEN 'refusee'
    WHEN d.id IS NOT NULL AND d.issue = 'en_cours' AND d.etape <> 'confirmee'
         AND v_a_completer                                                            THEN 'a_completer'
    WHEN d.id IS NOT NULL AND d.issue = 'en_cours' AND d.etape <> 'confirmee'         THEN 'demande_envoyee'
    WHEN d.id IS NULL AND v_eleves = 0                                                THEN 'inscription_interrompue'
    WHEN v_officiels > 0 AND v_actifs = 0                                             THEN 'partie'
    WHEN v_actifs > 0 AND (v_signales > 0 OR v_dette)                                 THEN 'active_signal'
    WHEN v_actifs > 0                                                                 THEN 'active'
    ELSE 'inscription_interrompue'
  END;
END;
$f$;

-- LES VERSIONS PAR ENSEMBLE (listes, compteurs). Les fonctions ci-dessus sont la definition de reference, pour UN
-- eleve ou UNE famille ; celles-ci rendent la meme chose pour tout l'effectif en quelques jointures (un appel
-- scalaire par eleve coutait 0,4 a 1 ms : 1 s par page sur 2 000 personnes). Le scenario compare les deux versions
-- sur tous les eleves et toutes les familles.
CREATE FUNCTION private.ge_eleves_phases(p_jour date)
RETURNS TABLE (eleve_id uuid, foyer_id uuid, titulaire_id uuid, type public.student_type, officiel boolean,
               phase text, retard boolean)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $f$
  WITH b AS (SELECT * FROM private.ge_eleves_base()),
  depart AS (SELECT DISTINCT d.eleve_id FROM public.eleve_departs d
              WHERE d.annule_le IS NULL AND d.reinscrit_le IS NULL AND d.date_effet <= p_jour),
  classe AS (SELECT DISTINCT gm.student_id FROM public.groupe_membres gm
               JOIN public.groupes g ON g.id = gm.groupe_id AND g.ended_at IS NULL
              WHERE gm.left_at IS NULL),
  pause AS (SELECT DISTINCT pa.student_id FROM public.pauses_eleve pa
             WHERE pa.statut = 'acceptee' AND p_jour BETWEEN pa.debut AND pa.fin),
  candidats AS (SELECT s.profile_id FROM public.acces_suspensions_paiement s WHERE s.retabli_le IS NULL
                UNION
                SELECT f.profile_id FROM public.factures_mensuelles f
                 WHERE f.statut = 'a_financer' AND f.total_mineur > 0),
  r AS (SELECT b.*,
               (b.officiel AND EXISTS (SELECT 1 FROM candidats c WHERE c.profile_id = b.eleve_id)
                AND private.fac_etat_paiement(b.eleve_id) = 'en_retard') AS retard
          FROM b)
  SELECT r.eleve_id, r.foyer_id, r.titulaire_id, r.type, r.officiel,
         CASE WHEN NOT r.officiel                                          THEN NULL
              WHEN EXISTS (SELECT 1 FROM depart d WHERE d.eleve_id = r.eleve_id) THEN 'parti'
              WHEN cl.student_id IS NOT NULL AND r.retard                  THEN 'suspendu'
              WHEN EXISTS (SELECT 1 FROM pause pz WHERE pz.student_id = r.eleve_id) THEN 'en_pause'
              WHEN cl.student_id IS NOT NULL                               THEN 'en_classe'
              ELSE 'accepte_sans_classe' END,
         r.retard
    FROM r LEFT JOIN classe cl ON cl.student_id = r.eleve_id;
$f$;

-- Les eleves qui portent au moins un signal (les six de la vague 1), par ensemble.
CREATE FUNCTION private.ge_signalees(p_jour date)
RETURNS TABLE (eleve_id uuid)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $f$
  SELECT sp.profile_id FROM public.student_profiles sp
    JOIN public.profiles p ON p.id = sp.profile_id
   WHERE sp.student_type = 'minor' AND p.photo_storage_key IS NULL
  UNION SELECT sp.profile_id FROM public.student_profiles sp WHERE sp.onboarding_fait_le IS NULL
  UNION SELECT sc.student_id FROM public.student_concern sc WHERE sc.statut <> 'clos'
  UNION SELECT pa.student_id FROM public.pauses_eleve pa WHERE pa.statut = 'demandee'
  UNION SELECT d.eleve_id FROM public.demandes_horaires_famille d WHERE d.etat = 'envoyee'
  UNION SELECT d.eleve_id FROM public.eleve_departs d
         WHERE d.annule_le IS NULL AND d.reinscrit_le IS NULL AND d.date_effet > p_jour
  UNION SELECT e.eleve_id FROM private.ge_eleves_phases(p_jour) e WHERE e.retard;
$f$;

-- L'etat de toutes les familles, par ensemble (meme cas, meme ordre que ge_etat_famille).
CREATE FUNCTION private.ge_familles_etats(p_jour date)
RETURNS TABLE (foyer_id uuid, titulaire_id uuid, etat text)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $f$
  WITH ph AS (SELECT * FROM private.ge_eleves_phases(p_jour)),
  n AS (SELECT e.foyer_id,
               pg_catalog.count(*) AS eleves,
               pg_catalog.count(*) FILTER (WHERE e.officiel) AS officiels,
               pg_catalog.count(*) FILTER (WHERE e.officiel AND e.phase <> 'parti') AS actifs,
               pg_catalog.count(*) FILTER (WHERE e.officiel AND e.phase <> 'parti'
                                            AND (e.phase = 'suspendu' OR e.retard)) AS signales
          FROM ph e WHERE e.foyer_id IS NOT NULL GROUP BY e.foyer_id),
  h AS (SELECT hh.id,
               coalesce(hh.primary_guardian_id,
                        (SELECT p.id FROM public.profiles p
                          WHERE p.household_id = hh.id AND p.role = 'guardian' AND p.deleted_at IS NULL
                          ORDER BY p.created_at, p.id LIMIT 1)) AS tit
          FROM public.households hh WHERE hh.deleted_at IS NULL)
  SELECT h.id, h.tit,
         CASE
           WHEN d.id IS NOT NULL AND d.issue = 'refusee' AND coalesce(n.officiels, 0) = 0 THEN 'refusee'
           WHEN d.id IS NOT NULL AND d.issue = 'en_cours' AND d.etape <> 'confirmee'
                AND d.etape = 'prequalification' AND d.etat = 'a_completer'               THEN 'a_completer'
           WHEN d.id IS NOT NULL AND d.issue = 'en_cours' AND d.etape <> 'confirmee'      THEN 'demande_envoyee'
           WHEN d.id IS NULL AND coalesce(n.eleves, 0) = 0                                THEN 'inscription_interrompue'
           WHEN coalesce(n.officiels, 0) > 0 AND coalesce(n.actifs, 0) = 0                THEN 'partie'
           WHEN coalesce(n.actifs, 0) > 0 AND (coalesce(n.signales, 0) > 0 OR EXISTS (
                  SELECT 1 FROM public.dettes_famille df WHERE df.household_id = h.id AND df.reglee_le IS NULL))
                                                                                          THEN 'active_signal'
           WHEN coalesce(n.actifs, 0) > 0                                                 THEN 'active'
           ELSE 'inscription_interrompue' END
    FROM h
    LEFT JOIN n ON n.foyer_id = h.id
    LEFT JOIN LATERAL (SELECT c.* FROM public.candidatures c
                        WHERE c.type_code IN ('famille', 'eleve_adulte') AND c.profile_id = h.tit
                        ORDER BY c.recue_le DESC, c.id DESC LIMIT 1) d ON true
   WHERE h.tit IS NOT NULL;
$f$;

-- Un entier stable de 0 a 11 derive de l'identifiant du foyer (la marque de famille).
CREATE FUNCTION private.ge_couleur(p_foyer uuid)
RETURNS integer
LANGUAGE sql
IMMUTABLE
SET search_path = ''
AS $f$
  SELECT (pg_catalog.abs(pg_catalog.hashtext(p_foyer::text)::bigint) % 12)::integer;
$f$;

-- « Prenom I. » : le nom court d'une personne, pour le journal et les decisions.
CREATE FUNCTION private.ge_par(p_profil uuid)
RETURNS text
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $f$
  SELECT nullif(pg_catalog.btrim(coalesce(p.first_name, '') || ' '
           || CASE WHEN coalesce(p.last_name, '') = '' THEN ''
                   ELSE pg_catalog.upper(pg_catalog.left(p.last_name, 1)) || '.' END), '')
    FROM public.profiles p WHERE p.id = p_profil;
$f$;

-- Le curseur : base64url de « <valeur de tri>|<uuid> ». Illisible : exception 22023.
CREATE FUNCTION private.ge_curseur_coder(p_cle text, p_id uuid)
RETURNS text
LANGUAGE sql
IMMUTABLE
SET search_path = ''
AS $f$
  SELECT pg_catalog.translate(
           pg_catalog.regexp_replace(
             pg_catalog.encode(pg_catalog.convert_to(coalesce(p_cle, '') || '|' || p_id::text, 'UTF8'), 'base64'),
             '[[:space:]]', '', 'g'),
           '+/=', '-_');
$f$;

CREATE FUNCTION private.ge_curseur_lire(p_curseur text)
RETURNS TABLE (cle text, id uuid)
LANGUAGE plpgsql
IMMUTABLE
SET search_path = ''
AS $f$
DECLARE
  v_b text;
  v_t text;
BEGIN
  IF p_curseur IS NULL THEN
    RETURN;
  END IF;
  BEGIN
    v_b := pg_catalog.translate(p_curseur, '-_', '+/');
    v_b := v_b || pg_catalog.repeat('=', (4 - pg_catalog.length(v_b) % 4) % 4);
    v_t := pg_catalog.convert_from(pg_catalog.decode(v_b, 'base64'), 'UTF8');
    IF pg_catalog.length(v_t) < 37 OR pg_catalog.substr(v_t, pg_catalog.length(v_t) - 36, 1) <> '|' THEN
      RAISE EXCEPTION 'x';
    END IF;
    cle := pg_catalog.left(v_t, pg_catalog.length(v_t) - 37);
    id := pg_catalog.right(v_t, 36)::uuid;
  EXCEPTION WHEN OTHERS THEN
    RAISE EXCEPTION 'curseur illisible' USING ERRCODE = '22023';
  END;
  RETURN NEXT;
END;
$f$;

-- La classe courte d'un eleve : {id, libelle, numero, enseignant}.
CREATE FUNCTION private.ge_classe_json(p_groupe uuid, p_numero integer, p_masque boolean)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $f$
  SELECT pg_catalog.jsonb_build_object(
           'id', g.id, 'libelle', g.libelle, 'numero', p_numero,
           'enseignant', CASE WHEN g.teacher_id IS NULL OR p_masque THEN NULL
                              ELSE (SELECT pg_catalog.btrim(coalesce(t.first_name, '') || ' ' || coalesce(t.last_name, ''))
                                      FROM public.profiles t WHERE t.id = g.teacher_id) END)
    FROM public.groupes g WHERE g.id = p_groupe;
$f$;

-- La marque de famille : {id, nom, membres, couleur}.
CREATE FUNCTION private.ge_marque_famille(p_foyer uuid, p_masque boolean)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $f$
  SELECT pg_catalog.jsonb_build_object(
           'id', p_foyer,
           'nom', CASE WHEN p_masque THEN NULL
                       ELSE (SELECT pg_catalog.btrim(coalesce(t.first_name, '') || ' ' || coalesce(t.last_name, ''))
                               FROM public.profiles t WHERE t.id = private.ge_titulaire_du_foyer(p_foyer)) END,
           'membres', (SELECT pg_catalog.count(*)::integer FROM public.profiles m
                        WHERE m.household_id = p_foyer AND m.deleted_at IS NULL
                          AND NOT EXISTS (SELECT 1 FROM private.comptes_officiels o WHERE o.profile_id = m.id)),
           'couleur', private.ge_couleur(p_foyer));
$f$;

-- Le depart ouvert d'un eleve : {le, nature} ou NULL.
CREATE FUNCTION private.ge_depart_json(p_eleve uuid)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $f$
  SELECT pg_catalog.jsonb_build_object('le', d.date_effet, 'nature', d.nature)
    FROM public.eleve_departs d
   WHERE d.eleve_id = p_eleve AND d.annule_le IS NULL AND d.reinscrit_le IS NULL
   LIMIT 1;
$f$;

-- Le libelle d'une cible du journal (jamais un identifiant seul).
CREATE FUNCTION private.ge_cible_libelle(p_type text, p_id uuid, p_masque boolean)
RETURNS text
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $f$
  SELECT CASE p_type
    WHEN 'eleve' THEN CASE WHEN p_masque THEN NULL
                           ELSE (SELECT p.first_name FROM public.profiles p WHERE p.id = p_id) END
    WHEN 'classe' THEN (SELECT g.libelle FROM public.groupes g WHERE g.id = p_id)
    WHEN 'demande' THEN (SELECT c.reference FROM public.candidatures c WHERE c.id = p_id)
    ELSE p_type
  END;
$f$;

-- Une ligne du journal, telle que l'ecran la lit.
CREATE FUNCTION private.ge_journal_json(p_id bigint, p_masque boolean)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $f$
  SELECT pg_catalog.jsonb_build_object(
           'id', j.id, 'le', j.cree_le, 'geste', j.geste,
           'par', CASE WHEN p_masque THEN NULL ELSE private.ge_par(j.acteur_id) END,
           'parAgent', j.par_agent,
           'cible', private.ge_cible_libelle(j.cible_type, j.cible_id, p_masque),
           'cibleType', j.cible_type, 'cibleId', j.cible_id,
           'issue', j.issue, 'code', j.code, 'motif', j.motif)
    FROM private.ge_journal j WHERE j.id = p_id;
$f$;

-- ---------------------------------------------------------------------------
-- 2. Lecture : les arrivees (demandes et comptes interrompus)
-- ---------------------------------------------------------------------------
CREATE FUNCTION public.lister_arrivees(
  p_vue text,
  p_recherche text DEFAULT NULL,
  p_filtre jsonb DEFAULT '{}'::jsonb,
  p_curseur text DEFAULT NULL,
  p_taille integer DEFAULT 50)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_acteur uuid := private.exiger_capacite('inscriptions.voir');
  v_contact boolean := coalesce(private.a_capacite('eleves.voir_contact'), false);
  v_masque boolean := public.agent_identite_masquee();
  v_vue text := coalesce(p_vue, 'a_decider');
  v_taille integer := least(greatest(coalesce(p_taille, 50), 1), 100);
  v_rech text := nullif(private.cand_normaliser(p_recherche), '');
  v_filtre jsonb := coalesce(p_filtre, '{}'::jsonb);
  v_type text;
  v_mes boolean := false;
  v_jour date := private.ge_jour();
  v_cle text;
  v_cid uuid;
  v_res jsonb;
BEGIN
  IF v_vue NOT IN ('a_decider', 'a_completer', 'acceptees', 'refusees', 'retirees', 'interrompues', 'toutes') THEN
    RAISE EXCEPTION 'vue inconnue : %', v_vue USING ERRCODE = '22023';
  END IF;
  IF pg_catalog.jsonb_typeof(v_filtre) <> 'object' THEN
    RAISE EXCEPTION 'filtre : un objet est attendu' USING ERRCODE = '22023';
  END IF;
  v_type := v_filtre ->> 'type';
  IF v_type IS NOT NULL AND v_type NOT IN ('famille', 'eleve_adulte') THEN
    RAISE EXCEPTION 'filtre type inconnu : %', v_type USING ERRCODE = '22023';
  END IF;
  BEGIN
    v_mes := coalesce((v_filtre ->> 'mesDossiers')::boolean, false);
  EXCEPTION WHEN OTHERS THEN
    RAISE EXCEPTION 'filtre mesDossiers : un booleen est attendu' USING ERRCODE = '22023';
  END;
  IF pg_catalog.length(coalesce(v_rech, '')) < 2 THEN
    v_rech := NULL;
  END IF;
  SELECT c.cle, c.id INTO v_cle, v_cid FROM private.ge_curseur_lire(p_curseur) c;

  WITH src AS (
    -- Les demandes famille et eleve adulte.
    SELECT c.id AS id, c.id AS demande_id, c.profile_id AS tit_id, c.type_code AS type,
           c.recue_le AS recue, c.reference, c.nom_complet AS nom, c.etape, c.issue, c.version,
           c.derniere_activite AS activite, c.langue,
           CASE WHEN c.issue = 'retiree' THEN 'retirees'
                WHEN c.issue = 'refusee' THEN 'refusees'
                WHEN c.etape = 'confirmee' THEN 'acceptees'
                WHEN c.etape = 'recue' THEN 'a_decider'
                ELSE 'a_completer' END AS vue_ligne,
           CASE WHEN c.issue = 'en_cours' AND c.etape = 'confirmee' THEN
                  EXISTS (SELECT 1 FROM public.candidature_apprenants ap
                           WHERE ap.candidature_id = c.id AND ap.retire_le IS NULL
                             AND NOT EXISTS (SELECT 1 FROM public.groupe_membres m
                                               JOIN public.groupes g ON g.id = m.groupe_id AND g.ended_at IS NULL
                                              WHERE m.student_id = ap.profil_eleve_id AND m.left_at IS NULL))
                ELSE false END AS a_un_sans_classe,
           c.etat AS etat_demande
      FROM public.candidatures c
     WHERE c.type_code IN ('famille', 'eleve_adulte')
       AND v_vue <> 'interrompues'
    UNION ALL
    -- Les comptes commences sans demande, sans eleve.
    SELECT t.id, NULL::uuid, t.id, NULL::text, t.created_at, NULL::text,
           pg_catalog.btrim(coalesce(t.first_name, '') || ' ' || coalesce(t.last_name, '')),
           NULL::text, NULL::text, NULL::integer, t.updated_at, t.langue_communication,
           'interrompues', false, NULL::text
      FROM public.households h
      JOIN public.profiles t ON t.id = private.ge_titulaire_du_foyer(h.id) AND t.deleted_at IS NULL
     WHERE h.deleted_at IS NULL
       AND v_vue IN ('interrompues', 'toutes')
       AND NOT EXISTS (SELECT 1 FROM public.candidatures c
                        WHERE c.type_code IN ('famille', 'eleve_adulte') AND c.profile_id = t.id)
       AND NOT EXISTS (SELECT 1 FROM public.profiles m
                         JOIN public.student_profiles sp ON sp.profile_id = m.id AND sp.deleted_at IS NULL
                        WHERE m.household_id = h.id AND m.deleted_at IS NULL)
       AND NOT EXISTS (SELECT 1 FROM private.comptes_officiels o WHERE o.profile_id = t.id)
  ), f AS (
    SELECT s.*, tp.household_id AS foyer_id, tp.immutable_id AS matricule,
           pg_catalog.to_char(s.recue AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US') AS k,
           pg_catalog.count(*) OVER () AS tot
      FROM src s
      JOIN public.profiles tp ON tp.id = s.tit_id
     WHERE (v_vue = 'toutes'
            OR (v_vue = 'a_decider' AND s.vue_ligne = 'a_decider' AND s.issue = 'en_cours')
            OR (v_vue = 'a_completer' AND s.vue_ligne = 'a_completer' AND s.issue = 'en_cours'
                AND s.etat_demande = 'a_completer')
            OR (v_vue = 'acceptees' AND s.vue_ligne = 'acceptees' AND s.a_un_sans_classe)
            OR (v_vue = 'refusees' AND s.vue_ligne = 'refusees')
            OR (v_vue = 'retirees' AND s.vue_ligne = 'retirees')
            OR (v_vue = 'interrompues' AND s.vue_ligne = 'interrompues'))
       AND (v_type IS NULL OR s.type = v_type)
       AND (NOT v_mes OR EXISTS (SELECT 1 FROM private.foyer_responsables r
                                  WHERE r.foyer_id = tp.household_id AND r.clos_le IS NULL
                                    AND r.responsable_id = v_acteur))
       AND (v_rech IS NULL
            OR pg_catalog.strpos(private.cand_normaliser(s.nom), v_rech) > 0
            OR pg_catalog.strpos(pg_catalog.lower(coalesce(s.reference, '')), v_rech) > 0
            OR pg_catalog.strpos(pg_catalog.lower(coalesce(tp.immutable_id, '')), v_rech) > 0
            OR (s.demande_id IS NOT NULL AND EXISTS (
                  SELECT 1 FROM public.candidature_apprenants ap
                   WHERE ap.candidature_id = s.demande_id AND ap.retire_le IS NULL
                     AND pg_catalog.strpos(private.cand_normaliser(ap.prenom), v_rech) > 0))
            OR CASE WHEN v_contact THEN
                 pg_catalog.strpos(coalesce(private.cand_normaliser(public.courriel_adresse_profil(s.tit_id)), ''),
                                   v_rech) > 0
               ELSE false END)
  ), pg AS (
    SELECT f.*, pg_catalog.row_number() OVER (ORDER BY f.k, f.id) AS rn
      FROM f
     WHERE v_cle IS NULL OR (f.k, f.id) > (v_cle, v_cid)
     ORDER BY f.k, f.id
     LIMIT v_taille + 1
  )
  SELECT pg_catalog.jsonb_build_object(
           'lignes', coalesce(pg_catalog.jsonb_agg(
             pg_catalog.jsonb_build_object(
               'id', x.id,
               'reference', x.reference,
               'type', x.type,
               'nom', CASE WHEN v_masque THEN NULL ELSE x.nom END,
               'courriel', CASE WHEN v_masque OR NOT v_contact THEN NULL
                                ELSE public.courriel_adresse_profil(x.tit_id) END,
               'recueLe', x.recue,
               'derniereActivite', x.activite,
               'etape', x.etape,
               'issue', x.issue,
               'vue', x.vue_ligne,
               'version', x.version,
               'langue', x.langue,
               'foyer', x.foyer_id,
               'responsable', (SELECT pg_catalog.jsonb_build_object(
                                 'id', r.responsable_id,
                                 'nom', CASE WHEN v_masque THEN NULL ELSE private.ge_par(r.responsable_id) END)
                                 FROM private.foyer_responsables r
                                WHERE r.foyer_id = x.foyer_id AND r.clos_le IS NULL),
               'apprenants', CASE WHEN x.demande_id IS NULL THEN '[]'::jsonb ELSE (
                 SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                          'id', ap.id,
                          'prenom', CASE WHEN v_masque THEN NULL ELSE ap.prenom END,
                          'age', ap.age, 'genre', ap.genre,
                          'estTitulaire', ap.est_titulaire, 'niveau', ap.niveau_declare,
                          'objectif', CASE WHEN ap.objectif_priere THEN 'priere_invocations' ELSE ap.objectif END,
                          'moments', ap.moments, 'langue', coalesce(ap.langue_demandee, ap.langue_code),
                          'riwaya', ap.riwaya, 'riwayaAutre', ap.riwaya_autre,
                          'memorise', ap.memorise_quantite, 'juz', pg_catalog.to_jsonb(ap.juz),
                          'sourates', pg_catalog.to_jsonb(ap.sourates),
                          'langueSecours', ap.langue_secours, 'langueAutre', ap.langue_autre,
                          'eleve', CASE WHEN ap.profil_eleve_id IS NULL THEN NULL
                                        ELSE pg_catalog.jsonb_build_object('id', ap.profil_eleve_id,
                                               'phase', CASE WHEN private.ge_est_officiel(ap.profil_eleve_id)
                                                             THEN private.ge_phase(ap.profil_eleve_id, v_jour) END) END,
                          'phase', CASE WHEN ap.profil_eleve_id IS NOT NULL
                                          AND private.ge_est_officiel(ap.profil_eleve_id)
                                        THEN private.ge_phase(ap.profil_eleve_id, v_jour) END,
                          'photo', coalesce((SELECT pr.photo_storage_key IS NOT NULL FROM public.profiles pr
                                              WHERE pr.id = ap.profil_eleve_id), false))
                          ORDER BY ap.rang), '[]'::jsonb)
                   FROM public.candidature_apprenants ap
                  WHERE ap.candidature_id = x.demande_id AND ap.retire_le IS NULL) END,
               'decision', CASE WHEN x.demande_id IS NULL THEN NULL ELSE
                 private.ge_dernier_decideur('demande', x.demande_id,
                   ARRAY['accepter_admission', 'accepter_et_placer', 'refuser_admission', 'annuler_admission',
                         'annuler_refus_admission']) END)
             ORDER BY x.rn) FILTER (WHERE x.rn <= v_taille), '[]'::jsonb),
           'total', (SELECT pg_catalog.count(*)::integer FROM f),
           'suivant', CASE WHEN pg_catalog.bool_or(x.rn > v_taille)
                           THEN (pg_catalog.array_agg(private.ge_curseur_coder(x.k, x.id) ORDER BY x.rn)
                                   FILTER (WHERE x.rn = v_taille))[1] END,
           'taille', v_taille)
    INTO v_res
    FROM pg x;
  RETURN v_res;
END;
$function$;

-- ---------------------------------------------------------------------------
-- 3. Lecture : les eleves (l'effectif officiel)
-- ---------------------------------------------------------------------------
CREATE FUNCTION public.lister_eleves(
  p_vue text,
  p_recherche text DEFAULT NULL,
  p_filtre jsonb DEFAULT '{}'::jsonb,
  p_tri text DEFAULT 'nom',
  p_curseur text DEFAULT NULL,
  p_taille integer DEFAULT 50)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_acteur uuid := private.exiger_capacite('eleves.voir');
  v_contact boolean := coalesce(private.a_capacite('eleves.voir_contact'), false);
  v_masque boolean := public.agent_identite_masquee();
  v_vue text := coalesce(p_vue, 'tous');
  v_tri text := coalesce(p_tri, 'nom');
  v_taille integer := least(greatest(coalesce(p_taille, 50), 1), 100);
  v_rech text := nullif(private.cand_normaliser(p_recherche), '');
  v_filtre jsonb := coalesce(p_filtre, '{}'::jsonb);
  v_type text;
  v_genre text;
  v_signal text;
  v_classe uuid;
  v_foyer uuid;
  v_mes boolean := false;
  v_jour date := private.ge_jour();
  v_cle text;
  v_cid uuid;
  v_res jsonb;
BEGIN
  IF v_vue NOT IN ('tous', 'sans_classe', 'en_classe', 'en_pause', 'suspendus', 'partis') THEN
    RAISE EXCEPTION 'vue inconnue : %', v_vue USING ERRCODE = '22023';
  END IF;
  IF v_tri NOT IN ('nom', 'entree', 'famille') THEN
    RAISE EXCEPTION 'tri inconnu : %', v_tri USING ERRCODE = '22023';
  END IF;
  IF pg_catalog.jsonb_typeof(v_filtre) <> 'object' THEN
    RAISE EXCEPTION 'filtre : un objet est attendu' USING ERRCODE = '22023';
  END IF;
  v_type := v_filtre ->> 'type';
  v_genre := v_filtre ->> 'genre';
  v_signal := v_filtre ->> 'signal';
  IF v_type IS NOT NULL AND v_type NOT IN ('minor', 'autonomous') THEN
    RAISE EXCEPTION 'filtre type inconnu : %', v_type USING ERRCODE = '22023';
  END IF;
  IF v_genre IS NOT NULL AND v_genre NOT IN ('female', 'male') THEN
    RAISE EXCEPTION 'filtre genre inconnu : %', v_genre USING ERRCODE = '22023';
  END IF;
  IF v_signal IS NOT NULL AND v_signal NOT IN ('paiement_retard', 'photo_manquante', 'dossier_incomplet',
       'signalement_ouvert', 'demande_famille', 'depart_prevu', 'absences_repetees', 'evaluation_a_faire',
       'etape_a_confirmer', 'seance_a_rattraper', 'transfert_conseille') THEN
    RAISE EXCEPTION 'filtre signal inconnu : %', v_signal USING ERRCODE = '22023';
  END IF;
  BEGIN
    v_classe := (v_filtre ->> 'classe')::uuid;
    v_foyer := (v_filtre ->> 'foyer')::uuid;
    v_mes := coalesce((v_filtre ->> 'mesDossiers')::boolean, false);
  EXCEPTION WHEN OTHERS THEN
    RAISE EXCEPTION 'filtre : valeur illisible (classe, foyer ou mesDossiers)' USING ERRCODE = '22023';
  END;
  IF pg_catalog.length(coalesce(v_rech, '')) < 2 THEN
    v_rech := NULL;
  END IF;
  SELECT c.cle, c.id INTO v_cle, v_cid FROM private.ge_curseur_lire(p_curseur) c;

  WITH b AS (
    SELECT b.eleve_id AS id, b.foyer_id, b.titulaire_id, b.type,
           p.first_name, p.last_name, p.gender, p.immutable_id, p.photo_storage_key, sp.annee_naissance,
           sp.created_at AS entre, t.first_name AS t_prenom, t.last_name AS t_nom,
           b.phase
      FROM private.ge_eleves_phases(v_jour) b
      JOIN public.profiles p ON p.id = b.eleve_id
      JOIN public.student_profiles sp ON sp.profile_id = b.eleve_id
      LEFT JOIN public.profiles t ON t.id = b.titulaire_id
     WHERE b.officiel
  ), f AS (
    SELECT b.*,
           CASE v_tri
             WHEN 'nom' THEN private.cand_normaliser(coalesce(b.last_name, '') || ' ' || coalesce(b.first_name, ''))
             WHEN 'entree' THEN pg_catalog.lpad(((4102444800000000::bigint)
                                  - (extract(epoch FROM b.entre) * 1000000)::bigint)::text, 20, '0')
             ELSE private.cand_normaliser(coalesce(b.t_nom, '') || ' ' || coalesce(b.t_prenom, '')) || '~'
                  || private.cand_normaliser(coalesce(b.first_name, ''))
           END AS k,
           pg_catalog.count(*) OVER () AS tot
      FROM b
     WHERE (v_vue = 'tous' AND b.phase <> 'parti'
            OR v_vue = 'sans_classe' AND b.phase = 'accepte_sans_classe'
            OR v_vue = 'en_classe' AND b.phase = 'en_classe'
            OR v_vue = 'en_pause' AND b.phase = 'en_pause'
            OR v_vue = 'suspendus' AND b.phase = 'suspendu'
            OR v_vue = 'partis' AND b.phase = 'parti')
       AND (v_type IS NULL OR b.type::text = v_type)
       AND (v_genre IS NULL OR b.gender::text = v_genre)
       AND (v_foyer IS NULL OR b.foyer_id = v_foyer)
       AND (v_classe IS NULL OR EXISTS (SELECT 1 FROM public.groupe_membres m
                                          WHERE m.student_id = b.id AND m.groupe_id = v_classe
                                            AND m.left_at IS NULL))
       AND (v_signal IS NULL OR v_signal = ANY (private.ge_signaux(b.id)))
       AND (NOT v_mes OR EXISTS (SELECT 1 FROM private.foyer_responsables r
                                  WHERE r.foyer_id = b.foyer_id AND r.clos_le IS NULL
                                    AND r.responsable_id = v_acteur))
       AND (v_rech IS NULL
            OR pg_catalog.strpos(private.cand_normaliser(coalesce(b.first_name, '') || ' ' || coalesce(b.last_name, '')),
                                 v_rech) > 0
            OR pg_catalog.strpos(private.cand_normaliser(coalesce(b.t_prenom, '') || ' ' || coalesce(b.t_nom, '')),
                                 v_rech) > 0
            OR pg_catalog.strpos(pg_catalog.lower(coalesce(b.immutable_id, '')), v_rech) > 0
            OR EXISTS (SELECT 1 FROM public.candidatures c
                        WHERE c.type_code IN ('famille', 'eleve_adulte') AND c.profile_id = b.titulaire_id
                          AND pg_catalog.strpos(pg_catalog.lower(c.reference), v_rech) > 0)
            OR CASE WHEN v_contact THEN
                 pg_catalog.strpos(coalesce(private.cand_normaliser(
                                     public.courriel_adresse_profil(b.titulaire_id)), ''), v_rech) > 0
                 OR pg_catalog.strpos(coalesce(private.cand_normaliser(
                                     public.courriel_adresse_profil(b.id)), ''), v_rech) > 0
               ELSE false END)
  ), pg AS (
    SELECT f.*, pg_catalog.row_number() OVER (ORDER BY f.k, f.id) AS rn
      FROM f
     WHERE v_cle IS NULL OR (f.k, f.id) > (v_cle, v_cid)
     ORDER BY f.k, f.id
     LIMIT v_taille + 1
  ), cn AS MATERIALIZED (
    SELECT n.groupe_id, n.numero FROM app_private.classes_numerotees() n
  )
  SELECT pg_catalog.jsonb_build_object(
           'lignes', coalesce(pg_catalog.jsonb_agg(
             pg_catalog.jsonb_build_object(
               'id', x.id,
               'matricule', x.immutable_id,
               'prenom', CASE WHEN v_masque THEN NULL ELSE x.first_name END,
               'nom', CASE WHEN v_masque THEN NULL ELSE x.last_name END,
               'genre', x.gender::text,
               'type', x.type::text,
               'anneeNaissance', x.annee_naissance,
               'photo', x.photo_storage_key IS NOT NULL,
               'phase', x.phase,
               'sousPhase', NULL,
               'signaux', pg_catalog.to_jsonb(private.ge_signaux(x.id)),
               'classe', (SELECT private.ge_classe_json(m.groupe_id, cn.numero, v_masque)
                            FROM public.groupe_membres m
                            JOIN public.groupes g ON g.id = m.groupe_id AND g.ended_at IS NULL
                            LEFT JOIN cn ON cn.groupe_id = g.id
                           WHERE m.student_id = x.id AND m.left_at IS NULL
                           LIMIT 1),
               'famille', CASE WHEN x.foyer_id IS NULL THEN NULL
                               ELSE private.ge_marque_famille(x.foyer_id, v_masque) END,
               'entreLe', x.entre,
               'depart', private.ge_depart_json(x.id))
             ORDER BY x.rn) FILTER (WHERE x.rn <= v_taille), '[]'::jsonb),
           'total', (SELECT pg_catalog.count(*)::integer FROM f),
           'suivant', CASE WHEN pg_catalog.bool_or(x.rn > v_taille)
                           THEN (pg_catalog.array_agg(private.ge_curseur_coder(x.k, x.id) ORDER BY x.rn)
                                   FILTER (WHERE x.rn = v_taille))[1] END,
           'taille', v_taille)
    INTO v_res
    FROM pg x;
  RETURN v_res;
END;
$function$;

-- ---------------------------------------------------------------------------
-- 4. Lecture : les familles
-- ---------------------------------------------------------------------------
CREATE FUNCTION public.lister_familles(
  p_vue text,
  p_recherche text DEFAULT NULL,
  p_filtre jsonb DEFAULT '{}'::jsonb,
  p_curseur text DEFAULT NULL,
  p_taille integer DEFAULT 50)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_acteur uuid := private.exiger_capacite('eleves.voir');
  v_contact boolean := coalesce(private.a_capacite('eleves.voir_contact'), false);
  v_masque boolean := public.agent_identite_masquee();
  v_vue text := coalesce(p_vue, 'actives');
  v_taille integer := least(greatest(coalesce(p_taille, 50), 1), 100);
  v_rech text := nullif(private.cand_normaliser(p_recherche), '');
  v_filtre jsonb := coalesce(p_filtre, '{}'::jsonb);
  v_mes boolean := false;
  v_jour date := private.ge_jour();
  v_cle text;
  v_cid uuid;
  v_res jsonb;
BEGIN
  IF v_vue NOT IN ('actives', 'a_suivre', 'en_demande', 'parties', 'refusees', 'interrompues', 'toutes') THEN
    RAISE EXCEPTION 'vue inconnue : %', v_vue USING ERRCODE = '22023';
  END IF;
  IF pg_catalog.jsonb_typeof(v_filtre) <> 'object' THEN
    RAISE EXCEPTION 'filtre : un objet est attendu' USING ERRCODE = '22023';
  END IF;
  BEGIN
    v_mes := coalesce((v_filtre ->> 'mesDossiers')::boolean, false);
  EXCEPTION WHEN OTHERS THEN
    RAISE EXCEPTION 'filtre mesDossiers : un booleen est attendu' USING ERRCODE = '22023';
  END;
  IF pg_catalog.length(coalesce(v_rech, '')) < 2 THEN
    v_rech := NULL;
  END IF;
  SELECT c.cle, c.id INTO v_cle, v_cid FROM private.ge_curseur_lire(p_curseur) c;

  WITH h AS (
    SELECT hh.id AS id, hh.timezone, e.titulaire_id AS tit_id, e.etat
      FROM public.households hh
      JOIN private.ge_familles_etats(v_jour) e ON e.foyer_id = hh.id
     WHERE hh.deleted_at IS NULL
  ), g AS (
    SELECT h.id, h.timezone, h.tit_id, t.first_name, t.last_name, t.immutable_id, t.langue_communication,
           t.updated_at AS t_maj, h.etat
      FROM h
      JOIN public.profiles t ON t.id = h.tit_id AND t.deleted_at IS NULL
     WHERE NOT EXISTS (SELECT 1 FROM private.comptes_officiels o WHERE o.profile_id = t.id)
  ), f AS (
    SELECT g.*,
           private.cand_normaliser(coalesce(g.last_name, '') || ' ' || coalesce(g.first_name, '')) AS k,
           pg_catalog.count(*) OVER () AS tot
      FROM g
     WHERE (v_vue = 'toutes'
            OR v_vue = 'actives' AND g.etat IN ('active', 'active_signal')
            OR v_vue = 'a_suivre' AND g.etat = 'active_signal'
            OR v_vue = 'en_demande' AND g.etat IN ('demande_envoyee', 'a_completer')
            OR v_vue = 'parties' AND g.etat = 'partie'
            OR v_vue = 'refusees' AND g.etat = 'refusee'
            OR v_vue = 'interrompues' AND g.etat = 'inscription_interrompue')
       AND (NOT v_mes OR EXISTS (SELECT 1 FROM private.foyer_responsables r
                                  WHERE r.foyer_id = g.id AND r.clos_le IS NULL AND r.responsable_id = v_acteur))
       AND (v_rech IS NULL
            OR pg_catalog.strpos(private.cand_normaliser(coalesce(g.first_name, '') || ' ' || coalesce(g.last_name, '')),
                                 v_rech) > 0
            OR EXISTS (SELECT 1 FROM public.profiles m
                        WHERE m.household_id = g.id AND m.deleted_at IS NULL
                          AND (pg_catalog.strpos(private.cand_normaliser(
                                 coalesce(m.first_name, '') || ' ' || coalesce(m.last_name, '')), v_rech) > 0
                               OR pg_catalog.strpos(pg_catalog.lower(coalesce(m.immutable_id, '')), v_rech) > 0))
            OR EXISTS (SELECT 1 FROM public.candidatures c
                        WHERE c.type_code IN ('famille', 'eleve_adulte') AND c.profile_id = g.tit_id
                          AND pg_catalog.strpos(pg_catalog.lower(c.reference), v_rech) > 0)
            OR CASE WHEN v_contact THEN
                 pg_catalog.strpos(coalesce(private.cand_normaliser(
                                     public.courriel_adresse_profil(g.tit_id)), ''), v_rech) > 0
               ELSE false END)
  ), pg AS (
    SELECT f.*, pg_catalog.row_number() OVER (ORDER BY f.k, f.id) AS rn
      FROM f
     WHERE v_cle IS NULL OR (f.k, f.id) > (v_cle, v_cid)
     ORDER BY f.k, f.id
     LIMIT v_taille + 1
  )
  SELECT pg_catalog.jsonb_build_object(
           'lignes', coalesce(pg_catalog.jsonb_agg(
             pg_catalog.jsonb_build_object(
               'id', x.id,
               'nom', CASE WHEN v_masque THEN NULL
                           ELSE pg_catalog.btrim(coalesce(x.first_name, '') || ' ' || coalesce(x.last_name, '')) END,
               'etat', x.etat,
               'titulaire', pg_catalog.jsonb_build_object(
                  'id', x.tit_id,
                  'prenom', CASE WHEN v_masque THEN NULL ELSE x.first_name END,
                  'nom', CASE WHEN v_masque THEN NULL ELSE x.last_name END),
               'secondAdulte', EXISTS (SELECT 1 FROM public.profiles s
                                        WHERE s.household_id = x.id AND s.role = 'guardian'
                                          AND s.deleted_at IS NULL AND s.id <> x.tit_id),
               'eleves', (SELECT pg_catalog.count(*)::integer FROM public.profiles m
                            JOIN public.student_profiles sp ON sp.profile_id = m.id AND sp.deleted_at IS NULL
                           WHERE m.household_id = x.id AND m.deleted_at IS NULL
                             AND private.ge_est_officiel(m.id)),
               'elevesActifs', (SELECT pg_catalog.count(*)::integer FROM public.profiles m
                                  JOIN public.student_profiles sp ON sp.profile_id = m.id AND sp.deleted_at IS NULL
                                 WHERE m.household_id = x.id AND m.deleted_at IS NULL
                                   AND private.ge_est_officiel(m.id)
                                   AND private.ge_phase(m.id, v_jour) <> 'parti'),
               'signaux', (SELECT coalesce(pg_catalog.jsonb_agg(DISTINCT s.sig), '[]'::jsonb)
                             FROM public.profiles m
                             JOIN public.student_profiles sp ON sp.profile_id = m.id AND sp.deleted_at IS NULL
                             CROSS JOIN LATERAL pg_catalog.unnest(private.ge_signaux(m.id)) AS s(sig)
                            WHERE m.household_id = x.id AND m.deleted_at IS NULL
                              AND private.ge_est_officiel(m.id)
                              AND private.ge_phase(m.id, v_jour) <> 'parti'),
               'dette', EXISTS (SELECT 1 FROM public.dettes_famille df
                                 WHERE df.household_id = x.id AND df.reglee_le IS NULL),
               'langue', x.langue_communication,
               'fuseau', x.timezone,
               'couleur', private.ge_couleur(x.id),
               'responsable', (SELECT pg_catalog.jsonb_build_object(
                                 'id', r.responsable_id,
                                 'nom', CASE WHEN v_masque THEN NULL ELSE private.ge_par(r.responsable_id) END)
                                 FROM private.foyer_responsables r
                                WHERE r.foyer_id = x.id AND r.clos_le IS NULL),
               'derniereActivite', coalesce((SELECT c.derniere_activite FROM public.candidatures c
                                              WHERE c.type_code IN ('famille', 'eleve_adulte')
                                                AND c.profile_id = x.tit_id
                                              ORDER BY c.recue_le DESC, c.id DESC LIMIT 1), x.t_maj))
             ORDER BY x.rn) FILTER (WHERE x.rn <= v_taille), '[]'::jsonb),
           'total', (SELECT pg_catalog.count(*)::integer FROM f),
           'suivant', CASE WHEN pg_catalog.bool_or(x.rn > v_taille)
                           THEN (pg_catalog.array_agg(private.ge_curseur_coder(x.k, x.id) ORDER BY x.rn)
                                   FILTER (WHERE x.rn = v_taille))[1] END,
           'taille', v_taille)
    INTO v_res
    FROM pg x;
  RETURN v_res;
END;
$function$;

-- ---------------------------------------------------------------------------
-- 5. Lecture : une famille et son arbre (DECISIONS F5)
-- ---------------------------------------------------------------------------
CREATE FUNCTION public.lire_famille(p_foyer uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_acteur uuid := private.exiger_capacite('eleves.voir');
  v_contact boolean := coalesce(private.a_capacite('eleves.voir_contact'), false);
  v_masque boolean := public.agent_identite_masquee();
  v_jour date := private.ge_jour();
  v_h public.households%ROWTYPE;
  v_tit uuid;
  t public.profiles%ROWTYPE;
  v_second public.profiles%ROWTYPE;
  v_demande public.candidatures%ROWTYPE;
  v_inv public.invitations_foyer%ROWTYPE;
  v_courriel text;
  v_whatsapp text;
  v_tit_json jsonb;
  v_second_json jsonb := NULL;
  v_enfants jsonb;
  v_autres jsonb;
  v_demande_json jsonb := NULL;
  v_echanges jsonb;
  v_journal jsonb;
  v_resp jsonb := NULL;
  v_tit_eleve jsonb := NULL;
BEGIN
  IF p_foyer IS NULL THEN
    RETURN NULL;
  END IF;
  SELECT * INTO v_h FROM public.households x WHERE x.id = p_foyer AND x.deleted_at IS NULL;
  IF NOT FOUND THEN
    RETURN NULL;
  END IF;
  v_tit := private.ge_titulaire_du_foyer(p_foyer);
  IF v_tit IS NULL THEN
    RETURN NULL;
  END IF;
  SELECT * INTO t FROM public.profiles x WHERE x.id = v_tit;

  SELECT * INTO v_demande FROM public.candidatures c
   WHERE c.type_code IN ('famille', 'eleve_adulte') AND c.profile_id = v_tit
   ORDER BY c.recue_le DESC, c.id DESC LIMIT 1;
  IF v_demande.id IS NOT NULL THEN
    v_demande_json := pg_catalog.jsonb_build_object('id', v_demande.id, 'reference', v_demande.reference,
      'etape', v_demande.etape, 'issue', v_demande.issue, 'version', v_demande.version);
  END IF;

  -- Les coordonnees : seulement avec la capacite, jamais sous masquage ; la lecture est tracee.
  IF v_contact AND NOT v_masque THEN
    v_courriel := public.courriel_adresse_profil(v_tit);
    IF v_demande.id IS NOT NULL THEN
      SELECT k.telephone INTO v_whatsapp FROM public.candidature_contacts k WHERE k.candidature_id = v_demande.id;
    END IF;
    IF v_courriel IS NOT NULL OR v_whatsapp IS NOT NULL THEN
      PERFORM public.log_sensitive_access('famille_contact_lu', 'households', p_foyer::text,
        pg_catalog.jsonb_build_object('champs', pg_catalog.jsonb_build_array('courriel', 'whatsapp')));
    END IF;
  END IF;

  -- Le titulaire (et son profil d'eleve s'il apprend : dans son noeud, jamais recopie parmi les enfants).
  IF EXISTS (SELECT 1 FROM public.student_profiles sp WHERE sp.profile_id = v_tit AND sp.deleted_at IS NULL) THEN
    v_tit_eleve := pg_catalog.jsonb_build_object(
      'id', v_tit,
      'phase', CASE WHEN private.ge_est_officiel(v_tit) THEN private.ge_phase(v_tit, v_jour) END,
      'signaux', pg_catalog.to_jsonb(private.ge_signaux(v_tit)),
      'classe', (SELECT pg_catalog.jsonb_build_object('id', g.id, 'libelle', g.libelle)
                   FROM public.groupe_membres m
                   JOIN public.groupes g ON g.id = m.groupe_id AND g.ended_at IS NULL
                  WHERE m.student_id = v_tit AND m.left_at IS NULL LIMIT 1));
  END IF;
  v_tit_json := pg_catalog.jsonb_build_object(
    'id', t.id, 'matricule', t.immutable_id,
    'prenom', CASE WHEN v_masque THEN NULL ELSE t.first_name END,
    'nom', CASE WHEN v_masque THEN NULL ELSE t.last_name END,
    'genre', t.gender::text,
    'courriel', v_courriel, 'whatsapp', v_whatsapp,
    'compte', t.account_status::text,
    'apprend', v_tit_eleve IS NOT NULL,
    'eleve', v_tit_eleve);

  -- Le second adulte (ou l'invitation en cours, sans courriel).
  SELECT * INTO v_second FROM public.profiles s
   WHERE s.household_id = p_foyer AND s.role = 'guardian' AND s.deleted_at IS NULL AND s.id <> v_tit
   ORDER BY s.created_at, s.id LIMIT 1;
  SELECT * INTO v_inv FROM public.invitations_foyer i
   WHERE i.foyer_id = p_foyer AND i.statut = 'en_attente' AND i.expire_le > pg_catalog.now()
   ORDER BY i.created_at DESC LIMIT 1;
  IF v_second.id IS NOT NULL OR v_inv.id IS NOT NULL THEN
    v_second_json := pg_catalog.jsonb_build_object(
      'id', v_second.id,
      'prenom', CASE WHEN v_masque THEN NULL ELSE v_second.first_name END,
      'nom', CASE WHEN v_masque THEN NULL ELSE v_second.last_name END,
      'compte', v_second.account_status::text,
      'invitation', CASE WHEN v_second.id IS NULL AND v_inv.id IS NOT NULL
                         THEN pg_catalog.jsonb_build_object('statut', v_inv.statut, 'expireLe', v_inv.expire_le)
                         ELSE NULL END);
  END IF;

  -- Les enfants (eleves mineurs) et les autres adultes qui apprennent.
  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
           'id', m.id, 'matricule', m.immutable_id,
           'prenom', CASE WHEN v_masque THEN NULL ELSE m.first_name END,
           'nom', CASE WHEN v_masque THEN NULL ELSE m.last_name END,
           'genre', m.gender::text, 'anneeNaissance', sp.annee_naissance,
           'photo', m.photo_storage_key IS NOT NULL,
           'officiel', private.ge_est_officiel(m.id),
           'phase', CASE WHEN private.ge_est_officiel(m.id) THEN private.ge_phase(m.id, v_jour) END,
           'signaux', pg_catalog.to_jsonb(private.ge_signaux(m.id)),
           'classe', (SELECT pg_catalog.jsonb_build_object('id', g.id, 'libelle', g.libelle)
                        FROM public.groupe_membres gm
                        JOIN public.groupes g ON g.id = gm.groupe_id AND g.ended_at IS NULL
                       WHERE gm.student_id = m.id AND gm.left_at IS NULL LIMIT 1),
           'depart', private.ge_depart_json(m.id)) ORDER BY m.created_at, m.id), '[]'::jsonb)
    INTO v_enfants
    FROM public.profiles m
    JOIN public.student_profiles sp ON sp.profile_id = m.id AND sp.deleted_at IS NULL
   WHERE m.household_id = p_foyer AND m.deleted_at IS NULL AND m.id <> v_tit
     AND sp.student_type = 'minor'
     AND NOT EXISTS (SELECT 1 FROM private.comptes_officiels o WHERE o.profile_id = m.id);

  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
           'id', m.id, 'matricule', m.immutable_id,
           'prenom', CASE WHEN v_masque THEN NULL ELSE m.first_name END,
           'nom', CASE WHEN v_masque THEN NULL ELSE m.last_name END,
           'genre', m.gender::text,
           'phase', CASE WHEN private.ge_est_officiel(m.id) THEN private.ge_phase(m.id, v_jour) END,
           'signaux', pg_catalog.to_jsonb(private.ge_signaux(m.id))) ORDER BY m.created_at, m.id), '[]'::jsonb)
    INTO v_autres
    FROM public.profiles m
    JOIN public.student_profiles sp ON sp.profile_id = m.id AND sp.deleted_at IS NULL
   WHERE m.household_id = p_foyer AND m.deleted_at IS NULL AND m.id <> v_tit
     AND m.id IS DISTINCT FROM v_second.id AND sp.student_type = 'autonomous'
     AND NOT EXISTS (SELECT 1 FROM private.comptes_officiels o WHERE o.profile_id = m.id);

  SELECT pg_catalog.jsonb_build_object('id', r.responsable_id,
           'nom', CASE WHEN v_masque THEN NULL ELSE private.ge_par(r.responsable_id) END)
    INTO v_resp
    FROM private.foyer_responsables r WHERE r.foyer_id = p_foyer AND r.clos_le IS NULL;

  -- Les echanges enseignant-famille (C1) : le nombre et la date, JAMAIS le texte.
  SELECT pg_catalog.jsonb_build_object('nombre', pg_catalog.count(m.id)::integer,
                                       'dernierLe', pg_catalog.max(m.envoye_le))
    INTO v_echanges
    FROM public.com_fils f
    JOIN public.com_messages m ON m.fil_id = f.id
   WHERE f.type_objet = 'classe'
     AND ((((f.partie_a_nature = 'foyer' AND f.partie_a_id = p_foyer)
            OR (f.partie_a_nature = 'profil' AND f.partie_a_id IN
                (SELECT x.id FROM public.profiles x WHERE x.household_id = p_foyer)))
           AND f.partie_b_nature = 'profil'
           AND f.partie_b_id NOT IN (SELECT x.id FROM public.profiles x WHERE x.household_id = p_foyer))
          OR (f.partie_b_nature = 'profil'
              AND f.partie_b_id IN (SELECT x.id FROM public.profiles x WHERE x.household_id = p_foyer)
              AND f.partie_a_nature = 'profil'
              AND f.partie_a_id NOT IN (SELECT x.id FROM public.profiles x WHERE x.household_id = p_foyer)));

  SELECT coalesce(pg_catalog.jsonb_agg(private.ge_journal_json(j.id, v_masque) ORDER BY j.cree_le DESC, j.id DESC),
                  '[]'::jsonb)
    INTO v_journal
    FROM (SELECT x.id, x.cree_le FROM private.ge_journal x WHERE x.foyer_id = p_foyer
           ORDER BY x.cree_le DESC, x.id DESC LIMIT 20) j;

  RETURN pg_catalog.jsonb_build_object(
    'id', p_foyer,
    'nom', CASE WHEN v_masque THEN NULL
                ELSE pg_catalog.btrim(coalesce(t.first_name, '') || ' ' || coalesce(t.last_name, '')) END,
    'etat', private.ge_etat_famille(p_foyer, v_jour),
    'langue', t.langue_communication,
    'fuseau', v_h.timezone,
    'couleur', private.ge_couleur(p_foyer),
    'responsable', v_resp,
    'titulaire', v_tit_json,
    'secondAdulte', v_second_json,
    'enfants', v_enfants,
    'autresAdultes', v_autres,
    'demande', v_demande_json,
    'argent', NULL,
    'echangesEnseignant', v_echanges,
    'journal', v_journal);
END;
$function$;

-- ---------------------------------------------------------------------------
-- 6. Lecture : les compteurs, en un appel
-- ---------------------------------------------------------------------------
CREATE FUNCTION public.compteurs_gestion_eleves()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_acteur uuid;
  v_insc boolean := coalesce(private.a_capacite('inscriptions.voir'), false);
  v_el boolean := coalesce(private.a_capacite('eleves.voir'), false);
  v_cl boolean := coalesce(private.a_capacite('classes.voir'), false);
  v_jour date := private.ge_jour();
  v_ins jsonb := NULL;
  v_ele jsonb := NULL;
  v_cla jsonb := NULL;
  v_mes integer := 0;
BEGIN
  IF NOT (v_insc OR v_el OR v_cl) THEN
    RAISE EXCEPTION 'capacite requise : inscriptions.voir, eleves.voir ou classes.voir' USING ERRCODE = '42501';
  END IF;
  SELECT a.profile_id INTO v_acteur FROM private.ge_acteur() a;

  IF v_insc THEN
    v_ins := pg_catalog.jsonb_build_object(
      'aDecider', (SELECT pg_catalog.count(*)::integer FROM public.candidatures c
                    WHERE c.type_code IN ('famille', 'eleve_adulte') AND c.issue = 'en_cours' AND c.etape = 'recue'),
      'aCompleter', (SELECT pg_catalog.count(*)::integer FROM public.candidatures c
                      WHERE c.type_code IN ('famille', 'eleve_adulte') AND c.issue = 'en_cours'
                        AND c.etape = 'prequalification' AND c.etat = 'a_completer'),
      'interrompues', (SELECT pg_catalog.count(*)::integer
                         FROM public.households h
                         JOIN public.profiles t ON t.id = private.ge_titulaire_du_foyer(h.id) AND t.deleted_at IS NULL
                        WHERE h.deleted_at IS NULL
                          AND NOT EXISTS (SELECT 1 FROM public.candidatures c
                                           WHERE c.type_code IN ('famille', 'eleve_adulte') AND c.profile_id = t.id)
                          AND NOT EXISTS (SELECT 1 FROM public.profiles m
                                            JOIN public.student_profiles sp ON sp.profile_id = m.id AND sp.deleted_at IS NULL
                                           WHERE m.household_id = h.id AND m.deleted_at IS NULL)
                          AND NOT EXISTS (SELECT 1 FROM private.comptes_officiels o WHERE o.profile_id = t.id)));
  END IF;

  IF v_el THEN
    SELECT pg_catalog.jsonb_build_object(
             'sansClasse', pg_catalog.count(*) FILTER (WHERE e.phase = 'accepte_sans_classe')::integer,
             'enPause', pg_catalog.count(*) FILTER (WHERE e.phase = 'en_pause')::integer,
             'suspendus', pg_catalog.count(*) FILTER (WHERE e.phase = 'suspendu')::integer,
             'aSuivre', pg_catalog.count(*) FILTER (WHERE e.phase <> 'parti' AND sg.eleve_id IS NOT NULL)::integer)
      INTO v_ele
      FROM private.ge_eleves_phases(v_jour) e
      LEFT JOIN private.ge_signalees(v_jour) sg ON sg.eleve_id = e.eleve_id
     WHERE e.officiel;
  END IF;

  IF v_cl THEN
    v_cla := pg_catalog.jsonb_build_object('aOuvrir', NULL, 'seancesReportees', NULL);
  END IF;

  SELECT pg_catalog.count(*)::integer INTO v_mes
    FROM private.foyer_responsables r WHERE r.responsable_id = v_acteur AND r.clos_le IS NULL;

  RETURN pg_catalog.jsonb_build_object(
    'inscriptions', v_ins, 'eleves', v_ele, 'classes', v_cla,
    'mesDossiers', coalesce(v_mes, 0), 'calculeLe', pg_catalog.clock_timestamp());
END;
$function$;

-- ---------------------------------------------------------------------------
-- 7. Lecture : le journal des gestes d'une cible
-- ---------------------------------------------------------------------------
CREATE FUNCTION public.journal_gestes(
  p_cible_type text,
  p_cible_id uuid,
  p_curseur text DEFAULT NULL,
  p_taille integer DEFAULT 50)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_acteur uuid := private.exiger_capacite('eleves.voir');
  v_masque boolean := public.agent_identite_masquee();
  v_taille integer := least(greatest(coalesce(p_taille, 50), 1), 100);
  v_cle text;
  v_cid uuid;
  v_max bigint;
  v_res jsonb;
BEGIN
  IF p_cible_type IS NULL OR p_cible_type NOT IN ('eleve', 'foyer', 'demande', 'classe') THEN
    RAISE EXCEPTION 'cible inconnue : eleve, foyer, demande ou classe' USING ERRCODE = '22023';
  END IF;
  IF p_cible_id IS NULL THEN
    RAISE EXCEPTION 'cible requise' USING ERRCODE = '22023';
  END IF;
  SELECT c.cle, c.id INTO v_cle, v_cid FROM private.ge_curseur_lire(p_curseur) c;
  IF v_cle IS NOT NULL THEN
    BEGIN
      v_max := v_cle::bigint;
    EXCEPTION WHEN OTHERS THEN
      RAISE EXCEPTION 'curseur illisible' USING ERRCODE = '22023';
    END;
  END IF;

  WITH f AS (
    SELECT j.id, j.cree_le,
           pg_catalog.count(*) OVER () AS tot
      FROM private.ge_journal j
     WHERE (j.cible_type = p_cible_type AND j.cible_id = p_cible_id)
        OR (p_cible_type = 'foyer' AND j.foyer_id = p_cible_id)
  ), pg AS (
    SELECT f.*, pg_catalog.row_number() OVER (ORDER BY f.id DESC) AS rn
      FROM f
     WHERE v_max IS NULL OR f.id < v_max
     ORDER BY f.id DESC
     LIMIT v_taille + 1
  )
  SELECT pg_catalog.jsonb_build_object(
           'lignes', coalesce(pg_catalog.jsonb_agg(private.ge_journal_json(x.id, v_masque) ORDER BY x.rn)
                                FILTER (WHERE x.rn <= v_taille), '[]'::jsonb),
           'total', (SELECT pg_catalog.count(*)::integer FROM f),
           'suivant', CASE WHEN pg_catalog.bool_or(x.rn > v_taille)
                           THEN (pg_catalog.array_agg(private.ge_curseur_coder(x.id::text,
                                   '00000000-0000-0000-0000-000000000000'::uuid) ORDER BY x.rn)
                                   FILTER (WHERE x.rn = v_taille))[1] END,
           'taille', v_taille)
    INTO v_res
    FROM pg x;
  RETURN v_res;
END;
$function$;

-- ---------------------------------------------------------------------------
-- 8. Retouches par ancrage (une ancre trouvee une seule fois, sinon la migration s'arrete)
-- ---------------------------------------------------------------------------

-- 8.1 fiche_eleve_direction : garde par capacite, et courriel et telephone du tuteur sans `eleves.voir_contact`.
DO $fiche$
DECLARE
  v_f pg_catalog.regprocedure := 'public.fiche_eleve_direction(uuid)'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  v_def := pg_temp.remplacer(v_def,
    'IF NOT coalesce(public.app_role() = ''admin'' AND public.app_account_valid(), false) THEN',
    'IF NOT coalesce(private.a_capacite(''eleves.voir''), false) THEN',
    'fiche.garde');
  v_def := pg_temp.remplacer(v_def,
    'v_cacher_dates boolean := false;',
    'v_cacher_dates boolean := false;
  v_contact boolean := coalesce(private.a_capacite(''eleves.voir_contact''), false);',
    'fiche.declaration');
  v_def := pg_temp.remplacer(v_def,
    '''courriel'', CASE WHEN v_masque THEN NULL',
    '''courriel'', CASE WHEN v_masque OR NOT v_contact THEN NULL',
    'fiche.courriel');
  v_def := pg_temp.remplacer(v_def,
    '''telephone'', CASE WHEN v_masque THEN NULL',
    '''telephone'', CASE WHEN v_masque OR NOT v_contact THEN NULL',
    'fiche.telephone');
  EXECUTE v_def;
  COMMENT ON FUNCTION public.fiche_eleve_direction(uuid) IS
    'V1-S-PERSONNES: guard_type=CAPACITE:eleves.voir; courriel et telephone du tuteur : CAPACITE:eleves.voir_contact; owner=postgres; search_path=""; reviewer=Claude a relire; date=2026-11-29. Etait ADMIN_ONLY (FICHE-ELEVE-DIRECTION, 22/11/2026).';
END
$fiche$;

-- 8.2 whatsapp_famille_direction : `eleves.voir_contact` ou `inscriptions.contacter`.
DO $whatsapp$
DECLARE
  v_f pg_catalog.regprocedure := 'public.whatsapp_famille_direction(uuid,uuid)'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  v_def := pg_temp.remplacer(v_def,
    'IF NOT coalesce(public.app_role() = ''admin'' AND public.app_account_valid(), false) THEN',
    'IF NOT coalesce(private.a_capacite(''eleves.voir_contact'') OR private.a_capacite(''inscriptions.contacter''), false) THEN',
    'whatsapp.garde');
  EXECUTE v_def;
  COMMENT ON FUNCTION public.whatsapp_famille_direction(uuid, uuid) IS
    'V1-S-PERSONNES: guard_type=CAPACITE:eleves.voir_contact|inscriptions.contacter; owner=postgres; search_path=""; reviewer=Claude a relire; date=2026-11-29. Etait ADMIN_ONLY (WHATSAPP-FAMILLE, 23/11/2026).';
END
$whatsapp$;

-- 8.3 lister_demandes_admission : obsolete, gardee en base (aucune suppression). Son commentaire en porte la mention.
DO $obsolete$
DECLARE
  v_f pg_catalog.regprocedure := 'public.lister_demandes_admission(text,text,integer)'::pg_catalog.regprocedure;
  v_com text := coalesce(pg_catalog.obj_description(v_f, 'pg_proc'), '');
BEGIN
  IF pg_catalog.strpos(v_com, 'OBSOLETE: remplacee par lister_arrivees') = 0 THEN
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v_f,
      'OBSOLETE: remplacee par lister_arrivees (V1-S-PERSONNES, 2026-11-29). ' || v_com);
  END IF;
END
$obsolete$;

-- ---------------------------------------------------------------------------
-- 9. Le dossier de l'eleve : une seule lecture pour l'ecran
-- ---------------------------------------------------------------------------
CREATE FUNCTION public.dossier_eleve(p_eleve uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_fiche jsonb;
  v_masque boolean := public.agent_identite_masquee();
  v_jour date := private.ge_jour();
  v_foyer uuid;
  v_officiel boolean;
  v_annee smallint;
  v_journal jsonb;
BEGIN
  v_fiche := public.fiche_eleve_direction(p_eleve);
  IF v_fiche IS NULL THEN
    RETURN NULL;
  END IF;
  SELECT p.household_id, sp.annee_naissance INTO v_foyer, v_annee
    FROM public.profiles p JOIN public.student_profiles sp ON sp.profile_id = p.id
   WHERE p.id = p_eleve;
  v_officiel := private.ge_est_officiel(p_eleve);
  SELECT coalesce(pg_catalog.jsonb_agg(private.ge_journal_json(j.id, v_masque) ORDER BY j.cree_le DESC, j.id DESC),
                  '[]'::jsonb)
    INTO v_journal
    FROM (SELECT x.id, x.cree_le FROM private.ge_journal x
           WHERE x.cible_type = 'eleve' AND x.cible_id = p_eleve
           ORDER BY x.cree_le DESC, x.id DESC LIMIT 20) j;
  RETURN v_fiche || pg_catalog.jsonb_build_object(
    'phase', CASE WHEN v_officiel THEN private.ge_phase(p_eleve, v_jour) END,
    'sousPhase', NULL,
    'signaux', pg_catalog.to_jsonb(private.ge_signaux(p_eleve)),
    'famille', CASE WHEN v_foyer IS NULL THEN NULL ELSE
                 private.ge_marque_famille(v_foyer, v_masque)
                 || pg_catalog.jsonb_build_object('etat', private.ge_etat_famille(v_foyer, v_jour)) END,
    'depart', private.ge_depart_json(p_eleve),
    'anneeNaissance', v_annee,
    'journal', v_journal);
END;
$function$;

-- ---------------------------------------------------------------------------
-- 10. Droits, commentaires, catalogue des gestes
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_priv text[] := ARRAY[
    'private.ge_jour()', 'private.ge_titulaire_du_foyer(uuid)', 'private.ge_foyer_accepte(uuid)',
    'private.ge_eleves_base()', 'private.ge_est_officiel(uuid)', 'private.ge_phase(uuid,date)',
    'private.ge_signaux(uuid)', 'private.ge_en_retard(uuid)', 'private.ge_etat_famille(uuid,date)', 'private.ge_couleur(uuid)',
    'private.ge_eleves_phases(date)', 'private.ge_signalees(date)', 'private.ge_familles_etats(date)',
    'private.ge_par(uuid)', 'private.ge_curseur_coder(text,uuid)', 'private.ge_curseur_lire(text)',
    'private.ge_classe_json(uuid,integer,boolean)', 'private.ge_marque_famille(uuid,boolean)',
    'private.ge_depart_json(uuid)', 'private.ge_cible_libelle(text,uuid,boolean)',
    'private.ge_journal_json(bigint,boolean)'];
  v_pub text[] := ARRAY[
    'public.lister_arrivees(text,text,jsonb,text,integer)',
    'public.lister_eleves(text,text,jsonb,text,text,integer)',
    'public.lister_familles(text,text,jsonb,text,integer)',
    'public.lire_famille(uuid)',
    'public.compteurs_gestion_eleves()',
    'public.journal_gestes(text,uuid,text,integer)',
    'public.dossier_eleve(uuid)'];
  s text;
BEGIN
  FOREACH s IN ARRAY v_priv LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', s);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role, agent_ro', s);
  END LOOP;
  FOREACH s IN ARRAY v_pub LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', s);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, service_role, agent_ro', s);
    EXECUTE pg_catalog.format('GRANT EXECUTE ON FUNCTION %s TO authenticated', s);
  END LOOP;
END
$droits$;

COMMENT ON FUNCTION public.lister_arrivees(text, text, jsonb, text, integer) IS
  'V1-S-PERSONNES: guard_type=CAPACITE:inscriptions.voir; courriel : CAPACITE:eleves.voir_contact; owner=postgres; search_path=""; STABLE; date=2026-11-29. Liste a curseur des demandes famille et eleve adulte et des comptes interrompus.';
COMMENT ON FUNCTION public.lister_eleves(text, text, jsonb, text, text, integer) IS
  'V1-S-PERSONNES: guard_type=CAPACITE:eleves.voir; courriel (recherche) : CAPACITE:eleves.voir_contact; owner=postgres; search_path=""; STABLE; date=2026-11-29. Liste a curseur de l''effectif officiel, avec phase et signaux.';
COMMENT ON FUNCTION public.lister_familles(text, text, jsonb, text, integer) IS
  'V1-S-PERSONNES: guard_type=CAPACITE:eleves.voir; courriel (recherche) : CAPACITE:eleves.voir_contact; owner=postgres; search_path=""; STABLE; date=2026-11-29. Liste a curseur des familles, avec leur etat.';
COMMENT ON FUNCTION public.lire_famille(uuid) IS
  'V1-S-PERSONNES: guard_type=CAPACITE:eleves.voir; courriel et whatsapp : CAPACITE:eleves.voir_contact (lecture tracee); owner=postgres; search_path=""; STABLE; date=2026-11-29. L''arbre d''une famille (DECISIONS F5).';
COMMENT ON FUNCTION public.compteurs_gestion_eleves() IS
  'V1-S-PERSONNES: guard_type=CAPACITE:inscriptions.voir|eleves.voir|classes.voir (une au moins) ; owner=postgres; search_path=""; STABLE; date=2026-11-29. Les compteurs de la barre laterale, en un appel.';
COMMENT ON FUNCTION public.journal_gestes(text, uuid, text, integer) IS
  'V1-S-PERSONNES: guard_type=CAPACITE:eleves.voir; owner=postgres; search_path=""; STABLE; date=2026-11-29. Le journal des gestes d''une cible, a curseur.';
COMMENT ON FUNCTION public.dossier_eleve(uuid) IS
  'V1-S-PERSONNES: guard_type=CAPACITE:eleves.voir; owner=postgres; search_path=""; STABLE; date=2026-11-29. fiche_eleve_direction + phase, signaux, famille, depart, journal : une seule lecture pour l''ecran.';

INSERT INTO private.gestes_catalogue (nom, capacite, rubrique, description, parametres, lecture, agent, lot)
VALUES
  ('lister_arrivees', 'inscriptions.voir', 'inscriptions',
   'Lister les demandes d''inscription et les inscriptions interrompues, par vue, avec recherche et curseur',
   '[{"nom":"p_vue","type":"text","requis":true,"sens":"a_decider, a_completer, acceptees, refusees, retirees, interrompues ou toutes"},{"nom":"p_recherche","type":"text","requis":false,"sens":"nom, courriel, matricule ou reference"},{"nom":"p_filtre","type":"jsonb","requis":false,"sens":"type (famille ou eleve_adulte), mesDossiers"},{"nom":"p_curseur","type":"text","requis":false,"sens":"curseur de la page suivante"},{"nom":"p_taille","type":"integer","requis":false,"sens":"1 a 100, 50 par defaut"}]'::jsonb,
   true, 'agir', 'V1-S-PERSONNES'),
  ('lister_eleves', 'eleves.voir', 'eleves',
   'Lister les eleves de l''effectif officiel, par phase, avec signaux, recherche et curseur',
   '[{"nom":"p_vue","type":"text","requis":true,"sens":"tous, sans_classe, en_classe, en_pause, suspendus ou partis"},{"nom":"p_recherche","type":"text","requis":false,"sens":"nom, courriel, matricule ou reference"},{"nom":"p_filtre","type":"jsonb","requis":false,"sens":"type, genre, signal, classe, foyer, mesDossiers"},{"nom":"p_tri","type":"text","requis":false,"sens":"nom, entree ou famille"},{"nom":"p_curseur","type":"text","requis":false,"sens":"curseur de la page suivante"},{"nom":"p_taille","type":"integer","requis":false,"sens":"1 a 100, 50 par defaut"}]'::jsonb,
   true, 'agir', 'V1-S-PERSONNES'),
  ('lister_familles', 'eleves.voir', 'eleves',
   'Lister les familles, par etat, avec recherche et curseur',
   '[{"nom":"p_vue","type":"text","requis":true,"sens":"actives, a_suivre, en_demande, parties, refusees, interrompues ou toutes"},{"nom":"p_recherche","type":"text","requis":false,"sens":"nom, courriel, matricule ou reference"},{"nom":"p_filtre","type":"jsonb","requis":false,"sens":"mesDossiers"},{"nom":"p_curseur","type":"text","requis":false,"sens":"curseur de la page suivante"},{"nom":"p_taille","type":"integer","requis":false,"sens":"1 a 100, 50 par defaut"}]'::jsonb,
   true, 'agir', 'V1-S-PERSONNES'),
  ('lire_famille', 'eleves.voir', 'eleves',
   'Lire une famille et son arbre : titulaire, second adulte, enfants, adulte qui apprend',
   '[{"nom":"p_foyer","type":"uuid","requis":true,"sens":"le foyer"}]'::jsonb,
   true, 'agir', 'V1-S-PERSONNES'),
  ('compteurs_gestion_eleves', 'eleves.voir', 'eleves',
   'Lire les compteurs de la barre laterale en un appel',
   '[]'::jsonb, true, 'agir', 'V1-S-PERSONNES'),
  ('journal_gestes', 'eleves.voir', 'eleves',
   'Lire le journal des gestes d''un eleve, d''une famille, d''une demande ou d''une classe',
   '[{"nom":"p_cible_type","type":"text","requis":true,"sens":"eleve, foyer, demande ou classe"},{"nom":"p_cible_id","type":"uuid","requis":true,"sens":"la cible"},{"nom":"p_curseur","type":"text","requis":false,"sens":"curseur de la page suivante"},{"nom":"p_taille","type":"integer","requis":false,"sens":"1 a 100, 50 par defaut"}]'::jsonb,
   true, 'agir', 'V1-S-PERSONNES'),
  ('dossier_eleve', 'eleves.voir', 'eleves',
   'Lire le dossier complet d''un eleve : fiche, phase, signaux, famille, depart, journal',
   '[{"nom":"p_eleve","type":"uuid","requis":true,"sens":"l''eleve"}]'::jsonb,
   true, 'agir', 'V1-S-PERSONNES')
ON CONFLICT (nom) DO NOTHING;

-- ---------------------------------------------------------------------------
-- 11. Postflight : proprietaire, search_path, droits, volatilite
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_oid pg_catalog.regprocedure;
  s text;
  v_pub text[] := ARRAY[
    'public.lister_arrivees(text,text,jsonb,text,integer)',
    'public.lister_eleves(text,text,jsonb,text,text,integer)',
    'public.lister_familles(text,text,jsonb,text,integer)',
    'public.lire_famille(uuid)',
    'public.compteurs_gestion_eleves()',
    'public.journal_gestes(text,uuid,text,integer)',
    'public.dossier_eleve(uuid)',
    'public.fiche_eleve_direction(uuid)',
    'public.whatsapp_famille_direction(uuid,uuid)'];
  v_priv text[] := ARRAY[
    'private.ge_jour()', 'private.ge_titulaire_du_foyer(uuid)', 'private.ge_foyer_accepte(uuid)',
    'private.ge_eleves_base()', 'private.ge_est_officiel(uuid)', 'private.ge_phase(uuid,date)',
    'private.ge_signaux(uuid)', 'private.ge_etat_famille(uuid,date)',
    'private.ge_marque_famille(uuid,boolean)', 'private.ge_journal_json(bigint,boolean)'];
BEGIN
  FOREACH s IN ARRAY v_pub || v_priv LOOP
    v_oid := s::pg_catalog.regprocedure;
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p WHERE p.oid = v_oid AND p.prosecdef
                     AND p.proowner = 'postgres'::pg_catalog.regrole
                     AND p.proconfig @> ARRAY['search_path=""']) THEN
      RAISE EXCEPTION 'PERSONNES : % n''est pas SECURITY DEFINER, proprietaire postgres, search_path vide', s;
    END IF;
    IF pg_catalog.has_function_privilege('anon', v_oid, 'EXECUTE')
       OR pg_catalog.has_function_privilege('service_role', v_oid, 'EXECUTE')
       OR pg_catalog.has_function_privilege('agent_ro', v_oid, 'EXECUTE') THEN
      RAISE EXCEPTION 'PERSONNES : % est ouverte a anon, service_role ou agent_ro', s;
    END IF;
  END LOOP;
  FOREACH s IN ARRAY v_pub LOOP
    IF NOT pg_catalog.has_function_privilege('authenticated', s::pg_catalog.regprocedure, 'EXECUTE') THEN
      RAISE EXCEPTION 'PERSONNES : % n''est pas ouverte a authenticated', s;
    END IF;
  END LOOP;
  FOREACH s IN ARRAY v_priv LOOP
    IF pg_catalog.has_function_privilege('authenticated', s::pg_catalog.regprocedure, 'EXECUTE') THEN
      RAISE EXCEPTION 'PERSONNES : % est ouverte a authenticated', s;
    END IF;
  END LOOP;
  -- Les sept lectures nouvelles sont STABLE (aucune ne s'ajoute a la liste blanche des fonctions volatiles).
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
              WHERE p.oid = ANY (ARRAY['public.lister_arrivees(text,text,jsonb,text,integer)'::pg_catalog.regprocedure,
                                       'public.lister_eleves(text,text,jsonb,text,text,integer)'::pg_catalog.regprocedure,
                                       'public.lister_familles(text,text,jsonb,text,integer)'::pg_catalog.regprocedure,
                                       'public.lire_famille(uuid)'::pg_catalog.regprocedure,
                                       'public.compteurs_gestion_eleves()'::pg_catalog.regprocedure,
                                       'public.journal_gestes(text,uuid,text,integer)'::pg_catalog.regprocedure,
                                       'public.dossier_eleve(uuid)'::pg_catalog.regprocedure])
                AND p.provolatile <> 's') THEN
    RAISE EXCEPTION 'PERSONNES : une lecture nouvelle n''est pas STABLE';
  END IF;
  IF (SELECT pg_catalog.count(*) FROM private.gestes_catalogue g WHERE g.lot = 'V1-S-PERSONNES') <> 7 THEN
    RAISE EXCEPTION 'PERSONNES : le catalogue des gestes doit porter 7 lignes pour ce lot';
  END IF;
END
$postflight$;
