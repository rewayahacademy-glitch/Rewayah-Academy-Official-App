# Refonte des espaces : inventaire de l'existant, comparaison avec les maquettes, lots de la prochaine session (04/12/2026)

Document de passation. Il remplace, pour la suite de la refonte, toute lecture des maquettes comme « l'état à
atteindre » : **les maquettes donnent le layout et le style global ; l'application actuelle donne tous les détails.**
Aucun code n'est écrit ici. Rien n'est prouvé en production.

## 0. Ce qui est faux, bloqué, inconnu ou non prouvé, d'abord

1. **Les maquettes ont fait perdre des détails.** Les maquettes famille (PR #801) ont été dessinées depuis les images
   du directeur et un relevé de la navigation, pas depuis tout le code. Elles omettent au moins : la **couleur de chaque
   profil** (les profils y ont quatre teintes fixes par rang, pas les six accents choisis par le tuteur), la ligne
   **« Couleur »** de la fiche de l'enfant, toute la **finance du foyer** (dette, recharge, mouvements, sortie de
   forfait), « Nos enseignants », la ligne WhatsApp, le consentement d'observation, l'espace de l'adulte titulaire
   (forfait famille, second parent). Voir §4 et §5. Les maquettes enseignant omettent le point de fin de séance en
   page entière, le compte de l'enseignant, les disponibilités et les coordonnées de versement.
2. **Je n'ai lancé ni l'application ni un navigateur sur les maquettes.** L'inventaire est lu dans le code de
   `origin/main` (commit `e1695957c8`, 04/12/2026) et dans les fichiers HTML, JS et textes des quatre PR. Les maquettes
   de la salle et du mushaf sont du JavaScript : je n'en ai lu que les spécifications écrites (`SPEC.md`), pas le rendu.
3. **Je n'ai pas relu chacun des quelque 600 fichiers des quatre espaces.** Pour chaque ligne, le fichier cité porte la
   chose (vérifié par lecture de son en-tête ou du widget), mais une chose secondaire peut m'avoir échappé. L'agent d'un
   lot refait la recherche dans son périmètre avant de coder (`INVENTAIRE-NON-BRANCHE-2026-10-31.md`) et **ajoute ici**
   ce qu'il trouve en plus.
4. **Les maquettes ne sont pas dans `main`.** Elles vivent dans les PR brouillon #798 (salle), #799 (enseignant), #801
   (famille et élève), #802 (mushaf). Les lire : `git fetch origin refs/pull/<n>/head`, puis
   `git show FETCH_HEAD:docs/current/REFONTE-ESPACES/<espace>/maquettes/<fichier>.html`. Le plan d'orchestration
   (`ORCHESTRATION-2026-12-03.md`) et `DECISION-ANTI-GENERIQUE-2026-12-03.md` ne sont **pas non plus dans `main`** à
   l'heure de cette PR (ils sont sur la branche `claude/jolly-turing-urmofs`) : le premier agent qui lit ce fichier
   vérifie qu'ils sont fusionnés avant de s'y fier, sinon il les lit par `git show origin/claude/jolly-turing-urmofs:<chemin>`.
5. **Trois points où la maquette contredit une règle écrite dans le code, à trancher par le directeur** (pas par un
   agent) : le « réseau élève / réseau enseignant » de l'Historique et de la dernière séance (le code dit qu'il n'est
   pas mesuré, `DB-HIS-03`, défaut C5), le bouton plein « Voir la classe » (le code a fait de la carte entière le lien,
   `DASH-TUT-CTA`), et « Photo à fournir » sur l'Accueil (le code dit qu'aucune règle de photo n'existe en base, point P6).
6. **Une question ouverte du directeur sur la salle et le mushaf n'a pas de réponse** : voir les « questions au
   directeur » de `salle/SPEC.md` et `mushaf/SPEC.md` §10 ; elles bloquent seulement les lots concernés.

## 1. Les consignes du directeur, 04/12/2026, mot pour mot

Message d'ensemble (04/12/2026, après relecture des maquettes des PR #798, #799, #801, #802) :

> « les maquettes, il ne faut pas tout reprendre de ce qui existe. Il faut améliorer. Parce que ce qui existe partait déjà de ces maquettes. Donc, beaucoup de spécificités, beaucoup de détails ont été ajoutés sur ces interfaces. Il ne faut pas tout supprimer. Le plus important, c'est le layout. Le fait que tout était éparpillé, on ne pouvait pas comprendre, on ne pouvait pas savoir qu'est-ce qu'on peut faire, qu'est-ce que le système peut faire pour nous sur l'interface. C'était ça le problème. On voyait juste le bouton rejoindre et tout le reste était mélangé. Il y avait plein de fonctionnalités utiles, mais mélangées, mal placées […]. Et les détails qui manquent, pas de supprimer les détails qui existent. Et, par exemple, actuellement on peut choisir une couleur pour chaque profil d'un foyer. Ça a été ajouté, il ne faut pas le supprimer. Et le paiement aussi. En tout cas, c'est à toi de faire l'inventaire. Et après cela, tu consignes tous ces lots des maquettes pour la session qui va arriver. »

Commentaires laissés sur les maquettes (04/12/2026) :

- `famille/accueil.html`, navigation : « Il ne faut pas changer la navigation actuelle et ses spécificités. »
- `famille/famille.html`, profils : « On ne change pas les couleurs actuelles. Chaque profil a une couleur. On ne change pas cela. Il y a beaucoup trop de détails qui ont été ajoutés. Sur toute l'interface, on ne change pas. On ne change pas ces détails. Ce qu'on change, c'est l'interface et les choses qui ne marchent pas, les choses que j'ai mentionnées. Donc, sur les maquettes, tu prends juste le layout, le style global, mais pas les détails que j'ai galéré à ajouter depuis 3 mois. Et c'est valable pour toutes les maquettes. »
- `famille/demande.html`, proposition d'un autre créneau, 1280 sombre : « Le bouton refuser, il déborde dehors. » et « Ce bouton, il déborde, il sort du conteneur. C'est pas bon. »
- `famille/eleve.html`, code PIN de l'élève : « Sur ordinateur le clavier doit fonctionner pour saisir ces chiffres et pas que la souris »

### Ce que cela veut dire, en cinq règles (lecture de l'agent, à ne pas affaiblir)

1. **Du layout, du regroupement, de la hiérarchie et du style global : on prend de la maquette.** C'est ce qui était
   « éparpillé » : ce que la personne peut faire et ce que le système fait pour elle doit se lire d'un coup.
2. **De chaque détail déjà présent dans l'application : on ne supprime rien.** Ni parce que la maquette ne le dessine
   pas, ni parce qu'il « encombre ». Une absence dans la maquette ne vaut pas ordre de retrait (colonne « A » du §4).
3. **La navigation actuelle ne change pas, avec toutes ses spécificités** : destinations, ordre, noms, barre basse
   flottante, colonne puis rail, cercle Compte et son halo, pastilles, disque retour, fil d'Ariane, effacement de la
   barre. La navigation des maquettes (« Accueil · Famille · Compte ») **n'est pas une demande de changement**.
4. **Ce qui ne marche pas et que le directeur a nommé se corrige** (PIN au clavier, bouton « Refuser » qui déborde,
   et les points de la refonte déjà cités dans les PR) : c'est le seul changement de comportement autorisé hors layout.
5. **En cas de doute sur un détail : il reste, et on pose la question au directeur** (vérité d'abord) plutôt que de
   l'effacer.

## 2. Comment lire l'inventaire

- **Source de l'existant** : `origin/main` au 04/12/2026. « Porté par » donne le fichier ou le widget (sous `lib/`).
- **Colonne « Maquette »** :
  - **P** : présent dans la maquette (même fonction, même nom ou presque).
  - **A** : absent de la maquette, **à garder quand même**.
  - **M** : modifié par la maquette, **à vérifier** avant de reprendre (la maquette ne prévaut que sur le layout).
- Les maquettes lues : `famille/` (10 écrans), `enseignant/` (11 écrans, plus index), `salle/` (spécification, maquette
  JS), `mushaf/` (spécification, maquette JS), avec les `INVENTAIRE.md`, `ARCHITECTURE.md` et `SPEC.md` de chaque PR.
- Les identifiants (F, E, S, M) servent à citer une ligne dans une PR (« garde F-17 »).

## 3. Détails récents arrivés dans `main` que les maquettes ne connaissent pas

Les maquettes ont été dessinées avant ou pendant ces fusions. Tout lot les garde :

| Détail | Origine | Où |
| :-- | :-- | :-- |
| Ligne et page **« Nos enseignants »** (Compte du tuteur, Compte commun) | directeur, 03/12/2026 (#830) | `features/nos_enseignants/`, `compte_tuteur_page.dart`, `compte_page.dart` |
| Feuilles du bas à **en-tête fixe**, recherche épinglée, vue basse avec le clavier | FLUIDITE-2 (03-04/12) | `core/widgets/app_bottom_sheet.dart`, `navigation_coran_feuille.dart` |
| **Plafond du lancer** de page, butée sans élastique | FLUIDITE-1 | `core/theme/app_defilement.dart`, `core/widgets/page_shell.dart` |
| Photos : l'état de la photo suit l'objet, jamais la place dans la liste | FLUIDITE-4 | `core/widgets/avatar_tile.dart` |
| Demande de créneau en entier depuis la notification, l'autre créneau à la minute | CY-E2 (#822) | `core/offres/demandes_suivi_supabase.dart`, `features/suivi_demandes/` |
| Classe confirmée sans enseignant (« Enseignant à venir ») | CL-SANS-PROF (#823) | `features/accueil_famille/carte_classe_attente.dart`, `attente_classe/carte_enseignant_attente.dart` |
| Reprise de session et retour d'authentification | L1 (#812) | `core/session/` |

## 4. Inventaire et comparaison : famille et élève

Espace : `/tuteur/*` (famille), `/eleve/*` (enfant en Interface guidée, adulte apprenant), `/connexion/eleve*`.
Routes : `lib/core/router/routes.dart`, `lib/core/router/app_router.dart`.

### 4.1 Navigation et coquille (à ne pas changer)

| # | Élément | Porté par | Maquette | Remarque |
| :-- | :-- | :-- | :-- | :-- |
| F-01 | Destinations du tuteur : **Accueil, Foyer, Historique, Compte** (Compte épinglé en pied), dans cet ordre, sur tous les formats | `core/widgets/nav_shell.dart` (`destinationsPour`, `AppRole.guardian`) | M | Maquette : « Accueil · Famille · Compte », Historique rétrogradé en niveau 2, « Foyer » renommé « Famille ». **Interdit (consigne 04/12).** Le mot « Foyer » (`nav.tuteur.foyer`) reste |
| F-02 | Trois formes d'une même liste : barre basse flottante sous 600, colonne latérale à partir de 600, repliée en rail avec libellés | `NavShell`, `_BarreFlottante`, `_Colonne`, `libellesDansLeRail` | M | Maquette : rail de 80 de large sans libellés |
| F-03 | Cercle Compte avec la photo de la personne | `_CercleCompte`, `avatar_compte.dart` | P | |
| F-04 | **Halo du cercle Compte** (alerte urgente, nouveautés) et feuille « En ce moment » ; halo vert quand la salle est rejoignable | `halo_compte.dart`, `PastilleHaloCompte`, `core/accueil/signaux_famille.dart` | A | Une règle du directeur (09/11) : jamais un halo décoratif ; la maquette met la cloche et un compteur à la place |
| F-05 | Pastille « nouveauté » sur Historique | `Destination.nouveaute`, `CleNouveaute.historiqueClasse`, `core/nouveautes/` | A | |
| F-06 | Effacement de la barre basse pendant une lecture ou une feuille | `core/accessibilite/effacement_barre_basse.dart`, `masquerBarreBasse` | A | |
| F-07 | Disque retour de niveau 2, retour par adresse (jamais `pop`) | `core/router/chemin_retour.dart`, `fiche_eleve_page.dart` | P | |
| F-08 | Fil d'Ariane sur bureau (« Foyer › Mariam ») | `core/widgets/fil_ariane.dart`, `FilArianeFiche` | P | |
| F-09 | Cloche des notifications (panneau « style C », trois onglets, annonces qu'on ferme) et loupe de recherche dans les actions d'en-tête | `features/notifications/cloche/`, `features/recherche/` | P | |
| F-10 | Barre de l'Interface guidée : quatre destinations (Accueil, Ma classe, Apprendre, Mon espace) | `nav_shell.dart` (`AppRole.student`), `_OngletBarreGuide` | P | Gardée telle quelle (MA-CMD-1) |
| F-11 | Sélecteur de profils : rangée, un état court par profil (« Salle ouverte », « À 18:00 »), point de statut toujours doublé d'un mot, anneau d'accent, dernière case « Ajouter » | `core/widgets/selecteur_profils.dart`, `AccueilFamillePage._selectionnable` | P | Reprise au même endroit sur Accueil, Famille, Historique |
| F-12 | Fondu court entre deux profils (le rond est pris au toucher, le contenu suit les données) | `core/widgets/fondu_contenu_profil.dart` | A | Comportement, pas image |

### 4.2 Accueil famille

| # | Élément | Porté par | Maquette | Remarque |
| :-- | :-- | :-- | :-- | :-- |
| F-13 | Lien « Ouvrir mon espace d'élève » (titulaire qui suit aussi des cours) | `AccueilFamillePage.espaceEleveKey`, `LienFleche` | A | ACCUEIL-TUTEUR-UNE-PORTE (09/11) |
| F-14 | Lien discret « Utiliser un autre appareil » et sa feuille (adresse de l'application, du compte, copie du lien) | `feuille_autre_appareil.dart` | A | TITULAIRE-SANS-APPAREIL (11/11) : aucune alerte pour le titulaire |
| F-15 | Carte classe : élève, classe, enseignant, prochaine séance, **heure chez soi et à La Mecque**, durée, étape ; la carte entière est le lien | `carte_classe_seance.dart`, `bloc_seance.dart` (`AffichageSeance`) | M | Maquette : bouton « Voir la classe ». « Heure de cet appareil » quand l'horloge serveur manque |
| F-16 | « Rejoindre avec {prénom} » (jamais grisé : il dit pourquoi) ; bouton de la classe | `rejoindre_avec_eleve.dart` (`BoutonRejoindreAvecEleve`, `BoutonRejoindreClasseAvecEleve`), `salle_rejoignable.dart` | P | |
| F-17 | Compte à rebours, pastille « Salle ouverte », cours du moment sans séance en base | `bloc_seance.dart`, `ancre_horloge_serveur.dart`, `core/tc_horloge/` | P | |
| F-18 | Blocage « aucun appareil prêt » avec une seule action « Connecter » (jamais pour le titulaire) | `bandeau_blocage.dart` | M | Devient une ligne de la pile « À faire » |
| F-19 | Bandeau de place (accès bloqué, impayé, suspension) | `BandeauPlace`, `accesEleveProvider` | M | Le texte du blocage ne mentionne jamais d'argent à l'enfant |
| F-20 | Carte de suivi d'attente et carte de suivi des demandes à la place de la carte de séance | `attente_classe/carte_suivi_attente.dart`, `suivi_demandes/carte_suivi_demandes.dart` | P | Carte de la demande, même place |
| F-21 | « Me présenter aux familles » (carte et page) | `attente_classe/me_presenter_page.dart`, `CarteDemandePresentation` | A | |
| F-22 | Invite de consentement d'observation | `InviteConsentementObservation` | A | |
| F-23 | Ligne WhatsApp de la famille (comptes sans numéro) | `ligne_whatsapp_famille.dart` | A | WHATSAPP-FAMILLE (23/11) |
| F-24 | Classe qui attend son enseignant (carte demi-largeur sur ordinateur, jamais toute la largeur) | `carte_classe_attente.dart`, `blocAttenteARendre` | P | « Enseignant à venir » |
| F-25 | Carte « Choisir une classe » (horaire à choisir) | `carte_choisir_classe.dart` | P | |
| F-26 | Parcours du profil choisi (étapes d'inscription) | `parcours_du_profil_choisi.dart`, `parcours_offres/bloc_parcours.dart` | A | |
| F-27 | Ligne « Bibliothèque » sous la carte de la classe | `ligne_bibliotheque_classe.dart` | P | |
| F-28 | « Avant le prochain cours » : trois actions au plus, cercles décoratifs, quatre états | `liste_preparation.dart` | P | |
| F-29 | « Dernière séance » : date, durée, présence (jamais d'absence déduite d'une déconnexion), point de fin de séance, lien Historique | `ligne_derniere_seance.dart`, `suivi_foyer/bloc_compte_rendu.dart` | M | La maquette y met « Réseau élève / enseignant » : **non mesuré** selon le code |
| F-30 | Carte « Finances de {prénom} » | `acces_finance/carte_acces_finance.dart` | P | |
| F-31 | Grille Bento partagée : une demi-grille, jamais une carte étirée sur toute la largeur | `core/widgets/grille_bento.dart`, `GrilleBento` | M | La maquette règle déjà deux colonnes ; garder la règle |
| F-32 | Squelette à la forme de la page, lecture « arrivée » avant tout rendu | `_Squelette`, `_Contenu` | P | |

### 4.3 Famille (le foyer)

| # | Élément | Porté par | Maquette | Remarque |
| :-- | :-- | :-- | :-- | :-- |
| F-33 | Liste des membres : prénom, classe quand connue, statut d'accès en texte, pastille de période financée, chevron | `foyer/ligne_membre.dart`, `foyer_page.dart`, `badge_periode_financee.dart` | P | La table de la maquette doit garder ces champs |
| F-34 | **Couleur de chaque profil** : six accents (menthe, ciel, lavande, rose, pêche, sable) ou « Sans couleur », choisis par le tuteur, vus sur les avatars, le bandeau d'identité et les lignes | `core/theme/accent_profil.dart`, `AppPalette.accentsProfil`, `core/capacites/port_accents_profils.dart`, `core/widgets/identite_profil.dart` (`BandeauProfil`), `avatar_nom.dart` (`couleurPersonne`) | **M** | **Maquette : quatre teintes fixes par rang (`--p1`…`--p4`).** Ne se change pas (consigne 04/12) |
| F-35 | Ajouter un profil élève (prénom, date de naissance, choix d'âge, photo) | `foyer/formulaire_profil_eleve.dart`, `choix_age.dart`, `photo_eleve.dart` | P | |
| F-36 | **Carte de la dette de la famille**, en tête du Foyer : motif, montant, date, ce que cela bloque, ce qui reste intact, quoi faire | `foyer/carte_dette_famille.dart` | **A** | « Le paiement aussi » (consigne 04/12) |
| F-37 | Finances du foyer : vue financière, transactions, annexes à partir de la tablette | `foyer/finances_foyer.dart`, `transactions_foyer.dart` | A | |
| F-38 | **Recharge / paiement du foyer** et son résultat | `foyer/recharge_foyer.dart`, `resultat_recharge.dart` | A | Route `tuteurFoyerRecharge`, `rechargePour`, `resultatRechargePour` |
| F-39 | Sortie de forfait | `foyer/sortie_forfait.dart` | A | Voir `A-HARMONISER-REGLES-ARGENT-ET-ARRET.md` |
| F-40 | Nos prix, en toute transparence | `foyer/nos_prix_page.dart` | P | |
| F-41 | « Ma famille » du titulaire adulte : carte du titulaire, **forfait famille**, place adulte, refus puis nouvelle demande | `foyer_page.dart`, `place_adulte.dart`, `foyer_second_adulte.dart`, `role_foyer.dart` | A | EA-5, EA-5c |
| F-42 | Inviter un second parent : invitation, envoi, réponse, acceptation | `invitation_conjoint.dart`, `invitation_envoyee.dart`, `acceptation_invitation.dart`, `reponse_invitation_supabase.dart` | P (ligne seule) | La maquette ne dessine que la ligne « Inviter un second parent » |
| F-43 | « Créer mon profil élève » (le titulaire se suit lui-même) | `foyer/creer_mon_profil_page.dart`, `tuteurAjouterPourMoi` | A | |
| F-44 | Appareil familial : liste des appareils, appairage (QR, code), retirer | `appareils/appareils_page.dart`, `appairage_page.dart`, `emetteur_qr.dart`, `liste_appareils_eleve.dart` | P | |
| F-45 | Reprise d'une inscription commencée | `foyer/reprise_foyer.dart`, `tuteurInscriptionReprise` | A | |
| F-46 | Supprimer un profil élève | `foyer/supprimer_profil_eleve.dart` | A | Règles d'argent : `A-HARMONISER-REGLES-ARGENT-ET-ARRET.md` |
| F-47 | Demander une pause d'un mois (règle : effective le mois suivant si le mois est commencé) | `pause_famille/pause_page.dart`, `entree_pause.dart` | P | |
| F-48 | Demander un changement de classe ou d'horaire | `suivi_demandes/changement_classe_page.dart` | P | |

### 4.4 Fiche d'un enfant

| # | Élément | Porté par | Maquette | Remarque |
| :-- | :-- | :-- | :-- | :-- |
| F-49 | Deux onglets **Général / Finances** | `fiche_eleve_page.dart` (`ficheEleve.onglets`) | M | Maquette : une page sans onglets |
| F-50 | Identité : photo, prénom, âge, matricule `RA-26-xxxx` | `fiche_eleve_page.dart`, `foyer/photo_eleve.dart` | P | |
| F-51 | Ligne **Informations** (photo, pays, date de naissance) | `foyer/fiche/informations_page.dart` | P | La maquette ne montre que « Pays » |
| F-52 | Ligne **Inscription** (parcours, étape) | `foyer/fiche/inscription_page.dart` | **A** | |
| F-53 | Ligne **Interface** (guidée ou standard) | `foyer/fiche/interface_page.dart` | P | |
| F-54 | Ligne **Couleur** et sa page (sélecteur de pastilles, anneau, coche, nom écrit, couleurs déjà prises, action instantanée avec retour arrière) | `foyer/fiche/couleur_page.dart`, `core/widgets/selecteur_couleur_profil.dart` | **A** | La ligne n'existe pas dans la maquette de la fiche |
| F-55 | Ligne **Caméra** (autorisée à la séance suivante) | `foyer/fiche/camera_page.dart` | P | |
| F-56 | Ligne **Accès** : code PIN, appareils appairés | `foyer/fiche/acces_page.dart` | P | |
| F-57 | **Finances de l'enfant** et page des finances | `foyer/fiche/finances_page.dart` (1012 lignes) | P (ligne) | La page elle-même n'est pas dessinée |
| F-58 | **Mouvements** (relevé) | `foyer/fiche/mouvements_page.dart` | **A** | |
| F-59 | Appareils de l'enfant : cet appareil, dernière utilisation, retirer, connecter | `appareils/appareils_eleve_page.dart` | P | |
| F-60 | Disposition à deux colonnes à partir de 1200 | `fiche_eleve_page.dart` (`CompositionFiche`) | P | Jamais une colonne mobile étirée |

### 4.5 Classe, demandes de créneau, historique

| # | Élément | Porté par | Maquette | Remarque |
| :-- | :-- | :-- | :-- | :-- |
| F-61 | Page de la classe : prochaine séance, enseignant, horaire | `classe_tuteur/classe_tuteur_page.dart`, `carte_seance_classe.dart` | P | |
| F-62 | Horaire habituel (jours, heure chez soi, heure de La Mecque) | `classe_tuteur/planning_classe_page.dart` | P | |
| F-63 | Travail à préparer (cases, lien vers le document, lecture enregistrée) | `classe_tuteur/travail_classe_page.dart` | P | |
| F-64 | Documents de la classe | `classe_tuteur/ressources_classe_page.dart` | P | |
| F-65 | Progression et « Où en est » | `classe_tuteur/progression_classe_page.dart` | P (ajout) | La maquette l'ajoute : c'est la priorité n° 1 de la vision du 05/11 |
| F-66 | **Observer la classe** (consentement, pendant la séance) | `classe_tuteur/bloc_observation_classe.dart`, `tuteurClasses/.../observer` | P | |
| F-67 | Suivi d'une demande : frise verticale à cinq étapes, étape en cours mise en avant, aucun pourcentage | `attente_classe/suivi_attente_page.dart`, `frise_attente.dart` | P | |
| F-68 | **Proposition d'un autre créneau : Accepter, Refuser, délai de réponse** | `suivi_demandes/carte_contre_proposition.dart` | P | **Défaut des maquettes : « Refuser » déborde à 1280** (§6) |
| F-69 | Carte de l'enseignant affecté (« Enseignant à venir ») | `attente_classe/carte_enseignant_attente.dart` | P | |
| F-70 | Frise d'inscription | `attente_classe/frise_inscription.dart` | A | |
| F-71 | Choisir une classe : vitrine sans enseignant, jour et heure obligatoires, recherche | `parcours_offres/choisir_classe_page.dart` (1191), `vitrine_carte.dart`, `vitrine_recherche.dart` | M | La maquette n'a que le bouton |
| F-72 | Page « Mes demandes » de présentation | `presentation_tuteur/demandes_presentation_page.dart` | A | |
| F-73 | Historique : segments **Séances / Observations** | `suivi_foyer/suivi_foyer_page.dart`, `observations_page.dart` | **A** | La maquette n'a que les séances |
| F-74 | Filtres Classe / Période / Statut, ordre « le sort du cours passe avant l'état de l'élève » | `suivi_foyer/filtres_historique.dart`, `composants_historique.dart` | M | La maquette dit « Présence » |
| F-75 | Lignes d'historique : « En cours de vérification » (jamais d'absence déduite), « annulé, non tenu » | `composants_historique.dart` (`LigneHistorique`) | P | |
| F-76 | **Réseau élève / réseau enseignant** par séance | aucun (non mesuré, `DB-HIS-03`) | **M** | Maquette : « Bon », « Moyen », « Non mesuré ». À trancher (§0.5) |
| F-77 | Détail d'une séance et point de fin de séance de l'enseignant | `suivi_foyer/detail_seance_page.dart`, `bloc_compte_rendu.dart` | A | |
| F-78 | Observations de l'enseignant (liste, détail) | `suivi_foyer/detail_observations_page.dart` | A | |
| F-79 | Carte du suivi pédagogique et messages de l'académie | `suivi_foyer/carte_suivi_pedagogique.dart`, `carte_messages_academie.dart` | A | |

### 4.6 Compte, messages, élève

| # | Élément | Porté par | Maquette | Remarque |
| :-- | :-- | :-- | :-- | :-- |
| F-80 | En-tête d'identité : photo qu'on touche, nom, rôle, matricule avec « Copier », statut | `compte/compte_tuteur_page.dart`, `ligne_matricule.dart`, `ma_photo.dart` | P | |
| F-81 | « Mon espace » : Mon foyer, Créer mon profil élève | `compte_tuteur_page.dart` | A | |
| F-82 | **Nos enseignants** | `nos_enseignants/ligne_nos_enseignants.dart` | **A** | Arrivé le 03/12 (§3) |
| F-83 | Paiements : Accès des profils élèves ; Paiements et reçus, par mois | `compte/paiements_page.dart`, `acces_finance/` | P | « Le paiement aussi » : tout son détail reste |
| F-84 | Préférences dans la page : thème en ligne, langue, notifications, accessibilité | `compte_tuteur_page.dart`, `groupe_preferences.dart` | P (sans accessibilité) | Aucun engrenage |
| F-85 | Compte et sécurité : informations, méthode de connexion, double vérification, visites des parents, **sorties** (journal des sorties, par enfant), mes données | `compte/informations_page.dart`, `securite_page.dart`, `double_verification_page.dart`, `journal_sorties/accord_sorties_page.dart`, `mes_donnees_page.dart` | P (sans double vérification ni sorties) | |
| F-86 | Aide et informations ; « Se déconnecter » avec confirmation ; version | `compte/aide_page.dart`, `compte_tuteur_page.dart` | P | |
| F-87 | Messages avec la direction et l'enseignant (écrire depuis la classe et depuis le Compte) | `features/com_messages/` | P | |
| F-88 | Connexion de l'élève : choix du profil (cartes), **pavé de code PIN à quatre chiffres**, erreurs dites sous les pastilles, « Code oublié », « Changer de profil », scanner QR, saisie du code d'appairage | `eleve_connexion/eleve_connexion_page.dart`, `scanner_page.dart`, `saisie_code_page.dart`, `core/widgets/pin_pad.dart` | M | **Aucune saisie au clavier physique** (aucun `Focus`, aucune touche) |
| F-89 | Accueil de l'enfant : bloc principal à six états, pulsation douce (sur l'échelle, jamais l'opacité), « Rejoindre » jamais grisé, interruptions de prière annoncées | `accueil_eleve/accueil_eleve_page.dart` | M | La maquette garde carte, travail, étape |
| F-90 | Bloc **Le Coran** de l'accueil : haut-parleur, un livre, deux étages | `accueil_eleve_page.dart` (`_BlocCoran`), `coran_accessibilite.dart` | **A** | CORAN-CARTE-1 |
| F-91 | Interface guidée : étiquettes audio, gabarit d'accessibilité, tutoiement, rien sur l'argent | `accueil_accessibilite.dart`, `apres_seance_accessibilite.dart`, `mon_espace_accessibilite.dart`, `core/widgets/audio_label.dart` | A | |
| F-92 | Ma classe, Apprendre (Programme, Bibliothèque, Mon livret), Mon espace | `suivi_eleve/suivi_eleve_page.dart`, `apprendre/` | P | |
| F-93 | Accueil de l'adulte apprenant : Aujourd'hui, Suivi, Profil ; ma classe, mes finances | `accueil_adulte/accueil_adulte_page.dart`, `ma_classe_adulte/`, `mon_espace_adulte/mes_finances_page.dart` | P | |
| F-94 | Drapeau : un seul, dans le détail d'un profil, pays écrit | `DECISION-DRAPEAUX-2026-12-03.md` | P | |
| F-96 | **Application de l'Interface guidée** : lue dans `session.interfaceMode` (profil d'élève), puis `modeAccessibiliteActifProvider`, appliquée **à toute l'application** ; valeur par défaut en base `'child'` | `core/session/source_session.dart` (l. 152), `core/accessibilite/mode_accessibilite.dart` (l. 83), `lib/app.dart` (l. 89), `supabase/migrations/0001_fondations.sql` (l. 103) | A | Défaut vécu le 04/12 : voir le lot MODE-GUIDE-TUTEUR |
| F-95 | États : chargement, vide, erreur, hors ligne ; aucun enfant, aucune classe, enseignant à venir | `core/widgets/etat_systeme.dart`, `offline_banner.dart` | P | `famille/etats.html` |

**Famille et élève : 96 éléments inventoriés** (recompté en §8).

## 5. Inventaire et comparaison : enseignant

Espace : `/enseignant/*`. Navigation de l'application et de la maquette : **Aujourd'hui, Classes, Messages, Compte**
(identiques). Routes : `routes.dart` lignes 591 à 720.

| # | Élément | Porté par | Maquette | Remarque |
| :-- | :-- | :-- | :-- | :-- |
| E-01 | Navigation Aujourd'hui · Classes · Messages (pastille de messages non lus) · Compte | `nav_shell.dart` (`AppRole.teacher`) | P | Inchangée |
| E-02 | Cloche et recherche dans l'en-tête | `features/notifications/cloche/`, `features/recherche/` | P | |
| E-03 | Aujourd'hui en grille Bento : prochaine séance en grande tuile, une tuile large par remplacement | `journee/journee_page.dart` (`_Composition`) | M | |
| E-04 | Carte « Prochaine séance » : état du bouton (`ctaSeance`), heure du profil, **Signaler mon absence** | `_CarteProchaineSeance`, `absence_remplacement_vue.dart`, `core/enseignant/cta_seance.dart` | P | |
| E-05 | Carte du cours annulé du jour (surface enfoncée, motif) | `_CarteCoursAnnule` | A | |
| E-06 | **Ma journée** : cours, pauses, prières | `_MaJournee`, `core/planning/journee.dart` | P | |
| E-07 | **À terminer** : trois points de fin de séance au plus, pastille « Obligatoire », liste complète | `_ATerminer`, `ListeATerminerPage`, `/enseignant/journee/a-terminer` | P | |
| E-08 | **Alertes utiles** : élèves pas encore entrés, absences, coupures ; liste complète | `_AlertesUtiles`, `ListeAlertesPage` | P | |
| E-09 | **Remplacement urgent** : offre, « J'accepte », attente par rang (règle du 07/11), remplacements confirmés (trois au plus, « Voir tout ») | `journee_page.dart`, `remplacements/remplacements_page.dart` (`AttentePriorite`), `core/enseignant/port_remplacements.dart` | P | |
| E-10 | Page Remplacements : urgent, en préparation, pris par un collègue (sans bouton) | `remplacements_page.dart` | P | |
| E-11 | Bienvenue de l'enseignant, « reste à configurer » (salle 3) | `bienvenue_enseignant/` | A | |
| E-12 | Mes classes : tri, **Classe à la une**, marques (point **et** mot « Cahier à valider »), badge « Remplacement », niveau et langue | `enseignant_classes/mes_classes_page.dart` (`ClasseALaUne`, `MarquesClasse`) | M | La maquette ajoute grille / liste |
| E-13 | Fiche de classe : carte de séance (la même `CarteSession` que l'élève), préparation, élèves, progression | `fiche_groupe/fiche_groupe_page.dart`, `preparation_seance.dart` | M | Sept sections nommées dans la maquette |
| E-14 | **Réglages de la classe** : pause programmée, cartes de la classe, sourates à retirer | `bloc_pause_classe.dart`, `tc_espace_groupe/bloc_cartes_classe.dart`, `feuille_carte_classe.dart`, `sourates_retirables_classe.dart`, `retrait_sourate.dart` | P (menu) | |
| E-15 | Liste des élèves de la classe (photo, prénom, niveau, matricule) | `_Membres`, `tc_espace_groupe/roster_classe.dart` | P | |
| E-16 | Revue de la classe (anomalies) | `revue_groupe/` | P | |
| E-17 | Annonces de la classe : lire, publier | `com_annonces/annonces_de_classe.dart`, `publier_annonce_classe_page.dart` | P | |
| E-18 | Présenter la classe aux familles | `enseignantPresentationClasse`, `attente_classe/presentation_familles_page.dart` | A | |
| E-19 | Fiche d'un élève : étape, observations du dernier point, panneau de bureau, **Signaler un besoin** | `fiche_groupe/fiche_eleve_enseignant.dart` (`BlocEtapeEleve`, `BlocObservationsEleve`, `SignalerBesoin`) | M | La maquette ajoute « vitesse », « comment on le mesure », « ce qui le freine » (neuf) |
| E-20 | **Point de fin de séance** (aujourd'hui « Cahier ») : constat prérempli, « Continuer » par défaut, feuille « Ajuster » (échelle de performance, faiblesses), makharij, reprise, évaluation, file hors ligne | `cahier/cahier_page.dart` (1969), `selecteur_reprise.dart`, `makharij.dart`, `emplacement_evaluation.dart` | A | La maquette ne dessine que la ligne « Faire le point » |
| E-21 | Correction de présence | `presence_correction/` | A | |
| E-22 | Messages : liste, fil contextuel, panneau de contexte, images, recherche | `com_messages/` | P | |
| E-23 | Rangées « Écrire à… » dans Mes classes et dans la fiche de classe | `com_messages/entree_messages_contexte.dart` | M | Doublon que la maquette supprime au profit d'un raccourci |
| E-24 | Communauté des enseignants | `com_communaute/`, `enseignantCommunaute` | P | |
| E-25 | Bibliothèque hors salle : rayons, étape, arrêt de chaque classe, fiche d'une ressource, recherche | `tc_catalogue/surface_bibliotheque.dart`, `detail_ressource_page.dart`, `core/tc_bibliotheque/` | P | |
| E-26 | Mes revenus : mois choisi, estimation, par classe dépliable, règle des 47 % | `revenus_enseignant/revenus_enseignant_page.dart` | P | |
| E-27 | Compte de l'enseignant : identité professionnelle (pays, langues, fuseau, plafond), photo publique et accord de publication, contrats, double vérification, déconnexion | `profil_enseignant/` | A | |
| E-28 | Disponibilités | `creneaux/`, `enseignantCreneaux` | A | |
| E-29 | Coordonnées de versement et paiements reçus | `paiements_recus/` | P (ligne) | La maquette ne l'indique que dans Revenus |
| E-30 | Heures de prière | `enseignantProfilPriere`, `core/priere/` | A | |
| E-31 | Accord du journal des sorties | `journal_sorties/` | A | |
| E-32 | Nos enseignants (Compte commun) | `nos_enseignants/` | A | Page réservée à qui peut la lire |
| E-33 | États chargement, aucune classe, aucune séance, erreur, hors ligne | `etat-*.html`, `core/widgets/etat_systeme.dart` | P | |
| E-34 | Drapeau dans le détail d'un élève, pays écrit | `DECISION-DRAPEAUX-2026-12-03.md` | P | |

**Enseignant : 34 éléments inventoriés** (recompté en §8).

## 6. Inventaire et comparaison : salle

Espace : `/salle` (`features/salle`, `features/salle_seance`, `features/salle_enseignant`), quatre rôles, une seule salle.
La maquette (JS) et sa spécification sont dans la PR #798. **Règle déjà posée par le directeur le 03/12** : rien ne change
de place sans ordre ; seuls les détails cités bougent. La spécification de la PR est fidèle à cette règle ; le travail de
ce lot est de **tenir la liste « à garder »** ci-dessous.

| # | Élément | Porté par | Maquette | Remarque |
| :-- | :-- | :-- | :-- | :-- |
| S-01 | Barre du chrono : anneau, « Reste », événement dessus, états 5 dernières minutes, dépassement, pause | `salle_seance/dynamique_chrono.dart`, `chrono_salle.dart`, `marque_chrono.dart`, `core/widgets/chrono_vivant.dart` | M | Se déplie sur la largeur (PDF p. 2) ; reste à sa place |
| S-02 | File d'événements du chrono, « +1 », deux boutons Oui / Non de la pause | `pilote_dynamique.dart` | M | Étendu |
| S-03 | Ligne d'état « En ligne » / « En salle » et point vert | `chrome_seance.dart`, `LigneEtatSalle` | M | « En ligne » et point vert retirés (doublon cité) ; « En salle » de l'élève gardé |
| S-04 | **« Visite de contrôle possible. »** (mention permanente, point pendant une visite annoncée) | `information_controle.dart`, `mention_seance.dart`, `core/widgets/permanent_notice.dart` | P | Gardée sous la barre |
| S-05 | Barres de réseau, seuils, relevé de qualité | `core/video/seuils_reseau.dart`, `releve_qualite.dart`, `vignette_video.dart` | P | |
| S-06 | Île de l'enseignant (téléphone) : retour, capsule, barres, micro, œil | `capsule_seance.dart`, `telephone_plein_ecran.dart` | P | Même place, même contenu |
| S-07 | Barre d'actions flottante (six cases : Micro, Caméra, Élèves, Pointeur, Plus, Quitter) | `dock_seance.dart`, `barre_outils_salle.dart`, `core/widgets/commande_salle.dart` | P | S'efface aussi au toucher |
| S-08 | Colonne des commandes au bord de début (ordinateur) : titre du document, chrono, état, boutons en groupes, Sortir, Quitter | `salle_ordinateur.dart` | P | **Ne bouge pas** |
| S-09 | Panneau « Élèves » : vidéo de l'enseignant en tête, carte par élève, fiche courte, rappel discret | `panneau_eleves.dart` (1342), `salle/fiche_seance.dart` | P | |
| S-10 | Panneau « Bibliothèque » (320 de large) et Bibliothèque sous « Plus » au téléphone | `panneau_bibliotheque_salle.dart`, `bibliotheque_seance.dart`, `etagere_supports.dart` | M | « Afficher » devient « ouvrir pour soi » |
| S-11 | Support : page qui ne bouge jamais, glisser, repère de page, rangement | `surface_page_fixe.dart`, `zone_support.dart`, `glisser_page.dart`, `repere_page.dart`, `rangement_support.dart`, `lecteur_support.dart`, `barre_support.dart` | P | |
| S-12 | Partager un document : présentation, page du Coran en salle, état du partage | `salle_enseignant/presentation_coran.dart`, `vue_presentation.dart`, `page_coran_salle.dart`, `panneau_supports.dart` | M | Un bouton « Partager » |
| S-13 | Pointeur de l'enseignant | `pointeur_salle.dart` | P | |
| S-14 | Écrire, stylet (cinq boutons), annotations, palette | `ecriture_seance.dart`, `tc_dock/barre_stylet.dart`, `couche_annotation.dart`, `palette_tableau.dart`, `core/tc_outils/` | P | |
| S-15 | **Commandes pédagogiques** (panneau à deux onglets) et outils d'enseignement en tuiles | `commandes_pedagogiques.dart`, `outils_enseignement.dart`, `panneau_seance.dart` | A | |
| S-16 | **Gestes de l'enseignant vers un élève** : sortir de la séance, réadmettre (GESTES-POINTEUR) | `core/video/gestes_salle.dart`, `_ElevesSortis` | A | |
| S-17 | Scène de la classe : visages en grille, soi en dernier, modes d'affichage, fond doux | `salle/scene_classe.dart`, `core/widgets/grille_visages.dart`, `cadre_visage.dart` | M | Avatar avec halo quand un document est à l'écran |
| S-18 | Halo de qui parle | `vignette_video.dart`, `halo_lumiere.dart` | P | |
| S-19 | Pause : réglage de la classe, relais par la visio, « Démarrer la pause » | `core/pause_seance/`, `salle/seance_vivante.dart` | M | Micros et caméras fermés, Praxis, compte à rebours |
| S-20 | **Entrée : le moment de l'arche** (une fois, 700 ms), puis scène d'attente | `core/widgets/entree_arche.dart`, `scene_attente.dart`, `salle_page.dart` (`_ArcheDeLAttente`) | P | La marque reste (03/12) |
| S-21 | Praxis (entrée, attente, pancarte) | `core/vivant/praxis_vivant.dart`, `core/vivant/entree/` | M | On ne le redessine pas (compétence `praxis-rewayah`) |
| S-22 | Préparation avant d'entrer : test caméra et micro, fenêtre d'ouverture | `salle/preparation_eleve.dart`, `preparation_enseignant.dart`, `pre_vol_classe.dart`, `core/video/pre_vol.dart` | M | Avant-salle (lot C1, autre agent) |
| S-23 | « Vous continuez sur l'autre appareil » (premier et second appareil) | `salle/passage_second_appareil.dart`, `core/video/second_appareil.dart` | M | Fenêtre centrée sur ordinateur |
| S-24 | Micro bloqué (feuille), erreurs de caméra (refus, occupée, absente) | `feuille_micro_bloque.dart`, `salle_page.dart` (`_ErreurCamera`) | M | Intégrés à la barre |
| S-25 | Quitter avec confirmation ; garde de fermeture du navigateur | `dock_seance.dart`, `core/video/fermeture_salle.dart`, `garde_fermeture*.dart` | P | |
| S-26 | **Fin de séance de l'élève** (standard ou guidé, fin ou sortie) | `salle_seance/resultat_seance.dart` | A | |
| S-27 | **Reprise du support** et mémoire de page de la classe | `salle/reprise_support.dart`, `position_reprise.dart`, `memoire_page_classe.dart` | M | Devient « dernier document » |
| S-28 | Son : activation, bloqué par le navigateur, rappel sonore | `hors_salle.dart`, `core/video/signal_rappel*.dart` | A | |
| S-29 | Écran maintenu éveillé | `core/video/ecran_eveille*.dart` | A | |
| S-30 | Repli audio, publication différée, politique de la caméra | `core/video/repli_audio.dart`, `publication_differee.dart`, `politique_camera.dart` | A | Lot C2 en cours |
| S-31 | Interface guidée dans la salle : tutoiement, détails adaptés | `core/i18n` (`salle.seulEnseignantTutoie`…), `resultat_seance.dart` | A | |
| S-32 | Vue du contrôleur (visite de contrôle) et présentation observée par le tuteur | `salle_page.dart` (`_EnteteControle`), `presentation_observee.dart` | A | |
| S-33 | Effacement automatique de l'île et de la barre après 3 s | `AppMouvement.masquageSalle` | M | Aussi au toucher (PDF p. 3) |
| S-34 | Camarades et annuaire de la séance | `salle/camarades_salle.dart`, `annuaire_seance.dart`, `core/video/video_camarades.dart` | P | |
| S-35 | Annonce des gestes (lecteur d'écran), notes déposées, signalement | `annonce_geste.dart`, `notes_deposees.dart`, `signalement_seance.dart` | A | |

**Salle : 35 éléments inventoriés** (recompté en §8).

## 7. Inventaire et comparaison : mushaf

Espace : lecteur `/tc/mushaf` (hors salle) et page du Coran dans la salle. Maquette (JS) et spécification : PR #802.

| # | Élément | Porté par | Maquette | Remarque |
| :-- | :-- | :-- | :-- | :-- |
| M-01 | Lecteur `MushafPage` : trois rendus (page du mushaf, lecture agrandie, focus de la classe) | `tc_mushaf/mushaf_page.dart`, `core/tc_coran/moteur_mushaf.dart` | M | Maquette : Une page, Deux pages, Lecture agrandie ; le focus reste en salle |
| M-02 | En-tête : nom de la sourate, « Page n sur 604 · Juz n », plage de versets (« v. 105 à 107 ») | `_Entete` | P | Ne bouge pas |
| M-03 | En-tête compact d'une ligne (téléphone), le choix du rendu replié sous l'icône des réglages | `_EnteteCompact` | P | |
| M-04 | Choix du rendu | `_ChoixMode`, `SelecteurSection` | M | Trois choix |
| M-05 | Page de Médine à 15 lignes, composée telle que l'édition | `page_madina_15.dart`, `core/tc_coran/layout_madina_15.dart`, `vue_page_mushaf.dart` | M | Papier plus clair, cadre fermé |
| M-06 | Deux pages en vis-à-vis quand elles tiennent | `OuvertureMushaf`, `tientEnDoublePage` | P | « doit rester » (PDF p. 12) |
| M-07 | Cadre et ornement de la marque, cartouche de sourate | `cadre_ornement.dart` (`CadreMushaf`, `FiletsCartoucheMushaf`), `EnteteSourate` | M | L'ornement de la marque reste (03/12) ; jamais le logo |
| M-08 | Pied de page : numéro, juz, côté ; **notice de composition** (ce que la composition vaut) | `_PiedDePage`, `NoticeComposition` | M | |
| M-09 | Flèches rondes de chaque côté de la page, clavier, glisser au téléphone | `fleches_page_mushaf.dart`, `FeuilletageDesModes` | P | |
| M-10 | Réglage de taille (50 à 400 %) | `_ReglageTaille` | P | |
| M-11 | Lecture agrandie, verset par verset | `vue_verset_agrandi.dart`, `texte_continu_mushaf.dart` | M | Même papier, même cadre |
| M-12 | Focus de la classe (plage active au centre) | `vue_focus_classe.dart` | P | Trois boutons ronds en salle |
| M-13 | Languette de reprise (« Revenir page 30 »), la sienne et celle du groupe | `_Reprises`, `_LanguetteReprise` | P | |
| M-14 | **« Aller à »** : recherche (page, sourate, référence), table des sourates, en-tête fixe | `navigation_coran_feuille.dart`, `core/tc_coran/navigation_coran.dart` | M | Trois onglets ; la hauteur contredit FLUIDITE-2 (feuille pleine) : à arbitrer |
| M-15 | À propos de cette édition | `a_propos_edition.dart` | P | |
| M-16 | **Attribution de la source du texte (Tanzil)** au pied de l'écran | `_Attribution` (`mushaf_page.dart`) | **A** | Obligation de licence : la maquette ne la dessine pas |
| M-17 | Police du mushaf et textes du lecteur | `police_mushaf.dart`, `textes_lecteur_coran.dart` | A | Mots étirés : `mushaf/DIAGNOSTIC-ENCODAGE.md` |
| M-18 | Coran en Interface guidée (étiquettes audio, gabarit) | `accueil_eleve/coran_accessibilite.dart` | A | |
| M-19 | Page du Coran dans la salle : bibliothèque sourate et verset, présentation | `salle_enseignant/page_coran_salle.dart`, `panneau_enseignant.dart`, `core/tc_bibliotheque/lecture_coran.dart` | P | Un seul composant de page |
| M-20 | Bornes de juz, de hizb, de quart ; sajda | `page_madina_15.dart`, `layout_madina_15.dart` | M | Marge extérieure, signe dans la ligne |
| M-21 | Marque-page de reprise (position) | `core/tc_coran/etat_lecture_coran.dart`, `_Reprises` | M | La maquette en veut plusieurs (table à créer) |
| M-22 | Ouvrir le Coran depuis la Bibliothèque ou l'accueil de l'élève | `core/tc_bibliotheque/capacite_lecture_coran.dart`, `ouvreur_onglet*.dart`, `Routes.tcMushaf` | A | |

**Mushaf : 22 éléments inventoriés** (recompté en §8).

## 8. Total et contrôle du compte

| Espace | Éléments | P (présent) | A (absent, à garder) | M (modifié, à vérifier) |
| :-- | :-- | :-- | :-- | :-- |
| Famille et élève | 96 | 50 | 32 | 14 |
| Enseignant | 34 | 19 | 10 | 5 |
| Salle | 35 | 13 | 9 | 13 |
| Mushaf | 22 | 9 | 4 | 9 |
| **Total** | **187** | | | |

Les lots : 22 (MODE-GUIDE-TUTEUR, L0 à L20). Compte produit par un script sur les colonnes des tableaux ci-dessus ; une ligne « P (ligne seule) » ou « P (sans …) » compte comme P.

## 9. Ce que les maquettes apportent de neuf (à reprendre)

**Famille et élève**
- **La pile « À faire »** : un seul endroit où se rangent, par priorité, ce qui attend un geste (appareil à connecter,
  paiement du mois, inscription à reprendre, proposition à accepter). Elle remplace les bandeaux empilés au-dessus des
  cartes. Les éléments existants (F-18, F-19, F-22, F-23) y deviennent des lignes ; aucun n'est supprimé.
- **La carte de la séance qui porte le temporaire** (compte à rebours, salle ouverte, « Rejoindre avec Mariam »,
  conseil d'appareil) et change d'état sur place (séance reportée, demande en cours, enseignant à venir).
- **Une hiérarchie lisible** : le permanent a une place fixe, l'occasionnel a un seul endroit, le temporaire vit dans
  la carte (`famille/ARCHITECTURE.md` §3).
- **La table à gauche, les actions à droite sur ordinateur** (Famille, Historique) au lieu d'une colonne de téléphone
  étirée.
- **« Où en est Mariam »** dans la classe et **« Ton étape »** chez l'enfant : la priorité n° 1 de la vision.
- **Le suivi d'une demande « comme une livraison »** reprend la frise existante, avec la proposition en tête.

**Enseignant**
- **La carte de la séance qui réunit « Avant de rentrer »** : ce qui est prévu, document de la séance, test caméra et
  micro, élèves attendus (avec la seule note à connaître).
- **Une pile unique triée** : remplacement urgent, puis « À terminer », puis « À savoir » ; plus de bloc vide.
- **Le dossier de classe en sections nommées**, les réglages rares derrière « Réglages de la classe », et la bibliothèque
  en « Commun à toutes vos classes ».
- **La fiche de l'élève qui répond aux quatre questions de la vision** : où il en est, où il va, comment on le mesure,
  à quelle vitesse.

**Salle**
- **Une barre dynamique unique** (chrono, entrées et sorties « +1 », pause, réseau) qui se déplie sur la largeur ;
  les doublons « connecté » sont supprimés ; « ouvrir pour soi » puis « Partager » ; le dernier document en tête.

**Mushaf**
- **Un papier qui se détache du fond**, un cadre fermé, des bornes lisibles, trois affichages dont deux pages
  conservées, une feuille « Aller à » plus légère, des marque-pages.

## 10. Défauts des maquettes elles-mêmes (à corriger avant toute reprise)

| # | Défaut | Preuve | Correction |
| :-- | :-- | :-- | :-- |
| D-1 | « Refuser » déborde du conteneur sur `famille/demande.html`, proposition d'un autre créneau, 1280 sombre (commentaire du directeur) | `outils/style.css` ligne 313 : `.actions .btn{min-width:260px;width:auto}` s'applique à partir de 600 ; deux boutons de 260 et un écart de 16 font 536 de large, plus que la carte de la proposition dans sa demi-colonne. Capture : `captures/demande-proposition-1280-sombre.png`. **Cause lue dans la feuille de style, pas mesurée dans un navigateur** | Dans la carte de proposition : `min-width:0; flex:1 1 0` sur les deux boutons, libellés qui passent à la ligne si besoin, et un contrôle automatique que le bord droit du bouton ne dépasse jamais celui du conteneur à 1280, 1440 et 820 |
| D-2 | Le code PIN n'a que des touches à la souris dans la maquette `eleve.html` | `eleve.html`, pavé de dix touches | Dessiner le champ qui reçoit le clavier : quatre pastilles qui se remplissent à la frappe, focus visible, mention « Tape ton code avec le clavier » sur ordinateur seulement ; le pavé tactile reste |
| D-3 | **Le vrai code n'a pas de clavier non plus** (défaut de l'application, pas seulement de la maquette) | `core/widgets/pin_pad.dart` : aucun `Focus`, aucun `KeyboardListener`, aucune touche ; `eleve_connexion_page.dart` l'emploie tel quel | Lot L1 |
| D-4 | Les profils n'ont pas leur couleur : quatre teintes fixes par rang | `outils/style.css` : `--p1f`…`--p4e` | Reprendre `AppPalette.accentsProfil` (six accents + « Sans couleur ») ; les profils sans couleur choisie gardent le rendu actuel de l'application |
| D-5 | La fiche de l'enfant n'a pas la ligne Couleur, ni Inscription, ni Mouvements | `fiche-enfant.html` | Ajouter les trois lignes à leur rang actuel (F-52, F-54, F-58) |
| D-6 | La navigation de la maquette n'est pas celle de l'application | `accueil.html`, `famille.html` | Redessiner avec Accueil · Foyer · Historique · Compte, ses spécificités (F-01 à F-08) |
| D-7 | La maquette Compte n'a ni « Nos enseignants », ni « Mon foyer », ni « Sorties », ni double vérification | `compte.html` | Ajouter (F-81, F-82, F-85) |
| D-8 | Le réseau élève et enseignant est dessiné alors qu'il n'est pas mesuré | `historique.html`, `accueil.html` | Question au directeur (§0.5) ; en attendant, ne pas le coder |
| D-9 | La dette de la famille, la recharge et les mouvements n'ont aucun écran | `famille.html` | Les dessiner dans les maquettes du lot L3 et L8 avant le code (« le paiement aussi ») |
| D-10 | L'attribution de la source du texte du Coran est absente du lecteur | `mushaf/maquettes/lecteur.html` | La dessiner au pied de la page (M-16) |
| D-11 | La maquette de l'accueil élève ne montre pas le bloc « Le Coran » ni les étiquettes audio de l'Interface guidée | `eleve.html` | Dessiner F-90 et F-91 |

## 11. Critères d'acceptation communs à tous les lots

Un lot n'est « rendu » que si **chacun** de ces points est vrai et montré (captures dans
`docs/current/captures/E2E/<lot>/`, règle R3) :

1. **Largeurs** : 1280 et 1440 sur ordinateur (jamais une carte ni une colonne de téléphone étirée), 390 sur
   téléphone, plus 820 si l'écran a une forme de tablette.
2. **Thèmes** : clair et sombre.
3. **Les cinq états** : chargement, contenu, vide, erreur, hors ligne.
4. **Aucune lèvre** ni aucun motif générique (`DECISION-ANTI-GENERIQUE-2026-12-03.md`) : contrôle écrit dans la PR,
   avec la liste des éléments regardés. La marque (logo, symbole, arche, ornement) reste.
5. **Le tableau « Ce qui bouge par rapport à l'application actuelle »**, dans la description de la PR, avec la phrase
   du directeur pour chaque ligne (celles du §1 ou du PDF du 01/12, citées mot pour mot). **Une ligne sans phrase n'a
   pas le droit d'exister.**
6. **Une seule page par fonction** : si une page neuve remplace une ancienne, l'ancienne est supprimée et son adresse
   redirigée dans la même PR, avec la liste des fichiers supprimés (invariant du 29/11).
7. **La navigation actuelle est inchangée** : mêmes destinations, même ordre, mêmes noms, mêmes spécificités (§4.1).
8. **Aucun détail de la liste « à garder » du lot n'a disparu** : la PR joint la ligne de chaque détail avec la
   capture où il se voit. Un détail retiré par erreur est une faute du lot, même si tous les tests passent.
9. **Une seule barre de défilement par écran, celle de la page** (`DECISION-DEFILEMENT-2026-11-01.md`).
10. **Les vérifications du dépôt** (`dart analyze --fatal-infos`, `flutter test`, `tool/verifier_jetons.dart`,
    `tool/verifier_branchement.dart`, `tool/verifier_conversations.dart`), l'arabe complet, la typographie française.
11. **La preuve, c'est le directeur** : « fait » veut dire prouvé par lui en production, après fusion. Un test vert
    n'est pas une preuve.

## 12. Les lots

Une PR par lot. Un lot ne touche que sa zone ; les composants partagés (`core/widgets/`) ne changent que par ajout,
sauf mention contraire. Les agents ouvrent les PR, le pilote fusionne. Chaque lot qui dessine quelque chose de neuf
montre d'abord la maquette corrigée au directeur (règle du 21/11 : « montrer des références avant de coder »).

### Ordre recommandé

| Rang | Lot | Pourquoi à cette place |
| :-- | :-- | :-- |
| 0 | **MODE-GUIDE-TUTEUR** Interface guidée limitée à l'espace élève | Défaut vécu par le directeur le 04/12, indépendant des maquettes : se livre en premier |
| 1 | **L0** Corriger les maquettes | Rien ne se code sur des maquettes qui contredisent le directeur |
| 2 | **L1** Code PIN au clavier | Défaut réel, petit, indépendant : se livre tout de suite |
| 3 | **L2** Accueil famille | Le plus vu ; c'est là que « tout était éparpillé » |
| 4 | **L3** Famille (foyer) | Porte la couleur des profils et la dette : la consigne du directeur |
| 5 | **L4** Fiche d'un enfant | Même zone que L3 (couleur, accès, appareils) |
| 6 | **L5** Classe d'un enfant | |
| 7 | **L6** Demandes de créneau | Corrige le bouton « Refuser » |
| 8 | **L7** Historique | Dépend de la réponse sur le réseau mesuré |
| 9 | **L8** Compte et finances | « Le paiement aussi » |
| 10 | **L9** Élève : connexion, Interface guidée, adulte | Après L1 ; l'Interface guidée a été « laissée pour compte » |
| 11 | **L10** Enseignant, Aujourd'hui | |
| 12 | **L11** Enseignant, Classes et classe | |
| 13 | **L12** Enseignant, élève et point de fin de séance | |
| 14 | **L13** Enseignant, remplacements, revenus, messages, bibliothèque, compte | |
| 15 | **L14** à **L17** Salle | Après C1 (avant-salle) et C2 (vidéo), qui touchent la même zone |
| 16 | **L18** à **L20** Mushaf | Zone séparée : peut se faire en parallèle de tout le reste |

**22 lots** (MODE-GUIDE-TUTEUR, puis L0 à L20). Les lots de familles L2 à L9 partagent la coquille de navigation : un seul agent à la fois sur
`core/widgets/nav_shell.dart`, et seulement pour un correctif, jamais pour un changement de destinations.

---

### MODE-GUIDE-TUTEUR. L'Interface guidée ne s'applique qu'à l'espace élève (défaut du 04/12, en tête des lots)

- **Constat (04/12/2026, relevé du pilote).** Un compte à la fois tuteur et élève adulte (le compte de test « Dyna »)
  qui active l'Interface guidée sur son profil d'élève (`lib/features/foyer/fiche/interface_page.dart`, écrit par
  `service_appairage.dart` ligne 289, `'interface_mode'`) voit **toute l'application en Mode Accessibilité**, espace
  tuteur compris. Chaîne en cause : `session.interfaceMode` (`core/session/source_session.dart`, ligne 152, valeur du
  profil) puis `modeAccessibiliteActifProvider` (`core/accessibilite/mode_accessibilite.dart`, ligne 83), appliqué
  globalement dans `lib/app.dart` (ligne 89, `InterfaceMode.enfant` pour toute l'application).
- **Arbitrage du pilote (04/12).** L'Interface guidée s'applique seulement à l'espace élève, jamais aux espaces tuteur,
  famille ou enseignant d'un compte qui cumule les rôles.
- **Règle du directeur (04/12), mot pour mot** : « il ne doit [pas] être activé par défaut pour un adulte ». Fait relevé
  en production : `student_profiles.interface_mode` a pour défaut `'child'::interface_mode` (`0001_fondations.sql`,
  ligne 103). Tout chemin d'insertion qui ne donne pas la valeur met donc un adulte en Interface guidée. Aujourd'hui
  aucun adulte n'est en mode child (8 en standard) : **le défaut n'a pas encore fait de victime**, la menace est
  l'insertion à venir.
- **Objectif.** (a) Un défaut tiré de la cohorte ou de l'âge : adulte ou autonome = standard, mineur = guidé, côté
  base **et** côté chemin d'insertion. (c) L'Interface guidée limitée à l'espace élève.
- **À garder tel quel.** Tout le Mode Accessibilité de l'espace élève (F-10, F-88 à F-91 : barre guidée, étiquettes
  audio, gabarit, tutoiement, Coran guidé) ; le réglage « Interface » de la fiche de l'enfant (F-53) ; le choix par le
  tuteur d'activer l'Interface guidée sur le profil d'un adulte (« aussi activable par un adulte », `CLAUDE.md`) ; la
  valeur de chaque profil existant.
- **À corriger.** L'application globale dans `lib/app.dart` : la présentation guidée n'est appliquée qu'aux routes de
  l'espace élève (`/eleve/*`, `/connexion/eleve*`, la salle de l'élève), jamais à `/tuteur/*`, `/enseignant/*`, ni au
  Compte du tuteur ; la salle suit le rôle avec lequel on y entre. Le défaut de colonne et les insertions qui l'omettent
  (par exemple `supabase/migrations/20261012214714_f86_child_auth_origin_guard.sql` et les créations de profils
  élèves) reçoivent le mode de leur cohorte.
- **Fichiers.** `lib/app.dart`, `lib/core/accessibilite/mode_accessibilite.dart`, `lib/core/session/source_session.dart`,
  `lib/core/router/app_router.dart` (ligne 4553 lit aussi `modeAccessibiliteActifProvider`), `lib/features/foyer/fiche/interface_page.dart`
  (lecture), une migration nouvelle sous `supabase/migrations/`.
- **Contraintes de base (consigne du directeur).** La migration ne compte **aucun** `DELETE`, `DROP` ni `TRUNCATE` ;
  elle change le défaut (`ALTER ... SET DEFAULT` ou un déclencheur d'insertion tiré de `cohorte` et de `student_type`).
  **Aucune réécriture des données existantes sans décision écrite du directeur** : pas de `UPDATE` sur les profils
  actuels. Installation par le pilote, selon la checklist de `supabase/CLAUDE.md`, puis vérification en production.
- **Critères propres.** Le compte Dyna avec `interface_mode = 'child'` voit l'espace famille en **affichage normal** et
  l'espace élève en **mode guidé** ; un compte qui n'a que le rôle élève mineur reste guidé partout ; test de
  fournisseur sur la route (tuteur, enseignant : standard ; élève : guidé) ; test SQL : l'insertion d'un profil
  `autonomous` ou `adulte_18_plus` sans valeur reçoit `standard`, celle d'un mineur `child` ; captures à 390 et 1280,
  clair et sombre, de l'Accueil famille et de l'Accueil élève du même compte.

### L0. Corriger les maquettes (documentation, dans les branches des quatre PR)

- **Objectif.** Mettre les maquettes d'accord avec les consignes du 04/12 avant tout code : elles servent de critère
  d'acceptation, elles ne doivent donc pas retirer de détail.
- **À garder tel quel.** Le layout, le style global et les captures que le directeur a déjà acceptés. Rien d'autre ne
  change dans les maquettes que ce qui est dans « à corriger ».
- **À corriger.** D-1 à D-11 du §10 : « Refuser » qui déborde ; clavier du PIN dessiné ; couleurs des profils ; lignes
  Couleur, Inscription, Mouvements de la fiche ; navigation actuelle (Accueil · Foyer · Historique · Compte) ; Compte
  complet ; dette, recharge et mouvements ; attribution du texte du Coran ; bloc « Le Coran » de l'accueil élève ;
  réseau mesuré mis en question.
- **Fichiers.** `docs/current/REFONTE-ESPACES/famille/maquettes/*.html` et `outils/style.css`, `outils/generer.mjs`
  (PR #801) ; `enseignant/maquettes/` (PR #799, `_style.css`, `_construire.py`) ; `salle/maquettes/` (PR #798) ;
  `mushaf/maquettes/` (PR #802). Aucun fichier de `lib/`.
- **Critères propres.** Chaque défaut D-n a sa capture avant / après ; le débordement de « Refuser » est vérifié par
  une mesure automatique de la boîte du bouton contre celle de son conteneur à 820, 1280, 1440 ; le directeur revoit
  les captures de `demande-proposition` et `fiche-enfant`.
- **Dépendances.** Le travail se fait sur les branches des PR (ou après leur fusion), pas dans `main` seul.

### L1. Code PIN de l'élève au clavier physique

- **Objectif.** Sur ordinateur, saisir les chiffres du code au clavier, comme à la souris.
- **À garder tel quel.** Le pavé géant à dix touches, le code à quatre chiffres (`CodeLocal.longueur`), **le code ne
  quitte jamais l'appareil** (ADR-005, aucun envoi réseau), les erreurs dites sous les pastilles, « Code oublié »,
  « Changer de profil », l'ordre des chiffres de gauche à droite aussi en arabe, les étiquettes audio, le retour
  tactile `Pressable`, le choix du profil, le scanner QR et la saisie du code d'appairage.
- **À corriger.** Aucune touche du clavier n'est reçue (D-3). Chiffres de 0 à 9 (rangée du haut **et** pavé numérique),
  Retour arrière efface, Entrée valide quand le code est complet, Échap n'efface rien ; focus automatique sur le
  champ à l'ouverture sur ordinateur, sans ouvrir de clavier à l'écran sur téléphone ; focus visible ; une phrase
  « Tape ton code ou touche les chiffres » sur ordinateur seulement ; collage refusé.
- **Fichiers.** `lib/core/widgets/pin_pad.dart` (composant partagé : ajout, pas de changement d'API),
  `lib/features/eleve_connexion/eleve_connexion_page.dart` (aucun changement attendu), test dans `test/`.
- **Critères propres.** Test de widget qui envoie `LogicalKeyboardKey.digit1…digit0`, `numpad1…numpad0`,
  `backspace`, `enter` et vérifie `onCodeComplet` ; test que la touche du clavier ne double pas un toucher ; le
  lecteur d'écran annonce « chiffre saisi » sans dire le chiffre ; captures 1280 et 1440, clair et sombre, avec le
  focus visible ; le tableau « Ce qui bouge » cite : « Sur ordinateur le clavier doit fonctionner pour saisir ces
  chiffres et pas que la souris » (04/12/2026).

### L2. Accueil famille

- **Objectif.** Layout de `famille/accueil.html` : rangée des profils, **une carte de la séance qui porte le temporaire**,
  **une pile « À faire »** pour l'occasionnel, le permanent à place fixe, deux colonnes sur ordinateur.
- **À garder tel quel.** F-11 (sélecteur, états courts, points doublés d'un mot), F-12 (fondu entre profils), F-13
  (« Ouvrir mon espace d'élève »), F-14 (« Utiliser un autre appareil » et sa feuille), F-15 (heure chez soi **et**
  La Mecque, « Heure de cet appareil »), F-16, F-17, F-20, F-21, F-22, F-23 (WhatsApp), F-24, F-25, F-26, F-27, F-28
  (trois actions au plus), F-29 (jamais d'absence déduite), F-30, F-31 (jamais une carte étirée), F-32, le halo vert
  du cercle Compte (F-04), toute la navigation (§4.1).
- **À corriger.** « Tout était éparpillé » : l'occasionnel entre dans la pile (appareil à connecter, paiement,
  inscription à reprendre, proposition à accepter, consentement, WhatsApp) sans perdre aucun de ses gestes ; « On voyait
  juste le bouton rejoindre » : la carte dit ce que la personne peut faire. Questions ouvertes à trancher par le directeur
  **avant** de coder : bouton plein « Voir la classe » ou carte entière lien (F-15) ; « Photo à fournir » (P6) ;
  « Réseau » (F-29).
- **Fichiers.** `lib/features/accueil_famille/*` (surtout `accueil_famille_page.dart`, `carte_classe_seance.dart`,
  `bloc_seance.dart`, `bandeau_blocage.dart`, `liste_preparation.dart`), `lib/core/widgets/grille_bento.dart`
  (lecture seule), maquette `famille/maquettes/accueil.html`.
- **Critères propres.** Pour chaque ligne de la pile, la capture montre l'état « rien à faire » (la pile disparaît,
  jamais un bloc vide) ; la salle ouverte garde un seul bouton plein ; test que le profil du titulaire n'a jamais
  d'alerte d'appareil ; arabe et tutoiement de l'enfant non touchés.

### L3. Famille (le foyer)

- **Objectif.** Layout de `famille/famille.html` : profils (table à gauche sur ordinateur), appareil familial, actions
  utiles à droite.
- **À garder tel quel.** F-33 (champs de la ligne : classe, statut d'accès en texte, pastille de période financée),
  **F-34 : la couleur de chaque profil (six accents et « Sans couleur »), visible sur les avatars, le bandeau d'identité
  et les lignes, exactement comme aujourd'hui**, F-35, **F-36 (carte de la dette de la famille, en tête)**, F-37, **F-38
  (recharge et son résultat)**, F-39, F-40, F-41 (forfait famille, place adulte), F-42, F-43, F-44, F-45, F-46, F-47,
  F-48, le sélecteur de profils (F-11).
- **À corriger.** « Éparpillé » : regrouper ce qu'on peut faire (connecter un appareil, demander une classe, inviter
  un second parent, demander une pause, ajouter un profil) en « Actions utiles », sans en retirer. Brancher la
  couleur réelle de chaque profil dans la table et la maquette (D-4). Dessiner la dette et la recharge dans la maquette
  avant le code (D-9).
- **Fichiers.** `lib/features/foyer/foyer_page.dart`, `ligne_membre.dart`, `carte_dette_famille.dart`,
  `finances_foyer.dart`, `place_adulte.dart`, `lib/features/appareils/appareils_page.dart`,
  `lib/core/widgets/identite_profil.dart` et `avatar_nom.dart` (lecture seule), maquette `famille/maquettes/famille.html`.
- **Critères propres.** Pour chaque profil de test, la capture montre la couleur choisie ; un profil « Sans couleur » ne
  prend aucune couleur au hasard ; le titulaire adulte voit « Ma famille » complet ; un compte sans dette ne voit
  pas la carte de dette.

### L4. Fiche d'un enfant et ses sous-pages

- **Objectif.** Layout de `famille/fiche-enfant.html` : identité, paramètres, appareils, choix du profil et code PIN.
- **À garder tel quel.** F-49 (Général / Finances), F-50, F-51, **F-52 (Inscription)**, F-53, **F-54 (Couleur et sa page :
  pastilles, anneau, coche, nom écrit, couleurs déjà prises, retour arrière)**, F-55, F-56, F-57, **F-58 (Mouvements)**,
  F-59, F-60, le fil d'Ariane, le disque retour par adresse (F-07, F-08), les neuf adresses `segmentsFicheEleve`.
- **À corriger.** Regrouper les paramètres en une liste lisible d'un regard (« ce qu'on peut faire ») ; la maquette doit
  recevoir les lignes Couleur, Inscription, Mouvements (D-5). Vérifier que le PIN dessiné dans la fiche est celui du L1.
- **Fichiers.** `lib/features/foyer/fiche_eleve_page.dart`, `lib/features/foyer/fiche/*`,
  `lib/core/widgets/selecteur_couleur_profil.dart` (lecture seule), maquette `fiche-enfant.html`.
- **Critères propres.** Chaque sous-page garde son adresse ; la page Couleur change la couleur à l'écran **tout de
  suite** et la remet si le serveur refuse (DECISION-FLUIDITE) ; le drapeau reste dans le détail du profil, jamais sur
  l'avatar.

### L5. Classe d'un enfant

- **Objectif.** Layout de `famille/classe.html` : prochaine séance, « Où en est Mariam », horaire habituel, avant le
  cours, historique récent, bibliothèque, écrire à l'enseignant.
- **À garder tel quel.** F-61 à F-66 (observer la classe, consentement), horaire aux deux heures, travail à préparer
  avec ses quatre états, le lien « Écrire à… » (F-87), les quatre sous-pages (`segmentsClasse`).
- **À corriger.** Regrouper les actions de la classe ; ajouter « Où en est » à partir de la progression existante.
- **Fichiers.** `lib/features/classe_tuteur/*`, `lib/features/accueil_famille/liste_preparation.dart` (lecture seule).
- **Critères propres.** Classe sans enseignant : « Enseignant à venir », jamais un nom inventé ; observer la classe
  n'apparaît que pendant la séance et avec consentement.

### L6. Demandes de créneau (suivi et proposition)

- **Objectif.** Layout de `famille/demande.html` ; la référence fonctionnelle est `GESTION-CLASSES/CYCLE-DEMANDE-CRENEAU.md`.
- **À garder tel quel.** F-67 (cinq étapes, aucun pourcentage, aucune barre qui avance seule), F-68 (Accepter, Refuser,
  **délai de réponse**, le serveur vérifie l'échéance et la place), F-69, F-70, F-71 (vitrine sans enseignant, jour et
  heure obligatoires), F-72, F-48 ; CY-E2 (demande entière depuis la notification, l'autre créneau à la minute) ; version
  simple pour l'enfant de moins de 10 ans (tutoiement, aucun délai chiffré, rien sur l'argent).
- **À corriger.** **Le bouton « Refuser » ne doit plus déborder** (« Ce bouton, il déborde, il sort du conteneur ») ;
  correction dans l'application aussi si le composant réel a la même cause : vérifier `carte_contre_proposition.dart`
  à 1280 et 1440 avant de dire qu'il est sain.
- **Fichiers.** `lib/features/suivi_demandes/*`, `lib/features/attente_classe/suivi_attente_page.dart`,
  `frise_attente.dart`, `lib/features/parcours_offres/*` (lecture), maquette `demande.html`.
- **Critères propres.** Test de mise en page : à 360, 390, 820, 1280, 1440 et avec texte agrandi, les deux boutons
  restent dans leur conteneur ; une échéance dépassée désactive la réponse avec une phrase vraie.

### L7. Historique

- **Objectif.** Layout de `famille/historique.html` : lignes sur téléphone, table sur ordinateur (la page défile,
  jamais un cadre).
- **À garder tel quel.** F-73 (segments Séances / Observations), F-74 (filtres, le sort du cours avant l'état de
  l'élève), F-75 (« En cours de vérification », jamais d'absence déduite d'une déconnexion), F-77, F-78, F-79, aucune
  action d'écriture dans l'Historique, la pastille de nouveauté sur l'onglet (F-05).
- **À corriger.** La maquette doit recevoir le segment Observations (D-8, F-73). **Ne pas coder le réseau tant que le
  directeur n'a pas tranché** (§0.5).
- **Fichiers.** `lib/features/suivi_foyer/*`, maquette `historique.html`.
- **Critères propres.** « Non mesuré » ne s'écrit que si la mesure existe ; capture d'un cours annulé et d'un cours
  reporté.

### L8. Compte et finances

- **Objectif.** Layout de `famille/compte.html` : ce qu'il faut régler en tête, le reste en lignes.
- **À garder tel quel.** F-80 à F-87 : **Nos enseignants (F-82)**, Mon foyer et Créer mon profil élève (F-81),
  Paiements et reçus par mois, Accès des profils élèves, préférences dans la page (thème en ligne, langue,
  notifications, accessibilité), double vérification, **sorties**, visites des parents, mes données et suppression,
  confirmation avant déconnexion, version ; les règles d'argent de `A-HARMONISER-REGLES-ARGENT-ET-ARRET.md`.
- **À corriger.** Aucun montant ne s'affiche à l'enfant ; les montants sensibles gardent leur masque
  (`bascule_montants.dart`, `montant_sensible.dart`) ; dessiner les lignes absentes (D-7).
- **Fichiers.** `lib/features/compte/*`, `lib/features/acces_finance/*`, `lib/features/foyer/fiche/finances_page.dart`
  (lecture), `lib/features/nos_enseignants/ligne_nos_enseignants.dart` (lecture).
- **Critères propres.** Le tuteur ne voit « Nos enseignants » que si la capacité est servie ; le parcours d'un paiement
  du mois, de la ligne « À régler » au reçu, est joué de bout en bout dans les captures.

### L9. Élève : connexion, accueil en Interface guidée, adulte apprenant

- **Objectif.** Layout de `famille/eleve.html` : « Qui apprend aujourd'hui ? », code PIN, accueil guidé, accueil adulte.
- **À garder tel quel.** F-88 (choix du profil, erreurs dites, scanner, code d'appairage), F-89 (six états, pulsation
  douce, « Rejoindre » jamais grisé, interruptions de prière), **F-90 (bloc Le Coran)**, **F-91 (étiquettes audio,
  gabarit d'accessibilité, tutoiement)**, F-10 (barre guidée de quatre destinations), F-92, F-93, aucun montant ni
  mention d'argent pour l'enfant.
- **À corriger.** Le PIN au clavier vient de L1 ; l'Interface guidée « laissée pour compte depuis le début » doit avoir
  ses écrans dessinés (D-11) avant le code.
- **Fichiers.** `lib/features/eleve_connexion/*`, `lib/features/accueil_eleve/*`, `lib/features/accueil_adulte/*`,
  `lib/features/apprendre/*`, `lib/features/suivi_eleve/*`.
- **Critères propres.** Texte agrandi sans coupure ; étiquettes audio présentes sur chaque cible ; connexion et
  scanner d'un autre appareil depuis la page de connexion (demande du directeur, 03/12 nuit) vérifiés.

### L10. Enseignant : Aujourd'hui

- **Objectif.** Layout de `enseignant/aujourdhui.html` : une carte de la séance qui réunit « Avant de rentrer », une pile
  triée (remplacement, à terminer, à savoir), « Ma journée » en appui.
- **À garder tel quel.** E-01 à E-11 : `ctaSeance`, heure du profil, Signaler mon absence, cours annulé (E-05),
  « Obligatoire », trois à terminer au plus, alertes utiles avec leur liste, remplacement urgent et son attente par
  rang, trois remplacements confirmés et « Voir tout », bienvenue et reste à configurer, la navigation.
- **À corriger.** Les blocs vides disparaissent (un occasionnel sans contenu ne se rend pas) ; le test caméra et micro
  attend le lot C1.
- **Fichiers.** `lib/features/journee/*`, `lib/core/enseignant/*`, `lib/core/planning/*`, `lib/features/bienvenue_enseignant/*`.
- **Critères propres.** Un enseignant sans classe, sans séance, hors ligne : chaque état dessiné ; le remplacement
  urgent passe avant tout (règle du 07/11).

### L11. Enseignant : Classes et dossier de classe

- **Objectif.** Layout de `enseignant/classes.html`, `classes-liste.html`, `classe.html`.
- **À garder tel quel.** E-12 (à la une, marques, point **et** mot), E-13, E-14 (réglages : pause programmée, cartes,
  sourates à retirer), E-15, E-16, E-17, E-18, E-24, E-25.
- **À corriger.** Le doublon « Écrire à… » (E-23) devient un raccourci vers Messages **sans** supprimer la possibilité
  d'écrire depuis une classe ; les réglages rares passent derrière « Réglages de la classe ».
- **Fichiers.** `lib/features/enseignant_classes/*`, `lib/features/fiche_groupe/*`, `lib/features/tc_espace_groupe/*`,
  `lib/features/com_messages/entree_messages_contexte.dart`.
- **Critères propres.** Une classe en remplacement, une classe pleine, une classe sans élève ; la liste des élèves
  reste lisible à 1280 sans carte étirée.

### L12. Enseignant : fiche de l'élève et point de fin de séance

- **Objectif.** Layout de `enseignant/eleve.html` : où il en est, où il va, comment on le mesure, à quelle vitesse, ce
  qui le freine, présence, agir.
- **À garder tel quel.** E-19 (étape, observations, Signaler un besoin, panneau de bureau), **E-20 tout le point de fin
  de séance** (constat prérempli, « Continuer » par défaut, Ajuster, échelle de performance, faiblesses, makharij,
  reprise, évaluation, file hors ligne), E-21.
- **À corriger.** « Vitesse » et « comment on le mesure » n'ont pas de donnée ni d'écran : ce sont des **ajouts** qui
  dépendent du serveur ; l'agent dit en premier ce qui n'existe pas côté base et n'invente rien.
- **Fichiers.** `lib/features/fiche_groupe/fiche_eleve_enseignant.dart`, `lib/features/cahier/*`,
  `lib/features/presence_correction/*`.
- **Critères propres.** Le mot décidé est « Point de fin de séance » (le code dit encore « Cahier ») : l'agent le change
  seulement s'il en a l'ordre écrit du directeur (`mots-rewayah`) ; moins de 20 secondes pour un point sans exception.

### L13. Enseignant : remplacements, revenus, messages, bibliothèque, compte

- **Objectif.** Layout de `remplacement.html`, `revenus.html`, `messages.html`, `bibliotheque.html`.
- **À garder tel quel.** E-10, E-22, E-25, E-26 (mois choisi, règle des 47 %), E-27 (identité professionnelle, photo
  publique, contrats), E-28, E-29, E-30, E-31, E-32.
- **À corriger.** Rien de nommé par le directeur ; le compte, les disponibilités et les coordonnées de versement ne sont
  pas dessinés : ils gardent leur forme actuelle et passent au style global sans changer de contenu.
- **Fichiers.** `lib/features/remplacements/*`, `lib/features/revenus_enseignant/*`, `lib/features/com_messages/*`,
  `lib/features/tc_catalogue/*`, `lib/features/profil_enseignant/*`, `lib/features/creneaux/*`,
  `lib/features/paiements_recus/*`.
- **Critères propres.** Aucun montant en dollars hors de ce que la règle permet aux enseignants (`REGLES-NOUVELLES.md`
  P1 à P3 : poser la question avant de toucher à la paie).

### L14. Salle : la barre dynamique

- **Objectif.** Les corrections ciblées de `salle/SPEC.md` §1 : une barre qui se déplie sur la largeur (entrées et
  sorties « +1 », pause, réseau, caméra) ; **chaque élément reste à sa place actuelle**.
- **À garder tel quel.** S-01 à S-08, S-25, S-34 : anneau, « Reste », « Visite de contrôle possible. », « En salle »
  de l'élève, barres de réseau, colonne des commandes, panneau Élèves avec la vidéo de l'enseignant en tête,
  confirmation de Quitter.
- **À corriger.** Les doublons « connecté » (point vert, mot « En ligne ») ; les bandeaux de connexion à part ; « La
  caméra ne s'allume pas » en bandeau de toute la largeur.
- **Fichiers.** `lib/features/salle_seance/dynamique_chrono.dart`, `pilote_dynamique.dart`, `chrono_salle.dart`,
  `chrome_seance.dart`, `lib/core/video/seuils_reseau.dart`.
- **Critères propres.** Chaque événement est annoncé une fois, poliment ; mouvement réduit respecté ; arabe retourné,
  chiffres de gauche à droite ; pas de son pour une entrée, une sortie ou le réseau.

### L15. Salle : île, barre d'actions, micro, effacement

- **Objectif.** L'île et la barre d'actions s'effacent aussi **au toucher**, le micro ouvert se voit d'un coup d'œil.
- **À garder tel quel.** S-06, S-07 (six cases), S-33 (effacement après 3 s), S-14, S-15, S-16 (gestes vers un élève),
  S-24, la place du bouton Micro.
- **À corriger.** Le violet qui disparaît sans rien d'autre quand le micro s'ouvre (PDF p. 2).
- **Fichiers.** `lib/features/salle_seance/telephone_plein_ecran.dart`, `telephone_enseignant.dart`, `dock_seance.dart`,
  `barre_outils_salle.dart`, `capsule_seance.dart`, `lib/core/widgets/commande_salle.dart`.
- **Critères propres.** La page ne bouge jamais quand le reste s'efface ; la barre du chrono ne change ni de place ni de
  taille ; vérifier 390 et 1280 enseignant et élève.

### L16. Salle : bibliothèque, supports et partage

- **Objectif.** « Ouvrir pour soi » puis « Partager » ; états du partage ; dernier document en tête.
- **À garder tel quel.** S-09, S-10, S-11, S-12, S-13, S-27 (reprise), la page qui ne bouge jamais, le panneau de droite
  de 320 de large.
- **À corriger.** « Afficher » ne montre que des numéros de page ; fiche, deux boutons et liste de pages à remplacer par
  un seul geste.
- **Fichiers.** `lib/features/salle_enseignant/*`, `lib/features/salle_seance/panneau_supports.dart`,
  `bibliotheque_seance.dart`, `lib/features/salle/reprise_support.dart`.
- **Critères propres.** Les six états du partage (pour moi seul, en cours, partagé, écart de page, caché, échec) ont une
  capture ; l'élève ne reçoit jamais la vidéo d'un autre quand un document est à l'écran (décision du 30/11).

### L17. Salle : avant-salle, entrée avec Praxis, pause

- **Objectif.** Praxis et sa pancarte après l'arche ; pause avec micros et caméras fermés, compte à rebours, annonce du
  retour ; fenêtre « autre appareil » centrée.
- **À garder tel quel.** S-19 (réglage, relais), S-20 (l'arche, une fois, 700 ms, jamais remplacée), S-21 (Praxis de
  `lib/core/vivant/` : on ne le redessine pas, `praxis-rewayah`), S-22, S-23, S-28, S-29, S-30, S-31, S-32, S-35.
- **À corriger.** La fenêtre « autre appareil » qui étire deux boutons sur ordinateur (PDF p. 4).
- **Fichiers.** `lib/core/vivant/entree/*`, `lib/core/widgets/entree_arche.dart`, `scene_attente.dart`,
  `lib/features/salle/passage_second_appareil.dart`, `preparation_*.dart`, `lib/core/pause_seance/*`.
- **Critères propres.** Coordination écrite avec les lots C1 (fenêtre, avant-salle) et C2 (vidéo) de
  `ORCHESTRATION-2026-12-03.md` avant la première ligne ; jamais un logo sur une page du Coran.

### L18. Mushaf : papier, cadre, tête et pied, bornes

- **Objectif.** `mushaf/SPEC.md` §1, §3, §4 : papier qui se détache du fond, cadre fermé, bornes en marge, encre, lignes
  de la page 2.
- **À garder tel quel.** M-02, M-03, M-06, M-07 (ornement de la marque, cartouche), M-08 (notice de composition), M-09,
  M-10, M-12, M-13, M-15, **M-16 (attribution de la source)**, M-17, M-19, M-20 hors du cadre.
- **À corriger.** Les mots étirés (verset 5 de la sourate 2) ; page 2 ; la borne « mal faite » (03/12).
- **Fichiers.** `lib/features/tc_mushaf/page_madina_15.dart`, `cadre_ornement.dart`, `vue_page_mushaf.dart`,
  `lib/core/tc_coran/layout_madina_15.dart`.
- **Critères propres.** Aucune ombre sur la page, aucune couleur nouvelle hors `app_palette.dart` ; vérifier 412, 820
  debout, 1180 couché, 1280, 1440 ; la règle de la borne attend l'avis du directeur (§10 de la spécification).

### L19. Mushaf : « Aller à », marque-pages, verset

- **Objectif.** Une feuille « Aller à » légère à trois onglets, des marque-pages, un menu du verset.
- **À garder tel quel.** M-14 (recherche par page, sourate, référence ; en-tête fixe de FLUIDITE-2), M-15, M-21 (reprise),
  M-22.
- **À corriger.** La feuille qui prend tout l'écran (PDF p. 11) ; **arbitrer avec FLUIDITE-2** (feuille pleine hauteur
  décidée le 03-04/12) avant de la rendre à 62 % ; plusieurs marque-pages demandent une table et sa RLS : migration
  installée par le pilote selon la checklist de `supabase/CLAUDE.md`.
- **Fichiers.** `lib/features/tc_mushaf/navigation_coran_feuille.dart`, `mushaf_page.dart`,
  `lib/core/widgets/app_bottom_sheet.dart` (lecture), `supabase/migrations/` (si accord du directeur).
- **Critères propres.** Ajouts nommés « de moi » dans la spécification (marque-pages multiples, menu du verset) : le
  directeur peut les refuser sans toucher au reste.

### L20. Mushaf : une page, deux pages, lecture agrandie, tablette

- **Objectif.** Trois affichages (« deux pages » conservé, combiné avec une page par écran), page de tablette debout à la
  largeur utile, lecture agrandie sur le même papier.
- **À garder tel quel.** M-01 (focus de la classe en salle), M-04, M-06, M-09, M-10, M-11 (verset par verset), M-18.
- **À corriger.** « Lecture agrandie trop brute » ; tablette debout « trop nul, narrow » (PDF p. 12 et 13).
- **Fichiers.** `lib/features/tc_mushaf/mushaf_page.dart`, `vue_page_mushaf.dart`, `vue_verset_agrandi.dart`,
  `texte_continu_mushaf.dart`.
- **Critères propres.** Le choix est gardé par personne et par appareil ; une page reçue de la classe s'affiche toujours
  en page du mushaf.

## 13. Reste incertain, à demander au directeur ou à vérifier

1. **Réseau mesuré** (F-29, F-76) : la maquette le dessine, le code dit qu'il n'est pas mesuré. Les lots C1 et C2
   (`releve_qualite.dart`) peuvent le changer : vérifier avant de trancher.
2. **Bouton « Voir la classe »** contre carte entière en lien (F-15) et « Photo à fournir » (P6) : décisions écrites
   dans le code, contredites par la maquette.
3. **La couleur du profil et le bandeau d'identité** : le directeur veut les couleurs actuelles. Le bandeau d'accent
   collé au bord haut d'une carte (`BandeauProfil`) est un rectangle derrière l'avatar, pas une bordure d'un seul côté :
   je ne le tiens pas pour une « lèvre » (§1 de la décision du 03/12), mais je n'ai pas fait trancher le directeur.
4. **Hauteur de la feuille « Aller à »** : 62 % de la hauteur (maquette) contre pleine hauteur à en-tête fixe
   (FLUIDITE-2, `main`).
5. **« Point de fin de séance »** contre « Cahier » : le mot décidé le 13/11 n'est pas encore partout dans le code.
6. **Éléments de la salle et du mushaf non revus dans l'application lancée** : l'écran de l'élève sur ordinateur n'a pas
   été revu depuis la capture du 11/11 (`salle/EMPLACEMENTS-ACTUELS.md`).
7. **Compte exact de l'inventaire** : pas d'exhaustivité garantie (§0.3).
