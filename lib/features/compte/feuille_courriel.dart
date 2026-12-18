import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/capacites/port_securite_compte.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/champ_etiquete.dart';

/// H12 : la feuille « Changer d'adresse de connexion ».
///
/// Une phrase dit ce qui va se passer avant le geste (K-58) ; la nouvelle
/// adresse est saisie (rien a deduire ni a choisir) ; « Envoyer le lien de
/// confirmation » attend la reponse du service (action sensible : le compte,
/// DECISION-FLUIDITE §2), ne part qu'une fois, et se ferme sur la demande
/// acceptee. Un refus se lit dans la feuille, en une phrase par cause (K-59) ;
/// rien n'est ecrit sur le compte.
class FeuilleCourriel extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleCourriel({required this.actuelle, super.key, this.preremplie});

  /// L'adresse actuelle du compte, ou `null` si elle n'est pas lue.
  final String? actuelle;

  /// L'adresse deja en attente (« Renvoyer le lien »), ou `null`.
  final String? preremplie;

  /// Le champ de la nouvelle adresse.
  static const Key champKey = Key('informations.champCourriel');

  /// « Envoyer le lien de confirmation ».
  static const Key envoyerKey = Key('informations.envoyerLien');

  /// La phrase du refus.
  static const Key refusKey = Key('informations.refusCourriel');

  @override
  ConsumerState<FeuilleCourriel> createState() => _FeuilleCourrielState();
}

class _FeuilleCourrielState extends ConsumerState<FeuilleCourriel> {
  late final TextEditingController _courriel = TextEditingController(
    text: widget.preremplie ?? '',
  );
  bool _tente = false;
  bool _envoi = false;
  RefusCourriel? _refus;

  @override
  void dispose() {
    _courriel.dispose();
    super.dispose();
  }

  String? _erreurSaisie() {
    if (!_tente) return null;
    return switch (defautCourriel(_courriel.text, actuelle: widget.actuelle)) {
      null => null,
      DefautCourriel.vide => t.compte.tuteur.pageInformations.courrielVide,
      DefautCourriel.forme => t.compte.tuteur.pageInformations.courrielForme,
      DefautCourriel.identique =>
        t.compte.tuteur.pageInformations.courrielIdentique,
    };
  }

  Future<void> _envoyer() async {
    if (_envoi) return;
    if (defautCourriel(_courriel.text, actuelle: widget.actuelle) != null) {
      setState(() => _tente = true);
      return;
    }
    final PortSecuriteCompte port = ref.read(portSecuriteCompteProvider);
    setState(() {
      _envoi = true;
      _refus = null;
    });
    try {
      final DemandeCourriel demande = await port.demanderChangementCourriel(
        _courriel.text.trim(),
      );
      if (!mounted) return;
      Navigator.of(context).pop(demande);
    } on ChangementCourrielRefuse catch (refus) {
      if (!mounted) return;
      setState(() {
        _envoi = false;
        _refus = refus.raison;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _envoi = false;
        _refus = RefusCourriel.autre;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final RefusCourriel? refus = _refus;
    return AutofillGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            t.compte.tuteur.pageInformations.courrielIntro,
            style: textes.bodyMedium,
          ),
          Ecart.vLg,
          ChampEtiquete(
            libelle: t.compte.tuteur.pageInformations.nouveauCourriel,
            controller: _courriel,
            cleChamp: FeuilleCourriel.champKey,
            erreur: _erreurSaisie(),
            obligatoire: true,
            keyboardType: TextInputType.emailAddress,
            autocorrection: false,
            directionTexte: TextDirection.ltr,
            remplissage: const <String>[AutofillHints.email],
            actionClavier: TextInputAction.done,
            onSubmitted: (String _) => unawaited(_envoyer()),
            onChanged: (String _) {
              if (_tente || _refus != null) {
                setState(() => _refus = null);
              }
            },
          ),
          if (refus != null) ...<Widget>[
            Ecart.vMd,
            Semantics(
              liveRegion: true,
              child: Text(
                key: FeuilleCourriel.refusKey,
                phraseRefusCourriel(refus),
                style: palette.inkAlert.applyTo(
                  textes.bodyMedium ?? const TextStyle(),
                ),
              ),
            ),
          ],
          Ecart.vLg,
          ActionPrincipale(
            key: FeuilleCourriel.envoyerKey,
            libelle: t.compte.tuteur.pageInformations.envoyerLien,
            enCours: _envoi,
            onPress: () => unawaited(_envoyer()),
          ),
        ],
      ),
    );
  }
}

/// H12 : la phrase d'un refus du changement d'adresse, une par cause. Pure.
String phraseRefusCourriel(RefusCourriel refus) => switch (refus) {
  RefusCourriel.dejaUtilisee =>
    t.compte.tuteur.pageInformations.refusDejaUtilisee,
  RefusCourriel.tropDeDemandes =>
    t.compte.tuteur.pageInformations.refusTropDeDemandes,
  RefusCourriel.invalide => t.compte.tuteur.pageInformations.refusInvalide,
  RefusCourriel.autre => t.compte.tuteur.pageInformations.refusAutre,
};
