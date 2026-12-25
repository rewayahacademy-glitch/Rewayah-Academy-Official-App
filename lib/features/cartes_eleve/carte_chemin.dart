// « Le chemin » : ou en est l'eleve, sous le rendez-vous (pilote, 24/12/2026,
// images de la PR 1072). Les sourates des bases validees, une par une et dans
// l'ordre du programme ; avant elles, les etapes. Rien n'est calcule ici : le
// serveur dit ce qui est valide (`ma_progression`). Jamais une date, un score
// ni un autre eleve.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/elision.dart';
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/suivi/ma_progression.dart';
import '../../core/suivi/texte_programme.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';

/// Ce qui est a venir : l'accent, tres clair, sur les deux fonds.
const double _paleur = 0.18;

/// Vrai quand la carte du chemin a quelque chose a montrer.
bool cheminAMontrer(MaProgression? p) =>
    p != null && (_parSourates(p) || _etapeEnCours(p) != null);

/// Les sourates se montrent des que l'eleve en a valide une, ou quand il est
/// a la derniere etape des bases, celle des sourates.
bool _parSourates(MaProgression p) =>
    p.chemin.isNotEmpty &&
    (p.chemin.any((SourateDuChemin s) => s.validee) ||
        (p.cycle.isNotEmpty && p.cycle.last.statut == StatutEtape.enCours));

EtapeDuCycle? _etapeEnCours(MaProgression p) =>
    p.suivi?.enAttenteEntretien ?? true
    ? null
    : p.cycle
          .where((EtapeDuCycle e) => e.statut == StatutEtape.enCours)
          .firstOrNull;

/// La carte du chemin de [eleveId], ou rien.
class CarteChemin extends ConsumerWidget {
  /// Cree la carte pour l'eleve qui lit pour lui-meme, ou pour [prenom] quand
  /// son parent la lit.
  const CarteChemin({
    required this.eleveId,
    super.key,
    this.prenom,
    this.grille = false,
  }) : enfant = false,
       onOuvrir = null;

  /// La carte de l'enfant, sur son appareil : a « tu », les sourates en
  /// grand, et le Coran a ouvrir.
  const CarteChemin.enfant({required this.eleveId, super.key, this.onOuvrir})
    : enfant = true,
      grille = true,
      prenom = null;

  /// La carte (tests).
  static const Key cleCarte = ValueKey<String>('carte-chemin');

  /// L'eleve.
  final String eleveId;

  /// Le prenom de l'enfant, chez son parent.
  final String? prenom;

  /// Les sourates en rangs, a cote du rendez-vous sur ordinateur ; sinon sur
  /// une ligne.
  final bool grille;

  /// L'enfant sur son appareil.
  final bool enfant;

  /// Ouvre le Coran a la page de la prochaine sourate.
  final ValueChanged<SourateDuChemin>? onOuvrir;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final MaProgression? p = ref.watch(maProgressionProvider(eleveId)).value;
    if (!cheminAMontrer(p)) return const SizedBox.shrink();
    return AppCard(
      key: cleCarte,
      child: _parSourates(p!)
          ? (enfant
                ? _SouratesEnfant(chemin: p.chemin, onOuvrir: onOuvrir)
                : _Sourates(
                    chemin: p.chemin,
                    surtitre: _surtitre,
                    grille: grille,
                  ))
          : _Etapes(cycle: p.cycle, surtitre: _surtitre),
    );
  }

  String get _surtitre {
    final c = t.cartesEleve;
    if (enfant) return c.tonChemin;
    final String? nom = prenom;
    return nom == null ? c.votreChemin : c.cheminDe(dePrenom: deDevant(nom));
  }
}

TextStyle _discret(BuildContext context) =>
    AppPalette.of(context).inkMuted
        .applyTo(Theme.of(context).textTheme.bodyMedium ?? const TextStyle());

/// Un titre sous son surtitre, et un nombre au bord de fin.
class _Tete extends StatelessWidget {
  const _Tete({required this.surtitre, required this.titre, this.nombre});

  final String surtitre;
  final String titre;
  final Widget? nombre;

  @override
  Widget build(BuildContext context) => Row(
    children: <Widget>[
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(surtitre, style: _discret(context)),
            Semantics(
              header: true,
              child: Text(
                titre,
                style: AppPalette.of(context).inkStrong.applyTo(
                  Theme.of(context).textTheme.titleMedium ?? const TextStyle(),
                ),
              ),
            ),
          ],
        ),
      ),
      if (nombre case final Widget n) ...<Widget>[Ecart.hMd, n],
    ],
  );
}

/// Deux phrases aux deux bords d'une ligne ; la seconde passe dessous quand
/// elle ne tient pas.
class _Pied extends StatelessWidget {
  const _Pied({required this.debut, required this.fin});

  final String debut;
  final String? fin;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    spacing: AppSpacing.md,
    runSpacing: AppSpacing.xs,
    children: <Widget>[
      Text(debut, style: _discret(context)),
      if (fin case final String f)
        Text(
          f,
          style: AppPalette.of(context).inkStrong.applyTo(
            Theme.of(context).textTheme.titleSmall ?? const TextStyle(),
          ),
        ),
    ],
  );
}

class _Sourates extends StatelessWidget {
  const _Sourates({
    required this.chemin,
    required this.surtitre,
    required this.grille,
  });

  final List<SourateDuChemin> chemin;
  final String surtitre;
  final bool grille;

  @override
  Widget build(BuildContext context) {
    final c = t.cartesEleve;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final int validees = chemin.where((SourateDuChemin s) => s.validee).length;
    final SourateDuChemin? prochaine = prochaineSourate(chemin);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _Tete(
          surtitre: surtitre,
          titre: c.sourates(total: chemin.length),
          nombre: ExcludeSemantics(
            child: Text.rich(
              TextSpan(
                text: '$validees ',
                style: palette.inkStrong.applyTo(
                  AppTypography.tabulaire(
                    textes.titleLarge ?? const TextStyle(),
                  ),
                ),
                children: <InlineSpan>[
                  TextSpan(
                    text: c.sur(total: chemin.length),
                    style: _discret(context),
                  ),
                ],
              ),
            ),
          ),
        ),
        Ecart.vLg,
        ExcludeSemantics(
          child: grille
              ? _Rangs(chemin: chemin, prochaine: prochaine)
              : _Ligne(chemin: chemin, prochaine: prochaine),
        ),
        Ecart.vLg,
        _Pied(
          debut: c.validees(n: validees),
          fin: prochaine == null
              ? null
              : c.prochaine(sourate: isolerSens(prochaine.nomAffiche)),
        ),
      ],
    );
  }
}

/// Un rond : valide (plein), la prochaine (cercle), ou a venir (pale).
class _Rond extends StatelessWidget {
  const _Rond({
    required this.sourate,
    required this.prochaine,
    required this.diametre,
    this.numero,
  });

  final SourateDuChemin sourate;
  final bool prochaine;
  final double diametre;
  final int? numero;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final Color accent = palette.inkAccent.applyTo(const TextStyle()).color!;
    final TextStyle style =
        Theme.of(context).textTheme.titleSmall ?? const TextStyle();
    return SizedBox.square(
      dimension: diametre,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: sourate.validee
              ? accent
              : prochaine
              ? null
              : accent.withValues(alpha: _paleur),
          border: prochaine
              ? Border.all(color: accent, width: AppSpacing.xs)
              : null,
        ),
        child: numero == null
            ? null
            : Center(
                child: Text(
                  '$numero',
                  textScaler: TextScaler.noScaling,
                  style: sourate.validee
                      ? palette.surfacePrimary.applyTo(style)
                      : (prochaine ? palette.inkStrong : palette.inkMuted)
                            .applyTo(style),
                ),
              ),
      ),
    );
  }
}

/// Toutes les sourates sur une ligne, la prochaine plus grande.
class _Ligne extends StatelessWidget {
  const _Ligne({required this.chemin, required this.prochaine});

  final List<SourateDuChemin> chemin;
  final SourateDuChemin? prochaine;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext _, BoxConstraints contraintes) {
      // Le petit rond suit la place : jamais un debordement a 320.
      final double petit = (contraintes.maxWidth / (chemin.length * 1.6 + 1))
          .clamp(AppSpacing.xs, AppSpacing.md);
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          for (final SourateDuChemin s in chemin)
            _Rond(
              sourate: s,
              prochaine: s == prochaine,
              diametre: s == prochaine ? petit * 2 : petit,
            ),
        ],
      );
    },
  );
}

/// Les sourates en rangs de six.
class _Rangs extends StatelessWidget {
  const _Rangs({
    required this.chemin,
    required this.prochaine,
    this.numeros = false,
  });

  static const int _parRang = 6;

  final List<SourateDuChemin> chemin;
  final SourateDuChemin? prochaine;
  final bool numeros;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext _, BoxConstraints contraintes) {
      final double rond =
          ((contraintes.maxWidth - (_parRang - 1) * AppSpacing.sm) / _parRang)
              .clamp(AppSpacing.xl, AppSpacing.section);
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (int r = 0; r * _parRang < chemin.length; r++) ...<Widget>[
            if (r > 0) Ecart.vMd,
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                for (int i = r * _parRang; i < (r + 1) * _parRang; i++)
                  if (i < chemin.length)
                    _Rond(
                      sourate: chemin[i],
                      prochaine: chemin[i] == prochaine,
                      diametre: rond,
                      numero: numeros ? i + 1 : null,
                    )
                  else
                    SizedBox.square(dimension: rond),
              ],
            ),
          ],
        ],
      );
    },
  );
}

class _SouratesEnfant extends StatelessWidget {
  const _SouratesEnfant({required this.chemin, required this.onOuvrir});

  final List<SourateDuChemin> chemin;
  final ValueChanged<SourateDuChemin>? onOuvrir;

  @override
  Widget build(BuildContext context) {
    final c = t.cartesEleve;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final int validees = chemin.where((SourateDuChemin s) => s.validee).length;
    final SourateDuChemin? prochaine = prochaineSourate(chemin);
    final ValueChanged<SourateDuChemin>? ouvrir = onOuvrir;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Semantics(
          header: true,
          child: Text(
            validees == 0 ? c.tesSourates : c.tuAsValide(n: validees),
            style: palette.inkStrong.applyTo(
              textes.titleMedium ?? const TextStyle(),
            ),
          ),
        ),
        Ecart.vLg,
        ExcludeSemantics(
          child: _Rangs(chemin: chemin, prochaine: prochaine, numeros: true),
        ),
        if (prochaine != null) ...<Widget>[
          Ecart.vLg,
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.sm,
            children: <Widget>[
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(c.laProchaine, style: _discret(context)),
                  Text(
                    isolerSens(prochaine.nomAffiche),
                    style: palette.inkStrong.applyTo(
                      textes.titleMedium ?? const TextStyle(),
                    ),
                  ),
                ],
              ),
              if (ouvrir != null)
                IntrinsicWidth(
                  child: ActionPrincipale(
                    key: const ValueKey<String>('chemin-ouvrir'),
                    libelle: c.ouvrir,
                    libelleSemantique: c.ouvrirSourate(
                      sourate: isolerSens(prochaine.nomAffiche),
                    ),
                    niveau: NiveauAction.secondaire,
                    pleineLargeur: false,
                    onPress: () => ouvrir(prochaine),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Les etapes des bases, quand aucune sourate n'est encore validee.
class _Etapes extends StatelessWidget {
  const _Etapes({required this.cycle, required this.surtitre});

  final List<EtapeDuCycle> cycle;
  final String surtitre;

  @override
  Widget build(BuildContext context) {
    final c = t.cartesEleve;
    final AppPalette palette = AppPalette.of(context);
    final Color accent = palette.inkAccent.applyTo(const TextStyle()).color!;
    final int rang = cycle.indexWhere(
      (EtapeDuCycle e) => e.statut == StatutEtape.enCours,
    );
    final EtapeDuCycle? suivante = rang + 1 < cycle.length
        ? cycle[rang + 1]
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _Tete(
          surtitre: surtitre,
          titre: isolerSens(texteProgramme(cycle[rang].nom)),
        ),
        Ecart.vLg,
        ExcludeSemantics(
          child: Row(
            children: <Widget>[
              for (final (int i, EtapeDuCycle e) in cycle.indexed) ...<Widget>[
                if (i > 0) Ecart.hSm,
                Expanded(
                  child: SizedBox(
                    height: AppSpacing.sm,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: AppRadius.arrondiFull,
                        color: switch (e.statut) {
                          StatutEtape.franchie => accent,
                          StatutEtape.enCours => accent.withValues(alpha: 0.5),
                          StatutEtape.aVenir => accent.withValues(
                            alpha: _paleur,
                          ),
                        },
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        Ecart.vMd,
        _Pied(
          debut: c.etapeSur(n: rang + 1, total: cycle.length),
          fin: suivante == null
              ? null
              : c.ensuite(etape: isolerSens(texteProgramme(suivante.nom))),
        ),
      ],
    );
  }
}
