# Le remplacement d'un enseignant, rejoué de bout en bout (24/12/2026)

**Ce que cet essai ne prouve pas.** Il a tourné sur la pile locale, avec des comptes d'essai. Le temps a été avancé à la
main et le passage du serveur, chaque minute en production, a été appelé par le script. La preuve en production reste
celle du directeur.

Rejouer : `tool/e2e/pile.sh demarrer`, `construire`, `servir`, puis `tool/e2e/remplacement_bout_en_bout_amorce.sh` et
`node tool/e2e/remplacement_bout_en_bout.mjs` (ou `A`, ou `B`). Le détail est dans `journal.txt`.

## A. L'enseignant annonce son absence

| Personne | Ce qu'elle fait ou lit |
| :--- | :--- |
| Enseignant | « Signaler mon absence », puis « Déclarer mon absence » |
| Collègue | Accueil : « Remplacement urgent », « Assurer ce remplacement », puis « C'est confirmé » |
| Élève | « avec Sayyid Salim » |
| Parent | « Sayyid Salim assure cette séance. » |

## B. L'enseignant ne vient pas, sans prévenir

| Moment | Ce qui se passe |
| :--- | :--- |
| Quelques minutes après l'heure | Alerte à l'enseignant, à la direction et aux collègues |
| Le collègue | Cloche, « Prendre la séance », puis « Je suis prêt » |
| Le délai passé | La séance lui est confiée ; l'élève et le parent lisent son nom |
| En salle | L'élève lit « Sayyid Salim », jamais l'absent ; le collègue lit le prénom de l'élève |
| Après | Historique de la famille : « Sayyid Salim » ; planning de la direction : « Remplacé par » |
| Paie | Le remplaçant écrit le point de fin de séance ; toute la paie de la séance lui revient, rien à l'absent |

Les délais sont des réglages de la direction, lus par le serveur.

Sur la capture 33, « Heures assurées 2 h 10 » compte aussi deux essais précédents retirés de la base locale : le montant
juste de la séance est 43 minutes, 1,13 $. « Retard 16 min » vient du temps avancé par le script.

## Vu pendant l'essai, pas corrigé ici

- Aucun bouton ne s'appelle « J'accepte » : ce sont « Assurer ce remplacement » (absence annoncée) et « Je suis prêt »
  (absence non annoncée).
- Absence non annoncée : l'accueil du collègue ne montre rien, seules la cloche et la page Remplacements le font.

## Corrigé après l'essai (les captures et le journal montrent l'état d'avant)

- La phrase du parent était « Sayyid Salim remplace l'enseignant pour cette séance. » ; elle est devenue « Sayyid Salim
  assure cette séance. », juste pour une enseignante aussi. L'élève adulte la lit maintenant.
- L'enseignant absent lisait « 1 cours donné aujourd'hui » pour la séance qu'un autre a donnée.
