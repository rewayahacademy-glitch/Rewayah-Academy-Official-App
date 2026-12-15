// MISE-A-JOUR-SILENCIEUSE (15/12/2026) : le fichier garde son nom ; il ne
// porte plus de bandeau ni d'avis, seulement la mise a jour silencieuse et la
// regle « jamais pendant une seance ».
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../reseau/service_reseau.dart' show horsLigneProvider;
import '../router/routes.dart';
import '../video/garde_fermeture.dart';
import 'ecran_mise_a_jour.dart';
import 'garde_saisie.dart';
import 'nouvelle_version.dart';

/// Vrai quand recharger couperait une seance ou perdrait sa saisie : la
/// personne est dans la salle ([chemin] sous `/salle`), un appel est en cours
/// ailleurs (salle reduite : la garde de fermeture est armee,
/// [GardeFermeture.armee]), ou elle remplit le cahier de transmission d'une
/// seance : un cahier non envoye, base de la paie de l'enseignant, serait
/// perdu (revue du 04/12/2026). Le cahier arme [GardeSaisie] tant qu'il est
/// monte : ouvert par `GoRouter.push` depuis la Journee, son adresse n'est
/// pas celle de la configuration du routeur (revue finale du 04/12/2026).
/// Son adresse (`Routes.cahierPour`) compte aussi, quand on y arrive par
/// `go`, avant que la page soit montee.
bool seanceEnCours(String chemin) =>
    GardeFermeture.armee ||
    GardeSaisie.armee ||
    chemin.startsWith('/salle') ||
    _cahier.hasMatch(chemin);

/// Vrai quand un appel est en cours (salle ouverte ou reduite) ou qu'un
/// cahier est ouvert, quelle que soit l'adresse. Sert a l'ecran differe qui
/// echoue a se charger : lui n'est pas monte, son adresse ne retient rien.
bool seanceEnCoursAilleurs() => GardeFermeture.armee || GardeSaisie.armee;

/// L'adresse du cahier de transmission : `Routes.cahierPour`.
final RegExp _cahier = RegExp(
  '^${RegExp.escape(Routes.enseignantSeance)}/[^/]+/cahier/?\$',
);

/// Ce qui change quand une seance commence ou finit : l'adresse ([routeur],
/// le delegue du routeur), l'appel ([GardeFermeture.suivi]) et le cahier
/// ([GardeSaisie.suivi]).
Listenable ecouteSeance(Listenable? routeur) => Listenable.merge(<Listenable?>[
  routeur,
  GardeFermeture.suivi,
  GardeSaisie.suivi,
]);

/// La mise a jour silencieuse (MISE-A-JOUR-SILENCIEUSE, directeur,
/// 15/12/2026 : « arreter de forcer l'installation d'une mise a jour. C'est
/// une application de cours. […] l'application peut se mettre a jour
/// automatiquement, individuellement, en arriere-plan, lorsque celle-ci
/// n'est pas active ou bien a la reouverture » ; remplace PE-D9 du
/// 19/11/2026, « la mise a jour se propose »).
///
/// Ne dessine RIEN : plus d'avis « Une nouvelle version de l'application est
/// prete », plus de « Mettre a jour » ni de « Plus tard ». La nouvelle
/// version se charge :
/// - a la prochaine ouverture (le navigateur charge le code servi) ;
/// - au retour au premier plan apres une vraie absence
///   ([absenceAvantMiseAJour]) : l'ecran de mise a jour avec Praxis
///   ([CoucheMiseAJour]) se pose, puis la page se recharge a la meme adresse ;
/// - quand la personne le choisit, par « Mettre a jour maintenant » sur la
///   ligne « Version de l'application » du Compte (`LigneMiseAJour`).
///
/// Jamais pendant une seance ([enSeance] : salle, appel en cours, cahier),
/// jamais hors ligne : une mise a jour abandonnee se fera a la prochaine
/// ouverture ou au prochain retour apres une absence.
class MiseAJourSilencieuse extends ConsumerStatefulWidget {
  /// Pose [child] ; [recharger] et [maintenant] se fixent dans les tests.
  const MiseAJourSilencieuse({
    required this.child,
    super.key,
    this.recharger,
    this.enSeance = _jamais,
    this.maintenant = DateTime.now,
  });

  /// L'application.
  final Widget child;

  /// Ce que fait la mise a jour ; nul (en production) : l'ecran de mise a
  /// jour avec Praxis, qui recharge la page ([miseAJourEnCoursProvider]).
  final VoidCallback? recharger;

  /// Vrai quand recharger couperait une seance.
  final bool Function() enSeance;

  /// L'horloge, pour mesurer l'absence.
  final DateTime Function() maintenant;

  static bool _jamais() => false;

  @override
  ConsumerState<MiseAJourSilencieuse> createState() =>
      _EtatMiseAJourSilencieuse();
}

class _EtatMiseAJourSilencieuse extends ConsumerState<MiseAJourSilencieuse> {
  late final AppLifecycleListener _cycle;

  /// L'instant ou l'application a quitte l'ecran, `null` si elle y est.
  DateTime? _cacheeDepuis;

  @override
  void initState() {
    super.initState();
    _cycle = AppLifecycleListener(onHide: _cache, onShow: _revient);
  }

  @override
  void dispose() {
    _cycle.dispose();
    super.dispose();
  }

  void _cache() => _cacheeDepuis ??= widget.maintenant();

  bool get _horsLigne => ref.read(horsLigneProvider).value ?? false;

  Future<void> _revient() async {
    final DateTime? depuis = _cacheeDepuis;
    _cacheeDepuis = null;
    if (depuis == null || !mounted) return;
    final Duration absence = widget.maintenant().difference(depuis);
    if (absence < absenceAvantMiseAJour) return;
    // Au retour, la version servie est relue (la surveillance relit aussi au
    // premier plan : les deux lectures n'en font qu'une).
    bool nouvelle = ref.read(nouvelleVersionProvider);
    if (!nouvelle) {
      nouvelle =
          await ref.read(nouvelleVersionProvider.notifier).verifier() ?? false;
    }
    if (!mounted) return;
    if (miseAJourAuRetour(
      nouvelle: nouvelle,
      absence: absence,
      enSeance: widget.enSeance(),
      horsLigne: _horsLigne,
    )) {
      final VoidCallback? recharger = widget.recharger;
      if (recharger != null) {
        recharger();
      } else {
        ref.read(miseAJourEnCoursProvider.notifier).lancer();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // La surveillance tourne des l'ouverture, sans rien montrer.
    ref.watch(nouvelleVersionProvider);
    return widget.child;
  }
}
