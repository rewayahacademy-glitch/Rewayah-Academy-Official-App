// La feuille « Ecrire un e-mail » de la page Famille (C9 : le titre et le
// bouton disent « e-mail »). Un UUID par envoi, cree a l'ouverture et rejoue
// tel quel apres une reponse non confirmee ; une phrase par refus du serveur.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/gestion_eleves/port_contact_famille.dart';
import '../../core/gestion_eleves/reponse_geste.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/champ_etiquete.dart';

/// Ouvre la feuille ; rend vrai si l'e-mail a ete mis en file.
Future<bool?> ouvrirFeuilleEcrireFamille(
  BuildContext context, {
  required String foyer,
}) => AppBottomSheet.ouvrir<bool>(
  context,
  titre: t.ge.familles.ecrire.titre,
  constructeur: (BuildContext _) => FeuilleEcrireFamille(foyer: foyer),
);

/// Le corps de la feuille.
class FeuilleEcrireFamille extends ConsumerStatefulWidget {
  /// Cree la feuille pour le foyer [foyer].
  const FeuilleEcrireFamille({required this.foyer, super.key});

  /// Le foyer destinataire.
  final String foyer;

  /// La cle du champ du sujet.
  static const Key cleSujet = ValueKey<String>('ecrire-famille-sujet');

  /// La cle du champ du message.
  static const Key cleMessage = ValueKey<String>('ecrire-famille-message');

  /// La cle du bouton d'envoi.
  static const Key cleEnvoyer = ValueKey<String>('ecrire-famille-envoyer');

  @override
  ConsumerState<FeuilleEcrireFamille> createState() =>
      _FeuilleEcrireFamilleState();
}

class _FeuilleEcrireFamilleState extends ConsumerState<FeuilleEcrireFamille> {
  final TextEditingController _sujet = TextEditingController();
  final TextEditingController _message = TextEditingController();
  final String _cle = const Uuid().v4();
  bool _enCours = false;
  String? _erreur;

  @override
  void dispose() {
    _sujet.dispose();
    _message.dispose();
    super.dispose();
  }

  bool get _pret =>
      _sujet.text.trim().isNotEmpty && _message.text.trim().isNotEmpty;

  Future<void> _envoyer() async {
    if (_enCours) return;
    if (!_pret) {
      setState(() => _erreur = t.ge.familles.ecrire.champsRequis);
      return;
    }
    setState(() {
      _enCours = true;
      _erreur = null;
    });
    try {
      await ref
          .read(portContactFamilleProvider)
          .ecrire(
            widget.foyer,
            sujet: _sujet.text.trim(),
            message: _message.text.trim(),
            cle: _cle,
          );
      if (mounted) Navigator.of(context).pop(true);
    } on GesteRefuse catch (e) {
      _echec(phraseDuCode(t, e.code, e.params));
    } on CapaciteManquante {
      _echec(t.ge.familles.ecrire.sansDroit);
    } on Object {
      // Ni envoye ni refuse : « non confirme », jamais « non envoye » (D5).
      _echec(t.ge.familles.ecrire.nonConfirme);
    }
  }

  void _echec(String phrase) {
    if (!mounted) return;
    setState(() {
      _enCours = false;
      _erreur = phrase;
    });
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(t.ge.familles.ecrire.contexte, style: textes.bodyMedium),
        Ecart.vMd,
        ChampEtiquete(
          cleChamp: FeuilleEcrireFamille.cleSujet,
          libelle: t.ge.familles.ecrire.sujet,
          controller: _sujet,
          obligatoire: true,
          onChanged: (_) => setState(() {}),
        ),
        Ecart.vMd,
        ChampEtiquete(
          cleChamp: FeuilleEcrireFamille.cleMessage,
          libelle: t.ge.familles.ecrire.message,
          controller: _message,
          maxLines: 6,
          obligatoire: true,
          onChanged: (_) => setState(() {}),
        ),
        if (_erreur != null) ...<Widget>[
          Ecart.vMd,
          Text(
            _erreur!,
            style: AppPalette.of(context).inkAlert.applyTo(textes.bodyMedium!),
          ),
        ],
        Ecart.vLg,
        ActionPrincipale(
          key: FeuilleEcrireFamille.cleEnvoyer,
          libelle: t.ge.familles.ecrire.envoyer,
          enCours: _enCours,
          onPress: _envoyer,
        ),
      ],
    );
  }
}
