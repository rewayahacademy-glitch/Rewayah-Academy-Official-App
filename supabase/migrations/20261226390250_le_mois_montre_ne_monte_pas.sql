-- PAIEMENT (25/12/2026) : le mois affiche sur une page de paiement ne coute jamais plus que ce qu'elle montrait.
--   Un prix special, une bourse ou une remise de famille change pendant que la page est ouverte (retire, releve, ou
--   accorde a un frere, ce qui change le rang) : la famille paie ce qu'elle lit, et la facture de ce mois ne monte pas.
--   La page expire sans paiement : le nouveau prix vaut tout de suite. Un prix plus bas s'applique toujours, et
--   l'argent verse en plus reste au solde (regle du 18/12/2026 : jamais une facture qui monte).
--   Un mois d'avance deja paye gardait deja son prix (S1a). La paie de l'enseignant ne lit pas ces prix.
-- Aucune donnee de personne ecrite : une colonne vide et un index de plus. Mots d'effacement : aucun. Rejouable : oui.
-- A installer apres 20261226390240. Must-pass : supabase/tests/scenarios_prix_montre.sql.

-- Une ressource occupee plus de 5 secondes : tout s'arrete, rien n'est installe, on relance.
SET LOCAL lock_timeout = '5s';
DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.rch_paiement_tient(public.commandes_recharge,uuid)') IS NULL THEN
    RAISE EXCEPTION 'PRIX MONTRE : installer d''abord 20261226390240';
  END IF;
END
$preflight$;

-- Outil de la migration (ne vit que le temps de la session), le meme que 20261203000000.
CREATE OR REPLACE FUNCTION pg_temp.remplacer(p_fonction regprocedure, p_ancre text, p_neuf text)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef(p_fonction);
  v_n integer;
  v_com text;
BEGIN
  IF pg_catalog.strpos(v_def, p_neuf) > 0
     AND (pg_catalog.strpos(p_neuf, p_ancre) > 0 OR pg_catalog.strpos(v_def, p_ancre) = 0) THEN
    RETURN;  -- deja remplace : rejeu sans effet
  END IF;
  v_n := (pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, p_ancre, '')))
         / pg_catalog.length(p_ancre);
  IF v_n <> 1 THEN
    RAISE EXCEPTION 'PRIX MONTRE : ancre trouvee % fois dans % : %', v_n, p_fonction, pg_catalog.left(p_ancre, 120);
  END IF;
  EXECUTE pg_catalog.replace(v_def, p_ancre, p_neuf);
  v_com := pg_catalog.obj_description(p_fonction, 'pg_proc');
  IF v_com LIKE '%md5_functiondef=%' THEN
    v_com := pg_catalog.regexp_replace(v_com, 'md5_functiondef=[0-9A-Za-z_]+',
      'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(p_fonction)));
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', p_fonction, v_com);
  END IF;
END;
$$;

-- Ce que la page montre pour le mois pas encore facture : {mois, total, tarif}. « mois » absent : le premier mois d'un
-- eleve qui n'a pas commence. Vide pour une commande d'avant : rien ne change pour elle.
ALTER TABLE public.commandes_recharge_allocations ADD COLUMN IF NOT EXISTS mois_montre jsonb;
COMMENT ON COLUMN public.commandes_recharge_allocations.mois_montre IS
  'Le mois pas encore facture tel que la page de paiement le montre : mois, total et tarif en unites mineures.';

CREATE INDEX IF NOT EXISTS commandes_recharge_allocations_profil ON public.commandes_recharge_allocations (profile_id);

CREATE OR REPLACE FUNCTION private.rch_mois_montre(p_profil uuid, p_nb integer, p_debut date) RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT CASE WHEN p_nb = 1 AND p_debut IS NULL
    THEN (SELECT pg_catalog.jsonb_build_object('total', (a ->> 'totalMineur')::bigint, 'tarif', (a -> 'tarif' ->> 'mineur')::bigint)
            FROM private.rch_prix_avance(p_profil, private.fac_mois_courant(), 1) a WHERE a IS NOT NULL)
    ELSE (SELECT pg_catalog.jsonb_build_object('mois', x ->> 'mois', 'total', (x -> 'montant' ->> 'mineur')::bigint,
                                               'tarif', (x -> 'lignes' -> 0 -> 'montant' ->> 'mineur')::bigint)
            FROM pg_catalog.jsonb_array_elements(private.rch_dette(p_profil) -> 'mois') x
           WHERE (x ->> 'apercu')::boolean LIMIT 1) END
$f$;
REVOKE ALL ON FUNCTION private.rch_mois_montre(uuid, integer, date) FROM public, anon, authenticated, service_role;
SELECT pg_temp.remplacer('public.recharge_payer(uuid,uuid)',
$a$       prix_mensuel_mineur)
    SELECT v_c.id, l.rang, l.profile_id, l.montant_mineur, l.formule, l.nb_mois, l.dette_mineur, l.mois_debut,
           l.prix_mensuel_mineur
$a$,
$b$       prix_mensuel_mineur, mois_montre)
    SELECT v_c.id, l.rang, l.profile_id, l.montant_mineur, l.formule, l.nb_mois, l.dette_mineur, l.mois_debut,
           l.prix_mensuel_mineur, private.rch_mois_montre(l.profile_id, l.nb_mois, l.mois_debut)
$b$);

-- Le plus que ce mois peut couter, parce qu'une page ouverte ou payee l'a montre a ce prix. NULL : rien.
-- La page qu'on ouvre en ce moment ne se protege pas elle-meme (session_ouverte_le) : elle relit le prix du jour et
-- refuse s'il a change. Le tarif de depart doit etre le meme : une famille qui passe d'une classe a un cours individuel
-- paie le cours individuel. Le premier mois sans date vaut pour la premiere facture seulement.
-- Rendu en entier, le mois perd ce prix ; un refus de la banque ou une contestation gagnee le lui rend.
CREATE OR REPLACE FUNCTION private.rch_plafond_montre(p_profil uuid, p_mois date, p_tarif bigint) RETURNS bigint
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT min((a.mois_montre ->> 'total')::bigint)
    FROM public.commandes_recharge_allocations a JOIN public.commandes_recharge c ON c.id = a.commande_id
   WHERE a.profile_id = p_profil AND (a.mois_montre ->> 'tarif')::bigint = p_tarif
     AND CASE WHEN a.mois_montre ? 'mois' THEN (a.mois_montre ->> 'mois')::date = p_mois
              ELSE NOT EXISTS (SELECT 1 FROM public.factures_mensuelles f WHERE f.profile_id = p_profil
                                  AND f.mois <> p_mois AND f.statut <> 'annulee' AND f.emise_le >= c.cree_le) END
     AND (private.rch_paiement_tient(c, p_profil)
          OR (c.session_ouverte_le <= pg_catalog.now() AND private.rch_page_ouverte(c)))
$f$;
REVOKE ALL ON FUNCTION private.rch_plafond_montre(uuid, date, bigint) FROM public, anon, authenticated, service_role;
SELECT pg_temp.remplacer('private.fac_mensualite(uuid,date,public.politiques_commerciales,integer,boolean)',
$a$  RETURN pg_catalog.jsonb_build_object('lignes', v_lignes, 'total', v_base + v_prorata);
$a$,
$b$  -- La page de paiement a montre ce mois moins cher : il ne coute pas plus ; la ligne dit l'ecart.
  v_part := private.rch_plafond_montre(p_profil, p_mois, v_tarif);
  IF v_part < v_base + v_prorata THEN
    v_lignes := v_lignes || pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object(
      'nature', 'remise_prepaiement', 'montant', private.bf1_montant(v_part - v_base - v_prorata, p.devise), 'rang', NULL));
    v_prorata := v_part - v_base;
  END IF;
  RETURN pg_catalog.jsonb_build_object('lignes', v_lignes, 'total', v_base + v_prorata);
$b$);

-- Pour la direction, avant de retirer un prix accorde : « prixRetenu » dit ce que la page de paiement garde pour ce mois
-- (ou pour le premier mois), si elle est ouverte ou deja payee. NULL : rien, ou la facture du mois est deja sortie.
CREATE OR REPLACE FUNCTION private.rch_prix_retenu(p_profil uuid) RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT pg_catalog.jsonb_build_object('montant', private.bf1_montant(z.total, p.devise),
           'premierMois', NOT z.date, 'pageOuverte', z.page)
    FROM private.fac_politique_au(private.fac_mois_courant()) p
    CROSS JOIN LATERAL (SELECT private.rch_plafond_montre(p_profil, private.fac_mois_courant(),
                                 private.fac_tarif_profil_au(p_profil, p, private.fac_mois_courant())) AS plafond) t
    CROSS JOIN LATERAL (SELECT (a.mois_montre ->> 'total')::bigint AS total, a.mois_montre ? 'mois' AS date,
                               private.rch_page_ouverte(c) AS page
                          FROM public.commandes_recharge_allocations a JOIN public.commandes_recharge c ON c.id = a.commande_id
                         WHERE a.profile_id = p_profil AND (a.mois_montre ->> 'total')::bigint = t.plafond
                           AND (private.rch_page_ouverte(c) OR private.rch_paiement_tient(c, p_profil))
                         ORDER BY 3 DESC, c.cree_le DESC LIMIT 1) z
   WHERE NOT EXISTS (SELECT 1 FROM public.factures_mensuelles f
                      WHERE f.profile_id = p_profil AND f.mois = private.fac_mois_courant() AND f.statut <> 'annulee')
$f$;
REVOKE ALL ON FUNCTION private.rch_prix_retenu(uuid) FROM public, anon, authenticated, service_role;
SELECT pg_temp.remplacer('public.bourses_lister()',
$a$             'motif', b.motif, 'nature', b.nature)$a$,
$b$             'motif', b.motif, 'nature', b.nature, 'prixRetenu', private.rch_prix_retenu(b.profile_id))$b$);

DO $postflight$
DECLARE
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY['private.rch_mois_montre(uuid,integer,date)', 'private.rch_plafond_montre(uuid,date,bigint)',
                             'private.rch_prix_retenu(uuid)'] LOOP
    IF pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE') THEN
      RAISE EXCEPTION 'PRIX MONTRE : % executable par un client', v_f;
    END IF;
  END LOOP;
END
$postflight$;
