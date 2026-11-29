// V1-E-ELEVES-FAMILLES-B : « Écrire un e-mail » a la famille, depuis le
// dossier de l'eleve (DECISIONS C9 : le formulaire dit « e-mail », pas
// « message » ni « contacter »). Le geste existant `contacter_admission`
// envoie un e-mail libre a l'adresse de la demande ; rien d'autre ne change.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/gestion_eleves/capacites_direction.dart';
import '../../../core/gestion_eleves/ecrire_famille.dart';
import '../../../core/gestion_eleves/modeles_eleves_familles.dart';
import '../../../core/gestion_eleves/reponse_geste.dart';
import '../../../core/i18n/isolat_bidi.dart' show isolerSens;
import '../../../core/i18n/strings.g.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/action_principale.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../core/widgets/champ_etiquete.dart';
import '../../../core/widgets/lien_fleche.dart';
import 'feuille_confirmation.dart' show messageDeRefus;
import 'fournisseurs_dossier.dart';

/// Le lien « Écrire un e-mail » ; rien sans la capacite de voir les contacts
/// ni sans demande d'admission rattachee a la famille.
class LienEcrireEmail extends ConsumerWidget {
  /// Cree le lien.
  const LienEcrireEmail({
    required this.foyerId,
    required this.nomFamille,
    super.key,
  });

  /// Le foyer.
  final String? foyerId;

  /// Le nom de la famille (le titulaire).
  final String nomFamille;

  /// Le lien (tests).
  static const Key cle = ValueKey<String>('dossier-ecrire-email');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? foyer = foyerId;
    if (foyer == null) return const SizedBox.shrink();
    final CapacitesDirection caps =
        ref.watch(capacitesDirectionProvider).value ??
        CapacitesDirection.aucune;
    if (!caps.a(CapaciteDirection.elevesVoirContact)) {
      return const SizedBox.shrink();
    }
    final Famille? famille = ref.watch(familleDossierProvider(foyer)).value;
    final String? demande = famille?.demandeId;
    if (demande == null) return const SizedBox.shrink();
    return LienFleche(
      key: cle,
      libelle: t.ge.eleves.dossier.ecrire.action,
      fleche: false,
      onPress: () => AppBottomSheet.ouvrir<void>(
        context,
        titre: t.ge.eleves.dossier.ecrire.titre(nom: isolerSens(nomFamille)),
        libelleFermer: t.ge.eleves.dossier.placement.fermer,
        constructeur: (BuildContext _) =>
            FeuilleEmail(demandeId: demande, nomFamille: nomFamille),
      ),
    );
  }
}

/// La feuille de l'e-mail.
class FeuilleEmail extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleEmail({
    required this.demandeId,
    required this.nomFamille,
    super.key,
  });

  /// La demande d'admission de la famille.
  final String demandeId;

  /// Le nom de la famille.
  final String nomFamille;

  /// Le champ de l'objet.
  static const Key cleSujet = ValueKey<String>('email-sujet');

  /// Le champ du message.
  static const Key cleMessage = ValueKey<String>('email-message');

  /// Le bouton d'envoi.
  static const Key cleEnvoyer = ValueKey<String>('email-envoyer');

  /// La phrase de fin.
  static const Key cleFait = ValueKey<String>('email-fait');

  /// L'erreur.
  static const Key cleErreur = ValueKey<String>('email-erreur');

  @override
  ConsumerState<FeuilleEmail> createState() => _EtatEmail();
}

class _EtatEmail extends ConsumerState<FeuilleEmail> {
  final TextEditingController _sujet = TextEditingController();
  final TextEditingController _message = TextEditingController();
  final String _cle = const Uuid().v4();
  bool _envoi = false;
  bool _fait = false;
  String? _erreur;

  @override
  void dispose() {
    _sujet.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _envoyer() async {
    final k = t.ge.eleves.dossier.ecrire;
    if (_sujet.text.trim().isEmpty || _message.text.trim().isEmpty) {
      setState(() => _erreur = k.manque);
      return;
    }
    setState(() {
      _envoi = true;
      _erreur = null;
    });
    try {
      await ref
          .read(portEcrireFamilleProvider)
          .envoyer(
            widget.demandeId,
            sujet: _sujet.text.trim(),
            message: _message.text.trim(),
            cle: _cle,
          );
      if (mounted) setState(() => _fait = true);
    } on Object catch (e) {
      if (mounted) {
        setState(
          () => _erreur = e is GesteRefuse
              ? (e.code == 'adresse_inconnue'
                    ? k.sansAdresse
                    : messageDeRefus(e))
              : k.erreur,
        );
      }
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = t.ge.eleves.dossier.ecrire;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    if (_fait) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Semantics(
            liveRegion: true,
            child: Text(
              k.fait(nom: isolerSens(widget.nomFamille)),
              key: FeuilleEmail.cleFait,
              style: textes.bodyMedium,
            ),
          ),
          Ecart.vXl,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ActionPrincipale(
              libelle: t.ge.eleves.dossier.placement.fermer,
              niveau: NiveauAction.secondaire,
              pleineLargeur: false,
              onPress: () => Navigator.of(context).pop(),
            ),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(k.contexte, style: textes.bodyMedium),
        Ecart.vLg,
        ChampEtiquete(
          cleChamp: FeuilleEmail.cleSujet,
          libelle: k.sujet,
          controller: _sujet,
          onChanged: (String _) => setState(() => _erreur = null),
        ),
        Ecart.vMd,
        ChampEtiquete(
          cleChamp: FeuilleEmail.cleMessage,
          libelle: k.message,
          controller: _message,
          maxLines: 6,
          onChanged: (String _) => setState(() => _erreur = null),
        ),
        Ecart.vLg,
        if (_erreur case final String e) ...<Widget>[
          Semantics(
            liveRegion: true,
            child: Text(
              e,
              key: FeuilleEmail.cleErreur,
              style: palette.inkAlert.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
          ),
          Ecart.vMd,
        ],
        ActionPrincipale(
          key: FeuilleEmail.cleEnvoyer,
          libelle: k.envoyer,
          enCours: _envoi,
          onPress: _envoyer,
        ),
      ],
    );
  }
}
