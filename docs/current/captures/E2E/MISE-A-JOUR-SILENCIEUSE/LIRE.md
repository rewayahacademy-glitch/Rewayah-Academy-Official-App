# MISE-A-JOUR-SILENCIEUSE et AVIS-EN-HAUT : captures (15/12/2026)

Ces captures viennent des tests du dépôt, lancés contre des faux et avec les vraies polices (`chargerPolicesDuDepot`, `test/capture/outil_capture.dart`), à 390 et à 1440 de large, en français et en arabe. Aucune n'a été prise en production. Les noms (« Famille Exemple », « Maryam Benali ») sont inventés.

Pour les refaire :

- `CAPTURE_DIR=docs/current/captures/E2E/MISE-A-JOUR-SILENCIEUSE flutter test test/features/admin_inscriptions/inscriptions_page_test.dart --plain-name 'captures MISE-A-JOUR-SILENCIEUSE dossier'`
- `CAPTURE_DIR=docs/current/captures/E2E/MISE-A-JOUR-SILENCIEUSE flutter test test/core/version/ligne_version_test.dart --plain-name 'captures MISE-A-JOUR-SILENCIEUSE compte'`

| Image | Ce qu'elle montre |
| :--- | :--- |
| `dossier_avis_en_haut_{fr,ar}_{390,1440}.png` | Le dossier d'une demande, ouvert par-dessus la liste Inscriptions comme en production (`push` : la liste reste montée dessous). Un avis (« Vous avez reçu un nouveau message. ») arrive : il est tout en haut de l'écran, centré. Avant ce lot, au téléphone, il tombait sous la recherche et les filtres invisibles de la liste restée dessous, vers 28 % de la hauteur. |
| `compte_version_a_jour_{fr,ar}_{390,1440}.png` | Le Compte (gabarit commun `PageCompte`, ici un enseignant) : la ligne « Version de l'application », « À jour », et l'action « Rechercher une mise à jour », au-dessus du numéro de version. |
| `compte_version_prete_{fr,ar}_{390,1440}.png` | La même ligne après « Rechercher une mise à jour » quand une nouvelle version est servie : « Une nouvelle version est prête. Elle s'installera seule à la prochaine ouverture. » et l'action « Mettre à jour maintenant », que la personne choisit. Aucun avis, aucun bouton ailleurs. |

## Non montré

- Le rechargement automatique (retour après 30 minutes d'absence, écran d'une version retirée) : il pose l'écran de mise à jour avec Praxis déjà validé (C6-CHARGEMENT), inchangé.
