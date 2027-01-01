-- LES LIVRES RESTENT OUVERTS (directeur, 01/01/2027 : « sa bibliothèque n'est pas à jour […] Les livres ne sont pas là »). Un impaye
-- ferme l'entree en COURS, jamais les livres, ni la reprise, ni le travail a preparer. Remplace, pour les seuls livres, la regle
-- du 02/11/2026 (20261104600000). Seule la condition de paiement s'en va : compte valide, foyer, classe, tranche d'age, supports
-- achetes et livres pas encore ouverts gardent leurs portes ; private.acces_paye et l'entree en salle ne changent pas.
-- Rejouable, 0 effacement.
SET LOCAL lock_timeout = '5s';

-- L'appelant est-il un eleve, ou le parent d'un eleve ? Le nom date de la regle d'avant ; il ne lit plus aucun paiement.
-- Il ne sert qu'aux livres : la liste, l'ouverture d'un fichier, la politique de library_resource.
CREATE OR REPLACE FUNCTION private.acces_paye_appelant()
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
  SELECT CASE WHEN public.app_role() IN ('student', 'guardian')
              THEN EXISTS (
                SELECT 1
                  FROM public.student_profiles sp
                  JOIN public.profiles c ON c.id = sp.profile_id AND c.deleted_at IS NULL
                  JOIN public.profiles moi ON moi.id = auth.uid()
                 WHERE sp.deleted_at IS NULL
                   AND (c.id = moi.id
                        OR (moi.role = 'guardian' AND moi.household_id IS NOT NULL AND c.household_id = moi.household_id)))
              ELSE true END;
$function$;
COMMENT ON FUNCTION private.acces_paye_appelant() IS
  'Livres (01/01/2027) : vrai pour un eleve, ou le parent d''un eleve ; ne lit aucun paiement.';

-- La classe est-elle celle de l'appelant, ou d'un eleve de son foyer ? Le pendant de private.acces_paye_groupe, sans le paiement.
CREATE OR REPLACE FUNCTION private.classe_de_l_appelant(p_groupe uuid)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
  SELECT CASE WHEN public.app_role() IN ('student', 'guardian')
              THEN EXISTS (
                SELECT 1
                  FROM public.groupe_membres m
                  JOIN public.profiles c ON c.id = m.student_id AND c.deleted_at IS NULL
                  JOIN public.profiles moi ON moi.id = auth.uid()
                 WHERE m.groupe_id = p_groupe AND m.left_at IS NULL
                   AND (c.id = moi.id
                        OR (moi.role = 'guardian' AND moi.household_id IS NOT NULL AND c.household_id = moi.household_id)))
              ELSE true END;
$function$;
REVOKE ALL ON FUNCTION private.classe_de_l_appelant(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION private.classe_de_l_appelant(uuid) TO authenticated;
DO $agent$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = 'agent_ro') THEN
    GRANT EXECUTE ON FUNCTION private.classe_de_l_appelant(uuid) TO agent_ro;
  END IF;
END
$agent$;

-- Un livre confie a une classe, dans la liste et la reprise.
SELECT private.lot1_inserer('private.n4_ressource_lisible(uuid)'::regprocedure,
  'AND private.acces_paye_groupe(lrg.groupe_id)', 'AND private.classe_de_l_appelant(lrg.groupe_id)');

-- Les deux memes portes, dans les politiques : les livres d'une classe, le travail a preparer.
DO $politiques$
DECLARE
  p record;
  v_n integer := 0;
BEGIN
  FOR p IN SELECT x.tablename, x.policyname, x.qual FROM pg_catalog.pg_policies x
            WHERE x.schemaname = 'public' AND (x.tablename, x.policyname) IN
                  (('library_resource_groupe', 'library_resource_groupe_lecture'), ('learning_assignment', 'learning_assignment_membres')) LOOP
    IF pg_catalog.strpos(p.qual, 'private.acces_paye_groupe(') > 0 THEN
      EXECUTE pg_catalog.format('ALTER POLICY %I ON public.%I USING (%s)', p.policyname, p.tablename,
        pg_catalog.replace(p.qual, 'private.acces_paye_groupe(', 'private.classe_de_l_appelant('));
    ELSIF pg_catalog.strpos(p.qual, 'private.classe_de_l_appelant(') = 0 THEN
      RAISE EXCEPTION 'politique % : porte introuvable', p.policyname;
    END IF;
    v_n := v_n + 1;
  END LOOP;
  IF v_n <> 2 THEN
    RAISE EXCEPTION '% politique(s) trouvee(s), 2 attendues', v_n;
  END IF;
END
$politiques$;
