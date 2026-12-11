-- PROSPECTION-V3, jour 1 (lundi 30/11/2026). « Vas-y » du directeur, 27/11/2026.
--
-- CONTENU RETIRE DU DEPOT PUBLIC (pilote, 11/12/2026). Ce fichier contenait les adresses de courriel et les
-- noms d'organisations tierces destinataires de la prospection, ainsi qu'une signature nominative. Le depot est
-- public : aucune donnee personnelle n'y a sa place (regle du directeur). La migration d'origine a ete installee
-- en production le 30/11/2026 ; la base distante l'enregistre sous son propre horodatage et n'est pas touchee par
-- ce changement. Rejouee sur une base neuve, elle ne fait plus rien : aucune lettre de prospection n'y est
-- enfilee (les scenarios n'en dependent pas ; SCENARIOS-ROUGES, #889, les retirait deja pendant leur rejeu).
-- Les textes des lettres restent dans docs/prospection/v3/lettres.py (sans destinataire).
SELECT 1;
