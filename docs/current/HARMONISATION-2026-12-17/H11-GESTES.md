# H11 : gestes instantanés et chargements (18/12/2026)

Directeur, 18/12/2026 (`DIRECTEUR-2026-12-18-MATIN.md`, présent seulement sur la branche `claude/tender-pascal-u8h6ey`,
commit `2f80a7966`, pas encore dans `main`) : « Il faut que tout soit fluide, rapide. Il faut utiliser les standards, les
actions UI qui donnent l'impression que c'est rapide quand le système doit faire du travail en arrière-plan. […] Comme
pour envoyer un message, on voit directement le signe que le message a été envoyé, même si c'est travail en
arrière-plan. […] Et les états de chargement partout, il faut les ajouter. Ils existaient avant, mais tu en as supprimé
quelques-uns. Par exemple, les boutons de connexion. »

Branche `claude/h11-gestes`, PR #997 (brouillon) vers `main`. Aucune migration, aucun fichier neuf sous `lib/`.

## 0. D'abord : ce qui est faux, bloqué ou non prouvé

- **Rien n'est prouvé en production.** Tests de widgets et captures seulement ; « fait » attend la preuve du directeur.
- **Ce lot ne couvre pas tout.** Il livre la connexion, les messages et la cloche (première PR, consigne du pilote :
  « si le lot est trop gros […] livre la connexion, les messages et la cloche d'abord »), plus la ligne de groupe en
  attente (`LigneRubrique.enCours`) branchée sur deux écrans. **Restent 102 gestes de ma zone** sans attente reconnue
  par l'outil (49 « rien », 53 « à vérifier »), listés au §5, et 12 hors de ma zone (§6).
- **« non envoyé » n'est pas écrit.** La consigne du lot dit « non envoyé, réessayer » ; la règle K-59 / D5
  (`lib/CLAUDE.md`) dit « non confirmé », jamais « non envoyé », et la messagerie partagée (`FilDiscussion`) l'applique
  déjà : « Envoi en cours », « Envoyé », « Non confirmé · Toucher pour réessayer ». La règle écrite est gardée ; à
  trancher par le directeur s'il veut l'autre mot.
- **La règle 9 de `CLAUDE.md`** (« Tout bouton qui attend le serveur montre son attente, tout geste courant se voit tout
  de suite ») et le message du 18/12 au matin ne sont que sur la branche `claude/tender-pascal-u8h6ey` : tant qu'elle
  n'est pas fusionnée, les autres sessions ne les voient pas.
- **L'inventaire est une heuristique** (§4) : il lit le texte, pas l'exécution. Il range mal certains gestes (lectures
  « Voir plus », choix d'un fichier sur l'appareil, attente portée par un widget voisin). Chaque ligne « ? » se
  vérifie à la main avant correction.

## 1. La régression des boutons de connexion

- **Commit fautif : `aeed714742`** (20/11/2026, « ENTREE-PRAXIS : envoi plein et violet « Envoi du lien… » qui bat,
  filet pâle de Google, planches refaites »). Il a ajouté `libelleAttente` à `ActionPrincipale` et posé
  `_AvecIndicateur(enCours: enCours && !_attentePleine)` : dès qu'un libellé d'attente est donné, **l'anneau qui tourne
  disparaît**. Le bouton « Recevoir le lien » ne montrait plus qu'un mot qui bat, et sous « Réduire les effets » plus
  rien ne bougeait : un simple changement de mot.
- **« Continuer avec Google » n'a jamais attendu** sur `connexion_page.dart` : `git log -S _googleEnCours` ne trouve
  l'état que dans `ea0c3c5d0b` (FLUIDITE-FOYER, #341), pour `acces_questionnaire.dart`. Deux appuis ouvraient deux
  redirections.
- Recherche refaite par : `git log -S "_attentePleine" -p -- lib/core/widgets/action_principale.dart` et
  `git log -S "_googleEnCours" --oneline`.

## 2. La chaîne de chaque geste corrigé (règle 2, « un seul corps »)

| Geste | Forme du bouton | Écriture | Ce qui change ailleurs | Échec | Où l'on se retrouve |
| :- | :- | :- | :- | :- | :- |
| « Recevoir le lien » (connexion et création de compte, même page) | plein, anneau qui tourne devant « Envoi du lien… », inactif ; pictogramme fixe sous « Réduire les effets » | `envoyerLienCourriel` (une fois) | rien | le bouton revient, la phrase vraie dessous (`erreurServeur`, `erreurTropTot`, hors ligne) | même page, « Lien envoyé » |
| « Continuer avec Google » | contour, anneau, inactif | `connexionGoogle` (une fois) | rien | le bouton revient, la phrase vraie | redirection Google ; au retour sur la page (`AppLifecycleListener.onResume`), le bouton revient |
| Lire une notification (cloche) | la ligne passe lue tout de suite | `marquerLue` | point de la cloche, onglets, halo du cercle Compte tombent ensemble (`lecturesAnticipeesProvider`) | la ligne redevient non lue, le point remonte, l'avis en haut dit « La lecture n'est pas encore confirmée. Réessayez dans un instant. », même cloche fermée | la destination de la notification |
| « Tout marquer comme lu » | toutes lues tout de suite | `marquerToutesLues` | idem | toutes redeviennent non lues, le même avis en haut | la cloche |
| Ouvrir une conversation depuis un objet | la ligne touchée montre l'anneau à la place du chevron, « Ouverture de la conversation » | `ouvrirConversation` (une fois) | les autres lignes ne se pressent plus | inchangé (état d'échec sous le groupe) | le fil |
| « Supprimer le profil de … » (famille) | la ligne montre l'anneau à la place du chevron, ne repart pas | `supprimerProfilEnfant` (une fois) | rien | inchangé (phrase sous la ligne) | le foyer |

Envoyer un message : déjà livré par `FilDiscussion` (bulle posée tout de suite, « Envoi en cours », « Envoyé »,
« Non confirmé · Toucher pour réessayer », clé d'envoi unique). Vérifié, non modifié ; captures au §7.

## 3. Ce qui est corrigé, écran par écran

Tout passe par les composants partagés, une fois : `ActionPrincipale` (anneau rendu à l'attente pleine),
`LigneRubrique` (`enCours`, nouveau paramètre facultatif), `AttenteVivante` (n'est plus réservée aux tests : la même
attente sert au bouton et à la ligne). Rien ne bouge à l'écran : l'anneau de la ligne a la taille et la place du chevron.

| Écran | Fichier | Avant | Après | Test (contre-épreuve) |
| :- | :- | :- | :- | :- |
| Connexion et création de compte (« Recevoir le lien ») | `lib/core/widgets/action_principale.dart` | mot qui bat, sans anneau | anneau + « Envoi du lien… » ; pictogramme fixe sans mouvement | `test/core/widgets/action_principale_attente_pleine_test.dart` (2 tests échouent sur l'ancien composant) ; `test/features/connexion/attente_boutons_connexion_test.dart` (4 échouent sur l'ancien code) |
| Connexion, Google | `lib/features/connexion/connexion_page.dart` | aucune attente, deux appuis possibles | anneau, un seul appui, retour à l'état de repos au retour sur la page | `attente_boutons_connexion_test.dart` (idem) |
| Cloche (panneau et feuille), point, halo Compte | `lib/features/notifications/cloche/contenu_cloche.dart`, `non_lues.dart`, `notifications_page.dart`, `lib/core/router/app_router.dart` | la ligne et le point attendaient le serveur | tout de suite, retour en arrière et avis en cas d'échec | `test/features/notifications/lecture_anticipee_cloche_test.dart` (3 échouent sur l'ancien code) |
| Ligne de groupe en attente | `lib/core/widgets/groupe_reglages.dart` | aucun état d'attente | `LigneRubrique.enCours` : anneau à la place du chevron, ligne inactive, « Chargement » dit au lecteur d'écran | `test/core/widgets/ligne_rubrique_attente_test.dart` (4 échouent sans le paramètre) |
| Ouvrir une conversation (Classe, élève, dossier) | `lib/features/com_messages/entree_messages_contexte.dart` | texte seul | anneau sur la ligne touchée | `test/features/com_messages/entrees_etats_test.dart` (le test de l'ouverture échoue sans `enCours`) |
| Supprimer le profil d'un enfant | `lib/features/foyer/supprimer_profil_eleve.dart` | ligne inactive, rien ne dit l'attente | anneau sur la ligne | `test/features/foyer/supprimer_profil_eleve_test.dart` (le nouveau test échoue sans `enCours`) |

Effet du composant ailleurs : les autres écrans qui donnent un `libelleAttente` (`admin_finance/reglages_paie.dart`,
`admin_finance/reglages_point_seance_feuille.dart`, et `admin_finance/seances_paie_a_decider.dart` arrivé avec H1-SUITE,
#996 ; zone H1-SUITE, rien n'y est touché) gagnent l'anneau dans leur bouton ; rien d'autre ne change
(`reglages_paie_test.dart` et `seances_paie_a_decider_test.dart` verts après la fusion de `main`).

## 4. L'inventaire : comment le refaire

```
python3 tool/inventaire_gestes.py              # la table complète (fichier:ligne, fonction, déclencheur, appel, classe)
python3 tool/inventaire_gestes.py --resume     # les totaux
python3 tool/inventaire_gestes.py --classe c   # une classe : a, b, c ou ?
python3 tool/inventaire_gestes.py --zone foyer # un dossier de lib/features
```

Ce que l'outil compte : dans `lib/features/`, chaque fonction `async` qui attend (`await`) un appel au serveur (port,
service, source, `.rpc(`, `functions.invoke`, `appelerGeste`…), hors lectures (`lire`, `charger`, `lister`, `fils`,
`lues`…), déclenchée par un `onXxx:` (directement ou par une fonction intermédiaire du même fichier). Classes :

- **a, attente visible** : l'état posé avant l'appel est lu par `enCours:`, `actionEnCours`, `envoiEnCours`,
  `libelleAttente`, `enabled: !` (directement, par un paramètre relayé ou une variable locale), ou par une aide commune de
  l'écran qui porte `enCours` ;
- **b, tout de suite avec retour en arrière** : `ActionAnticipee` / `.tenter(`, surcouche `…AnticipeesProvider`,
  `.poser(`, file `_enAttente`, ou délégation à la messagerie partagée (`FilDiscussion`, `FilContextuel`, `CanalStudio`) ;
- **c, rien** ;
- **?, à vérifier** : l'attente est peut-être portée ailleurs (fonction passée telle quelle à un widget, `isLoading`, état
  lu par une légende ou un `IgnorePointer`).

État au 18/12 après ce lot : **341 gestes ; a : 216 ; b : 11 ; c : 58 ; ? : 56** (avant : 344 ; a 201 ; b 5 ; c 67 ;
? 71, l'outil ayant aussi été affiné entre les deux relevés).

Limites connues : un choix de fichier sur l'appareil (`choisir`, `choisirPhoto`) est compté comme un appel ; une lecture
« Voir plus » nommée `_lirePlus` aussi ; `publication_detail._envoyer` (Communauté) est en réalité **b** (réponse posée
tout de suite, « Réessayer » : `_enAttente`), l'outil ne le voit pas parce que la file est remplie par la fonction
appelante ; `eleve_connexion._ouvrir` montre un anneau et « Connexion en cours » (a) par un `_moment` que l'outil ne
suit pas.

## 5. Ce qui reste, dans ma zone (102 : 49 « c », 53 « ? »)

Ordre proposé, celui de l'usage : famille (pause, appareil photo, appareils de l'élève), puis enseignant (salle,
cahier), puis direction. Deux corrections de composant d'abord, qui en ferment plusieurs à la fois :

1. **`LienFleche.enCours`** (anneau à la place de la flèche), pour « Annuler la pause de … » (`pause_famille/pause_page.dart`,
   annulation sans attente ni garde contre le second appui) et les lignes de lien des dossiers de la direction ;
2. les **bascules** (`Switch` de `SettingRow`, caméra de l'élève, réglages de la direction) : se montrer tout de suite,
   revenir en cas d'échec (`ActionAnticipee`), comme la cloche.

Les gestes de la salle (`salle/salle_page.dart`, 12) sont des commandes en direct (présenter une page, faire réciter,
pause) : leur forme se décide avec le lot de la salle, pas ici.

| Fichier:ligne | Fonction | Déclencheur | Appel | Classe |
| :- | :- | :- | :- | :- |
| `lib/features/absences_periode/feuille_absence_periode.dart:90` | `_avancer` | `onPress` | `ecourter` | ? |
| `lib/features/admin_acces_agents/acces_agents_page.dart:209` | `_revoquer` | `onPress` | `revoquer` | c |
| `lib/features/admin_acces_agents/questions_praxis.dart:79` | `_repondre` | `onChoix` | `repondre` | c |
| `lib/features/admin_acces_agents/section_praxis.dart:177` | `_chargerEtat` | `onAction` | `etat` | ? |
| `lib/features/admin_acces_agents/section_praxis.dart:207` | `_chargerJournal` | `onAction` | `journal` | ? |
| `lib/features/admin_acces_agents/section_praxis.dart:367` | `_revoquer` | `onPress` | `revoquer` | c |
| `lib/features/admin_admissions/ligne_whatsapp_direction.dart:205` | `_ajouter` | `onPress` | `ajouter` | c |
| `lib/features/admin_admissions/ligne_whatsapp_direction.dart:224` | `(fermeture)` | `onConfirmer` | `ajouter` | c |
| `lib/features/admin_candidatures/lot_candidatures.dart:307` | `_lire` | `onPress` | `preparerLot` | ? |
| `lib/features/admin_candidatures/prevenir_candidats.dart:165` | `_enregistrerReglage` | `onPress` | `reglerParJour` | ? |
| `lib/features/admin_classes/reglages_classes.dart:111` | `_envoyer` | `onEnvoyer` | `reglerMixiteEnfants` | ? |
| `lib/features/admin_comptes/gestes_compte.dart:352` | `supprimerComptes` | `onChoix` | `retirer` | c |
| `lib/features/admin_configuration_fonctionnalites/ligne_placement_direct.dart:43` | `_regler` | `onChanged` | `reglerPlacementDirect` | ? |
| `lib/features/admin_configuration_politique_kyc/politique_revue_kyc_page.dart:45` | `_basculer` | `onChanged` | `modifier` | ? |
| `lib/features/admin_demandes_creneaux/demande_creneau_page.dart:181` | `_placer` | `onPress` | `placer` | c |
| `lib/features/admin_demandes_creneaux/demandes_creneaux_page.dart:195` | `_lireSuite` | `onPress` | `uneParUne` | c |
| `lib/features/admin_demandes_creneaux/demandes_creneaux_page.dart:586` | `_prendre` | `onGeste (via _geste)` | `prendreEnCharge` | c |
| `lib/features/admin_demandes_creneaux/demandes_creneaux_page.dart:609` | `_geste` | `onGeste` | `placer` | ? |
| `lib/features/admin_dossiers/visionneuse_piece.dart:182` | `_charger` | `onAction` | `demanderVuePiece` | ? |
| `lib/features/admin_eleves/bloc_nom_a_verifier.dart:181` | `_envoyer` | `onConfirmer` | `corriger` | ? |
| `lib/features/admin_eleves/eleves_page.dart:1661` | `_retirer` | `onPress` | `retirerVue` | c |
| `lib/features/admin_groupes/affecter_enseignant_classe.dart:164` | `_envoyer` | `onEnvoyer` | `changerEnseignantClasse` | ? |
| `lib/features/admin_groupes/cahiers_classe.dart:109` | `_lire` | `onPress` | `comptesRendusClasse` | ? |
| `lib/features/admin_groupes/cahiers_classe.dart:141` | `_lirePlus` | `onPress` | `comptesRendusClasse` | ? |
| `lib/features/admin_groupes/dossier_classe_sections.dart:349` | `_envoyer` | `onEnvoyer` | `reglerClasse` | ? |
| `lib/features/admin_groupes/dossier_classe_sections.dart:480` | `_envoyer` | `onEnvoyer` | `fermerClasse` | ? |
| `lib/features/admin_groupes/dossier_classe_sections.dart:612` | `_envoyer` | `onEnvoyer` | `fixerDateSeance` | ? |
| `lib/features/admin_groupes/reglage_partage.dart:383` | `_lire` | `onPress` | `partageClasse` | ? |
| `lib/features/admin_groupes/reglage_partage.dart:421` | `_lirePlus` | `onPress` | `partageClasse` | ? |
| `lib/features/admin_groupes/reglage_partage.dart:462` | `_definir` | `onValider` | `definirRegleEleve` | c |
| `lib/features/admin_import_formulaires/pas_depot.dart:96` | `_choisir` | `onPress` | `choisir` | c |
| `lib/features/admin_import_inscriptions/import_inscriptions_page.dart:136` | `_choisir` | `onChoisir` | `choisir` | ? |
| `lib/features/admin_inscriptions/panneau_decision.dart:296` | `_refuser` | `onChanged` | `refuser` | ? |
| `lib/features/admin_inscriptions/panneau_decision.dart:321` | `_precisions` | `onChanged` | `demanderPrecisions` | ? |
| `lib/features/admin_inscriptions/panneau_decision.dart:338` | `_ecrire` | `onChanged` | `contacter` | ? |
| `lib/features/admin_inscriptions/panneau_decision.dart:357` | `_annuler` | `onChanged` | `annulerRefus` | ? |
| `lib/features/admin_invitations/invitations_page.dart:194` | `_revoquer` | `onPress` | `revoquer` | c |
| `lib/features/admin_pedagogie_bibliotheque/fiche/fiche_page.dart:366` | `_deposerVignette` | `onAjouterVignette` | `choisir` | c |
| `lib/features/admin_pedagogie_bibliotheque/import/import_page.dart:482` | `_choisirFichier` | `onPress` | `choisirDocument` | ? |
| `lib/features/admin_pedagogie_bibliotheque/import/import_page.dart:540` | `_choisirVignette` | `onPress` | `choisir` | ? |
| `lib/features/admin_pedagogie_bibliotheque/import/import_page.dart:579` | `_retirerVignette` | `onPress` | `fiche` | c |
| `lib/features/admin_pedagogie_bibliotheque/import/import_page.dart:710` | `_deposerPreuve` | `onPress` | `choisir` | ? |
| `lib/features/admin_pedagogie_bibliotheque/import/import_page.dart:727` | `_annuler` | `onPress` | `annulerUpload` | c |
| `lib/features/admin_pedagogie_bibliotheque/publication/publication_page.dart:206` | `_publier` | `onPublier` | `controler` | c |
| `lib/features/admin_pedagogie_programmes/programmes_page.dart:874` | `(fermeture)` | `onRegler` | `regler` | c |
| `lib/features/admin_pedagogie_programmes/programmes_page.dart:904` | `(fermeture)` | `onEnvoyer` | `repartirDesBases` | c |
| `lib/features/admin_personnes/dossier/corrections_eleve_dossier.dart:112` | `ouvrirChangerPhoto` | `onPress` | `preparerPhoto` | c |
| `lib/features/admin_personnes/dossier/corrections_eleve_dossier.dart:124` | `(fermeture)` | `onConfirmer` | `preparerPhoto` | c |
| `lib/features/admin_personnes/dossier/corrections_eleve_dossier.dart:216` | `_choisir` | `onPress` | `choisirPhoto` | ? |
| `lib/features/admin_personnes/dossier/corrections_eleve_dossier.dart:590` | `_relancer` | `onPress` | `relancer` | ? |
| `lib/features/admin_personnes/dossier/section_notes_dossier.dart:182` | `_retirer` | `onPress` | `retirer` | c |
| `lib/features/admin_personnes/dossier/section_notes_dossier.dart:190` | `(fermeture)` | `onConfirmer` | `retirer` | c |
| `lib/features/admin_personnes/dossier/section_placement_dossier.dart:207` | `_placer` | `onPress` | `placer` | c |
| `lib/features/admin_personnes/dossier/section_placement_dossier.dart:213` | `geste` | `onConfirmer` | `placer` | ? |
| `lib/features/admin_personnes/dossier/section_placement_dossier.dart:258` | `_retirer` | `onConfirmer` | `retirerDeClasse` | c |
| `lib/features/admin_personnes/dossier/section_placement_dossier.dart:267` | `(fermeture)` | `onConfirmer` | `retirerDeClasse` | c |
| `lib/features/admin_personnes/section_paiement_fiche.dart:135` | `_demander` | `onPress` | `demanderPaiement` | ? |
| `lib/features/appareils/appairage_page.dart:218` | `_demarrer` | `onAction` | `codeVivant` | ? |
| `lib/features/appareils/appareils_eleve_page.dart:102` | `_retirer` | `onRetirer` | `revoquer` | ? |
| `lib/features/cahier/cahier_page.dart:595` | `_publierTransmission` | `onChanged` | `enregistrer` | c |
| `lib/features/cahier/cahier_page.dart:630` | `_ajuster` | `onAjuster` | `retirer` | ? |
| `lib/features/com_annonces/annonces_de_classe.dart:146` | `(fermeture)` | `envoi` | `marquerLue` | c |
| `lib/features/com_communaute/composer_publication.dart:187` | `_joindre` | `onJoindre` | `choisir` | c |
| `lib/features/com_communaute/publication_detail.dart:190` | `_envoyer` | `onRenvoyer` | `repondre` | c |
| `lib/features/com_communaute/publication_detail.dart:264` | `_basculerEnregistrement` | `onPress` | `retirer` | c |
| `lib/features/com_studio/aujourdhui_page.dart:302` | `_marquerLu` | `onOuvrir (via _ouvrirActivite)` | `marquerLu` | c |
| `lib/features/com_studio/studio_page.dart:679` | `_basculerEnregistrement` | `onBasculerEnregistrement` | `retirer` | ? |
| `lib/features/com_vocal/composer_vocal.dart:259` | `_verifier` | `onError` | `permission` | ? |
| `lib/features/comptable/paiements/autres_revenus_paie.dart:238` | `_annuler` | `onPress` | `annuler` | c |
| `lib/features/controleur/echanges_controleur_page.dart:87` | `_ouvrir` | `onPress` | `filDeMission` | ? |
| `lib/features/dossier/attente_page.dart:99` | `_relire` | `onResume` | `rafraichir` | ? |
| `lib/features/eleve_connexion/eleve_connexion_page.dart:212` | `_choisirProfil` | `onProfil` | `empreintePin` | c |
| `lib/features/eleve_connexion/eleve_connexion_page.dart:267` | `_creerCode` | `onComplet` | `enregistrerEmpreintePin` | ? |
| `lib/features/eleve_connexion/eleve_connexion_page.dart:341` | `_ouvrir` | `onComplet (via _creerCode)` | `ouvrirSession` | ? |
| `lib/features/fiche_groupe/sourates_retirables_classe.dart:88` | `_retirer` | `onPress` | `retirer` | c |
| `lib/features/foyer/fiche/camera_page.dart:68` | `_basculer` | `onChanged` | `majReglages` | ? |
| `lib/features/foyer/photo_eleve.dart:126` | `_choisir` | `onPress` | `choisirPhoto` | ? |
| `lib/features/mfa_controleur/flux_mfa.dart:134` | `_charger` | `onAction` | `reprendre` | ? |
| `lib/features/pause_famille/pause_page.dart:106` | `_annuler` | `onPress` | `annuler` | ? |
| `lib/features/priere_serveur/lieux_priere_page.dart:373` | `_corriger` | `onPress` | `corriger` | ? |
| `lib/features/priere_serveur/lieux_priere_page.dart:393` | `_poser` | `onPress` | `definirLieu` | ? |
| `lib/features/priere_serveur/regles_priere.dart:338` | `_choisir` | `onChange` | `ecrire` | c |
| `lib/features/profil_enseignant/photo_publique.dart:305` | `_choisir` | `onPress` | `choisir` | ? |
| `lib/features/recrutement/signature_contrat_page.dart:182` | `_copie` | `onPress` | `copieSigneeUrl` | c |
| `lib/features/salle/avant_salle.dart:513` | `_ecouterSon` | `onPress` | `jouer` | c |
| `lib/features/salle/salle_page.dart:1215` | `_entrerUneFois` | `onRejoindre (via _entrer)` | `acces` | ? |
| `lib/features/salle/salle_page.dart:1755` | `_geste` | `onChoix` | `appliquer` | c |
| `lib/features/salle/salle_page.dart:1789` | `_faireReciter` | `onChoix` | `faireReciter` | c |
| `lib/features/salle/salle_page.dart:1838` | `_terminerRecitation` | `onChoix` | `terminerRecitation` | c |
| `lib/features/salle/salle_page.dart:1892` | `_readmettre` | `onReadmettre` | `readmettre` | c |
| `lib/features/salle/salle_page.dart:3069` | `_basculerPause` | `onPause` | `terminer` | ? |
| `lib/features/salle/salle_page.dart:3303` | `_partagerLue` | `onOuvrir` | `presenterPage` | ? |
| `lib/features/salle/salle_page.dart:3337` | `_cacherLue` | `onCacher` | `fermer` | c |
| `lib/features/salle/salle_page.dart:3365` | `_fermerDocument` | `onRanger` | `fermer` | c |
| `lib/features/salle/salle_page.dart:3465` | `_partagerSupport` | `onOuvrir (via _partagerLue)` | `presenterContenu` | ? |
| `lib/features/salle/salle_page.dart:3484` | `_tournerPage` | `onPagePrecedente (via _tournerLue)` | `presenterPage` | c |
| `lib/features/salle_enseignant/panneau_enseignant.dart:152` | `_presenterPage` | `onPresenter` | `presenterPageDetaillee` | c |
| `lib/features/salle_enseignant/panneau_enseignant.dart:182` | `_ouvrirBibliotheque` | `onOuvrir` | `presenterVerset` | c |
| `lib/features/salle_seance/ecriture_seance.dart:144` | `annulerSurLaSurface` | `onAnnuler` | `annuler` | c |
| `lib/features/tc_catalogue/detail_ressource_page.dart:147` | `_liberer` | `onLiberer` | `libererCache` | ? |
| `lib/features/tc_flux_academique/carte_feedback_seance.dart:157` | `_repondre` | `onPress` | `soumettre` | ? |
| `lib/features/tc_observation_ui/verification_prealable.dart:201` | `lirePolitique` | `onError` | `politiqueEffective` | c |

## 6. Hors de ma zone (d'autres lots y travaillent : listé, rien touché)

| Fichier:ligne | Fonction | Déclencheur | Appel | Classe | Lot |
| :- | :- | :- | :- | :- | :- |
| `lib/features/admin_finance/reserve_delegation/finance_delegation_policy_panel.dart:51` | `(fermeture)` | `onEnregistrer` | `enregistrer` | c | H1-SUITE |
| `lib/features/admin_finance/reserve_delegation/strategic_reserve_policy_panel.dart:52` | `(fermeture)` | `onEnregistrer` | `enregistrer` | c | H1-SUITE |
| `lib/features/accueil_eleve/mon_espace_accessibilite.dart:134` | `_demander` | `onPress` | `demanderPresentationStandard` | ? | H12 |
| `lib/features/compte/ma_photo.dart:53` | `choisir` | `onPress` | `choisirPhoto` | c | H12 |
| `lib/features/compte/mes_donnees_page.dart:240` | `_demander` | `onDemander` | `demander` | c | H12 |
| `lib/features/notifications/reglages_push.dart:131` | `regler` | `onChanged` | `reglerCategorie` | c | H12 |
| `lib/features/admin_guide/commentaires_guide_page.dart:323` | `_repondre` | `onPress` | `repondre` | ? | H4-BIS |
| `lib/features/candidature/lettre/interactions_guide.dart:233` | `_envoyer` | `onPress` | `commenter` | ? | H4-BIS |
| `lib/features/candidature/lettre/interactions_guide.dart:58` | `commenter` | `onPress (via _envoyer)` | `commenter` | c | H4-BIS |
| `lib/features/candidature/majorite_etape.dart:90` | `_declarer` | `onPress` | `attesterMajorite` | c | H4-BIS |
| `lib/features/candidature/pays_versement_portail.dart:250` | `enregistrer` | `onPress` | `modifierVersement` | c | H4-BIS |
| `lib/features/candidature/ville_etape.dart:50` | `_choisir` | `onChoisie` | `enregistrer` | c | H4-BIS |

`lib/features/admin_tableau/` (H10) : aucun geste qui attend le serveur relevé par l'outil.

## 7. Captures R3 (vraies polices)

`docs/current/captures/E2E/h11-gestes/`, produites par
`CAPTURE_DIR=docs/current/captures/E2E/h11-gestes flutter test --no-pub test/capture/h11_gestes_capture_test.dart` :

- `connexion-tel-1-repos.png`, `connexion-tel-2-attente.png`, `connexion-tel-3-echec.png` (390 × 844, densité 2) et
  `connexion-large-*.png` (1440 × 900) : adresse saisie ; anneau et « Envoi du lien… » ; « Le lien n'a pas pu partir.
  Réessayez dans un instant ; si cela se répète, écrivez à l'académie. » et « Réessayer » ;
- `message-tel-1-envoi.png`, `message-tel-2-envoye.png` et `message-large-*.png` : la vraie page Messages, la bulle posée
  tout de suite avec « Envoi en cours », puis « Envoyé ».
