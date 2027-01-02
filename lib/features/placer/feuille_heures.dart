/// Les heures convenues avec la famille : des jours, une heure, une duree.
library;

import 'package:flutter/material.dart';

import '../../core/i18n/strings.g.dart';
import '../../core/i18n/villes_fuseau.dart';
import '../../core/placer/modele_placer.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/champ_heure.dart';
import '../../core/widgets/filter_pill.dart';
import '../parcours_offres/libelles_vitrine.dart' show majuscule;
import 'composants_placer.dart';
import 'phrases_placer.dart';

/// Ouvre la feuille ; rend les heures, ou `null` si la personne renonce.
Future<List<HeureCours>?> ouvrirHeures(
  BuildContext context, {
  required PersonnePlacer eleve,
  required String fuseau,
  List<HeureCours> depart = const <HeureCours>[],
}) => AppBottomSheet.ouvrir<List<HeureCours>>(
  context,
  titre: t.placer.heure.titre(prenom: eleve.prenom),
  constructeur: (BuildContext ctx) => FeuilleHeures(
    fuseau: fuseau,
    depart: depart,
    onFini: (List<HeureCours> h) => Navigator.of(ctx).pop(h),
  ),
);

/// La feuille des heures.
class FeuilleHeures extends StatefulWidget {
  const FeuilleHeures({
    required this.fuseau,
    required this.onFini,
    super.key,
    this.depart = const <HeureCours>[],
  });

  final String fuseau;
  final List<HeureCours> depart;
  final ValueChanged<List<HeureCours>> onFini;

  @override
  State<FeuilleHeures> createState() => _EtatHeures();
}

class _EtatHeures extends State<FeuilleHeures> {
  static const List<int> _durees = <int>[30, 45, 60, 90];

  late final Set<int> _jours = <int>{
    for (final HeureCours h in widget.depart) h.jour,
  };
  late int? _minutes = memeHeure(widget.depart)
      ? widget.depart.first.heure * 60 + widget.depart.first.minute
      : null;
  late int _duree = widget.depart.firstOrNull?.duree ?? 30;
  bool _tente = false;

  void _valider() {
    final int? m = _minutes;
    if (_jours.isEmpty || m == null) {
      setState(() => _tente = true);
      return;
    }
    widget.onFini(<HeureCours>[
      for (final int j in _jours.toList()..sort())
        HeureCours(j, m ~/ 60, m % 60, _duree),
    ]);
  }

  Widget _pilules(List<Widget> enfants) => Wrap(
    spacing: AppSpacing.sm,
    runSpacing: AppSpacing.sm,
    children: enfants,
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      PhrasePlacer(
        t.placer.heure.contexte(ville: villeDuFuseauLibelle(widget.fuseau)),
      ),
      Ecart.vXl,
      PhrasePlacer(t.placer.heure.jours, forte: true),
      Ecart.vSm,
      _pilules(<Widget>[
        for (int j = 1; j <= 7; j++)
          FilterPill(
            key: ValueKey<String>('placer-heures-jour-$j'),
            libelle: majuscule(t.disponibilites.joursLongs[j - 1]),
            retenue: _jours.contains(j),
            onPress: () => setState(
              () => _jours.contains(j) ? _jours.remove(j) : _jours.add(j),
            ),
          ),
      ]),
      Ecart.vXl,
      ChampHeure.minutes(
        key: const ValueKey<String>('placer-heures-heure'),
        libelle: t.placer.heure.quand,
        minutes: _minutes,
        erreurIllisible: t.horairesMinutes.invalide,
        libelleMinutes: (int m) =>
            '${'${m ~/ 60}'.padLeft(2, '0')}:${'${m % 60}'.padLeft(2, '0')}',
        onChangeMinutes: (int? m) => setState(() => _minutes = m),
      ),
      Ecart.vXl,
      PhrasePlacer(t.placer.heure.combien, forte: true),
      Ecart.vSm,
      _pilules(<Widget>[
        for (final int d in <int>{..._durees, _duree}.toList()..sort())
          FilterPill(
            key: ValueKey<String>('placer-heures-duree-$d'),
            libelle: dureeMinutes(d),
            retenue: _duree == d,
            onPress: () => setState(() => _duree = d),
          ),
      ]),
      if (_tente && (_jours.isEmpty || _minutes == null)) ...<Widget>[
        Ecart.vLg,
        Semantics(
          liveRegion: true,
          child: PhrasePlacer(
            t.placer.heure.incomplet,
            encre: AppPalette.of(context).inkAlert,
          ),
        ),
      ],
      Ecart.vXxl,
      ActionPrincipale(
        key: const ValueKey<String>('placer-heures-valider'),
        libelle: t.placer.heure.chercher,
        onPress: _valider,
      ),
    ],
  );
}
