# Mixité des enfants de 6 à 13 ans, décision du directeur du 30/11/2026

Complète `DECISION-CLASSES-HORAIRES-MIXITE-2026-10-29.md` (D1) sans le remplacer pour les autres âges.

## Ce que le directeur a dit

> « pour les filles de bas âge, on peut les mixer avec les garçons pour qu'un enseignant homme les enseigne. »
>
> « pour le mixage on peut monter jusqu'à 13 ans pour les filles et garçons. »

## La règle

- Une classe dont **tous les élèves ont de 6 à 13 ans** (tranches `6_9` et `10_13`) **peut être mixte** : filles et garçons ensemble.
- Une classe mixte accepte un enseignant **homme ou femme** (D1, inchangé).
- **À partir de 14 ans** (tranche `14_17`) et pour les adultes, D1 reste en vigueur : non mixte par défaut, mixte seulement par un réglage explicite de la direction, classe par classe.
- Les élèves déjà inscrits ne sont jamais déplacés par cette règle.

## Pourquoi (étude du 30/11/2026, base de production, 377 candidats enseignants préqualifiés)

Sans mixité, les filles de 6 à 13 ans ne pouvaient être confiées qu'à 44 enseignantes. Avec la mixité, le vivier de 6 à 13 ans compte
258 enseignants (214 hommes, 44 femmes), soit jusqu'à **642 classes** par semaine, d'après leurs disponibilités déclarées et le
nombre de classes que chacun souhaite. Ce sont des déclarations, aucun entretien n'est encore fait.

## Ce qui existe, ce qui manque (état au 30/11/2026)

- **Texte aux familles corrigé le 30/11** (« Ce que le directeur a dit », second message du jour : faire savoir qu'on a des
  enseignantes, sans dire qu'il n'y a pas de mixité) : `onboarding.genre.dit`, en français, anglais et arabe, à la question du
  genre de l'inscription. L'ancien texte disait « elles ne sont pas mixtes par défaut ».
- **Réglage déjà présent** : la direction peut ouvrir « les classes mixtes pour les enfants » (`classes.mixite_enfants`, écran
  Réglages) et rendre une classe mixte à la main (`groupes.mixte`). **Écart** : ce réglage vaut pour **tous les enfants, de 6 à
  17 ans** ; rien ne limite aujourd'hui la mixité à 13 ans. L'activer tel quel permettrait des classes mixtes de 14 à 17 ans,
  contraire à cette décision. Ne pas l'activer avant le lot qui ajoute la limite de 13 ans.
- Le regroupement automatique ne propose pas de lui-même une classe mixte : lot à part, non lancé.
- Question ouverte au directeur : une classe de 6 à 13 ans est-elle mixte **par défaut**, ou seulement **quand il manque une
  enseignante** ?
- Les textes de la direction (`genreContexte`, `genreMixteDetailEnfants`) décrivent le réglage actuel et restent tels quels
  jusqu'au lot qui ajoute la limite de 13 ans.

## Décision du 03/12/2026 : allumée par défaut

Directeur, 03/12/2026 : « Aujourd'hui, j'ai tenté d'inclure deux sexes, deux enfants filles et garçons dans une classe. Ça m'a
dit que c'est désactivé, mais je ne trouve nulle part où on peut l'activer. Donc, pour les enfants, […] de moins de 13 ans, ça
doit être activé par défaut. »

- Elle remplace V11 (28/11/2026, « un réglage désactivé par défaut ») et répond à la question ouverte ci-dessus : une classe de
  6 à 13 ans peut être mixte par défaut, pas seulement faute d'enseignante.
- Migration `20261210207400_mix_activer_enfants.sql` : `classes.mixite_enfants` passe à vrai. La limite des 13 ans (MIX-S1)
  reste aux portes et dans les moteurs : à partir de 14 ans, jamais de classe mixte. La règle actuelle compte **13 ans inclus**
  (tranches `enfant_6_9` et `enfant_10_13`). Confirmé par le directeur le 03/12/2026 : « Oui, garde mixité » (13 ans inclus).
- Constat du 03/12 : la phrase « écran Réglages » plus haut était fausse. Le geste `regler_mixite_enfants` et son adaptateur
  existent, mais aucun écran ne l'appelait ; l'interrupteur est confié au lot CL-SANS-PROF (Classes).
