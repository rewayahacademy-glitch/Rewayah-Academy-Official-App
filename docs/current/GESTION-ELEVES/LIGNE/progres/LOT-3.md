# LOT 3 : page Élèves, une liste par situation (13/12/2026)

Branche `claude/lot3-eleves-1214`. Plan maître §2 ; inventaire `INVENTAIRE-ACTIONS-2026-12-13.md`, lignes 9, 11 à
18, 20 à 24, 49, 65, 72, 73, 80, 84, 86, 90. Migration `20261213420000_lot3_eleves_situations.sql`, **non installée en
production** (le pilote l'installe après fusion). Rien n'est prouvé en production.

## Ce qui est faux, non prouvé ou pas fait

1. **Rien n'est prouvé par le directeur en production.** Tests locaux et Postgres nu seulement.
2. **Ligne 12, à moitié** : le pays est écrit en toutes lettres dans la ligne d'identité et l'heure chez la famille
   est dans le volet ; **le drapeau du dossier n'est pas fait** (la famille ne dit pas encore au client si son fuseau
   est confirmé : montrer le fuseau de Paris par défaut comme « France » serait faux). Le pays est tu tant que le
   fuseau n'est pas confirmé.
3. **Ligne 13 (« Détails » fermé par défaut) : pas faite** (dossier, hors du volet).
4. **Ligne 14 (« Tout lire ») : pas faite.**
5. **Ligne 49, à moitié** : la recherche de la liste cherche nom, e-mail, matricule et, avec la capacité
   `eleves.voir_contact`, le téléphone (4 chiffres au moins, côté serveur). La recherche générale aux résultats groupés
   (#347, #351, #361) n'est ni relue ni changée.
6. **Lignes 65 et 72, à moitié** : la liste « À placer » (admis sans classe et sans demande vivante) et son nombre
   existent, dans la page, le tableau de bord et le résumé du matin ; **la relance groupée n'est pas faite** (aucun
   geste de groupe nouveau).
7. **Ligne 86, à moitié** : pages de 50 côté serveur (déjà là), filtres, « Mes dossiers », 10 lignes entières à 1280,
   1366 et 1440 x 900 ; **pas de vues enregistrées, pas de colonne ni de filtre « Qui s'en occupe »** (le volet dit
   « Suivie par … »), seul geste de groupe : celui qui existait.
8. **Ligne 90 (ménage des pages en double) : pas faite.** Aucune page supprimée ; aucune page créée (le volet est un
   panneau, pas une page).
9. Le volet s'ouvre par `?volet=<id>` mais l'adresse n'est pas réécrite quand on touche une ligne.
10. Au téléphone, la ligne d'identité (âge, langue, pays) n'est que dans le volet.
11. `scenarios_lot3_eleves.sql` n'est pas nommé dans `.github/workflows/ci.yml` (zone interdite).
12. `scenarios_cy_s2` (mesure K, 2 s) dépasse aussi sur une copie de la base **sans** cette migration (8,5 s) :
    lenteur de l'environnement local, pas de la migration ; aucune fonction qu'elle change n'est appelée par
    `demande_creneau_direction`. À remesurer en CI.

## Ce qui est fait (présent dans le code, testé localement)

| Ligne | Quoi | Où | Test |
| :--- | :--- | :--- | :--- |
| 9 | Ligne d'identité : âge (« environ »), langue, pays | `libelles_eleves.dart` `ligneIdentite`, liste et volet | `LOT 3 : une liste par situation` |
| 11 | Langue en toutes lettres, un code inconnu est tu | `nomLangueConnu` | idem |
| 15 | Photo cliquable, en grand | `volet_eleve.dart` | idem |
| 16 | Phrase d'état du serveur, la même dans la ligne, le volet, le dossier | `phraseEtat`, `tete_dossier.dart` | idem |
| 17 | Ce qui manque, chaque manque avec son geste | `volet_eleve.dart` | idem |
| 18, 84 | Journal de la famille en mots (`libelleGeste`), date et heure dans le dossier | `famille_page.dart`, `fiche_eleve_direction_page.dart` | page Famille |
| 20, 21 | Sept situations, leurs nombres (hors comptes de test), la situation sur la ligne | `eleves_page.dart`, `ge_compteurs_situations` | scénario P1-P3 |
| 22, 23 | « Élèves : à faire aujourd'hui » au tableau de bord | `tableau_de_bord_page.dart` | `tableau_de_bord_test.dart` |
| 24 | Résumé du matin : à placer et bloqués | `cy_tache_horaire`, `contenu_notification.dart` | scénario P7, `textes_creneaux_test.dart` |
| 73 | Fuseau à confirmer : filtre, manque du volet, diagnostic | `ge_fuseau_a_confirmer` | scénario P5 |
| 80 | Filtre « Suivi » : absences répétées, séances à rattraper | `eleves_page.dart` | idem |

Captures : `docs/current/captures/E2E/LOT3-ELEVES/` (390, 1280, 1440, polices du dépôt).
