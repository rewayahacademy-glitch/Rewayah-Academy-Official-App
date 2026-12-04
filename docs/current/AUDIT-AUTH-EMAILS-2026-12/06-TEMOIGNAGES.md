# 06. Témoignages sur les écrans d'entrée (mission §10)

Conclusion d'abord : **pas sur l'écran de connexion ni sur l'écran « code envoyé », et pas
maintenant.** Tant que les deux P0 ne sont pas corrigés, des personnes convaincues n'arrivent
pas à entrer ; ajouter de la conviction ne répare rien. Une place existe ensuite, sur le
questionnaire avant le compte, sous conditions.

Règle de vocabulaire (`DECISION-AVIS-2026-10-19.md`, point 5) : on écrit « avis », jamais
« avis vérifié », « certifié » ou « garanti ».

## Les 8 questions

| N° | Question | Réponse | Fondement |
| :--- | :--- | :--- | :--- |
| 1 | Y a-t-il assez d'avis pour en montrer ? | **Non, pas encore.** En production : 4 avis publiés, 3 retirés, 1 en attente | table `avis`, lue le 03/12/2026 |
| 2 | A-t-on le droit de les montrer dans l'application ? | Non en l'état. L'accord recueilli dit : publication « sur le site de Rewayah Academy ». L'application n'est pas nommée | `DECISION-AVIS`, champ de la case obligatoire |
| 3 | Le blocage constaté est-il un manque de confiance ? | **Non.** Les 9 comptes inachevés du 1er au 3 décembre s'expliquent par la technique (lien, navigateur, code) ou par une adresse mal tapée ; un seul (U02) reste sans cause | `02-DIAGNOSTIC-PRODUCTION.md` |
| 4 | Un avis sur l'écran de connexion aide-t-il ? | Rien ne le montre pour un écran dont la seule tâche est de taper une adresse puis un code. Les chiffres qui circulent (« +34 % ») viennent de pages de vente, de sources secondaires, pas d'écrans de connexion | recherche du 03/12/2026 : aucune source de premier rang trouvée |
| 5 | Quel risque ? | Poids de chargement sur le premier écran (règle du directeur du 05/11 sur la légèreté) ; un appel réseau de plus avant la connexion ; texte d'un tiers à afficher en trois langues sans le traduire (le texte d'un avis n'est jamais modifié) | `DECISION-AVIS`, `A-FAIRE-LANGUES.md` |
| 6 | Où un avis aurait-il du sens ? | Sur le **questionnaire avant le compte** (`/commencer`), au moment où la personne décide de donner son adresse ; et sur le site public, où ils sont déjà | parcours `ONBOARDING-PRAXIS-2026-11-22.md` |
| 7 | Sous quelle forme ? | Une seule ligne, dans la langue de l'avis, avec le nom affiché et le pays ; la note moyenne seulement au-delà d'un nombre d'avis fixé par le directeur ; lue par la RPC publique `avis_publics()` déjà existante ; rien si l'appel échoue | contrat serveur existant, aucun ajout |
| 8 | Comment savoir si cela sert ? | Mesurer d'abord le passage de `/commencer` à la demande de code (lot L7). Sans cette mesure, impossible de dire si un avis aide ou gêne | `07-I18N-ET-OBSERVABILITE.md` |

## Les deux directions

**Direction A, ne rien ajouter (recommandée aujourd'hui).** Corriger les P0 et P1, mesurer
l'entonnoir, laisser les avis sur le site public. Coût nul, aucun risque.

**Direction B, une ligne d'avis sur le questionnaire.** À ouvrir seulement quand : les P0 sont
prouvés corrigés par le directeur en production ; il y a au moins une vingtaine d'avis publiés
(seuil à fixer par le directeur) ; la case d'accord du formulaire est complétée pour nommer
l'application (les avis déjà publiés ne sont pas concernés par le nouvel accord, donc pas
affichables dans l'application) ; l'entonnoir est mesuré. Lot frontend seul, RPC existante.

## Ce que cet audit ne décide pas

Le texte de la case d'accord et le seuil du nombre d'avis sont des décisions du directeur
(question Q5 de `08-SPEC-ET-PLAN.md`).
