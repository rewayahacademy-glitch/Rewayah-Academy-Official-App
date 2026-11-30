/// VT-D : « Ce que la famille voit », la vitrine d'un élève ouverte par la
/// direction.
///
/// Les cartes viennent de `apercu_vitrine_eleve`, qui appelle la même
/// projection serveur que la porte de la famille : mêmes cartes, même ordre,
/// mêmes mots. Rien ne se calcule ni ne se trie ici, rien ne s'écrit.
/// Les états de la carte sont des mots (jamais un nombre de places) : « Une
/// place vous attend », « Ouvre bientôt », « En formation » (VT-4).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/gestion_eleves/port_vitrine_direction.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/tc_horloge/creneau_chez_moi.dart' show nomFuseauClasse;
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/carte_groupee.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import '../creneaux/plages.dart' show jourCapitalise;
import '../inscription/questionnaire/interludes_onboarding.dart' show nomLangue;
import 'regroupements_libelles.dart' show libelleHeureMinute;

/// La feuille « Ce que la famille voit ».
class ApercuVitrineFeuille extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const ApercuVitrineFeuille({
    required this.eleveId,
    required this.prenom,
    super.key,
  });

  /// L'élève dont on ouvre la vitrine.
  final String eleveId;

  /// Son prénom, pour la phrase d'introduction.
  final String prenom;

  /// La cle de la feuille.
  static const Key cle = ValueKey<String>('apercu-vitrine');

  /// La carte de rang [i] (à partir de 0).
  static Key cleCarte(int i) => ValueKey<String>('apercu-vitrine-carte-$i');

  /// Ouvre la feuille.
  static Future<void> ouvrir(
    BuildContext context, {
    required String eleveId,
    required String prenom,
  }) => AppBottomSheet.ouvrir<void>(
    context,
    titre: t.ge.vitrine.apercu.titre,
    constructeur: (BuildContext _) =>
        ApercuVitrineFeuille(eleveId: eleveId, prenom: prenom),
  );

  @override
  ConsumerState<ApercuVitrineFeuille> createState() => _ApercuEtat();
}

class _ApercuEtat extends ConsumerState<ApercuVitrineFeuille> {
  final List<CarteVitrine> _suite = <CarteVitrine>[];
  String? _curseur;
  bool _fin = true;
  bool _suiteLue = false;
  bool _charge = false;

  Future<void> _plus(String? depuis) async {
    if (depuis == null) return;
    setState(() => _charge = true);
    try {
      final ApercuVitrine p = await ref
          .read(portVitrineDirectionProvider)
          .apercu(widget.eleveId, curseur: depuis);
      if (!mounted) return;
      setState(() {
        _suite.addAll(p.cartes);
        _curseur = p.curseurSuivant;
        _fin = p.fin;
        _suiteLue = true;
      });
    } on Object {
      // Le lien reste : la personne peut recommencer.
    } finally {
      if (mounted) setState(() => _charge = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = t.ge.vitrine.apercu;
    final AsyncValue<ApercuVitrine> lecture = ref.watch(
      apercuVitrineProvider(widget.eleveId),
    );
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle muet = AppPalette.of(context).inkMuted
        .applyTo(textes.bodyMedium ?? const TextStyle());
    return KeyedSubtree(
      key: ApercuVitrineFeuille.cle,
      child: switch (lecture) {
        AsyncValue<ApercuVitrine>(hasValue: true) => _corps(
          lecture.requireValue,
          muet,
          textes,
        ),
        AsyncValue<ApercuVitrine>(hasError: true) => EtatSysteme(
          key: const ValueKey<String>('apercu-vitrine-erreur'),
          nature: NatureEtat.echecServeur,
          phrase: k.erreur,
          onAction: () => ref.invalidate(apercuVitrineProvider(widget.eleveId)),
        ),
        _ => const Skeleton.liste(
          key: ValueKey<String>('apercu-vitrine-chargement'),
          lignes: 3,
        ),
      },
    );
  }

  Widget _corps(ApercuVitrine a, TextStyle muet, TextTheme textes) {
    final k = t.ge.vitrine.apercu;
    final List<CarteVitrine> cartes = <CarteVitrine>[...a.cartes, ..._suite];
    final bool fin = _suiteLue ? _fin : a.fin;
    final String? suivant = _suiteLue ? _curseur : a.curseurSuivant;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(k.intro, style: muet),
        if (a.fuseau.isNotEmpty) ...<Widget>[
          Ecart.vXs,
          Text(k.fuseau(fuseau: nomFuseauClasse(a.fuseau)), style: muet),
        ],
        for (final String p in a.prerequis) ...<Widget>[
          Ecart.vSm,
          Text(
            p == 'PHOTO_ENFANT_MANQUANTE'
                ? k.prerequisPhoto
                : k.prerequisAutre(code: p),
            key: ValueKey<String>('apercu-vitrine-prerequis-$p'),
            style: textes.bodyMedium,
          ),
        ],
        Ecart.vMd,
        if (cartes.isEmpty)
          EmptyState(
            key: const ValueKey<String>('apercu-vitrine-vide'),
            message: k.aucune,
            registre: RegistreVide.subi,
          )
        else ...<Widget>[
          CarteGroupee(
            sections: <Widget>[
              for (final (int i, CarteVitrine c) in cartes.indexed)
                _Carte(key: ApercuVitrineFeuille.cleCarte(i), carte: c),
            ],
          ),
          if (a.suite == 'VOEU_PERSONNALISE_POSSIBLE') ...<Widget>[
            Ecart.vSm,
            Text(k.personnalise, style: muet),
          ],
          if (!fin && suivant != null) ...<Widget>[
            Ecart.vMd,
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: LienFleche(
                key: const ValueKey<String>('apercu-vitrine-plus'),
                libelle: _charge ? t.commun.chargement : k.plus,
                fleche: false,
                onPress: () {
                  if (!_charge) unawaited(_plus(suivant));
                },
              ),
            ),
          ],
        ],
      ],
    );
  }
}

class _Carte extends StatelessWidget {
  const _Carte({required this.carte, super.key});

  final CarteVitrine carte;

  String _etat() {
    final k = t.ge.vitrine.apercu;
    return switch (carte.etat) {
      'place' => k.place,
      'ouvre_bientot' => k.ouvreBientot,
      'en_formation' => k.enFormation,
      final String autre => autre,
    };
  }

  @override
  Widget build(BuildContext context) {
    final k = t.ge.vitrine.apercu;
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle muet = AppPalette.of(context).inkMuted
        .applyTo(textes.bodyMedium ?? const TextStyle());
    final String creneaux = <String>[
      for (final (int i, CreneauCarte c) in carte.creneaux.indexed)
        t.ge.vitrine.file.jourHeure(
          jour: i == 0
              ? jourCapitalise(c.jour)
              : t.disponibilites.joursLongs[c.jour - 1],
          heure: libelleHeureMinute(c.heure, c.minute),
        ),
    ].join(', ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            StatusPill(
              libelle: _etat(),
              ton: switch (carte.etat) {
                'place' => TonEtat.succes,
                'ouvre_bientot' => TonEtat.accent,
                _ => TonEtat.neutre,
              },
            ),
            if (carte.conseillee)
              StatusPill(libelle: k.conseillee, ton: TonEtat.accent),
          ],
        ),
        Ecart.vXs,
        TexteSansCoupure(creneaux, style: textes.titleSmall),
        if (carte.langue != null)
          TexteSansCoupure(nomLangue(carte.langue!), style: muet),
        if (carte.titrePublic != null)
          TexteSansCoupure(k.avec(titre: carte.titrePublic!), style: muet),
        if (carte.creneaux.any((CreneauCarte c) => c.variable))
          TexteSansCoupure(k.heureSaison, style: muet),
      ],
    );
  }
}
