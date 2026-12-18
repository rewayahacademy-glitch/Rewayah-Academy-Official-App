# H22 : un mois à la fois par défaut, plusieurs mois seulement si la direction l'ouvre (18/12/2026)

Lot H22 du pilote. Branche `claude/h22-un-mois`, PR brouillon #1029 vers `main`. Migration
`supabase/migrations/20261220200000_h22_un_mois.sql`, scénario `supabase/tests/scenarios_h22_un_mois.sql`.
Décision écrite : `docs/current/DECISION-TARIFS-2026-10-18.md`, section « Décision du directeur du 18/12/2026 : un
mois à la fois ».

Directeur, 18/12/2026 (vidéo de la page « Payer pour plusieurs profils ») : « Pour chaque personne, par défaut, il ne
peut payer qu'un seul mois. On ne peut pas accumuler. On ne peut pas payer 1 mois, 2 mois, 3 mois. Par défaut. Ça
doit être activable pour plusieurs mois dans les réglages de l'admin. »

## 0. Faux, bloqué, non prouvé

- **Rien n'est installé ni prouvé en production.** La migration n'est pas installée (aucun accès en écriture) ; la
  page de paiement et le réglage ne sont visibles qu'après fusion et installation. « Fait » attend l'essai du
  directeur (§3).
- **Les empreintes md5 « avant » sont lues sur une base rejouée** (stub_auth puis toutes les migrations de `main`
  au 18/12), pas en production. Le pilote les relit en production avant d'installer ; si une diffère, le préflight
  de la migration arrête tout (aucune écriture).
- **Les deux factures de la production** (65 $ chacune, novembre, couvertes par un accès offert accordé après leur
  émission) sont corrigées sur une **reproduction** (scénario §8), pas sur les vraies lignes. La migration compte
  les lignes par la requête de contrôle du pilote : 0 (base neuve ou déjà corrigée) ou 2 ; toute autre valeur
  arrête l'installation. La réémission passe par la fonction de facturation existante ; si elle refusait de
  réémettre pour l'un des deux profils, la migration s'arrête aussi (« rien n'est gardé »). Contrôle conseillé au
  pilote avant d'installer, pour les deux lignes : `(private.fac_adhesion(f.profile_id, f.mois)).id IS NOT NULL`
  vrai, `private.fac_en_essai(f.profile_id, private.fac_politique_au(f.mois))` faux,
  `private.cl_adhesion_facturable(f.profile_id, f.mois)` vrai.
- **Le scénario nouveau n'est pas dans la liste de la CI** (`.github/workflows/ci.yml`, zone interdite à ce lot) :
  le pilote ajoute `scenarios_h22_un_mois.sql` à la liste. Il passe en local (51 contrôles).
- **Neuf scénarios existants changent** (ils éprouvaient « la dette, puis 1 à 12 mois d'avance ») : chacun ouvre
  maintenant le réglage à 12 en tête, comme la direction le ferait (`scenarios_fac_e_tarifs_v2`,
  `fi_br06_recharge_stripe`, `h1_paiement`, `paiement_famille`, `paiement_unifie`, `paiement_plusieurs_mois`,
  `paiement_suite`, `pub_tarifs_publics`, `remb14_delai`). Trois ont aussi leurs attentes revues, parce que ce qui
  est dû compte maintenant dans le nombre de mois : **avec 12 et un mois dû, c'est ce mois puis 11 mois d'avance au
  plus** (avant : 12 d'avance en plus de la dette). C'est la règle D2 du pilote appliquée telle quelle ; le cas
  « dette + 12 mois » est désormais refusé (`paiement_plusieurs_mois`).
- **Quatre échecs de scénarios existent déjà sur la base d'avant H22** et ne changent pas : `fuseaux_connus`,
  `ge_famille_gestes`, `photo_candidature_figee`, `photo_lecture_courante`. Tous les autres scénarios (492) passent
  avec la migration.
- **Le réglage est dans Configuration › Règles, pas dans Finance › Politiques commerciales** (D5 permettait les
  deux). Raison : la page des politiques prépare un brouillon puis le publie en version figée et datée ; ce réglage
  s'écrit tout de suite et vaut pour tous, comme les autres réglages entiers de la page des règles (même
  composant, même validation au serveur). Section nouvelle « Paiement des familles », **en fin de page** : rien ne
  bouge. Les lignes des remises de paiement d'avance (Finance › Politiques) renvoient à ce réglage.
- **Le texte de la ligne diffère de celui du brief** : « … Au-delà, elle peut payer plusieurs mois d'avance, ce qui
  est dû compris ; la remise de paiement d'avance s'applique dès 3 mois. » Le texte du brief (« … et les remises de
  paiement d'avance s'appliquent ») était faux pour 2 mois, où aucune remise ne s'applique.
- **Langues** : l'application n'a que trois langues (français, anglais, arabe) ; les clés nouvelles y sont. L'espagnol
  et le portugais n'existent que sur le site public, où leurs textes sont mis à jour. Aucun texte n'a été relu par le
  directeur ni par un arabophone.
- **Site public** : les remises « paiement au trimestre : 5 % » et « à l'année : 10 % » sont retirées
  (`site-public/content/tarifs.json`, `bloc_tarifs.py`, `ui.*.json`, et la copie `docs/current/tarifs-2026-10-18.json`
  qui porte maintenant `mois_payables_en_une_fois: 1`). Pour les remettre si la direction ouvre 3 mois ou plus :
  passer `mois_payables_en_une_fois` à la valeur choisie dans les deux fichiers de tarifs ; `bloc_tarifs.py`
  (`prepaiement_permis`) les rend alors d'elles-mêmes. Le site n'est reconstruit qu'à sa prochaine construction.
- **Page des prix dans l'application** : aucune page de famille n'affiche les remises de paiement d'avance (seule la
  page des politiques de la direction les montre) ; la vitrine lit les prix par les tarifs publics, qui ne rendent
  plus ces remises sous 3 mois (scénario §6). Rien à changer à l'écran.
- **La carte « Impayés » de la vue globale de la Finance est une démonstration** (données d'exemple, pas une lecture
  serveur) : la baisse de 130 $ ne s'y lit pas. Elle se lit dans les paiements des familles de la direction (0 à
  payer pour les deux élèves, scénario §8). Défaut antérieur, hors lot.
- **Plusieurs choix (réglage au-dessus de 1)** : la carte garde les boutons − et + et son explication toujours
  dépliée, comme avant. Le repli « Voir le détail » ne sert qu'au choix unique.
- **Dans les captures, « 2ᵉ inscrit » s'écrit « 2≡ inscrit »** : la lettre « ᵉ » du texte existant de la remise de
  famille n'est pas dans les polices du dépôt. Défaut antérieur, hors lot (texte non touché) ; à vérifier sur un vrai
  navigateur, qui peut prendre une police de secours.
- **`flutter test` complet** : vert dans la CI de la PR #1029 (run 50350737378, commit `5077cf6861` : les six lots
  de tests, la construction web, les captures R3, les migrations applicables). En local, la suite entière n'a pas
  été menée à son terme (machine partagée, trop longue) : arrêtée à 920 tests passés, 10 sautés, 1 échec, celui de
  `test/web/ouverture_logo_seul_test.dart` (« Target crashed » : le navigateur de test s'est arrêté ; `web/` n'est
  pas touché par ce lot, et ce test est vert dans la CI). Les fichiers touchés passent en entier (§4).
- **`dart run tool/verifier_revue.dart`, toutes règles, sort en échec (1384 signalements)**, comme sur `main` :
  aucun ne vient de ce lot ; les règles de la CI sont vertes.

## 1. Ce qui change (agents)

### 1.1 Le serveur

- Réglage `paiement.mois_max` dans `app_config` : entier de 1 à 12, **1 à l'installation**, validé par le
  déclencheur existant des réglages entiers (`private.h13_bornes_reglage`, une ligne de plus ; refus
  `reglage_paie_hors_bornes`, 22023). Lu par le seul serveur : `private.rch_mois_max()` (1 si absent ou invalide).
  Aucune constante dans l'application.
- `private.rch_options` : en un paiement, un profil paie au plus N mois, ce qui est dû compris. Ce qui est dû se
  paie toujours en entier (option 0) ; un mois dû au prorata compte pour un ; ensuite des mois d'avance tant que le
  total ne dépasse pas N. Avant le premier mois : un mois. Bourse et accès offert : limites inchangées. Sous 3 mois
  payables, la ligne « Pas de remise de paiement d'avance en dessous de 3 mois » n'est plus rendue
  (`private.rch_sans_remise_avance`). `recharge_verifier_montants` et `recharge_payer` relisent ces options : un
  ancien écran qui envoie 12 mois est refusé (« montant non proposé », puis « le montant a changé » pour un
  récapitulatif préparé avant).
- `private.rch_limite` : « Votre accès est offert jusqu'en … : rien à payer » n'est dit que si rien n'est dû (la page
  disait à la fois « 65 $ dû » et « rien à payer »).
- `private.pub_tarifs_politique` : la remise du trimestre n'est rendue que si N ≥ 3, celle de l'année que si N = 12.
  La politique commerciale garde ses remises, sans changement.
- Accorder un accès offert, une bourse ou un prix spécial (tout `INSERT` dans `bourses_eleves`, déclencheur
  `bourses_eleves_recalcule_factures`) recalcule les factures « à financer » déjà émises des mois couverts :
  annulation par statut et phrase (qui, quoi, depuis quand ; jamais un effacement), réémission par
  `private.fac_emettre_facture` au prix couvert (une facture de 0 $ se ferme d'elle-même, H1-TER), puis
  `private.fac_financer_profil`. Jamais une facture qui monte ; si rien ne baisse, rien n'est gardé ; un échec du
  recalcul ne bloque jamais l'accord ; chaque issue a sa ligne `audit_logs`.
- Correction unique des factures déjà dans ce cas (2 en production le 18/12), par la même fonction.

### 1.2 Les écrans

- Page de paiement (famille et élève adulte, même page) : un profil qui n'a qu'un choix montre une seule ligne
  vraie, sans − ni + ni « Montant suggéré » : « 75,90 $ : ce qui est dû (novembre et décembre) », « 55 $ pour un mois
  (janvier) », ou « 55 $ pour un mois » avant le premier mois. « Voir le détail » déplie le calcul (à régler
  d'abord, prorata, remise de famille, total) ; « Masquer le détail » le replie. Plusieurs choix : comme avant.
- Configuration › Règles : section « Paiement des familles », ligne « Mois payables en une fois » (1, 3, 6, 12
  proposés, ou un autre nombre ; bornes 1 à 12 dites ; bouton « Enregistrer » avec son attente ; refus du serveur
  en une phrase). Absente si le serveur ne connaît pas encore le réglage.

## 2. La chaîne d'un seul corps : le geste « Payer » d'un tuteur

Exemples : le profil qui doit 75,90 $ (novembre commencé le 12, au prorata, 25,30 $, et décembre, 50,60 $ avec la
remise de famille du 2ᵉ inscrit) ; un profil à jour ; un profil qui a choisi son créneau, classe pas commencée.

| | N = 1 (par défaut) | N = 3 |
| :--- | :--- | :--- |
| **Doit quelque chose** | Carte : la case, le nom, le solde, une ligne « 75,90 $ : ce qui est dû (novembre et décembre) », « Voir le détail ». Aucun − ni +. Serveur : une seule offre (ce qui est dû) ; tout autre montant refusé. | Deux mois dus comptent pour deux : ce qui est dû (75,90 $), ou ce qui est dû et janvier (126,50 $). − et + reviennent, explication dépliée. Aucune remise (1 seul mois d'avance). |
| **Ne doit rien** | Une ligne « 55 $ pour un mois (janvier) » (50,60 $ au 2ᵉ rang). Serveur : une seule offre, le mois suivant à couvrir ; 2 ou 12 mois refusés. | 1, 2 ou 3 mois (3 mois : 157 $, remise de 5 %) ; « pas de remise en dessous de 3 mois » revient sur 1 et 2 mois, parce qu'elle est alors vraie. |
| **Avant le premier mois** | Une ligne « 55 $ pour un mois », la note « Avant le début des cours, un seul mois peut être payé. » ; le détail dit « Il sera compté dès le début de vos cours ». | Pareil : un seul mois avant le premier cours. |

Pour chaque case, la suite est la même chaîne, inchangée par ce lot :

1. **Le bouton** : le récapitulatif par profil inscrit le montant, le total, et un seul bouton plein « Payer
   185,90 $ » (pour les trois profils cochés), qui montre son attente.
2. **Ce que le serveur accepte** : `recharge_verifier_montants` relit `rch_options` ; un montant absent est refusé
   (22023, « montant non proposé ») ; `recharge_payer` relit la ligne au paiement (« le montant a changé » si les
   options ont changé entre-temps). Aucune commande n'est créée pour un refus (scénario §5).
3. **La commande** : préparation, puis attente de confirmation du prestataire, confirmée, allocation, terminée (ou
   échec, annulée, périmée). « Payer pour plusieurs profils » reste : un seul paiement, un mois chacun.
4. **Le solde et la facture** : à la confirmation, le montant de chaque profil va à son solde ; les factures dues
   sont financées (statut financée) ; un mois payé d'avance ouvre un engagement sur exactement le mois figé au
   récapitulatif, et sa facture se finance à son émission.
5. **L'accès** : un accès suspendu pour une facture se rétablit quand elle est financée.
6. **La direction** : le paiement dans les paiements de la Finance ; le reste à payer de l'élève baisse d'autant.
7. **L'élève adulte** : sa page de paiement (depuis ses paiements d'élève) est la même page, pour son seul profil,
   avec la même règle du serveur ; après paiement, le résultat s'ouvre dans son espace et le ramène à ses paiements.
8. **Où l'on se retrouve** : la page du résultat lit l'état de la commande (jamais « paiement confirmé » au retour du
   prestataire) ; « Retour aux soldes » ramène au Foyer. La page de paiement propose ensuite un mois : le suivant
   (scénario §7).

### 2.1 La chaîne de l'accès offert accordé après une facture (D6)

| Maillon | Avant | Après (prouvé sur la reproduction, scénario §8 et §9) |
| :--- | :--- | :--- |
| La facture de novembre | « à financer », 65 $ | annulée avec sa phrase, réémise à 0 $, fermée d'elle-même |
| Le solde du profil | inchangé | inchangé (aucun argent écrit) |
| La page de paiement | « 65 $ : ce qui est dû » et « rien à payer » | rien de dû ; « votre accès est offert : rien à payer », une seule vérité |
| Les relances de paiement | une facture « à financer » à relancer | aucune facture à relancer |
| L'état de paiement et l'accès | accès ouvert (suspension levée le 18/11) | accès ouvert |
| La Finance de la direction | 65 $ à payer par élève | 0 à payer pour les deux élèves (130 $ de moins) |
| La caisse | — | aucun effet : aucune écriture d'argent |
| La paie des enseignants | l'élève ne compte « payé » que pour une facture financée de plus de 0 | inchangée, ni avant ni après |
| La trace | — | une ligne `audit_logs` par profil corrigé |

Gestes de la direction, désormais : accès offert sur un mois facturé (55 $ devient 0) ; prix spécial de 30 % (50,60 $
devient 38,50 $) ; un prix spécial qui ferait monter la facture ne la change pas, la raison est tracée ; l'accord
n'est jamais bloqué par le recalcul.

## 3. Pour le directeur (mots simples)

**Ce qui change, une fois en ligne (le pilote l'installe d'abord).**

- **Par défaut, chaque famille paie un mois à la fois, pour chaque profil.** Plus de choix « 1 mois, 2 mois,
  3 mois ».
  - Un profil qui doit déjà quelque chose paie exactement ce qu'il doit, rien de plus.
  - Un profil qui ne doit rien paie le mois suivant.
  - Avant le premier cours, un seul mois, comme avant.
- **La page de paiement dit une seule phrase par profil**, sans boutons moins et plus : par exemple « 75,90 $ : ce
  qui est dû (novembre et décembre) » ou « 55 $ pour un mois (janvier) ». « Voir le détail » ouvre le calcul.
- **Le « 75 » de votre vidéo** : c'était ce que le deuxième profil devait déjà. Novembre à moitié (il a commencé le
  12), plus décembre, avec la remise de famille du deuxième inscrit.
- **Vous pouvez ouvrir plusieurs mois** : Configuration, puis Règles, tout en bas, « Paiement des familles », ligne
  « Mois payables en une fois ». Vous choisissez 1, 3, 6 ou 12 (ou un autre nombre jusqu'à 12). Ce qu'un profil doit
  déjà compte dans ce nombre. Les remises de paiement d'avance ne jouent qu'à partir de 3 mois (5 %) et à 12 mois
  (10 %).
- **L'accès offert est enfin respecté** : votre propre profil et une vraie famille se voyaient réclamer 65 $ pour
  novembre, alors qu'un accès offert couvrait ce mois. Les deux factures sont corrigées à l'installation (130 $ en
  tout). Désormais, accorder un accès offert, une bourse ou un prix spécial refait tout de suite les factures déjà
  envoyées pour ces mois, au bon prix. Rien ne change pour la paie des enseignants.
- **Le site public** ne parle plus des remises au trimestre et à l'année, puisqu'elles ne peuvent pas s'appliquer
  avec un mois à la fois. Si vous ouvrez plusieurs mois, dites-le au pilote : il les remet.

**Ce que vous pouvez essayer.**

1. Ouvrez la page de paiement de votre famille : chaque profil montre une seule phrase et aucun bouton moins ou
   plus. Votre propre profil ne doit plus 65 $.
2. Touchez « Voir le détail » sous le deuxième profil : le calcul de novembre et décembre s'affiche.
3. Dans Configuration, Règles, mettez « Mois payables en une fois » à 3. Revenez à la page de paiement : un profil
   qui ne doit rien propose 1, 2 ou 3 mois. Remettez 1.

**Ce que vous avez à décider** : rien. Une conséquence à connaître : si vous ouvrez 12 mois, un profil qui doit déjà
un mois peut payer ce mois et 11 mois d'avance, pas 12 (ce qui est dû compte dans le nombre).

## 4. Vérifications faites (local)

- Les huit commandes de `CLAUDE.md` : `dart run slang`, `build_runner`, `dart analyze --fatal-infos` (aucun
  problème), `verifier_jetons`, `verifier_branchement`, `verifier_conversations`, `trier_libelles_sources --verifier`
  verts ; `flutter test` : vert dans la CI (§0).
- Tests ciblés verts : `test/features/foyer/recharge_un_mois_test.dart` (nouveau, 14 tests dont les captures),
  `test/features/foyer/recharge_foyer_adulte_test.dart` (18), `test/features/admin_configuration/regles_page_test.dart`
  et `test/features/form_l1_motifs_test.dart` (78).
- Base : stub_auth, toutes les migrations, puis le scénario du lot (51 contrôles) et tous les scénarios ; site
  public : `site-public/tests` (184 tests).
- Captures R3 (vraies polices) : `docs/current/captures/E2E/h22-un-mois/` : la page de paiement dans les trois états
  à 412 et 1280 (français, arabe), détail ouvert, la ligne du réglage à 412 et 1280, sa feuille ouverte.
