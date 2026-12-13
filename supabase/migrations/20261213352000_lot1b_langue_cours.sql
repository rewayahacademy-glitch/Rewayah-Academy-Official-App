-- LOT 1-B (13/12/2026) : la langue de cours d'un eleve rangee a UN seul endroit (inventaire ligne 6), et la langue de
-- secours lue par le moteur (ligne 28, M3).
--
-- Avant : private.moteur_sujets lisait coalesce(student_profiles.langue_cours, demandes_horaires_famille.langue_code) :
-- deux sources, la seconde n'existant que tant qu'une demande vit. Lu en production le 13/12/2026 (nombres seulement) :
-- 21 fiches d'eleve, 1 sans langue_cours (et sans aucune demande), 0 a recopier, 0 divergente.
--
-- La source unique est public.student_profiles.langue_cours (c'est elle que lisent deja la fiche de la direction, les
-- offres compatibles, les entretiens et la creation de classe). Ce qui la garde pleine :
--   * un declencheur sur demandes_horaires_famille (apres insertion) : si la fiche de l'eleve n'a pas de langue de
--     cours, elle prend celle de la demande. Il ne remplace JAMAIS une langue deja posee (une correction de la direction
--     ou de la famille gagne) ;
--   * aucune recopie des fiches existantes : 0 fiche concernee en production le 13/12/2026, et aucun UPDATE sur des
--     donnees de personnes sans decision ecrite (retiree le 13/12 sur consigne du pilote).
-- Les lectures : private.eleve_langue_cours(eleve) est la lecture unique ; private.moteur_sujets lit langue_cours seule.
-- Un apprenant pas encore accepte (sans fiche) garde la langue de sa demande d'admission (candidature_apprenants) :
-- c'est sa seule source avant la fiche.
--
-- Langue de secours (M3) : le type private.moteur_sujet_t recoit un attribut de plus, langue_secours, lu dans
-- candidature_apprenants (seul endroit ou elle existe), pour le moteur des classes (migration 20261213353000).
--
-- Retouche PAR ANCRAGE de private.moteur_sujets (corps relu en production le 13/12/2026, empreinte verifiee). Additive :
-- un attribut de type, une colonne de rien, un declencheur, deux fonctions. Aucun effacement. Sans BEGIN ni COMMIT.

DO $preflight$
BEGIN
  IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p
       WHERE p.oid = pg_catalog.to_regprocedure('private.moteur_sujets(text,uuid[],uuid[])'))
     IS DISTINCT FROM 'ef51d065baed726654dbe752d2af157f' THEN
    RAISE EXCEPTION 'LOT1B : private.moteur_sujets a change depuis la relecture du 13/12, relire';
  END IF;
END
$preflight$;

CREATE OR REPLACE FUNCTION pg_temp.remplacer(p_def text, p_avant text, p_apres text, p_n integer, p_nom text)
RETURNS text
LANGUAGE plpgsql
AS $f$
DECLARE
  v_n integer;
BEGIN
  v_n := (pg_catalog.length(p_def) - pg_catalog.length(pg_catalog.replace(p_def, p_avant, '')))
         / pg_catalog.length(p_avant);
  IF v_n <> p_n THEN
    RAISE EXCEPTION 'LOT1B : ancre % trouvee % fois (% attendue)', p_nom, v_n, p_n;
  END IF;
  RETURN pg_catalog.replace(p_def, p_avant, p_apres);
END;
$f$;

-- 1. La lecture unique
CREATE OR REPLACE FUNCTION private.eleve_langue_cours(p_eleve uuid)
RETURNS text
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  -- LOT 1-B : la langue de cours d'un eleve, a un seul endroit : sa fiche.
  SELECT sp.langue_cours FROM public.student_profiles sp WHERE sp.profile_id = p_eleve AND sp.deleted_at IS NULL;
$function$;
REVOKE ALL ON FUNCTION private.eleve_langue_cours(uuid) FROM PUBLIC, anon, authenticated;

-- 2. Le declencheur qui garde la fiche pleine
CREATE OR REPLACE FUNCTION private.lot1b_langue_cours_depuis_demande()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  -- Ne remplit qu'une fiche SANS langue ; ne corrige jamais une langue deja posee.
  IF NEW.langue_code IS NOT NULL THEN
    UPDATE public.student_profiles sp
       SET langue_cours = NEW.langue_code
     WHERE sp.profile_id = NEW.eleve_id AND sp.deleted_at IS NULL AND sp.langue_cours IS NULL;
  END IF;
  RETURN NULL;
END;
$function$;
REVOKE ALL ON FUNCTION private.lot1b_langue_cours_depuis_demande() FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE TRIGGER lot1b_langue_cours_depuis_demande
  AFTER INSERT ON public.demandes_horaires_famille
  FOR EACH ROW EXECUTE FUNCTION private.lot1b_langue_cours_depuis_demande();

-- 3. La langue de secours dans le sujet du moteur
ALTER TYPE private.moteur_sujet_t ADD ATTRIBUTE langue_secours text;

DO $patch$
DECLARE
  v_def text;
BEGIN
  v_def := pg_catalog.pg_get_functiondef('private.moteur_sujets(text,uuid[],uuid[])'::pg_catalog.regprocedure);
  v_def := pg_temp.remplacer(v_def,
    'coalesce(sp.langue_cours, dh.langue_code) AS lang,',
    'sp.langue_cours AS lang, sec.s AS lang_sec,', 1, 'langue');
  v_def := pg_temp.remplacer(v_def,
    '      LEFT JOIN public.eleve_etape_en_cours ee ON ee.student_id = p.id',
    '      LEFT JOIN LATERAL (
        SELECT a.langue_secours AS s FROM public.candidature_apprenants a
         WHERE a.profil_eleve_id = p.id AND a.retire_le IS NULL
         ORDER BY a.cree_le DESC, a.id LIMIT 1) sec ON true
      LEFT JOIN public.eleve_etape_en_cours ee ON ee.student_id = p.id', 1, 'secours');
  v_def := pg_temp.remplacer(v_def,
    'b.photo, b.cl AS classe_actuelle, b.dem AS demande_le, b.valide AS compte_valide, b.inc AS incoherent',
    'b.photo, b.cl AS classe_actuelle, b.dem AS demande_le, b.valide AS compte_valide, b.inc AS incoherent,
           b.lang_sec AS langue_secours', 1, 'eleves');
  v_def := pg_temp.remplacer(v_def,
    'false AS photo, NULL::uuid AS classe_actuelle, c.recue_le AS demande_le, true AS compte_valide, false AS incoherent',
    'false AS photo, NULL::uuid AS classe_actuelle, c.recue_le AS demande_le, true AS compte_valide, false AS incoherent,
           a.langue_secours', 1, 'apprenants');
  EXECUTE v_def;
END
$patch$;
