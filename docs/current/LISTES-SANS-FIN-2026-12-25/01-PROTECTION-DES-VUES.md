# Les deux vues qui protègent les cours : dossier d'installation (migration 398910)

`mes_seances_v` et `presence_seance_v` décident qui lit un cours et une présence. La migration
`20261226398910_vues_seances_droit_une_fois.sql` les rend rapides sans changer qui lit quoi. Parce que c'est une protection
d'accès, elle s'installe **seule**, à une heure calme (pilote, 25/12/2026).

**L'historique par mois ne l'attend pas.** La migration 398920 marche avec les anciennes vues comme avec les nouvelles.
Le scénario `supabase/tests/scenarios_historique_du_mois.sql` passe sur une base qui n'a que 398920, et sur une base qui a
les deux : 30 contrôles chaque fois. Sans 398910, sa dernière section la joue, puis vérifie son effet. Le mois d'un enfant se
lit en 46 à 78 ms sans 398910, 39 à 67 ms avec.

**398920 ne se rejoue pas après le cahier par élève.** Le cahier écrit les passages de chaque élève dans
`private.historique_lignes`, par-dessus elle. Rejouée ensuite, elle s'arrête avant de rien changer et le dit ; rejouée sur
elle-même, elle ne change rien. Les deux cas sont dans le scénario.

## Ce qui change

Les vues appelaient `app_role()`, `auth.uid()`, `app_household_id()`, `app_account_valid()` et
`controleur_voit_session()` sur chaque ligne de toute l'académie. Ces appels passent dans `( SELECT … )`, calculés une fois
par lecture. Trois raisons font que la règle est la même :

1. ces fonctions sont `STABLE` : une seule valeur par lecture, avant comme après ;
2. `controleur_voit_session(séance)` répond faux à qui n'est pas contrôleur : elle n'est plus appelée que pour lui ;
3. `est_du_foyer(p.id)` relisait le profil que la vue vient de joindre, non effacé : son foyer se compare directement.

Rien d'autre ne bouge : colonnes et leur ordre, jointures, droits, `security_barrier`, propriétaire.

## Empreintes (`md5(pg_get_viewdef(…))`)

| Vue | Avant, lue en production le 25/12 | Après, base d'essai (Postgres 16) |
| :--- | :--- | :--- |
| `mes_seances_v` | `d3f5f54deb032adeca94013b7a1727c6` | `964180dae6066287f847572411edbb7e` |
| `presence_seance_v` | `18a7fbc78a1b61e2ed2895e0cddf7eb2` | `d38077361d6b6dc6659417ca2062ae28` |

La migration vérifie l'empreinte d'avant et s'arrête sans rien changer si elle a bougé. L'empreinte d'après est à relever
en production juste après l'installation : une autre version de Postgres peut écrire le même texte autrement.

## La comparaison

Une académie d'essai de 20 classes et **60 jours de cours, pas un an**, et des cas difficiles : élève parti, puis revenu ; classe fermée ; cours annulé, non tenu,
sans élève ; remplaçant ; présence corrigée à la main ; élève et enseignant effacés ; rôles masqués dans la salle ; adulte
titulaire ; cours individuel ; cours effacé. Chaque compte lit les deux versions, ligne par ligne, toutes les colonnes.

| Vue | Comptes | Lignes comparées | En moins | En plus |
| :--- | :-: | :-: | :-: | :-: |
| `mes_seances_v` | 64 | 4 776 | 0 | 0 |
| `presence_seance_v` | 64 | 13 674 | 0 | 0 |

Parmi les 64 : la direction et un contrôleur, avec et sans seconde étape ; un contrôleur dont la mission est finie ; un
comptable, un associé ; des enseignants, dont un remplaçant et un effacé ; des tuteurs, dont un désactivé, un échu et un
sans foyer ; des élèves ; un agent à l'identité masquée ; un compte sans rôle ; personne ; et deux comptes qui mentent sur
leur rôle ou leur foyer.

Pour la refaire, sur une base d'essai à jour jusqu'à la migration d'avant (`comparaison-des-vues/`, trois minutes) :
`1-annee-de-cours.sql` (un an), `2-cas-difficiles.sql` (qui n'en garde que 60 jours : la comparaison lit tout, compte par
compte), `3-photo-des-vues-d-avant.sql`, la migration, `4-comparer.sql`. Les temps de lecture, eux, sont mesurés sur l'année
entière. Les dates suivent le jour de l'essai : le nombre de lignes varie un peu, jamais les deux dernières colonnes.

Sept versions fautives posées exprès sont refusées par `supabase/tests/scenarios_historique_du_mois.sql`.

## Installer

1. Relever les deux empreintes : ce sont celles d'avant, sinon s'arrêter.
2. Passer la migration, seule.
3. Relever les deux empreintes d'après.
4. Ouvrir l'accueil d'une famille, d'un enseignant et de la direction.

## Revenir en arrière

`retour-arriere-398910.sql`, prêt et essayé : aller, retour, aller. Après le retour, le texte, les options, les droits, le
propriétaire et le commentaire de chaque vue sont exactement ceux de départ. Il se rejoue sans effet, et il refuse d'effacer
un changement fait depuis dans les colonnes ou les jointures.
