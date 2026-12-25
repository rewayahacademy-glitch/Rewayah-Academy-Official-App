# Une nouvelle date est toujours le geste d'une personne (directeur, 25/12/2026)

> « Je vois actuellement que l'email envoie automatiquement un créneau de rechange sans qu'aucun n'ait intervenu, c'est
> grave ça. »

Remplace la partie de H18 où l'application fixait seule la date après `seances_reportees.delai_heures`.

## La règle

1. L'application ne fixe plus jamais une date seule et n'annonce jamais un créneau à une famille sans le geste de
   l'enseignant de la classe ou de la direction. La date proposée reste une proposition, lue par ces deux seuls.
2. L'échéance passée : un rappel à l'enseignant de la classe et à la direction (cloche et téléphone), une seule fois. Puis
   le résumé du jour de la direction dit, chaque jour, combien de séances reportées n'ont pas de nouvelle date.
3. La famille garde « Séance reportée · Nouvelle date à venir » jusqu'à ce que la date soit fixée ; elle ne reçoit rien
   d'autre entre-temps.
4. Rien ne touche l'argent : la séance est remplacée plus tard, sans remboursement.

## Ce qui change

- Base : `20261226395000_nouvelle_date_jamais_seule.sql`. Patch gardé par l'empreinte de quatre fonctions ; aucune donnée
  écrite, aucune règle de table changée. `private.seance_reportee_fixer` refuse le rôle « application » et tout geste sans
  auteur : aucun autre chemin ne peut dater seul.
- Courriel du résumé : une première ligne « Séances reportées sans nouvelle date », dans les cinq langues.
- Téléphone et cloche : l'enseignant lit « fixez-la depuis Aujourd'hui », la direction
  « fixez-la dans le planning ».
- Écrans de l'enseignant et du planning : plus aucune phrase ne dit que l'application fixera la date.

## Ce qui ne change pas

- Les reports d'avant le 18/12, sans échéance, ne déclenchent aucun rappel. Depuis `20261226396000`, le résumé du jour
  les compte : il dit toutes les séances reportées sans nouvelle date des classes ouvertes, avant comme après l'échéance.
- La date déjà fixée par l'application le 21/12 garde sa ligne : la famille lit « date fixée par l'application », ce qui
  est vrai.
- Une classe qui a perdu son enseignant : la direction seule est relancée.

Preuves : `scenarios_h18_nouvelle_date.sql` (section F) et `scenarios_dir3_resume_quotidien.sql` (section 8 bis), rouges
sans la migration et verts avec elle. Captures : `docs/current/captures/E2E/NOUVELLE-DATE-JAMAIS-SEULE/`.
