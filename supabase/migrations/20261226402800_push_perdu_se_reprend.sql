-- PUSH-PERDU (02/01/2027). Un telephone qui recevait les avis peut etre retire par le service de push (reponse 410)
-- sans que la personne l'ait demande ; l'application le prenait alors pour un appareil ou elle avait deja repondu, et
-- ne demandait plus jamais rien. Le serveur dit maintenant quand cet appareil a ete perdu : l'application se reabonne
-- seule si l'autorisation est toujours donnee, sinon elle repose la question une fois. Une personne qui a coupe
-- elle-meme (« personne »), ou dont un autre appareil recoit, n'est pas concernee. Rejouable. Aucune suppression.
SELECT private.lot1_inserer('public.push_mes_reglages(text)'::pg_catalog.regprocedure,
$ancre$    'appareils', (SELECT pg_catalog.count(*) FROM public.abonnements_push a
                   WHERE a.profile_id = v_uid AND a.retire_le IS NULL),$ancre$,
$neuf$    'appareils', (SELECT pg_catalog.count(*) FROM public.abonnements_push a
                   WHERE a.profile_id = v_uid AND a.retire_le IS NULL),
    'perduLe', (SELECT CASE WHEN d.motif_retrait = 'expire' THEN d.retire_le END
                  FROM public.abonnements_push d WHERE d.profile_id = v_uid
                 ORDER BY d.retire_le DESC NULLS FIRST, d.id LIMIT 1),$neuf$);
