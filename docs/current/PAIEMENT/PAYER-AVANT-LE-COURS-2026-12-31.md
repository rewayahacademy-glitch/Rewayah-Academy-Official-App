# Payer avant le cours : la chaîne, et comment l'allumer (31/12/2026)

**ALLUMÉ le 01/01/2027 à 16 h 12 UTC**, sur accord du directeur (`20261226401800`) : 7 élèves prévenus, 0 échec. Partout
où ce document dit « éteint », c'est l'état d'avant. L'affectation d'un enseignant n'attend jamais le paiement.

Directeur, 31/12/2026 : « Après l'affectation, le système devrait leur imposer de payer avant la suite. C'est peut-être
imposé, mais l'interface ne le dit pas. » Sources : `DECISION-TARIFS-2026-10-18.md` (moment du premier paiement, 3 jours),
`STRATEGIE-PAIEMENT-2026-11-23.md` D5 et D6. Le réglage `paiement.premier_avant_cours` reste **éteint** tant que le circuit
de paiement n'est pas prouvé avec un vrai paiement.

| Moment | Ce qui se passe | Famille, élève adulte | Enfant | Direction | Enseignant |
| :-- | :-- | :-- | :-- | :-- | :-- |
| Placé dans une classe, avec ou sans enseignant | Le mois est calculé tout de suite (classe sans enseignant : une fois le réglage allumé) | Accueil, page de la classe : « 55 $ à payer pour Maryam », le mois, « Payer 55 $ » | Rien | Fiche de la classe : qui doit, combien | Rien |
| Réglage allumé | Facture et avis le jour même ; 3 jours (`paiement.delai_jours`) | La même phrase, avec la date et l'heure limites | Rien | La même liste | Rien |
| Délai passé, jamais payé | L'entrée en salle se ferme | « L'entrée en classe est fermée. Elle se rouvre dès que le paiement est reçu. », le même bouton | « Accès à cette classe temporairement indisponible », sans cause | « 55 $ à payer, entrée fermée » | Rien |
| Payé | L'entrée se rouvre, l'avis disparaît | « Paiement confirmé », retour à la page de départ | Entre normalement | « À jour » | Rien |
| Accès offert, bourse entière, classe sans paiement | Rien n'est demandé ni coupé | Rien | Rien | « Rien à payer » | Rien |

**Les élèves déjà affectés, le jour de l'allumage.** Personne n'est coupé d'un coup : le délai part de la facture ou de
l'allumage, le plus tard des deux. Chaque élève en classe qui n'a jamais payé vaut un seul avis à sa famille. Qui a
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

## Payer dès le placement (directeur, 01/01/2027)

> « Il faut que lors de la création de la classe, que le système demande le paiement directement via même l'email. Il faut
> une notification pour dire que votre enfant a maintenant accès à une classe. »
>
> « Quand on affecte l'enfant à une classe, ça ne veut pas dire qu'il est impossible d'affecter l'enseignant avant le
> paiement. […] Côté admin, on a la possibilité d'affecter directement sans attendre le paiement. »

Tout dépend du même réglage, **éteint**. La règle A8 (« aucune facture tant que la classe attend son enseignant »,
`20261210208100`) est caduque dès qu'il est allumé. Migration : `20261226401500_payer_des_le_placement.sql`.

| Moment | Ce qui se passe | Famille, élève adulte | Enfant | Direction |
| :-- | :-- | :-- | :-- | :-- |
| Placé dans une classe, par n'importe quel chemin | Facture tout de suite, depuis le placement | **Un seul avis** (cloche, téléphone, courriel) : la classe, ses jours et ses heures chez lui, la somme, la date limite, « Payer 40 $ » qui ouvre le paiement sur cet élève. L'avis « classe confirmée » ne part pas en plus | « Vous êtes inscrit », jamais l'argent | Fiche de la classe : « 40 $ à payer » |
| Plus aucun cours ce mois-ci | C'est le mois suivant qui est demandé | Le même avis | Rien | La même liste |
| La classe attend son enseignant | Les trois jours courent, rien ne se ferme ; un seul mois est demandé, même si le mois change | « À payer avant le… », jamais « fermé » | Rien | La même liste |
| La direction affecte l'enseignant | **Jamais bloqué, jamais d'étape en plus** | L'avis habituel de l'enseignant | Le même | Une phrase : « 40 $ pas encore payés par les familles. Vous pouvez affecter l'enseignant. » |
| L'enseignant arrive en cours de mois | La facture repart de ce jour | Impayée : elle baisse. Payée : l'écart reste au solde de l'élève et sert à la suite ; rien ne repart sur la carte | Rien | La facture annulée et sa phrase, au journal |
| Trois jours après l'arrivée de l'enseignant, toujours impayé | L'entrée en salle se ferme, comme avant ; l'arrivée de l'enseignant ne ferme jamais la porte le jour même | « L'entrée en classe est fermée… » | Sans cause | « entrée fermée » |

**La classe ferme, ou l'élève en sort, avant son premier cours.** Ce qui n'était pas payé n'est plus demandé : la facture est
annulée avec sa phrase, ni relance ni accès coupé. Ce qui est payé suit le remboursement existant.

**Un élève déjà à jour qui passe dans une classe sans enseignant.** Rien n'est redemandé pendant l'attente ; à l'arrivée de
l'enseignant, seuls les créneaux passés sans lui reviennent à son solde, pas les cours suivis dans son ancienne classe.

**Qui reçoit l'avis.** Le titulaire du foyer, le seul à qui la page de paiement s'ouvre. Le second adulte garde l'avis de la
classe, sans somme. Un enfant à l'accès offert garde l'annonce de sa classe, même si son frère doit payer.

**Éteindre après avoir allumé.** Ce qui a été noté pendant l'attente reste protégé : ni relance, ni accès coupé, et le crédit
arrive avec l'enseignant.

**Les cours non donnés avant le premier enseignant.** Le principe est écrit (si l'académie manque, elle remplace ou
compense). La **forme**, un crédit au solde de l'élève, est un arbitrage du pilote, annoncé au directeur et **pas encore
confirmé par lui : rien ne s'allume avant sa réponse**. Une seule fois ; jamais plus que ce qui a payé ce mois ; rien sur un
accès offert ; la paie de l'enseignant ne change pas. Ce n'est pas la règle du 24/12/2026 (une séance annulée est reportée) :
ici, aucune séance n'existait.

**Les anciens mois sans cours.** Une facture impayée d'un mois fini, émise avant l'allumage, où aucun cours n'a été donné à
l'élève, est mise de côté : ni dans l'avis, ni dans le bandeau, ni dans le total, et elle ne ferme aucune porte. La famille
reçoit l'avis pour le mois réellement dû, et son paiement règle ce mois-là. L'allumage compte ces élèves au journal
(`sans_cours`) ; la direction décide. Pour les lire, sans rien changer : `SELECT * FROM private.fac_impayes_sans_cours();`.
Un mois où un seul cours a été donné reste dû.

**Juste avant d'allumer**, la liste exacte de qui sera prévenu et pour combien, sans rien changer :
`SELECT * FROM private.fac_allumage_apercu();`. Une ligne par élève qui n'a jamais payé ; `prevenu` dit oui ou non, `cause`
dit pourquoi non. Chaque enfant a son avis, à son nom et à sa somme : deux enfants qui doivent, deux avis.

**Il manque un geste** : la direction n'a aucun bouton pour annuler une vieille facture avec un motif. Les trois factures
d'une classe fermée le 29/12/2026 sont annulées par `20261226401600_factures_d_une_classe_fermee.sql`, sur décision du
directeur ; elles gardent leur trace et leur phrase, et l'émission du matin ne les recrée pas.
