# H3 : le bon canal pour chaque message, et jamais N courriels pour une diffusion

Directeur, 17/12/2026 : « Il y a trop d'emails. Toutes les actions sur l'application envoient des emails, surtout ce qui
est lié aux salles, aux classes. […] imagine lorsqu'on va accepter tous les candidats qui sont presque 800. Ça veut dire
qu'à chaque fois, l'application envoie 800 emails. […] il faut décider et prioriser quand est-ce qu'on envoie un email,
quand est-ce qu'on envoie seulement notification push. […] pas envoyer 800 messages ou bien 2000. »

Sources à lire avant d'écrire : `DECISION-NOTIFICATIONS-COURRIEL-2026-11-01.md` (liste blanche, défaut « application
seulement »), `DECISION-PUSH-2026-11-01.md`, `DECISION-ANNONCES-NOTIFS-2026-11-21.md`,
`supabase/migrations/20261211280000_courriels_quotidien_categories.sql` (pont `public.courriel_depuis_notification`,
interrupteur `private.notification_avec_courriel`), `supabase/functions/courriels-envoi/`, `push-envoi/`,
`_shared/courriel/transport.ts` (Resend).

## 1. Mesures en production (17/12/2026, 7 derniers jours)

102 courriels envoyés : `remplacement_pre_alerte` 24, `seance_annulee` 14, `message_candidat_recu` 13,
`seance_reportee` 9, `candidature_recue` 8, `message_libre` 7, `remplacement_avertissement` 6,
`remplacement_personne_en_salle` 6, `creneau_change` 4, `seance_reportee_direction` 4, autres 7. Push : 12 envois, 6 en
échec ; 19 abonnements. 736 profils enseignants (candidats compris).

## 2. La règle des canaux (arbitrage du pilote du 17/12, amende la liste blanche du 01/11)

| Canal | Pour quoi | Exemples |
| :- | :- | :- |
| **Application** (cloche) | Tout, toujours | — |
| **Push** | Ce qui demande un geste dans l'heure | alertes de remplacement, enseignant en retard ou sorti, séance annulée ou déplacée dans les 24 h, nouveau message, rappel de cours |
| **Courriel** | La trace d'une personne : compte et sécurité, argent, jalons uniques | invitation, mot de passe, paiement demandé / reçu / échoué, remboursement, suspension et rétablissement, candidature reçue, dossier retenu ou refusé, entretien fixé ou annulé, admission, classe attribuée, séance annulée ou reportée **pour la famille concernée** |
| **Jamais de courriel** | Ce qui part à une population ou à la direction pour chaque incident | `remplacement_pre_alerte`, `remplacement_avertissement`, `remplacement_inutile`, `remplacement_personne_en_salle`, `seance_reportee_direction`, `enseignant_sorti_salle`, tout ce qui touche la salle pendant la séance |

## 3. Ce qu'il faut construire (plage `20261217300000`–`20261217399999`, plus les fonctions Edge d'envoi)

1. **Une seule porte de garde dans la file** : `public.courriel_enfiler` refuse (retourne `NULL`, sans erreur) tout
   modèle de la liste « jamais de courriel », qu'il vienne du pont des notifications ou d'un appel direct
   (`remplacement_auto_passer` appelle `courriel_enfiler` directement aux étapes d et e : la garde les couvre sans toucher
   à cette fonction, qui appartient au lot H2). La liste est un réglage `app_config` (`courriels.modeles_jamais`,
   tableau JSON), lu une fois par appel. Recopier le corps de production avant de modifier.
2. `private.notification_avec_courriel` : retirer `remplacement_pre_alerte` et `remplacement_avertissement` de la liste
   blanche (la garde du point 1 suffit, mais la table de décision doit dire la vérité).
3. **Diffusion** : lire `private.com_annonce_distribuer` et le chemin des annonces. Si une annonce écrit une ligne de
   notification par personne et un courriel par personne, la changer pour : une annonce lue par chacun (pas de copie par
   personne si l'écran la lit déjà depuis `com_annonces`), un push par personne abonnée **envoyé par lots** par
   `push-envoi`, et un courriel seulement si la direction coche « importante » ; ces courriels partent par l'API
   d'envoi groupé de Resend (`POST https://api.resend.com/emails/batch`, 100 messages par appel) depuis
   `courriels-envoi` (réserver jusqu'à 100 lignes de la file par passage pour une même catégorie). Vérifier la forme
   exacte de l'API par la documentation (Context7 ou le site de Resend) avant d'écrire.
4. **Push fiable** : lire `push_sortants.derniere_erreur` des échecs ; un refus définitif (404, 410) retire
   l'abonnement ; un refus temporaire est réessayé avec délai croissant (vérifier ce qui existe). Envoi par lots de 500 au
   plus par passage.
5. **La direction** : les incidents de séance lui arrivent en push et dans la cloche (déjà écrits par
   `remplacement_auto_passer` et `as_sorties_enseignant`). Vérifier qu'aucun incident ne lui arrive **seulement** par
   courriel ; sinon ajouter le push au même endroit, sans toucher aux fonctions du remplacement (prévenir le pilote si
   c'est nécessaire, il le confiera à H2).
6. Rien en dur dans Flutter ; aucun écran à créer. Si l'écran des réglages des courriels de la direction
   (`lib/features/admin_courriels/`) affiche une table des canaux, il doit lire la même source.

## 4. Carte des conséquences (dans la PR)

| Geste | Avant | Après |
| :- | :- | :- |
| Un enseignant a 3 min de retard (cycle de pré-alerte) | 1 courriel par enseignant candidat + push | push + cloche, 0 courriel |
| Personne en salle à `T + 3` | 1 courriel par compte de la direction + push | push + cloche |
| Séance reportée faute d'enseignant | courriel à la direction + courriel aux familles | push + cloche à la direction ; courriel aux familles gardé |
| Annonce à toute l'équipe (2 000 personnes) | à mesurer | 1 annonce, push par lots, 0 courriel sauf « importante » (envoi groupé) |
| Paiement reçu, candidature reçue, invitation | courriel | courriel (inchangé) |

## 5. Preuves exigées

- `supabase/tests/scenarios_h3_canaux.sql` : chaque ligne de la carte ; une diffusion de 800 destinataires écrit 0
  courriel ; un modèle interdit appelé directement par `courriel_enfiler` ne crée aucune ligne ; un modèle permis en crée
  une.
- Tests Deno des fonctions d'envoi touchées (`deno test` dans `supabase/functions/`, si Deno est installable ; sinon
  « NON FAIT » avec la cause).
- Sur la base modèle locale : la migration, puis `scenarios_notifications_classes.sql` et tout `scenarios_*courriel*`,
  `scenarios_*push*` existants.
