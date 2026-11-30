# V1-GESTES-SUITE : progrès (29/11/2026)

Lot demandé par le pilote après deux retours de production du 29/11. Branche
`claude/student-management-redesign-c8uhaq-gestes-suite`, sur `main` d10a1172e7. Migration
`20261210198400_ge_double_bourse.sql` (numérotée après `198300`, `private.fac_emettre_facture`, d'un autre agent :
non touchée).

## Ce qui est faux, non prouvé ou bloqué

- **Rien n'est installé ni prouvé en production.** Le pilote installe la migration ; « fait » attend la preuve du
  directeur (la famille A de production : retirer le double, voir sa bourse fermée et celle du profil gardé intacte).
- **Choix fait par l'agent, à valider par le pilote : l'ordre des refus.** Si le double porte une bourse sans
  équivalent ET un autre historique (note, paiement…), le refus reste `historique_a_fusionner` (la fusion est le cas
  le plus fort) ; la bourse à reporter y figure (« Bourses ou tarifs particuliers : 1 »). `bourse_a_reporter` n'est
  rendu que si la bourse est le seul obstacle.
- **Choix fait par l'agent : une bourse « active » est une bourse non retirée** (`retiree_le` vide, la lecture de
  `public.retirer_bourse` et de l'index `bourses_eleves_une_active`), même si son dernier mois est passé. Une telle
  bourse échue sans équivalent refuse donc le geste ; la direction la retire d'abord (« Retirer la bourse »), ou la
  reporte. C'est la lecture la plus prudente de la règle du pilote ; à élargir sur sa décision.
- **Nouvelle aide privée** `private.ge_double_bourse_equivalente(p_bourse, p_garde)` : la règle en un seul endroit
  (vérification, aperçu, geste), comme `ge_double_facture_annulable`. Elle n'était pas nommée dans la consigne.
- **Fermer une bourse n'écrit pas de ligne `log_sensitive_access('bourse_retiree')`** comme `public.retirer_bourse` :
  la trace est celle du geste (journal, `private.corrections_comptes`, `avant.annule.bourses`).
- **Un retrait déjà fait avant cette migration n'a rien fermé** : son inverse ne rouvre rien (`avant.annule` sans
  `bourses`). Aucun cas en production : le seul retrait du 29/11 (17h32 UTC) visait un profil sans bourse.
- **La page Famille n'est pas l'arrivée quand le dossier n'a pas de famille connue** (`foyerId` vide, cas non vu) :
  l'écran va alors à `/admin/eleves`, sans phrase de confirmation.
- **Le scénario SQL de ce lot n'est pas rejoué par la CI** : `scenarios_ge_famille_gestes.sql` n'est pas nommé dans
  `.github/workflows/ci.yml` (zone hors du lot). Il est rejoué ici sur un Postgres 16 nu ; la CI rejoue la migration
  sur Postgres 17 (« Migrations applicables »).
- `scenarios_ge_famille_gestes.sql` : le cas « bourses » de la boucle des historiques (une bourse active seule, garde
  sans bourse) attendait `historique_a_fusionner` ; il attend désormais `bourse_a_reporter` et vit dans la section
  3 ter. C'est le changement de règle demandé, pas un test affaibli.

## 1. La bourse du double (K11 précisé par le pilote)

| Case | État | Preuve |
| :--- | :--- | :--- |
| Une bourse retirée du double ne compte pas | présent dans le code, testé localement | scénario 3 ter, « une bourse retiree du double ne compte pas » |
| Bourse active sans équivalent : refus `bourse_a_reporter` (aperçu et geste), rien d'écrit | testé localement | scénario 3 ter ; neuf cas : aucune bourse, autre nature, mois de fin ou de début non couverts, bourse retirée du gardé, pour mille plus petit, autre devise, autre montant, pour mille face à un montant |
| Bourse équivalente : aperçu possible, `boursesFermees` = 1 | testé localement | scénario 3 ter (même bourse, pour mille plus grand et mois plus larges, même montant et même devise) |
| Le geste ferme la bourse du double (`retiree_le`, `retiree_par`), jamais celle du gardé ; l'identifiant gardé dans `avant.annule.bourses` ; rejeu sans effet | testé localement | scénario 3 ter |
| L'inverse rouvre la bourse fermée, et elle seule ; pas si une autre bourse est active sur le profil (une seule active par profil) | testé localement | scénario 3 ter |
| Verrou des bourses du double et du gardé après les profils, avant la relecture de l'état ; ordre de `198200` gardé | testé localement | postflight ; scénario `verrou_bourses` ; `concurrence_ge_double_verrous.sh` : 4 cas verts, aucun interblocage |
| Écran : la ligne « Bourse du profil retiré fermée (le profil gardé a la même) » ; la phrase de `bourse_a_reporter` et pas de confirmation | testé localement | `famille_gestes_test.dart` (deux tests V1-GESTES-SUITE) ; captures `feuille_bourse_*_390` |

## 2. Jamais un dossier mort

| Case | État | Preuve |
| :--- | :--- | :--- |
| K2 réussi depuis le dossier : la feuille se ferme, l'écran va à la page de la famille, qui dit « Correction faite. … » et se relit | testé localement | `dossier_eleve_test.dart`, « K2 reussi depuis le dossier mene a la famille » ; capture `famille_apres_k2_dossier_390` et `_1280` |
| K1 réussi depuis le dossier : même arrivée | testé localement | `dossier_eleve_test.dart`, « K1 reussi depuis le dossier » |
| Un geste qui garde le dossier (K3) y reste, avec sa phrase | testé localement | `dossier_eleve_test.dart`, « un geste qui garde le dossier y reste » |
| Depuis la page Famille, la famille se relit après le geste | testé localement | `famille_gestes_test.dart`, « Ne suit pas de cours » (existant, inchangé) |
| Dossier introuvable : titre « Dossier de l'élève » (plus « Identité ») ; « Revenir aux élèves », vers `/admin/eleves` | testé localement | `fiche_eleve_direction_test.dart`, « introuvable » ; capture `dossier_introuvable_390` |

La phrase passe par `retourGesteProvider` (`lib/core/gestion_eleves/retour_geste.dart`), en mémoire seulement : la page
Famille la prend une fois ; recharger la page ne la redit pas. Sur téléphone, le retour d'un geste est désormais au-dessus
de l'arbre (il était sous l'arbre, hors de la vue d'arrivée) ; sur ordinateur, en tête de la colonne de côté.

## Empreintes md5(prosrc)

| Fonction | Avant (production, 29/11) | Après (rejeu local) |
| :--- | :--- | :--- |
| `private.ge_double_historique(uuid)` | a48fa36546e1470ceff3df41608fd4a8 | 15aeba541b4a841a115e2e8cbecf4a34 |
| `private.ge_double_verif(uuid,uuid,uuid)` | c4b7a51407ff2fb478861827f80cb67a | 4d9aef974cce47d7e1672fe95f6d411c |
| `private.ge_double_effets(uuid,uuid)` | 1f7125814343c225e62284b8bd7c1c04 | 3cdf591423596a2a99a7f9a41def58d4 |
| `public.retirer_profil_double(uuid,uuid,text,uuid)` | 629eadad6e096c05e72cdaf7bda825f6 | a8e036b26a326837da3bb8d9ae5cb765 |
| `public.retablir_profil_double(uuid,text,uuid)` | a966c279abe9ae044b74b5ea849d7e84 | e4871a8e20d4f2ac28f957f6bbd1eb1a |
| `private.ge_double_bourse_equivalente(uuid,uuid)` | (nouvelle) | 5b07ed89ce524c5acb1043700281d933 |

`public.apercu_correction` n'est pas retouchée (production 249bfd8cb72c38f31b450ac9c223db40).
