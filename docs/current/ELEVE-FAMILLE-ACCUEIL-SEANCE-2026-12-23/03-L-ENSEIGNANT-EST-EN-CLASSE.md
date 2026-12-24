# « Votre enseignant est en classe » (23/12/2026)

Demande du directeur (23/12) : « pourquoi ne pas ajouter un marqueur visible pour l'élève pour lui indiquer que l'enseignant est en
classe ? comme ça on n'est pas obligé d'ouvrir la séance à chaque fois pour voir. »

La chaîne ci-dessous (1 à 7) a été écrite avant le code et envoyée au pilote.

## 0. Ce qui n'est pas prouvé, d'abord

- La migration n'est pas installée. Tant qu'elle ne l'est pas, rien ne change à l'écran : « C'est l'heure » reste.
- Rien n'a été essayé en production ni sur un vrai téléphone. Joué dans la vraie application, sur une copie locale, avec de vrais
  comptes d'essai et une vraie salle : l'enseignant entre puis sort pendant que l'élève et le parent regardent leur accueil.
- **Mesuré, sans recharger la page** : l'entrée se voit en 15 à 19 secondes ; la sortie en 31 secondes, avec le délai de la copie locale
  (30 secondes). En production, ce délai est de 60 secondes : compter environ 1 minute 20 au plus.
- L'enfant sur son propre appareil et le remplaçant : vérifiés par des tests et par le scénario du serveur, pas vus à l'écran.

## 1. D'où vient l'état

De la présence réelle, avec **la règle du remplacement et aucune autre** : l'enseignant est présent quand il est connecté à la salle, ou
qu'il en est sorti depuis moins du délai réglé par la direction (`salle.sorties.delai_secondes`, 60 secondes en production le 23/12).
Une coupure de quelques secondes ne le fait donc pas disparaître. Être sur la page « Avant la classe » ne compte pas : il faut être
dans la salle. Si un remplaçant a pris le cours, c'est lui que le serveur regarde.

Le serveur l'ajoute à la réponse qui dit déjà à la famille si un remplaçant est cherché ou arrive. Une seule réponse, une seule vérité.
Même porte qu'aujourd'hui : l'élève de la séance, ou un tuteur de son foyer. L'application n'invente rien et ne calcule rien.

## 2. Ce qu'on lit

| Moment | Élève adulte, parent | Enfant | Pastille |
| :-- | :-- | :-- | :-- |
| Dès l'ouverture de la page d'essai (20 min avant), enseignant présent | Votre enseignant est en classe. | Ton enseignant est en classe. | Celle d'aujourd'hui |
| Avant l'ouverture de la salle à l'élève (5 min avant), enseignant absent | Rien : c'est normal qu'il ne soit pas encore là | Rien | Celle d'aujourd'hui |
| Salle ouverte à l'élève, enseignant absent | Votre enseignant n'est pas encore en classe. | Ton enseignant n'est pas encore en classe. | À l'heure du cours : « C'est l'heure » |
| À l'heure du cours, enseignant présent | Votre enseignant est en classe. | Ton enseignant est en classe. | « En direct », cette fois vrai |
| Venu puis sorti plus longtemps que le délai | Votre enseignant n'est pas en classe en ce moment. | Ton enseignant n'est pas en classe en ce moment. | « C'est l'heure » |
| Remplaçant cherché | L'enseignant n'est pas encore dans la salle : un remplaçant est recherché. (phrase qui existe) | La même | « C'est l'heure » |
| Remplaçant désigné, pas encore entré | Un remplaçant arrive pour donner le cours. (phrase qui existe) | La même | « C'est l'heure » |
| Remplaçant présent | Un remplaçant est en classe. | Un remplaçant est en classe. | « En direct » à l'heure du cours |
| Séance annulée, reportée, finie | Rien : la carte le dit déjà | Rien | Celle d'aujourd'hui |

Aucun délai, aucun nom, aucune heure d'entrée ou de sortie. La phrase s'écrit sur la carte de la séance, sous l'heure, là où se lit déjà
l'état. Rien ne se déplace.

## 3. En combien de secondes ça change

- **Il entre : 20 secondes au plus.** L'accueil redemande au serveur toutes les 20 secondes, le rythme déjà utilisé dans la salle et pour
  les retards.
- **Il sort : le délai réglé (60 secondes), plus 20 secondes au plus.** Le délai est voulu, c'est celui du remplacement.
- L'accueil demande **seulement** de l'ouverture de la page d'essai à la fin prévue, pour la séance de chaque enfant affiché, et quand la page est
  regardée. Page cachée : rien n'est demandé. On revient dessus : relu aussitôt.
- Dès que l'élève entre dans la salle, son accueil ne demande plus rien, même s'il reste ouvert dessous.
- Coût : **3 petites questions par minute et par écran qui regarde l'accueil**. Une classe de six élèves, un écran chacun, tous sur
  l'accueil en même temps : 18 par minute au plus. Si un parent regarde aussi de son côté : 36 au plus. Un par un, ils entrent en
  salle et ce nombre tombe à zéro. En dehors de ce moment : zéro (testé).

## 4. Hors connexion, ou quand le serveur ne répond pas

La phrase disparaît et la pastille redevient « C'est l'heure ». On ne garde jamais « est en classe » d'une lecture ancienne. Le bandeau
« hors ligne » existant dit pourquoi. Au retour du réseau, relu aussitôt. Même chose tant que la migration n'est pas installée : rien ne
casse, l'application reste comme dans la PR 1075.

## 5. Ce que voit chaque rôle

| Rôle | Ce qui change |
| :-- | :-- |
| Élève adulte | La phrase et la vraie pastille sur « Aujourd'hui » et « Ma classe » |
| Enfant sur son appareil | La phrase à « tu » et la vraie pastille |
| Parent | La phrase et la vraie pastille sur la carte de l'enfant choisi, et sur sa classe. Sous chaque portrait, « En direct » ou « C'est l'heure », selon l'enseignant de cet enfant |
| Enseignant | Rien. Sa carte ne change pas. Il doit savoir que les familles voient s'il est dans la salle (point à décider) |
| Remplaçant | Rien |
| Direction, contrôle, comptabilité | Rien. Elles ont leurs propres écrans |

## 6. Les autres conséquences

- **Aucune notification nouvelle**, aucun courriel : un repère qu'on regarde, pas une alerte.
- **Regarder n'écrit rien** : la question au serveur ne note rien.
- Le bouton « Rejoindre », la recherche d'un remplaçant, la présence et la paie ne changent pas.
- Dans la salle, rien ne change : on y voit l'enseignant.

## 7. À décider par le pilote ou le directeur

1. Les familles verront aussi l'absence de l'enseignant sans entrer. C'est le but de la demande ; le guide de l'enseignant devrait le dire
   en une phrase. Le guide n'est pas touché ici. **Phrase proposée**, après « 20 minutes avant le cours, la salle s'ouvre » :
   « Dès que vous entrez dans la salle, vos élèves et leurs familles lisent « Votre enseignant est en classe » sur leur accueil ; à
   l'heure du cours, si vous n'y êtes pas, ils le lisent aussi. »
   En arabe : « ما إن تدخل القاعة حتى يقرأ طلابك وأسرهم على صفحتهم الرئيسية أن معلّمهم في الفصل؛ وإن حان وقت الدرس ولم تدخل، قرؤوا ذلك أيضًا. »
   En anglais : “As soon as you enter the room, your students and their families see on their home page that their teacher is in class.
   If the session starts and you are not there, they see that too.”
2. Après une sortie, « n'est pas en classe en ce moment » plutôt que « est sorti » : la phrase constate, elle n'accuse pas.

## 8. Pour la session qui installe

- `supabase/migrations/20261226230000_enseignant_est_en_classe.sql` : une petite fonction de lecture ajoutée, une fonction réécrite.
- **Compte des mots, commentaires compris : DELETE 0, DROP 0, TRUNCATE 0, INSERT 0, UPDATE 0.** Aucune donnée écrite.
- Empreinte de `salle_etat_attente` avant : `bca6855f6ad7673a621bc0ede40aabc6`, lue en production le 23/12 (lecture seule). Après :
  `b5f960a0ce04beedd0e1f18552f3d346`. Toute autre empreinte arrête l'installation. Rejouable.
- Ordre libre : l'application marche avant et après l'installation, l'ancienne version de l'application aussi.
- Scénario : `scenarios_elv2_salle_attente.sql`, partie E (neuf cas) ; déjà rejoué par la CI. Ceux du remplacement (H27, H28) passent.

Images : `docs/current/captures/E2E/ENSEIGNANT-EN-CLASSE/`.
