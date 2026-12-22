-- La paie part au plus tard le 5 du mois suivant : le réglage disait encore 10.
--
-- Le guide de l'enseignant, les décisions de tarif, l'alerte à la direction (du 3 au 5) et ses notifications disent 5.
-- « Mes revenus » montrait pourtant « du 1er au 10 », parce que la valeur posée au départ n'avait jamais été relue. Le
-- contrat lit ce réglage au moment de la signature : il aurait promis 10.
-- Seule la valeur de départ, que personne n'a changée, est corrigée. Un choix de la direction reste le sien.

UPDATE public.app_config
   SET value = '{"jourDebut": 1, "jourFin": 5}'::jsonb
 WHERE key = 'paie.fenetre_versement' AND updated_by IS NULL
   AND value = '{"jourDebut": 1, "jourFin": 10}'::jsonb;
