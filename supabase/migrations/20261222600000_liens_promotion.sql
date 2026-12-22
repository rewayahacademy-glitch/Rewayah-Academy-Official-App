-- LIENS-PROMOTION (directeur, 22/12/2026 : « il faut me donner un outil pour créer des liens personnalisés pour
-- permettre de suivre les promotions et savoir quelle source nous apporte le plus de trafic [...] l'interface qui va
-- avec et pour lire ces retours. c'est urgent » ; puis : « je veux donner à chaque personne un lien pour savoir qui
-- ou quelle page facebook a envoyé telle visite. et retrouver les stats bien organisées après »).
--
-- La source d'un compte est déjà notée (`private.sources_inscription`, REF-SUIVI, 22/11/2026). Ici : les liens que la
-- direction crée et nomme, le nombre de passages par lien et par jour, et leur lecture jusqu'au paiement.
--
-- Un passage est un compteur : ni adresse, ni appareil, ni personne. Aucune donnée existante n'est touchée.

CREATE TABLE IF NOT EXISTS private.liens_promotion (
  ref text PRIMARY KEY
    CONSTRAINT liens_promotion_ref CHECK (ref ~ '^[a-z0-9-]{1,48}$'),
  nom text NOT NULL
    CONSTRAINT liens_promotion_nom CHECK (pg_catalog.char_length(pg_catalog.btrim(nom)) BETWEEN 1 AND 80),
  source text NOT NULL
    CONSTRAINT liens_promotion_source CHECK (source IN ('whatsapp', 'facebook', 'instagram', 'tiktok', 'x', 'youtube',
      'courriel', 'affiche', 'personne', 'organisation', 'autre')),
  page text NOT NULL DEFAULT 'accueil'
    CONSTRAINT liens_promotion_page CHECK (page IN ('accueil', 'familles', 'tarifs', 'inscription', 'recrutement')),
  langue text NOT NULL DEFAULT 'fr'
    CONSTRAINT liens_promotion_langue CHECK (langue IN ('fr', 'ar', 'en', 'es', 'pt')),
  promotion text
    CONSTRAINT liens_promotion_promotion CHECK (pg_catalog.char_length(pg_catalog.btrim(promotion)) BETWEEN 1 AND 60),
  cree_le timestamptz NOT NULL DEFAULT pg_catalog.now(),
  cree_par uuid,
  range_le timestamptz
);
ALTER TABLE private.liens_promotion ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.liens_promotion FROM PUBLIC, anon, authenticated, service_role;
COMMENT ON TABLE private.liens_promotion IS
  'LIENS-PROMOTION : un lien nommé par la direction ; `ref` est la fin de son adresse.';

CREATE TABLE IF NOT EXISTS private.liens_promotion_jours (
  ref text NOT NULL
    CONSTRAINT liens_promotion_jours_ref CHECK (ref ~ '^[a-z0-9-]{1,48}$'),
  jour date NOT NULL,
  visites integer NOT NULL DEFAULT 0,
  clics integer NOT NULL DEFAULT 0,
  PRIMARY KEY (ref, jour)
);
ALTER TABLE private.liens_promotion_jours ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.liens_promotion_jours FROM PUBLIC, anon, authenticated, service_role;
COMMENT ON TABLE private.liens_promotion_jours IS
  'LIENS-PROMOTION : passages par lien et par jour (heure de La Mecque). Des nombres seulement, aucune personne.';

-- Un passage : `visite` (le site s'ouvre par le lien) ou `inscription` (le bouton d'inscription est pressé). Un
-- visiteur n'attend rien de cet appel : une valeur inconnue rend faux, jamais une erreur.
CREATE OR REPLACE FUNCTION public.lien_promotion_passage(p_ref text, p_geste text DEFAULT 'visite')
RETURNS boolean
LANGUAGE plpgsql
VOLATILE SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_seau constant text := 'promotion:global';
  v_plafond constant real := 20000;
  v_niveau real;
  v_quand timestamptz;
  v_maintenant timestamptz;
  v_jour date;
BEGIN
  IF p_ref IS NULL OR p_ref !~ '^[a-z0-9-]{1,48}$' OR p_geste IS NULL OR p_geste NOT IN ('visite', 'inscription') THEN
    RETURN false;
  END IF;

  -- Un lien écrit à la main (« ?ref=mosquee-lyon ») compte aussi, dans la limite de 300 fins inconnues : au-delà,
  -- quelqu'un en invente.
  IF NOT EXISTS (SELECT 1 FROM private.liens_promotion l WHERE l.ref = p_ref)
     AND NOT EXISTS (SELECT 1 FROM private.liens_promotion_jours j WHERE j.ref = p_ref)
     AND NOT EXISTS (SELECT 1 FROM private.sources_inscription s WHERE s.source_ref = p_ref)
     AND (SELECT pg_catalog.count(DISTINCT j.ref) FROM private.liens_promotion_jours j
           WHERE NOT EXISTS (SELECT 1 FROM private.liens_promotion l WHERE l.ref = j.ref)) >= 300 THEN
    RETURN false;
  END IF;

  -- Plafond global : 20 000 passages par heure (seau à fuite, comme l'entonnoir d'inscription).
  INSERT INTO public.rate_limits (bucket, tokens, updated_at)
  VALUES (v_seau, 0, pg_catalog.clock_timestamp())
  ON CONFLICT (bucket) DO NOTHING;
  SELECT r.tokens, r.updated_at INTO v_niveau, v_quand
    FROM public.rate_limits r WHERE r.bucket = v_seau FOR UPDATE;
  v_maintenant := GREATEST(pg_catalog.clock_timestamp(), v_quand);
  v_niveau := GREATEST(0, v_niveau - EXTRACT(EPOCH FROM (v_maintenant - v_quand))::real * (v_plafond / 3600.0)::real);
  IF v_niveau + 1 > v_plafond THEN
    RETURN false;
  END IF;
  UPDATE public.rate_limits SET tokens = v_niveau + 1, updated_at = v_maintenant WHERE bucket = v_seau;

  v_jour := (v_maintenant AT TIME ZONE 'Asia/Riyadh')::date;
  INSERT INTO private.liens_promotion_jours AS j (ref, jour, visites, clics)
  VALUES (p_ref, v_jour, CASE WHEN p_geste = 'visite' THEN 1 ELSE 0 END, CASE WHEN p_geste = 'inscription' THEN 1 ELSE 0 END)
  ON CONFLICT (ref, jour) DO UPDATE
    SET visites = j.visites + EXCLUDED.visites, clics = j.clics + EXCLUDED.clics;
  RETURN true;
END;
$function$;

-- Les liens et ce qu'ils apportent, sur [p_jours] jours (tout sans valeur). Une inscription est un compte neuf : une
-- personne déjà inscrite qui ouvre un lien ne compte pas. Un candidat enseignant est compté à part.
CREATE OR REPLACE FUNCTION public.liens_promotion(p_jours integer DEFAULT NULL)
RETURNS jsonb
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_jour date := (pg_catalog.now() AT TIME ZONE 'Asia/Riyadh')::date;
  v_depuis date;
  v_depuis_le timestamptz;
BEGIN
  IF NOT coalesce(public.app_role() = 'admin' AND public.app_account_valid(), false) THEN
    RAISE EXCEPTION 'reserve a la direction' USING ERRCODE = '42501';
  END IF;
  v_depuis := CASE WHEN p_jours IS NULL THEN '-infinity'::date ELSE v_jour - GREATEST(p_jours, 1) + 1 END;
  v_depuis_le := CASE WHEN p_jours IS NULL THEN '-infinity'::timestamptz
                      ELSE v_depuis::timestamp AT TIME ZONE 'Asia/Riyadh' END;
  RETURN (
    WITH comptes AS (
      SELECT s.source_ref AS ref, u.id, p.role::text AS role, p.household_id AS foyer
        FROM auth.users u
        LEFT JOIN private.sources_inscription s ON s.profile_id = u.id
        LEFT JOIN public.profiles p ON p.id = u.id
       WHERE coalesce(s.source_ref_le, u.created_at) >= v_depuis_le
         AND (s.source_ref_le IS NULL OR u.created_at > s.source_ref_le - interval '2 days')
         AND NOT coalesce(u.raw_app_meta_data ? 'child_of', false)
         AND coalesce(p.role::text, '') NOT IN ('admin', 'accountant', 'controller', 'associe')
    ), eleves AS (
      SELECT c.ref, pg_catalog.count(DISTINCT e.id) AS n
        FROM comptes c
        JOIN public.profiles e ON e.household_id = c.foyer AND e.role::text = 'student' AND e.deleted_at IS NULL
       WHERE c.role IS DISTINCT FROM 'teacher'
       GROUP BY c.ref
    ), payes AS (
      SELECT c.ref, pg_catalog.count(DISTINCT c.foyer) AS n
        FROM comptes c
       WHERE c.role IS DISTINCT FROM 'teacher' AND c.foyer IS NOT NULL
         AND (EXISTS (SELECT 1 FROM public.commandes_recharge o
                       WHERE o.household_id = c.foyer AND o.etat IN ('confirmed', 'allocation_in_progress', 'completed'))
              OR EXISTS (SELECT 1 FROM public.paiements_saisis m JOIN public.profiles e ON e.id = m.profile_id
                          WHERE e.household_id = c.foyer))
       GROUP BY c.ref
    ), apports AS (
      SELECT c.ref,
             pg_catalog.count(*) FILTER (WHERE c.role IS DISTINCT FROM 'teacher') AS inscriptions,
             pg_catalog.count(*) FILTER (WHERE c.role = 'teacher') AS candidats,
             coalesce(pg_catalog.max(e.n), 0) AS eleves,
             coalesce(pg_catalog.max(y.n), 0) AS payes
        FROM comptes c
        LEFT JOIN eleves e ON e.ref IS NOT DISTINCT FROM c.ref
        LEFT JOIN payes y ON y.ref IS NOT DISTINCT FROM c.ref
       GROUP BY c.ref
    ), passages AS (
      SELECT j.ref, pg_catalog.sum(j.visites) AS visites, pg_catalog.sum(j.clics) AS clics
        FROM private.liens_promotion_jours j WHERE j.jour >= v_depuis GROUP BY j.ref
    ), toutes AS (
      SELECT l.ref FROM private.liens_promotion l
      UNION SELECT j.ref FROM passages j
      UNION SELECT a.ref FROM apports a WHERE a.ref IS NOT NULL
    )
    SELECT pg_catalog.jsonb_build_object(
      'liens', coalesce((
        SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                 'ref', x.ref, 'nom', l.nom, 'source', l.source, 'page', l.page, 'langue', l.langue,
                 'promotion', l.promotion,
                 'cree_le', l.cree_le, 'range', l.range_le IS NOT NULL,
                 'visites', coalesce(v.visites, 0), 'clics', coalesce(v.clics, 0),
                 'inscriptions', coalesce(a.inscriptions, 0), 'candidats', coalesce(a.candidats, 0),
                 'eleves', coalesce(a.eleves, 0), 'payes', coalesce(a.payes, 0))
               ORDER BY coalesce(a.payes, 0) DESC, coalesce(a.inscriptions, 0) DESC, coalesce(v.clics, 0) DESC,
                        coalesce(v.visites, 0) DESC, l.cree_le DESC NULLS LAST, x.ref)
          FROM toutes x
          LEFT JOIN private.liens_promotion l ON l.ref = x.ref
          LEFT JOIN passages v ON v.ref = x.ref
          LEFT JOIN apports a ON a.ref = x.ref), '[]'::jsonb),
      'sans_lien', (SELECT pg_catalog.jsonb_build_object('inscriptions', coalesce(pg_catalog.max(a.inscriptions), 0),
                             'candidats', coalesce(pg_catalog.max(a.candidats), 0),
                             'eleves', coalesce(pg_catalog.max(a.eleves), 0), 'payes', coalesce(pg_catalog.max(a.payes), 0))
                      FROM apports a WHERE a.ref IS NULL)));
END;
$function$;

-- Crée un lien par nom ([p_liens] : [{"ref", "nom"}], 100 au plus), avec le même endroit, la même page et la même
-- promotion, et rend les fins retenues. Une fin déjà partagée à la main se nomme ainsi : ses passages et ses
-- inscriptions la suivent. Une fin qui appartient à un autre lien est refusée seule, et numérotée dans une liste.
CREATE OR REPLACE FUNCTION public.liens_promotion_creer(
  p_liens jsonb, p_source text, p_page text DEFAULT 'accueil', p_langue text DEFAULT 'fr', p_promotion text DEFAULT NULL)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_lien jsonb;
  v_ref text;
  v_base text;
  v_rang integer;
  v_n integer;
  v_total integer := CASE WHEN pg_catalog.jsonb_typeof(p_liens) = 'array' THEN pg_catalog.jsonb_array_length(p_liens) ELSE 0 END;
  v_faits jsonb := '[]'::jsonb;
BEGIN
  IF NOT coalesce(public.app_role() = 'admin' AND public.app_account_valid(), false) THEN
    RAISE EXCEPTION 'reserve a la direction' USING ERRCODE = '42501';
  END IF;
  IF v_total NOT BETWEEN 1 AND 100 THEN
    RAISE EXCEPTION 'ListeInvalide' USING ERRCODE = '22023';
  END IF;
  FOR v_lien IN SELECT x FROM pg_catalog.jsonb_array_elements(p_liens) x LOOP
    v_base := v_lien ->> 'ref';
    IF v_base IS NULL OR v_base !~ '^[a-z0-9-]{1,48}$' THEN
      RAISE EXCEPTION 'FinInvalide' USING ERRCODE = '22023';
    END IF;
    v_ref := v_base;
    v_rang := 1;
    LOOP
      INSERT INTO private.liens_promotion (ref, nom, source, page, langue, promotion, cree_par)
      VALUES (v_ref, pg_catalog.btrim(v_lien ->> 'nom'), p_source, p_page, p_langue,
              nullif(pg_catalog.btrim(p_promotion), ''), auth.uid())
      ON CONFLICT (ref) DO NOTHING;
      GET DIAGNOSTICS v_n = ROW_COUNT;
      EXIT WHEN v_n = 1;
      IF v_total = 1 OR v_rang >= 99 THEN
        RAISE EXCEPTION 'FinPrise' USING ERRCODE = '23505';
      END IF;
      v_rang := v_rang + 1;
      v_ref := pg_catalog.left(v_base, 45) || '-' || v_rang;
    END LOOP;
    v_faits := v_faits || pg_catalog.to_jsonb(v_ref);
  END LOOP;
  PERFORM public.log_sensitive_access('liens_promotion_crees', 'liens_promotion', v_faits ->> 0,
    pg_catalog.jsonb_build_object('source', p_source, 'nombre', v_total));
  RETURN v_faits;
END;
$function$;

-- Range un lien (il continue de marcher et de compter) ou le remet dans la liste.
CREATE OR REPLACE FUNCTION public.lien_promotion_ranger(p_ref text, p_ranger boolean)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF NOT coalesce(public.app_role() = 'admin' AND public.app_account_valid(), false) THEN
    RAISE EXCEPTION 'reserve a la direction' USING ERRCODE = '42501';
  END IF;
  UPDATE private.liens_promotion SET range_le = CASE WHEN p_ranger THEN pg_catalog.now() END WHERE ref = p_ref;
  RETURN FOUND;
END;
$function$;

REVOKE ALL ON FUNCTION public.lien_promotion_passage(text, text) FROM PUBLIC, service_role;
REVOKE ALL ON FUNCTION public.liens_promotion(integer) FROM PUBLIC, anon, service_role;
REVOKE ALL ON FUNCTION public.liens_promotion_creer(jsonb, text, text, text, text) FROM PUBLIC, anon, service_role;
REVOKE ALL ON FUNCTION public.lien_promotion_ranger(text, boolean) FROM PUBLIC, anon, service_role;
-- Le visiteur du site n'a pas de compte : lui seul (et l'application) ajoute un passage, et rien d'autre.
GRANT EXECUTE ON FUNCTION public.lien_promotion_passage(text, text) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.liens_promotion(integer) TO authenticated;
GRANT EXECUTE ON FUNCTION public.liens_promotion_creer(jsonb, text, text, text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.lien_promotion_ranger(text, boolean) TO authenticated;

-- Les liens donnés au directeur le 22/12/2026, avant cet écran.
INSERT INTO private.liens_promotion (ref, nom, source) VALUES
  ('whatsapp-groupes', 'WhatsApp, groupes', 'whatsapp'),
  ('whatsapp-statut', 'WhatsApp, statut', 'whatsapp'),
  ('facebook', 'Facebook', 'facebook'),
  ('instagram', 'Instagram', 'instagram'),
  ('tiktok', 'TikTok', 'tiktok'),
  ('x', 'X', 'x'),
  ('affiche-qr', 'Affiche ou QR', 'affiche')
ON CONFLICT (ref) DO NOTHING;
