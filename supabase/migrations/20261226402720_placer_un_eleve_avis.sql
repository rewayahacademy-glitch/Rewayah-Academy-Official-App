-- PLACER UN ELEVE, L'AVIS A L'ENSEIGNANT (suite de 20261226402710) : ECRIT, ETEINT. Accord du directeur attendu.
-- Quand la direction lui propose un eleve, l'enseignant recevrait une ligne dans sa cloche et une notification sur son telephone,
-- qui ouvrent son accueil, ou la proposition l'attend. Aucun courriel. Aucun nom sur l'ecran verrouille.
-- POUR L'ALLUMER, UN SEUL REGLAGE : placement.avis_proposition passe a true (et a false pour l'eteindre).
-- Retirer la proposition, ou y repondre, ecarte l'avis : il ne dit plus vrai. Un CHECK est reecrit (seule exception admise) ; rien ne s'efface. Rejouable.
SET LOCAL lock_timeout = '5s';
DO $checks$
DECLARE v text := (SELECT pg_catalog.pg_get_constraintdef(k.oid) FROM pg_catalog.pg_constraint k
                    WHERE k.conrelid = 'public.notifications'::pg_catalog.regclass AND k.conname = 'notifications_evenement_check');
BEGIN
  IF v IS NULL OR v !~ '^CHECK \(.*\)$' THEN
    RAISE EXCEPTION 'PLACER-UN-ELEVE : forme inattendue de la contrainte';
  END IF;
  IF pg_catalog.strpos(v, '''eleve_propose''') = 0 THEN
    EXECUTE pg_catalog.format('ALTER TABLE public.notifications DROP CONSTRAINT notifications_evenement_check, '
      'ADD CONSTRAINT notifications_evenement_check CHECK (%s OR (evenement = %L)) NOT VALID', pg_catalog.substr(v, 7), 'eleve_propose');
    ALTER TABLE public.notifications VALIDATE CONSTRAINT notifications_evenement_check;
  END IF;
END
$checks$;
INSERT INTO private.notification_courriel (evenement, portee, courriel) VALUES ('eleve_propose', '*', false) ON CONFLICT (evenement, portee) DO NOTHING;
INSERT INTO private.push_evenements (evenement, categorie) VALUES ('eleve_propose', 'classes') ON CONFLICT (evenement) DO NOTHING;
INSERT INTO public.app_config (key, value) VALUES ('placement.avis_proposition', 'false'::jsonb) ON CONFLICT (key) DO NOTHING;

CREATE OR REPLACE FUNCTION private.pla_avis_proposition(p_proposition uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  IF NOT coalesce((SELECT c.value = 'true'::jsonb FROM public.app_config c WHERE c.key = 'placement.avis_proposition'), false) THEN
    RETURN;
  END IF;
  BEGIN
    PERFORM private.push1_ajouter(x.enseignant_id, 'eleve_propose', pg_catalog.jsonb_build_object('prenom', p.first_name, 'proposition', x.id), '/enseignant/journee', x.id::text)
       FROM private.propositions_placement x JOIN public.profiles p ON p.id = x.eleve_id WHERE x.id = p_proposition;
  EXCEPTION WHEN OTHERS THEN
    -- Une proposition ne depend jamais d'un avis.
    RAISE WARNING 'avis de la proposition % non pose : %', p_proposition, SQLERRM;
  END;
END $$;

CREATE OR REPLACE FUNCTION private.pla_avis_clos()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  UPDATE public.notifications n SET ecartee_le = pg_catalog.now()
   WHERE n.destinataire = NEW.enseignant_id AND n.evenement = 'eleve_propose' AND n.params ->> 'source_id' = NEW.id::text AND n.ecartee_le IS NULL;
  RETURN NULL;
END $$;
CREATE OR REPLACE TRIGGER propositions_placement_avis_clos AFTER UPDATE OF etat ON private.propositions_placement
  FOR EACH ROW WHEN (OLD.etat = 'en_attente' AND NEW.etat <> 'en_attente') EXECUTE FUNCTION private.pla_avis_clos();
REVOKE ALL ON FUNCTION private.pla_avis_proposition(uuid), private.pla_avis_clos() FROM PUBLIC, anon, authenticated;
