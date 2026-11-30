# Navigation en portrait : inventaire (PORTRAIT-LIENS, 30/11/2026)

Ordre du directeur (29/11/2026) : « pourquoi dans tout le système, à chaque fois, il y a des liens qui disparaissent en mode vertical, pas que les opérations ».

## Ce qui est faux, non prouvé ou bloqué

- **Non prouvé** : je n'ai pas reproduit « tous les liens d'Opérations disparaissent » sur les pages d'Opérations elles-mêmes. En démonstration, à 390 en portrait, chacune des sept pages d'Opérations montre un menu de pages qui les contient toutes. Ce que le directeur voit s'explique par deux faits prouvés ci-dessous : le menu est **replié** (une seule page visible sur sept, règle ONGLETS-1), et deux pages du domaine ne portaient **pas** la liste du domaine.
- **Bloqué / hors de cette PR** : seule la coquille de la direction (`AdminShell`) est corrigée. Les autres coquilles sont auditées par lecture, pas par un test de rendu par rôle (voir plus bas).
- **Décision à demander au directeur** : en portrait, sept pages dans un menu replié, c'est la règle ONGLETS-1 (5 sections et plus : menu déroulant). Si « tous les liens visibles » est attendu, c'est une autre règle (par exemple une page d'entrée de domaine qui liste les pages), à trancher ; je ne l'ai pas changée.

## Cause de fond (prouvée)

Au téléphone (`ChromeNavigation.barreBasse`), `AdminShell` ne pose ni panneau ni rail : la navigation de second niveau n'existe que dans le panneau, au-delà de 600 de large. Chaque page devait donc **poser elle-même** une sous-navigation (`SousNavigationDomaine`), avec **sa propre liste recopiée**. Toute page dont la liste diverge de la table du panneau (`sousLiensAdmin()`) ou qui n'en pose pas perd des liens en portrait, et les retrouve en paysage (844 de large : rail et panneau).

Preuve : le test `test/router/sous_navigation_chaque_page_test.dart`, lancé sur le code d'avant la correction (`4d0a5b5cf3`), tombait sur :

| Page, 390 portrait | Lien absent |
| :--- | :--- |
| `/admin/operations/groupes` (Classes) | « Séances reportées » (la page lisait `pagesOperations()`, qui retire toute adresse à requête) |
| `/admin/operations/communications` (Opérations) | **toutes** les pages d'Opérations (la page ne montrait que Annonces et Messages) |

(Les cas Finance et Configuration qui tombaient aussi dans la première passe venaient de mon harnais, interrupteurs de Finance fermés en démonstration : pas comptés.)

Lot qui a introduit la régression : la pose page par page date de NAV-SOUS-LIENS (14/11/2026) ; V1-MENAGE (#753) a ajouté `SousNavigationDuDomaine` sur cinq pages seulement et son test ne mesurait que la **page d'entrée** de chaque domaine.

## Correction (direction)

- `lib/core/admin/sous_liens_coquille.dart` : `SousNavigationCoquille`, posé par `AdminShell` au téléphone, porte la table du panneau (mêmes interrupteurs) et l'adresse courante ; `domaineDe` rend les pages du domaine (ou des deux domaines qu'une page réunit).
- `lib/core/widgets/sous_navigation_domaine.dart` : sous cette coquille, la liste de la coquille remplace la liste recopiée par la page. Une seule source. À 1440, rien ne change (le panneau couvre, la page ne répète pas).
- `lib/features/com_annonces/administration_communications_page.dart` : au téléphone, les pages d'Opérations au-dessus de ses fonctions Annonces / Messages.
- **Non fait** : retirer les poses manuelles dans une quarantaine de pages (elles passent maintenant leurs onglets pour rien). Ce n'est pas faisable sans les sortir de `PageShell.entete` (la sous-navigation défile avec la page) ; lot suivant à décider.

## Table par coquille (premier niveau)

| Coquille | Rôles | Destinations à 1440 / 844 x 390 / 390 portrait | Verdict |
| :--- | :--- | :--- | :--- |
| `NavShell` (`nav_shell.dart:144`) | élève, élève adulte, tuteur, enseignant, contrôleur, comptable | une seule liste (4 au plus) pour barre basse, rail et barre latérale : identique à toutes les largeurs. Seul le Mode Accessibilité retire les destinations `essentielle: false` (aucune aujourd'hui) | voulu, par construction ; non testé au rendu dans cette PR |
| `AdminShell` direction | admin | à 1440 et 844 : panneau ou rail avec les sous-liens ; 390 : tiroir des domaines, sous-liens par la page | **corrigé** |
| `AdminShell` bureau restreint, associé | collaborateur invité, associé | table filtrée par capacités (`sousLiensDuBureau`, `sousLiensDeLAssocie`) et `PagesOuvertesCoquille` | la coquille de téléphone lit maintenant la même table filtrée ; **non testé par rôle** |
| Candidat | candidat enseignant | parcours à écrans propres, sans coquille de domaine | non audité |
| Comptable, second niveau | comptable | onglets dans la page (`SousNavigationDomaine.depuis`), toutes largeurs, sans panneau | voulu |

## Endroits où quelque chose n'existe qu'au-delà d'une largeur

Relevé par lecture des `if (bureau)` des pages de la direction. Il y a 154 usages de `Gabarit.*` dans `lib/` ; **seuls ces huit ont été lus**, le reste n'est pas audité.

| Fichier:ligne | Ce qui dépend de la largeur | Verdict |
| :--- | :--- | :--- |
| `admin_eleves/eleves_page.dart:428` | menus de filtres sur la ligne du titre au bureau | voulu : au téléphone ils sont dans `_commandes` |
| `admin_groupes/groupes_page.dart:407` | bascule des filtres et « Nouvelle classe » dans le titre au bureau | voulu : au téléphone, recherche et filtres en tête, « Nouvelle classe » flottant (ligne 499) |
| `admin_groupes/groupes_page.dart:365`, `admin_regroupements/regroupements_page.dart:364` | recherche et filtres visibles au téléphone, derrière une bascule au bureau | voulu |
| `admin_inscriptions/inscriptions_page.dart:379, 620` | recherche et filtres en panneau, colonne « Responsable » au bureau | voulu pour les filtres ; la colonne n'a pas d'équivalent en carte : **à vérifier** |
| `admin_comptes/comptes_page.dart:660` | vues sur une rangée au bureau | non vérifié côté téléphone |
| `com_annonces/administration_communications_page.dart:270` | deux colonnes au bureau | voulu |
| Sous-navigation de Configuration à 1440 | garde son menu, le panneau ne porte pas la politique KYC (`app_router.dart`, NAV-SOUS-LIENS) | voulu, écarté du test à 1440 |

## Test

`test/router/sous_navigation_chaque_page_test.dart` : pour chaque domaine de `sousLiensAdmin()` et chaque page, à 390 portrait un menu de pages porte toutes les pages du domaine ; à 1440 aucun menu ne répète les pages du panneau. Il tombait avant la correction (tableau ci-dessus).
