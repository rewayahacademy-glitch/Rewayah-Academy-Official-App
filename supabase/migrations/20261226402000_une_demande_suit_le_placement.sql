-- UNE DEMANDE SUIT LE PLACEMENT (directeur, 01/01/2027 : l'eleve « est déjà en classe, mais on lui montre encore sa demande qui
-- n'est pas à jour »). Un eleve place depuis son dossier, une classe ou un transfert gardait sa demande ouverte : elle ne suivait
-- que si la classe naissait de cette demande. Desormais toute entree en classe fait avancer la demande faite avant elle.
--   . une classe satisfait toute demande de classe ; seul un cours individuel satisfait une demande de cours individuel ;
--   . une demande faite apres l'entree reste ouverte ; une fusion de classes ne satisfait rien ;
--   . aucun avis de plus : la famille lit deja celui de la classe, ou du paiement ;
--   . l'accueil ne montre plus le suivi d'un eleve dont la classe a son enseignant. Sans enseignant, le suivi reste : il est vrai.
-- Les demandes deja dans ce cas sont reprises en silence, et comptees. Rejouable, 0 effacement.
SET LOCAL lock_timeout = '5s';

-- La trace : quelle demande, quelle classe, et si l'eleve avait deja son enseignant (aucun avis « tout est pret » n'est alors du).
CREATE TABLE IF NOT EXISTS private.demandes_suivies_au_placement (
  demande_id uuid PRIMARY KEY,
  famille text NOT NULL CHECK (famille IN ('creneau', 'quota', 'ancienne')),
  groupe_id uuid NOT NULL REFERENCES public.groupes(id),
  avec_enseignant boolean NOT NULL,
  reprise boolean NOT NULL DEFAULT false,
  le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp()
);
ALTER TABLE private.demandes_suivies_au_placement ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.demandes_suivies_au_placement FROM PUBLIC, anon, authenticated;
CREATE INDEX IF NOT EXISTS demandes_suivies_au_placement_groupe ON private.demandes_suivies_au_placement (groupe_id);

CREATE OR REPLACE FUNCTION private.demandes_suivre_placement(p_eleve uuid, p_groupe uuid, p_reprise boolean DEFAULT false)
RETURNS integer
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
  v_entree timestamptz;
  v_individuel boolean;
  v_enseignant boolean;
  v_n integer := 0;
  d record;
BEGIN
  SELECT m.joined_at, g.format = 'individuel', g.teacher_id IS NOT NULL AND g.etat = 'active'
    INTO v_entree, v_individuel, v_enseignant
    FROM public.groupe_membres m JOIN public.groupes g ON g.id = m.groupe_id
   WHERE m.student_id = p_eleve AND m.groupe_id = p_groupe AND m.left_at IS NULL AND g.ended_at IS NULL
   ORDER BY m.joined_at DESC LIMIT 1;
  IF NOT FOUND THEN
    RETURN 0;
  END IF;
  FOR d IN SELECT x.id FROM public.demandes_horaires_famille x
            WHERE x.eleve_id = p_eleve AND x.etat = 'envoyee' AND x.created_at <= v_entree
              AND (x.format <> 'individuel' OR v_individuel) FOR UPDATE LOOP
    INSERT INTO private.demandes_suivies_au_placement (demande_id, famille, groupe_id, avec_enseignant, reprise)
    VALUES (d.id, 'creneau', p_groupe, v_enseignant, p_reprise) ON CONFLICT (demande_id) DO NOTHING;
    UPDATE public.demandes_horaires_famille SET etat = CASE WHEN v_enseignant THEN 'enseignant_affecte' ELSE 'classe_validee' END,
           groupe_id = p_groupe, updated_at = pg_catalog.now() WHERE id = d.id;
    v_n := v_n + 1;
  END LOOP;
  -- Les deux files d'avant la vitrine : rien n'y avance, la demande est satisfaite et se ferme.
  FOR d IN SELECT x.id FROM public.demandes_creneau_personnalise x
            WHERE x.eleve_id = p_eleve AND x.etat = 'en_attente_quota' AND x.created_at <= v_entree FOR UPDATE LOOP
    INSERT INTO private.demandes_suivies_au_placement (demande_id, famille, groupe_id, avec_enseignant, reprise)
    VALUES (d.id, 'quota', p_groupe, v_enseignant, p_reprise) ON CONFLICT (demande_id) DO NOTHING;
    UPDATE public.demandes_creneau_personnalise SET etat = 'retiree', retiree_at = pg_catalog.now() WHERE id = d.id;
    v_n := v_n + 1;
  END LOOP;
  FOR d IN SELECT x.id FROM public.matching_requests x
            WHERE x.subject_profile_id = p_eleve AND x.kind = 'horaire_insatisfait' AND x.status = 'pending'
              AND x.created_at <= v_entree FOR UPDATE LOOP
    INSERT INTO private.demandes_suivies_au_placement (demande_id, famille, groupe_id, avec_enseignant, reprise)
    VALUES (d.id, 'ancienne', p_groupe, v_enseignant, p_reprise) ON CONFLICT (demande_id) DO NOTHING;
    UPDATE public.matching_requests SET status = 'approved', decided_at = pg_catalog.now(), decision_reason = 'élève placé dans une classe'
     WHERE id = d.id;
    v_n := v_n + 1;
  END LOOP;
  RETURN v_n;
END;
$$;
REVOKE ALL ON FUNCTION private.demandes_suivre_placement(uuid, uuid, boolean) FROM PUBLIC, anon, authenticated;

-- A la fin de l'operation : le geste qui place depuis la demande l'a deja fait avancer, avec son propre avis.
CREATE OR REPLACE FUNCTION private.demandes_suivre_entree()
RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  BEGIN
    IF NOT EXISTS (SELECT 1 FROM public.groupe_membres m WHERE m.student_id = NEW.student_id AND m.groupe_id <> NEW.groupe_id
                      AND m.left_at = NEW.joined_at AND m.left_reason LIKE 'fusion%') THEN
      PERFORM private.demandes_suivre_placement(NEW.student_id, NEW.groupe_id);
    END IF;
  EXCEPTION WHEN OTHERS THEN
    -- Un placement ne depend jamais d'une demande.
    RAISE WARNING 'demande de % non suivie : %', NEW.student_id, SQLERRM;
  END;
  RETURN NULL;
END;
$$;
REVOKE ALL ON FUNCTION private.demandes_suivre_entree() FROM PUBLIC, anon, authenticated;
DO $declencheur$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t WHERE t.tgrelid = 'public.groupe_membres'::pg_catalog.regclass AND t.tgname = 'demandes_suivre_entree') THEN
    CREATE CONSTRAINT TRIGGER demandes_suivre_entree AFTER INSERT ON public.groupe_membres
      DEFERRABLE INITIALLY DEFERRED FOR EACH ROW WHEN (NEW.left_at IS NULL) EXECUTE FUNCTION private.demandes_suivre_entree();
  END IF;
END
$declencheur$;

-- Aucun avis en double : l'eleve adulte (« votre classe est confirmée »), et « tout est prêt », meme plus tard.
SELECT private.lot1_inserer('public.tc_notification_etape_adulte_autonome()'::regprocedure,
  '     OR NEW.type_public <> ''adulte'' THEN',
  '     OR NEW.type_public <> ''adulte''
     OR (OLD.etat = ''envoyee'' AND EXISTS (SELECT 1 FROM private.demandes_suivies_au_placement s WHERE s.demande_id = NEW.id)) THEN');
SELECT private.lot1_inserer('private.suivi_attente_notifier_pret(uuid)'::regprocedure,
  '       WHERE d.groupe_id = p_groupe
         AND d.etat NOT IN (''refusee'', ''retiree'')',
  '       WHERE d.groupe_id = p_groupe
         AND NOT EXISTS (SELECT 1 FROM private.demandes_suivies_au_placement s
                          WHERE s.demande_id = d.id AND s.groupe_id = p_groupe AND s.avec_enseignant)
         AND d.etat NOT IN (''refusee'', ''retiree'')');

-- L'accueil : un eleve dans une classe qui a son enseignant lit son cours, plus le suivi d'une demande faite avant d'y entrer.
SELECT private.lot1_inserer('public.suivi_attente_foyer()'::regprocedure,
  '    CASE
      WHEN f.close_ THEN
        pg_catalog.now() <=',
  '    CASE
      WHEN EXISTS (SELECT 1 FROM public.groupe_membres gm JOIN public.groupes gg ON gg.id = gm.groupe_id
                    WHERE gm.student_id = f.eid AND gm.left_at IS NULL AND gg.ended_at IS NULL AND gg.teacher_id IS NOT NULL
                      AND gg.etat = ''active''
                      AND (gg.id = f.groupe_id OR (f.created_at <= gm.joined_at AND (f.dformat <> ''individuel'' OR gg.format = ''individuel'')))) THEN
        false
      WHEN f.close_ THEN
        pg_catalog.now() <=');
SELECT private.lot1_inserer('public.suivi_attente_foyer()'::regprocedure,
  'd.type_public AS dtype, d.source,', 'd.type_public AS dtype, d.format AS dformat, d.source,');

-- La reprise : les demandes encore ouvertes d'un eleve deja en classe.
DO $reprise$
DECLARE
  r record;
  v_n integer := 0;
  v_avis bigint;
BEGIN
  SELECT count(*) INTO v_avis FROM public.notifications;
  FOR r IN SELECT DISTINCT ON (m.student_id, m.groupe_id) m.student_id, m.groupe_id, m.joined_at
             FROM public.groupe_membres m JOIN public.groupes g ON g.id = m.groupe_id
            WHERE m.left_at IS NULL AND g.ended_at IS NULL
            ORDER BY m.student_id, m.groupe_id, m.joined_at DESC LOOP
    v_n := v_n + private.demandes_suivre_placement(r.student_id, r.groupe_id, true);
  END LOOP;
  SET CONSTRAINTS ALL IMMEDIATE;
  IF (SELECT count(*) FROM public.notifications) <> v_avis THEN
    RAISE EXCEPTION 'reprise annulee : elle enverrait % avis', (SELECT count(*) FROM public.notifications) - v_avis;
  END IF;
  RAISE NOTICE 'demandes reprises : %', v_n;
END
$reprise$;
