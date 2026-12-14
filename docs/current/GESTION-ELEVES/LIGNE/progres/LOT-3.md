# LOT 3 : page Élèves, une liste par situation (13/12/2026)

Branche `claude/lot3-eleves-1214`. Plan maître §2 ; inventaire `INVENTAIRE-ACTIONS-2026-12-13.md`, lignes 9, 11 à
18, 20 à 24, 49, 65, 72, 73, 80, 84, 86, 90. Migration `20261213420000_lot3_eleves_situations.sql`, **non installée en
production** (le pilote l'installe après fusion). Rien n'est prouvé en production.

## LOT 3B (13/12/2026), branche `claude/lot3b-eleves-1214`, empilée sur `claude/lot3-eleves-1214`

Migration `20261213430000_lot3b_eleves_relance_vues.sql` (après `20261213420000`), **non installée en production** ;
scénario `supabase/tests/scenarios_lot3b_eleves.sql` (R1 à R9, verts sur un Postgres nu : stub, puis toutes les migrations), non nommé dans
`.github/workflows/ci.yml` (zone interdite). Rien n'est prouvé en production.

### Ce qui reste faux, non prouvé ou pas fait après LOT 3B

1. **Rien n'est prouvé par le directeur en production** ; la migration n'est pas installée.
2. **Ligne 86** : « Qui s'en occupe » est un **filtre** (menu de l'en-tête) et une phrase du volet, **pas une colonne** :
   une colonne de plus faisait tomber la liste à 9 lignes entières à 1280 et 1366 (règle des 10 lignes). Les
   responsables proposés sont ceux des lignes déjà chargées, plus « Personne » (pas de liste de l'équipe dans ce
   menu).
3. **Ligne 90** : aucune page supprimée. Le seul double encore vivant de la zone élèves dans l'inventaire des
   surcouches, `/admin/personnes/comptes?filtre=echus`, est redirigé vers `/admin/familles?signal=acces_echu`. La page des
   reprises (`/admin/reprises`) est gardée : la liste des familles ne rend pas l'identifiant du foyer dont la reprise a
   besoin. `ComptesPage` reste pour les vues de l'équipe.
4. **Ligne 49** : la recherche générale de la direction lit désormais la même source que la liste (`lister_eleves` :
   nom, e-mail, matricule, téléphone avec `eleves.voir_contact`) ; l'arbitrage (b) du 08/11 (recherche de la direction
   par nom seulement dans la démonstration) est remplacé en production, la démonstration ne change pas.
5. **Ligne 65 : « À placer » n'est pas « admis qui n'a jamais ouvert les horaires »** : c'est « admis, sans classe,
   sans demande d'horaire vivante ». Aucune table ne garde qu'une famille a ouvert la vitrine ; un élève dont la demande
   a été fermée revient « À placer ».
6. « Envoyer les horaires » : la famille reçoit une notification dans l'application et un push, **pas de courriel**
   (`places_disponibles` fermé dans `private.notification_courriel` ; son modèle de courriel, jamais envoyé, dit encore
   « vitrine »). Le texte reprend les mots de la page de la famille, « Choisir un créneau » (jamais « vitrine » ni
   « places libres », règle ajoutée à `mots-rewayah`) : « Des créneaux sont ouverts pour {prénom} : choisissez-en
   un. » Il n'est envoyé que si `private.vitrine_pour` (la fonction même de cette page) a au moins un créneau pour cet
   élève ; sinon l'élève n'est pas relancé (refus `aucun_horaire_ouvert`, écrit au journal) et l'avis le dit. Une
   relance par élève et par jour au plus, lue au journal avant d'envoyer, le jour compté dans le fuseau de l'académie
   (`private.ge_jour`) ; scénario R8, indépendant de l'heure. L'avis compte les **familles** relancées (deux frères :
   une famille). Le push anglais de `places_disponibles` est ajouté (`supabase/functions/_shared/push/textes.ts`),
   vérifié sous Node mais **non testé avec Deno** (absent de la machine de l'agent) ; il part en production avec la
   fusion dans `main` (`deploy.yml` déploie les fonctions à chaque poussée).
7. **Le même contrôle pour l'invitation de la direction** (re-vérification du 14/12) : `inviter_vitrine` (demande
   d'avant la vitrine) et `private.cy_traiter_quota` (file du quota) envoyaient le même texte sans vérifier
   `private.vitrine_pour`. La migration les corrige par ancrage : sans créneau pour l'élève, refus
   `aucun_horaire_ouvert` écrit au journal, rien n'est envoyé, la demande reste ouverte. Préconditions md5 des corps
   actuels, calculées sur la pile reconstruite depuis `main` (Postgres nu, toutes les migrations sauf `20261213430000`),
   **à vérifier en production avant installation** : `inviter_vitrine(uuid,text,uuid)` `b9ac1adeb83253defbd6818bbd36badb`,
   `private.cy_traiter_quota(text,jsonb,uuid,uuid)` `8e3ff6b84737bd87232ee750733e94b8`. Scénario R9 ; les cas C et M de
   `scenarios_cy_s1.sql` reçoivent une classe de la catégorie de l'enfant (14/14 avec et sans la migration).
8. `scenarios_ge_socle.sql` est vert sur `main` et sur cette branche (Postgres nu) ; l'échec noté plus tôt venait de
   la base locale de l'agent, pas du code.

### Ce qui est fait dans LOT 3B (présent dans le code, testé localement)

| Ligne | Quoi | Où | Test |
| :--- | :--- | :--- | :--- |
| 12 | Pays et drapeau dans le dossier seulement si le fuseau est confirmé (`fuseau`, `fuseauAConfirmer` rendus par `dossier_eleve`) | `tete_dossier.dart` | `LOT 3B : dossier` |
| 13 | « Détails » (identité, admission) fermé par défaut, bouton « Afficher les détails » / « Masquer les détails » | `fiche_eleve_direction_page.dart` | idem, `fiche_eleve_direction_test.dart` |
| 14 | « Tout lire » / « Réduire » sous les notes et signalements longs (3 lignes) | `texte_tout_lire.dart` | idem |
| 49 | Recherche générale de la direction : nom, e-mail, matricule, téléphone selon capacité | `moteur_personnes.dart` | `livraison_production_test.dart` |
| 65, 72 | « Envoyer les horaires » : geste de groupe sur les élèves « À placer » choisis (50 au plus), jamais à l'ouverture ; « Horaires envoyés le … » sur la ligne, le volet et le dossier ; refus un par un dans l'avis | `relancer_eleves_a_placer`, `eleves_page.dart` | `eleves_lot3b_test.dart`, scénarios R1, R2, R4, R7, R8, R9 |
| 86 | Filtre « Qui s'en occupe » ; « Mes vues » : enregistrer l'onglet, les filtres et le tri (jamais la recherche), ouvrir, retirer | `ge_vues_liste`, `eleves_page.dart` | idem, scénarios R3, R5 |
| 90 | `/admin/personnes/comptes?filtre=echus` redirigé | `app_router.dart` | `test/router/menage_redirections_test.dart` |
| volet | Toucher une ligne écrit `?volet=<id>` ; fermer le volet le retire ; le retour arrière le ferme | `eleves_page.dart` | `eleves_lot3b_test.dart` |

Points du vérificateur de #951, corrigés dans la même branche : nombre entier des onglets (jamais « 9+ »), phrase
d'état tue quand elle redit la pastille, phrase d'état du serveur dans la page Famille (ligne 16), langue de cours dans
le dossier (ligne 9), justification vraie de `volet_eleve.dart`, filtres du téléphone en mode liste, dates et classe
insécables, situation (« À placer ») au lieu de la phase dans le dossier et la famille (`private.ge_situation`),
états de chargement et d'échec de « Élèves : à faire aujourd'hui ».

Captures : `docs/current/captures/E2E/LOT3-ELEVES/lot3b_*` (390, 1280, 1440).

## LOT 3 (première branche) : ce qui était faux, non prouvé ou pas fait

Les points 2 à 9 ci-dessous sont repris par LOT 3B (voir plus haut), sauf ce qui y reste ouvert.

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
