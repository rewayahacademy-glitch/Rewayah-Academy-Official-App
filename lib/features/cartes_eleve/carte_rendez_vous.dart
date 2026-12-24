// « Le rendez-vous » : la carte de l'eleve adulte et du parent (pilote,
// 24/12/2026, images de la PR 1072). L'heure d'abord, l'enseignant ensuite,
// puis la page ou l'on reprend et la seule chose a revoir. Une ligne sans
// donnee n'est pas rendue : la carte n'invente rien.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/coran/pages_depart_sourates.dart';
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/suivi/ma_progression.dart';
import '../../core/tc_bibliotheque/couverture_ressource.dart';
import '../../core/tc_groupe/group_home_vm.dart' show SlotAction;
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/tc_outils/intention_pedagogique.dart';
import '../../core/tc_parcours/libelles_parcours.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/carte_groupee.dart' show FiletCarte;
import '../../core/widgets/lien_fleche.dart';
import '../tc_catalogue/vignette_ressource.dart';

/// « lundi » ecrit en tete de ligne : « Lundi ».
String _enTete(String mot) =>
    mot.isEmpty ? mot : mot[0].toUpperCase() + mot.substring(1);

/// L'heure du cours en grand, et dans combien de temps ; puis, discrete,
/// l'heure de La Mecque. Tout est a l'heure de la personne.
class EnTeteRendezVous extends StatelessWidget {
  /// Cree l'en-tete.
  const EnTeteRendezVous({
    required this.surtitre,
    required this.debutUtc,
    required this.maintenantUtc,
    required this.heure,
    super.key,
    this.annulee = false,
    this.finie = false,
    this.focusNode,
  });

  /// L'heure ou le jour, en grand (tests).
  static const Key heureKey = ValueKey<String>('rendez-vous-heure');

  /// « An-Nour · Sayyid Idris ».
  final String surtitre;

  /// Le debut du cours.
  final DateTime debutUtc;

  /// L'heure du debut chez la personne, telle que le serveur la rend.
  final String heure;

  /// L'instant du serveur ; nul : aucun compte a rebours n'est dit.
  final DateTime? maintenantUtc;

  /// Le cours est annule : l'heure est barree.
  final bool annulee;

  /// Le cours est fini : plus aucune duree.
  final bool finie;

  /// Recoit le focus quand « Rejoindre » disparait.
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final TextDirection sens = Directionality.of(context);
    final c = t.cartesEleve;
    final DateTime debut = chezMoi(debutUtc);
    final DateTime? ici = maintenantUtc == null
        ? null
        : chezMoi(maintenantUtc!);
    final int jours = ici == null
        ? 0
        : DateTime.utc(
            debut.year,
            debut.month,
            debut.day,
          ).difference(DateTime.utc(ici.year, ici.month, ici.day)).inDays;
    final bool aujourdhui = ici != null && jours == 0;
    final String grand = aujourdhui
        ? heure
        : LibellesGroupe.insecable(
            jours == 1
                ? c.demainA(heure: heure)
                : c.jourA(
                    jour: _enTete(
                      ici != null && jours > 1 && jours < 7
                          ? t.disponibilites.joursLongs[debut.weekday - 1]
                          : t.historiqueSeances.date(
                              jour: t
                                  .disponibilites
                                  .joursLongs[debut.weekday - 1],
                              numero: '${debut.day}',
                              mois: t.commun.dates.mois[debut.month - 1],
                            ),
                    ),
                    heure: heure,
                  ),
          );
    final String? reste = annulee || finie || ici == null || jours == 1
        ? null
        : _reste(ici, debut, jours);
    final String? mecque = heureMecqueSiDifferente(debutUtc);
    final TextStyle chiffres =
        (aujourdhui ? textes.displayMedium : textes.headlineSmall) ??
        const TextStyle();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          surtitre,
          style: palette.inkMuted.applyTo(
            textes.bodyLarge ?? const TextStyle(),
          ),
        ),
        Ecart.vXs,
        Focus(
          focusNode: focusNode,
          child: Semantics(
            header: true,
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: AppSpacing.md,
              children: <Widget>[
                Text(
                  isolerDansInterface(grand, sens),
                  key: heureKey,
                  style: (annulee ? palette.inkMuted : palette.inkStrong)
                      .applyTo(chiffres)
                      .copyWith(
                        decoration: annulee ? TextDecoration.lineThrough : null,
                      ),
                ),
                if (reste != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                    child: Text(
                      reste,
                      style: palette.inkAccent.applyTo(
                        textes.titleMedium ?? const TextStyle(),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (mecque != null && !annulee)
          Text(
            c.aLaMecque(heure: mecque),
            style: palette.inkMuted.applyTo(
              textes.bodySmall ?? const TextStyle(),
            ),
          ),
      ],
    );
  }

  static String _reste(DateTime ici, DateTime debut, int jours) {
    final c = t.cartesEleve;
    if (jours > 1) return c.dansJours(n: jours);
    final int secondes = debut.difference(ici).inSeconds;
    if (secondes <= -60) return c.depuis(n: -secondes ~/ 60);
    if (secondes <= 0) return c.maintenant;
    final int minutes = (secondes / 60).ceil();
    if (minutes < 60) return c.dansMinutes(n: minutes);
    return LibellesGroupe.insecable(
      c.dansHeures(
        heures: minutes ~/ 60,
        minutes: (minutes % 60).toString().padLeft(2, '0'),
      ),
    );
  }
}

/// Une chose a savoir avant le cours, et le lien qui y mene.
@immutable
class LigneRendezVous {
  /// Cree la ligne.
  const LigneRendezVous({
    required this.cle,
    required this.titre,
    required this.valeur,
    this.detail,
    this.pastille,
    this.couverture = false,
    this.lien,
    this.libelleLecteur,
    this.onLien,
  });

  /// La cle de la ligne (tests).
  final String cle;

  /// « On reprend ».
  final String titre;

  /// « Page 602 ».
  final String valeur;

  /// « Quraych ».
  final String? detail;

  /// Une pastille devant le titre.
  final Widget? pastille;

  /// La couverture du Coran devant la ligne.
  final bool couverture;

  /// « Ouvrir la page » ; nul : aucun lien.
  final String? lien;

  /// Ce que le lecteur d'ecran dit du lien.
  final String? libelleLecteur;

  /// La destination du lien.
  final VoidCallback? onLien;
}

/// La page ou l'on reprend et le nom de sa sourate ; nulle quand le serveur
/// n'en rend pas.
({int page, String? sourate})? repriseDe(MaProgression? progression) {
  final int? page = progression?.suivi?.pageReprise;
  if (page == null) return null;
  // La sourate qui commence sur cette page, sinon celle qui s'y poursuit.
  final int commence = pagesDeDepartDesSourates.indexOf(page);
  final int numero = commence >= 0
      ? commence + 1
      : pagesDeDepartDesSourates.lastIndexWhere((int p) => p < page) + 1;
  return (
    page: page,
    sourate: progression!.chemin
        .where((SourateDuChemin s) => s.numero == numero)
        .firstOrNull
        ?.nomAffiche,
  );
}

/// « On reprend · Page 602 · Quraych », avec la couverture du Coran ; nulle
/// sans page.
LigneRendezVous? ligneReprise(
  MaProgression? progression, {
  required ValueChanged<int> onPage,
}) {
  final ({int page, String? sourate})? r = repriseDe(progression);
  if (r == null) return null;
  final c = t.cartesEleve;
  return LigneRendezVous(
    cle: 'reprise',
    titre: c.onReprend,
    valeur: c.page(page: r.page),
    detail: r.sourate,
    couverture: true,
    lien: c.ouvrirPage,
    libelleLecteur: c.ouvrirPageLecteur(page: r.page),
    onLien: () => onPage(r.page),
  );
}

/// Le premier travail donne par l'enseignant, ou nul. « Reprendre le cours »
/// n'en est pas un : la page de reprise a deja sa ligne.
SlotAction? premierTravail(List<SlotAction>? actions) =>
    actions?.where((SlotAction a) => a.intention != null).firstOrNull;

/// « À revoir avant le cours · Al-Mâ'ûn, versets 1 à 7 ». Chez le parent
/// ([ensemble]) : « À revoir ensemble avant le cours ».
LigneRendezVous ligneTravail(
  SlotAction travail, {
  required VoidCallback? onReviser,
  bool ensemble = false,
}) {
  final c = t.cartesEleve;
  final IntentionPedagogique intention = travail.intention!;
  final String mot = libelleIntentionParcours(intention);
  // Le libelle du travail commence par son intention, que le titre dit deja.
  final String debut = '$mot : ';
  return LigneRendezVous(
    cle: 'travail',
    titre: intention == IntentionPedagogique.pourEvaluation
        ? mot
        : ensemble
        ? c.ensemble(intention: mot)
        : c.avantLeCours(intention: mot),
    valeur: travail.libelle.startsWith(debut)
        ? travail.libelle.substring(debut.length)
        : travail.libelle,
    lien: c.reviser,
    onLien: onReviser,
  );
}

/// Les lignes de la carte : l'une sous l'autre avec un filet, ou cote a cote
/// quand chacune garde de quoi se lire.
class LignesRendezVous extends StatelessWidget {
  /// Cree les lignes.
  const LignesRendezVous({required this.lignes, super.key});

  /// Largeur minimale d'une ligne posee a cote d'une autre (texte a 100 %).
  static const double largeurMin = 260;

  /// Largeur minimale pour poser le lien a cote des mots, sans en couper un.
  static const double largeurLien = 290;

  /// Les lignes, dans l'ordre.
  final List<LigneRendezVous> lignes;

  @override
  Widget build(BuildContext context) {
    if (lignes.isEmpty) return const SizedBox.shrink();
    final AppPalette palette = AppPalette.of(context);
    final double echelle = math.max(
      1,
      MediaQuery.textScalerOf(context).scale(1),
    );
    return LayoutBuilder(
      builder: (BuildContext _, BoxConstraints contraintes) {
        final bool coteACote =
            lignes.length == 2 &&
            (contraintes.maxWidth - AppSpacing.lg) / 2 >= largeurMin * echelle;
        if (!coteACote) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              for (final LigneRendezVous l in lignes) ...<Widget>[
                Ecart.vLg,
                const FiletCarte(),
                Ecart.vLg,
                _Ligne(
                  ligne: l,
                  lienDessous: contraintes.maxWidth < largeurLien * echelle,
                ),
              ],
            ],
          );
        }
        return Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xl),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (final (int i, LigneRendezVous l)
                    in lignes.indexed) ...<Widget>[
                  if (i > 0) Ecart.hLg,
                  Expanded(
                    child: DecoratedBox(
                      decoration: palette.surfaceSunken.decoration(
                        borderRadius: AppRadius.arrondiMd,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: _Ligne(ligne: l, lienDessous: true),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Ligne extends StatelessWidget {
  const _Ligne({required this.ligne, this.lienDessous = false});

  final LigneRendezVous ligne;
  final bool lienDessous;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final TextDirection sens = Directionality.of(context);
    final TextStyle discret = palette.inkMuted.applyTo(
      textes.bodyMedium ?? const TextStyle(),
    );
    final Widget mots = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            ?ligne.pastille,
            Text(ligne.titre, style: discret),
          ],
        ),
        Text(
          isolerSiAutreSens(ligne.valeur, sens),
          style: palette.inkStrong.applyTo(
            textes.titleMedium ?? const TextStyle(),
          ),
        ),
        if (ligne.detail case final String detail)
          Text(isolerSiAutreSens(detail, sens), style: discret),
      ],
    );
    final VoidCallback? ouvrir = ligne.onLien;
    final Widget? lien = ouvrir == null || ligne.lien == null
        ? null
        : LienFleche(
            libelle: ligne.lien!,
            libelleSemantique: ligne.libelleLecteur,
            fleche: false,
            annonceLien: true,
            alignerEnDebut: lienDessous,
            onPress: ouvrir,
          );
    return Row(
      key: ValueKey<String>('rendez-vous-${ligne.cle}'),
      crossAxisAlignment: lienDessous
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      children: <Widget>[
        if (ligne.couverture) ...<Widget>[
          SizedBox(
            width: AppSpacing.respiration,
            child: VignetteRessource(
              couverture: CouvertureRessource.coran(''),
              compacte: true,
            ),
          ),
          Ecart.hLg,
        ],
        Expanded(
          child: lienDessous && lien != null
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[mots, lien],
                )
              : mots,
        ),
        if (!lienDessous && lien != null) ...<Widget>[Ecart.hMd, lien],
      ],
    );
  }
}
