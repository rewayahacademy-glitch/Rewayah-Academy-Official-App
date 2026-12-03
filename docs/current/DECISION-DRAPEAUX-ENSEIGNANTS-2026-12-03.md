# Les drapeaux partout, et la page des enseignants : décision du directeur du 03/12/2026

## Ce que le directeur a dit (03/12/2026)

> « Sur la page qui montre tous les candidats, tous les enseignants, avec des infos qui permettent de les connaître. On ne
> demande plus de permission aux professeurs pour afficher ces pages dans l'application. Ils ont signé cela. Ce qui a besoin
> d'une demande après, c'est pour les afficher en dehors de l'application, sur le site internet, sur le site public. En plus,
> sur les cartes, oui, je suis d'accord, il faut afficher leurs avatars, leurs photos, et surtout leur drapeau, ça donne de la
> valeur. Chacun doit avoir son drapeau affiché à côté de lui dans toute l'app. […] Chacun doit avoir son drapeau. Il doit le
> voir pour lui. Les autres doivent le voir. C'est la mixité […] c'est le cosmopolitisme qui donne cette valeur à
> l'application. Et les drapeaux, ils jouent un grand rôle. »

Contexte : le pilote venait de déconseiller la page des enseignants comme **ce que la famille choisit** (éparpillement, choix
d'une personne au lieu d'une classe, contraire au choix d'une classe déjà créée), et de la proposer comme **preuve** que les
enseignants existent. Le directeur a validé la proposition : la famille choisit toujours une classe ou une place ; la page fait
connaître les enseignants.

## Les règles

1. **Page des enseignants, dans l'application** : tous les enseignants recrutés et tous les candidats en cours (ni refusés, ni
   retirés), avec ce qui permet de les connaître. **Aucun accord demandé** pour l'affichage dans l'application.
2. **Hors de l'application** (site public) : l'accord reste obligatoire. Il existe déjà : `accords_publication`
   (CAND-PHOTO, 06/11/2026, nom, photo et pays sur le site public).
3. **Vérité** : un candidat sans entretien n'est pas présenté comme un enseignant de l'académie ; la page distingue les deux.
4. **Cartes de la vitrine** : visages (photo ou avatar) et drapeaux des enseignants disponibles.
5. **Le drapeau de chacun, partout** : à côté de chaque personne, dans toute l'application, pour tous les rôles ; chacun voit
   le sien et celui des autres.
6. Aucun moyen de contact ni nom de famille complet sur la page (risque de contact hors de l'académie).

## Faits relevés le 03/12/2026 (à connaître avant de coder)

- Le pays n'est enregistré que pour les enseignants et candidats : `teacher_profiles.country`, `pays_origine`,
  `pays_residence`, et `candidatures.pays_residence`. **Les élèves, les familles et la direction n'ont aucun pays** ; les
  familles ont une ville (`villes_ref.pays_code` donne le pays de résidence).
- L'écran du dossier du candidat leur dit aujourd'hui : « Une photo de vous, de face. Elle sert à vous présenter aux familles,
  seulement avec votre accord. » Cette phrase contredit la règle 1 et change avec ce lot. Le pilote n'a pas trouvé, dans le
  texte du contrat lisible dans le dépôt, la clause d'affichage dont parle le directeur : elle est peut-être dans un texte
  validé hors du dépôt.

## Décision du directeur, 03/12/2026, vers 21 h 05 UTC : quel drapeau

> « Oui pour le drapeau (d'ailleurs je pense qu'il faut exiger le pays d'origine) quand il n'existe pas on le demande. Quand
> les deux sont présents alors on les affiche tous. Mais fais en sorte que tout ça n'use pas les capacités de la BD. Tout ce
> qu'on fait on pense d'abord à performance et optimisation BD. »

- Le **pays d'origine est exigé** pour tous les rôles : obligatoire à l'inscription ; demandé à la prochaine ouverture pour
  les comptes qui ne l'ont pas, avec un rappel tant qu'il manque. Arbitrage du pilote : ce rappel ne bloque jamais l'entrée
  dans une salle de cours ni un paiement.
- Origine et résidence connues et différentes : **les deux drapeaux** (origine d'abord). Identiques : un seul. Résidence seule,
  en attendant l'origine : la résidence.
- **Performance** (consigne 29 de `docs/orchestration/CONSIGNES-DIRECTEUR-EN-VIGUEUR.md`) : drapeaux embarqués dans
  l'application (aucun téléchargement) ; une lecture groupée par écran, jamais une par avatar ; aucune jointure ajoutée aux
  lectures existantes ; aucun temps réel ; cache en mémoire et sur l'appareil ; `EXPLAIN` mesuré dans la PR.
