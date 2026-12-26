// « Il etait bien la » : l'enseignant dit qu'un eleve compte absent, ou present
// en partie, a suivi le cours, avec un motif. Le serveur corrige la presence que
// lisent l'historique et la paie ; rien n'est montre comme fait avant sa
// reponse.

import 'package:flutter/material.dart';

import '../../core/formulaires/motifs_proposes.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/point_seance/port_point_seance.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/local_feedback.dart';
import '../../core/widgets/selecteur_motif.dart';

/// Demande le motif pour [prenom], puis corrige sa presence par [corriger]. Rend
/// `true` quand le serveur l'a corrigee.
Future<bool> demanderBienLa(
  BuildContext context, {
  required String prenom,
  required Future<void> Function(String motif) corriger,
}) async =>
    await AppBottomSheet.ouvrir<bool>(
      context,
      titre: t.pointSeance.bienLa.titre(prenom: prenom),
      constructeur: (BuildContext _) =>
          FeuilleBienLa(prenom: prenom, corriger: corriger),
    ) ??
    false;

/// Le corps de la feuille.
@visibleForTesting
class FeuilleBienLa extends StatefulWidget {
  /// Cree la feuille.
  const FeuilleBienLa({
    required this.prenom,
    required this.corriger,
    super.key,
  });

  /// L'eleve.
  final String prenom;

  /// La correction, au serveur.
  final Future<void> Function(String motif) corriger;

  /// La cle du bouton.
  static const Key cleConfirmer = ValueKey<String>('bien-la-confirmer');

  @override
  State<FeuilleBienLa> createState() => _EtatFeuilleBienLa();
}

class _EtatFeuilleBienLa extends State<FeuilleBienLa> {
  final TextEditingController _motif = TextEditingController();
  bool _manque = false;
  bool _enCours = false;
  String? _echec;

  @override
  void dispose() {
    _motif.dispose();
    super.dispose();
  }

  Future<void> _confirmer() async {
    if (_enCours) return;
    final String motif = _motif.text.trim();
    // Jamais grise : sans motif, le bouton dit ce qui manque.
    if (motif.isEmpty) {
      setState(() => _manque = true);
      return;
    }
    setState(() {
      _enCours = true;
      _echec = null;
    });
    String echec;
    try {
      await widget.corriger(motif);
      if (mounted) Navigator.of(context).pop(true);
      return;
    } on EchecPointSeance catch (e) {
      echec = switch (e.refus) {
        RefusPoint.presenceDecidee => t.pointSeance.bienLa.dejaDecide(
          prenom: widget.prenom,
        ),
        RefusPoint.refuse => t.pointSeance.refusAcces,
        RefusPoint.reseau => t.pointSeance.bienLa.sansReponse,
        _ => t.pointSeance.bienLa.echec,
      };
    } on Object {
      echec = t.pointSeance.bienLa.sansReponse;
    }
    if (!mounted) return;
    setState(() {
      _enCours = false;
      _echec = echec;
    });
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      Text(t.pointSeance.bienLa.aide),
      Ecart.vLg,
      SelecteurMotif(
        motifs: MotifsProposes.presenceCorrigee(),
        controleur: _motif,
        lectureSeule: _enCours,
        erreur: _manque ? t.formulaire.motif.manque : null,
        onChange: (String _) => setState(() => _manque = false),
      ),
      LocalFeedback(
        message: _echec,
        nature: NatureAvis.echec,
        persistant: true,
      ),
      Ecart.vXl,
      ActionPrincipale(
        key: FeuilleBienLa.cleConfirmer,
        libelle: t.pointSeance.bienLa.confirmer,
        enCours: _enCours,
        onPress: _confirmer,
      ),
    ],
  );
}
