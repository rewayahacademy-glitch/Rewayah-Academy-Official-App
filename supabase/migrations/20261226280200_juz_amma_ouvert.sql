-- JUZ-AMMA-OUVERT (pilote, 24/12/2026, 02 h 30 UTC).
-- EN ATTENTE DE LA DECISION DU DIRECTEUR : ne pas installer sans elle.
--
-- Aujourd'hui, une famille en retard de paiement, ou suspendue, ne lit plus
-- aucun document de la Bibliotheque, sauf le Coran (regle du 04/11/2026,
-- 20261104600000). Les cinq livres de classe suivent la regle commune : Juz 'Amma
-- en grands mots, qui est du Coran, se ferme donc avec les autres.
--
-- Ce fichier donne a ce seul livre la meme exception qu'au Coran, aux deux
-- endroits ou elle est ecrite (20261226110000) : la fonction de la liste,
-- private.n4_ressource_lisible, et la politique library_resource_lecture. Un seul
-- passage change dans chacune. Ne changent pas : private.coran_id(), les quatre
-- autres livres, l'age, l'achat, et ce que la direction ferme (un Juz 'Amma ferme
-- par la direction reste ferme a tous).
--
-- Si l'un des deux passages n'est pas trouve exactement une fois, parce qu'une
-- autre migration l'a reecrit, tout s'arrete et rien n'est change. Rejouable :
-- deja passee, elle ne fait rien. Aucune donnee n'est touchee.

DO $juz_amma$
DECLARE
  -- Juz 'Amma en grands mots, seme par 20261226280000.
  v_juz constant text := '''c1a55e00-0000-4000-8000-000000000001''::uuid';
  v_fonction constant regprocedure := 'private.n4_ressource_lisible(uuid)';
  v_passage text;
  v_neuf text;
  v_avant text;
BEGIN
  -- 1. La liste.
  v_avant := pg_catalog.pg_get_functiondef(v_fonction);
  v_passage := 'OR r.id = private.coran_id() OR';
  v_neuf := 'OR r.id IN (private.coran_id(), ' || v_juz || ') OR';
  IF pg_catalog.strpos(v_avant, v_neuf) = 0 THEN
    IF pg_catalog.cardinality(pg_catalog.string_to_array(v_avant, v_passage)) <> 2 THEN
      RAISE EXCEPTION 'JUZ-AMMA-OUVERT : l''exception du Coran n''est plus la ou on l''attend dans %', v_fonction
        USING ERRCODE = '55000';
    END IF;
    EXECUTE pg_catalog.replace(v_avant, v_passage, v_neuf);
  END IF;

  -- 2. La politique de la table.
  SELECT pg_catalog.pg_get_expr(p.polqual, p.polrelid) INTO v_avant
    FROM pg_catalog.pg_policy p
   WHERE p.polname = 'library_resource_lecture'
     AND p.polrelid = 'public.library_resource'::regclass;
  v_passage := 'OR (id = private.coran_id()) OR';
  v_neuf := 'OR (id = ANY (ARRAY[private.coran_id(), ' || v_juz || '])) OR';
  IF v_avant IS NULL THEN
    RAISE EXCEPTION 'JUZ-AMMA-OUVERT : la politique library_resource_lecture n''existe plus' USING ERRCODE = '55000';
  END IF;
  IF pg_catalog.strpos(v_avant, v_neuf) = 0 THEN
    IF pg_catalog.cardinality(pg_catalog.string_to_array(v_avant, v_passage)) <> 2 THEN
      RAISE EXCEPTION 'JUZ-AMMA-OUVERT : l''exception du Coran n''est plus la ou on l''attend dans library_resource_lecture'
        USING ERRCODE = '55000';
    END IF;
    EXECUTE 'ALTER POLICY library_resource_lecture ON public.library_resource USING ('
      || pg_catalog.replace(v_avant, v_passage, v_neuf) || ')';
  END IF;
END
$juz_amma$;
