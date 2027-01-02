/// La barre de la direction dans la salle : qui tient le cours, et les gestes
/// qu'elle peut faire sans en sortir (directeur, 01/01/2027). La meme verite et
/// les memes gestes que la carte « Cours en direct ».
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/cours_direct/cours_direct.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/session/session_controleur.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/menu_actions.dart';
import '../admin_groupes/bas_de_feuille.dart' show MessageAlerte;
import 'feuille_remplacer.dart';
import 'gestes_cours.dart';
import 'textes_cours.dart';

/// La direction a pris ([tient]) ou rendu la place de l'enseignant.
typedef PlaceChangee = void Function({required bool tient});

/// Pose la barre au-dessus de [child], dans la salle d'un cours.
class SalleDeLaDirection extends ConsumerWidget {
  /// Cree la couche.
  const SalleDeLaDirection({
    required this.seanceId,
    required this.visible,
    required this.onPlaceChangee,
    required this.child,
    this.sortis,
    super.key,
  });

  /// Les eleves sortis, a readmettre ; `null` : deja montres ailleurs.
  final Widget? sortis;

  /// La seance.
  final String seanceId;

  /// Vrai une fois dans la salle, pour la direction.
  final bool visible;

  /// La direction prend ou rend la place de l'enseignant : la salle se rouvre
  /// avec sa nouvelle place.
  final PlaceChangee onPlaceChangee;

  /// La salle.
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final CoursDirect? cours =
        visible &&
            ref.watch(portCoursDirectProvider) != null &&
            ref.watch(sessionProvider).observeEnDirection
        ? ref.watch(coursDeLaSalleProvider(seanceId)).value
        : null;
    // La salle garde sa place dans l'arbre, avec ou sans la barre : elle ne se
    // remonte jamais quand la barre arrive.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (cours != null)
          BarreDirection(
            cours: cours,
            onPlaceChangee: onPlaceChangee,
            sortis: sortis,
          ),
        Expanded(
          key: const ValueKey<String>('salle-sous-la-barre'),
          child: MediaQuery.removePadding(
            context: context,
            removeTop: cours != null,
            child: child,
          ),
        ),
      ],
    );
  }
}

/// La barre elle-meme.
class BarreDirection extends ConsumerStatefulWidget {
  /// Cree la barre.
  const BarreDirection({
    required this.cours,
    required this.onPlaceChangee,
    this.sortis,
    super.key,
  });

  /// Voir [SalleDeLaDirection.sortis].
  final Widget? sortis;

  /// Le cours de la salle.
  final CoursDirect cours;

  /// Voir [SalleDeLaDirection.onPlaceChangee].
  final PlaceChangee onPlaceChangee;

  @override
  ConsumerState<BarreDirection> createState() => _BarreDirectionEtat();
}

enum _Geste { donner, rendre, reporter }

class _BarreDirectionEtat extends ConsumerState<BarreDirection> {
  _Geste? _enCours;
  String? _message;

  CoursDirect get _cours => widget.cours;

  Future<void> _faire(
    _Geste geste,
    Future<String?> Function(VoidCallback fait) appel,
  ) async {
    if (_enCours != null) return;
    setState(() {
      _enCours = geste;
      _message = null;
    });
    bool change = false;
    final String? refus = await appel(() => change = true);
    if (!mounted) return;
    setState(() {
      _enCours = null;
      _message = refus;
    });
    if (change) widget.onPlaceChangee(tient: geste == _Geste.donner);
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final d = t.coursDirect;
    final CoursDirect c = _cours;
    final bool seul = c.commence && !c.present;
    final bool large = AppGabarit.de(context).estLarge;
    final Widget verite = Semantics(
      liveRegion: seul,
      child: TexteSansCoupure(
        <String>[veriteDuCours(c), if (c.peutReporter) d.trente].join(' '),
        key: const ValueKey<String>('barre-direction-verite'),
        style: textes.bodyMedium,
      ),
    );
    void remplacer() => ouvrirRemplacerEnseignant(
      context,
      classe: c.classe,
      seanceId: c.seanceId,
      classeId: c.classeId,
      titulaire: c.titulaire.nom,
      // Elle tenait le cours : elle redevient visiteuse.
      apres: c.parMoi ? () => widget.onPlaceChangee(tient: false) : null,
    );
    void donner() => unawaited(
      _faire(
        _Geste.donner,
        (VoidCallback fait) => donnerLeCours(ref, c, fait: fait),
      ),
    );
    void rendre() => unawaited(
      _faire(
        _Geste.rendre,
        (VoidCallback fait) => rendreLeCours(
          context,
          ref,
          c,
          // Un autre tenait le cours : sa place a elle ne change pas.
          fait: c.parMoi ? fait : null,
        ),
      ),
    );
    void reporter() => unawaited(
      _faire(
        _Geste.reporter,
        (VoidCallback _) => reporterLeCours(context, ref, c),
      ),
    );
    final bool peutDonner = c.peutDonner && !c.parMoi;
    final Widget? boutonDonner = peutDonner
        ? ActionPrincipale(
            key: const ValueKey<String>('barre-direction-donner'),
            libelle: d.donner,
            enCours: _enCours == _Geste.donner,
            pleineLargeur: false,
            onPress: donner,
          )
        : null;
    final Widget? boutonRemplacer = c.peutRemplacer
        ? ActionPrincipale(
            key: const ValueKey<String>('barre-direction-remplacer'),
            libelle: d.remplacer,
            niveau: NiveauAction.secondaire,
            pleineLargeur: false,
            onPress: remplacer,
          )
        : null;
    final Widget actions;
    if (large) {
      actions = Wrap(
        alignment: WrapAlignment.end,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: AppSpacing.md,
        runSpacing: AppSpacing.sm,
        children: <Widget>[
          if (c.peutReporter)
            LienFleche(
              key: const ValueKey<String>('barre-direction-reporter'),
              libelle: d.reporter,
              fleche: false,
              enCours: _enCours == _Geste.reporter,
              onPress: reporter,
            ),
          if (c.peutRendre)
            LienFleche(
              key: const ValueKey<String>('barre-direction-rendre'),
              libelle: d.rendre(nom: c.titulaire.nom),
              fleche: false,
              enCours: _enCours == _Geste.rendre,
              onPress: rendre,
            ),
          ?boutonRemplacer,
          ?boutonDonner,
        ],
      );
    } else {
      // Au telephone, la salle garde la place : un seul bouton, le geste du
      // moment, et les autres dans le menu.
      final List<EntreeAction> autres = <EntreeAction>[
        if (peutDonner && c.peutRemplacer)
          EntreeAction(libelle: d.remplacer, onChoix: remplacer),
        if (c.peutRendre)
          EntreeAction(
            libelle: d.rendre(nom: c.titulaire.nom),
            onChoix: rendre,
          ),
        if (c.peutReporter)
          EntreeAction(libelle: d.reporter, onChoix: reporter),
      ];
      actions = Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: <Widget>[
          Flexible(child: boutonDonner ?? boutonRemplacer ?? const SizedBox()),
          if (_enCours == _Geste.rendre || _enCours == _Geste.reporter)
            Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: SizedBox.square(
                dimension: AppSpacing.xl,
                child: AttenteVivante(
                  encre: textes.bodyMedium?.color,
                  taille: AppSpacing.xl,
                ),
              ),
            )
          else if (autres.isNotEmpty)
            MenuActions(
              key: const ValueKey<String>('barre-direction-autres'),
              points: true,
              libelle: d.autres(deClasse: deDevant(c.classe)),
              actions: autres,
            ),
        ],
      );
    }
    return Material(
      key: const ValueKey<String>('barre-direction'),
      color: palette.surfaceRaised.background,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsetsDirectional.symmetric(
            horizontal: AppGabarit.de(context).gouttiere,
            vertical: AppSpacing.sm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (large)
                Row(
                  children: <Widget>[
                    Expanded(child: verite),
                    Ecart.hLg,
                    Flexible(
                      child: Align(
                        alignment: AlignmentDirectional.centerEnd,
                        heightFactor: 1,
                        child: actions,
                      ),
                    ),
                  ],
                )
              else ...<Widget>[verite, Ecart.vSm, actions],
              ?widget.sortis,
              if (_message case final String message) ...<Widget>[
                Ecart.vSm,
                MessageAlerte(message),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
