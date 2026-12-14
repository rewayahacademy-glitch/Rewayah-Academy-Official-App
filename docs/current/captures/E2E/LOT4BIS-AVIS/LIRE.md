# LOT 4 bis : captures (PR 955, reprises par le LOT 4 ter)

Ces captures viennent des tests du dépôt, lancés contre des faux et avec les vraies polices : `chargerPolicesDuDepot` de `test/capture/outil_capture.dart`. Elles sont prises à 390 et à 1280 de large. Aucune n'a été prise en production.

Pour les refaire : `CAPTURE_DIR=docs/current/captures/E2E/LOT4BIS-AVIS flutter test --name 'captures LOT 4 bis'` sur les trois fichiers suivants :
- `test/features/admin_inscriptions/inscriptions_page_test.dart`
- `test/features/admin_candidatures/candidatures_lot_test.dart`
- `test/features/creneaux/plages_disponibilite_test.dart`

| Image | Ce qu'elle montre |
| :--- | :--- |
| `lot4bis_01_refus_entier_{390,1280}.png` | Inscriptions, placement groupé. Le serveur refuse le geste entier (`cle_deja_utilisee`, aucune ligne). Le panneau reste ouvert et affiche l'erreur en rouge (« Ce geste a déjà servi pour autre chose… »). Il n'affiche jamais « C'est fait. ». |
| `lot4bis_02_partiel_groupe_{fr,en,ar}_{390,1280}.png` | Inscriptions, placement groupé d'une demande de 3 élèves (Yasmine, Adam, Sara) : 2 placés, 1 refusé, puis « Fermer ». L'avis en haut porte l'icône d'échec et la phrase `fait_partiel_groupe` (« Placés : 2. Refusés : 1. »), sans « La demande est acceptée ». En arabe, la page et l'avis sont de droite à gauche (refaite le 14/12 par le LOT 4 ter : la 1re version montrait 1 élève, « Placés : 1. Refusés : 1. », impossible, et un avis non mis en miroir). La ligne reste « 3 sans classe » : le faux du test ne change pas ses données après le geste. |
| `lot4bis_05_arret_second_paquet_{390,1280}.png` | Inscriptions, placement groupé de 51 élèves (LOT 4 ter) : le premier paquet de 50 est écrit, le second est refusé en entier (`cle_deja_utilisee`). Le panneau dit « Placés : 50. Refusés : 0. », puis la raison de l'arrêt en rouge, puis les 50 lignes placées, dans l'ordre de la page. Le 51e élève n'a pas de ligne : rien n'a été écrit pour lui. |
| `lot4bis_03_rapport_refus_{390,1280}.png` | Candidatures, « Mettre en pause » sur 3 candidatures : 1 traitée, 1 exclue, 1 refusée par le serveur. La phrase de la page dit maintenant « 1 candidature traitée, 1 refusée par le serveur. ». Dans cet hôte de test, il n'y a pas de couche d'avis : la phrase s'affiche dans la page, sans icône. Sa nature d'échec est prouvée par le test `natureRapportLot`. |
| `lot4bis_04_plage_inchangee_{390,1280}.png` | Disponibilités de l'enseignant : la plage enregistrée est identique à une plage déjà posée. « Rien à enregistrer : lundi, de 17 h à 23 h… » s'affiche en information, sans coche. |

Correction du LOT 4 ter : à 390, le menu du haut est la sous-navigation du domaine (pas le sélecteur de file, qui est juste dessous). Sur la file Acceptées, il disait « À décider » : c'était un défaut de l'écran, qui donnait à cette sous-navigation l'adresse nue `/admin/inscriptions`, lue comme la file par défaut. Il dit maintenant « Sections de la page » : Acceptées n'est pas une page de la barre. Le sélecteur de file (« Acceptées ») est caché sous l'avis dans ces captures à 390 (voir le LIRE du LOT 4 ter).

Le titre du panneau a un vrai pluriel (« Placer 1 élève », image 01). La phrase `fait_partiel_groupe` se termine par « Lisez la raison de chaque ligne. » (image 02).
