/// OFFRES-ADM-1 : la feuille « Creer la classe » d'un regroupement de
/// demandes, puis la proposition d'enseignant, puis la fin.
///
/// Trois etapes dans une seule feuille, dans l'ordre de la decision du
/// directeur (§3) :
///
/// 1. **Creer** : le resume du regroupement (« 12 demandes → 2 classes
///    possibles »), le genre de la classe (les cartes de CLASSE-FORM-1), le
///    nom deduit et son numero parmi les classes paralleles (R16). Le bouton
///    « Creer la classe » est la confirmation de l'administration ; il ne se
///    grise jamais. Un regroupement qui n'a pas atteint le quota n'a pas de
///    bouton (le serveur refuse la creation, ECHELLE-CORR-ECRANS-1) : la
///    phrase dit ce qui manque ;
/// 2. **Enseignant** : la classe est creee et ses eleves integres ; la
///    feuille dit que les familles sont prevenues que leur classe est
///    validee (decision §4). Le premier choix est preselectionne, avec sa
///    raison (genre compatible, creneaux libres aux memes jours et a la meme
///    heure, compares sans conversion de fuseau, charge), et
///    l'administration le confirme ou en choisit un autre ;
/// 3. **Fin** : « Les familles ont ete prevenues. » (enseignant affecte) ;
///    si un autre membre de la direction a confirme avant, une seule phrase
///    le dit.
///
/// Double appui : un seul envoi (drapeau d'envoi, et la meme `cleEnvoi` pour
/// toute la feuille, que le serveur rend idempotente). La cle est un UUID v4
/// tire a l'ouverture de la feuille ([nouvelleCleEnvoi]) : le parametre
/// serveur `p_cle_idempotence` est de type `uuid`. Creation concurrente
/// par deux membres de la direction : le serveur rend [CreationDejaFaite], la
/// feuille le dit et ne cree rien.
///
/// Refus du serveur a la confirmation (C11BIS-AFFECTATION, 21/10/2026) :
/// chevauchement, disponibilites, plafond, genre, piece d'identite ou
/// langue. Le serveur a repondu : une phrase par motif
/// ([libelleRefusAffectation]), jamais son texte SQL, et jamais « la reponse
/// n'est pas arrivee ». Une erreur sans verdict (reponse perdue, passerelle,
/// delai, interblocage : l'adaptateur la laisse passer) reste « non
/// confirme, pressez de nouveau » ; rejouer le meme enseignant rend
/// `affecte` sans rien reecrire, et la feuille dit que les familles sont
/// prevenues.
library;

import 'package:uuid/uuid.dart';

import '../../core/offres/port_regroupements_admin.dart';
import 'regroupements_libelles.dart';

/// Une cle d'envoi neuve : un UUID v4 (le parametre serveur
/// `p_cle_idempotence` est de type `uuid`, une autre forme y leve 22P02).
String nouvelleCleEnvoi() => const Uuid().v4();
