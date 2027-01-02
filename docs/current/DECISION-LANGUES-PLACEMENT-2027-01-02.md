# Les langues d'un élève dans son placement (directeur, 02/01/2027)

> « Fais attention sur les langues et les autres choix des élèves. Car actuellement, presque tous nos élèves sont avec un prof à travers leur langue de secours, leur deuxième langue, pas leur première langue. Donc si le moteur d'assignation ne prend pas en compte ces langues-là, presque personne n'aura de cours. »

Cette décision remplace, pour la deuxième langue, l'arbitrage M3 du 29/11 (« choisissable mais jamais conseillée »).

## La règle

1. Un élève a **une ou deux langues** : sa première, puis sa deuxième. Un enseignant qui parle l'une **ou** l'autre peut lui enseigner.
2. L'ordre : libre dans la première langue ; libre dans la deuxième ; sans disponibilité déclarée, première puis deuxième ; puis ceux qui sont pris. La deuxième n'est jamais écartée parce que la première existe.
3. La classe prend **la langue qui relie vraiment** l'élève et l'enseignant. Une classe déjà créée peut recevoir un enseignant d'une autre langue si **tous** ses élèves la comprennent ; sa langue change avec le geste.
4. Une classe dans la deuxième langue est **conseillée exactement quand la même classe dans la première le serait**. Elle passe après, à qualité égale.
5. Deux élèves se réunissent s'ils ont une langue commune parmi leurs deux.
6. Jamais un enseignant, ni une classe conseillée, dans une langue que l'élève n'a pas. La direction peut vouloir une classe existante malgré cela : elle est montrée en dernier, et l'écran le dit avant le geste (« Ce cours est en anglais. Ce n'est pas une de ses langues. »).
7. C'est **dit partout** : « Cours en français, sa deuxième langue », à la direction, à l'enseignant avant qu'il accepte, à la famille.
8. Personne ne parle ses langues et la deuxième n'est pas connue : l'écran le dit (« Aucune enseignante ne parle peul. Sa deuxième langue n'est pas connue. ») et porte le geste pour la noter. « Aucune autre langue » est une réponse.
9. **L'arabe** est une langue de cours (directeur, 06/11/2026, qui remplace le 22/10), mais il ne sert au placement que si la famille l'a demandé à l'inscription, ou si la direction l'a noté. Un vieux dossier qui porte « arabe » sans cela est lu comme « langue pas connue » ; si sa famille a choisi un créneau dans une autre langue, c'est cette langue qui compte.
10. La famille voit aussi les classes et les heures de sa deuxième langue, après celles de la première, marquées (`moteur.classes.langue_secours_famille`, vrai).

Où : `20261226402705_placer_les_deux_langues.sql`. Essais : `supabase/tests/scenarios_langues_placement.sql`, chaque cas pour une fille et pour un garçon.

## Toutes les réponses de la famille, et ce que le placement en fait

| Réponse | Où elle est écrite | Le placement l'utilise ? | Si elle manque |
| :--- | :--- | :--- | :--- |
| Première langue | `student_profiles.langue_cours` (à l'inscription : `candidature_apprenants.langue_code`) | Oui | « Sa langue n'est pas connue », avec le geste pour la noter |
| Deuxième langue | `candidature_apprenants.langue_secours`, ou notée par la direction (`student_profiles.langue_secours`) | Oui, depuis cette décision | Dit à l'écran quand elle bloque, avec le geste |
| Langue absente de la liste (texte libre) | `candidature_apprenants.langue_autre` | Montrée à la direction quand personne ne parle ses langues | Rien |
| Langue de l'heure choisie dans la vitrine | `demandes_horaires_famille.langue_code` | Oui : si c'est l'une de ses deux langues, elle passe devant | Ses deux langues, dans l'ordre |
| Fille ou garçon | `profiles.gender` | Oui : enseignant et classe du même genre | Le placement est refusé et le dit |
| Âge | `student_profiles.cohorte`, `annee_naissance` | Oui : enfant ou adulte, tranches voisines dans une classe | La classe n'est pas écartée ; l'âge compte pour moitié |
| Niveau | `student_profiles.niveau_declare` et la demande | Oui : choix de la classe, nombre de places | La classe n'est pas écartée ; le niveau compte pour moitié |
| En classe, ou cours individuel | `demandes_horaires_famille.format`, sinon `student_profiles.format_souhaite` | Oui | En classe |
| Jours, heures, minutes | `demandes_horaires_famille` | Oui, à la minute | « Sa famille n'a pas encore dit ses heures », avec le geste |
| Nombre de cours | le nombre de jours demandés | Oui | Idem |
| Fuseau | la demande, sinon le foyer | Oui | **À corriger** : sans demande et sans fuseau du foyer, l'écran prend Paris quand la direction saisit les heures |
| Classe choisie | `demandes_horaires_famille.groupe_souhaite_id` | Oui : elle passe en premier | Le moteur choisit |
| Frère et sœur | le foyer | Oui : jamais deux enfants d'un foyer dans la même classe | Rien |
| Photo d'un enfant | `student_profiles`, `profiles` | Selon le réglage | Dit à l'écran, avec la relance |
| Lecture du Coran (Hafs, Warsh) | `candidature_apprenants.riwaya` | **Non, ignorée** : ni la classe ni l'enseignant n'ont cette donnée | À décider |
| Ce qui est déjà mémorisé (quantité, juz, sourates) | `candidature_apprenants` | **Non, ignoré** : seul le niveau compte | À décider |
| Objectif (lire, mémoriser, prière) | `candidature_apprenants.objectif`, `student_profiles.objectif` | **Non, ignoré** | À décider |
| Moments (matin, après-midi, soir) | `candidature_apprenants.moments` (ancien questionnaire, plus demandés) | **Non** pour un élève accepté | Il dit ses heures |
| Enseignant souhaité | n'est demandé nulle part | Sans objet | Sans objet |

Côté enseignant, `publics` (les âges qu'il accepte) et le lien avec un frère ou une sœur comptent dans le moteur des enseignants (`moteur.enseignants.*`) mais **pas encore** dans l'ordre de « Élèves à placer » : à décider.
