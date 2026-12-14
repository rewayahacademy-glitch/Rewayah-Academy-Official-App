# FINITIONS-MANQUES (14/12/2026) : les suites non bloquantes de #962 et #960

**État : codé, non prouvé.** Aucune migration. « Fait » ne se dira qu'après la preuve du directeur en production.

## 1. « Relancer la famille » (#962) : une ligne sans geste possible le dit

Avant : pendant la lecture de `relance_manques_eleve`, après un échec de cette lecture, et hors connexion sans fiche
lue, la ligne « Le dossier d'inscription n'est pas terminé » n'avait ni bouton ni phrase.

| État | Ce que dit la ligne | Geste |
| :--- | :--- | :--- |
| Lecture en cours | « Lecture en cours : le bouton apparaîtra si la famille peut être relancée. » | Aucun |
| Lecture en échec | « La relance n'a pas pu être lue : on ne sait pas encore si la famille peut être relancée. » | « Réessayer » : relit seulement, n'écrit rien |
| Hors connexion, rien de lu | « La famille pourra être relancée quand la connexion reviendra. » | Aucun |
| Hors connexion, fiche lue | La dernière relance (« Famille relancée par X, le … ») reste, et la même phrase remplace le bouton | Aucun |

Hors connexion, les lignes « photo » et « classe » du volet et du dossier disaient « Ce geste n'est pas ouvert à votre
compte. », ce qui était faux : elles disent maintenant « Ce geste sera possible quand la connexion reviendra. »

## 2. Placement par paquets (#960)

- Les élèves du paquet que le serveur refuse en entier ne sont plus dits « Pas envoyé » : ils sont partis. Leur ligne
  dit « Refusé avec le paquet : rien n'a été placé, il attend toujours une classe. », et le bilan les compte à part
  (« 50 élèves ont été refusés avec leur paquet : ils attendent toujours une classe. »). Seuls les paquets d'après
  restent « Pas envoyé », et aucun n'est « Résultat inconnu ».
- La ligne d'un élève (« Eleve 51 : … ») suit la langue : en arabe, ni espace insécable ni deux-points à la française,
  le prénom et le résultat isolés par U+2068 et U+2069. Le même gabarit sert au résultat du panneau de décision.

## 3. Ce qui n'est pas fait

- La notification `famille_manques` reçue par un élève adulte autonome parle encore de lui à la troisième personne. Les
  autres notifications distinguent l'élève lui-même par une `portee` posée par le serveur (`soi`, `foyer`) ;
  `private.ge_notifier_famille` envoie les mêmes `params` au tuteur et à l'élève adulte, sans `portee`. Le corriger
  demande une migration : hors de ce lot.

## 4. Captures (R3)

Polices réelles, données fictives (« Famille Exemple », « Eleve n »), largeurs 390 et 1280, français et arabe.

| Fichier | Produit par | Ce qu'il montre |
| :--- | :--- | :--- |
| `finitions_relance_lecture_{fr,ar}_{390,1280}.png` | `test/features/admin_eleves/manques_gestes_test.dart` | Le volet, lecture de la relance en cours |
| `finitions_relance_echec_{fr,ar}_{390,1280}.png` | idem | Lecture en échec, la phrase et « Réessayer » |
| `finitions_relance_hors_ligne_{fr,ar}_{390,1280}.png` | idem | Hors connexion : les trois lignes disent la connexion |
| `finitions_paquet_haut_{fr,ar}_{390,1280}.png` | `test/features/admin_inscriptions/inscriptions_page_test.dart` | 101 élèves, second paquet refusé en entier : le bilan et la raison de l'arrêt |
| `finitions_paquet_bas_{fr,ar}_{390,1280}.png` | idem | Le bas du même bilan : les derniers « Refusé avec le paquet », puis le seul « Pas envoyé » |

Commande : `CAPTURE_DIR=<ce dossier> flutter test --no-pub <fichier> --plain-name "captures finitions"` (relance) et
`--plain-name "captures FINITIONS-MANQUES"` (paquets). Une capture prouve le rendu d'un état simulé, pas le geste en
production.
