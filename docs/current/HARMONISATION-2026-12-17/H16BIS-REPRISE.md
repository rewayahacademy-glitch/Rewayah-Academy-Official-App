# H16-BIS : la paie repart seule à l'arrivée de l'argent ; les remboursements respectent la caisse (19/12/2026)

Lot confié par le pilote le 19/12/2026, suite de H16 (`H16-CAISSE.md`) et de la règle du directeur du 18/12
(Q11, `DIRECTEUR-2026-12-18-MATIN.md`) : « le coffre "fonds des clients engagés" ne passe jamais sous zéro ; ce qui
manque est pris sur la trésorerie libre ». Ce lot ferme deux lignes du §0 de H16 : « aucune reprise automatique » et
« les remboursements aux familles sortent encore de cette caisse sans plancher ».

Branche `claude/h16bis-reprise`, PR brouillon #1039. Migration
`supabase/migrations/20261220900000_h16bis_reprise.sql`. Scénario `supabase/tests/scenarios_h16bis_reprise.sql`.

## 0. Ce qui est faux, bloqué ou non prouvé

- **Rien n'est installé, rien n'est prouvé en production.** La PR n'est pas fusionnée, la migration n'est pas
  installée. « Fait » attend la preuve du directeur.
- **En production, presque aucun paiement n'arrive dans la caisse.** Lu en production le 19/12 (lecture seule) :
  depuis le 1er novembre, un seul paiement est écrit dans l'application (30 $, le 15/11) ; les fonds clients engagés
  valent 15,59 $ ; la trésorerie libre n'a aucune écriture ; **aucune séance n'attend dans la file** aujourd'hui. La
  reprise automatique ne joue que lorsqu'un paiement est écrit dans l'application (recharge, paiement saisi par la
  direction). Si les familles paient ailleurs sans que le paiement soit saisi, ce lot ne change rien pour les
  enseignants. Ce n'est pas un défaut de ce lot, mais le directeur doit le savoir.
- **Le manque d'un remboursement n'apparaît dans aucune liste de la direction.** (Repris par H16-TER, branche
  `claude/h16ter-manque-remboursement`, non installée : `H16TER-MANQUE-REMBOURSEMENT.md`.) Quand ni la caisse ni la
  trésorerie libre ne couvrent un remboursement, le remboursement est écrit quand même (décision du pilote : un
  remboursement dû n'est jamais refusé), la trésorerie libre passe sous zéro, et le manque est écrit sur le
  transfert (sa note), dans le journal d'audit (`tresorerie_remboursement_manque`) et dans les journaux du serveur.
  **Il n'est pas écrit dans la file de la direction** (`public.tresorerie_a_reprendre`) : sa contrainte
  `tresorerie_a_reprendre_fonds_check` réserve la cause « fonds insuffisants » aux séances, et l'élargir demande la
  réécriture d'une contrainte (suppression puis recréation), interdite à ce lot par le brief. Arrêté sur ce point.
  Aucun écran ne montre aujourd'hui « une somme à reprendre » : la page des coffres de la trésorerie n'est pas
  branchée en production (`TresorerieIndisponible`), la liste « Séances à décider » ne montre que des séances et des
  examens, les graphiques de l'espace comptable ne disent pas de somme à reprendre. Proposition non codée au §5.
- **Ordre strict.** La reprise paie de la séance la plus ancienne à la plus récente et s'arrête à la première qui
  manque encore d'argent (règle du pilote). Une séance plus récente et moins chère attend donc son tour, même si
  l'argent arrivé la couvrirait (prouvé par le scénario, s34).
- **Une séance dont la direction a abandonné une ligne n'est jamais payée automatiquement**, même si une autre de ses
  lignes attend l'argent (décision de l'agent : la direction a dit son avis sur ce cours, elle seule décide). Elle
  reste dans « Séances à décider ». Le bouton « Réessayer la paie » et la reprise groupée de la direction, eux, ne
  regardent pas l'abandon (inchangés).
- **Concurrence non prouvée en vrai.** Le scénario tourne dans une seule session. Construit pour : une séance que
  quelqu'un traite au même instant est laissée (sans attendre) ; deux paiements simultanés se suivent, le second
  attend au plus 5 secondes le verrou de la caisse ; au-delà, sa reprise est sautée (le paiement reste écrit, les
  séances attendent le paiement suivant ou le bouton). Un délai de la base qui couperait la reprise annule toute la
  reprise de ce paiement (aucune paie partielle), jamais le paiement.
- **L'argent qui arrive dans la trésorerie libre ne déclenche pas de reprise** (brief : les entrées dans la caisse
  des familles). Aujourd'hui, la trésorerie libre ne reçoit de l'argent que par l'ancien calcul horaire (séances sans
  classe) ; les séances attendent alors le prochain paiement ou le bouton.
- **Défaut existant, hors lot : le crédit de parrainage (20 $) est écrit comme un encaissement dans la caisse des
  familles** (`private.fac_crediter_parrainage` pose un crédit confirmé). C'est de l'argent qui n'est pas entré ; il
  déclenche la reprise et peut payer une séance, comme il couvrait déjà les paies depuis H16. À trancher à part.
- **Une correction de paie à la baisse est une arrivée d'argent** (l'écart revient dans la caisse) : elle déclenche
  la reprise. Pendant une correction de mois (`pai_corriger_politique_paie`), les séances en attente passent donc
  avant les corrections à la hausse qui suivent dans la même passe ; une correction qui manquerait d'argent reste
  « non corrigée » (comportement H16) jusqu'à la passe suivante.
- **Le mois de paie et la contestation d'une séance payée en retard** (point 3, règle inchangée) : voir §2.3.
  Prouvé par le scénario : mois du cours, relevé du mois du cours, contestation ouverte au paiement jusqu'au 30e jour
  après la fin de ce mois. Lu dans le code seulement, non prouvé : le fichier de versement et l'alerte de versement
  manquant.
- **Le journal d'audit nomme l'acteur connecté** : si la reprise se fait pendant que la direction saisit un paiement,
  la ligne d'audit porte la direction comme acteur (la charge utile dit « système : reprise automatique ») ; pendant un
  paiement en ligne, l'acteur est vide. Inchangé : c'est ainsi que l'audit fonctionne partout.
- **Un échec de la reprise n'avertit personne** : il est écrit dans les journaux du serveur (avertissement), la séance
  reste dans « Séances à décider » avec sa cause, comme avant ce lot.
- **Le scénario `scenarios_h16bis_reprise.sql` n'est pas dans la CI** (`.github/workflows/ci.yml` interdit aux
  agents) : le pilote l'ajoute. **Un scénario de la CI est modifié** : `scenarios_h16_caisse.sql`, sans quoi il
  échouerait (voir §4).
- **Rejeu local sur Postgres 16** ; la CI tourne sur Postgres 17.

## 1. Pour le directeur

**Ce qui change pour vous.** Jusqu'ici, quand l'argent manquait pour payer un cours, la séance attendait dans
« Finance, Paie des enseignants, Séances à décider », et c'était à vous de toucher « Réessayer la paie de cette
séance » une fois l'argent arrivé. Désormais, **dès qu'un paiement d'une famille est écrit dans l'application**,
l'application réessaie seule les séances qui attendaient l'argent, de la plus ancienne à la plus récente, tant que
l'argent suffit. Une séance payée ainsi sort de votre liste ; sa trace dit : « Paie de la séance écrite
automatiquement le 19/12/2026 à 14:05, à l'arrivée d'un paiement. » Une séance que vous avez fermée sans la payer ne
revient jamais. Si la reprise échoue, le paiement de la famille est quand même enregistré, et la séance reste dans
votre liste comme avant : le bouton « Réessayer » est toujours là.

**Les remboursements aux familles.** Un remboursement n'est jamais refusé. S'il n'y a plus assez dans l'argent des
familles, ce qui manque est pris sur l'argent libre de l'académie, et c'est écrit. Si l'argent libre ne suffit pas
non plus, le remboursement part quand même, l'argent libre devient négatif, et la somme manquante est notée comme
une somme que vous devrez remettre. Aujourd'hui, **aucun de vos écrans ne vous montre cette somme** : c'est la
question ci-dessous.

**Ce qui change pour les enseignants.** Une séance qui attendait l'argent passe d'« en attente » à « payée » sans que
personne n'ait à intervenir, dès qu'une famille paie. Elle compte dans le mois où le cours a eu lieu. L'enseignant
peut contester ce cours à partir de ce moment, jusqu'au 30e jour après la fin du mois du cours (règle inchangée) :
si l'argent arrive très tard, ce délai peut être court, ou déjà passé.

**Ce qui change pour les élèves et les familles.** Rien de visible. Un remboursement accordé part toujours.

**Ce que vous pouvez essayer, une fois installé.** Le jour où une séance apparaît dans « Séances à décider » avec « il
manque », notez-la. Saisissez ensuite le paiement d'une famille (ou attendez une recharge) : la séance doit sortir de
la liste toute seule, et l'enseignant doit la lire payée dans « Mes revenus ». Aujourd'hui, aucune séance n'attend.

**Ce que vous devez savoir.** Depuis le 1er novembre, un seul paiement de famille a été enregistré dans
l'application. Si les familles vous paient par un autre moyen sans que vous saisissiez le paiement, l'application ne
voit pas l'argent arriver, et les enseignants attendront.

**Ce que vous devez décider.** Où voulez-vous voir une somme que vous devez remettre après un remboursement plus
gros que l'argent disponible ? Proposition : une ligne dans la même liste « Séances à décider », avec le montant et
la famille, qui se ferme quand vous avez remis l'argent.

## 2. La chaîne (un seul corps)

### 2.1 L'argent arrive : la paie repart seule

| Maillon | Avant H16-BIS | Après H16-BIS | Preuve |
| :--- | :--- | :--- | :--- |
| Geste | une recharge confirmée, un paiement saisi par la direction (`enregistrer_paiement`, `finance_validation_decider`), un crédit rendu après un remboursement refusé (H1-TER), une entrée reprise par la reprise groupée, une correction à la baisse | inchangé | — |
| Écriture | une entrée dans les fonds clients engagés (`tresorerie_mouvements`, hors transfert interne) | inchangé ; puis, dans la même transaction, le déclencheur `tresorerie_mouvements_h16bis_reprise` appelle `private.h16bis_reprendre_paies` | s31, s32-s34 |
| Ordre | — | sous le verrou de la caisse : séances dont la cause en cours est « fonds insuffisants », sans ligne abandonnée, triées par heure de début (l'ordre de « Séances à décider ») ; arrêt à la première qui manque encore d'argent | s32, s33, s34 |
| Calcul | `public.paie_seance_reprendre` (bouton) appelle `private.h1s_traiter_seance` | la reprise appelle la même `private.h1s_traiter_seance` (aucun second circuit), donc `remuneration_due_seance`, `pai_due_seance`, le plancher de H16 et le prorata de H13 | s31-s34, s38 |
| Objet (la file) | la ligne se ferme : « Paie de la séance écrite. », par la personne qui a touché le bouton | la ligne se ferme : `traite_systeme` « reprise automatique (H16-BIS) », `traite_par` vide, `traite_motif` « Paie de la séance écrite automatiquement le JJ/MM/AAAA à HH:MI, à l'arrivée d'un paiement. » (heure du fuseau comptable) | s31, s34 |
| Audit | — | une ligne `tresorerie_seance_reprise_auto` par séance payée (montant, devise, mouvement d'origine) | s31 |
| Ce que voit la direction | la séance dans « Séances à décider » | la séance en sort | s31 |
| Ce que voit l'enseignant | « Due, versement en attente » | la séance payée, dans le mois du cours | s31 |
| Échec | — | une séance en panne garde sa cause et la reprise passe à la suivante ; un échec de toute la reprise est rattrapé : l'entrée d'argent reste écrite | s37, s38 |
| Ligne abandonnée | ne se rouvre pas | ne se rouvre jamais ; une séance qui a une ligne abandonnée n'est jamais payée seule | s35, s36 |
| Réglage | — | aucun : la règle est décidée par le pilote ; aucun réglage existant n'en parle (relu dans `app_config`), aucun n'est créé | — |

Une erreur d'affichage possible, déjà couverte : si la direction touche « Réessayer » au moment où la reprise vient
de payer la séance, le serveur répond que la séance n'attend plus, et l'écran affiche « Cette séance n'attend plus de
décision : elle vient d'être réglée. Revenez à la liste pour la relire. » (texte existant, aucun changement d'écran).

### 2.2 Un remboursement sort de la caisse : sous le plancher et le verrou

| Maillon | Avant | Après | Preuve |
| :--- | :--- | :--- | :--- |
| Geste | un remboursement confirmé (`fac_rendre_commande`, `remboursement_evenement_stripe`, `remboursement_echec_stripe`) | inchangé | — |
| Écriture | `public.x217_alimenter_wallet_entry` : une sortie des fonds clients engagés, sans verrou, même caisse vide | même fonction, branche remboursement : sous le verrou de la caisse (celui de la paie), `private.h16bis_couvrir_remboursement` ; si la caisse ne suffit pas, le complément est pris sur la trésorerie libre (un transfert interne, règle `h16bis_complement_remboursement`, motif et note) ; puis la sortie | remboursements 6.1, 6.2 |
| Trésorerie libre insuffisante | — | le remboursement n'est jamais refusé : tout le complément est pris, la trésorerie libre passe sous zéro du manque ; le manque est écrit dans la note du transfert (« il manquait N à la trésorerie libre, somme à reprendre par la direction »), dans l'audit `tresorerie_remboursement_manque`, et dans une NOTICE | remboursement 6.3 |
| Paie suivante | — | une trésorerie libre sous zéro ne paie jamais une séance (`private.h16_couvrir` ne prend que sa part positive) | 6.3 |
| Reprise sans taux de change | `public.x217_alimenter_wallet_entry_reprise` : sortie sans plancher | le même plancher, la même règle ; une sortie déjà écrite ne se recouvre pas | 6.4 |
| Caisse | pouvait passer sous zéro | jamais sous zéro (témoin à chaque écriture du scénario) | §7 du scénario |
| Validation du remboursement (source, montant) | inchangée | inchangée (un remboursement au-delà du paiement d'origine reste refusé) | 6.3 |

### 2.3 Une séance du mois dernier payée ce mois-ci (point 3, règle inchangée)

- **Mois de paie** : la paie est datée de la fin du cours (`pai_due_seance` écrit `survenu_le` à la fin de la
  séance) ; `private.h13_mois_paie` lit cette date : la paie compte dans le **mois du cours**, pas dans le mois où
  l'argent est arrivé. Le relevé (`pai_releve_seances`) la place dans le mois du cours et plus dans le mois courant ;
  « Mes revenus » de l'enseignant pour ce mois la montre payée. Prouvé (s31).
- **Contestation** : fermée tant que la séance attend (`h13_en_file`), elle s'ouvre au paiement et se ferme le
  `paie.contestation_jours` (30) jours après la fin du mois du cours (`h13_contestation_dernier_jour`). Pour un cours
  du mois dernier payé le 19/12, le dernier jour est le 30/12 ; pour un cours plus ancien, le délai peut être déjà
  passé : l'enseignant ne peut alors plus contester ce cours. Prouvé (s31).
- **Versement** (lu dans le code, non prouvé ici) : le fichier de versement d'un mois (`versement_export_wise`)
  calcule le reste dû (dû du relevé du mois moins déjà versé) ; une paie arrivée après le fichier du mois n'apparaît
  qu'en refaisant le fichier de ce mois, comme « reste ». L'alerte « versement manquant »
  (`as_paie_versements_manquants`) ne regarde que le mois précédent et seulement un enseignant sans aucun versement :
  une paie tardive dans un mois déjà en partie versé, ou plus ancien, ne déclenche aucune alerte. La retenue d'un
  cours (`paie_retenir_cours`) est refusée si le mois est déjà versé. Règle inchangée ; à décider à part si le
  directeur veut qu'une paie tardive compte dans le mois où elle est écrite.

## 3. Migration

`supabase/migrations/20261220900000_h16bis_reprise.sql` : ASCII, 0 `DROP`, 0 `DELETE`, 0 `TRUNCATE`, aucune ligne
existante modifiée ni ajoutée à l'installation, aucune contrainte touchée. Rejouable (appliquée deux fois de suite
sans erreur).

1. Préflight : tables et dépendances de H16-CAISSE présentes (colonne `fonds_constate_le`, cause
   `fonds_insuffisants`, verrou de la caisse dans `h16_couvrir`) ; chaque fonction remplacée porte le corps relu
   (`md5(prosrc)`) ou déjà la marque H16-BIS.
2. `private.h16bis_couvrir_remboursement(bigint, text)` (nouvelle).
3. `private.h16bis_reprendre_paies(uuid, text)` (nouvelle, `lock_timeout` 5 s) et `private.h16bis_apres_entree()`
   (nouvelle, fonction du déclencheur) ; déclencheur `tresorerie_mouvements_h16bis_reprise` (nouveau, après
   insertion, entrées des fonds clients engagés hors transfert interne).
4. `public.x217_alimenter_wallet_entry()` et `public.x217_alimenter_wallet_entry_reprise(bigint)` remplacées en entier
   depuis leur dernier corps (`20261012120101`, jamais remplacé depuis) : seule la branche remboursement change.
5. Droits : propriétaire `postgres`, `REVOKE ALL` de `PUBLIC`, `anon`, `authenticated`, `service_role`, `agent_ro` sur
   les cinq fonctions ; aucun `GRANT`.
6. Postflight : déclencheurs actifs, marques présentes, droits prouvés par `has_function_privilege`,
   `SECURITY DEFINER` et `search_path` vide.

Aucune fonction du remplacement, de la présence, des notifications, ni `private.pai_due_seance`, ni les fonctions de
partage au prorata de H13 ne sont remplacées (le brief l'interdit ; le lot n'en a pas eu besoin).

### Fonctions remplacées : empreintes

| Fonction | `md5(prosrc)` avant (base neuve = production, lu le 19/12) | `md5(prosrc)` après (local) |
| :--- | :--- | :--- |
| `public.x217_alimenter_wallet_entry()` | `19c1b7d5707e6f344d7837145d0e4363` | `ac319a9bf75a3383db7c42371f21f783` |
| `public.x217_alimenter_wallet_entry_reprise(bigint)` | `c42a0788394bcc9429664b2ccc44a0b0` | `b741e50ca4f23db625e5367e6f4083df` |

Fonctions nouvelles, `md5(prosrc)` après (local) : `private.h16bis_couvrir_remboursement(bigint,text)`
`a4623897b8c0233175040bbca8c423ab`, `private.h16bis_reprendre_paies(uuid,text)` `e9dc38cece07503eee3a5e30967a90f9`,
`private.h16bis_apres_entree()` `542fdb4e89e349109938f97aeab4bd0e`. Droits après : `{postgres=X/postgres}` pour les
cinq. Fichier de migration : `md5` `d4c9c9b2374dc6385cd401f51e44908e`.

Dépendances appelées sans être remplacées, lues en production le 19/12 et identiques à la base neuve de `main` :
`private.h16_couvrir` `c797b4540fa9aac656d9f467de8635d6`, `private.h1s_traiter_seance`
`b84b4fbb9e8e47b4236aa1e780ea4567`, `private.h16_fonds_actuel` `8fb031ce801ff045bc142ae34ad44ac0`.

## 4. Preuves locales

Base neuve Postgres 16 : `stub_auth.sql`, puis les 775 migrations de la branche dans l'ordre, puis chaque scénario
nommé dans `.github/workflows/ci.yml` dans l'ordre, puis les scénarios de paie et de caisse hors CI, puis celui du
lot. Résultat du 19/12 : **287 scénarios, 0 échec** (284 de la CI dans l'ordre de `ci.yml`, dont
`scenarios_h16_caisse.sql` modifié ; 2 hors CI : `scenarios_point_de_seance_paie.sql`, `scenarios_reglages_paie.sql` ;
puis `scenarios_h16bis_reprise.sql`).

`scenarios_h16bis_reprise.sql` (tout annulé à la fin) :

- s31 (mois dernier) : la paie attend ; une famille paie 1,90 $ : l'encaissement est écrit, la paie de 190 s'écrit
  seule, la ligne le dit, une ligne d'audit ; la paie compte dans le mois du cours ; la contestation s'ouvre jusqu'au
  30e jour après la fin de ce mois ; la séance sort de la liste de la direction ; l'enseignante ne lit plus d'attente.
- s32, s33, s34 : 2,50 $ arrivent : s32 payée, s33 manque encore de 130, arrêt ; s34 (50, plus récente) n'est pas
  essayée ; 1,80 $ arrivent : s33 puis s34 payées ; rejouer n'écrit rien de plus.
- s35 abandonnée : ne se rouvre jamais ; s36 (une ligne abandonnée, une ligne d'argent ouverte) : jamais payée seule,
  reste devant la direction.
- s37 : panne simulée de l'écriture de la paie : le paiement et son encaissement restent écrits, la séance garde sa
  cause ; la panne passée, le bouton de la direction la paie.
- s38 : la reprise entière échoue (fuseau comptable illisible) : le paiement reste écrit ; l'argent suivant la paie.
- Remboursements : la caisse suffit ; la trésorerie libre complète (5 $ pris, transfert avec motif et note) ; la
  trésorerie libre ne suffit pas (remboursement écrit, caisse à zéro, trésorerie libre à -7 $, manque de 7 $ écrit en
  note et en audit) ; une trésorerie libre négative ne couvre aucune paie ; un remboursement trop gros reste refusé ;
  un remboursement en euros sans taux attend, puis sa reprise suit le même plancher ; la reprise groupée de la
  direction ferme les lignes sans rien écrire deux fois.
- Témoin : après chaque écriture de la trésorerie, les fonds clients engagés ne sont jamais sous zéro.
- Droits : les cinq fonctions ne s'exécutent ni pour `anon`, ni `authenticated`, ni `service_role`, ni `agent_ro` ;
  `anon` et la direction sont refusés (42501) s'ils les appellent.

**Ancien scénario modifié** : `supabase/tests/scenarios_h16_caisse.sql` (**dans la CI**). Il prouve le bouton « Réessayer la
paie » à la main après l'arrivée de l'argent ; avec ce lot, l'arrivée de l'argent paie déjà la séance et le bouton
répond « la séance n'attend plus » (vérifié : la version d'avant échoue à sa ligne 382 sur
`decision_tresorerie_introuvable`). Modification : la reprise automatique est coupée pour ce seul scénario (dans sa
transaction, annulée à la fin, seulement si le déclencheur existe) ; il prouve toujours le bouton, qui reste le
recours quand la reprise a laissé une séance. Ses assertions ne changent pas.

## 5. Proposition non codée : la somme à reprendre après un remboursement

Ce qu'il faudrait pour que la direction voie le manque d'un remboursement là où elle voit déjà ses sommes :

1. une migration qui réécrit `tresorerie_a_reprendre_fonds_check` (et `tresorerie_a_reprendre_raison_check`) pour
   accepter une cause « remboursement_manque » sur une ligne de type `remboursement` (réécriture de contrainte : seule
   exception admise par `supabase/CLAUDE.md`, mais interdite par ce brief) ;
2. `private.h16bis_couvrir_remboursement` y écrirait une ligne (montant du manque, famille, date) au lieu de la seule
   note ;
3. `paie_seances_a_regler` (ou une liste voisine de la page Finance) montrerait ces lignes avec la phrase « Remboursement
   de 12,00 $ à (famille) le … : il manquait 7,00 $ dans l'argent libre ; somme à remettre. » et un geste « J'ai remis
   la somme » qui ferme la ligne en l'écrivant ;
4. reprise unique de l'existant : aucune (aucun remboursement passé n'a eu de manque, aucun n'avait de plancher).

Reprise unique de la file existante des paies : inutile en production aujourd'hui (aucune séance n'attend, lu le
19/12) ; de toute façon, le premier paiement qui arrive après l'installation réessaie toutes les séances qui
attendent, les plus anciennes d'abord.

## 6. Fichiers

- `supabase/migrations/20261220900000_h16bis_reprise.sql` (nouveau)
- `supabase/tests/scenarios_h16bis_reprise.sql` (nouveau, hors CI, au pilote)
- `supabase/tests/scenarios_h16_caisse.sql` (dans la CI ; reprise automatique coupée pour ce scénario, §4)
- `docs/current/HARMONISATION-2026-12-17/H16BIS-REPRISE.md` (ce compte rendu)
- `docs/current/HARMONISATION-2026-12-17/H16-CAISSE.md` (deux lignes de son §0 renvoient ici)
- `docs/current/REGISTRE-LOTS.md` (ligne H16-BIS du 19/12)

Aucun fichier Dart : aucun texte de la direction ne change (le refus 22023 d'un bouton qui arrive trop tard est déjà
dit par un texte existant).
