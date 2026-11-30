# CL-E1 BARRE et CL-E2 LISTE : progrès (30/11/2026)

Lots écran de `ETUDE-DOMAINE.md` §6 (lignes 5 et 6), sur le contrat serveur déjà en production
(`progres/CL-S2.md` : `lister_classes`, `compteurs_gestion_eleves`). Aucune ligne de serveur. La maquette
`maquettes/classes.html` (écrans « Classes » et « Projection ») est le critère d'acceptation ; ses captures de
référence sont dans `docs/current/captures/E2E/CL-E2/reference/`, les planches maquette | application dans
`docs/current/captures/E2E/CL-E2/comparaison/`, le journal et la liste des écarts dans
`docs/current/captures/E2E/CL-E2/journal.txt`.

## Ce qui est livré (preuve : tests locaux et captures ; rien n'est « fait » avant la preuve du directeur en production)

- [x] **Barre (CL-E1)** : le domaine Classes a quatre entrées (Classes, À ouvrir, Séances, Créneaux vitrine), chacune
  avec le compteur du serveur (`aSurveiller`, `aOuvrir`, `seancesReportees + remplacementsNonPourvus`,
  `creneauxBrouillon`). « Créneaux vitrine » sort d'Opérations ; l'entrée « Pilotage des horaires » en double est
  retirée ; « Demandes des familles » (ADM-06) n'est plus dans la barre (maquette) : sa page reste atteignable par son
  adresse, jusqu'au lot CL-11.
- [x] **Adresses** : `/admin/classes`, `/admin/classes/:id`, `/admin/classes/a-ouvrir`, `/admin/classes/seances`,
  `/admin/classes/creneaux` (+ `/nouvelle`), `/admin/classes/projection`. Les anciennes adresses (`/admin/operations/groupes`,
  `/groupes/:id`, `/pilotage`, `/planning`, `/regroupements`, `/offres`, `/offres/nouvelle`) redirigent **pour toujours**
  (la requête est gardée ; `?etat=attente` devient la vue « Sans enseignant »). `/admin/operations` ouvre les
  Communications.
- [x] **Page Classes (CL-E2)** : liste lue par `lister_classes` (aucun tri ni filtre côté client), vues avec compteurs,
  recherche serveur, filtres en panneau, phase et signaux de chaque ligne, pagination par curseur, trois
  présentations (Liste, Grille, Par horaire), projection sur grand écran, cinq états.
- [x] **Une seule page par chose** : la liste de `groupes_page.dart`, `pilotage_page.dart` et `pilotage_libelles.dart` sont
  supprimés (liste dans la PR). `FicheClasseAdminPage` et les feuilles de création, de placement et d'ajout restent
  (CL-E3 les remplacera).
- [ ] Preuve de production par le directeur : à faire après fusion et installation (aucune migration dans ce lot).

## Ce qui est faux, non prouvé ou bloqué

Voir `journal.txt` (écarts avec la maquette) et la description de la PR.
