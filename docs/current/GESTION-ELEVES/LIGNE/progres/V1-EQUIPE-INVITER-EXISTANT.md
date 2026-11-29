# V1-EQUIPE-INVITER-EXISTANT (29/11/2026)

Demande du directeur : « Inviter un membre de l'équipe, je ne vois plus cela. En plus il faut que le backend permette
d'inviter quelqu'un qui est déjà inscrit comme un enseignant ou candidat. »

Branche `claude/student-management-redesign-c8uhaq-inviter-existant`, migration `20261210197000_ge_equipe_inviter_existant.sql`.

## Ce qui est fait (présent dans le code, testé localement ; rien n'est prouvé en production)

| Objectif | État | Preuve |
| :--- | :--- | :--- |
| Inviter un enseignant ou un comptable déjà inscrit, sans changer son rôle ni créer un second compte | fait | `scenarios_equipe_inviter_existant.sql` a1 à a14, e3 |
| Compte de famille refusé, phrase qui dit de prendre une autre adresse | fait | d1 |
| Consentement : invitation rattachée au profil, capacités posées seulement à l'acceptation, par la personne | fait | a2 (rien avant), a7 à a9 (après), b2 (refus : rien) |
| La direction voit l'invitation en attente, voit le refus, la révoque | fait | a5, b3, c4 à c6 |
| Une adresse de compte existant bascule vers l'invitation du compte | fait | e1 à e3 |
| Nouvelle personne (sans compte) : parcours inchangé | fait | f1, f2, `scenarios_ge_equipe.sql` i1 à i13 |
| Idempotence, capacité `equipe.inviter`, capacité non délégable, capacité non détenue | fait | g1, g2, h1 à h14 |
| Recherche (nom, matricule, adresse exacte), aucune adresse rendue | fait | i1 à i5 |
| Feuille à deux chemins, liste des invitations, révocation | fait | `inviter_existant_test.dart` |
| Entrées : tableau de bord, liste des enseignants (« Ajouter à l'équipe ») | fait | ouvrent la feuille de la page Équipe par `RoutesGestionEleves.equipeInviter` |
| Ligne « Vous êtes invité » pour l'enseignant et le comptable | fait | `BandeauInvitationEquipe`, montée sur la journée et l'accueil du comptable |

## Ce qui reste faux, non prouvé ou bloqué

- **Après acceptation, l'enseignant ou le comptable ne peut pas encore utiliser ses capacités à l'écran** : le routeur ne laisse
  entrer sur `/admin/*` que la direction et les associés (`redirection.dart`), et la coque d'administration est faite pour eux.
  Côté serveur les capacités sont posées sur son compte et ses gestes les lisent ; l'écran de la personne n'a pas de porte vers
  la page Équipe. À décider par le directeur : où cette personne retrouve ses nouveaux droits.
- **Un candidat dont le compte n'est pas ouvert ne peut pas être invité** (`candidat_pas_admis`) : il ne peut ni voir ni accepter
  l'invitation (compte désactivé jusqu'à la Salle des prêts à enseigner). La recherche le montre avec sa raison.
- **Notification** : aucun événement neuf (le CHECK de `public.notifications` reste tel qu'installé, zéro mot d'effacement) ;
  `capacites_changees` porte un paramètre (`invitation`, `invitation_acceptee`, `invitation_refusee`) que l'application lit.
  Pour un comptable, la destination admise la plus proche est `/comptable/tresorerie/paiements-familles` ; sa ligne d'invitation
  est sur `/comptable`. Non prouvé en production.
- **Recherche globale** : elle ne porte aucune action d'écriture (son en-tête le dit) ; aucune entrée n'y a été ajoutée.
- Le message de l'application de la personne invitée n'a pas été vu sur un vrai appareil.
