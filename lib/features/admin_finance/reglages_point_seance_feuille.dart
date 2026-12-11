// REGLAGES-PAIE point 2 (11/12/2026) : la feuille des reglages du point de fin de seance
// (POINT-DE-SEANCE, `point_seance.*`), sortie de reglages_paie.dart pour garder un seul
// bouton plein par fichier (verifier_revue, plein-multiple).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/capacites/port_reglages_paie.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/choix_nombre.dart';
import '../../core/widgets/setting_row.dart';

/// Ouvre la feuille des reglages du point ; vrai quand le serveur les a
/// confirmes.
Future<bool> ouvrirReglagesPointSeance(
  BuildContext context,
  ReglagesPointSeance reglages,
) async {
  final ProviderContainer portee = ProviderScope.containerOf(
    context,
    listen: false,
  );
  final bool? fait = await AppBottomSheet.ouvrir<bool>(
    context,
    titre: t.admin.finance.reglagesPaie.point.titre,
    constructeur: (BuildContext _) => UncontrolledProviderScope(
      container: portee,
      child: FeuillePointSeance(reglages: reglages),
    ),
  );
  return fait ?? false;
}

/// La feuille « Point de fin de seance » : deux nombres au pas a pas (jamais
/// au clavier) et un interrupteur, puis « Appliquer les reglages ».
class FeuillePointSeance extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuillePointSeance({required this.reglages, super.key});

  /// Les reglages lus.
  final ReglagesPointSeance reglages;

  /// La cle du delai.
  static const Key cleHeures = ValueKey<String>('point-seance-heures');

  /// La cle de « A suivi ».
  static const Key cleASuivi = ValueKey<String>('point-seance-a-suivi');

  /// La cle de l'interrupteur du cahier.
  static const Key cleCahier = ValueKey<String>('point-seance-cahier');

  /// La cle du bouton.
  static const Key cleConfirmer = ValueKey<String>('point-seance-confirmer');

  @override
  ConsumerState<FeuillePointSeance> createState() => _FeuillePointSeanceEtat();
}

class _FeuillePointSeanceEtat extends ConsumerState<FeuillePointSeance> {
  late int _heures = widget.reglages.modifiableHeures.clamp(
    ReglagesPointSeance.heuresMin,
    ReglagesPointSeance.heuresMax,
  );
  late int _aSuivi = widget.reglages.aSuiviParSemaine.clamp(
    0,
    ReglagesPointSeance.parSemaineMax,
  );
  late bool _cahier = widget.reglages.tientLieuDeCahier;
  String? _erreur;
  bool _envoi = false;
  Object? _reussite;

  Future<void> _appliquer() async {
    if (_envoi) return;
    final p = t.admin.finance.reglagesPaie.point;
    setState(() {
      _envoi = true;
      _erreur = null;
    });
    try {
      await ref
          .read(portReglagesPaieProvider)
          .fixerPointSeance(
            ReglagesPointSeance(
              modifiableHeures: _heures,
              aSuiviParSemaine: _aSuivi,
              tientLieuDeCahier: _cahier,
            ),
          );
      if (!mounted) return;
      // La reussite se voit, apres la confirmation du serveur (FLUIDITE §2).
      setState(() {
        _envoi = false;
        _reussite = Object();
      });
      await Future<void>.delayed(AppMouvement.reussiteMaintien);
      if (mounted) Navigator.of(context).pop(true);
    } on ReglagePaieRefuse catch (e) {
      if (mounted) {
        setState(() {
          _envoi = false;
          _erreur = switch (e.raison) {
            RefusReglagePaie.valeur => p.erreurValeur,
            RefusReglagePaie.droit => p.erreurDroit,
          };
        });
      }
    } on Object {
      if (mounted) {
        setState(() {
          _envoi = false;
          _erreur = p.erreurEnvoi;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = t.admin.finance.reglagesPaie.point;
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle attenue = palette.inkMuted.applyTo(
      textes.bodySmall ?? const TextStyle(),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(p.intro, style: textes.bodyMedium),
        Ecart.vLg,
        ChoixNombre(
          key: FeuillePointSeance.cleHeures,
          libelle: p.heures,
          valeur: _heures,
          min: ReglagesPointSeance.heuresMin,
          max: ReglagesPointSeance.heuresMax,
          affichage: (int v) => p.heuresValeur(n: v),
          libelleMoins: p.heuresMoins,
          libellePlus: p.heuresPlus,
          onChange: (int v) => setState(() => _heures = v),
        ),
        Ecart.vXs,
        Text(p.heuresDetail, style: attenue),
        Ecart.vLg,
        ChoixNombre(
          key: FeuillePointSeance.cleASuivi,
          libelle: p.aSuivi,
          valeur: _aSuivi,
          max: ReglagesPointSeance.parSemaineMax,
          affichage: (int v) => p.aSuiviValeur(n: v),
          libelleMoins: p.aSuiviMoins,
          libellePlus: p.aSuiviPlus,
          onChange: (int v) => setState(() => _aSuivi = v),
        ),
        Ecart.vXs,
        Text(p.aSuiviDetail, style: attenue),
        Ecart.vLg,
        SettingRow(
          title: p.cahier,
          description: p.cahierDetail,
          nue: true,
          controle: Switch.adaptive(
            key: FeuillePointSeance.cleCahier,
            value: _cahier,
            onChanged: (bool v) => setState(() => _cahier = v),
          ),
        ),
        if (_erreur case final String e) ...<Widget>[
          Ecart.vMd,
          Text(
            e,
            style: palette.inkAlert.applyTo(
              textes.bodyMedium ?? const TextStyle(),
            ),
          ),
        ],
        Ecart.vXl,
        ActionPrincipale(
          key: FeuillePointSeance.cleConfirmer,
          libelle: p.confirmer,
          libelleAttente: p.attente,
          enCours: _envoi,
          reussite: _reussite,
          onPress: _appliquer,
        ),
      ],
    );
  }
}
