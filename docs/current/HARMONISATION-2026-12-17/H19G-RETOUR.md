# H19-G : le retour recule toujours d'un pas, et revient où l'on était (19/12/2026)

Lot H19-G du pilote. Il reprend les défauts de retour des trois relevés de parcours :

- `H19-PARCOURS-FAMILLE.md` : S2-01, S2-03, S2-04, S2-05, S2-08, S2-15, S2-16, S3-01 ;
- `H19-PARCOURS-ENSEIGNANT.md` : S2-1, S2-2, S2-6, S2-7, S2-9, S3-2, S3-4 ;
- `H19-PARCOURS-DIRECTION.md` : S2-1, S2-8, S2-9, S2-11, S2-12, S2-13, S3-1.

Branche `claude/h19g-retour`, PR brouillon #1041 vers `main`. **Aucune migration**, rien dans `supabase/`.

Hors lot (consigne du pilote) :

- le changement d'espace (STU-3, famille S2-02, enseignant S2-4 et S2-5) ;
- les notifications et les courriels qui ouvrent le mauvais objet ;
- les fichiers réservés au lot du remplacement (H27) : `lib/features/journee/`, `lib/features/remplacements/`, `lib/features/notifications/contenu_notification.dart`, `lib/core/enseignant/`.

Contrat de référence : `CONTRAT-NAVIGATION` §4 et §5 :

- « ce qu'on vient de fermer ne se rouvre jamais par un geste de retour » ;
- « le glissement depuis le bord et la flèche font exactement la même chose » ;
- « empiler ce qui descend, remplacer seulement pour changer de rubrique ».

## 0. Ce qui est faux, bloqué ou non prouvé

1. **Rien n'est prouvé en production.** Chaque point est prouvé par un test (§3) et, pour trois d'entre eux, par des captures. « Fait » attend l'essai du directeur après fusion.
2. **Le vrai navigateur n'a pas été essayé.** La flèche recule maintenant dans l'historique du navigateur. Pour savoir si une page de l'application précède la page courante, elle lit la marque que Flutter pose sur chacune de ses entrées (`serialCount`). Le retour refusé (S3-4) fait avancer le navigateur d'une entrée (`history.forward()`). Les tests rejouent un navigateur simulé (`test/support/navigateur_simule.dart`), pas Chrome, Safari ni l'application installée sur iPhone ou Android. En particulier, le geste du bord dans l'application installée sur iPhone n'a pas été essayé sur un appareil.
3. **Une page empilée garde l'adresse de la page du dessous** dans la barre d'adresse (réglage de go_router `optionURLReflectsImperativeAPIs`, faux, inchangé). C'est déjà le cas des dossiers ouverts depuis une liste. Ce lot empile davantage, donc un rechargement rend la page du dessous et non le détail ouvert, dans ces cas :
   - un dossier ouvert depuis le tableau de bord ;
   - l'objet d'une alerte ;
   - la classe ou le frère d'un élève ;
   - la fiche d'un collaborateur ;
   - la page des notifications de la direction ;
   - la loupe ;
   - « Mon compte » du bureau.

   Avant, ces pages s'ouvraient en remplaçant : le rechargement les gardait, mais la flèche et le retour du navigateur menaient à deux endroits différents. Choix du lot, dicté par le relevé (« ouvrir un détail par `push` »).

   Le contrat de navigation §5 demande les deux à la fois : « empiler tout ce qui descend vers un détail » et « recharger la page rend le même écran ». Avec ce réglage de go_router, une page empilée ne peut pas tenir les deux. Conséquence dans les tests : `test/features/admin_tableau/bento_vivant_test.dart` vérifiait, pour le dossier de la pile des pièces, que l'adresse du routeur était celle du dossier (le rechargement). Il vérifie maintenant que le dossier est empilé et que la page du dessus porte cette adresse. **Pour ce cas, la garantie du rechargement est perdue**, et c'est dit ici. Les cases qui ouvrent une liste gardent leur vérification d'avant.

   À trancher par le pilote si le rechargement doit garder le détail : il faudrait alors poser `GoRouter.optionURLReflectsImperativeAPIs = true` pour toute l'application. La documentation de go_router le déconseille ; ce lot ne le fait pas.
4. **Enseignant S2-1 : les tuiles du dossier du candidat (`/attente`) s'ouvrent toujours en remplaçant**, et non en empilant comme le proposait le relevé. Le routeur du candidat redirige et rafraîchit par `go`, et `lib/features/dossier/attente_page.dart` n'a pas été réécrit. Leur flèche ne recule donc pas : elle remplace l'entrée de la page fermée par le dossier, sans en écrire une nouvelle. La page fermée ne se rouvre plus, mais un appui sur le retour du navigateur peut sembler ne rien faire (il ramène au même dossier). C'est le cas aussi après « Envoyer » de la pièce d'identité, des accords et de la signature.
5. **Enseignant S2-2 : l'ouverture du cahier depuis « À terminer » est dans `lib/features/journee/journee_page.dart`** (zone du lot H27, non ouverte). Elle empile déjà. Le défaut est corrigé du côté du cahier : sa flèche recule vers la liste. Les trois boutons « Retour à la Journée » écrits dans le cahier (après l'envoi, cahier vide) mènent, comme leur libellé le dit, à l'origine du cahier (`?retour=`), sinon à Aujourd'hui. Ils le font sans entrée nouvelle.
6. **Famille S2-08 : le retour vers la page d'origine après une recharge** est prouvé en logique (`origineRecharge`, `resultatApresPaiement`, `libelleRetourVers`), pas sur l'écran du résultat ni avec un vrai paiement (rien de payant en test).
   - Quatre départs portent leur origine (`retour=`) : la carte « à régler », le bandeau « place suspendue », la garantie d'une demande et les finances d'une fiche.
   - Deux départs ne la portent pas : la recharge ouverte depuis l'espace de l'élève adulte et depuis Compte > Paiements. Elles gardent leur sortie d'avant, qui était déjà la bonne pour elles.
   - **Une régression de ce lot, trouvée par la suite complète et corrigée** : abandonner une recharge ouverte depuis Compte > Paiements ramenait au Foyer (le test de la revue FI-7 le disait). La recharge est rangée sous le Foyer dans les adresses, et le retour commun retirait la page vers ce parent. Maintenant, une recharge qui n'a pas été empilée recule dans le navigateur, sinon ouvre sa sortie d'avant (Compte > Paiements, ou le Foyer) ; seule une recharge empilée passe par le retour commun (`pageEmpilee`). Le test FI-7 est vert.
   - Le bouton « Revenir » de la page du résultat reste un `go` : le retour du navigateur peut rouvrir le résultat. C'est la même chose qu'avant (FI-8).
7. **Direction S2-11 : la page d'une rubrique ouverte depuis une alerte n'a pas de flèche sur ordinateur.** C'est la règle des listes de la barre latérale, inchangée. Dans la démonstration, les alertes mènent à des listes. On en revient par le retour du navigateur, le retour d'Android, le glissement du bord ou la barre latérale. Échap n'y fait rien, faute de flèche.
8. **Direction S2-13 : un seul test d'écran**, celui de la fiche d'un collaborateur, qui s'empile et revient à l'équipe. Les neuf autres retours de S2-13 passent maintenant par le retour commun avec leur parent écrit. Aucun n'a de test d'écran propre ; ce qui reste vrai pour eux est prouvé par les tests du retour commun (§3). Ces neuf retours sont :
   - le travail de Praxis ;
   - les créneaux d'entretien ;
   - le retour à la file d'une candidature ;
   - l'import des formulaires ;
   - les quatre pages de la Bibliothèque ;
   - les contacts masqués.
9. **Après un `pop` qui rend un résultat** (la file des dossiers à valider) et le retour d'une conversation quand le navigateur ne peut pas reculer, la page change d'adresse **à la place** de l'entrée courante. Un appui sur le retour du navigateur peut alors sembler ne rien faire. Rien ne se rouvre.
10. **Le glissement du bord n'ouvre plus le menu latéral du bureau au téléphone sur une page qui a une flèche** : il recule, comme la flèche. Sur une page sans flèche (l'Accueil, une liste de la barre latérale), il ouvre le menu comme avant. Le menu reste aussi sous le bouton « Menu » de la barre du haut.
11. **Captures** (`docs/current/captures/E2E/H19G/`) :
    - Le récapitulatif du parcours est monté seul, sans la barre de la famille : le harnais ne monte que la page.
    - L'avis du retour refusé est capturé avec la couche d'avis des tests.
    - Les textes arabes n'ont pas été relus par un arabophone.
12. **Un texte nouveau** : « Retour au profil {de prénom} » (en anglais « Back to {prénom}'s profile », en arabe « العودة إلى ملف {prénom} »). Il est déclaré dans `tool/libelles_sources.json` et n'a été relu ni par le directeur ni par un arabophone.
13. **`dart run tool/verifier_revue.dart` avec toutes ses règles sort en échec** (1382 signalements : 1356 textes sans source, 21 phrases d'échec réseau, 4 boutons grisés, 1 case). Les cinq règles de la CI sont vertes. Le socle (`tool/revue_socle.txt`) n'est pas modifié.
14. **La suite complète `flutter test` a tourné une fois, avant les dernières corrections** : 5 échecs, tous traités (quatre tests qui attendaient l'ancienne navigation, une vraie régression de la recharge, §0 point 6). Après correction, les fichiers concernés et les dossiers voisins ont été relancés, tous verts ; la suite entière, elle, n'a pas été relancée (§3).

## 1. La cause commune, corrigée une fois dans `lib/core/`

Six causes, une seule correction par cause.

1. **Des flèches fermaient la page à la main** (`pop()` brut, ou `go(parent)` écrit en dur). Pour le navigateur, un `pop` écrit une entrée neuve. Ensuite, son bouton de retour rouvrait la page qu'on venait de fermer. Tous ces retours passent maintenant par **le retour commun** (`retourBureau`, `lib/core/router/retour_bureau.dart`) :
   - Il recule dans l'historique du navigateur quand une page de l'application précède la page courante (`reculerDansLeNavigateur`, `historique_navigateur_web.dart`). C'est exactement ce que fait son bouton de retour.
   - Sinon (lien direct, première page de l'onglet, application hors du navigateur), il retire la page ou ouvre le parent **à la place** de l'entrée courante (`sansEntreeNouvelle`, qui passe par `Router.neglect`).

   La page fermée ne se rouvre plus.
2. **Des détails s'ouvraient en remplaçant** (`go`). Ils s'empilent maintenant (`push`) :
   - le dossier du tableau de bord ;
   - l'objet d'une alerte, et « Voir tout » des alertes ;
   - la classe et le frère d'un élève ;
   - la fiche d'un collaborateur ;
   - la page des notifications de la direction ;
   - la loupe ;
   - « Mon compte » du bureau.

   `cheminAffiche` empêche d'empiler une page sur elle-même.
3. **Changer d'onglet, de filtre ou d'enfant écrivait une entrée par geste.** Le retour défaisait donc les onglets un par un au lieu de sortir. Ces gestes remplacent maintenant l'entrée courante (`sansEntreeNouvelle`).
4. **Le glissement du bord n'existait que chez le tuteur et l'enseignant**, et il ne faisait pas ce que fait la flèche de la page. Un seul retour de coquille (`_RetourDeCoquille`, `app_router.dart`) entoure maintenant toutes les coquilles : famille, élève, enseignant, contrôleur, direction, bureau d'un collaborateur, pages communes. Il porte le glissement du bord, la touche retour du système et la touche Échap.
   - Chaque flèche d'en-tête s'inscrit dans `FlecheDePage` (dans `DisqueRetour`). Le bord, Échap et la touche retour appellent la flèche de la page à l'écran.
   - Échap (`EchapRecule`) n'agit qu'en dernier : jamais dans un champ de saisie, jamais si une boîte, une feuille ou l'avis du haut l'a pris, jamais sans flèche.
5. **Un retour refusé par la garde des espaces (H19-E) réécrivait l'entrée d'avant.** L'historique raccourcissait d'un cran à chaque appui. La garde fait maintenant avancer le navigateur d'une entrée (`avancerDansLeNavigateur`) : il revient là où il était, l'historique ne bouge pas, et l'avis du haut le dit.
6. **L'origine n'était pas portée.** Elle l'est maintenant :
   - la recharge porte `retour=` ; ouverte en remplaçant (Compte > Paiements), elle recule dans le navigateur ou ouvre sa sortie, jamais le Foyer qui la porte dans les adresses (`pageEmpilee`) ;
   - le récapitulatif du parcours lit la page du dessous ;
   - un dossier ouvert depuis Enseignants porte `depuis=enseignants`, que le parent logique et le fil d'Ariane lisent ;
   - « Mes revenus » ouverte depuis Aujourd'hui (`depuis=journee`) allume Aujourd'hui ;
   - la fiche de la classe a « Classes » pour parent, dans le fil d'Ariane comme pour la flèche.

## 2. La chaîne de chaque point

Le geste ne change que l'écran, et seulement pour la personne qui le fait. Aucun geste de retour n'écrit en base ni ne prévient personne : les autres rôles ne voient rien de ce lot (« regarder n'écrit jamais »).

« Position gardée » : la page du dessous reste montée sous la page empilée, donc son défilement, son filtre et sa sélection reviennent tels quels. Après un lien direct, le parent s'ouvre en haut, avec le filtre que porte son adresse.

### Famille et élève

| Point | Où l'on est | Geste | Où l'on arrive | Position, filtres | Preuve |
| :--- | :--- | :--- | :--- | :--- | :--- |
| S2-01 | Espace de l'élève, une page empilée (le Compte ouvert depuis l'Accueil) | Glissement depuis le bord de début (à droite en arabe) | La page d'avant, comme la flèche. Avant : rien | Gardés | `h19g_retour_test` « S2-01 » |
| S2-03 | Une page empilée (le suivi des demandes, le changement de classe, une fiche) | Flèche, puis retour du navigateur | La flèche recule d'une entrée ; le retour du navigateur va plus loin en arrière, jamais vers la page fermée. Avant : il la rouvrait | Gardés | `h19g_historique_test` « une page empilee » ; direction « S2-1 » |
| S2-04 | Fiche d'un élève, onglets (Informations, Finances...) | Changer d'onglet, puis flèche ou retour du navigateur | On sort de la fiche. Avant : on repassait par chaque onglet visité | Le dernier onglet reste dans l'adresse | `h19g_retour_test` « S2-04 » |
| S2-05 | Accueil de la famille ou mouvements d'une fiche | Changer d'enfant (sélecteur, filtre par personne) | Aucune entrée nouvelle ; le retour sort de la page | Gardés | `h19g_retour_test` « S2-05 » |
| S2-08 | Accueil, Demandes, une fiche | « Payer » ou « Régler », puis abandon, « Revenir » ou paiement fini | La page de départ ; le bouton du résultat la nomme (« Retour à l'accueil », « Retour aux demandes »), sinon « Retour aux soldes ». Avant : toujours le Foyer | La page de départ s'ouvre de nouveau | `h19g_origines_test` (3 tests) ; §0 point 6 |
| S2-15 | Ordinateur, une page empilée | Échap | La page d'avant, comme la flèche. Rien dans un champ de saisie ; rien sans flèche | Gardés | `h19g_retour_test` « S2-15 » ; `h19g_historique_test` (2 tests) |
| S2-16 | Une page empilée de la famille | Glissement du bord | La même chose que la flèche de la page (la même fonction est appelée) | Gardés | `h19g_retour_test` « S2-16 » ; `h19g_historique_test` « FlecheDePage » |
| S3-01 | Récapitulatif du parcours d'un enfant | Son bouton de retour | La page d'où on l'a ouvert, et le bouton la nomme : « Retour à l'accueil », « Retour au Foyer », « Retour au profil d'Amina », « Retour aux demandes ». Après un lien direct : « Retour à l'accueil ». Avant : toujours « Retour au Foyer », vers le Foyer | Gardés (la page reste dessous) | `h19g_parcours_retour_test` (6 tests) ; captures `h19g_s301_*` |

### Enseignant

| Point | Où l'on est | Geste | Où l'on arrive | Position, filtres | Preuve |
| :--- | :--- | :--- | :--- | :--- | :--- |
| S2-1 | Cahier, point de séance, une conversation, les pages du candidat | Flèche, puis retour du navigateur ou d'Android | La flèche recule ; le retour suivant ne rouvre pas la page fermée. Avant : le cahier envoyé ou la pièce envoyée se rouvraient | Gardés | `h19g_retour_test` « S2-1 et S2-2 » ; §0 point 4 |
| S2-2 | Aujourd'hui > « À terminer » > un cahier | Flèche du cahier | « À terminer ». Avant : Aujourd'hui | La liste reste montée | `h19g_retour_test` « S2-1 et S2-2 » |
| S2-6 | Bureau (missions), une page | « Mon compte » (menu du compte) | Le Compte s'empile ; sa flèche et le bord rendent la page du bureau d'où il vient. Avant : la première page du bureau | Gardés | `h19g_retour_test` « S2-6 et S2-7 (bureau) » |
| S2-7 | Bureau, ou une page hors des quatre onglets (fiche de classe...) | Glissement du bord | La même chose que la flèche. Avant : rien | Gardés | `h19g_retour_test` « S2-7 » et « S2-6 et S2-7 (bureau) » |
| S2-9 | Fiche d'une classe (lien direct, rechargement, sortie de la salle) | Flèche de l'en-tête (le bouton « Retour » dans la page est remplacé) | Classes ; « Classes » est allumé, et le fil d'Ariane dit « Classes ». Ouverte depuis Aujourd'hui : Aujourd'hui | La page d'avant reste montée | `h19g_retour_test` « S2-9 » ; `fiche_groupe_test` ; captures `h19g_s29_*` |
| S3-2 | Aujourd'hui > « Revenus estimés » | Regarder la barre | « Aujourd'hui » reste allumé. Avant : « Profil » | - | `h19g_retour_test` « S3-2 » ; `h19g_origines_test` |
| S3-4 | Bureau, juste après être venu d'Aujourd'hui | Retour du navigateur (vers un autre espace) | On reste dans le bureau, l'avis du haut le dit (« Vous êtes dans le bureau de la direction. », « Revenir à votre espace enseignant »). L'historique ne raccourcit plus à chaque appui | Gardés | `h19g_retour_test` « S3-4 » ; captures `h19g_s34_*` |

### Direction

| Point | Où l'on est | Geste | Où l'on arrive | Position, filtres | Preuve |
| :--- | :--- | :--- | :--- | :--- | :--- |
| S2-1 | Une fiche ou un dossier empilé sur sa liste (classe, élève, famille, inscription, demande, dossier de candidature) | Flèche, puis retour du navigateur | La liste ; le retour suivant ne rouvre pas la fiche | La liste, son filtre et son défilement | `h19g_retour_direction_test` « S2-1 » |
| S2-8 | Une page (la liste filtrée des candidatures) | Cloche, « Voir tout », puis flèche | La page d'où l'on a ouvert la cloche. Après un lien direct : l'Accueil. Avant : toujours l'Accueil | Le filtre est gardé | `h19g_retour_direction_test` « S2-8 » (2 tests) ; `routes_communications_test` |
| S2-9 | Une page (la liste filtrée) | Loupe, puis flèche de la recherche | La page d'avant. Avant : l'Accueil. Une loupe touchée deux fois n'empile pas deux recherches | Le filtre est gardé | `h19g_retour_direction_test` « S2-9 » |
| S2-11 | Tableau de bord, page des alertes | Un dossier de la pile des pièces, une alerte, « Voir tout » | Le détail s'empile ; le retour rend le tableau de bord ou les alertes | Gardés | `h19g_retour_direction_test` « S2-11 » (2 tests) |
| S2-12 | Dossier d'un élève | « Ouvrir la classe », ou le nom d'un frère ou d'une sœur | La page s'empile sur le dossier ; le retour rend le dossier. Avant : la liste des classes ou des élèves | Le dossier reste monté | `dossier_eleve_test` « H19-G » (2 tests) |
| S2-13 | Équipe, Bibliothèque, travail de Praxis, créneaux d'entretien, import des formulaires, contacts masqués | Ouvrir un collaborateur ; la flèche de ces pages | La fiche s'empile ; chaque flèche recule vers la page d'où l'on vient, sinon vers son parent écrit | La page d'avant et ses filtres | `equipe_direction_test` « H19-G » ; §0 point 8 |
| S3-1 | Enseignants > un dossier (ou ce dossier rechargé) | Flèche, fil d'Ariane | Enseignants. Avant : Candidatures | La liste des enseignants | `h19g_retour_direction_test` « S3-1 » (2 tests) ; `h19g_origines_test` |

## 3. Tests et captures

### Tests nouveaux (tous verts)

| Fichier | Tests | Ce qu'ils prouvent |
| :--- | :--- | :--- |
| `test/core/router/h19g_historique_test.dart` | 6 | La cause commune, sur un routeur minimal et un navigateur simulé : recul sans entrée nouvelle, parent à la place de l'entrée après un lien direct, changement sur place sans entrée, Échap (et rien dans un champ), la flèche de la page du dessus |
| `test/core/router/h19g_origines_test.dart` | 8 | S3-1 (adresse, parent, fil), S3-2 (onglet d'origine), S2-08 (origine de la recharge, libellé) |
| `test/router/h19g_retour_test.dart` | 13 | Famille, élève et enseignant sur le vrai routeur et les vraies coquilles |
| `test/router/h19g_retour_direction_test.dart` | 9 | Direction sur le vrai routeur et l'application de démonstration |
| `test/parcours/h19g_parcours_retour_test.dart` | 6 | Famille S3-01 |
| `test/features/admin_personnes/dossier_eleve_test.dart` (groupe « H19-G ») | 2 | Direction S2-12 |
| `test/features/admin_equipe_direction/equipe_direction_test.dart` (groupe « H19-G ») | 1 | Direction S2-13 |

Le navigateur simulé (`test/support/navigateur_simule.dart`) tient l'historique que publie l'application et rejoue ses boutons de retour et d'avance. La flèche, la garde des espaces et le navigateur sont branchés dessus pendant le test.

### Tests anciens mis à jour (la navigation seulement)

- `test/router/nav_famille_enseignant_test.dart` (NAV-17 et NAV-20, côté enseignant) : ils touchaient le bouton « Retour » de la fiche de classe ; ils touchent maintenant la flèche de l'en-tête.
- `test/features/fiche_groupe_test.dart` : la flèche remplace le bouton « Retour » ; sans page d'avant, elle mène à Classes (route témoin ajoutée).
- `test/features/revue_groupe_test.dart` : la revue a la flèche d'en-tête, plus de bouton « Retour ».
- `test/core/communications/routes_communications_test.dart` (2 tests) : la page des notifications de la direction est empilée, son adresse se lit sur la page du dessus.
- `test/features/admin_tableau/bento_vivant_test.dart` (le cas « carte de la pile ») : le dossier est empilé, son adresse se lit sur la page du dessus. La vérification du rechargement est perdue pour ce seul cas (§0 point 3).
- `test/features/com_studio/com_rc_lot_c_test.dart` (R-05, la cloche du Studio) : la page des notifications s'empile sur le Studio, son adresse se lit sur la page du dessus.
- `test/features/suivi_demandes/bloc_garantie_demande_test.dart` (« à payer ») : l'adresse de la recharge attendue porte son origine (`&retour=/suivi`).
- `test/features/classe_enseignant/espace_classe_enseignant_test.dart` (« haut de page ») : le retour cherché est la flèche d'en-tête, plus le bouton « Retour » ; sa position vérifiée ne change pas (au-dessus du nom de la classe, au bord de début).

### Vérifications

| Commande | Résultat |
| :--- | :--- |
| `dart run slang` | Textes régénérés, aucun écart |
| `dart run build_runner build` | Non lancé : aucun fichier généré par lui n'est touché |
| `dart analyze --fatal-infos` | Aucun problème |
| `dart run tool/verifier_jetons.dart` | 2042 fichiers, aucune violation |
| `dart run tool/verifier_branchement.dart` | 2 fichiers non atteints, tous tolérés ; aucun nouveau fichier de `lib/` |
| `dart run tool/verifier_conversations.dart` | 32 fichiers, tous dans la matrice |
| `dart run tool/trier_libelles_sources.dart --verifier` | Trié |
| `dart run tool/verifier_revue.dart` (règles de la CI) | Aucune violation |
| `flutter test` (suite entière, 19/12, avant les dernières corrections) | 27 051 réussis, 12 521 sautés, **5 en échec** : `bento_vivant_test` (carte de la pile), `com_rc_lot_c_test` (R-05), `bloc_garantie_demande_test` (« à payer »), `espace_classe_enseignant_test` (« haut de page ») et `recharge_multi_profils_test` (FI-7, une vraie régression du lot, §0 point 6). Les quatre premiers attendaient l'ancienne navigation : mis à jour (ci-dessus). Le cinquième : le code est corrigé, le test n'a pas changé |
| `flutter test` après ces corrections : les 5 fichiers, plus `test/router`, `test/core/router`, `test/parcours`, `test/features/{foyer,compte,mon_espace_adulte,accueil_famille,suivi_demandes,classe_enseignant}` | 2 016 réussis, 380 sautés, **0 en échec**. La suite entière n'a pas été relancée après ces corrections |

### Captures

`docs/current/captures/E2E/H19G/` : vraies polices, 390, 1280 et 1440 points, français et arabe. Elles se refont par :

`CAPTURE_DIR=docs/current/captures/E2E flutter test test/capture/h19g_retour_capture_test.dart`

- `h19g_s301_parcours_retour_{fr,ar}_{390,1280,1440}.png` : le bouton du récapitulatif, ouvert depuis le profil d'Amina, dit « Retour au profil d'Amina ».
- `h19g_s29_fiche_classe_fleche_{fr,ar}_{390,1280,1440}.png` : la fiche de la classe avec la flèche d'en-tête ; le fil d'Ariane dit « Classes ».
- `h19g_s34_retour_refuse_{fr,ar}_{390,1280,1440}.png` : le retour refusé, et l'avis du haut qui le dit.

## 4. Ce qui bouge par rapport à l'application actuelle

| Ce qui bouge | Avant | Après | Pourquoi |
| :--- | :--- | :--- | :--- |
| Fiche d'une classe (enseignant), en haut au bord de début | Un bouton « Retour » écrit, dans la page | La flèche ronde de l'en-tête, à la même place | Relevé enseignant S2-9 : « La fiche prend la flèche d'en-tête, avec « Classes » pour parent » |
| Fil d'Ariane de cette fiche après un rechargement (tablette, ordinateur) | « Aujourd'hui » | « Classes » | Même point (S2-9), contrat §6 : le fil et la flèche disent le même parent |
| Revue d'une classe (enseignant), en haut | Le même bouton « Retour » écrit | La flèche ronde de l'en-tête | Elle reprenait le bouton de la fiche (même composant, supprimé) |
| Bouton du récapitulatif du parcours (famille) | Toujours « Retour au Foyer » | Le nom de la page d'où l'on vient | Relevé famille S3-01 |
| Bouton « Revenir » du résultat d'une recharge (famille) | « Retour aux soldes », vers le Foyer | Partie de l'Accueil ou des demandes : « Retour à l'accueil », « Retour aux demandes », vers cette page | Relevé famille S2-08 |
| Barre de l'enseignant sur « Mes revenus » ouverte depuis Aujourd'hui | « Profil » allumé | « Aujourd'hui » allumé | Relevé enseignant S3-2 |
| Glissement du bord au téléphone, bureau, sur une page qui a une flèche | Ouvrait le menu latéral | Recule, comme la flèche | Relevé enseignant S2-7, contrat §4 |
| Échap sur ordinateur, sur une page qui a une flèche | Rien | Recule, comme la flèche | Relevé famille S2-15, contrat §9 |
| Fil d'Ariane d'un dossier ouvert depuis Enseignants | « Candidatures » | « Enseignants » | Relevé direction S3-1 |

Rien d'autre ne change de place, de forme ni de couleur.

## 5. Pour le directeur

Ce qui change pour tout le monde : **le retour recule d'un pas, et seulement d'un pas.** Quand on ferme une page, elle ne revient plus par le bouton de retour du navigateur ou du téléphone. La flèche en haut, le geste du bord de l'écran, le bouton retour du téléphone et, sur ordinateur, la touche Échap font tous la même chose. Et on revient là où l'on était : même page, même filtre, même endroit dans la liste.

- **Familles** :
  - Changer d'onglet dans la fiche d'un enfant, ou changer d'enfant, ne remplit plus le retour : un seul retour suffit pour sortir.
  - Après un paiement commencé depuis l'accueil ou les demandes, on revient à cette page, plus toujours au Foyer.
  - Le bouton du récapitulatif d'un enfant dit où il ramène (« Retour au profil d'Amina », « Retour à l'accueil »...).
- **Élèves** : le geste du bord de l'écran fonctionne aussi dans leur espace.
- **Enseignants** :
  - La page d'une classe a maintenant la même flèche en haut que les autres pages. Elle ramène à « Classes » quand on y arrive directement (en sortant de la salle par exemple).
  - Un cahier ouvert depuis « À terminer » ramène à cette liste.
  - « Mon compte » dans le bureau ramène à la page du bureau où l'on était.
  - Quand le retour voudrait les faire changer d'espace, un message en haut le dit, et le retour ne recule plus à chaque appui.
- **Direction** :
  - La cloche « Voir tout », la loupe, les alertes, le tableau de bord, la classe ou le frère d'un élève et la fiche d'un collaborateur ramènent tous à la page d'avant, filtre compris, au lieu de l'Accueil ou d'une liste vide de filtre.
  - Un enseignant ouvert depuis « Enseignants » ramène à « Enseignants ».

Une chose change aussi, à savoir : une page ouverte « par-dessus » une autre (le dossier ouvert depuis le tableau de bord, par exemple) garde l'adresse de la page du dessous. Si vous rechargez la page, vous revenez à la page du dessous, pas au dossier. C'était déjà le cas pour les dossiers ouverts depuis une liste ; c'est maintenant le cas pour davantage de pages. Si vous préférez que le rechargement garde la page ouverte, dites-le : c'est un réglage à changer pour toute l'application.

Trois gestes à essayer après la mise en ligne :

1. **Direction, sur ordinateur** : ouvrez « Candidatures », choisissez un filtre, ouvrez un dossier, touchez la flèche en haut. Vous revenez à la liste filtrée. Touchez alors le bouton de retour du navigateur : le dossier ne doit pas se rouvrir.
2. **Enseignant, au téléphone (application installée)** : ouvrez la page d'une classe depuis « Classes », puis glissez le doigt depuis le bord gauche de l'écran vers la droite. Vous revenez à « Classes ». Rechargez la page d'une classe : la flèche en haut ramène à « Classes ».
3. **Famille** : depuis la fiche d'un enfant, ouvrez son récapitulatif de parcours. Le bouton du bas dit « Retour au profil de » et le prénom, et y ramène. Dans la fiche, passez d'un onglet à l'autre, puis touchez une fois le retour : vous sortez de la fiche.

Rien à décider, sauf si le rechargement d'une page ouverte « par-dessus » doit la garder (paragraphe ci-dessus).
