# Payer avant le cours : la chaîne, et comment l'allumer (31/12/2026)

Directeur, 31/12/2026 : « Après l'affectation, le système devrait leur imposer de payer avant la suite. C'est peut-être
imposé, mais l'interface ne le dit pas. » Sources : `DECISION-TARIFS-2026-10-18.md` (moment du premier paiement, 3 jours),
`STRATEGIE-PAIEMENT-2026-11-23.md` D5 et D6. Le réglage `paiement.premier_avant_cours` reste **éteint** tant que le circuit
de paiement n'est pas prouvé avec un vrai paiement.

| Moment | Ce qui se passe | Famille, élève adulte | Enfant | Direction | Enseignant |
| :-- | :-- | :-- | :-- | :-- | :-- |
| Affecté à une classe | Le mois est calculé tout de suite | Accueil, page de la classe : « 55 $ à payer pour Maryam », le mois, « Payer 55 $ » | Rien | Fiche de la classe : qui doit, combien | Rien |
| Réglage allumé | Facture et avis le jour même ; 3 jours (`paiement.delai_jours`) | La même phrase, avec la date et l'heure limites | Rien | La même liste | Rien |
| Délai passé, jamais payé | L'entrée en salle se ferme | « L'entrée en classe est fermée. Elle se rouvre dès que le paiement est reçu. », le même bouton | « Accès à cette classe temporairement indisponible », sans cause | « 55 $ à payer, entrée fermée » | Rien |
| Payé | L'entrée se rouvre, l'avis disparaît | « Paiement confirmé », retour à la page de départ | Entre normalement | « À jour » | Rien |
| Accès offert, bourse entière, classe sans paiement | Rien n'est demandé ni coupé | Rien | Rien | « Rien à payer » | Rien |

**Les élèves déjà affectés, le jour de l'allumage.** Personne n'est coupé d'un coup : le délai part de la facture ou de
l'allumage, le plus tard des deux. Chaque famille dont un élève est en classe et n'a jamais payé reçoit un seul avis. Qui a
déjà payé une fois ne voit rien changer : les rappels du mois restent ceux d'avant.

**Allumer** (une seule écriture, par le pilote, sur ordre du directeur) :

```sql
INSERT INTO public.app_config (key, value) VALUES ('paiement.premier_avant_cours', 'true'::jsonb)
ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value, updated_at = now();
```

L'allumage écrit sa date (`paiement.premier_avant_cours_depuis`), prévient les familles et laisse une ligne
`premier_paiement_allume` au journal (combien de familles prévenues, combien d'échecs). Avant : un vrai paiement abouti, les
migrations `20261226401000` à `20261226401400` installées, et l'interrupteur « Paiement demandé » éteint sur les classes qui
ne doivent rien demander. Éteindre : la même écriture avec `'false'` ; plus rien ne se ferme.

**La règle d'une classe sans paiement** (relecture du 01/01/2027) :

1. **Il entre, toujours.** Un élève dont la classe ne demande pas de paiement entre, même avec un ancien impayé ou une entrée
   coupée : la coupure est levée à l'extinction et au transfert. La dette d'avant n'est ni effacée ni demandée. La direction
   la lit (« Paiement éteint pour cette classe. 33 $ restent dus au dossier. ») ; la famille ne lit ni « Accès suspendu » ni
   « Payer ». Dans deux classes, une seule qui demande un paiement suffit pour qu'il soit demandé.
2. **Un mois passé en classe éteinte n'est jamais facturé**, même si l'élève en sort ou si la classe se ferme. Dans un même
   mois, une présence en classe allumée rend le mois facturable. La facture déjà émise pour un mois qui ne l'est plus est
   annulée avec sa phrase, jamais effacée.
3. **Trois jours pleins à la reprise** : classe rallumée, ou passage dans une classe allumée. Rien ne se ferme à l'instant ;
   une dette déjà écrite se dit une fois à la famille ; aucune date passée n'est affichée.

`private.sans_paiement(eleve)` dit la classe d'aujourd'hui, `private.cl_adhesion_facturable` la classe du mois,
`private.fac_reprise(eleve)` le début des trois jours.

**Vu, pas construit** : la levée de la coupure est silencieuse (l'avis « L'accès est rétabli : le paiement est reçu » serait
faux) ; un frère ou une sœur dans une classe sans paiement garde son rang de famille, donc la remise des autres ne bouge pas.
