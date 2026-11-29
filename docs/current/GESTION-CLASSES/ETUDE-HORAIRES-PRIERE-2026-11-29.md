# Horaires libres, prière dans le moteur, cours individuel : étude et plan de lots (29/11/2026)

Demande du directeur du 29/11/2026, 22 h 40 UTC : toutes les heures, la nuit comprise (0 h à 7 h) ; des minutes par pas
de 5 (20 h 55, 19 h 10) ; un moteur qui lit les heures de prière au lieu de l'enseignant et place la séance entre deux
prières ; 60 minutes pour les enfants, 90 pour les adultes ; un formulaire de création sur une page, avec des menus et non
des listes sans fin ; 3 séances par semaine par défaut, en réglage ; les cours individuels, dont une élève que le
directeur enseigne lui-même.

Étude en lecture seule : dépôt à `d65115041e`, production (`gggmtelinlpseweouyav`) lue par `SELECT` le 29/11 vers
23 h UTC (sources des fonctions lues dans `pg_proc.prosrc`, jamais appelées). Aucune migration, aucun code de produit.

## Ce qui est faux, inconnu ou non prouvé

1. **Faux : « le moteur ne laisse pas choisir la nuit ».** Le serveur accepte déjà toutes les heures de 0 à 23 (CHECK
   des tables, contrôles des RPC de création et de modification). La nuit est bloquée **par les écrans de la direction
   seulement** : quatre menus codés de 6 h à 21 h dans trois fichiers (§1). La règle « de nuit » du moteur
   (`moteur.classes.nuit_enfant` 22 h-6 h, `nuit_adulte` 0 h-4 h) se calcule **à l'heure de l'élève**, chez lui, pas à
   La Mecque : elle n'empêche pas un cours à 2 h de La Mecque pour une famille d'Amérique du Nord, et elle doit rester.
2. **Vrai, cause exacte des minutes :** aucune colonne ne porte de minute (`groupe_creneaux` et `groupes` n'ont que
   `weekday` et `hour_local`), toutes les RPC prennent une heure entière, et la conversion de fuseau refuse une heure qui
   ne tombe pas pile (`private.horaire_vers_fuseau_classe` lève `HeureSansEquivalentEntier`). Les 27 séances futures de
   production commencent toutes à la minute 0 (requête : `extract(minute from started_at) <> 0` rend 0).
3. **Faux dans la consigne :** « le fuseau de la classe est La Mecque » est vrai pour les 4 classes ouvertes
   (`Asia/Riyadh`), mais `creer_classe_creneaux_admin` retombe encore sur `Europe/Paris` quand l'écran n'envoie pas de
   fuseau (`coalesce(p_timezone_iana, 'Europe/Paris')`, source de production).
4. **Non reproduit : « 2 enseignants sur 621 sans lieu ».** Mes comptes : 705 profils d'enseignant non supprimés, 619
   avec un lieu de prière, donc 86 sans lieu ; 448 avec la pièce validée ; **5 seulement ont un compte actif**
   (`active` ou `provisional_active`), et ces 5 ont tous un lieu. Le chiffre de 621 vient d'un autre filtre, que je ne
   connais pas.
5. **Non installé : la règle de « la majorité ».** La fonction en production (`private.priere_heures_classees`) ne
   déclare une heure « sans prière » que si **aucune** des séances des 12 mois n'est coupée : c'est tout ou rien, à
   l'heure entière. La majorité, la minute et le seuil sont à construire (§3).
6. **Inconnu : quel « sélecteur de date à l'infini » le directeur a vu.** Le formulaire de création n'a aucun champ de
   date (la classe démarre à la prochaine occurrence de ses créneaux). Les listes longues trouvées : l'heure de « Fixer la
   nouvelle date » (menu de 48 demi-heures, `feuille_nouvelle_date.dart:94` et `:212`) et l'heure de « Nouvelle offre »
   (24 heures pleines, `nouvelle_offre_page.dart:309`) ; la date passe par le calendrier Material (`ChampDate`,
   `champ_date.dart:87`). Une capture du directeur lèverait le doute.
7. **Non mesuré :** le coût du calcul de prière au pas de 5 minutes pour plusieurs enseignants (288 heures de début par
   jour, 54 semaines). Aujourd'hui, une lecture fait 162 calculs de prière par enseignant (54 semaines x 3 jours).
8. **Inconnu :** le fuseau du profil du directeur. S'il est à demi-heure (Inde, Iran, Terre-Neuve), la conversion vers
   La Mecque est refusée aujourd'hui (point 2), même pour une heure pleine.
9. **Non vérifié à fond :** il n'existe aucun écran trouvé pour régler `groupe.seances_par_semaine` (la clé existe, vaut
   3, et n'est lue que par `creer_offre_horaire` et `regles_academie`).

## 0. La réponse courte

- **La nuit :** une ligne par fichier dans trois écrans (`groupes_page.dart:1352-1353`, `feuille_creneau.dart:30-31`,
  `feuille_reglages_classe.dart:45-46`). Rien à changer côté serveur. Livrable le jour même (lot F0).
- **Les minutes :** une colonne `minute_local` à ajouter aux créneaux, puis 53 fonctions et 4 vues à reprendre, dont une
  qui touche à l'argent (le prorata du prix du mois) et une qui ouvre la salle (« Rejoindre »). Un lecteur oublié crée des
  séances à la mauvaise heure, puis des séances en double, payées deux fois (§2.3).
- **La prière :** la fonction qui place la pause dans une séance existe et fait foi (`private.priere_placer`). Le moteur
  doit compter, pour chaque heure de début possible, combien de séances des 12 mois seraient coupées **selon cette même
  règle**, et retenir les débuts où la majorité ne l'est pas (§3).
- **3 par semaine :** codé en dur seulement pour les offres de la vitrine (égalité stricte dans `creer_offre_horaire`).
  Une classe accepte déjà de 1 à 7 créneaux ; l'écran s'ouvre sur un seul.
- **Cours individuel :** une classe de capacité 1 passe la base (`seuil_max` de 1 à 6) ; mais elle portera toujours le
  signal « sous le minimum » (4), la vitrine et les moteurs la proposeront à d'autres familles, et la facture et la paie
  ne savent rien d'un cours individuel.
- **Le directeur enseignant :** la porte exige un compte de rôle `teacher` à pièce validée. Voie retenue : un second
  compte, enseignant, au nom du directeur, passé par le parcours existant (zéro migration) (§5.2).

## 1. Où les heures sont bornées, et pourquoi

### 1.1 Écrans de la direction

| Écran | Fichier:ligne | Ce qui borne |
| :--- | :--- | :--- |
| Créer une classe (premier créneau et « Ajouter un créneau ») | `lib/features/admin_groupes/groupes_page.dart:1352-1353` (`_heureDebut = 6`, `_heureFin = 21`), boucles `:1820` et `:2682` | 16 heures pleines, 6 h à 21 h, aucune minute |
| Ajouter un créneau à une classe | `lib/features/admin_groupes/feuille_creneau.dart:29-31`, boucle `:193` | idem |
| Modifier un créneau (réglages de la classe) | `lib/features/admin_groupes/feuille_reglages_classe.dart:44-46`, boucle `:457` | idem |
| Nouvelle offre de la vitrine | `lib/features/admin_offres/nouvelle_offre_page.dart:309` | 24 heures pleines, aucune minute |
| Fixer la nouvelle date d'une séance | `lib/features/admin_planning/feuille_nouvelle_date.dart:94` (`_pas = 30`), `:212` | 48 entrées dans un menu : la « liste sans fin » la plus probable |
| Durée d'un créneau | `lib/features/admin_groupes/duree_creneau.dart:23` | 6 valeurs fixes (30, 45, 60, 75, 90, 120) ; le serveur accepte 15 à 240 |
| Capacité | `groupes_page.dart:1349` | 1 à 6 (tout le domaine SQL) |
| Nombre de créneaux | `groupes_page.dart:1383-1387` | s'ouvre sur 1 créneau (décision C1 du 02/11) ; « Ajouter un créneau » en ajoute |

Le formulaire est une feuille (`_ouvrirCreation`, `groupes_page.dart:1167`) ; sur ordinateur, `AppBottomSheet` la rend
en boîte de dialogue centrée de la largeur d'un formulaire (`app_bottom_sheet.dart:35`, `:133`, `:152`), remplie de
cartes de choix (`ChoiceCardGroup`, `:1700`, `:1733`) : ce sont les « cartes de téléphone sur ordinateur ». Les menus
d'heure sont des `MenuFiltre` (un `PopupMenuButton`, `menu_filtre.dart:66`), faits pour filtrer une liste, pas pour
saisir une heure. Aucun composant d'heure n'existe dans `lib/core/widgets/`.

### 1.2 Serveur (production)

| Objet | Ce qu'il accepte |
| :--- | :--- |
| CHECK `groupe_creneaux_hour_local_check`, `groupes_hour_local_check`, `offres_horaires_heure_locale_check`, `demandes_creneau_personnalise_heure_locale_check` | 0 à 23 |
| CHECK `groupe_creneaux_duree_minutes_check` | nul, ou 15 à 240 |
| CHECK `groupes_seuil_max_check` | 1 à 6 |
| `creer_classe_creneaux_admin` | 1 à 7 créneaux, heure 0 à 23, durée 15 à 240, jamais deux fois le même jour à la même heure ; enseignant obligatoire, de rôle `teacher` ; aucun paramètre de langue |
| `priere_lecture_creneau`, `priere_creneaux_*` | heure 0 à 23, durée 15 à 240 |
| `private.horaire_vers_fuseau_classe` | refuse une heure saisie qui ne tombe pas sur une heure pleine dans le fuseau de la classe |
| `creer_offre_horaire` | exactement `groupe.seances_par_semaine` jours (3), heure pleine |
| Moteurs | `moteur.classes.nuit_*` : blocage `HORAIRE_DE_NUIT`, calculé à l'heure de l'élève (`private.moteur_nuit` reçoit les décalages du fuseau de l'élève) ; `moteur.enseignants.plage_confort` [7, 22] : une note (critère `confort_horaire`), jamais un refus |

Conclusion : pour la nuit, **l'écran seul** ; pour les minutes, **le modèle de données et ses lecteurs**.

## 2. Passer à la minute

### 2.1 Stratégie (additive, sans `DROP`, sans `DELETE`)

1. `groupe_creneaux.minute_local smallint NOT NULL DEFAULT 0 CHECK (minute_local BETWEEN 0 AND 59)`, et la même colonne
   sur `groupes` (l'ancre). Les 26 créneaux existants valent 0 : rien ne bouge. Les 182 fichiers de scénarios SQL qui
   écrivent `hour_local` restent valides sans retouche.
2. Le pas est un réglage, pas une contrainte : `classes.pas_minutes` (5), vérifié par les RPC (`minute % pas = 0`). Un
   pas de 1 ou de 15 reste possible sans migration (« rien ne doit être rigide »).
3. Une minute de la semaine calculée : `minute_semaine integer GENERATED ALWAYS AS ((weekday - 1) * 1440 + hour_local * 60 + minute_local) STORED`.
4. Des fonctions d'instant à la minute, **nouvelles** et non surchargées (pour qu'un appel oublié se voie) :
   `public.instant_creneau_hm(weekday, heure, minute, fuseau, semaine)` et sa version de référence ;
   `private.horaire_vers_fuseau_classe_hm` qui rend aussi la minute (et accepte enfin les fuseaux à demi-heure). Les
   anciennes restent et valent minute 0.
5. Les RPC de création et de modification gagnent un champ `minute` (JSON des créneaux) ou un paramètre `p_minute
   integer DEFAULT 0` : l'écran actuel continue de marcher pendant la transition.
6. Le `UNIQUE (groupe_id, weekday, hour_local)` est **gardé** : le retirer demande un `DROP`. Effet : une classe ne peut
   pas avoir deux créneaux dans la même heure du même jour (19 h 00 et 19 h 30), ce qui se chevaucherait de toute façon.
   Les `ON CONFLICT (groupe_id, weekday, hour_local)` existants restent justes.
7. Les vues `mes_groupes_v`, `mes_groupes_famille_v`, `mes_affectations_v`, `eleves_en_attente_v` gagnent `minute_local`
   **en dernière colonne** (`CREATE OR REPLACE VIEW` le permet).
8. Chaque fonction est retouchée par ancre (recopie de la définition **de production**, une seule ligne changée par
   lecteur), jamais réécrite.
9. Hors de ce lot : les offres de la vitrine (`offres_horaires.heure_locale`) et le moteur d'offre (cellules à l'heure,
   heures déclarées par les candidats à l'heure) restent à l'heure pleine ; les disponibilités (`weekly_availability`)
   aussi. Une séance à 19 h 10 de 60 minutes doit alors trouver les heures 19 et 20 déclarées : la porte le calcule déjà en
   instants (`verifier_affectation_enseignant_base`, union des heures déclarées).

### 2.2 Inventaire en production (requête sur `pg_proc.prosrc`, 29/11)

**53 fonctions** (56 signatures) lisent `hour_local`, **4 vues** l'exposent, et **17 fonctions d'aide** prennent une heure
entière en paramètre. 27 fonctions lisent `groupe_creneaux`. Dépôt : 52 migrations, 7 fichiers Dart lisent `hour_local`,
11 adaptateurs Dart lisent un champ `heure` d'une RPC, 0 fonction Edge.

| Rôle | Fonctions |
| :--- | :--- |
| **Génération des séances** | `public.materialiser_seances`, `public.materialiser_seances_groupe`, `public.tc_materialiser_apres_creation_groupe`, `public.groupe_creneau_ancre` (déclencheur), `private.annuler_seances_creneau` |
| **Chevauchements et porte** | `app_private.creneaux_de_classe`, `app_private.duree_seance_de_classe`, `app_private.verifier_affectation_enseignant_base`, `app_private.verifier_creneau_classe_avec_enseignant` (déclencheur), `app_private.verifier_horaire_classe_avec_enseignant` (déclencheur), `app_private.creneau_couvert_par_disponibilites`, `app_private.classes_numerotees` |
| **Création et modification** | `public.creer_classe_creneaux_admin`, `public.creer_groupe` (2), `public.creer_classe_depuis_regroupement`, `public.publier_groupe_depuis_offre`, `public.ajouter_creneau_classe_admin` (2), `public.ajouter_creneau_classe_fuseau`, `public.modifier_creneau_classe_admin`, `public.modifier_creneau_classe_fuseau`, `public.retirer_creneau_classe_admin`, `public.modifier_groupe` (2), `public.modifier_groupe_fuseau`, `private.convertir_classe_vers_academie` |
| **Moteurs, vitrine, listes** | `private.moteur_classes`, `private.moteur_sujets`, `public.enseignants_conseilles`, `public.enseignants_pour`, `public.enseignants_pour_classe`, `public.enseignants_pour_public`, `public.classes_admin_page`, `public.pilotage_admin_page`, `public.groupes_admin`, `public.rech_d1_rechercher_classes`, `public.regroupements_c11bis_admin`, `public.eleves_sans_enseignant`, `public.attribuer_eleve`, `private.attribuer_eleve_insert`, `public.prendre_eleve`, `public.affectation_candidat`, `public.valider_piece_candidat`, `public.fiche_eleve_direction` |
| **Prière** | `public.priere_lecture_classe`, `public.priere_lecture_creneau` |
| **Argent** | `private.rch_seances_mois` : les séances du mois d'une classe, qui font le **prorata du prix mensuel** d'une famille (`private.rch_prorata_info`, `20261203000000_paiement_famille_prix.sql:198`). Les 104 autres fonctions d'argent (`fac_*`, `pai_*`, `rch_*`, trésorerie) ne lisent pas les créneaux ; celles de la paie lisent les séances (`sessions.started_at`, `ended_at`) : justes si les séances le sont. La paie (`private.pai_fenetre`) compte une fenêtre en minutes depuis le début de la séance (`started_at`) : insensible à la minute de départ. |
| **Salle, notifications, écrans, export** | `public.seance_a_rejoindre` (l'heure de « Rejoindre »), `public.horloge_classe`, `public.transitions_fuseau_a_venir`, `private.annoncer_changements_heure`, `private.notifier_classe_creneaux` (déclencheur), `private.notifier_classe_groupes` (déclencheur), `public.tc_notification_etape_adulte_autonome`, `public.mes_donnees_export` ; vues `mes_groupes_v`, `mes_groupes_famille_v`, `mes_affectations_v`, `eleves_en_attente_v` |
| **Aides qui prennent une heure entière** | `public.instant_creneau`, `public.instant_creneau_reference`, `app_private.instant_hebdo_utc` (clé `ID:HH24`), `app_private.creneau_recurrent_chevauche_session`, `private.horaire_vers_fuseau_classe`, `public.apercu_creneau_academie`, `private.moteur_minutes`, `private.moteur_minutes_ref`, `private.moteur_minutes_du_jour`, `private.priere_occurrences`, `private.priere_projection`, `private.priere_lecture_creneau`, `private.priere_heures_classees`, `private.priere_heures_sans_priere`, `public.priere_creneaux_sans_priere`, `public.priere_creneaux_fermeture`, `app_private.creneau_couvert_par_disponibilites` |

Dart : `core/admin/classes_admin_supabase.dart`, `core/admin/service_groupes.dart`, `core/admin/creneaux_classe_supabase.dart`,
`core/planning/service_planning.dart`, `core/enseignant/modeles_enseignant.dart`, `core/enseignant/service_enseignant.dart`,
`core/priere/lieu_priere.dart` (lecture de `hour_local`) ; adaptateurs à champ `heure` : `core/offres/offres_admin_supabase.dart`,
`core/offres/regroupements_c11bis_supabase.dart`, `core/offres/demandes_suivi_supabase.dart`,
`core/admin/creation_classe_refusee.dart`, `core/admin/fiche_eleve_direction.dart`, `core/admin/pilotage_supabase.dart`,
`core/agent/service_praxis.dart`, `core/calendrier/port_calendrier.dart`, `core/attente_classe/attente_supabase.dart`,
`core/gestion_eleves/port_vitrine_direction.dart`, `core/gestion_eleves/port_conseils.dart`. L'affichage sait déjà
écrire une minute (`libelleHeureMinute(h, m)`).

### 2.3 Ce qui casse si l'on oublie un lecteur

| Lecteur oublié | Effet |
| :--- | :--- |
| `materialiser_seances_groupe` | Séances créées à 19 h 00 au lieu de 19 h 10. Le jour où on le corrige, la recherche d'une séance existante (`s.started_at = v_debut`) ne trouve plus celle de 19 h 00 et en crée une seconde à 19 h 10 : **deux séances, deux présences, deux paies**. |
| Changer seulement la minute d'un créneau par un `UPDATE` direct | Même doublon : un changement de minute est un changement de créneau, il passe par `modifier_creneau_classe_admin` (annule les séances à venir avec motif, régénère, prévient). |
| Déclencheurs de notification (`notifier_classe_*`, comparaison sur `(weekday, hour_local)`) | Une classe passe de 19 h 00 à 19 h 10 sans que les familles ni l'enseignant soient prévenus. |
| `verifier_horaire_classe_avec_enseignant`, `verifier_creneau_classe_avec_enseignant`, `creneaux_de_classe`, `verifier_affectation_enseignant_base` | Chevauchement non vu : 19 h 10-20 h 10 et 20 h 00 lus comme 19 h-20 h et 20 h-21 h ; l'enseignant a deux classes à la fois. Le déclencheur sur `groupes` ne se relance pas si seule la minute de l'ancre change. |
| `seance_a_rejoindre` | « Rejoindre la salle » calculé sur la mauvaise heure. |
| `rch_seances_mois` | Prorata du mois faux le jour de l'entrée d'un élève (entrée à 19 h 05, séance comptée à 19 h 00 au lieu de 19 h 10). |
| `instant_hebdo_utc`, `classes_numerotees` | Deux classes simultanées à 19 h 00 et 19 h 30 portent la même clé : numérotation fausse. |
| `horaire_vers_fuseau_classe` | Une heure saisie à Paris 19 h 10 tronquée ou refusée. |
| Prière (`priere_*`) | Lecture de prière faite sur 19 h 00 pour une séance de 19 h 10 : avertissement faux. |
| Vues et adaptateurs Dart | L'écran affiche 19 h 00 alors que la séance est à 19 h 10. |

### 2.4 Liste de contrôle du lot H1

- [ ] Compter `DROP`, `DELETE`, `TRUNCATE` dans la migration : 0.
- [ ] Les 53 fonctions et 4 vues du §2.2 sont reprises, ou nommées dans une liste blanche avec la raison (disponibilités, ancien appariement individuel `teacher_student_assignments`, 0 ligne active).
- [ ] **Garde automatique** : un scénario SQL qui lit `pg_proc` et échoue si une fonction qui mentionne `hour_local` ne mentionne pas `minute_local` (hors liste blanche). C'est ce qui empêche l'oubli d'un lecteur, aujourd'hui comme dans six mois.
- [ ] Scénario `scenarios_creneau_minute.sql` : classe créée à 19 h 10 ; séances à 19 h 10 La Mecque sur 4 semaines ; chevauchement 19 h 10-20 h 10 contre 20 h 00 refusé ; passage 19 h 00 vers 19 h 10 sans doublon, séances annulées avec motif, familles et enseignant prévenus ; prorata d'une entrée à 19 h 05 ; « Rejoindre » ouvert à 18 h 50 ; saisie depuis `Asia/Kolkata` (demi-heure) convertie juste ; classe à 2 h 15 du matin acceptée.
- [ ] Le scénario entre dans la liste nommée de `.github/workflows/ci.yml`.
- [ ] Vérifié en production après installation : colonnes, CHECK, valeurs 0 sur les 26 créneaux, droits `anon` inchangés.
- [ ] Preuve du directeur : il crée une classe le mardi à 2 h 15 (La Mecque), 60 minutes ; la séance apparaît à 2 h 15 dans le planning, la salle s'ouvre à 1 h 55.

## 3. La prière dans le moteur

### 3.1 Ce qui existe (production)

- `private.priere_calculer` : les heures de prière d'un lieu et d'un jour (méthode, école, ajustements).
- `private.priere_placer(debut, fin, …)` : **la règle unique** de la pause dans une séance (PRIERE.md §3) : prière dans
  les 5 premières minutes, pause à début + 5 ; prière dans les 15 dernières minutes, pas de pause (l'enseignant prie après
  le cours) ; prière qui se ferme pendant le cours et entrée moins de 20 minutes avant, pause à début + 10 ; une seule
  pause par séance.
- `private.priere_occurrences(jour, heure, fuseau)` : les séances d'un créneau sur 12 mois (heure entière).
- `private.priere_projection` : pour chaque séance des 12 mois, la prière croisée et si la pause est retenue.
- `private.priere_heures_classees` : pour un enseignant et un jour, les heures de début (0 à 23) sans aucune prière sur
  12 mois, et celles où une prière se ferme ; **tout ou rien**, et elle ne teste que l'entrée d'une prière dans
  [début, début + durée), sans les bornes de `priere_placer`.
- Lectures de la direction : `priere_creneaux_sans_priere`, `priere_creneaux_fermeture`, `priere_lecture_creneau`,
  `priere_lecture_classe` ; l'écran ne lit que la dernière (`lib/core/priere/service_priere.dart:220`). L'avertissement
  à la création d'un créneau n'est pas branché (PRIERE.md §7).
- La pause dans la séance : `private.priere_trg_seance` sur `sessions`, stock `seance_pause_prevue_stock`, lecture
  `pause_prevue_seance`, copie dans `pause_seances` au démarrage.
- Réglages : `priere.debut_marge_minutes` 5, `priere.fin_marge_minutes` 15, `priere.marge_avant_cours_minutes` 20,
  `priere.delai_fermeture_minutes` 10, `priere.pause_minutes` 10, `priere.pause_ramadan_maghrib_minutes` 20 ;
  durées `seance.duree_minutes_enfant` 60 et `seance.duree_minutes_adulte` 90 (`app_private.duree_seance_minutes`).

### 3.2 Ce qu'il faut ajouter

1. **Une seule définition de « coupée » : celle de la salle.** Une séance est coupée si `priere_placer` y retiendrait une
   pause. Ainsi le moteur et la salle ne se contredisent jamais. Conséquences, à dire au directeur : avec les réglages
   actuels, un cours d'une heure à 18 h 45 quand le Maghreb entre à 19 h 00 est coupé (pause à 19 h 00) ; un cours de
   18 h 00 à 19 h 00 ne l'est pas ; un cours qui finit à 19 h 05 ne l'est pas non plus (prière dans les 15 dernières
   minutes : l'enseignant prie après). « Commencer juste après » veut dire **20 minutes au moins après l'entrée** quand la
   prière se ferme pendant le cours (règle de la prière qui se ferme) : sinon la pause tombe à début + 10. Si le
   directeur veut « finir avant » au sens strict, c'est `priere.fin_marge_minutes` qu'il règle, pas une seconde marge.
2. **La minute.** Les heures de début se testent au pas de `classes.pas_minutes` (5), de 0 h 00 à 23 h 55 : 288 débuts.
3. **La majorité.** Pour un enseignant, un jour, un début et une durée : `n` séances des 12 mois, `c` coupées. Le début
   est « sans coupure » si `(n - c) / n >= priere.creneau.seuil_sans_coupure` (réglage nouveau ; proposé : 0,5 strict,
   « la majorité » du directeur ; à valider).
4. **Une fonction vectorisée**, parce que `priere_placer` appelé 288 x 54 fois par enseignant est trop lent :
   `private.priere_debuts(p_enseignant, p_weekday, p_tz, p_duree)` rend, pour chaque début, `n`, `c`, la prière la plus
   souvent en cause, et deux propositions par prière gênante (« finir à l'entrée », « commencer 20 minutes après
   l'entrée », à la minute de la majorité des semaines). Prières calculées **une fois** (54 semaines x 3 jours), placement
   appliqué en ensemble. **Test de parité obligatoire** : sur un échantillon de lieux (Conakry, Paris, Montréal, Dubaï) et
   de débuts, le verdict vectorisé égale celui de `priere_placer` séance par séance.
5. **60 et 90 minutes.** La durée est celle de la classe (`duree_seance_minutes`). Le constat du directeur en découle tout
   seul : entre deux prières à une heure d'écart, des débuts existent pour 60 minutes et pas pour 90 ; pour les adultes,
   restent les longs intervalles (après l'Isha, avant le Maghreb). L'écran le dit par public.
6. **Sans lieu.** Aucun début n'est refusé : état « lieu inconnu », un signal dans le formulaire et dans le dossier de
   l'enseignant (« lieu de prière à poser »), jamais un refus silencieux. Aujourd'hui 0 enseignant actif sans lieu, 86
   profils d'enseignant sans lieu au total.

### 3.3 Où le brancher

| Endroit | Ce qui change | Refus ? |
| :--- | :--- | :--- |
| Formulaire « Créer la classe » et « Ajouter / modifier un créneau » | sous le champ d'heure : « 47 séances sur 52 sans prière coupée » ou « Coupé par le Maghreb de novembre à mars » ; deux heures proposées en un toucher ; pour chaque prière, l'heure à La Mecque et chez l'enseignant | non : un avertissement fort ; créer quand même demande de cocher « J'ai compris : la pause de prière coupera la séance » |
| `public.enseignants_conseilles` (aptitude d'un enseignant pour un créneau) | critère nouveau `priere` (note = part des séances sans coupure, poids en réglage, code `PRIERE_COUPE`, `PRIERE_LIBRE`, `PRIERE_LIEU_INCONNU`) | non |
| Porte `app_private.verifier_affectation_enseignant` | rien | non : le directeur dit « nos engagements » ; refuser est une décision qui lui revient (question Q-P3) |
| Moteur d'offre (cellules de la vitrine) | retirer d'une cellule un enseignant dont le créneau est coupé en majorité ; proposer le décalage conseillé | non ; lot P2, après les lots OF-S, pour ne pas écrire le moteur d'offre deux fois (`MOTEUR-OFFRE.md` le note déjà « à brancher plus tard ») |

### 3.4 Éviter la coupure, et garder la pause quand on ne peut pas

Les deux mécanismes se suivent sans se recouvrir : à la création, le moteur et le formulaire évitent les débuts coupés
en majorité ; pour les semaines qui restent coupées (la prière glisse au fil de l'année, ou la direction a choisi de
créer quand même), la pause prévue reste placée par `priere_trg_seance`, exactement comme aujourd'hui. Rien ne change
dans PRIERE-1 ni dans la salle. Le changement d'enseignant (remplacement, réaffectation) relit la prière du nouvel
enseignant, déjà vrai pour la pause (calcul au lieu de l'enseignant qui enseigne réellement).

## 4. Séances par semaine et réglages rigides de la création

### 4.1 « 3 par semaine »

- Classe : **pas en dur.** `creer_classe_creneaux_admin` accepte 1 à 7 créneaux ; l'écran s'ouvre sur un seul.
- Offre de la vitrine : **en dur par égalité** : `creer_offre_horaire` refuse tout autre nombre que
  `groupe.seances_par_semaine` (« l'académie annonce % séances par semaine »), et le moteur d'offre suppose des motifs
  de 3 jours (`MOTEUR-OFFRE.md`, `bit_count(...) = 3`).
- Proposition : garder **une seule clé**, `groupe.seances_par_semaine` (elle existe, vaut 3, et l'écran la lit déjà par
  `regles_academie`, `lib/core/offres/offre_horaire.dart:248`), plutôt que d'en créer une seconde
  (`classes.seances_par_semaine_defaut`). Pour une classe, elle devient la valeur **par défaut** : la page s'ouvre sur 3
  créneaux, sur un motif de jours de `offre.motifs_jours` (AR16 : lundi-mercredi-vendredi, mardi-jeudi-samedi,
  mercredi-samedi-dimanche), chaque créneau se retire ou s'ajoute ; bornes 1 à `classes.creneaux_max` (réglage
  nouveau, 7). Pour l'offre, l'égalité reste tant que le directeur n'a pas répondu à D14 (c) de `ETUDE-DOMAINE.md`.
- Un écran de réglage pour cette clé : non trouvé. À ajouter dans les Règles de l'académie (lot I1).

### 4.2 Les autres rigidités, une par une

| Réglage | Aujourd'hui | Proposé |
| :--- | :--- | :--- |
| Heure | 6 h-21 h, heure pleine (écran) | 0 h 00-23 h 55, pas `classes.pas_minutes` (F0 puis H1, F1) |
| Durée d'un créneau | 6 valeurs (écran), 15-240 (serveur) | champ de durée au pas de 5, de 15 à 240, « durée de la classe » par défaut |
| Durée de la classe | par public (60 / 90) ou par offre | inchangé ; le cours individuel garde la sienne (question Q-I4) |
| Nombre de créneaux | 1 à l'ouverture | `groupe.seances_par_semaine` à l'ouverture, 1 à `classes.creneaux_max` |
| Jours | les 7, libres | inchangé ; motifs proposés en un toucher |
| Capacité | 1-6, CHECK en dur | inchangée tant que le directeur ne demande pas plus de 6 (question Q-I5) |
| Minimum d'ouverture | `groupe.minimum_lancement` 4 pour toute classe | minimum effectif = le plus petit du réglage et de la capacité (cours individuel : 1) |
| Fuseau | `Europe/Paris` par défaut au serveur | La Mecque par défaut (`Asia/Riyadh`), dans la RPC |
| Enseignant | obligatoire à la création | « Plus tard » de la maquette, déjà prévu par CL-S3 (`creer_classe` à plusieurs origines) |
| Langue de cours | aucun paramètre à la création | ajoutée par CL-S3 |
| Date de début | aucune (prochaine occurrence, 4 semaines générées, `matching_horizon_weeks`) | question Q-I6 |
| Motifs de jours d'une classe d'enfants | aucun contrôle | D14 (b) : recommandé, pas imposé |

## 5. Le cours individuel

### 5.1 Une classe de capacité 1 aujourd'hui

| Point | État | Preuve |
| :--- | :--- | :--- |
| Base | possible : `seuil_max` de 1 à 6 | CHECK `groupes_seuil_max_check` ; 0 classe de capacité 1 en production |
| Écran | possible : capacité 1 proposée | `groupes_page.dart:1349` |
| Minimum d'ouverture | la classe portera toujours « sous le minimum » (4) | `groupe.minimum_lancement` lu par `private.moteur_classer`, `private.vitrine_cartes`, `public.pilotage_admin_page`, `public.offres_admin`, `public.publier_groupe_depuis_offre`, `public.regles_academie`, `public.regroupements_conseilles` |
| Vitrine, moteurs | une classe individuelle vide serait proposée à d'autres familles, et le moteur inverse chercherait des élèves pour la remplir | aucune colonne ne distingue une classe individuelle (colonnes de `groupes` lues) |
| Facture | aucune fonction d'argent ne lit la capacité : un élève seul paie le prix d'un groupe | aucune fonction `fac_*`, `pai_*`, `rch_*` ne lit `seuil_max` (seule `mes_revenus_enseignant` le lit, pour l'affichage) |
| Paie | 47 % par élève présent et par heure : un enseignant seul avec un enfant reçoit 1,99 $ de l'heure ; 0 si l'élève est absent (`absence_eleve_payee: false`) | `DECISION-TARIFS-2026-10-18.md` ; `private.pai_fenetre` |

Proposition (lot I1, serveur) : `groupes.format text NOT NULL DEFAULT 'groupe' CHECK (format IN ('groupe', 'individuel'))` ;
un cours individuel a la capacité 1, le minimum 1, n'entre ni dans la vitrine ni dans les propositions des moteurs ni dans
les regroupements, et ses séances, sa salle, son cahier et sa prière sont ceux d'une classe. Le prix et la paie ne
changent pas avant la réponse du directeur (§6). L'ancien appariement individuel (`teacher_student_assignments`, 0 ligne
active) n'est pas ranimé.

### 5.2 Le directeur, enseignant d'une classe

La porte (`app_private.verifier_affectation_enseignant_base`) exige : `profiles.role = 'teacher'`, compte actif, accès
non échu, `teacher_profiles` présent avec `kyc_status = 'approved'`, genre connu, langue de la classe parmi ses langues,
plafond d'heures ; puis `private.enseignant_recrute` (aucune candidature, ou candidature confirmée) ; puis le maximum de
classes. `creer_classe_creneaux_admin` exige aussi `role = 'teacher'`. Le compte du directeur est de rôle `admin` (un seul
compte `admin`, sans profil d'enseignant). Le rôle est unique par compte (énumération `admin, accountant, controller,
teacher, guardian, student, associe`) et part dans le jeton.

| Voie | Ce qu'elle touche | Verdict |
| :--- | :--- | :--- |
| A. Capacité « peut enseigner » donnée à un membre de la direction | la porte et la création ; 67 fonctions qui testent `role = 'teacher'` et 15 politiques qui nomment le rôle `'teacher'` ; le jeton (un seul rôle) ; le routeur (l'espace de l'enseignant : Aujourd'hui, Mes classes, cahier, salle côté enseignant) ; la paie | écartée : large, et touche la sécurité |
| B. **Un second compte, enseignant, au nom du directeur** | aucune ligne de code : une autre adresse de courriel, le parcours de candidature existant, la pièce validée par `valider_piece_candidat` (seule fonction qui pose `kyc_status = 'approved'`), le lieu de prière, les langues, le genre | **retenue** : zéro migration, la porte et la salle inchangées, l'espace de l'enseignant tel que les enseignants le vivent |
| C. Profil d'enseignant attaché au compte `admin` | comme A pour la porte, la création et la salle ; l'espace de l'enseignant reste inaccessible au rôle `admin` | écartée |

Limites de B, à dire au directeur : deux connexions (direction, enseignant) ; son compte enseignant apparaîtra dans les
enseignants conseillés des autres classes et dans la paie, comme tout enseignant (questions Q-A3 et Q-A4) ; la porte du
plafond de classes s'applique à lui. L'import de comptes ne suffit pas : il ne valide pas la pièce.

## 6. Questions au directeur

Aucune valeur d'argent n'est proposée ici. Règle du dépôt : le premier agent qui touche à la paie ou au prix pose ces
questions avant toute autre chose (`CANDIDATURES/LETTRE-CANDIDATS/REGLES-NOUVELLES.md`).

**Argent**
- **Q-A1.** Le prix d'un cours individuel : par mois comme un groupe, par séance, ou par heure ? Quelle base pour un enfant
  et pour un adulte ? Les remises (fratrie, rang) s'y appliquent-elles ?
- **Q-A2.** La paie de l'enseignant d'un cours individuel : la règle de groupe (47 % par élève présent et par heure, soit
  le montant d'un seul élève) ou une règle propre ? Et si l'élève seul est absent, l'enseignant présent est-il payé
  (aujourd'hui non) ?
- **Q-A3.** Quand le directeur enseigne : sa séance produit-elle une ligne de paie à son nom, ou aucune ? Le montant
  reste-t-il à l'académie ?
- **Q-A4.** Le compte enseignant du directeur doit-il être proposé par le moteur pour d'autres classes ?
- **Q-A5.** Le remboursement, la rétractation et l'arrêt temporaire d'un cours individuel suivent-ils les règles des
  groupes (`A-HARMONISER-REGLES-ARGENT-ET-ARRET.md`) ?

**Prière**
- **Q-P1.** Le seuil de « la majorité » : plus de la moitié des séances de l'année sans coupure, ou plus exigeant ?
- **Q-P2.** « Finir juste avant » : le cours qui finit 5 à 15 minutes après l'entrée de la prière est aujourd'hui non coupé
  (l'enseignant prie après le cours, PRIERE P6). Garder 15 minutes, ou réduire ?
- **Q-P3.** Un créneau coupé en majorité : avertissement fort avec confirmation (proposé), ou refus ?

**Réglages**
- **Q-I4.** La durée d'un cours individuel : celle du public (60 / 90) ou libre ?
- **Q-I5.** Une classe de plus de 6 élèves doit-elle être possible ?
- **Q-I6.** Faut-il une date de début choisie à la création ?
- **Q-I7.** D14 (c) : 3 séances est-il la règle des offres de la vitrine, ou le nombre devient-il libre là aussi ?

## 7. Plan de lots

Contraintes : quatre agents au plus, zones séparées ; **un seul agent serveur à la fois sur `supabase/**`** (règle de
`ETUDE-DOMAINE.md` §6, partagée avec CL-S* et OF-S*) ; une page neuve supprime l'ancienne et redirige son adresse dans la
même PR. `_FeuilleCreation` est déjà promise à la suppression par CL-E3 : F1 en prend la part « Créer la classe ».

### Ordre corrigé, et pourquoi

L'ordre proposé (H1, F1, P1, I1) est gardé, avec **F0 devant** : la nuit ne dépend d'aucune migration, le directeur
peut la prouver le jour même, et c'est la moitié de sa plainte. F1 se construit en parallèle de H1 sur le contrat de H1 et
fusionne après l'installation de H1. P1 vient après H1 (la minute). I1 se coupe en deux : le serveur sans argent (format
individuel, minimum, vitrine, réglages) peut partir ; l'argent attend les réponses Q-A1 à Q-A5. Dans la file serveur,
**H1 passe avant CL-S3** : CL-S3 enveloppe la création d'une classe, et l'écrire avant la minute ferait reprendre deux
fois les mêmes fonctions.

| # | Lot | Objet | Fichiers | Dépend de | Risques | Preuve attendue | Modèle |
| :- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| 1 | **F0 NUIT** (écran) | les quatre menus d'heure passent de 6-21 à 0-23 | `groupes_page.dart` (`:1352-1353`), `feuille_creneau.dart` (`:30-31`), `feuille_reglages_classe.dart` (`:45-46`), leurs tests | rien | aucun côté serveur ; menu de 24 entrées | le directeur crée une classe à 2 h (La Mecque) en production ; la séance est au planning | Haiku |
| 2 | **H1 MINUTES** (serveur) | `minute_local`, `minute_semaine`, `classes.pas_minutes`, fonctions d'instant `_hm`, conversion de fuseau à la minute, les 53 fonctions et 4 vues du §2.2 reprises par ancre, fuseau La Mecque par défaut, garde anti-oubli | une migration additive, `scenarios_creneau_minute.sql`, `scenarios_minute_lecteurs.sql`, `ci.yml` (liste nommée) | F0 non requis ; avant CL-S3 | doublons de séances, chevauchements non vus, notification manquée, prorata faux (§2.3) ; collision avec un autre lot serveur qui redéfinit les mêmes fonctions (recopier la définition de production du jour) | liste de contrôle §2.4 ; preuve du directeur : classe à 2 h 15, séance à 2 h 15, salle à 1 h 55 | Opus (relecture Fable conseillée : séances, salle, prorata) |
| 3 | **F1 CRÉER LA CLASSE** (écran) | la page « Créer la classe » du gabarit de geste de `maquettes/classes.html` (formulaire, aperçu « ce qui va se passer », un seul bouton) ; composant partagé `ChampHeure` dans `lib/core/widgets/` (menu des heures, menu des minutes au pas lu du serveur, frappe « 19:10 » acceptée) et champ de durée au pas de 5 ; utilisé aussi par « Ajouter un créneau », « Modifier un créneau », « Fixer la nouvelle date » (fin du menu de 48) et « Nouvelle offre » (heure pleine tant que H1 ne couvre pas l'offre) ; 3 créneaux à l'ouverture (`groupe.seances_par_semaine`) et motifs de jours ; heure à La Mecque et chez la direction côte à côte | `lib/features/admin_groupes/` (nouvelle page ; `_FeuilleCreation` et `_LigneAutreCreneau` supprimés de `groupes_page.dart`), `lib/core/router/` (route `…/groupes/nouvelle`, ancienne entrée redirigée), `lib/core/widgets/champ_heure.dart`, `assets/i18n`, `tool/libelles_sources.json`, tests (navigation mise à jour) | H1 installé pour la fusion ; avant CL-E2 et CL-E3 (même fichier) | même fichier que CL-E2/CL-E3 : un seul agent écran sur `admin_groupes/` ; DECISION-DEFILEMENT (la page défile, pas un cadre) ; K-56 un seul bouton plein | mesures à 390, 1280, 1440 ; cinq états ; captures `docs/current/captures/E2E/F1/` ; le directeur crée une classe le jeudi à 20 h 55 en une page, sans faire défiler une liste d'heures | Sonnet |
| 4 | **P1 PRIÈRE** (serveur) | `private.priere_debuts` (vectorisée, à la minute, majorité, propositions), réglage `priere.creneau.seuil_sans_coupure`, critère `priere` dans `enseignants_conseilles`, lecture de direction `priere_debuts_creneau` pour le formulaire, état « lieu inconnu » | une migration additive, `scenarios_priere_debuts.sql` (parité avec `priere_placer`, Conakry, Paris, Montréal, Dubaï ; 60 et 90 minutes ; Ramadan) | H1 ; réponses Q-P1, Q-P2 (sinon valeurs par défaut écrites « à valider ») | divergence avec la règle de la salle (d'où la parité) ; coût (mesure en production par bloc `DO` annulé : 5 enseignants actifs, puis 448 profils éligibles) | parité verte ; lecture d'un enseignant de Conakry : « 18 h 00 », « 19 h 20 » proposés, « 18 h 45 » coupé par le Maghreb ; preuve du directeur dans le formulaire (après F2) | Opus |
| 5 | **F2 PRIÈRE À L'ÉCRAN** (écran) | sous `ChampHeure` : part des séances sans coupure, prières en cause et leurs périodes, deux heures proposées en un toucher, confirmation « J'ai compris » ; signal « lieu de prière à poser » | page de F1, `lib/core/priere/` (lecture), i18n | F1, P1 | texte religieux : vocabulaire de `mots-rewayah` | le directeur choisit 18 h 45 pour un enseignant de Conakry, lit l'avertissement, accepte 18 h 00 proposé | Sonnet |
| 6 | **I1-S INDIVIDUEL ET RÉGLAGES** (serveur) | `groupes.format`, minimum effectif, exclusion de la vitrine, des moteurs et des regroupements ; `classes.creneaux_max` ; réglages `groupe.seances_par_semaine` et `classes.pas_minutes` modifiables par la direction (lecture et écriture dans les Règles) ; aucune ligne d'argent | une migration additive, `scenarios_cours_individuel.sql` | H1 ; dans la file serveur après P1 ou avant, au choix du pilote | la vitrine ou un moteur qui oublie le filtre propose un cours individuel à une autre famille | scénario : classe individuelle sans signal « sous le minimum », absente de `vitrine_pour_eleve` et des propositions ; preuve du directeur : il crée le cours individuel de son élève | Sonnet |
| 7 | **I1-E INDIVIDUEL À L'ÉCRAN** (écran) | choix « Classe » ou « Cours individuel » sur la page de F1 (capacité 1 posée, motifs et minimum masqués) ; Règles : séances par semaine, pas des minutes | page de F1, écran des Règles | F1, I1-S | aucun | le directeur crée un cours individuel de 2 séances par semaine | Sonnet |
| 8 | **I1-D DIRECTEUR ENSEIGNANT** (sans code) | second compte enseignant du directeur par le parcours existant ; lieu de prière, langues, genre ; puis il est choisi comme enseignant du cours individuel | aucun fichier ; une procédure pas à pas écrite par le pilote | réponses Q-A3, Q-A4 avant la première séance | paie ou proposition par le moteur non voulues | la classe porte son compte enseignant ; il entre dans la salle comme enseignant | pilote |
| 9 | **I1-A ARGENT DU COURS INDIVIDUEL** (serveur) | prix et paie selon les réponses | décision écrite dans `DECISION-TARIFS-2026-10-18.md` d'abord, puis migration | Q-A1 à Q-A5 | argent | décision datée, scénarios de facture et de paie | Opus |
| 10 | **P2 PRIÈRE DANS L'OFFRE** (serveur) | cellules de la vitrine sans les enseignants coupés en majorité, décalage conseillé | moteur d'offre | P1, lots OF-S | réécrire le moteur d'offre deux fois | scénario de cellule | Sonnet |

Parallèle possible à tout moment : un agent serveur (H1, puis P1, puis I1-S), un agent écran sur `admin_groupes/` (F0,
puis F1, F2, I1-E), et rien d'autre sur ces zones. Les lots CL-E2 et CL-E3 attendent F1 sur `groupes_page.dart`.

## 8. Requêtes de preuve (lecture seule, à rejouer)

- Lecteurs de l'heure : `select n.nspname, p.proname from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname in ('public','private','app_private') and p.prosrc ~ 'hour_local';` (56 lignes, 53 noms).
- Bornes : `select conrelid::regclass, pg_get_constraintdef(oid) from pg_constraint where contype = 'c' and pg_get_constraintdef(oid) ~ 'hour_local|seuil_max|duree_minutes';`
- Réglages : `select key, value from public.app_config where key ~ 'priere|seance|groupe\.|moteur\.classes\.nuit|plage_confort';`
- Séances à minute non nulle : `select count(*) from public.sessions where groupe_id is not null and deleted_at is null and extract(minute from started_at at time zone 'UTC') <> 0;` (0).
- Lieux : `select count(*) from public.prayer_settings ps join public.profiles p on p.id = ps.teacher_id where p.role = 'teacher' and p.deleted_at is null;` (619).
