# ADULTE-FICHE (14/12/2026) : l'adulte relancé pour sa propre fiche

Reprise de `docs/current/captures/E2E/FINITIONS2/LIRE.md` §6 (pilote, 14/12) : la relance `famille_manques`
(« Relancer la famille », migration `20261214600000`) parlait à l'adulte inscrit pour lui-même à la troisième personne,
avec son propre prénom, et lui promettait « Vous pouvez la terminer depuis votre accueil » alors que son accueil
n'offrait aucun chemin vers la fiche. Ordre imposé : d'abord le chemin réel, puis la portée fondée sur le
destinataire, enfin seulement la phrase.

**État : codé, non prouvé.** Rien n'est installé en production (migration `20261214800000` comprise). « Fait » ne se
dira qu'après la preuve du directeur en production.

## 1. Ce qui existait, vérifié dans le code et sur Postgres 16 local

| Point | Constat |
| :--- | :--- |
| La « fiche » | Le signal `dossier_incomplet` vaut `student_profiles.onboarding_fait_le IS NULL` (`private.ge_signal_actif`). Seul `public.enregistrer_profil_apprentissage` remplit `onboarding_fait_le`, à la fin du questionnaire « Personnaliser le parcours » (`ParcoursOffresPage`). |
| Le serveur accepte-t-il l'adulte lui-même ? | **Oui.** `enregistrer_profil_apprentissage` exige `public.peut_decrire_apprenant(p_membre_id)` (md5 `f78129e0ff32ce6055fd5ba64ce10860`), dont la seconde branche admet `p_profile_id = auth.uid()` avec une fiche `autonomous`, soit titulaire de lui-même (`titulaire_profile_id = auth.uid()`, cas a), soit `app_role() = 'student'` (cas b). La vue `v_parcours_onboarding` (`security_invoker`) lui rend sa propre ligne (`student_profiles_family`). |
| Cas (a), titulaire adulte « pour moi » | `profiles.role = guardian` (0052), fiche `autonomous`. Prévenu par `ge_notifier_famille` **comme tuteur** (boucle des tuteurs actifs du foyer). La notification ouvrait `/tuteur` ; la redirection (`atterrissageAdulte`) l'y renvoie à `/eleve/adulte`, l'accueil de l'élève adulte. |
| Cas (b), élève adulte `role = student` | Prévenu seulement s'il n'y a aucun tuteur actif dans le foyer. `/tuteur` et `/tuteur/parcours/<id>` sont **hors de son préfixe** : la redirection le renvoie à `/eleve`. |
| L'accueil de l'élève adulte sans classe (`SansClasseAdulte`) | Une carte seulement à l'étape « Horaire à choisir » (`CarteChoisirClasse`, qui empilait `/tuteur/parcours/<soi>`, donc refusée au cas b). À l'étape `aPersonnaliser` : l'état subi « Aucune classe pour le moment », **aucun bouton**. La promesse « depuis votre accueil » était fausse dans les deux cas. |
| **Ce que lisait vraiment l'application** | L'adaptateur des notifications (`notificationsDepuis`, `_parametresAffichables`) ne gardait que des paramètres textes, nombres ou drapeaux listés : la liste `manques` était écartée, et `texteFamilleManques` retombait **toujours**, pour tout destinataire (tuteurs compris), sur la phrase d'un événement inconnu (« Cette notification demande une version plus récente de l'application… »). Corrigé ici : `manques` est gardée, mots fermes `photo` et `dossier` seulement. |
| L'accueil du tuteur (`BlocParcours`) | Montre « Personnaliser le parcours » pour chaque apprenant du foyer, mais le titulaire « pour moi » n'y atterrit jamais (renvoyé à `/eleve/adulte`). |

## 2. La chaîne des conséquences (règle 2), écrite avant le code

### G1. « Personnaliser le parcours » sur l'accueil de l'élève adulte (étape `aPersonnaliser`)

| Maillon | Ce qui se passe |
| :--- | :--- |
| Bouton | Sur `/eleve/adulte`, sans classe, quand sa propre ligne de `parcoursFoyerProvider` est à l'étape `aPersonnaliser` : une carte « Parcours à personnaliser », sa phrase à la deuxième personne (`etatAPersonnaliserDetailSoi`, existante) et le bouton « Personnaliser le parcours » (`t.parcours.commencer`, le libellé de `BlocParcours`). Mêmes mots qu'à l'accueil du tuteur. |
| Toucher | Empile `/eleve/adulte/parcours` (`Routes.eleveAdulteParcours`, route neuve dans l'arbre `/eleve`, ouverte aux deux cas : préfixe du rôle `student`, et `eleveAutonome` pour le titulaire). Elle ouvre **la même page** `ParcoursOffresPage(eleveId: soi, soi: true)` que `/tuteur/parcours/<id>` : aucune copie. |
| Écriture en base | À la fin des questions seulement : `enregistrer_profil_apprentissage` (inchangée), qui pose `onboarding_fait_le`. Ouvrir la page n'écrit rien. |
| État de l'objet | `onboarding_fait_le` posé : le signal `dossier_incomplet` tombe ; l'étape passe à « Horaire à choisir » ; la page enchaîne sur « Choisir un créneau » (chemins `CheminsAttente.adulte` quand `soi`, existants). |
| Direction | La ligne « La fiche d'inscription n'est pas terminée » disparaît du dossier et du volet à la relecture ; `relance_manques_eleve` ne nomme plus `dossier`. |
| Famille | Retour à l'accueil adulte : la carte devient « Choisir un créneau » (`CarteChoisirClasse`, qui empile désormais la même route neuve quand `soi`, pour que le cas b y arrive aussi). |
| Enseignant | Rien. |
| Où l'on se retrouve | Dans le parcours ; son retour (`_quitter`, `retourBureau`) dépile vers l'accueil adulte. Sans pile (page rechargée), le repli de la page reste `/tuteur`, que la redirection ramène à l'accueil de l'élève adulte pour les deux cas : `ParcoursOffresPage` n'est pas modifiée. |

### G2. « Relancer la famille » (direction), destinataire = l'élève lui-même

| Maillon | Ce qui se passe |
| :--- | :--- |
| Bouton | Inchangé (volet et dossier de l'élève, migration `20261214600000`). |
| Écriture en base | `relancer_famille_manques` appelle `private.mg_notifier_famille_portee` (neuve) au lieu de `private.ge_notifier_famille` (non remplacée : ses autres appelants ne changent pas). Destinataires : **si l'élève relancé est lui-même un tuteur actif du foyer (le titulaire adulte), lui seul**, `portee` = `soi`, destination `/eleve` (la redirection mène à `/eleve/adulte`, où est le bouton de G1) ; les autres tuteurs ne reçoivent rien (décision du pilote du 14/12 : « un message qui promet un geste impossible ne part pas » ; ils ne peuvent pas remplir sa fiche, `peut_decrire_apprenant`). Sinon (enfant mineur, élève `student`) : les tuteurs actifs du foyer, `foyer`, `/tuteur`, comme avant. À défaut de tuteur : l'élève adulte autonome lui-même, `soi`, `/eleve`. Jamais un mineur. |
| État de l'objet | Inchangé : « Famille relancée par X, le … » (journal), `notifies` = nombre de notifications posées. |
| Ce que lit l'adulte | `soi` : « La direction attend la fin de votre fiche d'inscription. Touchez « Personnaliser le parcours » sur votre accueil pour la terminer. » Jamais de texte « photo » pour soi : `photo_manquante` ne vaut que pour un mineur. |
| Ce que lit un tuteur | `foyer` (enfant, élève `student`) : la phrase d'avant, à la troisième personne, inchangée. Pour la fiche d'un titulaire adulte, aucun autre tuteur n'est prévenu. |
| Où l'on se retrouve | Toucher la notification : `/eleve` puis l'accueil adulte, la carte de G1 en tête. |

## 3. Ce qui n'est pas fait, et pourquoi

1. **`whatsapp_demande` (LOT 5A) n'est pas corrigé.** Changer sa destination ne suffit pas : la ligne « Ajouter mon numéro WhatsApp » n'existe que dans « À faire » de l'accueil du tuteur (`pile_a_faire.dart`, `ligne_whatsapp_famille.dart`) ; l'accueil de l'élève adulte ne l'a pas, et `/tuteur` ramène le titulaire « pour moi » à `/eleve/adulte` et refuse l'élève `student`. Corriger demande la ligne WhatsApp sur l'accueil adulte et la vérification que `ajouter_whatsapp_famille` côté famille accepte l'adulte : un lot à part.
2. ~~Un autre tuteur du foyer d'un titulaire adulte recevait une promesse fausse.~~ Tranché par le pilote le 14/12 : il ne reçoit plus `famille_manques` pour la fiche du titulaire (scénario S4 : `notifies` = 1, seul `soi`).
3. Dans le parcours ouvert par l'élève `student` (cas b), les liens « Retour au Foyer » (introuvable, récapitulatif) et, sur « Choisir un créneau », les sous-pages de la fiche (`/tuteur/...`) restent des adresses du tuteur : la redirection le ramène à `/eleve`. Ils ne sont pas sur le chemin de la fiche (G1) ; non corrigés ici.

## 3 bis. Page d'ordinateur (garde de bureau, CI du 14/12)

La CI a refusé `/eleve/adulte/parcours` à 1440 (B4 texte suivi de plus de 800 px, B5 bouton plein de plus de 640 px),
les mêmes infractions que celles déjà tolérées pour `/tuteur/parcours/:eleveId`. Corrigé une fois, dans
`ParcoursOffresPage` (`_EtatParcours` : récapitulatif, pannes, profil introuvable) : la colonne d'un formulaire
(`AppPage.largeurFormulaire`, 640), centrée. Le questionnaire passait déjà par `PageParcours`/`PageEtape`, bornée. Les deux
lignes `famille /tuteur/parcours/:eleveId B4/B5` sont retirées de `test/web_bureau/exceptions_bureau.txt`, aucune ligne
ajoutée. Captures `adulte_fiche_parcours_{fr,ar}_{1280,1440}.png`.

## 4. Preuves locales

Voir la PR : Postgres 16 nu (stub, toutes les migrations, `scenarios_famille_manques_soi.sql`, puis
`scenarios_manques_gestes.sql`, `scenarios_lot5a_famille.sql`, `scenarios_b18_security_definer.sql`,
`scenarios_af_liste_blanche_volatiles.sql`), contre-épreuve sans la migration, md5 avant et après, tests Flutter.

## 5. Captures (R3, données fictives)

`adulte_fiche_accueil_{fr,ar}_{390,1280}.png` : l'accueil de l'élève adulte à l'étape `aPersonnaliser`, avec la carte et
le bouton. `adulte_fiche_notification_{fr,ar}_{390,1280}.png` : la notification `famille_manques` reçue en `soi`.
