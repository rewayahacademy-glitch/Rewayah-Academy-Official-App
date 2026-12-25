-- Les vues des cours et des présences vérifient le droit de lire une fois par lecture, plus une fois par ligne
-- (LISTES-SANS-FIN, point 2, 25/12/2026).
--
-- Constat : mes_seances_v appelait app_role(), auth.uid(), app_household_id() et controleur_voit_session() sur chaque couple
-- cours-élève de toute l'académie, puis gardait ceux de la personne. Le temps suivait la taille de l'académie. Sur une
-- académie d'essai d'un an (20 classes, 3 127 cours) : 256 ms pour l'accueil d'une famille, 3,2 s pour son historique ;
-- après : 5 et 8 ms.
--
-- Ce qui change : ces appels passent dans « ( SELECT … ) », calculés une seule fois.
-- Ce qui ne change pas : qui lit quoi, les colonnes et leur ordre, les droits, security_barrier. Pourquoi c'est la même règle :
--   * ces fonctions sont STABLE : une seule valeur par lecture, avant comme après ;
--   * controleur_voit_session(séance) répond faux à qui n'est pas contrôleur : elle n'est plus appelée que pour lui ;
--   * est_du_foyer(p.id) relisait le profil que la vue vient de joindre, non effacé : son foyer se compare directement.
-- Aucune donnée écrite. Les corps repartent de ceux de la production (empreintes ci-dessous). Rejouable.

DO $vues$
DECLARE
  -- Un appel de droit qui n'est pas déjà dans « SELECT ».
  v_nu constant text := '(?<!SELECT )(app_role|app_account_valid|app_household_id|auth\.uid)\(\)';
  v_vue record;
  v_def text;
  v_coupe integer;
  v_ou text;
BEGIN
  FOR v_vue IN
    SELECT * FROM (VALUES ('public.mes_seances_v', 'd3f5f54deb032adeca94013b7a1727c6'),
                          ('public.presence_seance_v', '18a7fbc78a1b61e2ed2895e0cddf7eb2')) AS v(nom, empreinte)
  LOOP
    v_def := pg_catalog.pg_get_viewdef(v_vue.nom::pg_catalog.regclass);
    CONTINUE WHEN pg_catalog.strpos(v_def, '( SELECT app_role()') > 0;
    IF pg_catalog.md5(v_def) <> v_vue.empreinte THEN
      RAISE EXCEPTION '% a changé (md5 %), rien n''est changé', v_vue.nom, pg_catalog.md5(v_def);
    END IF;
    -- La règle d'accès est le WHERE de la vue ; les colonnes et les jointures, avant lui, restent mot pour mot.
    v_coupe := pg_catalog.strpos(v_def, E'\n  WHERE ((');
    v_ou := pg_catalog.substr(v_def, v_coupe);
    v_ou := pg_catalog.replace(v_ou, 'controleur_voit_session(s.id)',
                               '((app_role() = ''controller''::app_role) AND controleur_voit_session(s.id))');
    v_ou := pg_catalog.replace(v_ou, 'est_du_foyer(p.id)', '(p.household_id = app_household_id())');
    v_ou := pg_catalog.regexp_replace(v_ou, v_nu, '( SELECT \1())', 'g');
    EXECUTE 'CREATE OR REPLACE VIEW ' || v_vue.nom || ' WITH (security_barrier = true) AS '
            || pg_catalog.left(v_def, v_coupe - 1) || v_ou;
  END LOOP;
END
$vues$;

COMMENT ON VIEW public.mes_seances_v IS
  'Les seances de l''appelant, quel que soit son role. Prenom et identifiant immuable des deux cotes, jamais de nom de famille ni de courriel (ADR-008). Le droit de lire se verifie une fois par lecture, dans ( SELECT ... ), jamais a chaque ligne (25/12/2026).';
COMMENT ON VIEW public.presence_seance_v IS
  'Presence par seance (inscrits, pas connectes). PRESENCE-MINUTES (31/10/2026) : sortie_le, minutes_connectees, minutes_prevues, presence_temps (presente, partielle, absente, excusee) calcules au serveur. Le droit de lire se verifie une fois par lecture, dans ( SELECT ... ), jamais a chaque ligne (25/12/2026).';
