# La page des enseignants, et les drapeaux : décisions du directeur du 03/12/2026

## Les drapeaux : règle du directeur du 03/12/2026, vers 21 h 40 UTC

> « OK on va limiter un peu l'affichage des drapeaux je pense que c'est les avatars ça marche pas, il faut peut-être les
> laisser dans les détails des profils, et aussi se limiter à un seul pays (celui du fuseau horaire du user) car l'interface
> commence à être polluer. »

Elle remplace celle de 21 h 05. Donc :

- **aucun drapeau sur un avatar ni dans une liste**, aucun pays sous un nom ;
- **un seul pays, celui du fuseau horaire IANA** de la personne : un fuseau absent, générique (`UTC`, `Etc/*`) ou partagé
  par plusieurs pays ne donne aucun pays ;
- **le drapeau seulement dans le détail d'un profil**, à côté du nom du pays écrit en entier.

Un seul composant montre un pays et son drapeau : `PaysEnseignant.duFuseau(fuseau:)`
(`lib/core/widgets/pays_enseignant.dart`). Le test `test/features/drapeaux_enseignants/pays_du_fuseau_profil_test.dart`
refuse tout pays dans `AvatarNom` et n'admet `PaysEnseignant` que dans les écrans de détail qu'il nomme. L'ancienne ligne
ENS-PAYS-1 (pays déclaré sous le nom, pour tous les rôles) est retirée de l'affichage ; les données restent en base.

La session de la salle a aussi écrit `docs/current/DECISION-DRAPEAUX-2026-12-03.md` (PR #795, pas encore dans `main` au
04/12/2026). Ce document-ci garde la règle des drapeaux ci-dessus, la page des enseignants et les cartes de la vitrine.

## Ce que le directeur a dit (03/12/2026)

> « Sur la page qui montre tous les candidats, tous les enseignants, avec des infos qui permettent de les connaître. On ne
> demande plus de permission aux professeurs pour afficher ces pages dans l'application. Ils ont signé cela. Ce qui a besoin
> d'une demande après, c'est pour les afficher en dehors de l'application, sur le site internet, sur le site public. En plus,
> sur les cartes, oui, je suis d'accord, il faut afficher leurs avatars, leurs photos […]. »

Contexte : le pilote venait de déconseiller la page des enseignants comme **ce que la famille choisit** (éparpillement, choix
d'une personne au lieu d'une classe, contraire au choix d'une classe déjà créée), et de la proposer comme **preuve** que les
enseignants existent. Le directeur a validé la proposition : la famille choisit toujours une classe ou une place ; la page fait
connaître les enseignants.

## Les règles

1. **Page des enseignants, dans l'application** : tous les enseignants recrutés et tous les candidats en cours (ni refusés, ni
   retirés), avec ce qui permet de les connaître. **Aucun accord demandé** pour l'affichage dans l'application.
2. **Hors de l'application** (site public) : l'accord reste obligatoire. Il existe déjà : `accords_publication`
   (CAND-PHOTO, 06/11/2026, nom, photo et pays sur le site public).
3. ~~**Vérité** : un candidat sans entretien n'est pas présenté comme un enseignant de l'académie ; la page distingue les deux.~~
   **Remplacée par le directeur, 04/12/2026** : « ces personnes ne sont pas à recruter, elles sont déjà recrutées » ;
   « recrutement » est un terme interne à la direction. Il garde volontairement ces personnes à l'état de candidat
   (confirmées, elles verraient l'espace de l'enseignant en refonte et recevraient les alertes et courriels de
   remplacement de ses classes de test, au risque de saturer le quota de courriels). La page les présente toutes comme
   « Enseignant(e) de l'académie », sans statut, et le serveur ne rend aucun statut. Les personnes sans photo restent
   écartées.
4. **Cartes de la vitrine** : visages (photo ou avatar) des enseignants disponibles, sans drapeau (décision de 21 h 40).
5. Aucun moyen de contact ni nom de famille complet sur la page (risque de contact hors de l'académie).
6. **Performance** (consigne 29 de `docs/orchestration/CONSIGNES-DIRECTEUR-EN-VIGUEUR.md`) : pagination par curseur au
   serveur, index pour chaque filtre, `EXPLAIN (ANALYZE, BUFFERS)` et temps mesuré dans la PR.

## Faits relevés le 03/12/2026

- L'écran du dossier du candidat leur dit aujourd'hui : « Une photo de vous, de face. Elle sert à vous présenter aux familles,
  seulement avec votre accord. » Cette phrase contredit la règle 1 et change avec ce lot. Le pilote n'a pas trouvé, dans le
  texte du contrat lisible dans le dépôt, la clause d'affichage dont parle le directeur : elle est peut-être dans un texte
  validé hors du dépôt.

## Historique (remplacé)

À 21 h 05, le directeur avait décidé le pays d'origine exigé et deux drapeaux (origine et résidence) sur chaque avatar. Cette
règle est **remplacée** par celle de 21 h 40 (ci-dessus). Rien n'en a été installé en production.
