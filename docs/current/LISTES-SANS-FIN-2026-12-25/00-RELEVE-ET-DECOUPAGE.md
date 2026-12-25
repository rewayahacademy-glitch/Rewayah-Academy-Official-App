# Les listes sans fin (25/12/2026)

Ordre du directeur, 25/12/2026, sur la page Historique de la famille : « la forme de cette page-là est une bombe à
retardement parce qu'elle ne se finit jamais. […] Et c'est presque partout sur cette interface. »

La règle est écrite dans `DECISION-LISTES-2026-10-23.md`, §5 quinquies. Ce document dit où elle n'est pas tenue, ce que
la personne voit aujourd'hui, et dans quel ordre on corrige. Une ligne sort d'ici quand sa correction est en production.

## Deux défauts différents

- **La liste sans fin** : tout est demandé et tout est affiché. La page s'allonge à chaque cours.
- **La coupe muette** : la lecture s'arrête à 50, 100 ou 200 lignes et l'écran ne le dit pas. La personne croit avoir
  tout vu. C'est le plus trompeur des deux.

Un troisième vient s'y ajouter : le serveur ne rend jamais plus de 1 000 lignes d'une table, d'une vue ou d'une fonction
à lignes (`supabase/config.toml`, `max_rows`). Une liste « sans limite » est donc elle aussi coupée sans le dire. Une
fonction qui rend un seul objet n'est pas concernée.

## Ce que donne une année de cours (essai, trois enfants)

Mesuré sur des écrans d'essai, téléphone de 390 points de large, 457 cours :

| Page | Avant | Par mois (validé par le directeur, 25/12) |
| :--- | :--- | :--- |
| Famille, à l'ouverture | 9,8 hauteurs d'écran, 20,2 en ouvrant tout | 1,9, quel que soit le nombre de cours |
| Élève | 32,9 | 1,5 |
| Adulte | 13,2 | 0,9 |

Le nombre de cours affiché devient faux : la famille lit 67 cours pour un enfant qui en a 153, parce que l'écran compte
les lignes reçues.

## Relevé

« Coupe muette » : s'arrête sans le dire. « Sans fin » : tout est lu, tout est affiché.

| Qui | Écran | Aujourd'hui | Où | Point |
| :--- | :--- | :--- | :--- | :-: |
| Famille, élève, adulte | Historique des cours | Sans fin par paquets, puis coupe à 200 | `suivi_foyer_page`, `suivi_eleve_page`, `historique_seances_adulte_page` | 11, 12 |
| Famille | Observations | Coupe muette à 200 visites ; « Période » ne cherche que dans ces 200 | `suivi_foyer/observations_page.dart`, `historique_observations_supabase.dart` | 3 |
| Famille | Messages de l'académie | Coupe muette à 20, compteur compris | `carte_messages_academie.dart`, `messages_academie_supabase.dart` | 4 |
| Famille, élève, enseignant | Annonces de la classe | Sans fin | `com_annonces/annonces_de_classe.dart`, `com_annonces_de_classe` | 4 |
| Enseignant | « À terminer » | Points coupés à 200, cahiers sans fin, aucun total ; au-delà de 200 points, une séance passe pour un cahier | `journee/journee_page.dart`, `points_seance_a_faire`, `mes_rapports_en_attente` | 5 |
| Direction | Courriels | Coupe muette à 100 | `admin_courriels/courriels_page.dart`, `admin_courriels_lister` | 6 |
| Direction | Qualité | Tout est demandé, la plus ancienne d'abord : au-delà de 1 000 lignes, les plus récentes manqueraient. Une séance dont le point est écrit y compte « rapport manquant » | `admin_pedagogie_qualite/qualite_page.dart`, `anomalies_qualite` | 7 |
| Contrôleur | Rapports | Sans fin | `controleur/historique_controleur_page.dart`, `controleur_lister_rapports` | 8 |
| Contrôleur | Échanges | Sans fin, tous les messages de tous les fils d'un coup | `controleur/echanges_controleur_page.dart`, `controleur_lister_fils` | 8 |
| Famille, élève adulte | Mouvements | Coupe muette à 50 | `foyer/fiche/mouvements_page.dart`, `mouvements_profil_foyer`, `mes_mouvements_eleve` | 9 |
| Famille | Paiements | Coupe muette à 200 | `compte/paiements_page.dart`, `paiements_foyer` | 9 |
| Direction | Séances à reprogrammer | Coupe muette à 100 | `admin_planning/section_seances_reportees.dart`, `lister_seances_reportees` | 10 |
| Direction | Suppressions | Coupe muette à 200 | `admin_suppressions/suppressions_page.dart`, `demandes_suppression_lister` | 10 |
| Direction | « À valider » (finance), évaluations, avis | Sans fin | `a_valider_page.dart`, `evaluations_page.dart`, `avis_page.dart` | 10 |

Relevées aussi, sans point attribué, parce qu'aucune n'approche de sa limite : notifications (100 non lues, 50
« À faire »), questions posées à Praxis (100), objectifs (50), enseignants possibles pour un créneau (20), journal d'une
famille (20), comptes rendus d'un élève (200), versements d'un enseignant (sans limite), dossiers à valider (page
suivante par curseur, mais aucun total). Celles qui se coupent sans le dire sont comptées comme dettes dans
`tool/listes_bornees.txt`.

Déjà bien faites, à prendre pour modèle : `nos_enseignants_page`, `admin_classes/classes_page`, `inscriptions_page`,
`comptes_page`, `messages_page` (toutes avec `PiedDeListe`), et les notifications lues (« Voir plus »).

## Découpage

Un commit par point, dans cet ordre (pilote, 25/12) : 1, 2, 11, 12, 7, 3, 4, 5, 6 dans une demande ; 8, 9, 10 dans une
seconde.

| Point | Ce qui change | État |
| :-: | :--- | :--- |
| 1 | La règle vaut pour tous les rôles ; l'essai qui refuse une nouvelle coupe muette | Relue par le pilote le 25/12 |
| 2 | La lecture d'un mois et le nombre de cours par enfant, côté serveur ; les vues lentes corrigées. Aucun effet à l'écran, sinon la vitesse | Écrit et essayé, à installer |
| 3 | Observations de la famille | À faire |
| 4 | Annonces de la classe, puis messages de l'académie | À faire |
| 5 | « À terminer » de l'enseignant | À faire |
| 6 | Courriels de la direction | À faire |
| 7 | Qualité : les plus récentes d'abord, et plus de faux « rapport manquant » | À faire après 11 et 12 ; ce qui en dépend est dit au pilote |
| 8 | Rapports et échanges du contrôleur | À faire |
| 9 | Mouvements et paiements de la famille | À faire |
| 10 | Séances à reprogrammer, suppressions, « À valider », évaluations, avis | À faire |
| 11 | Le mois chez la famille | Validé par le directeur le 25/12, à faire après le point 2 |
| 12 | Le mois chez l'élève et l'adulte ; « Afficher la suite » disparaît | Validé par le directeur le 25/12, à faire après le point 2 |

## Point 2 : les temps de lecture

La vue qui rend les cours demandait le rôle, le foyer et le droit du contrôleur sur chaque couple cours-élève de toute
l'académie, puis gardait ceux de la personne. Elle les demande maintenant une fois par lecture. Personne ne lit une ligne
de plus ou de moins : 64 comptes et 18 485 lignes comparés avant et après, sur des cas difficiles (élève parti, classe
fermée, remplaçant, rôles masqués, compte suspendu, direction sans seconde étape), aucune différence.

Académie d'essai d'un an : 20 classes, 3 127 cours, 12 508 présences attendues.

| Lecture | Avant | Après |
| :--- | :--- | :--- |
| Accueil d'une famille (30 jours) | 256 ms | 5 ms |
| Accueil d'un enseignant (30 jours) | 238 ms | 4 ms |
| Historique d'une famille : les cours, puis les classes | 3 164 ms, puis 3 205 ms | 8 ms, puis 7 ms |
| Historique d'une famille : les présences | 1 207 ms | 601 ms, et cette lecture disparaît aux points 11 et 12 |
| Un mois d'un enfant, présences et points compris | n'existait pas | 40 à 50 ms, au premier mois comme au dernier |
| Le nombre de cours de chaque enfant | compté sur les lignes reçues | 4 ms |

Trois fonctions neuves lisent l'historique : `historique_du_mois` (un élève, un mois), `historique_par_eleve` (les nombres)
et, en commun avec l'ancienne lecture, `private.historique_lignes`. Le scénario :
`supabase/tests/scenarios_historique_du_mois.sql`.

## Pour la suite

La leçon coloriée (cahier par élève, autre lot) s'ouvrira depuis le jour touché du calendrier (`CoursDuMois.lecon`). Le
passage lu par l'élève (support, début, fin) s'ajoute à la ligne d'un cours, dans `private.historique_lignes` : la lecture
du mois et l'ancienne le rendent toutes les deux, sans changer de forme.
