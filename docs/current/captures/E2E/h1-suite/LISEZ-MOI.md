# H1-SUITE : captures

Vraies polices, thème clair, données fictives (aucun nom réel). Ces images prouvent le rendu, pas un service branché :
la preuve du lot reste le geste du directeur en production (`docs/current/HARMONISATION-2026-12-17/H1-SUITE.md` §5).

## E2 : la paie qui attend la direction (Finance > Paie)

Produites par `CAPTURE_DIR=docs/current/captures/E2E/h1-suite flutter test --no-pub
test/features/admin_finance/seances_paie_a_decider_capture_test.dart`, à 390, 1280 et 1440 de large.

| Fichier | Ce qu'on voit |
| :--- | :--- |
| `e2_paie_*` | le bloc « Séances à décider » en tête de la Paie, avant les réglages, avec son lien |
| `e2_file_*` | la liste (panneau de côté sur ordinateur, feuille au téléphone) : pour chaque séance, la classe, l'enseignant, la cause en une phrase, ce que le serveur a mesuré, « au tarif d'aujourd'hui, pour information seulement », et le geste qui porte son verbe |
| `e2_decision_*` | « Fixer le montant de cette séance » : montant et motif saisis, jamais préremplis, un seul bouton plein |
| `e2_verite_*` | après la réponse du serveur : la vérité écrite sur la séance (« Payée 2,50 $ : montant fixé par … le …. Motif : … ») |

## R2 : la famille voit où en est son remboursement

Produites par `CAPTURE_DIR=docs/current/captures/E2E/h1-suite flutter test --no-pub
test/features/foyer/h1_suite_remboursement_capture_test.dart`, sur le vrai routeur
(`/tuteur/foyer/:eleveId/mouvements`), en français et en arabe, à 390, 1280 et 1440 de large.

`r2_mouvements_*` : sous la ligne de chaque paiement, les trois marches : « Remboursement de 65 $ demandé par la direction
le … », « Remboursement de 55 $ envoyé à votre banque le …. Il apparaît sur votre relevé sous 5 à 10 jours ouvrés environ,
selon votre banque. », « Le remboursement de 55 $ n'a pas pu partir. La direction en est prévenue et peut le relancer. »
(encre d'alerte). Liste au téléphone, tableau sur ordinateur.
