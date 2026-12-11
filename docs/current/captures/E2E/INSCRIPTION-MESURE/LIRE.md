# INSCRIPTION-MESURE : P2-F de l'audit A1, preuve du 11/12/2026

**Ce qui est faux, non fait ou non prouvé, d'abord.**

- **Rien n'est installé en production** : la migration `20261211250000_inscription_mesure_entonnoir.sql` est un fichier, aucune
  requête distante n'a été faite. Tant qu'elle n'est pas installée, l'application écrit dans le vide (l'appel échoue en silence)
  et la section de la direction affiche l'erreur de lecture. **Aucun passage réel n'est encore noté.**
- **Ces images viennent d'un test widget avec des nombres d'exemple** (fabriqués, pas lus en production). Elles montrent la mise
  en page, pas un entonnoir réel. Rien n'est prouvé dans un vrai navigateur, ni dans le navigateur intégré de Facebook.
- **Limite de la mesure** : une personne qui commence dans le navigateur de Facebook puis finit dans Chrome compte pour deux
  visites jusqu'à sa connexion (l'identifiant de visite reste dans le navigateur). La colonne « Dans le navigateur d'une
  application » le rend visible, sans le réparer. Hors web, la mémoire de l'appareil ne survit pas au lancement : une visite par lancement.
- **Purge à 90 jours : non faite** (audit 07 §2.2). La migration interdit tout effacement ; la table n'est lue que sur 30 jours.
  À traiter dans un lot qui a le droit d'effacer (tâche planifiée).
- Le plafond par visite (80 par heure) se compte dans la table ; le plafond global (6 000 par heure) est un seau à fuite dans
  `public.rate_limits`. Prouvés par le scénario SQL rejoué sur un Postgres nu, pas sous la charge réelle.
- « Créneau choisi » est noté après la réussite du choix d'une place dans la vitrine (`choisir_classe_page.dart`) ; pas d'autre chemin.
- Le groupe « Page d'entrée et connexion » n'affiche aucune « perte » entre lignes : courriel et Google sont deux chemins, pas une file.

## Ce qui est noté (liste blanche, 32 étapes)

Page d'entrée vue, mode courriel, mode Google, courriel envoyé, code saisi, code refusé, connexion réussie ; chaque écran du
questionnaire (`q_*`) ; chaque écran de l'inscription (`i_*`) ; profil créé ; créneau choisi. Par ligne : étape, heure du
serveur, identifiant de visite au hasard (gardé sur l'appareil, ni empreinte ni cookie tiers), compte si connecté, navigateur
intégré oui/non, langue. **Jamais** de nom, d'adresse, de téléphone, d'IP ni de texte saisi.

## Images (test `test/features/admin_chiffres/section_entonnoir_test.dart`, `CAPTURE_DIR`)

`entonnoir_fr_{1440,1280,390}.png`, `entonnoir_ar_{1440,1280,390}.png` : la page « Les chiffres de l'académie » avec la
section « Où s'arrêtent les inscriptions », en bas de la page existante (pas de page neuve).
