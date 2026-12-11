# Captures INSCRIPTIONS-P2 (R-03, R-04), 11/12/2026

Rendu par `test/features/connexion/inscriptions_p2_test.dart` avec les polices du dépôt, données de
démonstration (adresse `personne@exemple.test`, prénom fictif). Tailles : 390x844, 1280x800, 1440x900.
Relancer : `CAPTURE_DIR=docs/current/captures/E2E/INSCRIPTIONS-P2 flutter test --no-pub test/features/connexion/inscriptions_p2_test.dart`.

| Fichier | Ce qu'il montre | Ce qu'il ne prouve pas |
| :--- | :--- | :--- |
| `recuperation_code_*` | Récupération d'accès après l'envoi : le message, puis le champ du code à 6 chiffres, « Valider le code », « Renvoyer » (R-03) | Un code réellement accepté par le serveur ; un essai dans un vrai navigateur Facebook ou Instagram |
| `recuperation_navigateur_application_*` | Même écran dans le navigateur d'une application : titre « Code envoyé », phrase sur le code seul, « Renvoyer le code » (R-03) | Le repérage réel de Facebook ou d'Instagram (testé par l'agent utilisateur dans `inscription_facebook_test.dart`) |
| `connexion_rechargee_*` | `/connexion` rouverte après un rechargement de l'onglet : l'état « envoyé » et le champ du code reviennent (R-03) | Le stockage du navigateur réel (le test écrit la mémoire de l'appareil simulée) |
| `carte_choisir_creneau_adulte_*` | La carte « Choisir un créneau » d'un adulte pour lui-même : « Les horaires ouverts vous attendent. », sans son prénom (R-04) | L'Accueil complet (la carte est montée seule, dans une liste) |
| `carte_choisir_creneau_enfant_*` | La même carte pour un enfant : prénom gardé, largeur bornée à 520 px sur ordinateur (R-04) | idem |

Rien n'est prouvé en production : la preuve est celle du directeur, après fusion.
