# Images et cœurs dans la messagerie : contrat serveur

Lot IMAGES-MESSAGERIE, plan validé par le directeur le 16/11/2026. **Partie serveur seulement**
(migrations, fonctions Edge, tests). L'interface fait l'objet d'une seconde PR, écrite d'après ce
contrat. Statut au dépôt de cette PR : *présent dans le code*, *testé localement* (scénario SQL sur
un Postgres nu, tests Deno) ; ni *testé sur staging* ni *déployé*, donc rien n'est *prouvé* au sens
du directeur.

Rien de ce qui suit n'ajoute de seau ni de secret : le seau est celui de la messagerie (domaine R2
`pieceJointeMessage`, secrets `R2_MESSAGING_*`) ; la confirmation réutilise le secret déjà posé pour
la bibliothèque (`LIBRARY_UPLOAD_CONFIRMATION_HMAC_KEY` côté Edge, table
`private.library_upload_confirmation_secrets` côté base) avec son propre préfixe de signature
(`message-image-v1`) ; la purge réutilise `COURRIELS_ENVOI_SECRET`.

## 1. Ce que le client doit savoir d'abord

- **Un message d'abord, l'image ensuite.** Un message a toujours un texte (non vide, 5 000
  caractères au plus : règle inchangée de `com_envoyer_message`). L'image se rattache à un message
  **que la personne vient d'envoyer** (`com_envoyer_message` rend son `id`). Les messages restent en
  ajout seul : le serveur n'en modifie aucun.
- **Une seule image par message.** Le même dépôt (mêmes types) peut être redemandé tant qu'il n'est
  pas confirmé (lien expiré avant l'envoi) : la même image revient, avec les mêmes clés. Un dépôt
  annulé ou refusé pour contenu invalide **ferme** ce message aux images : la personne envoie un
  nouveau message.
- **Compression sur l'appareil, avant tout.** Image ≤ 2 Mo (2 097 152 octets), miniature ≤ 100 Ko
  (102 400 octets), JPEG, PNG ou WebP. Le serveur ne recompresse rien.
- **Jamais de clé R2 côté client.** Le client reçoit des URL signées, rien d'autre.

## 2. Qui peut quoi

| Geste | Condition |
| :--- | :--- |
| Lire les images et les cœurs d'un fil | être partie du fil, avec les mêmes droits de lecture que `com_lire_fil` |
| Déposer une image | être l'auteur du message, avoir le droit d'écrire dans le fil (`peut_ecrire`), **ne pas être un compte élève de moins de 18 ans** |
| Poser ou retirer son cœur | avoir le droit de lire le fil (la lecture seule garde le cœur) |

**Le candidat enseignant (compte `pending_kyc`) est partie de son fil « candidature » et dépose des
images comme n'importe quelle partie** (IMAGE-CANDIDAT, 16/11/2026, migration
`20261129500000_image_candidat.sql`). Il avait été oublié : les fonctions de dépôt lisaient
`app_account_valid()` et `private.com_appelant()`, deux portes fermées à un compte `pending_kyc`, d'où le
refus 403 vu en production. Elles lisent maintenant la porte de la messagerie
(`private.com_appelant_msg()`, valide d'abord, à défaut le candidat). **Un message dont le texte n'est que
« [image] » et auquel AUCUNE ligne d'image ne se rattache n'est rendu à personne**, auteur compris (`com_fil_json`) ;
une image confirmée puis purgée garde son message et sa ligne « image retirée ».
Le mot « Image » des premiers essais n'est pas masqué : une personne peut l'écrire.

**Vérité d'abord : un élève mineur n'est partie d'aucun fil aujourd'hui.** `private.com_appelant()`
refuse tout compte mineur et un déclencheur interdit qu'un mineur soit partie d'un fil
(COM-BACK-1). La règle « un compte élève de moins de 18 ans ne dépose pas d'image » est donc posée
explicitement (code `mineur_refuse`, vérifiée avant toute autre) mais, avec la messagerie actuelle,
elle double un refus déjà acquis. « Il peut en recevoir » est vrai par son **foyer** (les tuteurs
lisent le fil de l'enfant), pas par le compte de l'enfant. L'âge se lit comme partout ailleurs
(`private.com_est_mineur` : `student_type = 'minor'`) ; il n'existe pas de date de naissance
consultée ici.

## 3. Le dépôt : fonction Edge `message-image-depot`

Appel authentifié (`Authorization: Bearer <jeton>`), `POST`, corps JSON, trois actions.

### 3.1 `demander`

```json
{
  "action": "demander",
  "message_id": "<uuid du message>",
  "image":     { "mime": "image/jpeg", "octets": 150000, "largeur": 800, "hauteur": 600,
                 "couleur_moyenne": "#a1b2c3" },
  "miniature": { "mime": "image/webp", "octets": 8000 }
}
```

`couleur_moyenne` : facultative, `#rrggbb` (le `#` est facultatif à l'envoi, toujours rendu avec).
`largeur` et `hauteur` : entiers de 1 à 20 000, ceux de l'image **après** compression.

Réponse 200 :

```json
{
  "image_id": "<uuid>",
  "expire_dans_secondes": 600,
  "image":     { "url": "...", "methode": "PUT", "en_tetes_exiges": { "content-type": "image/jpeg", "content-length": "150000" } },
  "miniature": { "url": "...", "methode": "PUT", "en_tetes_exiges": { "content-type": "image/webp", "content-length": "8000" } }
}
```

Le client envoie chaque fichier par `PUT` sur son URL, **avec exactement** les en-têtes exigés : le
type et la taille sont signés, R2 refuse un envoi qui s'en écarte (c'est ce qui tient la limite de
taille). Les URL valent 10 minutes. Clés fabriquées par la base :
`fils/<fil_id>/<uuid>.(jpg|png|webp)` et `fils/<fil_id>/<uuid>-min.(jpg|png|webp)` (l'extension suit
le type de chaque fichier).

### 3.2 `confirmer`

```json
{ "action": "confirmer", "image_id": "<uuid>" }
```

Après les deux `PUT`. Le serveur lit **les 16 premiers octets** de chaque objet, les compare au
type annoncé (JPEG, PNG, WebP), signe en HMAC et la base passe l'image à `confirmee`. Réponse 200 :
`{ "phase": "pret", "image_id": "...", "etat": "confirmee" }`. Les autres parties du fil reçoivent
le signal temps réel « message » (`com_signaux`) et relisent le fil. Si le contenu n'est pas du type
annoncé, le dépôt est abandonné (`supprimee`) **sans le délai de 10 minutes** par
`message_image_abandonner_contenu_refuse(image_id, auteur)`, exécutable par `service_role` seulement
(revue adverse finale du 04/12, point 1), **puis**, seulement si elle rend vrai, les deux objets sont
retirés (revue adverse finale 2, point 3) ; la réponse est `contenu_different`. Un échec de la RPC est
journalisé avec son code et son message, et rien n'est retiré. Les liens PUT restent valables 600 s
après ce retrait : un envoi arrivé entre-temps laisserait un objet ; la purge de nuit repasse donc sur la
ligne une fois le dernier lien expiré, et aussi quand le retrait échoue (§6). Un dépôt dont l'auteur a
demandé l'abandon (`abandon_demande` dans `message_image_lire_depot`) est refusé `depot_indisponible`.

### 3.3 `annuler`

```json
{ "action": "annuler", "image_id": "<uuid>" }
```

Abandonne un dépôt en attente. Revue adverse finale 2 du 04/12, point 3 : d'abord la RPC
`message_image_annuler`, qui verrouille la ligne, refuse `depot_en_cours` (409) tant que le **dernier**
lien signé a moins de 10 minutes, et passe la ligne à `supprimee` ; les objets ne sont retirés que si
elle rend vrai. Une confirmation passée avant la fait rendre faux (rien n'est retiré) ; une confirmation
tardive trouve une ligne qui n'est plus en attente. Un retrait qui échoue est journalisé, la réponse
reste `annule: true` et la purge de nuit repasse (§6). Réponse `{ "annule": true|false }`. Le message ne
peut plus recevoir d'image : voir §1. **Sans la migration `20261210212000`** : le `message_image_annuler`
de production abandonne à tout âge ; rien ne refuse un abandon récent, comme sur `main`.
**Ancien client face à la nouvelle base** (revue adverse finale 3 du 04/12, point 1) : l'application
d'avant la revue 2, encore en circulation, appelle `annuler` seule dès son premier « Supprimer », sans
poser l'intention, puis retire la bulle de l'appareil. Quand `message_image_annuler` refuse un dépôt de
moins de 10 minutes (`ImageDepotEnCours`), la fonction Edge appelle `message_image_poser_abandon` (§3.3
bis) au nom du même appelant (même jeton, même contrôle d'auteur) et répond 200
`{ "annule": false, "abandon_pose": true }` au lieu du 409 : le message n'est plus rendu à son auteur au
rechargement, rien n'est retiré tout de suite, la purge retire les objets passé la borne (§6). Un refus
de l'intention remonte avec son code (`depot_indisponible` pour un autre auteur). Logique pure :
`annulerDepot` (`_shared/r2/message_image.ts`), testée par Deno ; scénario §8 ter de
`scenarios_images_messagerie.sql`.

### 3.3 bis Intention d'abandon : RPC `message_image_poser_abandon(p_image_id)`

Revue adverse finale 2 du 04/12, point 1. « Supprimer » sur un dépôt en attente l'appelle d'abord,
directement (droit `authenticated`, porte de l'auteur : `auteur = auth.uid()`, compte valide ou candidat
de MESSAGES-CANDIDAT ; un autre auteur reçoit `ImageIntentionIndisponible`, 42501). Elle ne retire
rien : elle pose `abandon_demande_le` (une fois) et rend l'état lu sous le verrou de la ligne,
`{ image_id, etat, abandon_demande }`. Dès lors, à toute lecture et sur tout appareil, le message n'est
plus rendu à son auteur (`com_fil_json`) ; le dépôt ne peut plus être confirmé
(`message_image_confirmer` : `ImageIntentionIndisponible`) ni recevoir un nouveau lien
(`message_image_demander` : `ImageDejaPourMessage`) ; la purge retire ses objets dès que son dernier
lien a expiré. `annuler` (§3.3) n'est plus qu'une accélération. Sans la migration (fonction absente,
`PGRST202`), le client ne fait que l'`annuler` d'avant.

### 3.4 Refus

Corps `{ "error": "<phrase>", "code": "<code>" }`. **Le client se règle sur `code`**, jamais sur la
phrase (en français, technique, non destinée à l'affichage).

| `code` | Statut | Cause vraie |
| :--- | :---: | :--- |
| `demande_invalide` | 400 | corps illisible, identifiant, taille, dimension ou couleur hors bornes |
| `type_refuse` | 415 | autre chose que JPEG, PNG, WebP |
| `image_trop_lourde` | 413 | image > 2 Mo |
| `miniature_trop_lourde` | 413 | miniature > 100 Ko |
| `non_autorise` | 403 | pas partie du fil, lecture seule, message d'un autre, message inconnu (jamais distingués) |
| `mineur_refuse` | 403 | compte élève de moins de 18 ans |
| `limite_horaire` | 429 | 20 images demandées dans l'heure écoulée par cette personne |
| `deja_une_image` | 409 | ce message a déjà son image (confirmée, annulée, ou autre type) |
| `depot_indisponible` | 410 | dépôt inconnu, déjà confirmé, annulé ou vieux de plus d'un jour |
| `depot_en_cours` | 409 | abandon d'un dépôt dont le dernier lien signé a moins de 10 minutes (`ImageDepotEnCours`, migration `20261210212000`) ; `annuler` ne le rend plus depuis la revue 3 : il pose l'intention et répond `abandon_pose` (§3.3) |
| `contenu_different` | 422 | les premiers octets ne sont pas ceux du type annoncé |
| `objet_introuvable` | 422 | `confirmer` avant que les deux fichiers soient arrivés |
| `stockage_indisponible` | 503 | secrets `R2_MESSAGING_*` absents ou R2 en panne |
| `confirmation_indisponible` / `confirmation_mal_reglee` | 503 | secret de confirmation absent, ou différent entre l'Edge et la base |
| `depot_impossible` | 500 | panne de la base ; jamais présenté comme un refus de la personne |

`401 { "error": "authentification requise" }` sans jeton valide.

## 4. La lecture

### 4.1 Dans le fil : aucune requête de plus

`com_lire_fil` et `com_lister_fils` rendent, pour **chaque message**, dans la même requête :

```json
{ "id": "...", "texte": "...", "envoye_le": "...", "auteur": { ... },
  "image": { "id": "...", "largeur": 800, "hauteur": 600, "couleur_moyenne": "#a1b2c3", "etat": "confirmee" },
  "coeurs": 2,
  "aime_par_moi": true }
```

- `image` vaut `null` si le message n'a pas d'image. Pas de clé R2, pas d'URL.
- `etat` : `en_attente` (**visible de son auteur seulement**), `confirmee`, `supprimee`.
  **Correctif du 16/11 (20261129200000) : un message dont l'image est `en_attente` n'est rendu
  qu'à son auteur, et un message dont l'image est `supprimee` sans `confirmee_le` (dépôt annulé ou
  refusé) n'est rendu à personne.** La règle vaut pour `com_lire_fil` et `com_lister_fils` (dernier
  message et compte des non lus). L'autre partie ne voit donc plus un message vide avant la
  confirmation.
- Une image `confirmee` dont les 90 jours sont passés est rendue **`supprimee` dès l'échéance**,
  sans attendre la tâche de nuit. L'écran affiche alors « Image retirée après 90 jours » ; la
  largeur, la hauteur et la couleur moyenne restent rendues pour garder la place dans la bulle.
- `coeurs` : nombre de cœurs actuellement donnés. `aime_par_moi` : l'appelant a donné le sien.

### 4.2 Les URL : fonction Edge `message-images-lecture`

Appel authentifié, `POST`.

```json
{ "fil_id": "<uuid>" }                          // toutes les miniatures du fil, EN UNE FOIS
{ "fil_id": "<uuid>", "image_id": "<uuid>" }    // l'image complète demandée
```

Réponse 200 :

```json
{ "images": [
  { "id": "...", "message_id": "...", "etat": "confirmee", "url": "https://...", "mime": "image/webp", "expire_dans_secondes": 3600 },
  { "id": "...", "message_id": "...", "etat": "supprimee" }
] }
```

- URL `GET` signées, **1 heure**. Pour la liste : la miniature (200 images au plus, les plus
  récentes d'abord). Avec `image_id` : l'image complète.
- Une image `supprimee` rend son état **sans `url`**. Une image `en_attente` d'un autre n'est jamais
  rendue.
- **Un seul appel par ouverture de fil** (plus un par image ouverte en plein écran). Jamais un appel
  par image dans une liste.
- Refus : `non_autorise` (403) si la personne n'est pas partie du fil ; `stockage_indisponible`
  (503) ; `demande_invalide` (400) ; `limite_lecture` (429) quand le compte a lu trop d'octets d'images
  par le serveur (secours, seau à fuite de 6 000 points par heure, §11).

## 5. Cœurs

RPC Supabase, appelées avec le jeton de la personne :

| RPC | Effet | Rend |
| :--- | :--- | :--- |
| `aimer_message(p_message uuid)` | pose **son** cœur | `{ "coeurs": n, "aime_par_moi": true }` |
| `ne_plus_aimer_message(p_message uuid)` | retire **son** cœur | `{ "coeurs": n, "aime_par_moi": false }` |

Appels répétés sans effet (un cœur déjà donné reste donné ; retirer un cœur jamais donné ne fait
rien). Refus : exception `CoeurNonAutorise`, SQLSTATE `42501`, pour un message ou un fil illisible
(jamais distingués). Une pose ou un retrait réels envoient le signal temps réel « message » aux
autres parties : leur écran relit le fil et voit le nouveau compte.

La table `com_message_coeurs` garde la ligne d'un cœur retiré (`retire_le` renseigné) : aucune
suppression de ligne n'existe nulle part dans ce lot.

## 6. Expiration à 90 jours

- `expire_le = cree_le + 90 jours`, posé à la demande de dépôt.
- Tâche pg_cron `message-images-purge`, **une fois par jour à 03 h 41 UTC**, qui appelle la fonction
  Edge `message-images-purge` (porte : secret `COURRIELS_ENVOI_SECRET`, en-tête
  `x-courriels-secret`). Par lots de 200, au plus 25 lots par appel : lit les images dues, supprime
  les deux objets R2, puis marque la ligne `supprimee` (`supprimee_le = maintenant`). **La ligne
  reste.** Une ligne n'est marquée que si les deux objets sont partis ; sinon la nuit suivante la
  reprend. Sont dus (revue adverse finale 2 du 04/12, points 1 et 4) : toute image non supprimée
  dont `expire_le` est passé ; tout dépôt en attente dont le **dernier lien signé** a expiré (10 min,
  `derniere_demande_le`, sinon `cree_le`) et dont l'abandon est demandé ou qui a plus d'un jour ; et,
  **une fois**, toute ligne `supprimee` jamais confirmée dont le dernier lien a expiré et dont la purge
  n'a pas encore retiré les objets (`objets_retires_le` vide) : contenu refusé, abandon dont le retrait
  a échoué, abandon réussi (retrait refait sans effet), et les lignes de ce type déjà en base. Retirer un
  objet absent n'est pas une erreur (R2 rend 204 ou 404) : repasser deux fois est sans danger.
  `message_images_purge_marquer` pose `objets_retires_le` et garde l'heure d'une ligne déjà supprimée.
  Aucune ligne dont un lien de dépôt est encore valable n'est lue.
- La tâche n'est planifiée que sur un projet Supabase (pg_cron, pg_net et le coffre présents) ; elle
  suppose le secret du coffre `courriels_envoi_url` (déjà posé pour `push-envoi`) dont elle déduit
  l'adresse.

## 7. Tables (lecture directe, pour mémoire)

`com_message_images` et `com_message_coeurs` : RLS activée, lecture réservée aux participants du
fil (via `com_fil_lisible` / `com_message_lisible`), **aucune écriture directe**. Les colonnes
`cle_r2` et `cle_miniature` ne sont pas lisibles par un client. L'interface n'a pas besoin de lire
ces tables : tout passe par la lecture du fil et par `message-images-lecture`.

## 8. Gestes prévus côté interface (rappel du plan du 16/11, à réaliser par la seconde PR)

1. Joindre : choisir une photo, la compresser sur l'appareil (image ≤ 2 Mo, miniature ≤ 100 Ko),
   envoyer le message **texte**, puis `demander` → deux `PUT` → `confirmer`. Montrer les trois états
   du dépôt ; une phrase vraie par code de refus (§3.4), jamais « connexion » pour un refus du
   serveur.
2. Afficher : réserver la place avec `largeur` × `hauteur`, peindre `couleur_moyenne` en fond, puis
   la miniature (un seul appel `message-images-lecture` à l'ouverture du fil), puis l'image complète
   au toucher.
3. Image `supprimee` : « Image retirée après 90 jours », sans URL ni ré-essai.
4. Cœur : double toucher ou toucher du cœur sous la bulle ; mise à jour immédiate, retour arrière en
   cas d'échec (action courante, `DECISION-FLUIDITE-2026-11-07.md`).
5. Compte élève mineur : le bouton de pièce jointe n'est pas proposé (le serveur refuse de toute
   façon, `mineur_refuse`).

## 9. À savoir (limites connues)

- **Taille réelle de l'objet** : elle est tenue par le `content-length` signé à la demande (R2 refuse
  un envoi d'une autre taille), pas relue à la confirmation. Seuls les 16 premiers octets sont lus.
- **Contenu au-delà de l'en-tête** : l'en-tête prouve un type de fichier, pas qu'il s'agit d'une
  image lisible ni sans contenu piégé.
- **Pas de modération ni d'analyse du contenu** dans ce lot.
- **Compteur de l'heure** : il compte les dépôts *demandés* (confirmés ou non) ; un dépôt
  abandonné compte donc dans les 20.
- **Un message dont le dépôt a été annulé ou refusé** ne peut plus recevoir d'image (§1).
- `contenu_piece.ts` ne connaît pas WebP (il sert aux pièces d'identité) : le contrôle WebP est dans
  `_shared/r2/message_image.ts`. `cles.ts` porte une convention `messages/<conversation>/<pièce>`
  que personne n'emploie ; les images suivent la convention du plan (`fils/<fil>/<uuid>`) avec leur
  propre vérificateur.

## 10. Correctif du 16/11/2026 (lot IMAGES-CORRECTIF)

Constat du directeur en production : 6 envois, aucun appel à `confirmer`, le `PUT` vers R2 échoue
(`RefusImage.envoiStockage`) ; le destinataire voyait le mot « Image » sans photo ; l'expéditeur
voyait deux bulles. **Cause probable du `PUT` : la règle d'origine (CORS) manque sur le seau
R2_MESSAGING. Elle se règle dans Cloudflare, par le directeur : ce correctif n'y change rien et ne
le prouve pas.** Tant qu'elle manque, aucun envoi d'image n'aboutit.

- **Texte de remplissage** : `texteImageSeule = '[image]'` (`phrases_images.dart`, un seul endroit) ;
  `'Image'` (les deux messages d'essai en base) est lu de même quand le message porte une image.
  Ni la bulle ni l'aperçu de la liste ne l'écrivent ; la liste dit « Photo » (fr, en, ar) avec une
  petite icône image.
- **Migration `20261129200000_images_messagerie_non_confirmee.sql`** (installée par le pilote après
  fusion) : colonne `com_message_images.confirmee_le`, posée par `message_image_confirmer` ; règle de
  rendu ci-dessus dans `private.com_fil_json`. Les images confirmées avant la migration n'ont pas de
  date : la règle ne regarde que les images `supprimee`, et aucune image confirmée n'a encore été
  purgée (90 jours).
- **Une seule bulle** : la bulle locale garde l'identifiant du message serveur (`ProgressionImage`
  rapporte `messageCree` puis `depotCree`) ; la copie serveur n'est pas affichée tant que la bulle
  locale est en cours ou en échec, et la bulle locale s'efface une fois l'image confirmée relue.
- **Échec** : l'icône d'alerte ronde et la ligne « Non confirmé · Toucher pour réessayer » ouvrent un
  menu « Réessayer » (le même message : la RPC accepte de redemander le même dépôt) et « Supprimer »
  (`message-image-depot` action `annuler`, puis la bulle disparaît). Une cause qui ne change pas en
  réessayant (limite horaire, compte mineur) se dit par sa phrase et ne propose que « Supprimer ».
- **Phrase du stockage** : « L'envoi de l'image n'a pas abouti. Réessayez plus tard. » (la tournure
  « n'a pas pu être envoyée » est interdite par le contrôle `affirmation-reseau`).
- **Limite connue** : si `demander` échoue après la création du message (limite horaire, panne), le
  message `[image]` existe sans image côté serveur (les messages sont en ajout seul) ; « Supprimer »
  n'a alors aucun dépôt à annuler. Le destinataire le voit comme une bulle sans texte ni photo.

### 10 bis. Miniature qui reste un aplat de la couleur moyenne (constat du pilote, après l'ajout du CORS)

- **Prouvé** : le défaut n'est ni `ImageDeBulle` ni la compression. Sur un build web release servi en
  Chromium (Playwright, 1440 de large), une image violette 1080 x 1350 réduite par le canevas du
  navigateur, servie d'une autre origine (CORS), se peint dans la bulle. La préparation sur
  l'appareil (décodage, image 1600, miniature 320, couleur moyenne) prend 290 à 310 ms pour une
  photo de 4,4 Mo (4032 x 3024), avec Chromium sans carte graphique.
- **Défaut prouvé par un test** (qui échoue sans le correctif) : le port garde la liste des
  miniatures d'un fil une heure (`urlsMiniatures`). Une image arrivée après cette lecture n'y
  figure pas ; le fil l'avait déjà marquée « demandée » et ne redemandait jamais : la bulle restait
  l'aplat de la couleur moyenne. La visionneuse, elle, demande l'image complète à chaque ouverture
  (appel frais) : elle affichait la vraie image. Cela explique le destinataire. **Pour
  l'expéditeur, une course est possible (une lecture du fil entre la confirmation côté serveur et le
  retrait de la liste gardée) mais n'est pas prouvée** : aucun accès à R2 ni à la fonction de
  lecture en production.
- **Correctif** : si une image visible n'est pas dans la liste rendue, le fil relit une fois le
  serveur sans le cache (`miniatures(frais: true)`) ; si la miniature est en échec ou sans adresse,
  la bulle va chercher l'image complète (`repli`) au lieu d'un aplat muet.
- **Chargement** : tant que les pixels n'arrivent pas, la couleur moyenne porte le reflet lent du
  `Skeleton` (`ReflecAttente`, `AppMouvement.refletSquelette`) ; il s'arrête à la première image et
  reste fixe sous « réduire les animations ». Le cercle de progression de l'expéditeur est gardé.
- **Où passe le temps** : seule la préparation est mesurée (ci-dessus). Les autres temps ne sont
  pas connus : chaque envoi écrit désormais dans la console du navigateur des lignes
  `[images-temps]` (message créé, demande du dépôt, `PUT` image, `PUT` miniature, confirmation,
  préparation, lecture des adresses signées), à relever au prochain essai en production.

### 10 ter. Photo jamais peinte, ni chez l'expéditeur ni chez le destinataire (urgence du 16/11, IMAGE-EXPEDITEUR)

- **Constat en production** : serveur sain (image confirmée, `com_fil_json` et `message-images-lecture`
  répondent) ; la bulle reste un aplat de la couleur moyenne avec le reflet, sans fin.
- **Reproduit dans Chromium** (build web release, Playwright, 1440) avec le vrai `FilDiscussion` et la vraie
  compression du navigateur : si le `GET` de l'adresse signée est servi **sans `Access-Control-Allow-Origin`**,
  `Image.network` (lecture par octets, `fetch`) est refusé par le navigateur ; la miniature échoue, le repli vers
  l'image complète échoue de la même façon, la bulle reste l'aplat. Avec l'en-tête, tout se peint. Captures :
  `docs/current/captures/E2E/IMAGE-EXPEDITEUR/`.
- **Non prouvé** : que la règle CORS du seau n'autorise pas le `GET` depuis l'origine de l'application (aucun accès
  à Cloudflare). Cela reste à vérifier par le directeur. Le correctif ne remplace pas cette règle : il rend
  l'affichage robuste quelle qu'elle soit.
- **Correctif** : `Image.network(..., webHtmlElementStrategy: WebHtmlElementStrategy.fallback)` dans
  `ImageDeBulle` (miniature, repli et visionneuse). L'image se lit d'abord par octets ; si le navigateur refuse,
  elle passe par une balise `<img>`, qui n'exige aucun en-tête CORS. Limites : la copie « Enregistrer l'image »
  lit toujours les octets (`http.readBytes`) et exige donc le CORS ; le rendu par balise `<img>` ne passe pas par
  le décodage à la taille d'affichage.

## 11. Secours par le serveur, sondes et trace d'envoi (lot C3, 03/12/2026, revu le 03/12 au soir et le 04/12)

**Constat du directeur (03/12)** : plus aucune photo du chat ne se peint, ni envoyée ni reçue,
anciennes comprises. **Cause non établie.** Le serveur rend bien les adresses signées et lit les objets
(voir `RETOURS-TERRAIN-INSCRIPTIONS.md`, R51 ; cause localisée le 11/12 : `REPRISE-2026-12-10/C3-PHOTOS-CHAT.md`). L'hypothèse restante est que le GET du navigateur vers R2
ne rend pas d'image ; elle n'est pas prouvée, les deux sondes ci-dessous sont faites pour la trancher.
**Second défaut ouvert** : depuis le 01/12, aucun envoi d'image n'atteint le serveur. La cause n'est pas
trouvée dans le code ; la trace d'envoi ci-dessous désignera l'étape.

- **Contrat ajouté** à `message-images-lecture` (même jeton, mêmes droits par
  `message_images_a_signer`, UNE requête à la base par appel) :
  - `{ fil_id, octets: true, image_ids: [1 à 12 uuid], diag? }` : les miniatures demandées ;
  - `{ fil_id, octets: true, image_id, diag? }` : l'image complète ;
  - réponse `{ images: [{ id, mime, octets_base64 }] }` ; une image absente, retirée ou d'un autre fil
    n'y figure pas. Taille bornée à la lecture (100 Ko par miniature, 2 Mo par image), et lecture de
    l'objet coupée à 10 s (`AbortSignal.timeout`) ;
  - `diag` : ce que le navigateur a vu (voir plus bas), au plus 40 caractères `[A-Za-z0-9:_.-]`, sinon
    ignoré ; jamais une adresse.
- **Plafond (revu le 04/12 : il ne gêne qu'un abus)** : `public.message_images_octets_debit(p_miniatures,
  p_completes)`, migration `20261210212000`, table `rate_limits`, seau `octets-images:<md5 du compte>`,
  débité avant toute lecture de R2. Pondéré : une miniature vaut 1 point, une image complète 20 (environ
  20 fois plus d'octets). **Seau à fuite** de 6 000 points, qui se vide de 6 000 points par heure
  (1 point toutes les 0,6 s) : aucune frontière d'heure, donc aucun double débit à l'heure pleine. Un
  refus ne fait pas monter le niveau. Au-delà : **429 `limite_lecture`**, que la bulle dit en clair
  (`com.messages.images.refus.limiteLecture`). Débit en échec dans la base : la cause vraie (`refusBase`,
  500 `depot_impossible` pour une erreur inconnue), jamais un permis, et le code et le message de l'erreur
  sont journalisés (revue adverse finale du 04/12, point 5).
  *Calcul* : usage intense = 3 fils de 200 photos parcourus deux fois sans aucune mémoire du client
  (1 200 points) plus 60 aperçus en grand (1 200 points), soit 2 400 points, 2,5 fois sous le plafond ;
  avec la mémoire du client (24 Mo), le second parcours ne coûte rien (1 800 points). Mesure locale sur
  50 000 seaux (EXPLAIN ANALYZE, BUFFERS) : `SELECT ... FOR UPDATE` 0,051 ms (3 pages en mémoire, index
  `rate_limits_pkey`), `UPDATE` 0,091 ms (6 pages), premier appel 1,185 ms, appel chaud 0,028 ms en moyenne
  sur 200.
- **Deux sondes, qui ne prouvent pas la même chose** :
  - *la sonde du navigateur* (client, une fois par session et par compte, 4 s au plus,
    `AppDelais.sondeImageNavigateur`) fait un GET de l'adresse signée qui n'a pas peint et envoie le
    résultat dans `diag` : `http:<statut>`, ou `erreur:ClientException` (dans un navigateur : réponse
    illisible, CORS ou réseau, sans pouvoir les distinguer), `erreur:Timeout`, `erreur:autre`. Elle dit
    ce que **l'appareil** reçoit de R2 ;
  - *la sonde du serveur* signe l'adresse de la première image de l'appel comme pour le navigateur, la
    rejoue depuis Supabase avec l'en-tête `Origin` du navigateur (seulement `https://` ou `localhost`),
    5 s au plus, **une fois par minute et par instance, jamais attendue** (`EdgeRuntime.waitUntil`,
    revue du 04/12) : la réponse aux lectures n'en dépend plus. Elle dit ce que **R2 répond à cette origine** (statut,
    `code_r2`, en-tête CORS), pas ce que voit l'appareil ;
  - les deux s'écrivent dans le même journal `images-secours sonde` : `{diag, statut, code_r2, cors,
    type, origine}`, ou `{diag, sonde_serveur, origine}` si la sonde du serveur n'a pas abouti. Aucune
    adresse signée dans les journaux. **À lire après la première photo en échec.**
- **Client** : `ImageDeBulle(secours:, secoursComplet:)`. Une source est en échec si elle lève une
  erreur, si ses octets ne forment pas une image, ou si **rien n'est peint au bout de 6 s**
  (`AppDelais.imageSansCadre`, minuterie annulée au premier cadre ou au démontage) ; elle est alors
  abandonnée (jamais réaffichée) et la suivante est essayée. Ordre : avec une miniature, secours des
  miniatures, puis image complète du serveur (au-delà des 200 plus récentes, le secours des miniatures
  est vide), puis repli vers l'adresse de l'image complète ; sans miniature, repli, secours,
  image complète du serveur. Chacune une seule fois, jamais une boucle ; une photo arrivée fil ouvert
  (introuvable, puis adresse, puis repli en échec) passe au secours. **Revue du 04/12** : chaque demande
  de secours est bornée par `AppDelais.requeteMax` ; une demande en **erreur** (réseau, délai dépassé,
  plafond) arrête la chaîne, et la bulle affiche « La photo ne s'affiche pas pour le moment. » (ou la
  phrase du plafond) avec « Réessayer », qui relit la seule source en erreur ; la même relecture part
  d'elle-même au retour du réseau. La minuterie de 6 s est suspendue quand l'onglet est caché et
  annulée dès les premiers octets reçus (une miniature lente n'est pas un échec). Au renouvellement de
  l'adresse d'une miniature déjà peinte, l'image reste à l'écran, sans reflet ni fondu. L'aperçu en grand
  essaie le secours quand l'adresse complète échoue sans miniature, puis affiche l'erreur avec
  « Réessayer » (plus de reflet sans fin). Les demandes de miniatures d'un
  même fil arrivées en 32 ms partent en UN appel (`AppMouvement.regroupementSecoursImages`, 12 au plus).
- **Mémoire de l'adaptateur** : clés préfixées par le compte ; tout est vidé (octets, lots en attente
  avec leurs minuteries, adresses des miniatures) à la déconnexion ou au changement de compte ;
  miniatures gardées dans un budget de **24 Mo** (du plus ancien lu au plus récent : de 240 à plus de 800
  miniatures) et 3 images complètes, valables 12 h : un fil de 200 photos relu après le démontage de ses
  bulles ne redemande rien. **Seule une réponse vide prouvée par le serveur** est retenue 2 min
  (`AppDelais.secoursVideGarde`) ; une erreur réseau ou un délai dépassé n'est jamais retenu. Un lot en
  échec passager a **une seule** nouvelle tentative groupée après 2 s (`AppDelais.reessaiSecoursImages`),
  puis chaque bulle passe en échec avec « Réessayer » ; au plus **deux** images complètes lues en même
  temps par le serveur, jamais N en parallèle. L'aperçu en grand reprend
  les octets de miniature déjà lus ; si l'image complète ne se lit pas et que le serveur ne la rend pas,
  la miniature reste à l'écran. « Enregistrer l'image » prend les octets du serveur quand l'adresse ne
  se lit pas.
- **Trace de l'envoi** (`lib/core/communications/trace_envoi_image.dart`) : une miette de supervision
  (catégorie `photos-chat`) au début de chaque étape (`choix`, `preparation`, `message`,
  `demandeDepot`, `depotImage`, `depotMiniature`, `confirmation`) et à la fin ; un arrêt envoie un
  avertissement `envoi de photo arrete` avec l'étape et la classe de l'erreur seulement (pour une
  `PlatformException` du sélecteur, son code, s'il est sûr). **Revue du 04/12** : chaque étape est
  bornée (préparation 45 s, dépôt de l'image 90 s, les autres `AppDelais.requeteMax`), et un délai
  dépassé est tracé comme un arrêt à son étape (classe `Timeout`). **Deux issues différentes**
  (revue adverse du 04/12, point 12) : une **préparation** coupée lève `TimeoutException` dans le fil, qui
  pose la phrase `preparationBloquee` (dite avec la ligne « Non confirmé · Toucher pour réessayer »,
  lecteur d'écran compris) et propose « Réessayer » ; une étape de l'**adaptateur** coupée (demande de
  dépôt, dépôt, miniature, confirmation) devient `EchecImage(reseau)`, donc aussi « Réessayer ».
  Un choix de photo en échec affiche une phrase sous le champ (accès refusé, ou choix qui n'a pas
  abouti). **Limite** : aucun journal d'erreurs client n'existe côté serveur ; la trace n'est visible
  qu'avec Sentry, dont le secret `SENTRY_DSN_FLUTTER` est facultatif dans `flutter-deploy.yml` : le
  directeur doit vérifier qu'il est posé, sinon la trace ne part nulle part.
- **Revue adverse du 04/12 (PR #814, points 1 à 11), ce qui change** :
  - *lecture R2 passagère* : la fonction ne fait plus disparaître une image dont la lecture de R2 a
    échoué (avant : réponse 200 sans elle, inscrite comme vide prouvé 2 min). Elle rend
    `{ id, erreur: 'lecture_passagere' }` (`entreeSecours`, `_shared/r2/message_image.ts`) ; seul un objet
    réellement absent, vide ou trop lourd manque à la réponse. Le client relit une fois, en groupe, les
    seules images passagères, puis lève `EchecImage(stockageIndisponible)`, qui se réessaie et n'est
    jamais retenu comme vide ;
  - *bornes* : la bulle ne borne plus le futur du port (avant : 20 s comptant aussi la file d'attente et
    la tentative groupée, puis la réussite tardive ignorée). Ce sont les bornes du port qui font foi, une
    par étape (`AppDelais.requeteMax` sur chaque appel). Et la bulle **réécoute le cache**
    (`EcouteImagesFil.octetsArrives`) : quand elle n'a rien de peint ou qu'elle est en échec, des octets
    arrivés plus tard sont peints d'eux-mêmes ;
  - *aperçu en grand* : l'adresse complète qui arrive après la miniature n'est plus prise pour un
    renouvellement (même chemin R2, `memeObjetImage`). L'image complète remplace la miniature dès
    qu'elle est peinte ; la miniature reste dessous jusque-là. Un vrai renouvellement (même objet, seule
    la signature change) garde l'image peinte ;
  - *bulle en erreur* : la phrase et « Réessayer » restent tant que la nouvelle adresse n'est pas peinte
    (plus de clignotement au renouvellement) ;
  - *confirmation coupée* : si un nouvel essai reçoit `deja_une_image` pour la même clé de message, le
    client relit l'état de la ligne (`com_message_images.etat`, RLS des participants) ; `confirmee`
    prouve que la photo est arrivée, et elle est montrée envoyée, sans second envoi ;
  - *dépôt* : à 90 s, le PUT est vraiment interrompu (`http.AbortableRequest`), et aucun second PUT ne
    part pour la même clé tant que le premier n'est pas fermé ;
  - *préparation* : « Réessayer » reprend la préparation en cours au lieu de relancer une compression ;
  - *plafond* : la phrase dit la vérité (fr, en, ar) : rien ne relit seul, elle invite à toucher
    « Réessayer » dans quelques minutes ;
  - *SQL* : l'heure est lue **après** le `SELECT ... FOR UPDATE`, et jamais avant la dernière heure
    écrite (`GREATEST(clock_timestamp(), updated_at)`) : `updated_at` ne recule jamais (scénario, cas g).
    Mesure refaite sur 50 000 seaux : premier appel 0,92 ms, appel chaud 0,025 ms en moyenne sur 200,
    `SELECT ... FOR UPDATE` 3 pages, `UPDATE` 6 pages ;
  - *trace* : le test intercepte l'avertissement réellement émis par la supervision
    (`Supervision.temoin`, réservé aux tests).
- **Revue finale du 04/12 (PR #814), ce qui change** :
  - *photo restée « en attente » chez son auteur* (application fermée ou tuée pendant l'envoi) : le
    serveur rend l'image en attente à son auteur seul, et rien ne la traitait ; la bulle avait un reflet
    sans fin, sans phrase ni action. **Peut-être le constat du directeur ; non prouvé.** Désormais : « L'envoi
    de cette photo n'a pas abouti. », aucun cadre ni reflet, et « Supprimer » (icône d'alerte) par le chemin
    qui existait déjà, `message_image_annuler` (dépôt abandonné, le message n'est plus rendu par
    `com_fil_json`) ; ~~aucune RPC ni migration ajoutée~~. **Remplacé par** la revue adverse finale 2 du
    04/12 : l'intention d'abandon posée en base par `message_image_poser_abandon` (§3.3 bis), l'âge compté
    depuis `derniere_demande_le`, migration `20261210212000`, et pour l'ancien client l'intention posée par
    `annuler` (§3.3, revue 3). Un autre participant ne voit toujours pas l'image en attente (scénario
    `scenarios_images_messagerie.sql`) ;
  - *image complète du secours* : bornée à `AppDelais.depotImageMax` (90 s, comme le dépôt), les
    miniatures à `AppDelais.requeteMax` ; une réponse arrivée après la borne va dans la mémoire du même
    compte et la bulle qui écoute la peint ;
  - *file des images complètes* : une lecture qui attend son tour est abandonnée quand sa bulle
    disparaît, si personne d'autre ne l'attend (`AbandonImagesFil`) ;
  - *aperçu* : adresse complète en échec et miniature connue, le secours complet est essayé ; s'il
    échoue aussi, la miniature reste. Une erreur de l'image complète ne couvre plus une image déjà
    peinte : la phrase et « Réessayer » se posent dans un cadre arrondi au bas de l'image, et le repli est
    essayé ;
  - *« Enregistrer »* : une phrase par cause (`enregistrementLimite`, `enregistrementServeur` pour le
    stockage, le délai ou le réseau, `enregistrementAbsente`) ; seul un refus de l'appareil ou du
    navigateur dit encore « votre appareil » (`enregistrementEchec`).
- **Relecture adverse du 04/12 (PR #814, 5 points), ce qui change** :
  - *photo en attente* : la phrase de l'envoi non abouti et « Supprimer » ne s'affichaient pas seulement
    après un abandon, mais pour toute image en attente sans brouillon local, donc aussi pendant un envoi
    qui avance depuis un autre appareil. L'abandon n'est plus dit qu'avec une preuve : l'âge de l'image
    côté serveur (~~`com_message_images.cree_le`, déjà lisible par les participants : droit de colonne et
    RLS `com_fil_lisible` vérifiés en lecture seule ; **aucune migration**~~ ; **remplacé par** l'âge
    `age_s` de `message_image_lire_depot`, compté depuis `derniere_demande_le`, migration
    `20261210212000`, §3.3 et revue adverse finale 2, point 2) dépasse
    `AppDelais.depotImageAbandonne`, 10 min (borne totale d'un dépôt 90 s, marge large). Avant : une
    ligne d'attente, « Cette photo n'est pas encore arrivée. », sans reflet ni action. Date illisible :
    l'attente seule, jamais l'abandon. ~~**Limite** : `message_image_demander` ne remet pas `cree_le` à jour
    quand le même message redemande un dépôt ; une relance faite plus de 10 min après la première
    tentative, depuis l'appareil qui a le brouillon, s'affiche « non aboutie » sur un autre appareil de
    l'auteur, et « Supprimer » y reçoit alors `false` (image confirmée) et montre la photo~~ ; **limite
    levée** : une redemande remet `derniere_demande_le` (migration `20261210212000`, revue adverse finale 2,
    point 2) ;
  - *« Supprimer »* attend la réponse de l'annulation : `true`, le message disparaît ; `false` (image
    confirmée entre-temps), l'image s'affiche ; échec, une phrase par cause (réseau, refus du serveur,
    délai). **Limite** : `false` vaut aussi pour une image déjà supprimée ; elle s'affiche alors comme
    confirmée jusqu'à la prochaine lecture du fil ;
  - *réponse tardive (après 90 s)* : la place de la file n'est libérée qu'à la vraie fin de l'appel, et
    la réponse ne remplace jamais le futur d'une relance déjà en vol ou en file ;
  - *« Enregistrer »* : hors ligne ou réseau, la cause de l'appareil (`enregistrementReseau`) ; délai
    dépassé, `enregistrementDelai` ; seul un refus du stockage dit « ce n'est pas votre appareil »
    (`enregistrementServeur`), jamais quand le réseau manque (K-59) ;
  - *captures R3* (`docs/current/captures/E2E/C3-PHOTOS/`, 390 et 1440, fr et ar) : `envoi-non-abouti-*`,
    `envoi-non-abouti-supprimer-echec-*`, `cadre-erreur-miniature-*` (composant isolé, repli sans réponse :
    dans l'aperçu réel ce cadre ne dure que le temps du repli), `enregistrer-<cause>-*`. Elles ont montré un
    défaut, corrigé : les lignes « non arrivée », « non aboutie » et « retirée » s'écrivaient à l'encre
    atténuée de la page sur la bulle violette de soi.
- **Vérification du pilote du 04/12 (PR #814, 5 points), ce qui change** :
  - *point 1, « Supprimer »* : l'annulation passe d'abord par `message_image_lire_depot`, qui lève
    `depot_indisponible` (410) pour une image confirmée, retirée ou de plus d'un jour ; « Supprimer » ne
    recevait donc jamais `annule: false`. Sur ce 410 (et sur `annule: false`), l'adaptateur relit l'état de
    l'image (`com_message_images.etat`, `cree_le`) et rend une issue (`IssueAbandon`) : *confirmée*,
    l'image s'affiche ; *retirée* (supprimée, ou encore en attente après plus d'un jour), le message
    n'est plus montré, sans phrase d'échec. État illisible : le refus remonte avec sa phrase
    (`abandonIndisponible`). Une phrase par cause, sans jamais nommer la connexion (règle EA-HL-DOUBLE-1d :
    le bandeau hors ligne le dit déjà) : `abandonEnCours`, `abandonIndisponible`, `abandonApplication`,
    `abandonServeur`, `abandonDelai`, `abandonReseau`. **Limite** : le message masqué ainsi l'est sur cet
    appareil ; il revient à la lecture suivante du fil jusqu'à la purge de la nuit ;
  - *point 2, l'âge jugé par le serveur* : `message_image_annuler` refuse (`ImageDepotEnCours`, 55000)
    un dépôt en attente de moins de 10 min à l'horloge de la base (`clock_timestamp() - cree_le`), et
    `message_image_lire_depot` rend `age_s`. La fonction Edge `annuler` refuse `depot_en_cours` (409)
    **avant** de retirer les objets de R2 (elle les retire avant d'appeler la RPC, et la purge ne prend
    que les lignes non supprimées : le refus de la RPC seul ne protégerait pas un dépôt en cours).
    *Remplacé par la revue adverse finale 2, points 2 à 4 : la RPC passe d'abord, sous verrou, l'âge part
    du dernier lien, et la purge repasse sur les lignes supprimées.*
    Migration `20261210212000` (non installée au 04/12 : réécrite, `CREATE OR REPLACE` à signature
    identique, porte candidat de `20261129500000` conservée, aucun DROP, DELETE ni TRUNCATE). Côté client,
    l'âge vient de la base (remplacé par la revue adverse finale du 04/12, point 2 : l'ancre de
    `ancreServeurProvider` vaut toujours `null` en production, faute de `lireMaintenantServeur` dans
    `portSeancesFamilleProvider`, DB-TRV-07 ; `instantServeurImagesProvider` est supprimé) ;
  - *point 3* : la place d'une image complète est libérée au plus tard 90 s + 30 s
    (`AppDelais.finTardiveMax`) après son départ, même si l'appel ne finit jamais ;
  - *point 4* : quand la réponse tardive arrive, une relance encore en file relit `_octetsLus` au moment
    de partir et ne part pas ; une relance déjà en vol n'est jamais relancée ;
  - *point 5* : « Cette photo n'est pas encore arrivée. » porte l'icône d'horloge (`AppIcons.horloge`),
    plus celle de l'image retirée. Captures `envoi-non-abouti-*` refaites ;
  - *« Enregistrer »* : `enregistrementReseau` et `abandonReseau` ne parlent plus de la connexion
    (EA-HL-DOUBLE-1d, lot 5 de la CI rouge) ;
  - contre-épreuves : chaque nouveau test Flutter, le test Deno et les scénarios SQL échouent sans leur
    correctif.
- **Revue adverse finale du 04/12 (PR #814, 7 points), ce qui change** :
  - *point 1, contenu refusé à la confirmation* : voir §3.2. Avant, `confirmer` retirait les objets puis
    appelait `message_image_annuler`, que le délai de 10 min refusait toujours (la confirmation arrive dans
    les 10 min des liens PUT) ; l'erreur, rendue dans `{ error }`, n'était pas lue : objets retirés, ligne
    « en attente » jusqu'à la nuit. Scénario : `scenarios_images_messagerie.sql` §5 ter (droits :
    `service_role` seulement ; un compte est refusé, 42501 ; paramètres nuls, 22023 ; autre auteur, sans
    effet ; dépôt de moins de 10 min passé à `supprimee`, une fois ; message plus rendu à son auteur) ;
  - *point 2, l'âge d'un dépôt en attente* : `DepotsEnAttenteFil.ageDepot` rend l'âge **calculé par la
    base** (`age_s` de `message_image_lire_depot`, appelée directement par le client, droit
    `authenticated`, porte de l'auteur). Ni horloge de l'appareil, ni ancre. L'abandon est dit quand cet
    âge passe `AppDelais.depotImageAbandonne` (10 min). Sous la borne, une minuterie fait **relire** l'âge
    à la base au moment où il devrait la passer (marge `AppDelais.margeAgeDepot`, 5 s) : la décision reste
    à l'âge relu. Âge illisible : relu après `AppDelais.relectureAgeDepot` (1 min), jamais d'abandon. La
    base ne rend plus le dépôt (`ImageIntentionIndisponible` : plus d'un jour, ou plus en attente) : hors
    délai, « Supprimer » relit l'état (image confirmée entre-temps : elle s'affiche). Test par les
    providers de production (`imagesDuFil`, `SourceImagesPort`, `MessagesMetierSupabase`) :
    `test/features/com_messages/photos_chat_c3_revue_finale_test.dart` ;
  - *point 3, « Supprimer » sur une bulle locale en échec dans les 10 min* : la copie du serveur reste
    masquée chez l'auteur (`_inaboutisSupprimes`). Sur `depot_en_cours` (409), l'âge est lu à la base et
    l'abandon repart quand il passe la borne (illisible : 1 min plus tard) ; abandonné, le message reste
    masqué ; image confirmée entre-temps, elle revient ; échec vrai (réseau, refus du serveur, délai), la
    bulle revient avec sa phrase et « Supprimer ». Plus aucune erreur avalée sur ce chemin. La limite
    d'alors (fil fermé avant la borne : le message revenait) est levée par la revue adverse finale 2,
    point 1 (intention posée en base) ;
  - *point 4, la liste des miniatures en échec* (délai de 20 s, 5xx, réseau) : chaque photo confirmée sans
    adresse lance son repli et le secours du serveur au lieu du reflet sans fin ; si tout échoue, la bulle
    dit sa phrase avec « Réessayer ». La liste est relue au retour du réseau (`horsLigneProvider`). Captures R3 `liste-en-echec-*` (390 et 1440, fr et ar) ;
  - *point 5* : voir le plafond ci-dessus ;
  - *point 6* : `abandonApplication` dit « Fermez puis rouvrez la conversation, puis réessayez. » (fr, en,
    ar) : « Rechargez la page » était faux dans les applications Android et iOS ;
  - *point 7, l'ancienne application (celle de `main` avant cette PR)* : après l'installation de la
    migration et le redéploiement de `message-image-depot`, son « Supprimer » sur une bulle d'image en
    échec appelle `annuler` sans attendre et avale l'erreur. Dans les 10 min du dépôt (presque toujours),
    le serveur refuse (409 `depot_en_cours`) : le dépôt reste « en attente », et le message revient chez
    son auteur à la lecture suivante du fil, parfois comme dernier message de la liste des fils. Cette
    ancienne version ne sait pas l'afficher autrement que comme une bulle sans photo et sans
    « Supprimer » ; rien ne termine l'abandon côté serveur avant la purge de la nuit (dépôts de plus d'un
    jour, tâche de 03:41). Les autres participants ne voient jamais ce message. La limite dure tant qu'un
    appareil garde l'ancienne version en mémoire (onglet ouvert, PWA non rechargée) ;
  - *non joués par la CI* : `scenarios_images_messagerie.sql`, `scenarios_image_candidat.sql` et
    `scenarios_c3_photos_octets_debit.sql` ne sont pas nommés dans `ci.yml` (liste du directeur) : rejoués
    à la main sur un Postgres nu (stub, toutes les migrations, puis chaque scénario).
- **Revue adverse finale 2 du 04/12 (tête 1081b4ab, 8 points), ce qui change** :
  - *point 1, une photo supprimée revenait quand le fil était fermé* : l'intention d'abandon est posée en
    base (§3.3 bis), colonne `abandon_demande_le` ; le message n'est plus rendu à son auteur, ni
    confirmable, ni redemandable, et la purge retire ses objets après l'expiration de son dernier lien ;
  - *point 2, la garde des 10 min ne couvrait pas une relance* : `message_image_demander` (branche de
    redemande) pose `derniere_demande_le = clock_timestamp()` ; `age_s`, le refus d'`annuler` et la purge
    partent de ce dernier lien (`cree_le` ne bouge pas : la limite de 20 par heure et le délai d'un jour
    restent comptés depuis la première demande) ;
  - *point 3, course entre annuler et une confirmation tardive* : RPC d'abord, sous verrou, retrait R2
    seulement si elle rend vrai (§3.2, §3.3) ;
  - *point 4, objets orphelins* : la purge repasse une fois sur les lignes `supprimee` jamais confirmées
    après l'expiration de leur dernier lien (§6), colonne `objets_retires_le`, index partiel
    `com_message_images_a_repasser` ;
  - *point 5* : un dépôt que la base ne rend plus n'est lu comme abandonné qu'après relecture de son état
    (confirmé entre-temps : jamais « n'a pas abouti ») ; l'âge n'est jamais lu pour un message qui n'est
    pas de soi ;
  - *point 6* : ce document et le commentaire de `annuler` disent ce que fait le code sans la migration
    (500 `depot_impossible` pour le secours ; aucun refus d'un abandon récent, comme sur `main`) ;
  - *point 7* : le test de la liste en échec vérifie l'image peinte (un `Image` à `MemoryImage` portant
    les octets du secours, décodée, sans `cleEchec`), avec une contre-épreuve (d'autres octets ne passent
    pas pour la photo) ;
  - *point 8* : captures en thème sombre de la bulle violette et des états nouveaux, à 390 et 1440 ;
  - scénarios : `scenarios_images_messagerie.sql` §8 bis (intention puis confirmation refusée, intention
    puis purge après 10 min, un autre auteur refusé, relance après 10 min puis abandon refusé tant que le
    nouveau lien est valable, contenu refusé puis purge après l'expiration du lien), 109 contrôles ;
    `scenarios_image_candidat.sql` vieillit aussi `derniere_demande_le` ; la liste blanche des fonctions
    volatiles nomme `message_image_poser_abandon`. Migration : 0 DELETE, 0 DROP, 0 TRUNCATE.
- **Revue adverse finale 3 du 04/12 (tête 3683ab31, 3 points), ce qui change** :
  - *point 1, l'ancien client face à la nouvelle base* : son « Supprimer » n'appelle que `annuler` ; sous
    10 minutes, la RPC refusait (409) et la photo revenait à son auteur au rechargement, jusqu'à un jour.
    `annuler` pose désormais l'intention au nom du même appelant et répond `abandon_pose` (§3.3) ; le
    nouveau client lit `abandon_pose` comme un abandon. Preuves : six tests Deno de `annulerDepot`
    (contre-épreuve : sans le repli, trois rougissent), scénario §8 ter (contre-épreuve : sans l'intention,
    le fil rend encore la photo, rouge), 115 contrôles ;
  - *point 2* : le `_peint` de `photos_chat_c3_test.dart` exige des octets égaux, une `RawImage` décodée et
    aucune `cleEchec` (`echecAdmis` pour le seul test où la phrase d'échec est voulue sous une miniature
    peinte) ; contre-épreuve : des octets illisibles de la bonne longueur ne passent pas pour une image
    peinte (l'ancien `_peint`, à la seule longueur, rougit ce test) ;
  - *point 3* : les puces dépassées du §11 sont marquées « Remplacé par » ; `depot_en_cours` entre au
    tableau du §3.4 et `limite_lecture` aux refus du §4.2. Migration : 0 DELETE, 0 DROP, 0 TRUNCATE.
- **Coût** : rien de plus tant que les adresses se lisent ; en cas d'échec, une requête à la base par
  appel groupé (la RPC de lecture, déjà mesurée) plus le débit du plafond, et les octets passent par la
  fonction Edge au lieu de R2 directement.
- **À installer par le pilote** : la migration `20261210212000_c3_photos_octets_debit.sql` **avant** de
  redéployer `message-images-lecture` (sans elle, `message_images_octets_debit` manque et le secours
  répond **500 `depot_impossible`**, pas 503) **et** `message-image-depot` (sans la migration : le
  `message_image_annuler` de production abandonne à tout âge, rien ne refuse un abandon récent, comme sur
  `main` ; `message_image_abandonner_contenu_refuse` manque, l'abandon d'un contenu refusé est journalisé
  en échec, rien n'est retiré et la ligne reste « en attente » jusqu'à la purge d'un jour). Le client lit
  `age_s` directement : sans la migration, l'âge est illisible et l'abandon n'est jamais dit ; « Supprimer »
  ne trouve pas `message_image_poser_abandon` et ne fait que l'`annuler` d'avant. Le scénario
  `supabase/tests/scenarios_c3_photos_octets_debit.sql` est à nommer dans `ci.yml`.
