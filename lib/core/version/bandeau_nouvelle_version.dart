import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../fraicheur/avis_flottant.dart';
import '../i18n/strings.g.dart';
import '../reseau/service_reseau.dart' show horsLigneProvider;
import '../router/routes.dart';
import '../video/garde_fermeture.dart';
import '../widgets/action_principale.dart';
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

/// L'adresse du cahier de transmission : `Routes.cahierPour`.
final RegExp _cahier = RegExp(
  '^${RegExp.escape(Routes.enseignantSeance)}/[^/]+/cahier/?\$',
);

/// Ce qui change quand une seance commence ou finit : l'adresse ([routeur],
/// le delegue du routeur), l'appel ([GardeFermeture.suivi]) et le cahier
/// ([GardeSaisie.suivi]).
Listenable ecouteSeance(Listenable routeur) => Listenable.merge(<Listenable>[
  routeur,
  GardeFermeture.suivi,
  GardeSaisie.suivi,
]);

/// L'avis « nouvelle version » (lot demarrage, 25/10/2026 ; PE-D9, directeur,
/// 19/11/2026 : la mise a jour se propose, elle ne s'impose plus).
///
/// Un `AvisFlottant` pose par-dessus l'ecran (`CoucheAvis`), jamais un
/// bandeau qui pousse la page : « Mettre a jour » recharge tout de suite,
/// « Plus tard » (ou la croix, ou le glissement vers le haut) le range. Rangé,
/// il ne revient pas ; la mise a jour se fait seule au prochain demarrage, ou
/// au retour au premier plan apres une vraie absence
/// ([absenceAvantMiseAJour]), jamais pendant une seance. Rien tant que la
/// version servie est celle du demarrage.
///
/// C6-CHARGEMENT (directeur, 03/12/2026) : « Mettre a jour » ne recharge plus
/// sec. Il pose l'ecran de mise a jour avec Praxis ([CoucheMiseAJour]), qui
/// recharge ensuite. Et l'avis ne se montre pas pendant une seance ([enSeance],
/// relu a chaque changement d'adresse par [ecoute]) : on ne propose pas de
/// recharger au milieu d'un appel. [enSeance] dit vrai dans la salle et
/// pendant tout appel en cours (`GardeFermeture.armee`, salle reduite
/// comprise) ; [ecoute] relit l'avis quand l'appel commence ou finit.
///
/// Hors ligne (revue finale du 04/12/2026, arbitrage du pilote) : rien ne se
/// lance. Recharger sans reseau servirait l'ancienne version ou la page hors
/// ligne du navigateur, et l'ouverture dirait « Mise a jour de l'application »
/// a tort. L'avis se cache tant que l'appareil est hors ligne ; une mise a
/// jour demandee (au retour apres une absence, ou par un toucher juste avant
/// la coupure) attend le retour du reseau, puis se lance.
class BandeauNouvelleVersion extends ConsumerStatefulWidget {
  /// Cree l'avis. [recharger] et [maintenant] se fixent dans les tests ;
  /// [enSeance] dit si la personne est dans la salle (aucune mise a jour
  /// automatique alors).
  const BandeauNouvelleVersion({
    super.key,
    this.recharger,
    this.enSeance = _jamais,
    this.ecoute,
    this.maintenant = DateTime.now,
  });

  /// Ce que fait la mise a jour ; nul (en production) : l'ecran de mise a
  /// jour avec Praxis, qui recharge la page ([miseAJourEnCoursProvider]).
  final VoidCallback? recharger;

  /// Ce qui change quand la personne change d'ecran (le routeur) : l'avis se
  /// relit alors, pour se cacher en seance.
  final Listenable? ecoute;

  /// Vrai quand recharger couperait une seance.
  final bool Function() enSeance;

  /// L'horloge, pour mesurer l'absence.
  final DateTime Function() maintenant;

  static bool _jamais() => false;

  /// La cle de « Mettre a jour ».
  static const Key cleMettre = ValueKey<String>('mise-a-jour-mettre');

  /// La cle de « Plus tard ».
  static const Key clePlusTard = ValueKey<String>('mise-a-jour-plus-tard');

  @override
  ConsumerState<BandeauNouvelleVersion> createState() =>
      _EtatBandeauNouvelleVersion();
}

class _EtatBandeauNouvelleVersion
    extends ConsumerState<BandeauNouvelleVersion> {
  late final AppLifecycleListener _cycle;

  /// L'instant ou l'application a quitte l'ecran, `null` si elle y est.
  DateTime? _cacheeDepuis;

  /// Vrai quand la personne a touche « Mettre a jour » hors ligne : la mise
  /// a jour se lance au retour du reseau. Seul ce toucher arme l'attente
  /// (seconde reprise du pilote, 04/12/2026).
  bool _attendReseau = false;

  @override
  void initState() {
    super.initState();
    _cycle = AppLifecycleListener(onHide: _cache, onShow: _revient);
    ref.listenManual<AsyncValue<bool>>(horsLigneProvider, (
      AsyncValue<bool>? _,
      AsyncValue<bool> reseau,
    ) {
      if (!_attendReseau || (reseau.value ?? false)) return;
      _attendReseau = false;
      _mettreAJour(touche: true);
    });
  }

  /// Tant que la reponse n'est pas connue, l'appareil est repute en ligne
  /// (`horsLigneProvider`).
  bool get _horsLigne => ref.read(horsLigneProvider).value ?? false;

  @override
  void dispose() {
    _cycle.dispose();
    super.dispose();
  }

  void _cache() => _cacheeDepuis ??= widget.maintenant();

  void _revient() {
    final DateTime? depuis = _cacheeDepuis;
    _cacheeDepuis = null;
    if (depuis == null || !mounted) return;
    if (miseAJourAuRetour(
      nouvelle: ref.read(nouvelleVersionProvider),
      remise: ref.read(miseAJourRemiseProvider),
      absence: widget.maintenant().difference(depuis),
      enSeance: widget.enSeance(),
    )) {
      _mettreAJour();
    }
  }

  void _mettreAJour({bool touche = false}) {
    // Seconde barriere : un appel commence entre l'affichage de l'avis et le
    // toucher, ou au retour au premier plan ; on ne recharge pas.
    if (!mounted || widget.enSeance()) return;
    // Hors ligne : rien ne se lance, ni ecran, ni marque, ni rechargement.
    // Apres un toucher sur « Mettre a jour », la mise a jour attend le
    // retour du reseau. Une mise a jour au retour au premier plan est
    // abandonnee : lancee plus tard, a un moment quelconque, elle pourrait
    // effacer une saisie ; l'avis revient de lui-meme avec le reseau.
    if (_horsLigne) {
      if (touche) _attendReseau = true;
      return;
    }
    final VoidCallback? recharger = widget.recharger;
    if (recharger != null) {
      recharger();
    } else {
      ref.read(miseAJourEnCoursProvider.notifier).lancer();
    }
  }

  @override
  Widget build(BuildContext context) {
    final Listenable? ecoute = widget.ecoute;
    if (ecoute == null) return _avis(context);
    return ListenableBuilder(
      listenable: ecoute,
      builder: (BuildContext context, Widget? _) => _avis(context),
    );
  }

  Widget _avis(BuildContext context) {
    final bool montrer =
        ref.watch(nouvelleVersionProvider) &&
        !ref.watch(miseAJourRemiseProvider) &&
        !ref.watch(miseAJourEnCoursProvider) &&
        !(ref.watch(horsLigneProvider).value ?? false) &&
        !widget.enSeance();
    final VoidCallback remettre = ref
        .read(miseAJourRemiseProvider.notifier)
        .remettre;
    return PassageAvis(
      child: !montrer
          ? null
          : AvisFlottant(
              key: const ValueKey<String>('avis-nouvelle-version'),
              message: t.miseAJour.prete,
              onFermer: remettre,
              actions: <Widget>[
                ActionPrincipale(
                  key: BandeauNouvelleVersion.cleMettre,
                  libelle: t.racine.miseAJour.mettre,
                  onPress: () => _mettreAJour(touche: true),
                  niveau: NiveauAction.secondaire,
                  pleineLargeur: false,
                  // Dans la pilule de l'avis : une petite pilule, pas un
                  // bouton de formulaire.
                  pilule: true,
                  compacte: true,
                ),
                ActionPrincipale(
                  key: BandeauNouvelleVersion.clePlusTard,
                  libelle: t.racine.miseAJour.plusTard,
                  onPress: remettre,
                  niveau: NiveauAction.tertiaire,
                  pleineLargeur: false,
                  pilule: true,
                  compacte: true,
                ),
              ],
            ),
    );
  }
}
