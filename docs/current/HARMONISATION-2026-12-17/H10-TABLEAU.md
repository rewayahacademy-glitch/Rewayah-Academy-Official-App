# H10 : le tableau de bord de la direction, sans doublon

Directeur, 18/12/2026 au matin (`DIRECTEUR-2026-12-18-MATIN.md`) : « Pour mon tableau de bord tu le simplifies car il
affiche des doublons (une donnée mais de deux manières différentes j'ai l'impression). »

Branche `claude/h10-tableau`, PR brouillon #1000, zone `lib/features/admin_tableau/**`, aucune migration, aucune fonction Edge, rien dans
`lib/core/` hors du code généré des libellés (`dart run slang`).

**Non prouvé en production** : « fait » voudra dire vu par le directeur sur son tableau de bord, après fusion.

Règles du pilote appliquées (R1 à R7) : une donnée une seule fois ; on garde la forme qui agit (le nombre qui ouvre la
liste où la chose se traite), à égalité la case de la grille ; la phrase de Praxis ne répète aucun nombre ; deux nombres
qui ne comptent pas la même chose gardent des libellés distincts ; une destination, une seule entrée ; on retire, on ne
déplace pas, on ne redessine pas ; les états de chargement, d'échec et le premier contenu de H7 restent.

## 1. Inventaire de la page, avant H10

Sources lues en production le 18/12/2026, en lecture seule (définitions par `pg_get_functiondef`, comptes agrégés ;
aucune donnée personnelle ici). « Coquille » : hors de la page, dans `lib/core/` (barre latérale, en-tête).

| # | Élément (ce qui se lit) | Forme | Source (fournisseur → serveur) | Ouvre |
| :- | :--- | :--- | :--- | :--- |
| 1 | Alerte urgente, puis alertes ouvertes | section en tête ou après les cases | `alertesProvider` | l'alerte, ou `/admin/alertes` |
| 2 | Date, salut (« Bonjour. ») | case de Praxis | horloge | rien |
| 3 | Phrase de Praxis, **avec un nombre** (« 5 candidats attendent un entretien et aucun créneau n'est ouvert. », « 6 pièces d'identité attendent votre validation. », « N demandes attendent votre réponse. », « N conversations attendent votre lecture. ») ou « Rien n'attend de décision aujourd'hui. » | case de Praxis | `PhrasePraxis.depuis` : `attentes_recrutement()`, `dossiers_en_attente()`, `indicateurs_admin().demandes_en_attente`, non-lus | rien |
| 4 | « Aucun créneau d'entretien ouvert. » ou « N créneaux ouverts » | ligne de la case de Praxis | `attentes_recrutement().creneauxOuverts` | rien |
| 5 | Sept jours de créneaux libres | case de Praxis | `creneauxDirectionProvider` | rien |
| 6 | Geste « Ouvrir des créneaux » | bouton | (aucun créneau ouvert) | créneaux d'entretien |
| 7 | Geste « Vérifier les N pièces » | bouton | `attentes_recrutement().pieceAValider` | candidatures `?piece=oui` |
| 8 | Geste « Répondre aux N messages » | bouton | `nonLusMessagesProvider` | Messages |
| 9 | « Pièce d'identité à valider » N, la pile des cartes | case | `attentes_recrutement().pieceAValider`, `pageCandidaturesProvider(requetePieces)` | candidatures `?piece=oui`, une carte : son dossier |
| 10 | « Conversations non lues » N, le dernier message | case | `nonLusMessagesProvider`, `dernierNonLuProvider` | Messages |
| 11 | « Courriels envoyés en 24 heures » | case | `etatFileCourrielsProvider` | Courriels |
| 12 | Parcours des candidats : « À compléter », « En examen », « Paiement non disponible », « Entretien à planifier » (pied « Aucun créneau d'entretien ouvert. » quand bloqué), « Entretien planifié », cadenas, visages | tuiles | `attentes_recrutement()` par état, `pageCandidaturesProvider(requeteEtat)` | candidatures `?etat=…` ; cadenas : créneaux |
| 13 | « Dossiers à valider » N, trois noms | grande case | `indicateurs_admin().dossiers_en_attente`, puis la liste `dossiers_en_attente()` (enseignants) | ADM-02 ; un nom : son dossier |
| 14 | « Demandes à trancher » N | case | `indicateurs_admin().demandes_en_attente` (= `matching_requests` en attente) | Demandes de créneaux (`/admin/operations/demandes-creneaux`) |
| 15 | « Élèves sans enseignant » N | case | `indicateurs_admin().foyers_sans_enseignant` | **la même page** Demandes de créneaux |
| 16 | « Cahiers manquants » N | case | `indicateurs_admin().rapports_manquants` | Qualité |
| 17 | « Incidents (24 h) » N | case | `indicateurs_admin().incidents_24h` | Incidents |
| 18 | « Accès échus » N | case | `indicateurs_admin().comptes_echus` | Familles `?signal=acces_echu` |
| 19 | « Ce qui a changé » | case large | journal (3 lignes) | le journal |
| 20 | Outils (téléphone seulement) : « Classes à ouvrir », « Offres vitrine », « Avis », « E-mails » (sans case des courriels), « Pilotage des horaires », « Planning de la semaine », « Classes », « Communications », « Comptes », « Accès des agents IA » | case d'outils | adresses fixes | chacun sa page ; **« Classes à ouvrir » = page de la case 14 ; « Pilotage des horaires » = page « Classes » (`?vue=par_horaire`)** |
| 21 | « Élèves : à faire aujourd'hui » : « À placer : N », « Demandes d'horaire en attente : N », « Accès coupé pour paiement : N », « Rien à faire… », l'effectif | section | `compteursGestionProvider` → `compteurs_gestion_eleves` (situations) | Élèves `?vue=a_placer`, `?vue=demandes`, `?vue=suspendus` |
| 22 | « Chiffres de l'académie » | lien | demande du directeur du 21/11 | Chiffres |
| 23 | « Inviter une personne » | lien | demande du directeur du 29/11 | Équipe, invitation |
| C1 | Pastille des messages non lus | coquille | non-lus (la même lecture que la case 10) | Messages |
| C2 | Nombres des sous-liens (Demandes de créneaux « à traiter », Élèves à placer, etc.) | coquille, ordinateur | `nombreDemandesCreneauxATraiterProvider`, `compteursGestionProvider` | chaque page |

## 2. Les huit doublons supposés, et ceux trouvés en plus

| Supposé | Verdict | Preuve | Fait |
| :--- | :--- | :--- | :--- |
| 1. La phrase de Praxis répète le nombre d'une case | **Vrai**, pour les cinq sujets (créneaux, pièces, dossiers, demandes, messages) | la phrase porte le nombre de la case 9, 10, 12, 13 ou 14 | phrase sans nombre : « Commencez par … » (R3) ; le calme reste |
| 2. « Demandes à trancher » et « Demandes d'horaire en attente » | **Vrai, et la case était fausse** | la case comptait `matching_requests` en attente (0 en production) ; la page qu'elle ouvre et sa barre comptent `demandes_creneaux_direction().compteurs.a_traiter` (1) ; la ligne de la section comptait les élèves sans classe avec une demande vivante (6, dont 5 déjà prises en charge) | la case porte le nombre « à traiter » de sa page (celui de la barre) ; la ligne de la section est retirée |
| 3. « Élèves sans enseignant » et « À placer » | **Vrai, et la case était fausse** | `foyers_sans_enseignant` compte les foyers sans affectation individuelle (`teacher_student_assignments`, modèle d'avant les classes : aucune ouverte en production, donc chaque foyer qui a un élève actif, 7) et ouvrait la page des demandes ; « À placer » compte les élèves sans classe ni demande | la case devient « Élèves à placer », avec le nombre de la vue « À placer » de la page Élèves, et l'ouvre ; la ligne de la section est retirée |
| 4. « Accès échus » et « Accès coupé pour paiement » | **Faux** : deux populations | « Accès échus » : foyers dont l'accès provisoire a expiré (0) ; « Accès coupé pour paiement » : élèves en classe suspendus pour retard de paiement (2) | rien (R4) ; les libellés diffèrent déjà et chacun est celui de la liste qu'il ouvre |
| 5. « Dossiers à valider », « Pièce d'identité à valider », parcours | **Vrai, mais seul le serveur peut le régler** | `dossiers_en_attente()` rend jusqu'à 404 lignes d'enseignants (sans le filtre de genre du lecteur) : 388 candidats sans aucune pièce, tous comptés aussi dans la tuile « Entretien à planifier » du parcours ; 6 avec une pièce, les 6 de « Pièce d'identité à valider » ; 10 avec une pièce dont la candidature est refusée ou retirée | **non fait** (§5) ; « Aucun créneau » n'est plus répété dans la tuile « Entretien à planifier » |
| 6. Messages non lus : case, dernier message, pastille | **En partie** : la case et le dernier message sont une seule chose ; la pastille de la barre est dans la coquille | — | geste « Répondre aux N messages » retiré ; pastille : §5 |
| 7. Outils : « Classes à ouvrir », « Classes », « Pilotage des horaires » | **Vrai** : deux destinations en double | « Classes à ouvrir » ouvrait la page de la case « Demandes à trancher » ; « Pilotage des horaires » ouvrait la page « Classes », où la vue « Par horaire » se choisit | les deux outils sont retirés (R5) |
| 8. « Chiffres de l'académie » et « Inviter une personne » | **Faux** : aucune donnée répétée | deux entrées demandées par le directeur (21/11, 29/11) | gardées |
| En plus : « Vérifier les N pièces » | **Vrai** | même nombre et même adresse que la case 9, à côté | retiré |
| En plus : « Aucun créneau d'entretien ouvert. » trois fois (ligne de Praxis, pied de la tuile, ancienne phrase) | **Vrai** | — | dit une fois, sur la ligne de la case de Praxis ; la tuile garde sa teinte et le cadenas fermé (le lecteur d'écran lit toujours le cadenas) |

## 3. Ce que la page lit, après H10

- « Demandes à trancher » : `nombreDemandesCreneauxATraiterProvider`, la lecture de la barre latérale, partagée (aucune
  lecture de plus), demandée seulement après le premier contenu (H7) et seulement avec la capacité `classes.voir` ; en
  lecture, la forme de la case (jamais un nombre qui changerait) ; sans la capacité ou quand elle ne se lit pas, le
  compteur des indicateurs, comme avant.
- « Élèves à placer » : `compteursGestionProvider`, la lecture déjà faite par la section des élèves et la barre ; en
  lecture, la forme de la case ; sans situations (capacité absente, échec), la case ne s'affiche pas et la section des
  élèves dit l'échec avec « Réessayer ».
- La lumière de « Demandes à trancher », la phrase calme et Praxis suivent les nombres affichés. Un nombre encore en
  lecture n'est jamais un zéro : Praxis ne dit pas « Rien n'attend » tant qu'il ne l'a pas lu.
- `indicateurs_admin().foyers_sans_enseignant` n'est plus affiché ni compté nulle part sur la page.

## 4. Ce qui bouge par rapport à l'application actuelle

Toutes les lignes viennent de la même phrase du directeur (18/12/2026) : « Pour mon tableau de bord tu le simplifies car
il affiche des doublons (une donnée mais de deux manières différentes j'ai l'impression). » Rien n'est déplacé, aucune
couleur ni taille ne change ; les cases restantes gardent leur place.

| Élément | Avant → après | Phrase du directeur, ou maquette, qui le demande |
| :--- | :--- | :--- |
| Phrase de Praxis | « 6 pièces d'identité attendent votre validation. » → « Commencez par les pièces d'identité à valider. » (de même pour créneaux, dossiers, demandes, conversations) | 18/12 : « une donnée mais de deux manières différentes » |
| Geste « Vérifier les N pièces » | présent → retiré (la case des pièces, à côté, ouvre la même file) | 18/12, même phrase |
| Geste « Répondre aux N messages » | présent → retiré (la case des conversations ouvre la même page) | 18/12, même phrase |
| Pied de la tuile « Entretien à planifier », bloquée | « Aucun créneau d'entretien ouvert. » → depuis quand on attend, comme les autres tuiles | 18/12, même phrase |
| Case « Demandes à trancher » | nombre des indicateurs → nombre « à traiter » de la page qu'elle ouvre (celui de la barre) ; sa forme le temps de la lecture | 18/12, même phrase |
| Case « Élèves sans enseignant » | libellé, nombre des foyers, ouvrait les demandes → « Élèves à placer », nombre de la vue « À placer », ouvre la page Élèves sur cette vue ; même place, même icône, même couleur | 18/12, même phrase |
| Section « Élèves : à faire aujourd'hui » | lignes « À placer : N » et « Demandes d'horaire en attente : N » → retirées ; restent « Accès coupé pour paiement », « Rien à faire… », l'effectif | 18/12, même phrase |
| Outils du téléphone | « Classes à ouvrir » et « Pilotage des horaires » → retirés (même page que la case « Demandes à trancher », même page que « Classes ») | 18/12, même phrase |

## 5. Non fait, et pourquoi

1. **« Dossiers à valider » recoupe le parcours des candidats** (doublon 5). La file `dossiers_en_attente()` et son
   compteur `indicateurs_admin().dossiers_en_attente` comptent les comptes `pending_kyc` sans pièce des candidats en
   vérifications (388 le 18/12, tous dans la tuile « Entretien à planifier »), les pièces que « Pièce d'identité à
   valider » compte déjà (6), et les pièces de candidatures refusées ou retirées (10).
   Le régler demande une migration (hors zone) : la file ADM-02 et son compteur ne garderaient que les pièces déposées
   par des personnes hors du parcours des candidats en cours (les pièces des candidats sont déjà « Pièce d'identité à
   valider »). C'est aussi la page ADM-02 qui change : à décider par le pilote.
2. **Les compteurs d'`indicateurs_admin()` d'avant les classes.** `demandes_en_attente` ne lit que `matching_requests`
   et `foyers_sans_enseignant` les affectations individuelles. Proposition (migration) : les aligner sur
   `demandes_creneaux_direction().compteurs.a_traiter` et sur les élèves à placer ; la page n'aurait alors plus besoin
   des deux lectures de remplacement, et le premier contenu porterait déjà les bons nombres.
3. **La pastille des messages non lus et les nombres de la barre latérale** répètent, sur ordinateur, des nombres de la
   page (conversations non lues, demandes à traiter, élèves à placer). Ils sont dans la coquille (`lib/core/`, hors zone)
   et servent sur toutes les pages : non touchés.
4. **« Accès échus »** garde son libellé : c'est celui du filtre de la liste qu'il ouvre (Familles), et il ne compte pas
   la même chose que « Accès coupé pour paiement ».

5. **Les fonctions `dossiers_en_attente()` et `indicateurs_admin()` ont été réécrites par H9-BIS** (migration
   `20261218900000`, mêmes nombres, plus rapides) : une migration qui réglerait 1 ou 2 part de ce corps-là (son
   contrôle d'empreinte refuse tout autre).

## 6. Vérifications (locales ; rien n'est prouvé en production)

- Captures `docs/current/captures/E2E/h10-tableau/`, vraies polices, données fictives, chaque case avec un nombre :
  `h10_tableau_390_2625.png` et `h10_tableau_1440.png` (après), `h10_tableau_390_2625_avant.png` et
  `h10_tableau_1440_avant.png` (le même test, `test/capture/h10_tableau_capture_test.dart`, lancé sur `main` avant H10).
- Tests de la page mis à jour hors de `test/features/admin_tableau/` (la navigation et les données servies, jamais ce
  qu'ils vérifient) : `test/features/tableau_de_bord_test.dart`, `test/core/cartes_collees_test.dart` (les compteurs des
  élèves servis, sinon la case « Élèves à placer » ne s'affiche pas), `test/features/alertes/alertes_ecrans_test.dart`
  (compteurs servis à zéro pour la phrase calme), `test/router/ar_admin_rtl_test.dart` (« طلاب بانتظار التسكين », le
  mot de la vue « À placer »), `test/features/admin_classes/classes_coque_test.dart` (l'outil « Pilotage » n'existe
  plus).
- Analyse, vérificateurs et suite de tests : chiffres dans le bilan de la PR.
