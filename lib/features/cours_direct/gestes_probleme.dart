/// Les gestes d'un cours, les memes sur sa carte et dans son apercu : celui que
/// le serveur propose d'abord, puis « Rejoindre ».
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/cours_direct/cours_direct.dart';
import '../../core/gestion_eleves/capacites_direction.dart';
import '../../core/gestion_eleves/capacites_effectives.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/router/routes_gestion_eleves.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../admin_groupes/bas_de_feuille.dart' show MessageAlerte;
import '../selection_personnes/feuille_ecrire_familles.dart';
import 'feuille_remplacer.dart';
import 'gestes_cours.dart';

/// Les familles des eleves que le probleme nomme, ou de tous les eleves.
List<FamilleAEcrire> famillesDuCours(CoursDirect c) {
  final Set<String> ids = <String>{
    for (final PersonneDuProbleme p
        in c.probleme?.personnes ?? const <PersonneDuProbleme>[])
      if (!p.enseignant) p.id,
  };
  return <FamilleAEcrire>[
    for (final EleveDuCours e in c.eleves)
      if (ids.isEmpty || ids.contains(e.id))
        if (e.foyer case final ({String id, String nom}) f)
          (foyer: f.id, nom: f.nom),
  ];
}

/// La rangee des gestes.
class GestesDuCours extends ConsumerStatefulWidget {
  /// Cree la rangee ; [nomme] : « Remplacer Idris » plutot que « Remplacer ».
  const GestesDuCours({required this.cours, this.nomme = false, super.key});

  /// Le cours.
  final CoursDirect cours;

  /// Dit le nom dans le bouton.
  final bool nomme;

  /// « Remplacer ».
  static const Key cleRemplacer = ValueKey<String>('geste-remplacer');

  /// « Regler ».
  static const Key cleRegler = ValueKey<String>('geste-regler');

  /// « Rejoindre ».
  static const Key cleRejoindre = ValueKey<String>('geste-rejoindre');

  /// « Ecrire a la famille ».
  static const Key cleEcrire = ValueKey<String>('geste-ecrire');

  @override
  ConsumerState<GestesDuCours> createState() => _EtatGestes();
}

class _EtatGestes extends ConsumerState<GestesDuCours> {
  bool _entree = false;
  String? _message;

  CoursDirect get _cours => widget.cours;

  Future<void> _rejoindre() async {
    setState(() {
      _entree = true;
      _message = null;
    });
    final String? refus = await rejoindreEnDirection(
      context,
      ref,
      seanceId: _cours.seanceId,
      classeId: _cours.classeId,
      parMoi: _cours.parMoi,
    );
    if (!mounted) return;
    setState(() {
      _entree = false;
      _message = refus;
    });
  }

  @override
  Widget build(BuildContext context) {
    final a = t.coursDirect.moment.action;
    final CoursDirect c = _cours;
    final GesteProbleme? geste = c.probleme?.geste;
    final List<FamilleAEcrire> familles = famillesDuCours(c);
    final bool peutEcrire =
        familles.isNotEmpty &&
        (ref.watch(capacitesEffectivesProvider).value ??
                CapacitesDirection.aucune)
            .a(CapaciteDirection.messagesEcrireFamilles);
    final String? aRegler =
        geste == GesteProbleme.reglerPaiement ||
            geste == GesteProbleme.reglerCompte
        ? c.probleme!.personnes.firstOrNull?.id
        : null;
    final bool remplacer = geste == GesteProbleme.remplacer;
    final bool ecrireDabord =
        peutEcrire &&
        (geste == GesteProbleme.ecrire || geste == GesteProbleme.ecrireFamille);
    // Le geste propose est le bouton plein ; sans lui, « Rejoindre ».
    final bool rejoindrePlein = !remplacer && aRegler == null && !ecrireDabord;
    final Widget ecrire = ActionPrincipale(
      key: GestesDuCours.cleEcrire,
      libelle: familles.length > 1 ? a.ecrireFamilles : a.ecrireFamille,
      niveau: ecrireDabord ? NiveauAction.principale : NiveauAction.secondaire,
      compacte: true,
      pleineLargeur: false,
      onPress: () => unawaited(ecrireAuxFamilles(context, familles: familles)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (_message case final String message) ...<Widget>[
          MessageAlerte(message),
          Ecart.vMd,
        ],
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: <Widget>[
            if (remplacer || (widget.nomme && c.peutRemplacer))
              ActionPrincipale(
                key: GestesDuCours.cleRemplacer,
                libelle: widget.nomme
                    ? a.remplacerNom(nom: c.tenuAppel)
                    : a.remplacer,
                niveau: remplacer
                    ? NiveauAction.principale
                    : NiveauAction.secondaire,
                compacte: true,
                pleineLargeur: false,
                onPress: () => ouvrirRemplacerEnseignant(
                  context,
                  classe: c.classe,
                  seanceId: c.seanceId,
                  classeId: c.classeId,
                  titulaire: c.titulaire.nom,
                ),
              ),
            if (aRegler != null)
              ActionPrincipale(
                key: GestesDuCours.cleRegler,
                libelle: a.regler,
                compacte: true,
                pleineLargeur: false,
                onPress: () => unawaited(
                  GoRouter.of(context)
                      .push<void>(RoutesGestionEleves.elevePour(aRegler)),
                ),
              ),
            if (ecrireDabord) ecrire,
            // Sur la carte d'un eleve bloque, deux gestes suffisent ; l'apercu
            // garde les trois.
            if (aRegler == null || widget.nomme)
              ActionPrincipale(
                key: GestesDuCours.cleRejoindre,
                libelle: t.coursDirect.rejoindre,
                niveau: rejoindrePlein
                    ? NiveauAction.principale
                    : NiveauAction.secondaire,
                compacte: true,
                pleineLargeur: false,
                enCours: _entree,
                onPress: () => unawaited(_rejoindre()),
              ),
            if (!ecrireDabord &&
                peutEcrire &&
                (widget.nomme || aRegler != null))
              ecrire,
          ],
        ),
      ],
    );
  }
}
