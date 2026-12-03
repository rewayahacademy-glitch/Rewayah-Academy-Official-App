# 04. Courriels : inventaire, traduction payante, langue, délivrabilité (mission §7 et §8)

## Ce qui n'est pas prouvé

- **Le coût réel n'est pas lu sur la facture Google Cloud**, qui ne m'est pas accessible. Il est
  estimé à partir des envois enregistrés dans `courriels_sortants`.
- Les modèles de courriels d'authentification **réellement installés dans le tableau de bord
  Supabase** ne me sont pas lisibles. Je décris ceux du dépôt.
- Le rendu n'a été contrôlé dans aucune messagerie réelle (Gmail, Outlook, Yahoo, mode sombre).

## 1. Inventaire

### 1.1 Courriels d'authentification (envoyés par Supabase Auth)

| Modèle | Fichier | Contenu | Langues |
| :--- | :--- | :--- | :--- |
| Lien de connexion | `supabase/templates/magic_link.html` | Bouton « Me connecter » (`{{ .ConfirmationURL }}`), puis le code `{{ .Token }}`, « valable une heure, ne sert qu'une fois » | fr, en, ar, es, pt |
| Confirmation d'inscription | `confirmation.html` | idem | idem |
| Invitation | `invite.html` | idem | idem |
| Changement d'adresse, réauthentification, récupération | `email_change.html`, `reauthentication.html`, `recovery.html` | idem | idem |

Source unique : `supabase/functions/_shared/courriel/auth_modeles.ts`, générés par
`supabase/templates/generer.ts`. La langue vient de `.Data.langue`, écrite par l'application à
la demande du lien (`service_auth.dart`). **Ces courriels ne coûtent aucune traduction.**
Sujets en cinq langues dans `supabase/templates/sujets.txt`, à coller dans le tableau de bord ;
`config.toml` ne porte que les sujets français.

Défauts :

- Le lien passe avant le code, alors que le code est le seul moyen qui marche depuis un
  navigateur intégré (`02`, P0-B).
- Le sujet est identique d'un envoi à l'autre : les messagers les empilent dans un même fil, et
  la personne ouvre le plus ancien (`02`, P1-A).
- Un compte créé par Google ou par invitation n'a pas de `langue` dans ses métadonnées
  (27 comptes sur 140 créés depuis le 20/11) : il reçoit le français.

### 1.2 Courriels de l'application (66 modèles)

Table `public.courriels_sortants`, envoi par l'Edge `courriels-envoi` chaque minute, SMTP
Google Workspace, 5 essais. Total en production : 3 685 envoyés, 79 annulés.

Catégories et expéditeurs (`docs/current/COURRIELS.md`) : compte et classes (support),
inscription (inscriptions), facturation (invoices), recrutement (recrutement), direction et
nouvelles (contact).

Modèles écrits par langue :

| Langue | Écrits | Manquants |
| :--- | ---: | :--- |
| fr | 66 | aucun |
| ar | 65 | `invitation_associe` |
| en | 51 | 15 : `admission_precisions`, `admission_recue`, `admission_refusee`, `attente_candidat`, `compte_enseignant_valide`, `coordonnees_versement_changees`, `coordonnees_versement_validees`, `entretien_a_replanifier`, `entretien_rappel`, `entretien_rappel_direction`, `entretien_reserve`, `entretien_tenu`, `invitation_associe`, `invitation_famille_importee`, `message_candidat_recu` |
| es, pt | 44 | 22 (liste sous le tableau) |

Liste exacte des 22 pour es et pt : `admission_acceptee`, `admission_precisions`,
`admission_recue`, `admission_refusee`, `admission_reprise`, `attente_candidat`,
`compte_enseignant_valide`, `coordonnees_versement_changees`, `coordonnees_versement_validees`,
`entretien_a_replanifier`, `entretien_creneau_ouvert`, `entretien_rappel`,
`entretien_rappel_direction`, `entretien_reserve`, `entretien_tenu`, `horaire_ouvert`,
`invitation_associe`, `invitation_candidat_importe`, `invitation_enseignant`,
`invitation_famille_importee`, `message_candidat_recu`, `retenu_entretien`.

Les plus gros volumes : `lien_inscription` (ar 1 426, fr 111, en 71, pt 4), `attente_candidat`
(ar 516, en 71, fr 65, pt 4), `message_candidat_recu` (ar 374, fr 91), `retenu_entretien`
(fr 185, ar 138, en 64), `message_libre` (384).

## 2. Tous les appels à la traduction payante

Un seul fichier porte les appels : `supabase/functions/_shared/courriel/traduction.ts`.

| Appel | Fichier et ligne | Ce qu'il fait |
| :--- | :--- | :--- |
| Adresse du service | `traduction.ts:14` | `https://translation.googleapis.com/language/translate/v2` |
| Clé | `traduction.ts:42-43` | secret `GOOGLE_TRADUCTION_CLE` |
| `detecteurGoogle` | `traduction.ts`, vers 41 à 54 | Détection de la langue d'un texte (`/detect`) |
| `traducteurGoogle` | `traduction.ts`, vers 58 à 74 | Traduction (format html, nom de la marque et passages arabes protégés) |
| `traduireContenu` | `traduction.ts`, vers 78 à 100 | Traduit sujet, aperçu, titre, raison, libellé de désinscription, la note « Ce message a été traduit automatiquement. », et chaque bloc de texte, note, bouton |

Qui les appelle :

| Appelant | Fichier et ligne | Quand |
| :--- | :--- | :--- |
| Envoi des courriels | `supabase/functions/courriels-envoi/index.ts:14` (import), branche `r.traduireDepuis ? traduireContenu(...)` vers la ligne 80 | À chaque courriel dont le modèle n'est pas écrit dans la langue du destinataire ; et pour `message_libre` et `nouvelles` quand `donnees.langue_source` diffère de la langue du destinataire |
| Annonces | `supabase/functions/_shared/annonces/traduire_annonces.ts:11` | Chaque annonce, détectée puis traduite vers fr, en, ar à chaque passage (budget de 10 secondes), sur décision du directeur du 21/11/2026 |

La bascule est dans `supabase/functions/_shared/courriel/modeles.ts`, fonction `rendre` : si le
fichier de la langue n'a pas le modèle, elle prend le français et pose `traduireDepuis: 'fr'`.

Mentions sans appel : `supabase/migrations/20261130976000_annonces_fermer_traduire.sql`,
`tool/page_migrations/page_phase2.py:59-72`,
`docs/current/CANDIDATURES/COURRIEL_ATTENTE_2026-10-24.md`.

**Aucun appel payant côté Flutter.** L'interface est traduite à la compilation.

## 3. Coût estimé

Ce qui est passé par la traduction depuis le 23/10/2026, d'après la base :

| Modèle | Sens | Nombre | Volume (majorant, taille du contenu enregistré) |
| :--- | :--- | ---: | ---: |
| `message_libre` | en vers fr | 170 | environ 565 000 caractères |
| `message_libre` | ar vers fr | 9 | environ 26 000 |
| `message_libre` | fr vers en | 1 | environ 500 |
| `attente_candidat` | fr vers en, pt | 75 | environ 150 000 (ordre de grandeur, longueur de la lettre non mesurée) |
| `admission_refusee` | fr vers en | 1 | négligeable |
| Annonces | ar vers en et fr | 3 annonces | environ 5 700, plus les détections |

**Total : environ 0,7 million de caractères, 1 million au plus, en six semaines.** Au tarif
public de Google Cloud Translation (20 dollars par million de caractères, les 500 000 premiers
de chaque mois gratuits ; source : cloud.google.com/products/translate/pricing, lue le
03/12/2026), cela fait **entre 0 et 15 dollars au total**. Le montant réel est sur la facture.

Le vrai risque n'est pas la dépense passée, c'est l'exposition :

- 170 des 180 messages libres traduits l'ont été de l'anglais vers le français : ce sont des
  messages **reçus par la direction**, traduits pour elle. Chaque message d'un candidat coûte.
- Tout modèle manquant en en, es, pt part en traduction automatique à chaque envoi : un envoi
  de masse du type « attente » (656 destinataires le 25/10) en langue non écrite coûterait et,
  surtout, **donnerait un texte non relu** à des candidats.
- La qualité : une lettre de recrutement traduite par machine porte la note « traduit
  automatiquement ». C'est contraire à l'image voulue.

## 4. Remplacement par des modèles fixes (réutilise l'existant, mission §7.2)

L'architecture existe déjà : un fichier par langue, `rendre` choisit. Il suffit de la remplir
et de fermer la bascule.

1. Écrire les modèles manquants dans `modeles_en.ts` (15), `modeles_ar.ts` (1),
   `modeles_es.ts` (22), `modeles_pt.ts` (22). Textes relus par une personne, vocabulaire
   `mots-rewayah`, arabe en droite à gauche (le gabarit le fait déjà : `droiteAGauche`).
2. Dans `modeles.ts`, pour un modèle **fixe** absent d'une langue : repli sur l'anglais écrit,
   sinon le français écrit. Plus jamais `traduireDepuis` pour un modèle fixe.
3. Un test qui refuse la construction si un modèle de `modeles_fr.ts` manque dans une langue
   active : la bascule ne peut plus revenir en silence.
4. Textes libres (`message_libre`, `nouvelles`) : voir §5, décision du directeur.
5. Annonces : la traduction automatique est une décision datée du directeur (21/11). Elle
   reste, **sauf nouvelle décision**. Proposition : la garder, mais la faire **une fois à
   l'envoi et la garder en base** (vérifier que `traduire_annonces.ts` ne retraduit pas à
   chaque passage), avec un plafond mensuel de caractères et une alerte.

Statut : spécifié. Rien n'est codé.

## 5. Choix de la langue (mission §7.3)

Règle actuelle : `profiles.langue_communication`, sinon `donnees.langue`, sinon français.

Constats en production :

| Rôle | Langue enregistrée | Nombre |
| :--- | :--- | ---: |
| Enseignants (candidats compris) | aucune | 705 |
| Enseignants | ar 12, en 2, fr 2 | 16 |
| Tuteurs | aucune 5, fr 5, en 3 | 13 |
| Élèves | aucune | 11 |

Candidatures : ar 455, en 208, fr 48, sans langue 40. La langue est donc connue dans la
candidature, mais **pas recopiée dans le profil** : tout courriel qui ne passe pas
`donnees.langue` part en français à un candidat arabophone. La migration
`20261130966000_courriels_langue_candidat.sql` traite une partie du cas (non relue ici en
détail) ; la mesure ci-dessus montre que le profil reste vide.

Règle proposée, dans l'ordre :

1. La langue choisie par la personne dans son compte.
2. La langue de l'interface au moment de l'inscription ou de la candidature, **recopiée dans le
   profil à la création** (aujourd'hui seulement pour le tuteur, depuis le 22/11).
3. La langue de la candidature pour les candidats déjà inscrits (rattrapage unique, côté
   serveur : lot S1, à faire installer par le pilote).
4. Le français.

Pour un texte libre écrit par la direction : il part **dans la langue où il est écrit**, sans
traduction, avec une ligne fixe dans la langue du destinataire (« Ce message de la direction
est en français »). Si le directeur veut garder la traduction des messages libres, elle reste
le seul usage payant, plafonné. **Décision à prendre par le directeur** (question Q2 de `08`).

## 6. Design et délivrabilité vérifiables sans toucher au DNS (mission §7.4 et §7.5)

Gabarit (`gabarit.ts`) : tables, styles en ligne, aucune police distante, logo PNG servi par le
site, environ 3 Ko, version texte jointe, sens droite à gauche prévu. C'est conforme aux
usages. Non vérifié : mode sombre, Outlook, largeur 320.

Enregistrements publics lus le 03/12/2026 (lecture seule, résolveur public) :

| Contrôle | Valeur lue | Verdict |
| :--- | :--- | :--- |
| SPF | `v=spf1 include:_spf.google.com -all` | OK, strict |
| DKIM (sélecteur `google`) | clé RSA 2048 présente | OK |
| DMARC | `p=none`, rapports vers une boîte du domaine, alignement relâché | Suffisant pour Gmail ; aucune protection contre l'usurpation tant que `p=none` |
| MX | Google Workspace | OK |

Autres points :

- `List-Unsubscribe` et `List-Unsubscribe-Post` présents sur les courriels non essentiels
  (`entetes.ts`) : conforme à l'exigence de Gmail pour les messages d'abonnement.
- Volume : 900 par jour au plus (règle R4), très loin du seuil de 5 000 par jour.
- **Les courriels d'authentification et ceux de l'application partent du même domaine et du
  même compte SMTP** : une plainte sur une lettre de masse pèse sur la réputation des codes de
  connexion. Recommandation (P2, sans urgence) : surveiller Google Postmaster Tools ; passer
  DMARC à `quarantine` après lecture de deux semaines de rapports. Ce sont des gestes du
  directeur, hors de cet audit.
- Le sujet du courriel de connexion devrait porter le code (« 482 913 est votre code Rewayah
  Academy ») : il se lit dans la notification, sans ouvrir la messagerie, et chaque message a
  un sujet distinct, donc plus d'empilement dans un fil.
- Le lien de désinscription pointe vers `/fr/` quelle que soit la langue (`modeles.ts`) : P3.

## 7. Le courriel de candidature d'un enseignant (mission §8)

Contrôle seulement : l'agent C4 réécrit ce courriel avec le lien du guide.

| Question | Réponse | Preuve |
| :--- | :--- | :--- |
| Un courriel dit-il « sous deux jours » ? | **Non.** Aucun modèle, dans aucune langue, ne porte de délai de 48 heures ou de deux jours | recherche dans `modeles_*.ts` ; recherche dans les contenus de `courriels_sortants` : 0 ligne |
| Où est la promesse ? | **À l'écran** : clé `attente.delai`, « La vérification prend en général moins de 48 heures. » | `lib/features/dossier/attente_page.dart:525`, `lib/features/candidature/lecture_dossier.dart:484` |
| Est-elle tenue ? | Non mesuré ici. Avec 751 candidatures enregistrées, lues une par une, elle ne peut pas l'être pour un candidat enseignant (jugement, pas une mesure) | nombre de lignes de `candidatures` |
| Le candidat reçoit-il un accusé de réception ? | **Aucun modèle d'accusé de réception pour un candidat enseignant.** `admission_recue` (« Votre demande est bien reçue ») part aux familles : 2 envois du 1er au 3 décembre pour 2 tuteurs arrivés au bout, 0 pour les 10 candidats (destinataires non rapprochés un à un) | modèles, envois par date |
| Le guide est-il lisible depuis un courriel ? | Oui, mais **jamais sans connexion** : `/lire/guide-enseignant` passe par la connexion puis y ramène | `routes.dart:1568-1574`, `redirection.dart:118-214` |
| Langue | Le candidat a rarement une langue dans son profil (§5) : le futur courriel de C4 doit passer `donnees.langue` | base |

À transmettre à C4 :

1. Ne pas écrire « 48 heures » ni « deux jours » ; le texte de l'écran `attente.delai` est à
   corriger pour le candidat enseignant (question Q4 au directeur : quel délai dire).
2. Écrire le modèle dans les cinq langues dès le départ (sinon il part en traduction payante).
3. Le lien du guide ouvre la connexion si la session a expiré : le dire dans le message, ou
   rendre le guide public (décision du directeur, le guide contient des règles de paie).
4. Attention à l'alerte de `CLAUDE.md` : le guide promet des choses que l'application ne tient
   pas (`REGLES-NOUVELLES.md`). Un lien massif vers le guide les met sous les yeux de chaque
   candidat.
