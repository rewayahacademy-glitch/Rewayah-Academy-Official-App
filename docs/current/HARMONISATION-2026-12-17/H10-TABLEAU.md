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
   valider »). C'est aussi la page ADM-02 qui change : à décider par le pilote. **Repris par H10-BIS (§7), non
   installé.**
2. **Les compteurs d'`indicateurs_admin()` d'avant les classes.** `demandes_en_attente` ne lit que `matching_requests`
   et `foyers_sans_enseignant` les affectations individuelles. Proposition (migration) : les aligner sur
   `demandes_creneaux_direction().compteurs.a_traiter` et sur les élèves à placer ; la page n'aurait alors plus besoin
   des deux lectures de remplacement, et le premier contenu porterait déjà les bons nombres. **H10-BIS (§7) : les deux
   compteurs ne sont plus lus par l'application ; la fonction reste installée.**
3. **La pastille des messages non lus et les nombres de la barre latérale** répètent, sur ordinateur, des nombres de la
   page (conversations non lues, demandes à traiter, élèves à placer). Ils sont dans la coquille (`lib/core/`, hors zone)
   et servent sur toutes les pages : non touchés. **H10-BIS (§7) : « Élèves et familles » portait les élèves sans
   classe, la case « Élèves à placer » ; il porte désormais le nombre de la case.**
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

## 7. H10-BIS : le côté serveur et la barre latérale (18/12/2026)

Branche `claude/h10bis-tableau`, PR brouillon #1010. Migration
`supabase/migrations/20261218300000_h10bis_tableau.sql`, **non installée** ; scénario
`supabase/tests/scenarios_h10bis_tableau.sql`. **Non prouvé en production.**

### 7.1 Mesure (production, lecture seule, nombres agrégés, 18/12/2026)

| Lecture | Avant H10-BIS | Ce que le parcours des candidats ne compte pas déjà |
| :--- | :--- | :--- |
| File `dossiers_en_attente()` (les trois noms de la case, la page « Dossiers à valider ») | 404 lignes : 388 candidats sans pièce (tuile « Entretien à planifier »), 6 pièces de candidatures en cours (case « Pièce d'identité à valider »), 10 pièces de candidatures refusées ou retirées | 0 |
| Compteur `indicateurs_admin().dossiers_en_attente` (le nombre de la case) | 17 pièces en attente, de 16 personnes, toutes de comptes enseignants qui portent une candidature | 0 pièce, 0 personne |
| Pièces en attente de tuteurs, contrôleurs ou administrateurs | 0 | — |
| Barre latérale, « Élèves et familles » | les élèves sans classe, environ 16, dont environ 6 avec une demande d'horaire vivante (déjà comptés par « Demandes à trancher ») | la case « Élèves à placer » : environ 10 |

Les nombres des élèves sont approchés : leurs compteurs exacts passent par des fonctions privées, qu'une lecture en
production n'appelle pas.

### 7.2 La règle (décision du pilote, registre ligne H10)

« Dossiers à valider » ne compte que ce que le parcours des candidats ne compte pas déjà : une pièce en attente, visible
du lecteur (même règle de genre que `read_kyc_documents()`), déposée par un compte enseignant qui n'a **aucune**
candidature. Une candidature en cours a son dossier dans Candidatures, où la pièce se décide ; une candidature close n'a
plus rien à décider. La règle est écrite une seule fois, `private.h10bis_pieces_hors_parcours(boolean, gender)`, et lue
par les deux fonctions neuves :

- `public.dossiers_a_valider()` : la file de la case et de la page, mêmes colonnes que `dossiers_en_attente()`, une ligne
  par pièce ; la lecture des pièces passe par `read_kyc_documents()`, qui la journalise ; rien en attente, rien n'est lu
  ni journalisé ; un lecteur sans genre (hors exception du super-administrateur) reçoit le même refus que
  `dossiers_en_attente()`.
- `public.indicateurs_direction()` : les compteurs de la grille encore lus. Les dossiers à valider (personnes distinctes,
  même règle, sans journal) ; cahiers manquants, incidents des 24 heures et accès échus recopiés mot pour mot
  d'`indicateurs_admin()`.

Pourquoi des fonctions neuves plutôt qu'une retouche (détail dans l'en-tête de la migration) : la revue d'une pièce sur
la fiche d'un candidat lit `dossiers_en_attente()` ; la plage imposée passe avant H9-BIS (`20261218900000`), qui réécrit
les deux anciennes fonctions et refuse tout autre corps ; retirer des colonnes demanderait d'effacer la fonction.

### 7.3 La chaîne, maillon par maillon

| Maillon | Avant | Après H10-BIS |
| :--- | :--- | :--- |
| Nombre de la case « Dossiers à valider » | `indicateurs_admin().dossiers_en_attente` (pièces, candidats compris) | `indicateurs_direction().dossiers_a_valider` (personnes hors du parcours) ; **la case n'existe pas à 0** : en production, elle disparaît |
| Trois noms de la case | `dossiers_en_attente()` | `dossiers_a_valider()`, lue seulement si le nombre dépasse 0 ; une personne une fois ; quand la liste est lue, le nombre affiché est celui de ses personnes |
| Page « Dossiers à valider » (ADM-02) | `dossiers_en_attente()` : 404 lignes possibles | `dossiers_a_valider()` : la même liste que la case, une ligne par personne ; détail, pièce et décision inchangés ; vide : « Aucun dossier n'attend de validation. », puis « Les pièces d'identité des candidats se valident depuis leur fiche de candidature. » |
| Fiche d'un candidat, revue de sa pièce | `dossiers_en_attente()` | inchangée |
| Phrase de Praxis, lumière des dossiers | nombre des indicateurs | nombre affiché par la case |
| « Demandes à trancher » | sans la capacité des classes ou sans réponse, `indicateurs_admin().demandes_en_attente` (`matching_requests`, 0) | plus de repli : sans la capacité, pas de case ; en lecture, la forme de la case |
| `demandes_en_attente`, `foyers_sans_enseignant` | lus par l'application | plus lus nulle part (`IndicateursAdmin` n'a plus que quatre champs) ; `indicateurs_admin()` reste installée, sans lecteur |
| Barre latérale, « Élèves et familles » | `sansClasse` (avec les élèves dont la demande attend) | `situations.aPlacer` : le nombre de la case « Élèves à placer » et de la vue « À placer » |
| Barre latérale, « Demandes de créneaux » ; pastille des messages | même lecture que la case (H10) ; même lecture que la case des conversations | inchangées, déjà une seule définition |
| Avant l'installation | — | l'application se replie sur `indicateurs_admin()` et `dossiers_en_attente()` (fonction absente) : la case et la page restent comme après H10, sauf que la case compte les personnes de la file, plus ses lignes |

### 7.4 La case est cachée à 0, pas retirée (règle 8, décidé par l'agent)

En production elle n'a rien à compter. Mais un compte enseignant créé par invitation, sans candidature, peut encore
déposer une pièce, et cette pièce n'a pas d'autre place : la case revient alors, avec son nom, et ouvre la page qui le
montre. La page n'est pas orpheline : elle garde ses entrées (Studio, accès rapide, redirections), et son état vide dit
où se valident les pièces des candidats.

### 7.5 Non fait

1. **Rien n'est installé** : la migration attend la fusion et le pilote ; tant qu'elle n'est pas installée, la case et
   la page lisent les anciennes fonctions (le doublon reste ; la case compte des personnes, plus des lignes).
2. **Le scénario n'est pas dans `.github/workflows/ci.yml`** (le garde-fou refuse `.github/`) : au pilote de l'ajouter
   après `scenarios_h9bis_direction.sql`.
3. **`indicateurs_admin()` et ses six colonnes restent en base**, sans lecteur ; l'effacer est une décision du directeur.
4. **Un lecteur sans genre** (hors exception du super-administrateur) a un compteur à 0, donc pas de case ; s'il ouvre
   la page, il lit le refus « genre du lecteur inconnu », comme avant.

### 7.6 Vérifications (locales)

- Postgres 16 nu (la CI emploie 17) : `stub_auth.sql`, les 760 migrations de `main` du 18/12 dans l'ordre (la
  nouvelle à sa place, avant H9-BIS) ; les 252 scénarios de `ci.yml`, puis le nouveau (file pleine, hommes seulement,
  file vide ; portée de genre, refus, journal, droits, empreinte F86) ; la nouvelle rejouée deux fois de plus, puis son
  scénario encore : tous verts. Une mutation de la règle (sans l'exclusion des candidatures) fait échouer le scénario.
- Empreintes des fonctions créées, sur la base rejouée (md5 de `prosrc` / de `pg_get_functiondef`) :
  `dossiers_a_valider()` `4978ac4a5b47eafa263a28c9c914d9dd` / `313c86c47ead5748d2a5ca23b3d1852b` ;
  `indicateurs_direction()` `fb1161bb36c7422a54c76c00a97a140c` / `5c0fcfe4575706432e1a9faba38f560e` ;
  `private.h10bis_pieces_hors_parcours(boolean, gender)` `92f9065bd026c649b838a6350d046049` /
  `0c686be25b58bffd44fe7bb17a5c8e84`.
- Empreintes lues en production avant (md5 de `prosrc`) : `indicateurs_admin()` `5371317164e8a3a49e5e8de7592efaa7`,
  `read_kyc_documents()` `3cb899d0effdce4ff10256db9b5e576c`, `dossiers_en_attente()` `014e284ea0ec2233dfccfe56b2930cc5`
  (non retouchée) ; le contrôle d'avant de la migration refuse tout autre corps des deux premières.
- Captures `docs/current/captures/E2E/h10bis-tableau/` (vraies polices, données fictives) : `h10bis_tableau_390_2625.png`
  et `h10bis_tableau_1440.png` (aucun dossier hors du parcours : pas de case), `h10bis_tableau_1440_un_dossier.png` (une
  pièce hors du parcours : la case et son nom), `h10bis_barre_1440.png` (l'application entière sur le vrai routeur :
  « Élèves et familles » porte 4, le nombre de la case « Élèves à placer »). Test :
  `test/capture/h10bis_tableau_capture_test.dart`.
- Analyse, vérificateurs et suite de tests : chiffres dans la PR.
