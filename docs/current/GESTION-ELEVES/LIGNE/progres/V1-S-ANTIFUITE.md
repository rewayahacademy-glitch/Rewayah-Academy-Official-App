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
- Le socle `20261210115000` n'existe pas encore : testé contre un FAUX socle (hors dépôt) qui suit les signatures du contrat. Les
  signatures réelles de `ge_notifier_personne(uuid,text,jsonb,text,text)`, `ge_reponse`, `ge_refuser`, `ge_ouvrir` sont supposées (le
  préflight échoue proprement si elles diffèrent).
- Concurrence de deux décisions : une seule session ; repose sur `FOR UPDATE`.
- `ci.yml` ne rejoue pas ce scénario (fichier interdit pour moi). Les événements `contact_masque` et `fuite_signalee` doivent être
  acceptés par la table des notifications et affichés (lot écrans BARRE-INSCRIPTIONS) ; destination `/admin/equipe/signalements-contact` non vérifiée.
- Compromis : une suite de 8 chiffres séparés par espaces, hors forme de date reconnue, est masquée ; un prix sans devise aussi.
- `lire_*` rendus `agent = jamais` (texte privé) ; décision du lot, à confirmer.
