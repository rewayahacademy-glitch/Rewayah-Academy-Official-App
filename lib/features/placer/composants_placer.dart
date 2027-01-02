/// Les composants du placement, les memes pour la direction, l'enseignant et la
/// famille : un visage et son nom, les heures chez chacun, une journee.
library;

import 'package:flutter/material.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/placer/modele_placer.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/avatar_tile.dart' show AppAvatar;
import '../../core/widgets/filter_pill.dart';
import '../../core/widgets/rangee_filtres.dart';
import '../foyer/photo_eleve.dart';
import '../parcours_offres/libelles_vitrine.dart' show majuscule;
import 'phrases_placer.dart';

/// Un visage, un nom, une ligne.
class TetePersonne extends StatelessWidget {
  const TetePersonne({
    required this.personne,
    required this.titre,
    super.key,
    this.ligne,
    this.diametre = AppAvatar.grand,
  });

  final PersonnePlacer personne;
  final String titre;
  final String? ligne;
  final double diametre;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final String? l = ligne;
    return Row(
      children: <Widget>[
        ExcludeSemantics(
          child: PhotoEleve(
            prenom: personne.prenom,
            cleAvatar: null,
            personneId: personne.id.isEmpty ? null : personne.id,
            diametre: diametre,
            teinte: palette.teintePersonne(personne.id),
          ),
        ),
        Ecart.hMd,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TexteSansCoupure(
                titre,
                style: palette.inkStrong.applyTo(
                  textes.titleSmall ?? const TextStyle(),
                ),
              ),
              if (l != null && l.isNotEmpty)
                TexteSansCoupure(l, style: texteDoux(context)),
            ],
          ),
        ),
      ],
    );
  }
}

/// Une classe qui attend son enseignant : on parle de ses eleves. Un seul :
/// son visage et son prenom ; plusieurs : les visages et le nom de la classe.
class TeteClasse extends StatelessWidget {
  const TeteClasse({required this.classe, super.key, this.ligne});

  final ClasseEnAttente classe;
  final String? ligne;

  @override
  Widget build(BuildContext context) => classe.eleves.length == 1
      ? TetePersonne(
          personne: classe.eleves.single,
          titre: t.placer.famille.attend(prenom: classe.eleves.single.prenom),
          ligne: ligne,
        )
      : TetePersonnes(
          personnes: classe.eleves,
          titre: t.placer.classeAttend(classe: classe.libelle),
          ligne: ligne,
        );
}

/// Plusieurs visages, un titre, leurs prenoms.
class TetePersonnes extends StatelessWidget {
  const TetePersonnes({
    required this.personnes,
    required this.titre,
    super.key,
    this.ligne,
    this.prenoms = true,
  });

  final List<PersonnePlacer> personnes;
  final String titre;
  final String? ligne;

  /// Faux quand [titre] porte deja les prenoms.
  final bool prenoms;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final String? l = ligne;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ExcludeSemantics(
          child: Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: <Widget>[
              for (final PersonnePlacer p in personnes)
                PhotoEleve(
                  prenom: p.prenom,
                  cleAvatar: null,
                  personneId: p.id,
                  diametre: AppAvatar.moyen,
                  teinte: palette.teintePersonne(p.id),
                ),
            ],
          ),
        ),
        Ecart.vSm,
        PhrasePlacer(titre, forte: true),
        if (prenoms)
          TexteSansCoupure(
            personnes
                .map((PersonnePlacer p) => p.prenom)
                .join(t.vitrine.virgule),
            style: texteDoux(context),
          ),
        if (l != null && l.isNotEmpty)
          TexteSansCoupure(l, style: texteDoux(context)),
      ],
    );
  }
}

/// Le texte secondaire d'une carte.
TextStyle texteDoux(BuildContext context) {
  final AppPalette palette = AppPalette.of(context);
  return palette
      .encreSecondaireSur(palette.surfaceRaised)
      .applyTo(Theme.of(context).textTheme.bodyMedium ?? const TextStyle());
}

/// Une phrase : neutre, bonne nouvelle, attention ou empechement.
class PhrasePlacer extends StatelessWidget {
  const PhrasePlacer(this.texte, {super.key, this.encre, this.forte = false});

  final String texte;
  final AppInkColor? encre;
  final bool forte;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    return TexteSansCoupure(
      texte,
      style: (encre ?? AppPalette.of(context).inkStrong).applyTo(
        (forte ? textes.titleSmall : textes.bodyMedium) ?? const TextStyle(),
      ),
    );
  }
}

/// Les memes cours, a l'heure de deux villes, cote a cote.
class DeuxHeures extends StatelessWidget {
  const DeuxHeures({
    required this.ici,
    required this.heuresIci,
    required this.labas,
    required this.heuresLabas,
    super.key,
    this.joursDits = false,
  });

  final String ici;
  final List<HeureCours> heuresIci;
  final String labas;
  final List<HeureCours> heuresLabas;

  /// Vrai pour deux horaires differents : chaque case dit ses jours.
  final bool joursDits;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints c) {
      final bool empilees =
          c.maxWidth / MediaQuery.textScalerOf(context).scale(1) < 260;
      final Widget a = _CaseHeure(
        libelle: ici,
        heures: heuresIci,
        joursDits: joursDits,
      );
      final Widget b = _CaseHeure(
        libelle: labas,
        heures: heuresLabas,
        // Passe minuit, ce n'est plus le meme jour la-bas : on le dit.
        joursDits: joursDits || joursDe(heuresIci) != joursDe(heuresLabas),
      );
      return empilees
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[a, Ecart.vSm, b],
            )
          : IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Expanded(child: a),
                  Ecart.hSm,
                  Expanded(child: b),
                ],
              ),
            );
    },
  );
}

class _CaseHeure extends StatelessWidget {
  const _CaseHeure({
    required this.libelle,
    required this.heures,
    this.joursDits = false,
  });

  final String libelle;
  final List<HeureCours> heures;
  final bool joursDits;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle petit = palette
        .encreSecondaireSur(palette.surfaceSunken)
        .applyTo(textes.bodySmall ?? const TextStyle());
    final bool une = memeHeure(heures);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surfaceSunken.background,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TexteSansCoupure(libelle, style: petit),
            if (une)
              TexteSansCoupure(
                heureDe(heures.first),
                style: palette.inkStrong.applyTo(
                  textes.titleMedium ?? const TextStyle(),
                ),
              )
            else
              for (final HeureCours h in heures)
                TexteSansCoupure(
                  '${majuscule(t.disponibilites.joursLongs[(h.jour - 1) % 7])} ${heureDe(h)}',
                  style: palette.inkStrong.applyTo(
                    textes.titleSmall ?? const TextStyle(),
                  ),
                ),
            if (une && joursDits)
              TexteSansCoupure(joursDe(heures), style: petit),
          ],
        ),
      ),
    );
  }
}

/// La journee d'un enseignant, jour par jour, l'eleve propose dedans.
class JourneeAvecEleve extends StatefulWidget {
  const JourneeAvecEleve({
    required this.jours,
    required this.siAccepte,
    super.key,
    this.finDite = false,
  });

  final List<JourJournee> jours;

  /// « Si Salma accepte », « Si vous acceptez ».
  final String siAccepte;

  /// Vrai pour l'enseignant : « Vous finissez a 22 h 15. »
  final bool finDite;

  @override
  State<JourneeAvecEleve> createState() => _EtatJournee();
}

class _EtatJournee extends State<JourneeAvecEleve> {
  int _choisi = 0;

  @override
  Widget build(BuildContext context) {
    if (widget.jours.isEmpty) return const SizedBox.shrink();
    final JourJournee jour =
        widget.jours[_choisi.clamp(0, widget.jours.length - 1)];
    final AppPalette palette = AppPalette.of(context);
    final int? libre = jour.libreJusqua;
    final List<Widget> lignes = <Widget>[];
    for (final (int i, CoursJournee c) in jour.cours.indexed) {
      if (i > 0) {
        final int trou = c.debut - jour.cours[i - 1].fin;
        if (trou > 0) {
          lignes.add(_Entre(minutes: trou, long: trou > jour.attenteLongue));
        }
      }
      lignes.add(_Cours(cours: c, siAccepte: widget.siAccepte));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (widget.jours.length > 1) ...<Widget>[
          RangeeFiltres(
            replier: false,
            filtres: <Widget>[
              for (final (int i, JourJournee j) in widget.jours.indexed)
                FilterPill(
                  key: ValueKey<String>('placer-jour-${j.jour}'),
                  libelle: majuscule(
                    t.disponibilites.joursLongs[(j.jour - 1) % 7],
                  ),
                  retenue: i == _choisi,
                  onPress: () => setState(() => _choisi = i),
                ),
            ],
          ),
          Ecart.vLg,
        ],
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              ...lignes,
              if (libre != null && !widget.finDite)
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    start: _Cours.retrait,
                    top: AppSpacing.sm,
                  ),
                  child: TexteSansCoupure(
                    t.placer.journee.libre(heure: heureMinutes(libre)),
                    style: texteDoux(context),
                  ),
                ),
            ],
          ),
        ),
        if (widget.finDite && jour.cours.isNotEmpty) ...<Widget>[
          Ecart.vLg,
          TexteSansCoupure(
            t.placer.journee.finissez(heure: heureMinutes(jour.cours.last.fin)),
            style: palette.inkStrong.applyTo(
              Theme.of(context).textTheme.titleSmall ?? const TextStyle(),
            ),
          ),
        ],
      ],
    );
  }
}

class _Cours extends StatelessWidget {
  const _Cours({required this.cours, required this.siAccepte});

  /// La colonne de l'heure.
  static const double largeurHeure = 76;

  /// Le retrait de ce qui s'ecrit entre deux cours.
  static const double retrait = largeurHeure;

  final CoursJournee cours;
  final String siAccepte;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final bool neuf = cours.nouveau;
    final AppColorPair fond = neuf ? palette.washAccent : palette.surfaceRaised;
    final String noms = cours.eleves
        .map((PersonnePlacer e) => e.prenom)
        .join(t.vitrine.virgule);
    final double facteur = MediaQuery.textScalerOf(context).scale(1);
    return MergeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: neuf ? fond.background : null,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(
            vertical: AppSpacing.sm,
            horizontal: neuf ? AppSpacing.sm : 0,
          ),
          child: Row(
            children: <Widget>[
              SizedBox(
                width: (largeurHeure - (neuf ? AppSpacing.sm : 0)) * facteur,
                child: TexteSansCoupure(
                  heureMinutes(cours.debut),
                  style: AppInkColor(fond.onBackground)
                      .applyTo(textes.titleSmall ?? const TextStyle()),
                ),
              ),
              if (cours.eleves.length == 1) ...<Widget>[
                ExcludeSemantics(
                  child: PhotoEleve(
                    prenom: cours.eleves.first.prenom,
                    cleAvatar: null,
                    personneId: cours.eleves.first.id,
                    diametre: AppAvatar.moyen,
                    teinte: palette.teintePersonne(cours.eleves.first.id),
                  ),
                ),
                Ecart.hMd,
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    TexteSansCoupure(
                      noms.isEmpty ? cours.classe ?? '' : noms,
                      style: AppInkColor(fond.onBackground)
                          .applyTo(textes.titleSmall ?? const TextStyle()),
                    ),
                    TexteSansCoupure(
                      neuf
                          ? siAccepte
                          : t.placer.jusqua(heure: heureMinutes(cours.fin)),
                      style: palette
                          .encreSecondaireSur(fond)
                          .applyTo(textes.bodyMedium ?? const TextStyle()),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ce qu'il y a entre deux cours : une pause, ou une longue attente qui se
/// voit a sa taille et a sa couleur.
class _Entre extends StatelessWidget {
  const _Entre({required this.minutes, required this.long});

  final int minutes;
  final bool long;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final String duree = dureeMinutes(minutes);
    final EdgeInsetsGeometry marge = EdgeInsetsDirectional.only(
      start: _Cours.retrait * MediaQuery.textScalerOf(context).scale(1),
      top: AppSpacing.xs,
      bottom: AppSpacing.xs,
    );
    if (!long) {
      return Padding(
        padding: marge,
        child: TexteSansCoupure(
          t.placer.journee.pause(duree: duree),
          style: texteDoux(context),
        ),
      );
    }
    return Padding(
      padding: marge,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.washWarning.background,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.xl,
          ),
          child: TexteSansCoupure(
            t.placer.journee.sansCours(duree: duree),
            style: AppInkColor(palette.washWarning.onBackground).applyTo(
              Theme.of(context).textTheme.titleSmall ?? const TextStyle(),
            ),
          ),
        ),
      ),
    );
  }
}

/// Des cartes cote a cote quand la largeur le permet, jamais une carte de
/// telephone etiree sur un ordinateur.
class EnColonnes extends StatelessWidget {
  const EnColonnes({
    required this.enfants,
    required this.largeurCarte,
    super.key,
    this.maximum = 3,
  });

  final List<Widget> enfants;
  final double largeurCarte;
  final int maximum;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints c) {
      final double facteur = MediaQuery.textScalerOf(context).scale(1);
      final int n =
          ((c.maxWidth + AppSpacing.lg) /
                  (largeurCarte * facteur + AppSpacing.lg))
              .floor()
              .clamp(1, maximum);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (int i = 0; i < enfants.length; i += n) ...<Widget>[
            if (i > 0) Ecart.vLg,
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                for (int k = 0; k < n; k++) ...<Widget>[
                  if (k > 0) Ecart.hLg,
                  Expanded(
                    child: i + k < enfants.length
                        ? enfants[i + k]
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ],
        ],
      );
    },
  );
}
