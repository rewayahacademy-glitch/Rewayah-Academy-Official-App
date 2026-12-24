# Prospection par courriel (directeur, 22/11/2026)

Envois programmés aux organisations (mosquées, écoles, associations) qui ont publié une liste d'attente.
Une tâche programmée lit chaque jour à 8 h 31 (Paris) :

- `envois/AAAA-MM-JJ.json` : les lettres du jour (to, subject, body) ;
- `relances/AAAA-MM-JJ.json` : la relance J+3, en réponse dans le fil de la lettre, sauf si l'organisation
  a répondu, a dit « non merci » / « no thanks » / « لا، شكرًا », ou si l'adresse a rebondi.

Feuille de suivi : « Rewayah – Chasse familles, semaine 1 », onglet « Vague e-mail », colonne M.
Lettres espagnoles et portugaises : en attente de l'accord du directeur, non programmées.

## Retrait des destinataires (pilote, 11/12/2026)

Les fichiers `envois/` et `relances/` (adresses et noms d'organisations tierces, envois passés du 23/11 au 01/12) sont retirés de ce dépôt public, comme les destinataires de `supabase/migrations/20261205100000_prospection_v3_jour1.sql`. Les envois faits restent dans la production (`courriels_sortants`). Les anciennes versions restent dans l'historique Git : seul le directeur peut le purger, ou rendre le dépôt privé.

## L'image en tête des lettres : sans personnage (24/12/2026)

Le directeur ne veut plus des personnages dessinés. La nouvelle image montre la vraie salle de classe de l'application sous l'arche :
`site-public/assets/courriel-organisations-{fr,en,ar}.png`, faite par `site-public/image_lettre.py`.

- **Elle attend l'accord du directeur** : aucune lettre ne la montre encore.
- Après son accord, une campagne met cette adresse dans `donnees.image.src`, et le texte `ALT` de `image_lettre.py` dans `donnees.image.alt`
  (dans `v3/migration.py`, le nom du fichier ; dans `v3/lettres.py`, `ALT`).
- L'ancienne (`courriel-prospection-*`) ne s'envoie plus. Elle reste à son adresse : des lettres déjà reçues l'affichent.
