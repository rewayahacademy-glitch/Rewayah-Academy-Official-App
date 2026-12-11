-- INSCRIPTION-BROUILLON-SERVEUR (R-03 ; relevé R50 du 11/12/2026 : 73 comptes sans profil,
-- dont 37 créés par courriel ou Google et connectés sans jamais finir le profil).
--
-- Constat : les réponses du parcours « Que venez-vous faire ? » (usage, prénom, nom,
-- genre, téléphone) ne vivaient que dans la mémoire du navigateur qui les avait vues.
-- Une personne qui crée son compte dans le navigateur de Facebook ou d'Instagram, puis
-- reprend dans Chrome ou Safari, ou sur un autre appareil, retrouvait un parcours vide.
--
-- Pas de clé étrangère vers auth.users (elle imposerait un effacement en cascade, que ce lot
-- s'interdit) : la lecture et l'écriture sont toujours bornées à auth.uid().
--
-- Cette migration garde, côté serveur, les réponses de la personne connectée tant que son
-- profil n'existe pas. Une ligne par compte, lisible et écrivable par son seul titulaire,
-- par deux fonctions. Aucun effacement de ligne : « effacer » écrit des réponses vides
-- (la table reste petite : une ligne par compte, 4 Ko au plus). Aucune donnée existante
-- n'est touchée. Pas de BEGIN/COMMIT de premier niveau.
--
-- Ce qu'on ne garde jamais : la case de confidentialité, un identifiant, un secret.
-- Seules les clés connues du brouillon passent (liste blanche, texte court).

CREATE TABLE IF NOT EXISTS public.inscription_brouillons (
  user_id uuid PRIMARY KEY,
  reponses jsonb NOT NULL DEFAULT '{}'::jsonb
    CHECK (pg_catalog.jsonb_typeof(reponses) = 'object'
           AND pg_catalog.length(reponses::text) <= 4000),
  mis_a_jour timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp()
);

ALTER TABLE public.inscription_brouillons ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.inscription_brouillons FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.inscription_brouillons TO authenticated;

CREATE POLICY inscription_brouillons_lecture ON public.inscription_brouillons
  FOR SELECT TO authenticated
  USING (user_id = (SELECT auth.uid()));

COMMENT ON TABLE public.inscription_brouillons IS
  'R-03 : les réponses du parcours d''inscription d''un compte qui n''a pas encore de profil. Une ligne par compte, écrite par inscription_brouillon_ecrire seulement.';

-- Écrit (ou remplace) les réponses de l'appelant. Vides : « efface ». Refuse sans compte,
-- et quand le profil existe déjà (rien à reprendre).
CREATE OR REPLACE FUNCTION public.inscription_brouillon_ecrire(p_reponses jsonb)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_propre jsonb := '{}'::jsonb;
  v_cle text;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'session requise' USING ERRCODE = '42501';
  END IF;
  IF EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = v_uid) THEN
    RETURN;
  END IF;
  IF p_reponses IS NOT NULL AND pg_catalog.jsonb_typeof(p_reponses) = 'object' THEN
    FOREACH v_cle IN ARRAY ARRAY['usage', 'prenom', 'nom', 'nomLatin', 'genre',
        'parentSuitDesCours', 'paysTelephone', 'numeroTelephone', 'sansCode']
    LOOP
      IF p_reponses ? v_cle
         AND pg_catalog.jsonb_typeof(p_reponses -> v_cle) IN ('string', 'boolean')
         AND pg_catalog.length(p_reponses ->> v_cle) <= 120 THEN
        v_propre := v_propre || pg_catalog.jsonb_build_object(v_cle, p_reponses -> v_cle);
      END IF;
    END LOOP;
  END IF;
  INSERT INTO public.inscription_brouillons AS b (user_id, reponses, mis_a_jour)
  VALUES (v_uid, v_propre, pg_catalog.clock_timestamp())
  ON CONFLICT (user_id) DO UPDATE
    SET reponses = EXCLUDED.reponses, mis_a_jour = EXCLUDED.mis_a_jour;
END;
$function$;

-- Lit les réponses de l'appelant : null s'il n'y en a pas, si elles sont vides, si elles
-- ont plus de 30 jours, ou si le profil existe (l'inscription est finie).
CREATE OR REPLACE FUNCTION public.inscription_brouillon_lire()
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT b.reponses
    FROM public.inscription_brouillons b
   WHERE b.user_id = auth.uid()
     AND b.reponses <> '{}'::jsonb
     AND b.mis_a_jour > pg_catalog.clock_timestamp() - interval '30 days'
     AND NOT EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = b.user_id);
$function$;

REVOKE ALL ON FUNCTION public.inscription_brouillon_ecrire(jsonb) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.inscription_brouillon_lire() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.inscription_brouillon_ecrire(jsonb) TO authenticated;
GRANT EXECUTE ON FUNCTION public.inscription_brouillon_lire() TO authenticated;
