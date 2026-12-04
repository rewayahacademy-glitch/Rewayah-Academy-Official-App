# Point de fin de séance : l'état actuel (relevé du 03/12/2026)

> Conception seulement. Relevé en lecture sur `origin/main` (`b388bda267`), sur la branche
> `origin/claude/point-de-seance`, et en production (projet `gggmtelinlpseweouyav`), en lecture seule,
> par des comptes agrégés : aucune donnée de personne n'est copiée ici.
> Mot officiel : « Point de fin de séance » (`mots-rewayah`, 13/11/2026). Le code dit encore « cahier
> de transmission » (`enseignant.cahier.titre`).

## 0. D'abord : ce qui est faux, bloqué ou non prouvé

1. **La séance d'une minute ouvre bien le cahier.** C'est le constat du directeur, confirmé par le code.
   À « Quitter », l'enseignant part vers le cahier dès qu'il était dans la salle, quelle que soit la
   durée : `versLeCahier = vue.role == RoleSalle.enseignant && vue.dansLaSalle`
   (`lib/features/salle/salle_page.dart:1248-1249`). Ensuite viennent l'écran de fin CLV-10, puis
   « Ouvrir le cahier » (`salle_page.dart:1253-1288`). Aucun seuil de durée, aucune heure de fin.
2. **La paie d'une séance attend le cahier, depuis le 12/11/2026.** Le montant ne change pas, mais il
   passe « en attente » tant que la séance n'a pas son propre `lesson_reports`. Sources :
   `supabase/migrations/20261110620000_cahier_c3_paie_par_seance.sql` et
   `20261123600000_cahier_c3_coupure_active.sql` (coupure au 12/11). L'écran de l'enseignant le dit par
   `attente = 'cahier'` (`20261110200000_revenus_verite.sql:29, 205-210`). **Non vérifié en
   production** : le garde-fou du projet refuse d'appeler `private.cahier_c3_coupure()` en lecture.
3. **Le cahier peut changer la paie.** Une « exception de présence » saisie dans le cahier écrit
   `session_presence_override = corrigee_manuel`. Le serveur compte alors l'élève présent, donc payé
   (`20261103200000_cahier_exception_presence.sql:1-40`). C'est une déclaration de l'enseignant qui
   entre dans sa propre paie, alors que la règle FAC-E-02 dit « jamais une déclaration de l'enseignant »
   (`20261018130000_fac_e_02_paie_par_eleve_present.sql:9-12`). C'est un risque de litige, et un risque
   de fraude.
4. **Le lot 6 (point de fin de séance) n'a jamais été installé.** En production,
   `point_seance_envoyer` n'existe pas (0 fonction, lu le 03/12). La branche est restée en l'état du
   13/11.
5. **Le lot 5 (plan de classe séance par séance) n'existe pas.** Il n'y a donc ni « séance prévue », ni
   « Vu comme prévu / moins / plus » (`REPRISE-PROGRAMME-PEDAGOGIQUE.md` §3, lot 5).
6. **Le serveur sait déjà passer d'un verset à sa page.** Lu en production le 03/12 : `public.verset`
   a 6 236 lignes et `public.page_mushaf` 604. Exemples contrôlés : 99:1 en page 599, 100:10 en
   page 600, 2:255 en page 42. Ce sont les mêmes pages que le corpus de l'application
   (`web/livres/tanzil-*.json`). La colonne `verset.ligne` est vide partout.
   **Correction du 03/12, après la revue** : ce corpus Tanzil n'a pas les pages du Mushaf de Médine en
   15 lignes que le lecteur affiche (`web/livres/madina15-*.json`, texte KFGQPC). 56 versets sur 6 236
   tombent sur une autre page (Al-ʿĀdiyāt 6-9 : page 599 chez Tanzil, 600 dans le Mushaf ouvert).
   Les pages de `public.verset` sont donc à vérifier contre `madina15` avant tout calcul de page
   (`SPEC.md` §8, A16).
7. **Rien ne mesure la « page faite » d'une séance.** Seule la **dernière** page présentée est gardée,
   une ligne par classe (`classe_position_reprise`, 3 lignes en production). Les pages parcourues
   pendant la séance ne sont pas gardées.

8. **La paie du code n'est plus celle du directeur.** Le 03/12 au soir, il a tranché, et le pilote l'a
   relayé : 45 % du prix pour un enfant, 47 % pour un adulte, un absent payé à moitié. Le code paie
   encore 47 % pour tous (`20261019130000_fac_e_03_paie_47_pour_cent.sql`) et 0 pour un absent
   (`20261102900000_presence_minutes.sql:184-197`). Les seules sources des montants sont
   `DECISION-TARIFS-2026-10-18.md` et `REGLES-NOUVELLES.md`, mis à jour par le pilote.
9. **Aucun moteur de révision n'existe.** L'« emploi du temps de révision » est nommé, jamais calculé.
   La vidéo sur az-Zarnūjī n'est que sur la branche `origin/claude/sweet-hopper-pb4g0h`
   (`ETUDE-REVISION.md` §0).

## 1. Les écrans

| Écran | Fichier | Ce qu'il fait |
| :--- | :--- | :--- |
| Cahier de transmission (ENS-04) | `lib/features/cahier/cahier_page.dart` (1 969 lignes) | Le cahier se remplit d'abord à partir de `brouillon_cahier()`. Il contient un résumé (durée, présents, absents, retards), puis, pour chaque élève, une feuille « Ajuster » : un niveau sur 4 (`À renforcer`, `En progrès`, `Acquis`, `Maîtrisé`, l. 1733), 6 faiblesses (Makharij, Madd, Ghunna, Waqf, Fluidité, Mémorisation), un point de prononciation, un objectif, un devoir en texte libre (l. 1405-1567) et la suite (« Continuer / Renforcer / Suspendre le nouveau »). Viennent ensuite les exceptions de présence, la position de reprise (obligatoire, l. 389-521), la phrase d'intégrité (l. 467) et « Valider le cahier de transmission » |
| Position de reprise | `lib/features/cahier/selecteur_reprise.dart` (410 lignes) | On cherche la sourate par son nom ou son numéro, puis on **tape** le numéro du verset dans un champ (`TextField`, l. 253, 319). La page proposée vient de la salle (`cahierC3.arretPage`, `cahier_page.dart:431`) |
| Vue d'un cahier déposé | `lib/features/cahier/vue_cahier.dart` | Lecture seule |
| Fiche de séance de la salle | `lib/features/salle/fiche_seance.dart` | La fiche pédagogique pendant la séance. Ce n'est pas le point |
| Bouton de la carte de séance (CTA-FIN-1) | `lib/core/enseignant/cta_seance.dart` | Une fois le temps écoulé, si le cahier manque : « Remplir le cahier de transmission ». La grâce est fixée en dur à 15 min (`lib/core/controle/service_controle.dart:22`) |
| Revenus de l'enseignant | `lib/features/revenus_enseignant/revenus_enseignant_page.dart` (1 111 lignes) | Le mois, les séances, les élèves présents ou absents, la durée payée, les montants écrits par le serveur |

## 2. Le déclencheur

- **« Quitter » (enseignant)** : `salle_page.dart:1230-1293`. On confirme, puis on va à l'écran de fin
  CLV-10 (`FinSeance(cahierACompleter: true)`), puis « Ouvrir le cahier » (`_ouvrirCahier`, l. 1574).
- **Salle fermée par le serveur** (FERMETURE-SALLE, 11/11) : `_seanceFermee`, l. 1103-1115, puis
  `_montrerFin`. On arrive au même écran de fin, puis au cahier.
- **Connexion perdue après la fin prévue** : `_verifierFin`, l. 1019-1068. Si le serveur dit la séance
  terminée, on arrive au même écran.
- **Rattrapage** : la liste « Cahiers à remplir » (`mes_rapports_en_attente`,
  `mes_cahiers_echeances`, `lib/core/enseignant/service_enseignant.dart:117-151`).

Aucun de ces chemins ne regarde depuis combien de temps l'enseignant enseigne, ni si un élève était là.

## 3. Le serveur

| Objet | Migration | Rôle |
| :--- | :--- | :--- |
| `lesson_reports` (25 lignes en production, 19 sur 30 jours) | 0025 et suivantes | Le cahier, en JSON (`content`) |
| `brouillon_cahier(uuid)` | `20261103300000_cahier_remplacant.sql:458` | Le cahier prérempli : présence, durée, position. Le remplaçant y a accès |
| `private.cahier_semaine_couvert` | `20261103000000_cahier_hebdomadaire.sql`, puis C3 | La règle « ce cahier couvre-t-il la séance ? ». La paie et la liste la lisent |
| `cahier_observations` | `20261110610000_cahier_c3_confirmation.sql` | Les objectifs à renforcer, tirés du cahier par un déclencheur |
| `classe_position_reprise` | `20261110100000_cahier_c1_position_reprise.sql` | La dernière page présentée, une ligne par classe. Écrite par l'enseignant effectif seul |
| `seance_terminee_avis_cahier` | `20261103600000_seance_terminee_avis.sql` | L'avis « séance terminée » aux familles, au dépôt du cahier |
| `public.verset`, `public.page_mushaf` | `0007_coran_structure_position_presence.sql` | Les versets (texte, page) et les pages. Remplis en production |

## 4. La paie aujourd'hui (le code lu, rien recalculé)

- **Le montant** est écrit **une fois par séance**, à la clôture, par `private.pai_due_seance`, dans
  `tresorerie_mouvements`. Le calcul : taux du public de la classe (1,99 $ enfant, 1,57 $ adulte :
  `20261019130000_fac_e_03_paie_47_pour_cent.sql`) × élèves payés × heures retenues.
- **Les élèves payés** (`private.pai_eleves_presents`, `20261102900000_presence_minutes.sql:184-197`)
  sont les élèves `presente` (au moins 50 % de la durée prévue, réglage
  `presence.seuil_present_pourcentage` = 50, lu en production) **et** `partielle` (plus de 0 minute).
  Il s'y ajoute les corrections `corrigee_manuel`. Un élève `excusee` n'est pas payé.
- **Les heures retenues** : la fenêtre payable va du début prévu à la fin de la durée de la formule
  (60 min enfant, 90 min adulte : `20261124900000_paie_fenetre.sql`). Si l'enseignant a tenu la durée
  due (45 min ou 70 min), toute la fenêtre est payée. Sinon, seules ses minutes connectées dans la
  fenêtre le sont (l. 432-443).
- **Les minutes** viennent des `joined` et `left` de LiveKit (`session_events`). Une reconnexion est
  comptée correctement depuis le 13/11 (`20261124800000_paie_minutes_reconnexion.sql`).
- **Le remplaçant** est payé à la place du titulaire (`20261102300000_paie_enseignant_effectif.sql`).
- **La clôture automatique** passe la séance en `ended` après la fin prévue plus une marge
  (`20261018180000_ses_cloture_auto.sql`, réglage `seances.cloture_auto_marge_minutes`).
- **À l'écran** : `mes_revenus_enseignant` donne les séances, les présents et l'attente.
  `mes_durees_payees_enseignant` donne la durée payée, les minutes connectées et la fenêtre, avec une
  garde de cohérence : la durée n'est affichée que si elle redonne exactement le montant écrit
  (`20261125300000_revenus_duree_payee.sql`).

## 5. Ce qui est sur des branches non fusionnées

`origin/claude/point-de-seance` : 3 commits hors de `main`, 85 fichiers, environ 8 700 lignes, du 13/11.

- Tables `point_seance`, `point_seance_eleves` et `point_seance_journal` ; fonctions
  `point_seance_lire`, `point_seance_envoyer`, `points_seance_a_faire` et `historique_seances_eleve`
  (`supabase/migrations/20261125000000_point_de_seance.sql`, 700 lignes ; scénario de 71 contrôles).
- Page `/enseignant/seance/:id/point` (`lib/features/point_seance/point_seance_page.dart`) ; bloc
  `BlocHistoriqueSeances`.
- **Sans verset, sans page, sans révision.** Le point du 13/11 note des élèves (« A suivi », « À
  renforcer », un élève tiré au sort qu'il faut noter obligatoirement). Il ne dit pas où la classe s'est
  arrêtée. La sortie de la salle mène encore au cahier, et la paie attend encore le cahier
  (`docs/current/pedagogie/lots/LOT-6-POINT-DE-SEANCE.md` sur la branche, « Ce qui est faux »).
- Le réglage `point_seance.tient_lieu_de_cahier` n'a pas été construit, et la suite complète de tests
  n'a pas été prouvée.

## 6. Pourquoi c'est « tellement difficile, incomplet »

**Difficile :**
- Il y a trop de choses à remplir pour chaque élève : 4 niveaux, 6 faiblesses, un point de
  prononciation, un objectif, un devoir en texte libre et une suite. Le directeur l'a dit le 13/11 :
  « le cahier me fatigue ».
- Pour l'endroit où la classe s'est arrêtée, il faut chercher la sourate et taper le numéro du verset.
  L'enseignant doit s'en souvenir de tête : rien ne lui montre le texte.
- Le vocabulaire est technique : « Makharij », « Waqf », « constat », « exception ».
- La phrase d'intégrité pèse sur un geste banal.

**Incomplet :**
- Le système ne calcule ni la page de l'arrêt (seule la dernière page **présentée** est connue), ni un
  lot de révision.
- L'élève et la famille ne voient nulle part « la classe s'est arrêtée ici ». Seuls l'enseignant et la
  direction lisent la position (`private.cahier_c1_peut_lire_classe`).
- Le devoir est un texte libre, et il n'est pas relié au programme.
- **Timing** : le cahier est proposé après une minute, et même à un enseignant resté seul, sans élève.
- **Paie** : elle est liée au fait d'avoir rempli le cahier (attente), et le cahier peut la modifier
  (exception de présence).

## 7. La vidéo du directeur (03/12/2026, `SVID_20261203_215019`, 29 s, téléphone)

Le directeur : le cahier actuel « ne mène nulle part d'utile ». Horodatage relevé image par image (une
par seconde). La vidéo n'est pas versée au dépôt (données personnelles : nom d'un élève visible). La
réponse de la nouvelle conception à chaque constat est dans `SPEC.md` §1.6.

| Temps | Constat | Cause dans le code |
| :--- | :--- | :--- |
| 00:00 | L'accueil dit « Obligatoire : le cahier de transmission […] se remplit **une fois par semaine** pour chaque élève » | `assets/i18n/fr.i18n.json:10994` (`cahierObligatoire`) |
| 00:01 | Le cahier dit « Obligatoire **après chaque séance** » : deux règles contraires pour le même geste | texte du cahier, `cahier_page.dart` |
| 00:01 à 00:03 | « 120 min de cours », « 1 élève », « Présents 0 · Absents 1 » : le cahier est demandé pour une séance où aucun élève n'est venu | déclencheur sans condition de présence (§2, `salle_page.dart:1248-1249`) |
| 00:01 à 00:03 | « La classe s'est arrêtée page 457 du Mushaf » est connu ; après « Corriger » (00:04), le champ redevient vide, « Choisir la sourate et le verset » | la page présentée n'est pas convertie en sourate et verset |
| 00:06 à 00:08, 00:16 | La liste des sourates s'arrête à 6 : « Encore 108 sourates : précisez la recherche » | `selecteur_reprise.dart:132` (`maximum = 6`) et `:244` (`take`) |
| 00:12 et 00:13 | « Fo » puis « Fou » : « Aucune sourate ne correspond » | `selecteur_reprise.dart:190-197` : recherche par `contains` sur le seul nom translittéré (« Al-Furqaan ») ; ni « ou » pour « u », ni nom arabe, ni article retiré |
| 00:14 et 00:15 | La feuille du bas monte avec le clavier puis redescend : l'écran saute | `FeuilleReprise` en feuille modale au-dessus du cahier |
| 00:16 et 00:17 | La sourate touchée (6, Al-An'aam) saute en tête de liste, au-dessus de 1 | `selecteur_reprise.dart:237-244` : la retenue est placée en premier |
| 00:18 et 00:19 | Une grille de numéros de versets, jusqu'à 155 cases visibles (165 pour Al-An'aam), sans le texte | `selecteur_reprise.dart:346-354` (`Wrap` de 1 au nombre de versets) |
| 00:20 à 00:24 | Retour à la liste : aucune position retenue, la 6 toujours en tête | même cause |
| 00:25 à 00:27 | « Valider » refusé : « Indiquez où la classe s'est arrêtée : un remplaçant reprendra ici », alors que la page 457 était connue et qu'aucun élève n'était là | validation qui exige sourate et verset |
| 00:28 | Retour à l'accueil, le cahier toujours « à remplir » | rien n'a été enregistré |
