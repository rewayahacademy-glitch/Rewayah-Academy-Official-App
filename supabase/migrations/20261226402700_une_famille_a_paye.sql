-- UNE-FAMILLE-A-PAYE (02/01/2027). Aujourd'hui, la direction lit un paiement dans la classe, sans avis
-- (REPRISE-2027-01-01, section 4, point 4). Un paiement en ligne abouti previent la direction, une fois :
-- cloche et telephone, jamais par courriel. Un essai (environnement de test) ne previent personne.
-- Un paiement saisi a la main n'en donne pas : la direction l'a saisi ou valide elle-meme.
-- L'avis ne peut jamais empecher un paiement : un echec ici s'ecrit au journal. Rejouable. Aucune suppression.

-- 1. L'avis : la somme, l'eleve (ou combien d'eleves), et la page ou l'on voit ce paiement.
CREATE OR REPLACE FUNCTION private.direction_dire_paiement(p_commande uuid)
RETURNS integer
LANGUAGE sql
SECURITY DEFINER
SET search_path TO ''
AS $f$
  SELECT coalesce(sum(private.push1_ajouter(p.id, 'paiement_recu',
           pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
             'portee', 'direction', 'commande_id', c.id, 'montant_mineur', c.total_mineur, 'devise', c.devise,
             'eleve', CASE WHEN e.n = 1 THEN e.prenom END, 'nombre', CASE WHEN e.n > 1 THEN e.n END)),
           CASE WHEN NOT private.ge_equipe_a_capacite(p.id, 'eleves.voir') THEN '/admin/finance/paiements'
                WHEN e.n = 1 THEN '/admin/eleves/' || e.seul::text
                WHEN c.household_id IS NOT NULL THEN '/admin/familles/' || c.household_id::text
                ELSE '/admin/finance/paiements' END,
           'recu:' || c.id::text)), 0)::integer
    FROM public.commandes_recharge c
    CROSS JOIN LATERAL (
      SELECT count(*)::integer AS n, min(a.profile_id::text) AS seul, min(nullif(pg_catalog.btrim(x.first_name), '')) AS prenom
        FROM public.commandes_recharge_allocations a JOIN public.profiles x ON x.id = a.profile_id
       WHERE a.commande_id = c.id) e
    CROSS JOIN public.profiles p
   WHERE c.id = p_commande AND c.environnement = 'live'
     AND p.role = 'admin' AND private.ge_equipe_a_capacite(p.id, 'argent.voir');
$f$;
REVOKE ALL ON FUNCTION private.direction_dire_paiement(uuid) FROM PUBLIC, anon, authenticated;

-- 2. Il part au moment ou le paiement vient d'etre credite, dans le declencheur qui dit deja un paiement refuse.
SELECT private.lot1_inserer('private.push1_depuis_commande()'::pg_catalog.regprocedure,
$ancre$        pg_catalog.jsonb_build_object('source_id', NEW.id::text));
    END IF;
  EXCEPTION WHEN OTHERS THEN
    PERFORM private.push1_journaliser('paiement_echoue', NEW.id::text, SQLSTATE);$ancre$,
$neuf$        pg_catalog.jsonb_build_object('source_id', NEW.id::text));
    ELSIF NEW.etat = 'completed' AND OLD.etat = 'allocation_in_progress' THEN
      PERFORM private.direction_dire_paiement(NEW.id);
    END IF;
  EXCEPTION WHEN OTHERS THEN
    PERFORM private.push1_journaliser(CASE WHEN NEW.etat = 'completed' THEN 'paiement_recu' ELSE 'paiement_echoue' END,
                                      NEW.id::text, SQLSTATE);$neuf$);

-- 3. Chez la direction, le paiement d'une famille ne clot que l'echec de CETTE famille, jamais celui des autres.
SELECT private.lot1_inserer('private.push1_apres_notification()'::pg_catalog.regprocedure,
$ancre$         AND n.evenement = 'paiement_echoue'
         AND n.geste_requis AND n.geste_fait_le IS NULL;$ancre$,
$neuf$         AND n.evenement = 'paiement_echoue'
         AND n.geste_requis AND n.geste_fait_le IS NULL
         AND (coalesce(NEW.params ->> 'portee', '') <> 'direction'
              OR EXISTS (SELECT 1 FROM public.commandes_recharge a JOIN public.commandes_recharge b
                           ON b.titulaire = a.titulaire OR b.household_id = a.household_id
                          WHERE a.id::text = NEW.params ->> 'commande_id' AND b.id::text = n.params ->> 'commande_id'));$neuf$);

-- 4. Pas de courriel a la direction a chaque paiement.
INSERT INTO private.notification_courriel (evenement, portee, courriel) VALUES ('paiement_recu', 'direction', false)
ON CONFLICT (evenement, portee) DO NOTHING;
