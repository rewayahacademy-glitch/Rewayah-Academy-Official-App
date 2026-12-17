// V1-EQUIPE-INVITER-EXISTANT : la porte vers le bureau de la direction pour une
// personne qui garde son role (enseignant, comptable) et porte, depuis son
// acceptation, des capacites d'equipe accordees par le serveur.
//
// **Une capacite, jamais un role** : le routeur lit `mes_capacites()`
// (`capacitesDirectionProvider`) ; une personne sans capacite n'entre pas, comme
// avant. La barriere reste le serveur : chaque fonction exige sa capacite. Ici
// seulement une commodite : quelles pages de `/admin/*` s'ouvrent, quelle est la
// premiere, et ou renvoyer une page que les capacites ne couvrent pas.
//
// Les pages ouvertes sont celles de la gestion des eleves, rubrique par
// rubrique : Inscriptions (`inscriptions.voir`), Eleves et familles
// (`eleves.voir`), Classes (`classes.voir`), Equipe (`equipe.voir`) ; les
// signalements de contact demandent en plus leur propre capacite. Rien d'autre :
// ni l'Accueil de la direction, ni Finance, Configuration, Securite, Operations.
// Le super administrateur et les associes ne passent pas par ici.
//
// EQUIPE-UNE-ENTREE (30/11/2026) : une mission active (le seul droit sur les
// candidatures des enseignants, `missionCandidatures` de `mes_capacites`) ouvre
// les Candidatures, la liste et le dossier, et rien de plus : ni les creneaux
// d'entretien, ni le travail de Praxis. Chaque lecture des candidatures garde sa
// barriere serveur (la mission, son cote, son perimetre).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/enums.dart' show AppRole;
import '../i18n/strings.g.dart';
import '../icons/app_icons.dart';
import '../router/routes.dart';
import '../router/routes_gestion_eleves.dart';
import '../session/session_controleur.dart';
import '../session/session_state.dart';
import 'capacites_direction.dart';

/// Le parametre ajoute a l'adresse quand une page est renvoyee faute de
/// capacite : la coque de la direction dit alors une phrase.
const String parametreBureauRestreint = 'restreint';

/// Les capacites d'une personne qui garde son role d'enseignant ou de comptable,
/// ou `null` tant qu'elles ne sont pas lues (ou si elles ne se lisent pas, ou si
/// le role n'est pas concerne). Sans capacite ni mission : aucune porte.
final Provider<CapacitesDirection?> capacitesBureauProvider =
    Provider<CapacitesDirection?>((Ref ref) {
      final AppRole? role = ref.watch(
        sessionProvider.select((SessionState s) => s.role),
      );
      final bool actif = ref.watch(
        sessionProvider.select((SessionState s) => s.porte == PorteAcces.actif),
      );
      if (!actif || (role != AppRole.teacher && role != AppRole.accountant)) {
        return null;
      }
      return ref.watch(capacitesDirectionProvider).value;
    });

/// Vrai tant que les capacites d'un enseignant ou d'un comptable se lisent : le
/// routeur ne decide rien sur `/admin/*` pendant ce temps (on ne refuse pas ce
/// qu'on n'a pas lu ; le serveur garde la barriere).
final Provider<bool> capacitesBureauEnLectureProvider = Provider<bool>((
  Ref ref,
) {
  final AppRole? role = ref.watch(
    sessionProvider.select((SessionState s) => s.role),
  );
  final bool actif = ref.watch(
    sessionProvider.select((SessionState s) => s.porte == PorteAcces.actif),
  );
  if (!actif || (role != AppRole.teacher && role != AppRole.accountant)) {
    return false;
  }
  return ref.watch(capacitesDirectionProvider).isLoading &&
      !ref.watch(capacitesDirectionProvider).hasValue;
});

/// H5-H6 (17/12/2026, STU-1) : vrai quand les lectures que le serveur reserve a
/// la direction elle-meme (garde `app_role() = 'admin'`) peuvent etre demandees
/// pour la personne connectee : la photo et la piece d'identite d'un candidat,
/// les attentes du recrutement, le travail de Praxis, les alertes, les compteurs
/// de la barre. Faux pour un collaborateur du bureau (un enseignant ou un
/// comptable qui porte une mission ou des capacites, un associe) : ces demandes
/// finissaient en refus (403) relances, et la page disait qu'une information ne
/// se chargeait pas (journal de l'API, 14/12/2026). Le serveur reste la
/// barriere ; ceci n'evite qu'une demande perdue d'avance. Session illisible
/// (tests, demonstration) : vrai, rien ne change.
final Provider<bool> lecturesDirectionProvider = Provider<bool>((Ref ref) {
  try {
    final AppRole? role = ref.watch(
      sessionProvider.select((SessionState s) => s.role),
    );
    return role != AppRole.teacher &&
        role != AppRole.accountant &&
        role != AppRole.associe;
  } on Object {
    return true;
  }
});

bool _sous(String chemin, String base) =>
    chemin == base || chemin.startsWith('$base/');

/// Le chemin sans requete ni ancre.
String _sansRequete(String chemin) {
  final int i = chemin.indexOf(RegExp('[?#]'));
  return i == -1 ? chemin : chemin.substring(0, i);
}

/// Vrai si [chemin] est la liste des candidatures ou un dossier, ce qu'ouvre une
/// mission (jamais les creneaux d'entretien ni le travail de Praxis).
bool _pageCandidatures(String c) =>
    _sous(c, Routes.adminPersonnesCandidatures) &&
    !_sous(c, Routes.adminPersonnesCreneauxEntretien) &&
    !_sous(c, Routes.adminPersonnesTravailPraxis);

/// Vrai si [capacites] ouvre la page [chemin] de `/admin/*`.
bool pageBureauPermise(CapacitesDirection capacites, String chemin) {
  final String c = _sansRequete(chemin);
  if (_pageCandidatures(c)) {
    return capacites.missionCandidatures;
  }
  if (_sous(c, RoutesGestionEleves.contactsMasques)) {
    return capacites.a(CapaciteDirection.equipeVoir) &&
        capacites.a(CapaciteDirection.messagesSignalementsContact);
  }
  if (_sous(c, RoutesGestionEleves.inscriptions)) {
    return capacites.a(CapaciteDirection.inscriptionsVoir);
  }
  if (_sous(c, RoutesGestionEleves.eleves) ||
      _sous(c, RoutesGestionEleves.familles)) {
    return capacites.a(CapaciteDirection.elevesVoir);
  }
  if (_sous(c, Routes.adminOperationsGroupes) ||
      _sous(c, Routes.adminOperationsDemandesCreneaux) ||
      _sous(c, Routes.adminOperationsPlanning)) {
    return capacites.a(CapaciteDirection.classesVoir);
  }
  if (_sous(c, RoutesGestionEleves.equipe)) {
    return capacites.a(CapaciteDirection.equipeVoir);
  }
  return false;
}

/// La premiere page que [capacites] ouvre, ou `null` quand aucune ne s'ouvre :
/// alors la porte vers le bureau n'est pas proposee.
String? premierePageBureau(CapacitesDirection capacites) {
  if (capacites.a(CapaciteDirection.inscriptionsVoir)) {
    return RoutesGestionEleves.inscriptions;
  }
  if (capacites.a(CapaciteDirection.elevesVoir)) {
    return RoutesGestionEleves.eleves;
  }
  if (capacites.a(CapaciteDirection.classesVoir)) {
    return Routes.adminOperationsGroupes;
  }
  if (capacites.a(CapaciteDirection.equipeVoir)) {
    return RoutesGestionEleves.equipe;
  }
  if (capacites.missionCandidatures) {
    return Routes.adminPersonnesCandidatures;
  }
  return null;
}

/// La redirection d'une page de `/admin/*` pour une personne qui porte des
/// capacites sans etre la direction : `null` quand la page s'ouvre, sinon la
/// premiere page permise (avec [parametreBureauRestreint] sauf pour `/admin`
/// seul, la porte, qui n'a rien a dire), ou `null`-equivalent `racine` quand
/// aucune page ne s'ouvre.
String? redirectionBureau(
  CapacitesDirection capacites,
  String chemin, {
  required String racine,
}) {
  if (pageBureauPermise(capacites, chemin)) return null;
  // La rubrique Equipe de la barre pointe vers l'ancienne page « Personnes » :
  // pour cette personne, elle ouvre la page Equipe de la direction.
  if (_sansRequete(chemin) == Routes.adminPersonnes &&
      capacites.a(CapaciteDirection.equipeVoir)) {
    return RoutesGestionEleves.equipe;
  }
  // Sans `equipe.voir`, la rubrique Equipe d'un porteur de mission mene a ce
  // qu'elle lui ouvre, les Candidatures, sans phrase de refus.
  if ((_sansRequete(chemin) == Routes.adminPersonnes ||
          _sansRequete(chemin) == RoutesGestionEleves.equipe) &&
      capacites.missionCandidatures) {
    return Routes.adminPersonnesCandidatures;
  }
  final String? premiere = premierePageBureau(capacites);
  if (premiere == null) return racine;
  final bool porte = _sansRequete(chemin) == Routes.admin;
  return porte
      ? premiere
      : Uri(
          path: premiere,
          queryParameters: <String, String>{parametreBureauRestreint: '1'},
        ).toString();
}

/// Une entree du menu du compte qui mene a l'autre espace de la meme personne.
typedef EntreeEspace = ({String libelle, AppIcon icone, String chemin});

/// « Bureau de la direction », dans l'espace de l'enseignant ou du comptable :
/// seulement si une capacite ouvre au moins une page (sinon l'entree mene
/// nulle part, elle n'est pas rendue).
EntreeEspace? entreeBureauDeLaDirection(CapacitesDirection? capacites) {
  if (capacites == null || !capacites.ouvreLeBureau) return null;
  if (premierePageBureau(capacites) == null) return null;
  return (
    libelle: t.compte.espaceBureau,
    icone: AppIcons.direction,
    chemin: Routes.admin,
  );
}

/// « Mon espace enseignant » ou « Mon espace comptable », dans le bureau de la
/// direction : le retour de la personne qui garde son role.
EntreeEspace? entreeMonEspace(AppRole? role) => switch (role) {
  AppRole.teacher => (
    libelle: t.compte.monEspaceEnseignant,
    icone: AppIcons.journee,
    chemin: Routes.enseignantJournee,
  ),
  AppRole.accountant => (
    libelle: t.compte.monEspaceComptable,
    icone: AppIcons.dossiers,
    chemin: Routes.comptable,
  ),
  _ => null,
};
