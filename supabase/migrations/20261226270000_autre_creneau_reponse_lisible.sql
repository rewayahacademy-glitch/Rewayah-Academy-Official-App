-- AUTRE CRENEAU, LA REPONSE RESTE LISIBLE (23/12/2026). Une famille qui refusait l'autre creneau propose ne lisait plus
-- rien sur sa demande : la lecture ne rendait la proposition qu'en attente de reponse. Elle la rend maintenant aussi une
-- fois repondue, avec la reponse, sa date et le prenom de la personne du foyer qui a repondu.
-- Meme signature, memes droits, aucune ligne ecrite. Une application d'avant ignore une proposition repondue. Rejouable.

DO $avant$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                  WHERE p.oid = pg_catalog.to_regprocedure('public.suivi_demandes_horaires_foyer_v2()')
                    AND (pg_catalog.md5(p.prosrc) = '98652c0447d78546e74b519609e00cf8' OR p.prosrc LIKE '%repondu_par%')) THEN
    RAISE EXCEPTION 'autre creneau : la lecture du suivi n''est pas dans l''etat attendu';
  END IF;
END
$avant$;

CREATE OR REPLACE FUNCTION public.suivi_demandes_horaires_foyer_v2()
 RETURNS TABLE(demande_id uuid, eleve_id uuid, prenom text, etape text, motif text, occurrences jsonb, fuseau_iana text, personnalisee boolean, enseignant text, titre_public text, debut_cours timestamp without time zone, peut_choisir_autre_creneau boolean, pris_en_charge boolean, prise_en_charge_le timestamp with time zone, contre_proposition jsonb, contre_proposition_echeance timestamp with time zone, fermeture_raison text)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $f$
DECLARE
  v_foyer uuid := public.app_household_id();
  v_moi uuid := auth.uid();
BEGIN
  IF NOT coalesce(
    public.app_account_valid()
    AND EXISTS (
      SELECT 1
      FROM public.profiles courant
      WHERE courant.id = auth.uid()
        AND courant.role IN ('guardian', 'student')
        AND courant.deleted_at IS NULL
    ),
    false
  ) THEN
    RAISE EXCEPTION 'suivi reserve a un compte famille actif'
      USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  SELECT
    d.id,
    d.eleve_id,
    p.first_name,
    CASE d.etat
      WHEN 'envoyee' THEN 'envoyee'
      WHEN 'classe_validee' THEN 'classe_validee'
      WHEN 'enseignant_affecte' THEN 'enseignant_affecte'
      ELSE 'close'
    END,
    CASE d.motif
      WHEN 'retrait_famille' THEN d.motif
      WHEN 'offre_retiree' THEN d.motif
      WHEN 'classe_non_constituee' THEN d.motif
      WHEN 'refus_direction' THEN d.motif
      WHEN 'deja_en_classe' THEN d.motif
      ELSE NULL
    END,
    coalesce((
      SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
               'jour_iso', extract(isodow FROM x.heure_foyer)::integer,
               'heure', extract(hour FROM x.heure_foyer)::integer,
               'minute', extract(minute FROM x.heure_foyer)::integer) ORDER BY x.position)
        FROM (SELECT i AS position,
                     (((pg_catalog.date_trunc('week', pg_catalog.now() AT TIME ZONE d.fuseau_iana))::date + (d.jours[i] - 1)
                       + pg_catalog.make_interval(hours => d.heures_locales[i], mins => coalesce(d.minutes_locales[i], 0)))
                      AT TIME ZONE d.fuseau_iana) AT TIME ZONE h.timezone AS heure_foyer
                FROM pg_catalog.generate_subscripts(d.jours, 1) AS positions(i)) AS x
    ), '[]'::jsonb),
    h.timezone,
    d.source = 'personnalisee',
    CASE WHEN d.etat = 'enseignant_affecte'
      THEN nullif(pg_catalog.btrim(pg_catalog.concat_ws(' ', enseignant.first_name, enseignant.last_name)), '')
      ELSE NULL
    END,
    CASE WHEN d.etat = 'enseignant_affecte' THEN CASE enseignant.gender
      WHEN 'female' THEN 'sayyida'
      WHEN 'male' THEN 'sayid'
      ELSE NULL
    END ELSE NULL END,
    CASE WHEN d.etat = 'enseignant_affecte' THEN (
      SELECT pg_catalog.min(s.started_at) AT TIME ZONE h.timezone
      FROM public.sessions s
      WHERE s.groupe_id = d.groupe_id
        AND s.deleted_at IS NULL
        AND s.started_at > pg_catalog.now()
    ) ELSE NULL END,
    d.etat IN ('refusee', 'retiree')
      AND NOT EXISTS (
        SELECT 1
        FROM public.groupe_membres gm
        WHERE gm.student_id = d.eleve_id
          AND gm.left_at IS NULL
      ),
    -- CY-S2 : la prise en charge, tant que la demande est envoyee (jamais le nom de la personne).
    d.etat = 'envoyee' AND d.prise_en_charge_le IS NOT NULL,
    CASE WHEN d.etat = 'envoyee' THEN d.prise_en_charge_le END,
    -- CY-S2 : l'autre creneau propose, a l'heure du foyer. Repondu, il reste avec la reponse, sa date et le prenom de
    -- la personne du foyer qui a repondu (23/12/2026).
    CASE WHEN d.etat = 'envoyee' AND d.contre_proposition IS NOT NULL
              AND private.moteur_fuseau_valide(d.contre_proposition ->> 'fuseau') IS NOT NULL THEN (
      SELECT pg_catalog.jsonb_build_object(
               'sorte', d.contre_proposition ->> 'sorte',
               'jours', pg_catalog.jsonb_agg(extract(isodow FROM y.t)::integer ORDER BY y.o),
               'heures_locales', pg_catalog.jsonb_agg(extract(hour FROM y.t)::integer ORDER BY y.o),
               'minutes_locales', pg_catalog.jsonb_agg(extract(minute FROM y.t)::integer ORDER BY y.o),
               'fuseau', h.timezone,
               'propose_le', private.cy_iso(d.contre_proposee_le),
               'echeance', private.cy_iso(d.contre_proposition_echeance),
               'echeance_depassee', d.contre_proposition_reponse IS NULL AND d.contre_proposition_echeance < pg_catalog.now(),
               'reponse', d.contre_proposition_reponse,
               'repondu_le', private.cy_iso(d.contre_proposition_repondue_le),
               'repondu_par', CASE WHEN d.contre_proposition_reponse IS NOT NULL THEN (
                 SELECT r.first_name
                   FROM private.ge_journal j2
                   JOIN public.profiles r ON r.id = j2.acteur_id AND r.household_id = p.household_id AND r.deleted_at IS NULL
                  WHERE j2.cible_type = 'demande' AND j2.cible_id = d.id
                    AND j2.geste = 'repondre_contre_proposition' AND j2.issue = 'fait'
                    AND j2.cree_le >= d.contre_proposee_le
                  ORDER BY j2.cree_le DESC LIMIT 1) END)
        FROM (SELECT j.o,
                     (((pg_catalog.date_trunc('week', pg_catalog.now() AT TIME ZONE (d.contre_proposition ->> 'fuseau')))::date
                        + (j.v::integer - 1)
                        + pg_catalog.make_interval(
                            hours => (d.contre_proposition -> 'heures_locales' ->> (j.o::integer - 1))::integer,
                            mins => coalesce((d.contre_proposition -> 'minutes_locales' ->> (j.o::integer - 1))::integer, 0)))
                      AT TIME ZONE (d.contre_proposition ->> 'fuseau')) AT TIME ZONE h.timezone AS t
                FROM pg_catalog.jsonb_array_elements_text(d.contre_proposition -> 'jours') WITH ORDINALITY j(v, o)) y
    ) END,
    CASE WHEN d.etat = 'envoyee' AND d.contre_proposition IS NOT NULL AND d.contre_proposition_reponse IS NULL
         THEN d.contre_proposition_echeance END,
    -- CY-S2 : la raison ecrite par la direction quand elle ferme la demande.
    CASE WHEN d.etat = 'refusee' AND d.fermee_par IS NOT NULL THEN d.fermeture_raison END
  FROM public.demandes_horaires_famille d
  JOIN public.profiles p ON p.id = d.eleve_id
  JOIN public.households h ON h.id = p.household_id
  LEFT JOIN public.groupes g ON g.id = d.groupe_id
  LEFT JOIN public.profiles enseignant ON enseignant.id = g.teacher_id
  WHERE (p.household_id = v_foyer OR p.id = v_moi)
    -- p.id = d.eleve_id : le controle porte sur le profil deja borne au foyer, pas sur chaque demande de la table.
    AND coalesce(public.peut_decrire_apprenant(p.id), false)
    AND p.deleted_at IS NULL
    AND h.status = 'active'
    AND h.deleted_at IS NULL
  ORDER BY d.created_at DESC, d.id;
END;
$f$;

DO $apres$
BEGIN
  IF pg_catalog.has_function_privilege('anon', 'public.suivi_demandes_horaires_foyer_v2()', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.suivi_demandes_horaires_foyer_v2()', 'EXECUTE') THEN
    RAISE EXCEPTION 'autre creneau : droits inattendus';
  END IF;
END
$apres$;
