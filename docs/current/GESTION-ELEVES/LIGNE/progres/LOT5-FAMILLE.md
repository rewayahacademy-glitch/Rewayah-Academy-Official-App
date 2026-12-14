# LOT 5 : famille (style C) et WhatsApp (14/12/2026)

Branche `claude/lot5-famille-1214`. Plan maître §2, mot pour mot : « Un seul composant WhatsApp ; « Demander le
numéro » et « Ajouter le numéro » ; correction de toute donnée et de la photo ; niveau défini à la main, relié au
programme ». Critères : lignes 10, 19, 41 à 48, 74, 81 à 83, 85 de `INVENTAIRE-ACTIONS-2026-12-13.md`. **Le pilote a coupé le lot le 14/12 : « 5A » = lignes 10, 19, 41, 42, 47, 48 (ce fichier) ; « 5B » = lignes 43 à 46, 74, 81 à 83, 85, lancé à part (§5 : d'où il part).** Aucune donnée
de personne dans ce fichier. **Rien n'est prouvé en production.**

## 1. Inventaire de l'existant (relevé avant toute ligne, 14/12)

| Chose | Ce qui existe | Ce que le lot en fait |
| :--- | :--- | :--- |
| Numéro lu par la direction | `whatsapp_famille_direction` (`20261201018500`, garde `eleves.voir_contact` ou `inscriptions.contacter` depuis `20261210130000`), port `core/admin/whatsapp_direction.dart`, composant `LigneWhatsappDirection` (`features/admin_admissions/ligne_whatsapp_direction.dart`) dans la feuille d'admission, le dossier de l'élève et le panneau des inscriptions | **Devient le seul composant** (même fichier, même nom de classe : le panneau des inscriptions, zone d'un autre agent, n'est pas touché). Il lit une nouvelle lecture `whatsapp_fiche_direction` qui rend en plus ce qui est écrit sur l'objet |
| Numéro affiché à la main (doubles) | `famille_page.dart` (ligne clé / valeur sans lien), `demande_creneau_page.dart` (idem) | Remplacés par le composant unique ; plus aucune ligne WhatsApp recomposée |
| Lien `wa.me` | `lienWhatsapp` (`whatsapp_direction.dart`) | Gardé, une seule définition |
| Numéro donné par la famille | `mon_whatsapp`, `definir_mon_whatsapp` (journalisé par `20261213356000`), `LigneWhatsappFamille` dans la pile « À faire » de l'accueil | Gardés ; `mon_whatsapp` rend en plus `demandeLe` (la demande de la direction), la ligne de l'accueil le dit |
| Champ de saisie du numéro | `ChampWhatsapp` (`features/inscription/etapes/champ_whatsapp.dart`) | Réutilisé par la feuille « Ajouter le numéro » de la direction (aucun second champ) |
| Corriger l'identité | `corriger_identite` (K3), `MenuCorrectionsDossier`, `FeuilleCorrection` | Gardés ; le lot ajoute la langue de cours et la photo à côté, mêmes règles (motif, clé, journal, `compte_corrige`) |
| Photo | `poser_photo_eleve` (titulaire seulement), seau `avatars`, politiques `avatar_*_foyer`, `PhotoEleve`, `PortPhotos.televerser` | Nouveau geste `poser_photo_eleve_direction` (capacité `comptes.corriger`) et politique d'écriture `avatar_ecriture_direction` ; l'envoi du fichier réutilise `PortPhotos.televerser` |
| Langue de cours | source unique `student_profiles.langue_cours` (lot 1-B) | Nouveau geste `corriger_langue_cours` |
| Niveau | `progression_promouvoir` (rôle admin, exige une décision antérieure), `progression_historique` → déclencheur `socle_decision_niveau` → `eleve_etape_en_cours` ; écran Pédagogie > Progression (`SelecteurNiveauProgramme`, `niveauxProgrammeProvider`) | Nouveau geste `definir_etape_eleve` (capacité `evaluation.evaluer`, première décision permise, version publiée seulement) qui écrit la même table : le déclencheur existant pose l'étape. Le sélecteur d'étapes existant est réutilisé |
| Notes internes | `ajouter_note_eleve`, `SectionNotesDossier` | Voir ligne 19 (§4) |
| Famille et fratrie | `lire_famille`, `familleProvider`, page Famille et son arbre ; **l'en-tête du dossier (`TeteDossier`) montre déjà les frères et sœurs, chacun un lien vers son dossier** | Rien recréé (ligne 10 : existait) |
| Écrire à une famille | `contacter_famille`, `FeuilleEcrireFamille`, `LienEcrireEmail` | Non retouchés (lignes 43 à 46, §4) |

## 2. Carte des conséquences des gestes du lot

### 2.1 Demander le numéro (geste 10 de `CARTE-CONSEQUENCES.md`)

| Maillon | Ce qui change | Vérification |
| :--- | :--- | :--- |
| Bouton | « Demander le numéro » (secondaire) dans le composant WhatsApp, seulement sans numéro, avec la capacité `messages.ecrire_familles` et une famille connue ; « en cours » pendant l'appel ; disparaît quand la demande est écrite (une par jour) | Test du composant |
| Serveur | `demander_whatsapp_famille(p_candidature, p_cle)` : socle GE (`ge_ouvrir`, motif facultatif, clé d'idempotence, verrou foyer) ; refus `numero_deja_connu`, `deja_demande_aujourdhui` (jour de l'académie), `sans_famille` | Scénario W1 à W4 |
| Journal | `ge_journal` cible foyer, aucun numéro | Scénario |
| Objet | Phrase « Numéro demandé par <nom>, le <date> à <heure>. » dans le composant (lue au journal par `whatsapp_fiche_direction`), la même au dossier, à la famille, à la demande, à l'admission | Test |
| Famille | Notification `whatsapp_demande` (dans l'application, aucun courriel : `notification_courriel` à faux) qui ouvre l'accueil ; la ligne « À faire » dit « La direction vous demande votre numéro WhatsApp » | Test de la ligne |
| Listes, compteurs | Aucun compteur ne compte les numéros ; le journal du dossier montre le geste | — |
| Retour | Avis en haut (réussite ; refus : échec qui reste) ; on reste sur la page | Test |
| Serveur muet | « Résultat inconnu » sur le composant, « Vérifier » relit | Test |

### 2.2 Ajouter le numéro (geste 11)

| Maillon | Ce qui change | Vérification |
| :--- | :--- | :--- |
| Bouton | « Ajouter le numéro » (sans numéro) ou « Corriger le numéro » (avec numéro), capacité `comptes.corriger` ; feuille : `ChampWhatsapp`, motif, « Enregistrer le numéro » | Test |
| Serveur | `ajouter_whatsapp_famille(p_candidature, p_numero, p_motif, p_cle)` : numéro normalisé (`private.whatsapp_normaliser`), rangé dans `candidature_contacts` (la seule place du numéro) ; refus `numero_illisible`, `motif_requis`, `sans_famille`, `deja_fait` si identique | Scénario W5 à W8 |
| Journal | cible foyer, jamais le numéro | Scénario |
| Objet | « Ajouté par <nom>, le <date> à <heure>. » ; si la famille l'a donné elle-même : « Donné par la famille, le … » | Test |
| Famille | `compte_corrige` (nature `whatsapp`) : la famille voit son numéro sur son accueil (la ligne « À faire » disparaît) | Scénario |
| Listes, compteurs | Le dossier, la famille, la demande relisent le composant (invalidation de la lecture) | Test |
| Retour | Avis en haut, feuille fermée | Test |

### 2.3 Corriger la photo (geste 12)

| Maillon | Ce qui change | Vérification |
| :--- | :--- | :--- |
| Bouton | « Changer la photo » dans le menu des corrections du dossier (capacité `comptes.corriger`) ; feuille : choisir l'image, motif, « Enregistrer la photo » | Test |
| Serveur | Envoi au seau `avatars` sous `<eleve>/` (politique `avatar_ecriture_direction`, capacité vérifiée par `public.photo_direction_dossier`), puis `poser_photo_eleve_direction(p_eleve, p_cle_photo, p_motif, p_cle)` : clé validée (`private.photo_cle_valide`), écrite dans `student_profiles.avatar_storage_key` (la seule clé) | Scénario P1 à P3 |
| Objet | La photo du dossier, de la ligne, de la famille (même source `photo_source`) ; le journal du dossier | Test |
| Famille | `compte_corrige` (nature `photo`) | Scénario |
| Ce qui en découle | Le badge « photo manquante » et la porte du placement (`photo_eleve_cle`) lisent la même clé | Scénario |

### 2.4 Corriger la langue de cours (geste 12)

`corriger_langue_cours(p_eleve, p_langue, p_motif, p_cle)` ; capacité `comptes.corriger` ; langue du catalogue `langues_cours` ; écrit `student_profiles.langue_cours` (source unique du lot 1-B, lue par le moteur) ; journal, `compte_corrige` (nature `langue`) ; le dossier relit. Refus `langue_inconnue`, `deja_fait`, `sans_fiche_eleve`. Scénario L1 à L3.

### 2.5 Définir le niveau (geste 13)

| Maillon | Ce qui change | Vérification |
| :--- | :--- | :--- |
| Bouton | « Définir l'étape » dans la section « Progression » du dossier (capacité `evaluation.evaluer`) ; feuille : les étapes de la version **publiée** du programme (sélecteur existant), motif, « Enregistrer l'étape » | Test |
| Serveur | `definir_etape_eleve(p_eleve, p_niveau, p_motif, p_cle)` : étape d'une version publiée seulement (`etape_hors_programme`), première décision permise (là où `progression_promouvoir` refuse) ; écrit `progression_historique` ; le déclencheur existant `socle_decision_niveau` pose `eleve_etape_en_cours` (origine `decision`) ; refus `deja_fait` sur la même étape | Scénario N1 à N4 |
| Objet | La section « Progression » du dossier : l'étape et « depuis » (lecture `etape_eleve`) ; le journal du dossier | Test |
| Autres rôles | L'élève et la famille voient l'étape dans « Apprendre » (même lecture `etape_eleve_lecture`) ; l'enseignant dans le suivi | Lecture unique, non retouchée |
| Ce qui en découle | Date limite de l'étape comptée depuis ce jour (règle du socle) | Scénario |

### 2.6 Frères et sœurs d'un clic (ligne 10)

Relevé en codant : l'en-tête du dossier (`tete_dossier.dart`, « Fait partie de la famille X », la fratrie, « Ouvrir la
famille ») le fait déjà, d'un clic par enfant. Un second bloc a été écrit puis retiré le jour même (jamais deux fois la
même chose). Rien à coder ; la preuve reste à faire par le directeur.

### 2.7 Noter un contact hors de l'application (ligne 19)

| Maillon | Ce qui change | Vérification |
| :--- | :--- | :--- |
| Bouton | Dans « Notes internes » : « Une note » / « Un contact hors de l'application » ; pour un contact, le canal (appel, WhatsApp, courriel, rencontre, autre), le jour (calendrier, jusqu'à un an en arrière), le texte, « Noter le contact » | Test |
| Serveur | `noter_contact_eleve` (capacité `eleves.noter`, clé d'idempotence, refus `parametre_invalide` pour un canal, un texte ou un jour à venir) ; la note est une note interne (`private.notes_eleve`, colonnes `contact_canal`, `contact_le`) | Scénario C1 |
| Objet | La note dit « Appel, le <jour> », puis le texte, puis « <jour d'écriture> · par <nom> » | Test |
| Journal | Le geste au journal de l'élève, sans le texte | Scénario |
| Retour | Avis en haut (réussite, échec) ; une saisie incomplète se dit sous le champ | Test |

## 3. Ce qui est fait (codé et testé localement, **rien prouvé en production**, migration non installée)

| Ligne | Fait | Preuve locale |
| :--- | :--- | :--- |
| 10 | Rien à faire : existait (§2.6) | Test existant « tete du dossier » (`dossier_eleve_test.dart`) |
| 19 | « Noter le contact » (§2.7) | `dossier_eleve_test.dart` groupe « LOT 5A », scénario C1 |
| 41 | Un seul composant `LigneWhatsappDirection` ; les deux lignes recomposées (`famille_page.dart`, `demande_creneau_page.dart`) le posent à leur place | `lot5a_whatsapp_test.dart` |
| 42 | « Demander le numéro », « Ajouter le numéro » / « Corriger le numéro », la phrase sur l'objet, la phrase vraie quand aucun geste ne peut aboutir, la ligne de l'accueil de la famille, la notification | `lot5a_whatsapp_test.dart`, scénarios W1 à W5 |
| 47 | « Changer la photo », « Corriger la langue de cours », avec motif et phrase sur l'objet | `dossier_eleve_test.dart` groupe « LOT 5A », scénarios P1, L1 |
| 48 | « Définir l'étape » dans le programme publié seulement | `dossier_eleve_test.dart` groupe « LOT 5A », scénario N1 |

Migration `20261214500000_lot5a_famille_whatsapp.sql` (non installée) ; scénario `supabase/tests/scenarios_lot5a_famille.sql`
(9 cas verts sur une base rejouée depuis `main`). Captures : `docs/current/captures/E2E/LOT5-FAMILLE/`.

### 3 bis. Revue du pilote sur la PR #956 (14/12)

| Point | Correction |
| :--- | :--- |
| B1 | Plus aucun « حُفظ », « enregistré », « saved » : chaque texte dit le verbe du geste (« Définir l'étape », « L'étape est définie. », « حُدّدت المرحلة. ») |
| B2 | `faits_corrections_eleve` rend le nom de l'étape du geste (`etape.nom`) et l'étape en cours (`etapeEnCours`, avec ou sans classe) ; la Progression la lit sans classe ; phrase « Étape « {nom} » définie par … ». Test qui échouait avant (`etape sans classe`), scénario N1/N2, N3 |
| Notification | `demander_whatsapp_famille` rend `notifies` ; 0 : « Numéro demandé, mais aucun tuteur n'a de compte actif… » (W6). Les feuilles ne disent plus « la famille est prévenue » mais « chaque tuteur qui a un compte actif en est informé » |
| Déjà demandé | Avis d'information, plus d'échec |
| Photo | `poser_photo_eleve_direction` refuse `photo_absente` si le fichier n'est pas dans le seau `avatars` (P2) |
| Page Famille | Le composant WhatsApp toujours posé ; « Contact non visible » seulement quand le serveur masque |
| Journal | Les quatre gestes du lot ont leur nom dans le journal du dossier (« Photo changée », « Étape définie »…) |
| Captures | Données cohérentes (journal rempli) ; page Famille, demande de créneau, feuilles Photo et Langue à 390 et 1280. L'avatar reste l'initiale : la capture n'a pas d'image réelle |

## 4. Ce qui n'est pas fait, et pourquoi

- **Rien n'est prouvé en production** : la migration n'est pas installée (le pilote l'installe), aucune case n'est cochée par le directeur.
- « Une demande par jour » est écrite en dur (jour de l'académie, `private.ge_jour()`) : aucun réglage de relance n'existe dans `app_config` (le lot 3B ne lit que `fuseau_academie`). Si le directeur veut un autre rythme, un réglage est à créer.
- La capacité WhatsApp par mission (ligne 91) n'est pas faite.
- Les autres données du dossier se corrigent toujours par « Corriger le compte » (`corriger_identite`, K3) : le lot n'y a pas touché.
- Le panneau des inscriptions (zone d'un autre agent) pose le même composant sans modification de son fichier : il hérite des gestes.

## 5. Lot 5B : d'où il part (relevé du 14/12)

| Ligne | Ce qui existe | Ce qui manque |
| :--- | :--- | :--- |
| 43 | `contacter_famille` et `FeuilleEcrireFamille` écrivent à une famille à la fois (dossier, page Famille) | Une fonction serveur d'envoi groupé (plusieurs foyers, une clé, un journal par foyer) et le geste sur une sélection de la liste des familles |
| 44 | La compétence `affiches-rewayah` produit des affiches ; le courriel part de `supabase/functions/_shared/courriel` | Un modèle de courriel qui porte une affiche (pièce ou image), et le choix de l'affiche dans la feuille d'écriture |
| 45 | `DECISION-ANNONCES-NOTIFS-2026-11-21.md` décide la traduction automatique ; `contacter_famille` envoie le texte tel quel | La traduction dans la langue de la famille (`langue_communication`) avant l'envoi, et l'aperçu de ce que la famille lira |
| 46 | Les modèles de courriel d'invitation sont dans `supabase/functions/_shared/courriel/` | Le texte validé par le directeur (aucun dans `docs/current/TEXTES-VALIDES/`), puis le modèle |
| 74 | Rien pour recevoir : aucune boîte de réception branchée | Toute l'infrastructure (adresse, réception, rattachement au dossier) : une décision du directeur d'abord |
| 81 | `SectionSignalementsDossier` dans le dossier de l'élève | La vue des signalements à deux dossiers (élève et enseignant) et son geste de traitement côte à côte |
| 82 | La capacité `eleves.changer_titulaire` existe (`CapaciteDirection.elevesChangerTitulaire`) | Le geste et l'écran : à vérifier, aucun bouton relevé dans le dossier ni la page Famille |
| 83 | `retirer_profil_double` (K11) et son inverse dans « Corriger le compte » | La vue des comptes perdus ou en double (liste, rapprochement), et la fusion |
| 85 | `SectionPaiementFiche` dans le dossier | Le paiement mois par mois et élève par élève : à vérifier contre la maquette avant d'écrire |
