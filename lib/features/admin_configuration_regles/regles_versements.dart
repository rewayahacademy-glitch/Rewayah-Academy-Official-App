// La section « Versements aux enseignants » de Configuration > Regles : chez
// quels prestataires un versement peut se preparer, et jusqu'a quel montant.
// Tout est eteint et sans plafond au depart ; la direction seule les change (le
// serveur le verifie).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/admin/config_edition.dart';
import '../../core/admin/service_configuration.dart';
import '../../core/capacites/port_versement_ordres.dart' show VoieVersement;
import '../../core/finance/format_montant.dart';
import '../../core/finance/montant.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/reseau/message_serveur.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/carte_lignes.dart';
import '../../core/widgets/champ_etiquete.dart';
import '../../core/widgets/setting_row.dart';
import '../admin_finance/paiements/paiements_page.dart'
    show mineurDepuisSaisie, saisieDepuisMontant;

/// Les bornes d'un plafond, en unite mineure (declencheur serveur
/// `app_config_versements`).
const ({int min, int max}) _bornes = (min: 100, max: 10000000);

/// La cle de l'interrupteur de [voie].
Key cleInterrupteurVersement(VoieVersement voie) =>
    ValueKey<String>('regles-versement-${voie.name}');

/// La section ; vide sur un serveur d'avant le lot.
List<Widget> sectionReglesVersements({
  required List<ValeurConfig> valeurs,
  required TextTheme textes,
  required VoidCallback onEcrit,
  required String Function(String message) erreurEcriture,
}) {
  final Map<String, Object?> v = <String, Object?>{
    for (final ValeurConfig c in valeurs) c.cle: c.valeur,
  };
  final Object? devise = v[cleDeviseReference];
  if (devise is! String || clesVersementsActifs.any((c) => v[c] == null)) {
    return const <Widget>[];
  }
  final r = t.admin.regles.versements;
  Montant? plafond(String cle) => switch (v[cle]) {
    final num mineur => Montant(mineur.toInt(), devise),
    _ => null,
  };
  Widget ligne(String cle, String titre, String detail) => _LignePlafond(
    key: ValueKey<String>('regles-$cle'),
    cle: cle,
    titre: titre,
    detail: detail,
    plafond: plafond(cle),
    devise: devise,
    erreurEcriture: erreurEcriture,
    onEcrit: onEcrit,
  );

  return <Widget>[
    Ecart.vXl,
    Text(
      r.section,
      key: const ValueKey<String>('regles-versements'),
      style: textes.titleMedium,
    ),
    Ecart.vSm,
    Text(r.intro, style: textes.bodyMedium),
    if (clesPlafondsVersement.any((c) => v[c] == null)) ...<Widget>[
      Ecart.vSm,
      Text(r.sansPlafond, style: textes.bodyMedium),
    ],
    Ecart.vMd,
    CarteLignes(
      lignes: <Widget>[
        ligne(clePlafondVersement, r.plafondUnitaire, r.plafondUnitaireDetail),
        ligne(clePlafondVersementsJour, r.plafondJour, r.plafondJourDetail),
        for (final VoieVersement voie in VoieVersement.values)
          ConfigLigneBooleenne(
            key: cleInterrupteurVersement(voie),
            titre: voie.nom,
            description: switch (voie) {
              VoieVersement.wise => r.wise,
              VoieVersement.pawapay => r.pawapay(prestataire: voie.nom),
              _ => r.virement(prestataire: voie.nom),
            },
            cle: 'versement.${voie.name}_actif',
            valeur: v['versement.${voie.name}_actif'] == true,
            erreurEcriture: erreurEcriture,
            onEcrit: onEcrit,
          ),
      ],
    ),
  ];
}

class _LignePlafond extends StatelessWidget {
  const _LignePlafond({
    required this.cle,
    required this.titre,
    required this.detail,
    required this.plafond,
    required this.devise,
    required this.erreurEcriture,
    required this.onEcrit,
    super.key,
  });

  final String cle;
  final String titre;
  final String detail;

  /// Nul : pas encore pose.
  final Montant? plafond;
  final String devise;
  final String Function(String message) erreurEcriture;
  final VoidCallback onEcrit;

  @override
  Widget build(BuildContext context) => SettingRow(
    title: titre,
    description: detail,
    icon: AppIcons.reglages,
    value: switch (plafond) {
      null => t.admin.regles.versements.aPoser,
      final Montant m => formaterMontant(m),
    },
    onPress: () => AppBottomSheet.ouvrir<void>(
      context,
      titre: titre,
      constructeur: (BuildContext _) => FeuillePlafondVersement(
        cle: cle,
        detail: detail,
        plafond: plafond,
        devise: devise,
        erreurEcriture: erreurEcriture,
        onEcrit: onEcrit,
      ),
    ),
  );
}

/// La feuille d'un plafond : un montant, saisi (il va de 1 a 100 000).
class FeuillePlafondVersement extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuillePlafondVersement({
    required this.cle,
    required this.detail,
    required this.plafond,
    required this.devise,
    required this.erreurEcriture,
    required this.onEcrit,
    super.key,
  });

  /// La cle `app_config`.
  final String cle;

  /// Ce que fait ce plafond.
  final String detail;

  /// La valeur en vigueur ; nulle s'il n'est pas pose.
  final Montant? plafond;

  /// La devise de reference.
  final String devise;

  /// La phrase d'un refus du serveur.
  final String Function(String message) erreurEcriture;

  /// Appele apres l'ecriture.
  final VoidCallback onEcrit;

  /// La cle du champ.
  static const Key cleMontant = ValueKey<String>('plafond-versement-montant');

  /// La cle du bouton.
  static const Key cleEnvoyer = ValueKey<String>('plafond-versement-envoyer');

  @override
  ConsumerState<FeuillePlafondVersement> createState() =>
      _FeuillePlafondVersementEtat();
}

class _FeuillePlafondVersementEtat
    extends ConsumerState<FeuillePlafondVersement> {
  late final TextEditingController _montant = TextEditingController(
    text: switch (widget.plafond) {
      null => '',
      final Montant m => saisieDepuisMontant(m),
    },
  );
  bool _envoi = false;
  String? _erreurMontant;
  String? _erreurEnvoi;

  @override
  void dispose() {
    _montant.dispose();
    super.dispose();
  }

  String _dire(int mineur) => formaterMontant(Montant(mineur, widget.devise));

  Future<void> _envoyer() async {
    if (_envoi) return;
    final int? mineur = mineurDepuisSaisie(_montant.text, widget.devise);
    if (mineur == null || mineur < _bornes.min || mineur > _bornes.max) {
      setState(
        () => _erreurMontant = t.admin.regles.paie.refusPlafond(
          min: _dire(_bornes.min),
          max: _dire(_bornes.max),
        ),
      );
      return;
    }
    setState(() {
      _envoi = true;
      _erreurMontant = null;
      _erreurEnvoi = null;
    });
    try {
      await ref.read(serviceConfigurationProvider).ecrire(widget.cle, mineur);
      widget.onEcrit();
      if (mounted) Navigator.of(context).pop();
    } on Object catch (e) {
      if (mounted) {
        setState(() => _erreurEnvoi = widget.erreurEcriture(messageServeur(e)));
      }
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(widget.detail, style: textes.bodyMedium),
        Ecart.vLg,
        ChampEtiquete(
          cleChamp: FeuillePlafondVersement.cleMontant,
          libelle: t.admin.finance.autres.montant(devise: widget.devise),
          controller: _montant,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          obligatoire: true,
          aide: t.admin.regles.paie.bornesPlafond(
            min: _dire(_bornes.min),
            max: _dire(_bornes.max),
          ),
          erreur: _erreurMontant,
          lectureSeule: _envoi,
          onChanged: (String _) {
            if (_erreurMontant != null) setState(() => _erreurMontant = null);
          },
        ),
        if (_erreurEnvoi case final String e) ...<Widget>[
          Ecart.vMd,
          Semantics(
            liveRegion: true,
            child: Text(
              e,
              style: AppPalette.of(context).inkAlert
                  .applyTo(textes.bodyMedium ?? const TextStyle()),
            ),
          ),
        ],
        Ecart.vXl,
        ActionPrincipale(
          key: FeuillePlafondVersement.cleEnvoyer,
          libelle: t.admin.regles.envoyer,
          enCours: _envoi,
          onPress: _envoyer,
        ),
      ],
    );
  }
}
