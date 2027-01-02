/// « Je ne peux pas » : l'enseignant dit pourquoi, en un toucher.
library;

import 'package:flutter/material.dart';

import '../../core/i18n/strings.g.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/choice_card_group.dart';
import '../../core/widgets/zone_saisie.dart';
import 'composants_placer.dart';

/// La raison (`heure`, `charge`, `niveau`, `autre`) et un mot facultatif.
typedef ReponseRefus = ({String raison, String? mot});

/// Ouvre la feuille ; rend la reponse, ou `null` si la personne renonce.
Future<ReponseRefus?> ouvrirRefusEleve(BuildContext context) =>
    AppBottomSheet.ouvrir<ReponseRefus>(
      context,
      titre: t.placer.moi.pourquoi,
      constructeur: (BuildContext ctx) =>
          _FeuilleRefus(onFini: (ReponseRefus r) => Navigator.of(ctx).pop(r)),
    );

class _FeuilleRefus extends StatefulWidget {
  const _FeuilleRefus({required this.onFini});

  final ValueChanged<ReponseRefus> onFini;

  @override
  State<_FeuilleRefus> createState() => _EtatRefus();
}

class _EtatRefus extends State<_FeuilleRefus> {
  final TextEditingController _mot = TextEditingController();
  String? _raison;
  bool _tente = false;

  @override
  void dispose() {
    _mot.dispose();
    super.dispose();
  }

  bool get _complet =>
      _raison != null && (_raison != 'autre' || _mot.text.trim().isNotEmpty);

  void _envoyer() {
    if (!_complet) {
      setState(() => _tente = true);
      return;
    }
    final String mot = _mot.text.trim();
    widget.onFini((raison: _raison!, mot: mot.isEmpty ? null : mot));
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      ChoiceCardGroup(
        key: const ValueKey<String>('placer-raisons'),
        compacte: true,
        autoriserSaisieLibre: false,
        options: <OptionChoix>[
          for (final (String code, String mot) in <(String, String)>[
            ('heure', t.placer.moi.raison.heure),
            ('charge', t.placer.moi.raison.charge),
            ('niveau', t.placer.moi.raison.niveau),
            ('autre', t.placer.moi.raison.autre),
          ])
            OptionChoix(
              valeur: code,
              libelle: mot,
              cle: ValueKey<String>('placer-raison-$code'),
            ),
        ],
        onChange: (ReponseChoix r) =>
            setState(() => _raison = r.valeurs.firstOrNull),
      ),
      Ecart.vLg,
      ZoneSaisie(
        controleur: _mot,
        libelle: _raison == 'autre'
            ? t.placer.moi.mot
            : t.placer.moi.motFacultatif,
        libelleVisible: true,
        minLignes: 2,
        onChanged: (String _) => setState(() {}),
      ),
      if (_tente && !_complet) ...<Widget>[
        Ecart.vMd,
        Semantics(
          liveRegion: true,
          child: PhrasePlacer(
            t.placer.moi.motRequis,
            encre: AppPalette.of(context).inkAlert,
          ),
        ),
      ],
      Ecart.vXxl,
      ActionPrincipale(
        key: const ValueKey<String>('placer-refus-envoyer'),
        libelle: t.placer.moi.envoyer,
        onPress: _envoyer,
      ),
    ],
  );
}
