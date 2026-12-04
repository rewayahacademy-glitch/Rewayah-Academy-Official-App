# UX_REVIEW_CY-E2 : la page d'une demande de créneau (03/12/2026)

- **Étape** : CY-E2, écrans des points 2, 3, 5 et 6 du §1 de `docs/current/RESTE-A-FAIRE-2026-12-01.md`, sur le
  contrat serveur de CY-S2 (`docs/current/GESTION-CLASSES/progres/CY-S2.md`).
- **Demande** : directeur, 01/12/2026 : « quand je clique sur la notif […] ça ne permet pas de visualiser totalement ».
- **Cadre** : `lib/CLAUDE.md` (K-54 à K-59, LISTES-1, défilement du 01/11), `docs/current/DESIGN-GOV-2026-09-26.md`
  (§4, §4 bis), `docs/current/DECISION-DEFILEMENT-2026-11-01.md`, `docs/current/DECISION-FLUIDITE-2026-11-07.md`,
  règle du 21/11/2026 (jamais une carte de téléphone étirée sur toute la largeur d'un ordinateur), consigne 29 du
  03/12/2026 (performance et base d'abord).
- **Sources** : Material 3 (canonical layouts « list-detail » et « supporting pane ») ; Flutter adaptive design
  (points de rupture par largeur disponible) ; Apple HIG (« Layout », action principale en bas sur iPhone) ;
  WCAG 2.2 (1.3.2 ordre de lecture, 1.4.10 reflow, 2.4.3 ordre du focus, 2.5.8 taille de cible) ; Nielsen
  (visibilité de l'état du système, reconnaissance plutôt que rappel) ; Fitts. Pas de navigation web dans cette
  session : règles citées de mémoire.
- **Limite (§4.3)** : aucune règle métier n'est changée par cette revue. Ce que la page propose vient du serveur
  (`gestes`, `creneau_groupe.creer_possible`, `liens`, `contact_permis`) ; l'écran ne décide d'aucun droit.

| Point | Règle | Conclusion | Modification |
| :--- | :--- | :--- | :--- |
| Feuille ou page | Nielsen (visibilité) ; Material 3 « list-detail » | La feuille « Voir la demande » coupait la demande (directeur, 01/12). Une page à son adresse se partage, revient au même endroit et tient tout le contenu. | Page `/admin/operations/demandes-creneaux/<id>` ; l'ancienne feuille (`FeuilleDetailDemande`, `ouvrirDemande`) est supprimée dans la même PR. |
| Ordinateur (900 points et plus) | Material 3 « supporting pane » ; règle du 21/11 | Deux colonnes : le contenu (le créneau, les demandes du même créneau, ce qui a déjà été fait) à gauche, un volet de la largeur `AppPage.largeurVolet` (400) à droite avec les gestes en tête, puis l'élève et la famille. Aucune carte de téléphone étirée. | Vérifié à 1280 et 1440 (captures, tests « Largeurs »). |
| Téléphone (moins de 900 points) | Apple HIG ; WCAG 1.3.2 et 2.4.3 | Une colonne, dans l'ordre de lecture : le créneau, l'élève, la famille, les demandes du même créneau, l'historique, puis les gestes en bas ; l'action principale est la dernière chose de la page (K-56 : bas de la page, jamais au milieu). | `PileCartes`, une seule barre de défilement, celle de la page. |
| Un seul bouton plein | K-56 | L'action principale dépend de la demande : « Créer la classe avec ces demandes » si le serveur le dit possible, sinon « Inviter à choisir dans la vitrine » (demande d'avant la vitrine), sinon « Placer dans une classe », sinon « Proposer un autre créneau ». Les autres gestes sont des `LienFleche` ; « Fermer la demande » reste un bouton discret destructif. | `verifierUnSeulBoutonPlein` dans chaque test de largeur et de geste. |
| « Créer la classe » pour une seule famille | Règle métier (§4.3) | Jamais proposé : le serveur rend `creer_possible` faux et la page ne montre pas le geste, même si la capacité existe. La phrase dit pourquoi (« une seule famille »). | Tests « une seule famille » et « jamais Créer même si le geste du serveur est présent ». |
| Liens d'un volet | Gestalt (alignement) | Les liens des gestes s'alignaient au centre et « Fermer » au début : deux alignements dans la même carte. | Liens au début de la ligne, comme les autres liens de la page (capture du 03/12). |
| Date au milieu d'une phrase | Langue | « Khadija F., le Dimanche 29 novembre » : majuscule fautive en français. | `dateDansPhrase` : minuscule en français, l'anglais garde la sienne ; repris dans la liste (CY-E1) et chez la famille (« Répondez avant le … »). |
| Demande introuvable | K-59 ; Nielsen (sortie) | Une demande qui n'existe plus, ou qu'on ne peut pas lire, ne laisse pas une page vide : phrase, cause, et « Retour aux demandes ». | `EmptyState` actionnable (le registre « subi » cachait l'action). |
| Droit manquant, erreur, hors ligne | K-59 ; un écran a cinq états | 42501 : « accès refusé » sans contenu ; erreur : l'échec commun du serveur (`EtatSysteme`, « Réessayer »), jamais « vérifiez la connexion » pour une panne du serveur ; hors ligne : l'état sans données. | Tests « Etats ». |
| Prise en charge en ouvrant | Nielsen (visibilité) ; consigne 29 | Ouvrir une demande à traiter la prend en charge une fois ; la page relit une fois après le geste, jamais en boucle. | Test « une fois, puis relit une fois », aucune lecture de plus après 2 minutes. |
| La minute d'un autre créneau | K-57 (choisi plutôt que saisi) ; K-58 ; VT-STOCK-E (jamais de formulaire interminable) | Un seul champ pour l'heure et ses minutes, le même que la vitrine et les créneaux publiés (`ChampHeure.minutes`, HORAIRES-MINUTES #820) : on écrit 19:30 ou on le choisit dans le menu, au quart d'heure. Le premier choix de la minute à part (quatre cartes) est retiré. La phrase « Un créneau à la minute ne se regroupe pas encore » ne paraît qu'à la minute. | `ChampHeure.minutes` (04/12, après la fusion de #820). |

Preuves : `test/features/admin_demandes_creneaux/demande_creneau_page_test.dart`,
`test/features/admin_demandes_creneaux/demandes_creneaux_page_test.dart`,
`test/features/notifications/destination_creneaux_test.dart`,
`test/features/suivi_demandes/contre_proposition_test.dart`, captures
`docs/current/captures/E2E/CY-E2/2026-12-03/` (390, 1280 et 1440 ; français clair, arabe sombre ; la page seule, sans la
coquille de l'administration).

Écarts connus : la capture ne montre pas la coquille (barre latérale) de l'administration ; la page n'affiche pas
l'indicateur « attente dépassée » (le seuil en heures n'est pas dans la réponse du serveur).
