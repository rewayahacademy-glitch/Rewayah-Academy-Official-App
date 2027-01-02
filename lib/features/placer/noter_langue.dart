/// Les langues d'un eleve : dire que personne ne parle les siennes, et noter
/// la deuxieme quand sa famille l'a donnee.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/fraicheur/avis_ephemere.dart';
import '../../core/gestion_eleves/corrections_dossier.dart';
import '../../core/gestion_eleves/reponse_geste.dart' show CapaciteManquante;
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/offres/offre_horaire.dart' show LangueCours;
import '../../core/offres/service_offres.dart' show languesCoursProvider;
import '../../core/placer/modele_placer.dart';
import '../../core/placer/port_placer.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/choice_card_group.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/skeleton.dart';
import '../parcours_offres/libelles_vitrine.dart'
    show majuscule, nomLangueVitrine;
import 'composants_placer.dart';
import 'phrases_placer.dart';

/// Personne ne parle ses langues : on le dit, et on porte le geste qui peut
/// tout changer.
class SansLangue extends StatelessWidget {
  const SansLangue({
    required this.voeu,
    required this.eleves,
    required this.feminin,
    required this.onFait,
    super.key,
  });

  final VoeuPlacer voeu;

  /// L'eleve, ou tous ceux d'une classe qui attend.
  final List<PersonnePlacer> eleves;
  final bool feminin;
  final VoidCallback onFait;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      PhrasePlacer(
        phraseSansLangue(voeu, feminin: feminin, plusieurs: eleves.length > 1),
        encre: AppPalette.of(context).inkAlert,
        forte: true,
      ),
      if (voeu.langueAutre case final String autre when autre.trim().isNotEmpty)
        PhrasePlacer(t.placer.langue.ecrite(texte: autre.trim())),
      for (final PersonnePlacer e in eleves)
        if (voeu.aDemander.contains(e.id)) ...<Widget>[
          Ecart.vLg,
          NoterLangue(eleve: e, nomme: eleves.length > 1, onFait: onFait),
        ],
    ],
  );
}

/// Le bouton, et sa feuille.
class NoterLangue extends ConsumerWidget {
  const NoterLangue({
    required this.eleve,
    required this.onFait,
    super.key,
    this.premiere = false,
    this.nomme = false,
  });

  final PersonnePlacer eleve;
  final VoidCallback onFait;

  /// Vrai pour sa premiere langue, quand aucune n'est connue.
  final bool premiere;

  /// Vrai quand plusieurs eleves ont ce bouton : il dit lequel.
  final bool nomme;

  Future<void> _ouvrir(BuildContext context, WidgetRef ref) async {
    final l = t.placer.langue;
    final String dePrenom = deDevant(eleve.prenom);
    final bool? fait = await AppBottomSheet.ouvrir<bool>(
      context,
      titre: premiere
          ? l.titrePremiere(dePrenom: dePrenom)
          : l.titre(dePrenom: dePrenom),
      constructeur: (BuildContext ctx) => _FeuilleLangue(
        eleve: eleve,
        premiere: premiere,
        onFini: () => Navigator.of(ctx).pop(true),
      ),
    );
    if (fait != true) return;
    ref.read(avisEphemereProvider.notifier).reussite(t.placer.fait.langue);
    onFait();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = t.placer.langue;
    return ActionPrincipale(
      key: ValueKey<String>('placer-langue-${eleve.id}'),
      libelle: premiere
          ? l.noterPremiere
          : nomme
          ? l.noterDe(dePrenom: deDevant(eleve.prenom))
          : l.noter,
      niveau: NiveauAction.secondaire,
      onPress: () => unawaited(_ouvrir(context, ref)),
    );
  }
}

class _FeuilleLangue extends ConsumerStatefulWidget {
  const _FeuilleLangue({
    required this.eleve,
    required this.premiere,
    required this.onFini,
  });

  final PersonnePlacer eleve;
  final bool premiere;
  final VoidCallback onFini;

  @override
  ConsumerState<_FeuilleLangue> createState() => _EtatFeuille();
}

class _EtatFeuille extends ConsumerState<_FeuilleLangue> {
  final String _cle = const Uuid().v4();
  String? _choix;
  String? _echec;
  bool _enCours = false;

  Future<void> _envoyer() async {
    final String? langue = _choix;
    if (langue == null) {
      setState(() => _echec = t.placer.langue.choisir);
      return;
    }
    setState(() {
      _enCours = true;
      _echec = null;
    });
    try {
      if (widget.premiere) {
        await (ref.read(portCorrectionsDossierProvider) ??
                (throw const CapaciteManquante()))
            .corrigerLangue(
              widget.eleve.id,
              langue,
              motif: t.placer.langue.motif,
              cle: _cle,
            );
      } else {
        await ref
            .read(portPlacerProvider)
            .noterDeuxiemeLangue(widget.eleve.id, langue, cle: _cle);
      }
      if (mounted) widget.onFini();
    } on Object catch (e) {
      if (mounted) setState(() => _echec = echecPlacer(e));
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = t.placer.langue;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        PhrasePlacer(
          widget.premiere
              ? l.phrasePremiere
              : widget.eleve.feminin
              ? l.phraseFeminin
              : l.phrase,
        ),
        Ecart.vLg,
        BlocAsynchrone<List<LangueCours>>(
          valeur: ref.watch(languesCoursProvider),
          squelette: const Skeleton.liste(lignes: 4),
          onReessayer: () => ref.invalidate(languesCoursProvider),
          erreurVersEtat: (Object _, VoidCallback? reessayer) => EtatSysteme(
            nature: NatureEtat.echecServeur,
            phrase: l.lecture,
            onAction: reessayer,
          ),
          construire: (List<LangueCours> lues) => ChoiceCardGroup(
            key: const ValueKey<String>('placer-langues'),
            compacte: true,
            autoriserSaisieLibre: false,
            options: <OptionChoix>[
              for (final LangueCours x in lues)
                OptionChoix(
                  valeur: x.code,
                  libelle: majuscule(nomLangueVitrine(x.code, lues) ?? x.nom),
                  cle: ValueKey<String>('placer-langue-choix-${x.code}'),
                ),
              if (!widget.premiere)
                OptionChoix(
                  valeur: 'aucune',
                  libelle: l.aucune,
                  cle: const ValueKey<String>('placer-langue-choix-aucune'),
                ),
            ],
            onChange: (ReponseChoix r) =>
                setState(() => _choix = r.valeurs.firstOrNull),
          ),
        ),
        if (_echec case final String e) ...<Widget>[
          Ecart.vMd,
          Semantics(
            liveRegion: true,
            child: PhrasePlacer(e, encre: AppPalette.of(context).inkAlert),
          ),
        ],
        Ecart.vXxl,
        ActionPrincipale(
          key: const ValueKey<String>('placer-langue-noter'),
          libelle: l.enregistrer,
          enCours: _enCours,
          onPress: _enCours ? null : () => unawaited(_envoyer()),
        ),
      ],
    );
  }
}
