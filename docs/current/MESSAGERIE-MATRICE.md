# Messagerie : matrice des entrées (CONVERSATIONS-PARTOUT)

Lot du 16/11/2026, consigne du directeur : « avoir toujours une vision globale ». Un changement sur un écran peut
casser les autres : cette matrice nomme **chaque fichier de `lib/` qui affiche ou ouvre une conversation**, les rôles
qui l'atteignent, et pour chaque vérification si elle a été faite (avec la preuve) ou non (avec la raison).

**Cette matrice est gardée.** `dart run tool/verifier_conversations.dart` (et son test
`test/tool/verifier_conversations_test.dart`, joué par la CI) relève par recherche tous les fichiers de `lib/` qui
utilisent un composant de conversation, et **échoue** si l'un d'eux n'a pas sa ligne ici (première cellule : son chemin
entre apostrophes inverses), si une ligne nomme un fichier disparu, ou si un écran recompose un en-tête de conversation
au lieu du composant partagé (hors `tool/conversations_tolerees.txt`, qui ne fait que rétrécir). Une future entrée ne
peut donc plus être oubliée.

Statut au dépôt de la PR : *présent dans le code*, *testé localement* (tests Flutter, captures de test) ; **rien n'est
prouvé en production** : « fait » veut dire « prouvé par le directeur en production ». La recette du directeur se fait
entrée par entrée, à partir de ce tableau.

## Les entrées

La colonne « 768 » (tablette debout) date du 24/12/2026. Le tableau ne regardait que 390 et 1440 : la page Messages laissait
256 points à la conversation à 768, moins qu'un téléphone, et aucune case ne le disait.

| Fichier | Rôles | Ce qu'il fait | 390 | 768 | 1440 | fr | ar | clair | sombre | liste vide | longue | image | échec | retour | cloche | non lus | Écart |
| :--- | :--- | :--- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | :--- |
| `lib/core/widgets/fil_discussion.dart` | tous | **1.** Le fil : bulles, champ, images, échec, cœurs | V-MSG | V-TAB | V-MSG | V-MSG | V-MSG | V-MSG | V-MSG | V-TUT (fr) ; N-VIDE (ar) | V-PAGES | V-IMG | V-IMG | V-RET | N-CLOCHE | sans objet (le fil ne porte pas de badge) |  |
| `lib/core/widgets/ligne_conversation.dart` | tous | **2.** Une ligne de la liste des conversations (aperçu « Photo ») | V-MSG | V-TAB | V-MSG | V-MSG | V-MSG | V-MSG | V-MSG | V-TUT (fr) ; N-VIDE (ar) | N-LONG | V-IMG (aperçu « Photo » : `images_correctif_test.dart`) | =ligne 1 | =ligne 9 | N-CLOCHE | affichage V-NL-LISTE ; justesse N-NL-PROD |  |
| `lib/core/widgets/page_conversation_plein_ecran.dart` | tous (téléphone) | **3.** La page plein écran d'une conversation | V-MSG | sans objet (téléphone) | V-MSG | V-MSG | V-MSG | V-MSG | V-MSG | =ligne 1 | N-LONG | =ligne 1 | =ligne 1 | V-RET | N-CLOCHE | sans objet |  |
| `lib/features/com_messages/barre_conversation.dart` | tous | **4.** La barre compacte : retour ou croix, avatar à côté du nom, « Ouvrir dans Messages » | V-MSG | V-DOS | V-MSG | V-MSG | V-MSG | V-MSG | V-MSG | =ligne 6 | N-LONG | =ligne 1 | =ligne 1 | V-RET | N-CLOCHE | sans objet |  |
| `lib/features/com_messages/entete_fil_contexte.dart` | tous (tablette, ordinateur) | **5.** L'en-tête de contexte du fil (page à titre) | V-MSG | V-TAB | V-MSG | V-MSG | V-MSG | V-MSG | V-MSG | =ligne 6 | N-LONG | =ligne 1 | =ligne 1 | V-RET | N-CLOCHE | badge d'attention du fil (`badgeDuFil`) ; N-CAP ; N-NL-PROD |  |
| `lib/features/com_messages/fil_contextuel.dart` | tous | **6.** Le fil d'une conversation métier (barre ou en-tête, fil, saisie) | V-MSG | V-TAB | V-MSG | V-MSG | V-MSG | V-MSG | V-MSG | V-TUT (fr) ; N-VIDE (ar) | V-PAGES | V-IMG | V-IMG | V-RET | N-CLOCHE | dit que le dernier message reçu a été vu, la page le marque lu alors, jamais avant : V-LU ; V-NL-LISTE (`messages_lu_anticipe_test.dart`) ; N-NL-PROD |  |
| `lib/features/com_messages/fil_en_place.dart` | direction (dossier candidat) | **7.** Le fil ouvert dans une page sans la quitter ; barre compacte, plein écran | V-DOS | V-DOS | V-DOS | V-DOS | V-DOS | V-DOS | N-CAP | N-CAP | V-PAGES | =ligne 1 (V-IMG) | =ligne 1 (V-IMG) | V-RET | N-CLOCHE | marque le fil lu quand le dernier message reçu a été vu (V-LU), puis `onLu` relit les badges du dossier ; N-CAP ; N-NL-PROD |  |
| `lib/features/com_messages/liste_fils.dart` | tous | **8.** La liste des conversations | V-MSG | V-TAB | V-MSG | V-MSG | V-MSG | V-MSG | V-MSG | V-TUT (fr) ; N-VIDE (ar) | N-LONG | V-IMG (aperçu « Photo ») | sans objet (la liste n'envoie rien) | =ligne 9 | N-CLOCHE | affichage V-NL-LISTE ; justesse N-NL-PROD |  |
| `lib/features/com_messages/ligne_fil.dart` | tous | **30.** La ligne d'un fil dans une liste (extraite de la ligne 8 : avatar, titre, aperçu, heure, non lus, « Nouveau ») ; seul endroit qui la compose | =ligne 8 | =ligne 8 | =ligne 8 | =ligne 8 | =ligne 8 | =ligne 8 | =ligne 8 | =ligne 8 | N-LONG | =ligne 8 | sans objet (la ligne n'envoie rien) | =ligne 8 | =ligne 8 | =ligne 8 |  |
| `lib/features/admin_acces_agents/choix_conversations_essai.dart` | direction | **31.** Le choix des conversations d'essai de Praxis : la liste de la messagerie de la direction (`PortMessagesMetier.fils`), chaque conversation posée par la ligne 30 avec une case à cocher, dix au plus | N-CAP | N-CAP | V-PX4 (360) | V-PX4 | V-PX4 | V-PX4 | N-CAP | V-PX4 (phrase « créez d'abord une conversation de test ») | N-LONG (20 résultats au plus, la recherche affine) | =ligne 30 | V-PX4 (phrase et Réessayer, test) | sans objet | =ligne 8 | =ligne 8 | |
| `lib/features/com_messages/messages_page.dart` | enseignant, tuteur, élève adulte, candidat | **9.** La page Messages et ses routes `/…/messages(/:filId)` | V-MSG | V-TAB (famille, enseignant) ; élève adulte et candidat N-CAP | V-MSG | V-MSG | V-MSG | V-MSG | V-MSG | V-TUT (fr) ; N-VIDE (ar) | V-PAGES | V-IMG | V-IMG | V-RET | N-CLOCHE | liste : V-NL-LISTE ; en-tête (`nonLusMessagesProvider`) : V-NL-TETE (direction seulement) ; autres rôles N-ROLE ; N-NL-PROD |  |
| `lib/features/com_messages/messages_admin.dart` | direction | **10.** La page Messages de l'administration | V-ADM | V-TAB | V-ADM | V-ADM | V-ADM (390 arabe) | V-ADM | V-ADM | N-CAP | N-LONG | =ligne 1 (V-IMG) | =ligne 1 (V-IMG) | V-RET | N-CLOCHE | V-NL-TETE (en-tête de l'administration, 320, 599, 1440) et V-NL-LISTE ; N-NL-PROD |  |
| `lib/features/com_messages/entree_messages_contexte.dart` | selon l'objet (voir lignes 14 à 20) | **11.** La rangée « Écrire à … » d'un dossier, d'une Classe ou d'un élève ; ouvre la page Messages ou le volet | N-CAP | N-CAP | N-CAP | N-CAP | N-CAP | N-CAP | N-CAP | N-CAP | N-CAP | N-CAP | N-CAP | V-RET (volet du dossier) | N-CLOCHE | affichage V-NL-ENT (administration, enseignant, tuteur, états) ; N-NL-PROD |  |
| `lib/features/com_messages/entree_messages_candidature.dart` | candidat | **12.** La rangée des messages du candidat avec la direction | N-CAP | N-CAP | N-CAP | N-CAP | N-CAP | N-CAP | N-CAP | N-CAP | N-CAP | N-CAP | N-CAP | N-ROLE | N-CLOCHE | affichage V-NL-CAND ; N-NL-PROD |  |
| `lib/features/admin_candidature/candidature_page.dart` | direction | **13.** Le dossier d'un candidat : volet (ordinateur) ou page plein écran (téléphone) | V-DOS | V-DOS | V-DOS | V-DOS | V-DOS | V-DOS | N-CAP | N-CAP | N-LONG | =ligne 1 (V-IMG) | =ligne 1 (V-IMG) | V-RET | N-CLOCHE | le volet marque lu puis relit l'entrée (`_messagesLus`) ; N-CAP ; N-NL-PROD |  |
| `lib/features/admin_candidature/dossier_trois_etages.dart` | direction | **14.** Le dossier à trois étages ; pose l'entrée des messages | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | V-RET | N-CLOCHE | =ligne 11 |  |
| `lib/features/admin_candidature/volet_conversation.dart` | direction | **15.** Le volet et la page plein écran de la conversation du dossier | V-DOS | V-DOS | V-DOS | V-DOS | V-DOS | V-DOS | N-CAP | N-CAP | N-LONG | =ligne 1 (V-IMG) | =ligne 1 (V-IMG) | V-RET | N-CLOCHE | =ligne 7 |  |
| `lib/features/admin_dossiers/detail_dossier.dart` | direction | **16.** Le dossier d'un enseignant ou d'un tuteur ; pose l'entrée des messages | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | N-CAP | N-CLOCHE | =ligne 11 |  |
| `lib/features/acces_finance/acces_finance.dart` | tuteur, élève adulte | **33.** L'accès en pause, dans la version des magasins seulement (`VersionMagasin`) ; sous le bandeau, pose l'entrée des messages du dossier de la personne avec la direction (MAGASINS-1223, 23/12/2026) | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | N-CLOCHE | =ligne 11 ; présence vérifiée par `test/magasin/parcours_version_magasin_test.dart` |  |
| `lib/features/classe_tuteur/classe_tuteur_page.dart` | tuteur | **17.** La Classe de l'enfant ; pose l'entrée des messages | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | N-CLOCHE | =ligne 11 (tuteur : V-NL-ENT) |  |
| `lib/features/enseignant_classes/mes_classes_page.dart` | enseignant | **18.** Mes Classes ; pose l'entrée des messages | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | N-CLOCHE | =ligne 11 (enseignant : V-NL-ENT) |  |
| `lib/features/fiche_groupe/fiche_groupe_page.dart` | enseignant | **19.** La fiche d'une Classe ; pose l'entrée des messages | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | N-CLOCHE | =ligne 11 (enseignant : V-NL-ENT) |  |
| `lib/features/ma_classe_adulte/ma_classe_adulte_page.dart` | élève adulte | **20.** Ma classe ; pose l'entrée des messages | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | =ligne 11 | N-CLOCHE | =ligne 11 ; élève adulte N-ROLE ; N-NL-PROD |  |
| `lib/features/dossier/attente_page.dart` | candidat, tuteur ou élève adulte en attente | **21.** La page d'attente ; depuis PE-B4 (20/11/2026) elle ne pose l'entrée des messages de la candidature que pour un candidat au compte suspendu, les autres candidats ont l'accueil de la ligne 32 ; **depuis AUDIT-FAMILLE-3 (22/11/2026) elle pose aussi la même entrée (`EntreeMessagesCandidature`, fil « candidature », aucun second circuit) à une famille ou un élève adulte dont la demande attend, est à compléter ou refusée** (migration `20261201012000` : le titulaire en attente est un appelant de la messagerie, il ne voit que ce fil ; la direction de toute catégorie le lit) | =ligne 12 | =ligne 12 | =ligne 12 | =ligne 12 | =ligne 12 | =ligne 12 | =ligne 12 | =ligne 12 | =ligne 12 | =ligne 12 | =ligne 12 | =ligne 12 | N-CLOCHE | candidat en salle d'attente, « Écrire à l'Administration » : V-NL-CAND ; N-NL-PROD |  |
| `lib/features/candidature/messages_candidat.dart` | candidat | **32.** L'onglet Messages de l'accueil du candidat (PE-B4 ; rubriques du 20/11/2026) : la conversation de la candidature ouverte sur place (`FilEnPlace`, le même fil que la page Messages, non modifié) quand elle existe ; sinon l'entrée des messages de la candidature (la même que la ligne 12), qui l'ouvre à la demande | =ligne 12 | =ligne 12 | =ligne 12 | =ligne 12 | =ligne 12 | =ligne 12 | =ligne 12 | =ligne 12 | =ligne 12 | =ligne 12 | =ligne 12 | =ligne 12 | N-CLOCHE | candidat en salle d'attente, « Écrire à l'Administration » : V-NL-CAND ; N-NL-PROD |  |
| `lib/features/com_messages/fil_libre.dart` | contrôleur | **29.** Le fil d'une conversation qui n'est pas un fil de Messages (échanges d'une mission) : barre libre et fil plein écran | V-CTR | N-CAP | N-CAP | N-ROLE | N-ROLE | N-ROLE | N-ROLE | N-ROLE | N-LONG | sans objet | =ligne 1 | V-RET | N-CLOCHE | sans objet |  |
| `lib/features/comptable/beneficiaires/fil_profil_paiement_page.dart` | comptable | **22.** Le fil « Profil de paiement » d'un bénéficiaire | V-CPT (barre compacte et fil plein écran, `relance_fil_test.dart`) | N-CAP | N-CAP (page à titre, inchangée sur ordinateur) | V-CPT | N-CAP | V-CPT | V-CPT | V-CPT (fil vide) | N-LONG | =ligne 1 | =ligne 1 | V-RET | N-CLOCHE | N-ROLE (aucun badge de non lus sur ce fil ; la lecture le marque lu) | Au téléphone : la page est une page à elle (`PageConversationPleinEcran`, `BarreConversation`, fil plein écran), comme Messages ; le message modèle reste en brouillon dans le champ. Cause du premier échec trouvée et corrigée dans le composant : quand la capacité d'écrire arrivait après le premier rendu, `FilDiscussion` ne rebranchait pas la mémoire des brouillons (`_preparerBrouillon`, aussi dans `didUpdateWidget`). Sur ordinateur : page à titre, inchangée. |
| `lib/features/controleur/echanges_controleur_page.dart` | contrôleur | **23.** Les échanges du contrôleur avec l'administration, sur une mission | V-CTR (barre compacte et fil plein écran : `echanges_controleur_test.dart`, `echanges_compact_superpos_test.dart`) | N-CAP | V-CTR (page à titre, contexte épinglé en lignes) | N-ROLE | N-ROLE | N-ROLE | N-ROLE | N-ROLE | N-LONG | sans objet (aucun envoi d'image) | tests `echanges_controleur_test.dart` (ligne d'échec et menu) | V-RET | N-CLOCHE | N-ROLE | Au téléphone le fil passe par `FilLibre` (barre `BarreConversation.libre` : Classe et date au titre, heure en ligne fine) ; la phrase de contexte épinglée n'existe plus à ce gabarit. Rôle non montable avec un vrai compte. |
| `lib/core/router/app_router.dart` | tous | **25.** Les routes `/…/messages(/:filId)` (attente, tuteur, enseignant, administration) qui montent la page Messages ; au téléphone `…/messages/:filId` est une page à elle | =ligne 9 | =ligne 9 | =ligne 9 | =ligne 9 | =ligne 9 | =ligne 9 | =ligne 9 | =ligne 9 | N-LONG | =ligne 1 | =ligne 1 | V-RET | N-CLOCHE | en-tête de navigation : V-NL-TETE (direction) ; autres rôles N-ROLE ; N-NL-PROD | |
| `lib/features/_dev/galerie/catalogue_galerie.dart` | aucun (outil) | **26.** La galerie de composants | N-DEV | N-DEV | N-DEV | N-DEV | N-DEV | N-DEV | N-DEV | N-DEV | N-DEV | N-DEV | N-DEV | N-DEV | N-DEV | N-DEV |  |
| `lib/features/demo/communications/com_messages_demo.dart` | aucun (démonstration) | **27.** Les Messages de démonstration | N-DEV | N-DEV | N-DEV | N-DEV | N-DEV | N-DEV | N-DEV | N-DEV | N-DEV | N-DEV | N-DEV | N-DEV | N-DEV | N-DEV |  |
| `lib/features/demo/communications/com_vocal_demo.dart` | aucun (démonstration) | **28.** Le vocal de démonstration | N-DEV | N-DEV | N-DEV | N-DEV | N-DEV | N-DEV | N-DEV | N-DEV | N-DEV | N-DEV | N-DEV | N-DEV | N-DEV | N-DEV |  |

### Légende des cases

- **V-xxx** : vérifié ; le code renvoie à la capture ou au test nommé dans la légende des preuves.
- **N-xxx** : non vérifié, pour la raison donnée dans la légende des raisons.
- **=ligne N** : la case est celle du fichier de la ligne N (le fichier ne dessine rien de lui-même).

### Légende des preuves

- **V-DOS** : captures `apres/dossier_candidat_{390,1440}-{fr,ar}.png` (et `avant/` pour l'ancien rendu), clair ; test `test/features/admin_candidature/conversation_mise_en_page_test.dart` (390, 390 court, texte ×2, clavier, 320 texte ×2 clavier, 768, 1440, fr et ar : une barre, rien de l'ancien en-tête, marge, aucune exception).
- **V-MSG** : captures `messagerie/bulles-fil-{390,1440}-{fr,ar}-{clair,sombre}.png`, `messagerie/bulles-liste-390-{fr,ar}-{clair,sombre}.png`, `messagerie/messagerie-{1440,390}-{fr,ar}.png` et `-clavier.png`.
- **V-TAB** (TABLETTE-ORDINATEUR-3, 24/12/2026) : la page Messages sur une tablette debout et un petit téléphone couché, pour la famille, l'enseignant et la direction : captures `docs/current/captures/E2E/tablette-ordinateur-lot3/{avant,apres}/` (conversation ouverte à 740 couché, 768 et 820, liste seule à 768, arabe, sombre, texte agrandi) ; test `test/features/com_messages/messages_tablette_test.dart` (744, 768, 820 et 834, fr, ar et en : la conversation a plus de place que la liste, jamais moins de 320 points, aucun mot coupé, « Écrire un message » entier ; texte ×1,3 et ×2, téléphone couché de 740 et 812, ou de 844 au texte ×1,3 : une surface à la fois, la flèche rend la liste ; téléphone debout, 844 couché, tablette couchée et ordinateur inchangés). TABLETTE-ORDINATEUR-4 (25/12/2026) : chaque nom de la liste est entier (deux lignes au plus, l'heure dessous) à 744, 768, 820 et 834 debout au texte normal, et sur téléphone, tablette couchée et ordinateur au texte ×1,5 et ×2 ; à 768, deux colonnes à ×1,06 et une surface à ×1,08 ; le champ reste au-dessus du clavier, ouvert d'un coup, par pas ou sur un appareil lent, sur un téléphone couché de 667, 740, 844 et 932 et à 1024, texte ×1, ×1,5 et ×2 ; mêmes tests, `test/core/widgets/ligne_conversation_test.dart` et `test/widgets/page_shell_hauteur_corps_test.dart` ; captures `docs/current/captures/E2E/tablette-ordinateur-lot4/{avant,apres}/messages-*` ; la liste et la conversation, montées à 430, 600, 700 et 834, sur un téléphone couché de 667 et 932, et au texte ×1,3 et ×1,5 : `test/features/pages_par_appareil_test.dart`. TABLETTE-ORDINATEUR-5 (25/12/2026) : le clavier refermé, « Écrire un message » reste entier à l'écran sur un téléphone couché de 667, 740, 844 et 932, texte ×1, ×1,5 et ×2 ; une conversation longue garde ce qu'on lisait en bas, clavier ouvert puis refermé, à 768 × 1024, 1024 × 768 et 1024 × 690 ; à partir de 600, chaque nom de la liste est entier, sur autant de lignes qu'il faut (844, 932, 1024, 1280 et 1440, texte ×1 à ×2 ; 768) ; chez la direction, une alerte urgente qui arrive laisse le message commencé et le curseur dans la case ; mêmes tests, `test/features/alertes/alerte_page_ouverte_test.dart`, et `test/features/comptable/beneficiaires/voir_fil_test.dart` pour la ligne 22 ; sur une tablette et un ordinateur, des messages plus anciens qui arrivent pendant qu'on lit plus haut ne déplacent plus le message lu, et un message envoyé se voit en entier, que le clavier bouge ou non (768 × 1024 et 1024 × 690, l'enseignant) : `test/core/widgets/fil_lecture_tenue_test.dart` et `test/features/com_messages/clavier_et_anciens_messages_test.dart` ; deux noms arabes longs, l'heure à côté ou dessous : `ligne_conversation_test.dart` ; captures `docs/current/captures/E2E/tablette-ordinateur-lot5/{avant,apres}/`.
- **V-RES** (TABLETTE-ORDINATEUR-6, 26/12/2026 ; lignes 1 à 10 et 22) : rien ne bouge tout seul. Le réseau coupe, puis revient, dans une conversation ouverte (famille, enseignant, direction ; de 320 à 1440, clavier fermé ou ouvert ; texte jusqu'à ×2, arabe, Mode Accessibilité) : aucun texte ne change de place, « Écrire un message » reste au-dessus du clavier, « Vous êtes hors ligne » se lit sous le nom, ou l'icône « hors ligne » sur le cercle « Mon compte » là où il se voit (TABLETTE-ORDINATEUR-7 : `test/core/reseau/coupure_au_cercle_test.dart`), un message qui ne part pas reste « non confirmé » et se renvoie : `test/features/com_messages/coupure_sans_bouger_test.dart` ; la conversation d'un paiement : `test/features/comptable/beneficiaires/relance_fil_test.dart` ; la liste : `test/core/reseau/coupure_des_pages_test.dart`. On lit plus haut, un message arrive : au téléphone, ce qu'on lit garde sa place (`test/core/widgets/fil_lecture_tenue_telephone_test.dart`) ; partout, l'avis « Vous avez reçu un nouveau message. » passe une fois et mène au message (`test/core/widgets/fil_nouveau_plus_bas_test.dart`, `test/features/com_messages/nouveau_message_plus_bas_test.dart`). Captures `docs/current/captures/E2E/tablette-ordinateur-lot6/{avant,apres}/` et `tablette-ordinateur-lot7/{avant,apres}/`.
- **V-ADM** : captures `messagerie/bulles-admin-1440-fr-clair-{fil,liste}.png` et `autres_entrees/com_admin_messages_{390_clair,390_rtl_clair,1440_clair,1440_sombre,390_sombre}.png`.
- **V-TUT** : captures `autres_entrees/com_messages_fil_tuteur_*`, `com_messages_fil_contexte_enseignant_*`, `com_messages_liste_tuteur_*`, `com_messages_vide_tuteur_*`, `com_messages_hors_ligne_tuteur_*` (390 clair, 390 arabe, 1440, sombre). `com_messages_hors_ligne_tuteur_*` montre l'ancienne bande, retirée le 26/12/2026 (V-RES).
- **V-CPT** : captures `autres_entrees/com_fil_profil_{390x844@3_light,390x844@3_dark,320x640@2_x2_light}.png` (français seulement) : **captures de l'ancienne mise en page au téléphone** ; la nouvelle (barre et fil plein écran) n'est prouvée que par le test `relance_fil_test.dart`, sans capture régénérée.
- **V-CTR** : tests `echanges_controleur_test.dart` et `echanges_compact_superpos_test.dart` (320 ×2, 390, 1440, fr et ar : la barre au téléphone, le contexte en lignes sur ordinateur) ; **aucune capture** de la nouvelle page.
- **V-PX4** : captures `docs/current/captures/E2E/PX-4/praxis_*_{fr,ar}_360.png` (le choix des conversations d'essai est dans la carte des réglages de la section Praxis) ; test `test/features/admin_acces_agents/section_praxis_test.dart` (cocher, dix au plus, recherche, liste vide, liste illisible, refus de la double vérification).
- **V-IMG** : captures `docs/current/captures/E2E/IMAGES-CORRECTIF/` (envoi en cours, échec, menu, après envoi, destinataire : 390 fr et ar) et `docs/current/captures/E2E/IMAGE-EXPEDITEUR/` (1440) ; tests `images_correctif_test.dart`, `images_messagerie_test.dart`, `image_expediteur_test.dart`.
- **V-PAGES** (PE-D1 MESSAGERIE-FIABLE, 20/11/2026) : un long fil se lit par pages de 50 en remontant (`com_lire_fil_page`, migration `20261130960000`, scénario `supabase/tests/scenarios_com_lire_fil_page.sql`) ; la lecture ne saute pas (au plus 1 point) au téléphone (fil plein écran) et sur ordinateur (vrai sur tablette et ordinateur seulement depuis TABLETTE-ORDINATEUR-5, voir V-TAB : avant, elle sautait dès que les messages n'avaient pas tous la même hauteur) ; l'échec d'une page se dit avec « Réessayer » ; tests `test/features/com_messages/messagerie_fiable_pages_test.dart` et `messagerie_fiable_test.dart` (300 messages fictifs, rapprochement par clé d'envoi, réessai automatique, refus du serveur) ; captures `docs/current/captures/E2E/pe-messagerie-fiable/` (390, fr et ar, clair et sombre). **Non prouvé en production** : la migration n'est pas installée ; tant qu'elle ne l'est pas, l'application lit le fil d'un bloc comme avant.
- **V-RET** : tests de retour : `conversation_dans_dossier_test.dart` (replier le volet ou la page, adresse du dossier inchangée), `messages_page_test.dart`, `messagerie_plein_ecran_test.dart`.

### Légende des preuves « non lus »

- **V-LU** (TABLETTE-ORDINATEUR-8, 26/12/2026 ; lignes 6, 7, 9, 10 et 22) : un message est « lu » quand sa fin a été à l'écran,
  la page de la conversation au-dessus, l'application vue ; pas quand la conversation était ouverte. On lit plus haut, un message
  arrive : il reste non lu, et l'alerte « message reçu », que le serveur ferme à la lecture, reste jusqu'à ce qu'on l'ait vu :
  `test/features/com_messages/lu_quand_vu_test.dart` (Messages et la conversation ouverte sur place, de 390 à 1440, texte ×2,
  lecture seule ; la conversation d'un paiement). Captures `docs/current/captures/E2E/tablette-ordinateur-lot8/{avant,apres}/`.
- **V-NL-LISTE** : la pastille du nombre de non lus dans la liste et son retrait après lecture : `ligne_conversation`, `messages_page_test.dart`, `messages_lu_anticipe_test.dart`, `badge_non_lu_test.dart`.
- **V-NOUVEAU** (NOUVEAU-FILS, 16/11/2026) : le badge « Nouveau » dans la ligne (`ligne_conversation`, composant `badge_nouveau`), « Nouveau · aucun message » pour une conversation vide, le filtre « Nouveaux » de `liste_fils` : `test/features/com_messages/nouveau_fils_test.dart` ; la règle (moins de 7 jours, aucune lecture de l'équipe) est au serveur, `supabase/tests/scenarios_nouveau_fils.sql`. À 390 avec les vraies polices, les trois puces (Tous, Non lus, Nouveaux) tiennent sur la rangée (captures `NOUVEAU-FILS`) ; quand elles ne tiennent pas (texte agrandi, polices de test), la règle de `RangeeFiltres` range le reste sous « Plus » et le test le vérifie.
- **V-NL-ENT** : le badge de la rangée « Écrire à … » (entrée contextuelle) : `entrees_admin_test.dart`, `entrees_enseignant_test.dart`, `entrees_tuteur_test.dart`, `entrees_etats_test.dart`.
- **V-NL-CAND** : le candidat en salle d'attente, « Écrire à l'Administration », nombre et badge : `messages_candidat_test.dart` (et capture `messages_candidat_capture_test.dart`).
- **V-NL-TETE** : le nombre dans l'en-tête de navigation (`nonLusMessagesProvider`) : `test/widgets/admin_shell_messages_test.dart` (320, 599, 1440), direction seulement.
- **N-NL-PROD** : **la justesse du nombre n'est pas vérifiée en production** : les tests vérifient que le nombre donné par le port s'affiche (et baisse à la lecture), pas que le serveur le calcule juste (`com_fil_json`, non lus d'un fil) ; noté « non vérifié en production » tant que le directeur ne l'a pas vu.

### Légende des raisons

- **N-PROD** : aucun accès à l'application déployée ni à la base de production dans ce lot : seuls des ports de démonstration et des doubles de test ont servi ; à vérifier par le directeur en production.
- **N-ROLE** : ce rôle n'a pas de compte de démonstration qui atteigne cet écran ; l'écran n'a été monté que sous un autre rôle ou par un test.
- **N-CAP** : aucune capture de cette case dans ce lot ; le comportement vient du composant partagé (lignes 1, 6, 7) qui, lui, est capturé.
- **N-LONG** : aucune capture ni test d'une conversation de plus de vingt messages ; défilement et groupes de messages non rejoués ici.
- **N-CLOCHE** : la cloche ouvre `destination`, une route fournie par le serveur ; aucune notification de message en démonstration ni en test, donc l'ouverture depuis la cloche n'a pas été rejouée (elle atterrit sur la page Messages, ligne 9).
- **N-VIDE** : capture absente (arabe) ; seul le rendu français est capturé.
- **N-ECART** : écart connu : cette entrée n'a PAS la mise en page de la messagerie refaite ; elle est dans `tool/conversations_tolerees.txt` ou décrite dans la colonne Écart, à traiter sur décision du directeur.
- **N-DEV** : outil de développement (démonstration ou galerie), forcé à faux en production ; non vérifié.

### Vérifications transversales (une fois, dans le composant partagé)

| Vérification | Où | Preuve | Reste à vérifier |
| :--- | :--- | :--- | :--- |
| **Pas de rectangle derrière le champ** (consigne du directeur, 16/11 : « supprime le rectangle ») : le champ et le bouton image flottent sur le fond de la conversation, sans bande, bord ni ombre à part | `lib/core/widgets/fil_discussion.dart` (ligne 1), donc toutes les entrées qui posent un fil : lignes 6, 7, 15, 22, 23, 24 | garde de rendu captures `rectangle/{avant,apres}/` ; `test/core/widgets/fil_saisie_sans_rectangle_test.dart` (téléphone plein écran, ordinateur, tablette, page à titre, texte ×2 ; contre-épreuve) ; captures `rectangle/avant_*` et `rectangle/apres_*` (1440 et 390, fr et ar, clair) | production ; rôles non montables (voir la légende) |
| **Colonne « non lus »** | voir la dernière colonne du tableau | tests nommés dans la légende des preuves « non lus » | **justesse du nombre en production** : N-NL-PROD |

### Fermeture d'un volet de conversation (MESSAGERIE-COULEURS, pilote, 16/11/2026)

Régression de #540 : « sur ordinateur, la croix a disparu, le volet ne peut plus être fermé ». **Cause mesurée** : la barre
compacte de la conversation se repliait (hauteur 0) quand on remontait un long fil, et emportait avec elle le seul bouton
qui fermait le volet (sur le code d'avant, après avoir remonté un fil de quarante messages, le bouton n'était plus atteignable ;
la croix était de plus au bord de début, pas de fin). **Corrigé** : dans un volet (`FilEnPlace(volet: true)`), la croix
« Fermer la conversation » est le dernier contrôle de la barre, au bord de **fin** (LTR et RTL), la barre ne se replie jamais, et
Échap ferme le volet (le volet prend le focus à l'ouverture). Test : `conversation_mise_en_page_test.dart`, groupe « volet »
(1024 et 1440, fr et ar : croix au bord de fin, atteignable après avoir remonté, fermée par la croix puis par Échap).

Entrées en volet : **une seule** dans le code, `volet_conversation.dart` (dossier candidat, direction ; ligne 15). Aucune autre
entrée n'ouvre un volet : le comptable (ligne 22) et le contrôleur (ligne 23) sont des pages avec leur flèche de retour ; la page
Messages (lignes 6 et 7) met la liste à côté du fil. **Non touché, à savoir** : la barre de la page plein écran (téléphone, et
fil de la page Messages sur ordinateur) se replie toujours quand on remonte un long fil (choix de MESSAGERIE-PLEIN-ECRAN) ; sur
ordinateur dans Messages, elle emporte alors le bouton « i » du panneau de contexte jusqu'à ce qu'on redescende.

### Hors garde, à connaître

- `lib/features/com_communaute/reponses.dart` ne cite `FilDiscussion` qu'en commentaire : la réponse à une publication de
  la Communauté est un composer à part, voulu (`UX_REVIEW` L0). Il n'est pas une conversation de personne ; il n'a pas
  de ligne ici et la garde ne le voit pas.
- Rôles de la colonne « Rôles » : direction, comptable, contrôleur, enseignant, candidat, tuteur, élève adulte. L'élève
  de moins de 18 ans n'est partie d'aucun fil (COM-BACK-1).
- **Phrase d'aide sous le champ** (`champVide`) : **retirée partout** (directeur, 16/11/2026 : « supprimer la phrase d'aide sous le champ »). SUPERPOS-1 est modifiée par un commentaire daté dans `FilDiscussion` ; les limites et erreurs ne s'affichent que quand elles s'appliquent. Les tests qui attendaient la phrase ont été réécrits un par un (liste dans la PR).
- **Lecteur vocal dans MA bulle : à revoir à l'ouverture des vocaux** (IMAGE-CANDIDAT, 16/11/2026, décision du pilote : les
  vocaux ne sont pas ouverts, « gros chantier », ne pas le prendre). `LecteurVocalRecu` (`com_vocal/lecteur_vocal.dart`)
  écrit en encre de surface claire (`surfaceRaised`) sans carte : dans la bulle « de soi » (violet de marque), ce serait de
  l'encre sombre sur violet. Non mesuré, non corrigé. Le correctif des liens (`EncreLienSurFond`) ne le couvre pas : il ne
  concerne que `LienFleche`.
- **Le « plante »** décrit par le directeur depuis un profil candidat **n'a pas été reproduit** : 18 situations montées
  en test (390, 390 court, texte ×2, clavier, 320, 768, 1024, 1440, français et arabe) ne lèvent aucune exception, et la
  démonstration comme le playground n'atteignent pas le dossier d'un candidat (aucun compte de direction). Voir la PR.


## Compte officiel (PRAXIS-AFFICHAGE, 17/11/2026)

Le nom d'un compte officiel (Praxis) s'affiche « #Ra_Praxis » (directeur, 17/11 : « il s'appelle Ra_Praxis, Ra = Rewayah
Academy » ; **sans italique**, « c'est moche »), par **une seule règle**, `lib/core/communications/nom_officiel.dart`, à partir de
l'indicateur `officiel` que `private.com_participant` rend désormais (migration `20261129520000`). Le nom « Ra_Praxis » vient
de l'i18n, comme « #Ra_staff » ; le nom en base (« Praxis ») ne sert pas. Aucune ligne de matrice nouvelle (aucun fichier
nouveau n'affiche une conversation) ; lignes touchées :

| Ligne | Ce qui change | Preuve |
| :--- | :--- | :--- |
| 8 `liste_fils.dart`, 30 `ligne_fil.dart` (titre par `titreFil`) | titre « #Ra_Praxis » | `compte_officiel_test.dart` (fr, ar) ; captures `COMPTE-OFFICIEL/liste-*` |
| 4 `barre_conversation.dart`, 5 `entete_fil_contexte.dart` | nom dans la barre (téléphone) et l'en-tête (ordinateur) | `compte_officiel_test.dart` (390 et 1440) ; captures `fil-*` |
| 1 `fil_discussion.dart` (via `messageFilDe`) | PX-BULLE (directeur, 17/11/2026) : chaque bulle de Praxis (code serveur `praxis`) porte son avatar (`ImagePraxis`) et le nom « #Ra_Praxis », **même dans une conversation à deux** ; le toucher du nom ou de l'avatar ouvre le panneau de contexte (`EspaceTravailAdaptatif.ouvrirContexteDe`). Une bulle humaine ne change pas ; un autre compte officiel n'a pas d'image. L'en-tête de la conversation ne change pas | `px_bulle_test.dart` (390, 320 ×2, 1440, fr, ar) ; captures `PX-BULLE/bulle-praxis-{390,1440}-{fr,ar}-{clair,sombre}.png` |
| `panneau_contexte_fil.dart` | participants : « #Ra_Praxis » et « Assistant de l'académie · IA » ; phrase du profil sous la liste | captures `fiche-1440-*` |

**Non fait, dit en clair** : pas de bouton « Parler à l'équipe » dans la fiche : le panneau ne tient aucun port pour ouvrir
une conversation, et inventer un serveur est exclu ; l'action existante est la rangée « Écrire à … » d'un objet.

### Image de Praxis dans les avatars (PRAXIS-IMAGE, 17/11/2026)

L'image fournie par le directeur (plein format : `assets/brand/praxis/praxis-profil.png`, PR #616), réduite à 256 x 256 (palette d'origine, aucune couleur retouchée) et rangée EN CODE (`lib/core/communications/image_praxis.dart`, `pubspec.yaml` étant interdit aux agents). `AvatarParticipant`
(lignes 4, 5, 8, 30 et le panneau de contexte) l'emploie **seulement** pour le participant dont le code serveur `compte_officiel` est
`praxis` ; un autre compte officiel, un serveur sans code et une personne gardent leur avatar. Preuves : `test/core/communications/image_praxis_test.dart`
(24, 32, 48 points ; « autre code : pas d'image ») ; captures `docs/current/captures/E2E/PRAXIS-IMAGE/praxis-avatar-{light,dark}.png`.
Non fait / non prouvé : lisibilité à 24 points jugée sur capture seulement (la toque se lit, les yeux sont très petits) ; rien vu en
production ; l'image n'est pas encore en asset (étape pubspec, hors agents).
