# V1-S-ANTIFUITE : progrès (29/11/2026)

Branche `claude/student-management-redesign-c8uhaq-s-antifuite`. Migration `20261210160000_ge_antifuite.sql`, scénarios
`supabase/tests/scenarios_ge_antifuite.sql` (105 contrôles).

## Fait, avec preuve (Postgres 16 nu : stub_auth, 604 migrations, faux socle, migration, scénarios)
- Détection (`private.af_detecter`) : téléphone (chiffres, séparateurs, `+`/`00`, chiffres arabes et persans, chiffres un par un, en
  toutes lettres FR/EN/AR), courriel (normal, déguisé), lien (http, www, domaines nus, wa.me, t.me, bit.ly, zoom.us), pseudo (`@x`, nom de
  messagerie suivi d'un identifiant ou d'un numéro).
- Faux positifs prouvés sans masque : heures, dates (4 formes), `2:255`, pages, versets, prix groupés, `RA-26-4817`, `CAND-01482`,
  messagerie citée seule, « Bonjour.Me », arabe avec chiffres arabes.
- `private.com_envoyer_message_interne` retouchée par trois ancres (corps de production relu le 29/11/2026) ; `public.com_envoyer_message`
  NON retouchée (elle rend la réponse de l'interne telle quelle, donc `masque: true` passe).
- Exemptions : admin, Praxis, famille, fils de candidature ; filtrés : enseignant, associé, comptable face à famille ou élève.
- Archive des originaux, signalement, expéditeur prévenu une fois, responsables prévenus au plus une fois par expéditeur, fil et 24 h.
- Panne simulée du filtre : le message part tel quel, échec journalisé.
- Lectures tracées : `lire_signalement_contact`, `lire_fil_litige` (journal et audit à chaque appel) ; `traiter_signalement_contact`
  (idempotence, `deja_fait`, `deja_decide`) ; `echanges_enseignant_famille` (jamais le texte).
- Régression : scénarios messagerie, compte officiel, lire fil, Praxis px5, px6, candidats, dossier complet, travail, push : verts.

## Non prouvé / bloqué
- (29/11, 2e passage) Rejoue contre le VRAI socle `20261210115000` : signatures identiques, 105 controles verts, non-regression verte
  (messagerie, compte officiel, Praxis, push, scenarios_ge_socle). `20261210115500` (evenements `contact_masque`, `fuite_signalee`)
  n'etait pas encore poussee : simulee localement ; le CHECK `notifications_destination_check` n'accepte que des destinations listees,
  donc : expediteur enseignant -> `/enseignant/classes`, direction -> `/admin/operations/communications/messages/<fil>` (aussi pour
  `fuite_signalee`, qui ne pointe donc plus vers une page de signalements inexistante).
- Concurrence de deux décisions : une seule session ; repose sur `FOR UPDATE`.
- `ci.yml` ne rejoue pas ce scénario (fichier interdit pour moi). Les événements `contact_masque` et `fuite_signalee` doivent être
  acceptés par la table des notifications et affichés (lot écrans BARRE-INSCRIPTIONS) ; destination `/admin/equipe/signalements-contact` non vérifiée.
- Compromis : une suite de 8 chiffres séparés par espaces, hors forme de date reconnue, est masquée ; un prix sans devise aussi.
- `lire_*` rendus `agent = jamais` (texte privé) ; décision du lot, à confirmer.

## Correctif du 29/11/2026 (ANTIFUITE-CORRECTIF, migration corrigée sur place, rien d'installé en production)
- Faux positifs de la relecture : années scolaires, listes de pages ou de versets, notes, `at school. Me`, `madame.me`, `Merci.co`,
  `M.Dupont`, `@Yassine`, `v.10`, comptes de mots : chaque phrase est une ligne du scénario (faux positif intact, vrai positif masqué).
- Deux sens : le filtre s'applique aussi à une famille qui écrit à son enseignant ou à un collaborateur (décision du pilote,
  C1 bis, par délégation) ; admin, Praxis et les fils famille <-> direction restent non filtrés.
- Plus de 200 occurrences : la suite est masquée d'un bloc. Texte masqué plus long que 5000 signes : signe court `⟦…⟧`, jamais de troncature.
- Écran : `lib/core/communications/texte_contact_masque.dart` (pastille « Coordonnées masquées », `ge.antifuite.masque`), branché dans la bulle
  de `FilDiscussion` et dans l'annonce du lecteur d'écran. Captures R3 : `docs/current/captures/E2E/ge-antifuite/`.
- Non fait : le client ignore `masque: true` de la réponse d'envoi ; l'expéditeur est prévenu par la pastille dans son fil et par la
  notification `contact_masque` (une fois), pas par une phrase dans le fil.
