# Le site dit clairement « en classe »

Ordre du pilote, 23/12/2026, sur la précision du directeur le même jour : « pour le site, ça doit rester le groupe ». Une
mère inscrite croyait avoir demandé des cours pour son enfant seul. La page Tarifs ne disait nulle part que le prix paie une
place dans une classe.

## Les phrases, écrites dans chaque langue

Les nombres 5 et 6 se lisent dans les réglages de la direction (« Capacité d'une classe d'enfants », « Capacité d'une classe
d'adultes »). « Au plus » reste vrai quel que soit le minimum réglé pour ouvrir une classe, et c'est le mot du contrat de la famille.

| Où | Français | English | العربية | Español | Português |
| :--- | :--- | :--- | :--- | :--- | :--- |
| Tarifs, sous le titre | Le prix d’une place en petite classe, par élève et par mois, hors taxes, et toutes les remises. | The price of a place in a small class, per student, per month and before tax, with every discount. | هنا سعر المقعد الواحد في فصل صغير، لكل طالب في الشهر قبل الضرائب، ومعه التخفيضات كلها. | El precio de una plaza en una clase reducida, por alumno y por mes, sin impuestos, y todos los descuentos. | O preço de um lugar numa turma pequena, por aluno e por mês, sem impostos, e todos os descontos. |
| Tarifs, sous chaque prix | En classe, 5 élèves au plus | In a class of 5 students at most | في فصل لا يزيد على 5 طلاب | En una clase de 5 alumnos como máximo | Numa turma de 5 alunos, no máximo |
| Près de chaque bouton d'inscription | Vous demandez une place dans une petite classe, avec d’autres élèves. | You are applying for a place in a small class, with other students. | بالتسجيل تطلبون مقعدًا في فصل صغير يضمّ طلابًا آخرين. | Usted solicita una plaza en una clase reducida, con otros alumnos. | Está a pedir um lugar numa turma pequena, com outros alunos. |
| Simulateur | Combien de personnes de votre foyer inscrivez-vous ? | How many people in your household are you enrolling? | كم فردًا من أسرتكم ستسجّلون؟ | ¿A cuántas personas de su familia va a inscribir? | Quantas pessoas da sua família vai inscrever? |
| Aide et accueil, question | L’élève est-il seul avec l’enseignant ? | Does each student have the teacher to themselves? | هل يكون الطالب وحده مع المعلّم؟ | ¿El alumno está solo con el profesor? | O aluno está sozinho com o professor? |

La réponse, en français : « Non. Il apprend en classe : 5 élèves au plus pour les enfants, 6 au plus pour les adultes. Chacun
lit ou récite à son tour, et l’enseignant le corrige. »

L'application dit la même chose au choix du créneau (#1086) : « 5 élèves au plus », « En classe, avec d'autres élèves ».

## Ce qui bouge par rapport au site actuel

| Endroit | Avant | Après | Pourquoi |
| :--- | :--- | :--- | :--- |
| Tarifs, sous 55 $ et 65 $ | L'âge seulement | L'âge, puis « En classe, 5 élèves au plus » (6 pour les adultes) | Le parent voit ce que le prix paie |
| Accueil, Tarifs, Cours, Familles, Comment ça marche : chaque bouton d'inscription | Rien sur la classe à côté du bouton | La phrase est sous le bouton en haut de page, et ouvre le texte en fin de page | Une mère croyait demander des cours pour son enfant seul |
| Simulateur (Tarifs et accueil) | « Nombre d'élèves : 1 » à côté de « 55 $ » | Une question sur le foyer, sur toute la ligne ; « Paiement » et « Parrainage » passent dessous, côte à côte | « 1 élève » se lisait comme un cours à un élève |
| Questions de l'accueil, page Aide | Pas de réponse à « seul ou en classe ? » | Une question de plus, en deuxième sur l'accueil, en troisième dans l'Aide | C'est la question de cette mère |
| Lecture des prix à la construction (rien à l'écran) | La base ajoute l'offre du cours individuel à sa réponse (#1085) ; le site refuserait alors toute la réponse et reprendrait les valeurs du dépôt, sans suivre les réglages | Le site accepte cette offre, ne la garde pas et ne la dit pas | Sinon un réglage changé par le directeur ne se verrait plus sur le site |
| Accueil, haut de page sur ordinateur | Le petit texte du paiement touche le ruban violet | Le bloc remonte de la hauteur de la phrase ajoutée : le petit texte reste où il était | La phrase ajoutée ne devait pas le rendre moins lisible |
| Accueil, fenêtre d'ordinateur basse (760 px et moins) | Le petit texte du paiement passe sur le ruban, et la fin est coupée | Titre un peu plus petit, espaces resserrés : le texte se lit en entier | Défaut déjà en ligne, trouvé en vérifiant : sur 125 fenêtres essayées, coupé dans 36 cas avant, dans 4 après, et moins qu'avant |

Captures : `captures/en-classe/` (Tarifs sur ordinateur, Tarifs sur téléphone dans les cinq langues, boutons et question).

## Ce qui n'est pas dans ce lot

- L'image de Tarifs (un seul coussin face à un enseignant) : elle attend le oui du directeur sur les dessins du lot 2.
- « Autres chemins », les pages juridiques et les articles signés : non touchés.
- Le petit lien « Commencer mon inscription » de la section « Un horaire fixe, une classe stable » (accueil) et le bouton
  « S'inscrire » du menu : la section le dit déjà, et le menu n'a pas la place.
- En arabe, le bloc des deux prix part encore de la gauche, comme aujourd'hui : le lot 4 (#1077) le corrige.

## Preuves

- `tests/test_en_classe.py` construit les cinq langues avec d'autres tailles (7 et 9) : chaque phrase suit le réglage, chaque
  bouton d'inscription a la sienne, aucune page d'inscription ne nomme un cours individuel, aucune taille n'est écrite à la
  main.
- Toute la suite, comme à la mise en ligne (un seul processus, vrais prix puis prix du dépôt) : 211 tests, verts.
- 270 vues comparées avant et après (cinq langues, six pages, neuf largeurs) : aucun débordement ajouté, un retiré.
