# H4-BIS Candidats : la vérité, courte (18/12/2026)

Ordre du directeur du 18/12 au matin (`DIRECTEUR-2026-12-18-MATIN.md`, §1 et §2) : « Pour l'entretien des enseignants
tu ne promets rien, tu leur dis la vérité […] Il faut résumer ceci » ; « d'abord il faut le résumer, puis le tronquer,
et n'oublie pas le guide est déjà long » ; « la rubrique "n'est pas claire" […] on ne peut pas le lire ». Décisions du
pilote reprises ici : Q4 (`cgv.s4`), Q7 (refus et pause écrits par ce lot, en ligne à la fusion), Q8 (canaux de H3 §2 :
courriel, cloche et push pour une décision individuelle ; jamais un courriel par personne au-delà de
`notifications.seuil_diffusion`), Q9 (« nous vous écrirons » retiré du courriel et du push `retenu_entretien`).

## 0. Ce qui est faux, bloqué ou non prouvé, d'abord

- Rien de ce lot n'est prouvé en production : aucune migration n'est installée par l'agent (le pilote installe).
- **Le push n'atteint aucun candidat enseignant** : `private.push_compte_autorise` écarte les comptes `pending_kyc`
  (règle existante, inchangée ici). Pour un candidat, la vérité passe donc par la cloche, le Dossier et le courriel ;
  les phrases de push écrites ici ne partent qu'à un compte autorisé.
- **Ordre d'installation** : les fonctions Edge des courriels (`_shared/courriel/modeles_*.ts`) doivent être déployées
  avant la migration `20261218200100` ; sinon un courriel `candidature_refusee` ou `candidature_en_pause` mis en file
  ne trouve pas son modèle.
- Tests Deno des courriels et du push (102) tournés dans la session, verts ; la CI ne les rejoue pas (elle ne lance
  que `_shared/r2` et `creer-profil-enfant`).
- Le scénario du lot n'est pas ajouté à `ci.yml` (comme les autres lots H) ; il se rejoue par la pile locale.
- Le site public ne contient plus la phrase de la taxe (`site-public/content/pages*.json`) ; seule l'application la
  portait. `docs/orchestration/site-public/juridique-2026-10-18.json` est un relevé daté, laissé tel quel.

## 1. Le texte de vérité, résumé puis tronqué

Titre : « Votre dossier est accepté ». Résumé (toujours visible) :

> Un dossier accepté n'est pas un appel automatique à l'entretien : l'académie n'appelle une personne que lorsqu'elle
> a besoin d'elle. Continuez vos occupations.

La suite (derrière « Lire la suite », dépliée sur place) :

> Vous vous êtes inscrit et vous avez accepté d'être contacté. Les candidatures sont très nombreuses : l'académie ne
> contacte une personne que lorsqu'elle est sûre d'avoir besoin d'elle.
>
> L'académie recrute ses enseignants selon les inscriptions des élèves : plus d'élèves, c'est plus de classes, donc plus
> d'enseignants. La langue compte aussi : presque aucun de nos élèves ne parle arabe aujourd'hui, et la plupart des
> candidats sont arabophones ; ils attendent donc que des classes s'ouvrent en arabe.
>
> Comme le dit le guide : ne quittez rien pour nous. L'académie vous appellera si elle a besoin de vous.

Aucun délai, aucun pourcentage, aucun « nous vous écrirons », « arabophones » et jamais « Arabes ». Même sens en anglais
et en arabe (clés `recrutement.verite.*`). « Lire la suite » est le composant commun `TexteToutLire.resume`
(`lib/core/widgets/texte_tout_lire.dart`, monté au core depuis `admin_eleves`, sans rien recréer).

**Où il se lit, et seulement quand c'est vrai.** Le texte dit « pas d'appel » : il ne s'affiche que lorsqu'aucun moment
d'entretien n'est ouvert pour ce candidat (`creneauxOuvertsProvider` vide, la même lecture que la page de choix). Quand
un moment est ouvert, l'écran montre le choix du moment, et aucun texte ne le contredit.

| Surface | Avant | Après |
| :- | :- | :- |
| Onglet Dossier, retenu sans moment | « Votre entretien est à fixer », « Bonne nouvelle […] Prochaine étape : faisons connaissance », « Aucun moment n'est encore ouvert. Quand il le sera, vous le choisirez ici. », « Ensuite : après l'entretien… » | Titre « Votre dossier est accepté » ; carte « Rien à faire pour l'instant » avec le résumé et « Lire la suite » ; ni phrase de passage, ni « Ensuite » |
| Page « Faisons connaissance », aucun moment | « l'académie vous informera dès qu'un moment sera ouvert » | La même carte, le même texte |
| Cloche (`retenu_entretien`) | « l'académie vous informera dès qu'un moment sera ouvert » | Selon `params.portee` posée à l'admission : `sans_moment` → « Votre dossier est accepté. Ce n'est pas un appel automatique à l'entretien : lisez la suite dans votre candidature. » ; `moment_ouvert` → « Votre dossier est accepté : choisissez le moment de votre entretien dans votre candidature. » ; sans portée (avis d'avant) → « Votre dossier est accepté : lisez la suite dans votre candidature. » |
| Push (`retenu_entretien`) | « nous vous écrirons dès qu'un moment sera ouvert » | Selon la portée : « Votre dossier est accepté. Ce n'est pas un appel automatique à l'entretien : lisez la suite dans l'application. » ; « Votre dossier est accepté : choisissez le moment de votre entretien dans l'application. » (fr, en, ar ; 120 caractères au plus ; sans portée, la première) |
| Courriel (`retenu_entretien`) | « Nous vous écrirons dès que les moments d'entretien seront ouverts » | Sujet et titre « Votre dossier est accepté ». Sans moment : le résumé, bouton « Lire la suite » vers `/attente`. Avec moment : « La direction a accepté votre dossier, et un moment d'entretien en visio est ouvert pour vous. Choisissez-le dans l'application : chaque créneau revient à la première personne qui le choisit. », bouton « Choisir mon créneau ». Cinq langues écrites à la main (fr, en, ar, es, pt) |
| Guide, partie 7 | « 1. Votre dossier est accepté et l'entretien se passe bien » sans nuance | Une notice de deux phrases après les étapes : « Un dossier accepté n'est pas un appel automatique à l'entretien. L'académie n'appelle une personne que lorsqu'elle a besoin d'elle : cela dépend des inscriptions des élèves et de leur langue. » |
| Guide, partie 13 | « Il reste l'étude de votre dossier, puis l'entretien. » (promesse) | « Votre dossier est étudié ; l'académie n'appelle à l'entretien que les personnes dont elle a besoin. » |
| Courriel `candidature_recue`, étape 2 | « Si votre profil correspond aux classes à ouvrir, elle vous propose un entretien […] Vous recevrez alors un courriel » | « Si votre dossier est accepté, vous recevez un courriel. L'académie n'appelle à l'entretien en visio, « Faisons connaissance », que les personnes dont elle a besoin ; vous choisissez alors votre moment dans l'application. » (cinq langues) |
| Autres promesses du candidat | « Nous vous écrirons ici dès qu'il y a du nouveau », « vous préviendra ici », « si votre candidature est retenue, nous faisons connaissance en entretien » | `aFaire.rien` « Vous n'avez rien à faire pour l'instant. Ce qui change s'affiche ici. » ; `portail.enExamen` « L'académie lit vos réponses. Ce qui change s'affiche ici. » ; `etapes.ensuiteEnExamen` « Ensuite : si votre dossier est accepté, l'académie vous appelle à l'entretien seulement si elle a besoin de vous. » ; `etapes.detail2` « Si l'académie a besoin de vous : un entretien en visio, au moment que vous choisissez. » ; `sallesCandidat.retenue` « Bonne nouvelle : l'académie a accepté votre dossier. » |

## 2. Chaîne du geste « la direction admet un candidat » (aucun moment ouvert)

1. Bouton de la direction « Admettre » (inchangé) → `admettre_salle_verification`.
2. Écrit : état `entretien_a_planifier` (inchangé) ; notification `retenu_entretien` avec
   `params = {"portee": "sans_moment"}` (ou `moment_ouvert`, lu par `private.entretien_creneaux_ouverts_pour`, la même
   lecture que le courriel), destination `/attente/entretien` (inchangée), lue par la cloche et le push ; courriel
   `retenu_entretien` avec `creneauxOuverts` (inchangé).
3. Le candidat : push et cloche (phrase de la portée), courriel (résumé + « Lire la suite »), Dossier (résumé + « Lire
   la suite » dans la carte « Rien à faire »), page « Faisons connaissance » (la même carte). Il ne voit aucun bouton
   « Choisissez le moment ». Toucher la cloche ouvre `/attente/entretien` : la même carte.
4. La direction : rien ne change (la liste des candidatures, l'aperçu du lot « Admettre » disent déjà qu'un courriel et
   un avis partent).
5. Si un moment s'ouvre ensuite : le Dossier et la page montrent le choix (la lecture des moments est la même) ; le texte
   de vérité disparaît. Aucun envoi n'est promis à l'ouverture d'un moment (Q6 de H4 : l'ouverture n'écrit à personne).

## 3. Chaîne des gestes « refuser » et « mettre en pause » (Q7, Q8)

1. Bouton de la direction (dossier ou lot) → `refuser_candidat`, `mettre_en_pause_candidat`, ou `executer_lot_candidats`
   → `private.candidature_geste_groupe` (inchangé jusqu'à l'application du geste).
2. Écrit, après `candidature_geste_appliquer`, une fois par geste (le rejeu sort avant), par
   `private.h4bis_prevenir_candidat`, **seulement pour une candidature d'enseignant** (`type_code = 'enseignant'`) qui a
   un compte : les familles et les élèves adultes gardent leur courriel `admission_refusee`, envoyé par
   `refuser_admission` ; jamais deux courriels pour un même geste :
   - notification `candidature_refusee` ou `candidature_en_pause`, `params = {"modele": "<clé>"}`, destination
     `/attente` (CHECK réécrits pour les deux événements et la destination) ; un échec ne bloque jamais le geste ;
   - courriel `candidature_refusee` ou `candidature_en_pause` (catégorie `recrutement`, hors plafond quotidien,
     clé `<modèle>:<id>:<clé du geste>`), **sauf** dans un lot de plus de `notifications.seuil_diffusion` candidatures
     (réglage existant, 50 ; `executer_lot_candidats` passe la taille du lot au geste) : alors cloche et push seulement ;
   - push par le déclencheur existant (catégorie `admissions`), phrase sans nom.
3. Le candidat lit la même phrase partout (cloche, push, courriel, Dossier), choisie par la clé du modèle que la
   direction a prise :
   - `refus_general` : « Après étude, l'académie ne donne pas suite à votre candidature pour le moment. »
   - `refus_niveau` : « L'académie ne donne pas suite à votre candidature pour le moment : le niveau demandé n'est pas
     atteint. »
   - `refus_besoins` : « L'académie ne donne pas suite à votre candidature pour le moment : elle n'a pas besoin de ce
     profil aujourd'hui. »
   - `refus_sans_reponse` : « L'académie ne donne pas suite à votre candidature : elle n'a pas reçu de réponse à son
     dernier message. »
   - `pause_attente_besoin` : « L'académie garde votre candidature de côté : elle n'a pas besoin de ce profil
     aujourd'hui. »
   - `pause_attente_informations` : « L'académie attend une information de votre part pour continuer. Écrivez-lui depuis
     l'onglet Messages. »
   - `pause_demande_candidat` : « Votre candidature est en pause, à votre demande. »
   - `pause_general` : « L'académie a mis votre candidature en pause. »
   La cloche et le push disent l'état en une phrase courte (« L'académie ne donne pas suite à votre candidature : le
   détail est dans l'application. » ; « Votre candidature est en pause : le détail est dans l'application. »), le
   Dossier et le courriel disent la phrase du modèle (sujet « Réponse à votre candidature » ou « Votre candidature est
   en pause », bouton « Voir ma candidature » vers `/attente`). Une clé inconnue prend la phrase générale, jamais le
   code. Aucune date de reprise promise ; la date posée par la direction
   reste dite par le Dossier (« Reprise prévue le … », existant).
4. La direction : la conséquence affichée avant le geste dit désormais que la personne reçoit une notification et un
   courriel (lot : un courriel tant que le lot ne dépasse pas le seuil des diffusions).

## 4. Chaîne du geste « Pas clair »

1. Le candidat touche « Pas clair » sous une partie du guide (inchangé : écrit `guide_avis`, compteur à jour tout de
   suite).
2. La feuille s'ouvre (inchangé) avec une question courte et **un champ d'une ligne** ; il peut fermer sans rien écrire.
   S'il écrit : `public.preciser_pas_clair(partie, phrase)` (une ligne, 280 caractères au plus, seulement si son avis
   sur cette partie est « Pas clair ») ; la phrase entre dans son fil privé, marquée « Pas clair ». L'envoi se voit tout
   de suite (sa bulle et « Envoi en cours »), un échec le dit et rend la ligne au champ. Le champ s'envoie aussi par la
   touche du clavier ; après l'envoi, la question s'efface et le champ ordinaire du fil revient.
3. La direction, page « Commentaires du guide » : sous chaque partie, la rubrique « Pas clair » liste qui (nom), depuis
   quand (date de l'avis) et sa phrase (la dernière marquée « Pas clair », sinon son premier commentaire depuis l'avis),
   ou « N'a rien écrit » ; trois lecteurs d'abord, les autres à la demande. Lecture par `commentaires_guide_direction`
   (champ `pas_clair_lecteurs`) ; lire ne marque rien comme lu (« regarder n'écrit jamais »). Elle répond dans le fil,
   comme avant : la phrase y est, le fil attend sa réponse.
4. Si le candidat retire son « Pas clair », il sort de la rubrique ; sa phrase reste dans son fil.

## 5. `cgv.s4`

« La taxe due selon votre pays est ajoutée au paiement » retirée de `cgv.s4` (fr, en, ar) : Stripe Tax est éteint. Le
site public ne la porte déjà plus.

## 6. Migrations (plage 20261218200000–20261218299999)

| Fichier | Contenu | Mots d'effacement |
| :- | :- | :- |
| `20261218200000_h4bis_verite_entretien.sql` | `admettre_salle_verification` retouchée par ancre (portée de la notification) ; guide version `2026-12-18` (fr, en, ar : copie de la dernière version, deux remplacements exacts) | 0 |
| `20261218200100_h4bis_refus_pause_canaux.sql` | CHECK des événements et des destinations réécrits (exception admise) ; `push_evenements`, `notification_courriel` ; `private.h4bis_prevenir_candidat` (nouvelle) ; `courriel_hors_plafond`, `candidature_geste_groupe` et `executer_lot_candidats` retouchées par ancre | DROP 2 (réécriture de CHECK seulement) |
| `20261218200200_h4bis_pas_clair.sql` | colonne `guide_commentaires.pas_clair` ; `preciser_pas_clair` ; `commentaires_guide_direction` retouchée par ancre | 0 |

md5 des fichiers : `20261218200000` `8d16ff35b3832f390ce2bdee995691e7` ; `20261218200100`
`7a5282c3abd075f1b95c60c89d58c3da` ; `20261218200200` `b6596717872aab26800291f97f69ad1d` ; scénario
`f53279623e3b8fbdb6a34955741fd2d7`.

Chaque retouche vérifie le md5 du corps en production avant (lu le 18/12 en lecture seule, identique en local), sinon
s'arrête ; une ancre doit se trouver exactement une fois.

| Fonction | md5(prosrc) avant (production) | après (local) |
| :- | :- | :- |
| `public.admettre_salle_verification` | `3010207ee697d9de42106c38671759c6` | `497c9c0382728948054fcb770e33a46f` |
| `private.candidature_geste_groupe` | `ebe4c4db18c71a5bb2e8199e1db91bc9` | `bce1432da10be31e1f4bd64ba8023c40` |
| `public.executer_lot_candidats` | `d54c5db9b17f426c8fd9e3352b28e4b3` | `aa453a65f69f2d4907d894a8bd6bada7` |
| `private.courriel_hors_plafond` | `9c3ff3b7594973a19a049e34262eaa33` | `08936ee93c625e82a1ee3c2e729a14e2` |
| `public.commentaires_guide_direction` | `195f00b1d758016981dfee8a3ca63cb9` | `11f78eed8087cf4fd25b1d1c7853ac41` |
| `private.h4bis_prevenir_candidat` (nouvelle) | | `8e82ca5b5136be2a00b8302886e49b20` |
| `public.preciser_pas_clair` (nouvelle) | | `6da113df6a4480a06c5306af17c1327f` |

Scénario : `supabase/tests/scenarios_h4bis_verite.sql` (31 vérifications : portée de l'admission, refus, pause, lot
au-delà du seuil, droits par `has_function_privilege`, hors plafond, push, « Pas clair », guide, CHECK). Contre-preuves :
rouge sans les migrations, rouge sans la troisième, rouge sans la deuxième. `scenarios_lettre_candidats.sql` suit la
version 2026-12-18 du guide ; `scenarios_af_liste_blanche_volatiles.sql` déclare `preciser_pas_clair(text,text)`.
Rejeu des 478 scénarios sur Postgres 16 nu : verts sauf 7, déjà rouges sans ce lot (`adresses_fautives`,
`fuseaux_connus`, `pays_decisions_wise`, `pe_a4_comptes_egares`, `photo_candidature_figee`, `photo_lecture_courante`,
`versement_cand_00013`).

## 7. Captures (R3)

`docs/current/captures/E2E/h4bis-verite-courte/`, français et arabe, 390 et 1280, polices du dépôt, données fictives
(`test/capture/h4bis_verite_capture_test.dart`) : `dossier-verite` (le résumé et « Lire la suite »),
`dossier-verite-suite` (le texte entier, « Réduire »), `faisons-connaissance` (la même carte, sans moment),
`dossier-refus` et `dossier-pause` (la phrase du modèle), `guide-partie7` (la notice sous les quatre étapes),
`guide-pas-clair` (la ligne facultative), `direction-pas-clair` (qui, depuis quand, sa phrase ; « Voir l'autre
lecteur »). Le courriel et le push ne sont pas capturés : leurs textes exacts sont au §1 et dans les tests Deno.
