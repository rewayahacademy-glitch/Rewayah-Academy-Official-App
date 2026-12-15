/// MFA-DIRECTION (garde-cap G12, pilote, 03/11/2026) : Compte > Securite de
/// la direction (`/compte/securite`).
///
/// MFA-ADMIN (directeur, 15/12/2026) : la direction passe desormais la
/// seconde etape A CHAQUE CONNEXION, sur la page du controleur
/// (`MfaControleurPage`, capacite `mfaRequise`), qui enrole le premier facteur.
/// Cette page ne sert plus qu'a voir que la double verification est activee ;
/// son enrolement reste pour un compte qui y arriverait sans facteur. Le code
/// des gestes sensibles ([demanderDoubleVerification]) est alors deja donne :
/// le jeton est en `aal2`.
///
/// MFA-APPAREIL (directeur, 15/12/2026) : sous la carte « activee », ce que
/// cet appareil retient (« Cet appareil est memorise jusqu'au … ») et le geste
/// « Oublier cet appareil », qui revoque la session rangee et efface la
/// memoire.
///
/// Le niveau `aal2` est pose par le serveur d'authentification ; rien ici ne
/// l'accorde. Etats : chargement, activee, a activer (enrolement), erreur,
/// hors ligne.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/dates_appareil.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/skeleton.dart';
import '../mfa_controleur/flux_mfa.dart';
import '../mfa_controleur/port_appareil.dart';
import '../mfa_controleur/port_mfa.dart';

/// La situation du second facteur du compte, relue a chaque ouverture.
final situationMfaProvider = FutureProvider.autoDispose<SituationMfa>(
  (Ref ref) => ref.watch(portMfaProvider).situation(),
  retry: (int _, Object _) => null,
);

/// La fin de la memoire de cet appareil pour le compte connecte (nulle : pas
/// memorise), relue a chaque ouverture et apres « Oublier ».
final appareilMemoriseProvider = FutureProvider.autoDispose<DateTime?>(
  (Ref ref) => ref.watch(portAppareilProvider).jusquau(),
  retry: (int _, Object _) => null,
);

/// La page Securite de la direction.
class DoubleVerificationPage extends ConsumerStatefulWidget {
  /// Cree la page.
  const DoubleVerificationPage({super.key});

  /// La carte « La double verification est activee ».
  static const Key activeeKey = ValueKey<String>('double-verification-activee');

  /// La phrase sur cet appareil (memorise ou non).
  static const Key appareilKey = ValueKey<String>('securite-appareil');

  /// Le bouton « Oublier cet appareil ».
  static const Key oublierKey = ValueKey<String>('securite-oublier-appareil');

  @override
  ConsumerState<DoubleVerificationPage> createState() =>
      _DoubleVerificationPageState();
}

class _DoubleVerificationPageState
    extends ConsumerState<DoubleVerificationPage> {
  /// Le premier code vient d'etre accepte, dans cette page.
  bool _activeeIci = false;

  @override
  Widget build(BuildContext context) {
    final d = t.compte.doubleVerification;
    return PageShell(
      titre: d.titre,
      sousTitre: d.sousTitre,
      onRetour: () => GoRouter.of(context).go(Routes.compte),
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppPage.largeurReglages),
          child: _activeeIci
              ? const _ActiveeEtAppareil()
              : BlocAsynchrone<SituationMfa>(
                  valeur: ref.watch(situationMfaProvider),
                  squelette: const Skeleton.liste(lignes: 2),
                  onReessayer: () => ref.invalidate(situationMfaProvider),
                  erreurVersEtat: (Object e, VoidCallback? reessayer) =>
                      EtatSysteme(
                        nature: e is MfaHorsLigne
                            ? NatureEtat.horsLigne
                            : NatureEtat.echecServeur,
                        onAction: reessayer,
                      ),
                  construire: (SituationMfa s) => switch (s) {
                    MfaAVerifier() => const _ActiveeEtAppareil(),
                    MfaAEnroler() => FluxMfa(
                      titreEnrolement: d.titreEnrolement,
                      introEnrolement: d.introEnrolement,
                      videPhrase: d.videPhrase,
                      onReussi: () {
                        if (mounted) setState(() => _activeeIci = true);
                      },
                    ),
                  },
                ),
        ),
      ),
    );
  }
}

class _Activee extends StatelessWidget {
  const _Activee();

  @override
  Widget build(BuildContext context) {
    final d = t.compte.doubleVerification;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    return Semantics(
      liveRegion: true,
      child: AppCard(
        key: DoubleVerificationPage.activeeKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(d.activeeTitre, style: textes.titleMedium),
            Ecart.vSm,
            Text(
              d.activeePhrase,
              style: palette.inkStrong.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// La carte « activee », puis celle de cet appareil.
class _ActiveeEtAppareil extends StatelessWidget {
  const _ActiveeEtAppareil();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[_Activee(), Ecart.vLg, _Appareil()],
  );
}

/// Ce que cet appareil retient, dit tel quel, et « Oublier cet appareil ».
///
/// Etats : chargement (squelette), memorise (date et bouton), non memorise
/// (phrase seule), erreur de lecture (phrase et « Reessayer »), hors ligne
/// pendant « Oublier » (phrase sous le bouton, la memoire est gardee).
class _Appareil extends ConsumerStatefulWidget {
  const _Appareil();

  @override
  ConsumerState<_Appareil> createState() => _AppareilState();
}

class _AppareilState extends ConsumerState<_Appareil> {
  bool _enCours = false;
  String? _echec;

  Future<void> _oublier() async {
    if (_enCours) return;
    setState(() {
      _enCours = true;
      _echec = null;
    });
    try {
      await ref.read(portAppareilProvider).oublier();
      if (mounted) ref.invalidate(appareilMemoriseProvider);
    } on AppareilHorsLigne {
      if (mounted) {
        setState(
          () => _echec = EtatSysteme.textesPar(NatureEtat.horsLigne).phrase,
        );
      }
    } on Object {
      if (mounted) {
        setState(
          () => _echec = EtatSysteme.textesPar(NatureEtat.echecServeur).phrase,
        );
      }
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = t.compte.doubleVerification.appareil;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final TextStyle phrase = palette.inkStrong.applyTo(
      textes.bodyMedium ?? const TextStyle(),
    );
    final AsyncValue<DateTime?> valeur = ref.watch(appareilMemoriseProvider);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(a.titre, style: textes.titleMedium),
          Ecart.vSm,
          switch (valeur) {
            AsyncData<DateTime?>(value: final DateTime? fin) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  fin == null
                      ? a.nonMemorise
                      : a.memorise(date: dateHeureDuGeste(fin)),
                  key: DoubleVerificationPage.appareilKey,
                  style: phrase,
                ),
                if (fin != null) ...<Widget>[
                  Ecart.vLg,
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: ActionPrincipale(
                      key: DoubleVerificationPage.oublierKey,
                      libelle: a.oublier,
                      onPress: _oublier,
                      enCours: _enCours,
                      niveau: NiveauAction.secondaire,
                      pleineLargeur: false,
                    ),
                  ),
                  if (_echec case final String echec) ...<Widget>[
                    Ecart.vMd,
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        echec,
                        style: textes.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  ],
                ],
              ],
            ),
            AsyncError<DateTime?>() => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(a.illisible, style: phrase),
                Ecart.vMd,
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: ActionPrincipale(
                    libelle: t.commun.reessayer,
                    onPress: () => ref.invalidate(appareilMemoriseProvider),
                    niveau: NiveauAction.tertiaire,
                    pleineLargeur: false,
                  ),
                ),
              ],
            ),
            _ => const Skeleton.texte(lignes: 1),
          },
        ],
      ),
    );
  }
}
