# CL-E3 DOSSIER D'UNE CLASSE : progrès (30/11/2026)

Lot écran de `ETUDE-DOMAINE.md` §6 (ligne 7), sur les contrats serveur `CL-S2.md` (`dossier_classe`,
`eleves_conseilles_classe`) et `CL-S3.md` (les sept gestes). Aucune ligne de serveur. Maquette (critère d'acceptation) :
`maquettes/classes.html`, écrans « Dossier » et « Geste ». Captures, planches et écarts :
`docs/current/captures/E2E/CL-E3/` (`journal.txt`).

## Livré (preuve : tests locaux et captures ; rien n'est « fait » avant la preuve du directeur en production)

- [x] Dossier `/admin/classes/:id` lu par `dossier_classe` : en-tête, faits, signaux et leur geste, élèves et présences, élèves
  conseillés (moteur inverse), enseignant, séances, demandes, pédagogie (blocs de l'ancienne fiche déplacés), réglages, journal.
  Boutons selon `droits` et la capacité `seances.gerer`. Cinq états.
- [x] Une page par geste : `/admin/classes/:id/{placer,retirer,enseignant,regler,creneaux,fermer,date,remplacant}` et
  `/admin/classes/nouvelle` (`creer_classe`, origine main). Clé d'idempotence générée une fois par ouverture ; phrase vraie par
  code de refus (`ge.codes.*`, 26 codes ajoutés) ; attente animée du bouton.
- [x] « Créer une classe » de la page Classes ouvre la page du geste.
- [x] Supprimés : `groupes_page.dart` (`FicheClasseAdminPage`, feuilles de création, d'ajout, de capacité, de nom, de
  réglages, de clôture), `feuille_creneau.dart`, `feuille_reglages_classe.dart`, `duree_creneau.dart`,
  `refus_deplacement_libelles.dart`, `refus_serveur_libelles.dart`, `core/planning/heures_classe.dart`, le repli
  `CreationClasseParServiceGroupes`.
- [ ] Preuve de production par le directeur : à faire après fusion (aucune migration dans ce lot).

## Gardé, et pourquoi

- Fusion, transfert, historique des mouvements (`admin_fusion`), observation de la classe (`FeuilleObservationGroupe`), étape
  de la classe et date d'entrée d'étape (`niveau_classe.dart`) : aucun geste de CL-S3 ne les remplace ; ils gardent leurs feuilles.
- Pédagogie : partage, cahiers, prière, sourates retirables, ligne d'étape : déplacés dans le dossier, pas recopiés.
- `core/admin/personnes_proposables.dart` : a encore des appelants (`enseignants_classe.dart`, page des évaluations).
- `PortCreationClasse`, `CreationClasseSupabase` et la démonstration : plus aucun écran de production ne les lit ; à retirer
  avec le lot qui retire la démonstration des classes (non touché ici).

## Tests

Supprimés avec le code qu'ils visaient (ancienne feuille de création et de réglages, libellés de refus des anciennes
fonctions) : `classe_form_1_test`, `creneau_classe_test`, `refus_*_test`, `horloge_lieu_direction_capture_test`. Leur
objet est repris par `dossier_classe_test.dart` (création, créneaux, refus, clé, motif). Navigation changée seulement :
`classes_adm09_test`, `admin_partage_test`, `service_groupes_supabase_test`, `plafond_classes_test`, `elision_test`.
