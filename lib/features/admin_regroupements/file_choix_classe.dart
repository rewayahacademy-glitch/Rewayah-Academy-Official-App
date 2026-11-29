/// VT-D (`VITRINE.md` §4 et §6) : la file des classes choisies par les
/// familles, dans « Classes à ouvrir ».
///
/// Chaque ligne est un élève dont la famille a choisi une classe dans la
/// vitrine : la classe est déjà retenue, « Placer » le met dedans d'un clic
/// (`placer_choix_classe`, qui passe par la porte du placement). Un refus est
/// dit en une phrase, avec les autres classes que le moteur propose ; la
/// demande reste ouverte. « Ce que la famille voit » ouvre la vitrine de
/// l'élève, mêmes cartes que sa famille. Rien n'est calculé ici : ni rang, ni
/// filtre, ni règle de placement.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/classes/nom_classe_distinct.dart';
import '../../core/gestion_eleves/page_curseur.dart';
import '../../core/gestion_eleves/port_conseils.dart';
import '../../core/gestion_eleves/port_vitrine_direction.dart';
import '../../core/gestion_eleves/reponse_geste.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/carte_groupee.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/skeleton.dart';
import '../creneaux/plages.dart' show jourCapitalise;
import 'apercu_vitrine_feuille.dart';
import 'regroupements_libelles.dart' show libelleHeureMinute;

/// La file des choix de classe : en tete de la page « Classes à ouvrir ».
class SectionChoixClasse extends ConsumerWidget {
  /// Cree la section.
  const SectionChoixClasse({super.key});

  /// La cle de la section.
  static const Key cle = ValueKey<String>('choix-classe-section');

  /// Le bouton « Placer » d'une demande.
  static Key clePlacer(String demande) =>
      ValueKey<String>('choix-classe-placer-$demande');

  /// Le lien « Ce que la famille voit » d'une demande.
  static Key cleVitrine(String demande) =>
      ValueKey<String>('choix-classe-vitrine-$demande');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = t.ge.vitrine.file;
    final AsyncValue<FileChoixClasse> lecture = ref.watch(
      fileChoixClasseProvider,
    );
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final TextStyle muet = palette.inkMuted.applyTo(
      textes.bodyMedium ?? const TextStyle(),
    );
    // Une file vide ne pousse pas la liste des classes a ouvrir : une ligne.
    if (lecture.hasValue && lecture.requireValue.lignes.isEmpty) {
      return KeyedSubtree(
        key: cle,
        child: Padding(
          padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.md),
          child: Text(
            k.vide,
            key: const ValueKey<String>('choix-classe-vide'),
            style: muet,
          ),
        ),
      );
    }
    final Widget corps = switch (lecture) {
      AsyncValue<FileChoixClasse>(hasValue: true) => _Lignes(
        file: lecture.requireValue,
      ),
      AsyncValue<FileChoixClasse>(hasError: true) => EtatSysteme(
        key: const ValueKey<String>('choix-classe-erreur'),
        nature: NatureEtat.echecServeur,
        phrase: k.erreur,
        onAction: () => ref.invalidate(fileChoixClasseProvider),
      ),
      _ => const Skeleton.liste(
        key: ValueKey<String>('choix-classe-chargement'),
        lignes: 2,
      ),
    };
    return KeyedSubtree(
      key: cle,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(k.titre, style: textes.titleLarge),
            Ecart.vXs,
            // Un texte suivi ne depasse pas la largeur de lecture (WEB-BUREAU B4).
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppPage.largeurLecture,
                ),
                child: Text(k.intro, style: muet),
              ),
            ),
            Ecart.vMd,
            corps,
          ],
        ),
      ),
    );
  }
}

class _Lignes extends ConsumerStatefulWidget {
  const _Lignes({required this.file});

  final FileChoixClasse file;

  @override
  ConsumerState<_Lignes> createState() => _LignesEtat();
}

class _LignesEtat extends ConsumerState<_Lignes> {
  final List<ChoixClasse> _suite = <ChoixClasse>[];
  bool _fin = true;
  bool _suiteLue = false;
  bool _charge = false;

  Future<void> _plus(int decalage) async {
    setState(() => _charge = true);
    try {
      final FileChoixClasse p = await ref
          .read(portVitrineDirectionProvider)
          .file(decalage: decalage);
      if (!mounted) return;
      setState(() {
        _suite.addAll(p.lignes);
        _fin = p.fin;
        _suiteLue = true;
      });
    } on Object {
      // Rien ne change : le lien reste, la personne peut recommencer.
    } finally {
      if (mounted) setState(() => _charge = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = t.ge.vitrine.file;
    final List<ChoixClasse> toutes = <ChoixClasse>[
      ...widget.file.lignes,
      ..._suite,
    ];
    final bool fin = _suiteLue ? _fin : widget.file.fin;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        CarteGroupee(
          sections: <Widget>[
            for (final ChoixClasse c in toutes)
              _LigneChoix(
                key: ValueKey<String>('choix-classe-${c.demandeId}'),
                choix: c,
              ),
          ],
        ),
        if (!fin) ...<Widget>[
          Ecart.vMd,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: LienFleche(
              key: const ValueKey<String>('choix-classe-plus'),
              libelle: _charge ? t.commun.chargement : k.plus,
              fleche: false,
              onPress: () {
                if (!_charge) unawaited(_plus(toutes.length));
              },
            ),
          ),
        ],
      ],
    );
  }
}

class _LigneChoix extends ConsumerStatefulWidget {
  const _LigneChoix({required this.choix, super.key});

  final ChoixClasse choix;

  @override
  ConsumerState<_LigneChoix> createState() => _LigneChoixEtat();
}

class _LigneChoixEtat extends ConsumerState<_LigneChoix> {
  bool _enCours = false;
  String? _retour;
  bool _retourEstErreur = false;
  List<String> _autres = const <String>[];
  bool _refus = false;

  /// La cle d'idempotence est la meme pour toutes les pressions de ce
  /// placement : un clic rejoue ne cree jamais un second effet.
  final String _cle = const Uuid().v4();

  ChoixClasse get _c => widget.choix;

  String get _prenom => _c.prenom ?? t.ge.vitrine.file.eleveSansNom;

  String get _classe =>
      nomClasseDistinct(_c.classeLibelle, numero: _c.classeNumero);

  String get _creneau {
    final k = t.ge.vitrine.file;
    return <String>[
      for (int i = 0; i < _c.jours.length; i++)
        k.jourHeure(
          jour: i == 0
              ? jourCapitalise(_c.jours[i])
              : t.disponibilites.joursLongs[_c.jours[i] - 1],
          heure: libelleHeureMinute(i < _c.heures.length ? _c.heures[i] : 0, 0),
        ),
    ].join(', ');
  }

  Future<void> _placer() async {
    final k = t.ge.vitrine.file;
    setState(() {
      _enCours = true;
      _retour = null;
      _refus = false;
    });
    try {
      await ref
          .read(portVitrineDirectionProvider)
          .placer(_c.demandeId, motif: k.motif, cle: _cle);
      if (!mounted) return;
      setState(() {
        _retour = k.fait(prenom: _prenom, classe: _classe);
        _retourEstErreur = false;
      });
      ref.invalidate(fileChoixClasseProvider);
    } on GesteRefuse catch (e) {
      // Un refus de la porte : une phrase vraie, puis les autres lignes du
      // moteur. La demande reste ouverte.
      final List<String> autres = await _lignesDuMoteur();
      if (!mounted) return;
      setState(() {
        _retour = phraseDuCode(t, e.code, e.params);
        _retourEstErreur = true;
        _refus = true;
        _autres = autres;
      });
    } on CapaciteManquante {
      if (mounted) {
        setState(() {
          _retour = t.ge.eleves.dossier.placement.droitManquant;
          _retourEstErreur = true;
        });
      }
    } on Object {
      if (mounted) {
        setState(() {
          _retour = k.nonConfirme;
          _retourEstErreur = true;
        });
      }
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  /// Les autres classes que le moteur propose pour cet eleve (lecture seule) :
  /// ce qui ne bloque pas, sauf la classe qui vient de refuser.
  Future<List<String>> _lignesDuMoteur() async {
    try {
      final PageCurseur<Conseil> p = await ref
          .read(portConseilsProvider)
          .classesConseillees(eleve: _c.eleveId, taille: 6);
      return <String>[
        for (final Conseil l in p.lignes)
          if (l.conforme &&
              l.cible is CibleClasse &&
              (l.cible as CibleClasse).id != _c.classeId)
            nomClasseDistinct(
              (l.cible as CibleClasse).libelle,
              numero: (l.cible as CibleClasse).numero,
            ),
      ].take(3).toList(growable: false);
    } on Object {
      return const <String>[];
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = t.ge.vitrine.file;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final TextStyle muet = palette.inkMuted.applyTo(
      textes.bodyMedium ?? const TextStyle(),
    );
    final String nom = <String>[
      if (_c.prenom != null) _c.prenom!,
      if (_c.nom != null) _c.nom!,
    ].join(' ');
    final bool peutPlacer = _c.peutPlacer && !_c.dejaEnClasse;
    final Widget titre = TexteSansCoupure(
      nom.isEmpty ? k.eleveSansNom : nom,
      nomsComposesEntiers: true,
      style: textes.titleSmall,
    );
    final Widget classe = TexteSansCoupure(
      k.classe(classe: _classe),
      style: textes.bodyMedium,
    );
    final Widget places = TexteSansCoupure(
      k.places(effectif: '${_c.effectif}', max: '${_c.seuilMax}'),
      style: muet,
    );
    final Widget creneau = TexteSansCoupure(_creneau, style: muet);
    final Widget? limite = _c.dejaEnClasse
        ? TexteSansCoupure(
            k.dejaEnClasse,
            key: ValueKey<String>('choix-classe-deja-${_c.demandeId}'),
            style: muet,
          )
        : !_c.peutPlacer
        ? TexteSansCoupure(k.droit, style: muet)
        : null;
    final Widget actions = Wrap(
      spacing: AppSpacing.lg,
      runSpacing: AppSpacing.sm,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        if (peutPlacer)
          ActionPrincipale(
            key: SectionChoixClasse.clePlacer(_c.demandeId),
            libelle: k.placer,
            libelleSemantique: k.placerPour(prenom: _prenom, classe: _classe),
            compacte: true,
            pleineLargeur: false,
            niveau: NiveauAction.secondaire,
            enCours: _enCours,
            onPress: _enCours ? null : () => unawaited(_placer()),
          ),
        LienFleche(
          key: SectionChoixClasse.cleVitrine(_c.demandeId),
          libelle: k.voirVitrine,
          onPress: () => unawaited(
            ApercuVitrineFeuille.ouvrir(
              context,
              eleveId: _c.eleveId,
              prenom: _prenom,
            ),
          ),
        ),
        LienFleche(
          libelle: k.ouvrirDossier,
          onPress: () => unawaited(
            GoRouter.of(context)
                .push(Routes.adminPersonnesElevePour(_c.eleveId)),
          ),
        ),
      ],
    );
    // Sur ordinateur, une ligne de tableau (jamais une carte de telephone
    // etiree) : l'eleve, la classe choisie, le creneau, les gestes en fin.
    final bool large = MediaQuery.sizeOf(context).width >= 840;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (large)
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Expanded(flex: 3, child: titre),
              Ecart.hLg,
              Expanded(
                flex: 4,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[classe, places],
                ),
              ),
              Ecart.hLg,
              Expanded(flex: 3, child: creneau),
              Ecart.hLg,
              Expanded(flex: 6, child: actions),
            ],
          )
        else ...<Widget>[
          titre,
          Ecart.vXs,
          classe,
          places,
          if (_creneau.isNotEmpty) creneau,
          Ecart.vMd,
          actions,
        ],
        if (limite != null) ...<Widget>[Ecart.vXs, limite],
        if (_retour case final String r) ...<Widget>[
          Ecart.vMd,
          Semantics(
            liveRegion: true,
            child: TexteSansCoupure(
              r,
              key: ValueKey<String>('choix-classe-retour-${_c.demandeId}'),
              style: (_retourEstErreur ? palette.inkAlert : palette.inkStrong)
                  .applyTo(textes.bodyMedium ?? const TextStyle()),
            ),
          ),
        ],
        if (_refus) ...<Widget>[
          Ecart.vXs,
          if (_autres.isEmpty)
            TexteSansCoupure(k.refusAucune, style: muet)
          else ...<Widget>[
            TexteSansCoupure(k.refusAutres(prenom: _prenom), style: muet),
            for (final String a in _autres)
              TexteSansCoupure(
                a,
                key: ValueKey<String>('choix-classe-autre-$a'),
              ),
          ],
          Ecart.vXs,
          TexteSansCoupure(k.refusSuite(prenom: _prenom), style: muet),
        ],
      ],
    );
  }
}
