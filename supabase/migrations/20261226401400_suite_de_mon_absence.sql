-- CLASSE-ET-PAIEMENT (pilote, 01/01/2027) : avant de declarer son absence, l'enseignant lit ce qui se passera vraiment.
-- Une classe dont les alertes sont eteintes ne cherche aucun remplacant : « Un remplacant sera recherche » serait faux.
-- public.ma_suite_absence(seance) : sans_eleve (la regle de public.ma_seance_sans_eleve), sans_recherche (les alertes de la
-- classe sont eteintes, private.classe_alertes), recherche ; NULL pour qui n'est pas l'enseignant de la seance.
-- Lecture seule. public.ma_seance_sans_eleve reste, l'ancienne application la lit. Rejouable, 0 effacement.
-- Depend de 20261226401000.
CREATE OR REPLACE FUNCTION public.ma_suite_absence(p_session uuid)
RETURNS text
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT CASE public.ma_seance_sans_eleve(p_session)
           WHEN true THEN 'sans_eleve'
           WHEN false THEN (SELECT CASE WHEN private.classe_alertes(s.groupe_id) THEN 'recherche' ELSE 'sans_recherche' END
                              FROM public.sessions s WHERE s.id = p_session)
         END;
$$;
REVOKE ALL ON FUNCTION public.ma_suite_absence(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.ma_suite_absence(uuid) TO authenticated, service_role;
