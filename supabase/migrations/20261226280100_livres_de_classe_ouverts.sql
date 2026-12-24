-- SUPPORTS-BIBLIOTHEQUE (pilote, 23/12/2026, 21 h 34 et 22 h 19) : les livres de
-- classe s'ouvrent.
--
-- Ce fichier fait, en une fois, ce que la direction peut aussi faire livre par
-- livre depuis la fiche de chacun (« Qui peut le voir ») : il ouvre aux inscrits
-- les livres semes par 20261226280000 et encore fermes.
--
-- **A installer en second**, une fois l'application deployee et les livres
-- regardes par la direction. Un livre que la direction aurait deja ouvert,
-- confie a des classes ou archive n'est pas touche.
--
-- Ouvert aux inscrits veut dire : les enseignants, les eleves et les familles
-- dont l'acces est paye, comme tout document des cours (seul le Coran complet
-- reste ouvert sans paiement, regle du 04/11/2026).
--
-- La partie « Lire avec les voyelles » du livre « Apprendre a lire » reste
-- fermee : elle n'a aucune page dans l'application tant qu'elle n'est pas relue.

UPDATE public.library_resource
   SET access_policy = 'inscrits'
 WHERE id IN ('c1a55e00-0000-4000-8000-000000000001',
              'c1a55e00-0000-4000-8000-000000000002',
              'c1a55e00-0000-4000-8000-000000000003',
              'c1a55e00-0000-4000-8000-000000000004',
              'c1a55e00-0000-4000-8000-000000000005')
   AND access_policy = 'admin'
   AND archived_at IS NULL
   AND current_version_id IS NOT NULL;
