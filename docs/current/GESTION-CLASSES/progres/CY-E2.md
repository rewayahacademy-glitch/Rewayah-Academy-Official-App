# CY-E2 : les écrans du cycle d'une demande de créneau (03/12/2026)

Écrans des points 2, 3, 5 et 6 du §1 de `docs/current/RESTE-A-FAIRE-2026-12-01.md` (référence :
`docs/current/GESTION-CLASSES/CYCLE-DEMANDE-CRENEAU.md`), sur le contrat serveur de CY-S2
(`docs/current/GESTION-CLASSES/progres/CY-S2.md`, PR #803, fusionnée et installée en production le 03/12). Aucune
migration, aucune fonction serveur retouchée. Revue UX : `docs/current/UX_REVIEW_CY-E2.md`.

## Ce qui est faux, non prouvé ou bloqué

1. **Rien n'est prouvé par le directeur** : testé localement seulement (tests du lot, captures).
2. **Le toucher d'une notification poussée ouvre encore la liste**, pas la demande : la destination enregistrée par le
   serveur reste `/admin/operations/demandes-creneaux` (la contrainte du serveur n'admet que des chemins fixes) et la
   file des notifications poussées la reprend telle quelle. Seule la cloche de l'application calcule la demande ou la
   page filtrée. Corriger demande une destination par demande côté serveur (hors de ce lot).
3. **La minute de l'autre créneau** : depuis la fusion de HORAIRES-MINUTES (#820, 04/12), la feuille prend l'heure et ses
   minutes dans un seul champ (`ChampHeure.minutes`, au quart d'heure) ; le choix de la minute à part (quatre cartes) est
   retiré. Non prouvé par le directeur.
   **Une demande à la minute (19:30) n'entre dans aucun regroupement** : `groupe_creneaux` n'a toujours pas de minutes
   (vérifié le 04/12 sur `main` après CL-SANS-PROF, #807) ; la page le dit (`cy.detail.aLaMinute`) et la feuille aussi
   (« Un créneau à la minute ne se regroupe pas encore »). Corriger demande un lot serveur hors de cette zone.
4. **La page n'affiche pas « attente dépassée »** : le seuil en heures n'est pas dans la réponse de
   `demande_creneau_direction`.
5. **La raison d'une fermeture (`fermeture_raison`) n'est pas montrée à la famille** dans ce lot.
6. **Le repli v1 de la famille** (`suivi_demandes_horaires_foyer` quand la v2 répond PGRST202) ne sert plus en
   production depuis l'installation de CY-S2 ; il reste pour un aperçu branché sur une base plus ancienne. Il n'a pas de
   test unitaire (pas de faux client Supabase dans le dépôt pour ce port).
7. **Les captures montrent la page seule**, sans la coquille (barre latérale) de l'administration.
8. Le cas `I-deux-courriels` de `supabase/tests/scenarios_cy_s1.sql` est rouge le jeudi soir (fixture qui dépend du jour,
   fonction non touchée) : à corriger dans un lot à part.

## Ce qui change

| Où | Changement |
| :--- | :--- |
| `lib/features/admin_demandes_creneaux/demande_creneau_page.dart` (nouveau) | La demande en entier, à son adresse `/admin/operations/demandes-creneaux/<id>` : le créneau (état, à la minute, origine, public, langue, reçue, attente, prise en charge, autre créneau proposé et sa réponse), l'élève (âge, genre, tranche, niveau déclaré, langue du cours, lien vers son dossier), la famille (titulaire, langue, fuseau, courriel et WhatsApp si le serveur les rend, lien vers sa page), les demandes du même créneau (nombre sur le seuil, familles, enseignants, places, chaque demande en lien), ce qui a déjà été fait, les gestes. Deux colonnes dès 900 points. |
| `lib/features/admin_demandes_creneaux/demande_entiere.dart` (nouveau) | Lecture en un appel de `demande_creneau_direction(p_demande)` ; `demandeEntiereProvider` relu seulement après un geste. |
| `lib/features/admin_demandes_creneaux/routes_demandes_creneaux.dart` (nouveau) | Les routes du lot (G8) ; une ligne d'inclusion dans `app_router.dart`, page différée. |
| `lib/features/admin_demandes_creneaux/feuilles_demande.dart` | **Supprimés** : `ouvrirDemande`, `FeuilleDetailDemande` et son état (l'ancienne feuille « Voir la demande », environ 150 lignes). Aucun fichier entier supprimé : le reste du fichier (feuilles « Fermer » et « Inviter », messages d'échec) sert encore. La feuille n'avait pas d'adresse : rien à rediriger ; la liste garde la sienne. |
| `lib/features/admin_demandes_creneaux/demandes_creneaux_page.dart` | « Voir », « Prendre en charge » et le toucher d'une ligne ouvrent la page ; la page lit `?vue=` et `?etat=` (lien d'une notification regroupée) ; « Créer » seulement si `creer_possible`. |
| `lib/features/admin_demandes_creneaux/feuille_contre_proposer.dart` | L'heure et ses minutes dans un seul champ (`ChampHeure.minutes`, au quart d'heure, #820) ; la phrase « Un créneau à la minute ne se regroupe pas encore » seulement quand les minutes ne sont pas 00. |
| `lib/core/capacites/notifications_supabase.dart` | `destinationDemandeCreneau` : une seule demande (`nb = 1`, `demande_id` ou `derniere_id`) ouvre la demande ; plusieurs ouvrent la page filtrée (à traiter, vivantes, fermées, par créneau) ; un identifiant illisible ne devient jamais un chemin. Le filtre des paramètres laisse passer `nb`, `heures`, `a_traiter`, `nouvelles_24h`, `acceptees`, `refusees`, `groupe`, `reponse` (deux mots fermés) et le créneau proposé (des entiers bornés). |
| `lib/features/notifications/contenu_notification.dart` | Les phrases au pluriel des notifications regroupées (`demandesAttendent`, `reponses`, `demandesAnnulees`…). |
| `lib/core/offres/demandes_suivi_supabase.dart`, `port_suivi_demandes.dart` | La famille lit `suivi_demandes_horaires_foyer_v2` (repli v1 sur PGRST202), une fois par minute au plus (30 s avant), et seulement quand l'application est vue (`fluxQuandVue`) ; la minute de l'autre créneau. |
| `lib/features/admin_demandes_creneaux/libelles_demandes_creneaux.dart` | `dateDansPhrase` : « le dimanche 29 novembre » (la majuscule fautive venait de CY-E1), repris dans la liste et chez la famille. |

## Performance (consigne 29 du 03/12/2026)

- Ouvrir une demande : **un appel** (`demande_creneau_direction`, 61 à 92 ms mesurés sur la base locale par CY-S2). Le
  geste « Prendre en charge » fait à l'ouverture relit **une fois** ; aucune relecture en boucle (test : aucune lecture de
  plus après 2 minutes).
- Retour à la liste : une relecture de la liste, une seule.
- Famille : une lecture par minute au plus, aucune quand l'application est cachée ; la v2 coûte 1,8 ms contre 25 ms
  pour la v1 (mesure de CY-S2).
- La cloche ne fait aucun appel de plus : la destination se calcule à partir des paramètres déjà lus.

## Ce que le directeur peut tester (production, après fusion)

1. Cloche de la direction, une notification « Nouvelle demande » d'une seule demande : elle ouvre la demande en entier.
   Une notification qui en regroupe plusieurs : la page « Demandes de créneaux », une par une, filtrée sur « À traiter ».
2. Sur la page de la demande : le lien « Ouvrir le dossier de l'élève » et celui de la famille ; ce qui a déjà été fait.
3. Une demande d'une seule famille : aucun « Créer la classe ». Deux familles sur le même créneau : « Créer la classe
   avec ces demandes » en bouton principal.
4. Une demande d'avant la vitrine : « Inviter à choisir dans la vitrine » en bouton principal.
5. « Proposer un autre créneau » : écrire ou choisir 19:30 dans le champ de l'heure ; la famille voit « 19:30 ».

## Tests

- `test/features/admin_demandes_creneaux/demande_creneau_page_test.dart` (contenu, prise en charge une fois, le geste juste
  selon l'origine, minute, états, 390, 1280 et 1440, date dans une phrase).
- `test/features/admin_demandes_creneaux/demandes_creneaux_page_test.dart` (ouvrir la page, filtre lu dans l'adresse,
  « Créer » caché sans `creer_possible`).
- `test/features/notifications/destination_creneaux_test.dart` (destination, filtre des paramètres, pluriels).
- `test/features/suivi_demandes/contre_proposition_test.dart` (minute chez la famille).
- Captures : `test/capture/cy_e2_capture_test.dart`, rangées dans `docs/current/captures/E2E/CY-E2/2026-12-03/`.

## Reprise du 04/12/2026 (après le redémarrage du conteneur)

- `main` fusionnée dans la branche (CL-SANS-PROF serveur, #807 : migrations seulement, aucun fichier Dart commun).
- « 8 ans » insécable dans la carte de l'élève (`LibellesGroupe.insecable`, garde `duree_insecable_3_test`).
- Cinq phrases françaises du lot avaient une espace sécable avant « : » (gardes `ponctuation_fr_test` et
  `typographie_fr_test`) : espace insécable (U+00A0).
- Captures rejouées : octet pour octet identiques à celles du 03/12 (l'espace insécable ne change pas le rendu).
- CI de la PR 822 (tête `a7f542a850`), trois gardes rouges, corrigées ensemble : la liste lit son adresse par
  `adresseRouteurSur` (jamais `GoRouterState.of`, boucle possible) ; « رد الأسرة » sans chadda ; l'échec de lecture
  d'une demande est l'échec commun du serveur (`EtatSysteme`, « Réessayer ») : le texte propre `cy.detail.erreur`
  (« Vérifiez la connexion », faux pour une panne du serveur) est retiré des trois langues.
- Fusion de `main` après HORAIRES-MINUTES (#820, `2ca7feeb08`) : la feuille « Proposer un autre créneau » prend
  désormais l'heure et ses minutes dans `ChampHeure.minutes` ; le choix de la minute à part et la clé
  `cy.proposer.minute` sont retirés ; `cy.proposer.minuteContexte` ne garde que la phrase du regroupement, montrée
  seulement à la minute. Captures `minute_*` rejouées et relues.
