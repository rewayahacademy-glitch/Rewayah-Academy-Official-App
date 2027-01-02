/// « En ce moment » : les cours qui se tiennent, ceux qui ont besoin de la
/// direction d'abord, en grand ; les autres en petites cartes, cinquante sur un
/// ecran d'ordinateur. Une seule source, `cours_en_ce_moment`, et les memes phrases
/// que la carte et la salle.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/cours_direct/cours_direct.dart';
import '../../core/gestion_eleves/lecture_classes.dart';
import '../../core/gestion_eleves/modeles_classes.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/reseau/etat_sans_donnees.dart';
import '../../core/reseau/service_reseau.dart' show horsLigneProvider;
import '../../core/tc_groupe/libelles_tc_groupe.dart' show LibellesGroupe;
import '../../core/tc_horloge/creneau_chez_moi.dart' show maintenantDesCreneaux;
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/carte_groupee.dart' show FiletCarte;
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/pile_cartes.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import '../cours_direct/apercu_cours.dart';
import '../cours_direct/gestes_probleme.dart';
import '../cours_direct/textes_cours.dart';
import '../cours_direct/visages_cours.dart';
import '../semaine/modele_semaine.dart' show dansLaVille;

/// Le corps de « En ce moment ».
class EnCeMoment extends ConsumerStatefulWidget {
  /// Cree le corps.
  const EnCeMoment({this.fin, super.key});

  /// Au bout de la ligne du titre (la projection).
  final Widget? fin;

  /// La cle du titre.
  static const Key cleTitre = ValueKey<String>('moment-titre');

  /// La cle de la carte d'un cours.
  static Key cleCours(String seance) => ValueKey<String>('moment-$seance');

  /// La cle de la cause commune.
  static const Key cleCommun = ValueKey<String>('moment-commun');

  /// La cle de la phrase « le direct est coupe ».
  static const Key cleCoupe = ValueKey<String>('moment-coupe');

  @override
  ConsumerState<EnCeMoment> createState() => _EtatEnCeMoment();
}

class _EtatEnCeMoment extends ConsumerState<EnCeMoment> {
  /// Les minutes passent sur l'appareil, sans rien relire.
  Timer? _minute;

  @override
  void initState() {
    super.initState();
    _minute = Timer.periodic(const Duration(seconds: 15), (Timer _) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _minute?.cancel();
    super.dispose();
  }

  void _relire() => ref.invalidate(coursDirectProvider);

  @override
  Widget build(BuildContext context) {
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    return BlocAsynchrone<List<CoursDirect>>(
      valeur: ref.watch(coursDirectProvider(null)),
      squelette: const Skeleton.liste(lignes: 6),
      onReessayer: _relire,
      erreurVersEtat: (Object erreur, VoidCallback? reessayer) => horsLigne
          ? EtatSansDonnees(
              key: const ValueKey<String>('moment-sans-donnees'),
              quoi: t.admin.groupes.sansDonnees,
              onAction: reessayer,
            )
          : EtatSysteme(
              nature: NatureEtat.echecServeur,
              phrase: erreur is CoursRefuse
                  ? t.coursDirect.refus.interdit
                  : t.coursDirect.lecture,
              onAction: reessayer,
            ),
      construire: _contenu,
    );
  }

  Widget _contenu(List<CoursDirect> tous) {
    final m = t.coursDirect.moment;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final List<CoursDirect> enCours = <CoursDirect>[
      for (final CoursDirect c in tous)
        if (c.commence) c,
    ];
    // Un cours qui va commencer, et qui a deja besoin de vous, est en tete.
    final List<CoursDirect> besoin = <CoursDirect>[
      for (final CoursDirect c in tous)
        if (c.aBesoinDeVous) c,
    ];
    final List<CoursDirect> bien = <CoursDirect>[
      for (final CoursDirect c in enCours)
        if (!c.aBesoinDeVous) c,
    ];
    final List<CoursDirect> bientot = <CoursDirect>[
      for (final CoursDirect c in tous)
        if (!c.commence && !c.aBesoinDeVous) c,
    ];
    final CauseCommune? cause = tous
        .map((CoursDirect c) => c.causeCommune)
        .nonNulls
        .firstOrNull;
    final bool telephone = AppGabarit.de(context) == Gabarit.mobile;
    final TextStyle titre =
        (telephone ? textes.titleLarge : textes.headlineSmall) ??
        const TextStyle();
    final TextStyle soustitre = textes.titleMedium ?? const TextStyle();
    final TextStyle doux = palette.inkMuted.applyTo(
      textes.bodyMedium ?? const TextStyle(),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          spacing: AppSpacing.md,
          children: <Widget>[
            Expanded(
              child: Semantics(
                header: true,
                liveRegion: true,
                child: Wrap(
                  key: EnCeMoment.cleTitre,
                  spacing: AppSpacing.sm,
                  children: <Widget>[
                    Text(
                      enCours.isEmpty ? m.aucun : m.titre(n: enCours.length),
                      style: palette.inkStrong.applyTo(titre),
                    ),
                    if (besoin.isNotEmpty)
                      Text(
                        m.besoin(n: besoin.length),
                        style: palette.inkAlert.applyTo(titre),
                      )
                    else if (enCours.isNotEmpty)
                      Text(m.bien, style: palette.inkMuted.applyTo(titre)),
                  ],
                ),
              ),
            ),
            ?widget.fin,
          ],
        ),
        if (enCours.isEmpty && bientot.isEmpty) const _Prochain(),
        // Hors ligne, les cours affiches sont ceux de la derniere lecture.
        if ((ref.watch(horsLigneProvider).value ?? false) &&
            tous.isNotEmpty) ...<Widget>[
          Ecart.vXs,
          TexteSansCoupure(
            m.lu(heure: heureDuCours(tous.first.maintenant)),
            key: EnCeMoment.cleCoupe,
            style: doux,
          ),
        ] else if (!ref.watch(tempsReelCoursProvider)) ...<Widget>[
          Ecart.vXs,
          TexteSansCoupure(m.sansSignal, key: EnCeMoment.cleCoupe, style: doux),
        ],
        Ecart.vLg,
        if (cause != null) ...<Widget>[
          AppCard(
            key: EnCeMoment.cleCommun,
            surface: palette.washWarning,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(m.commun(n: '${cause.salles}'), style: textes.titleMedium),
                Ecart.vXs,
                Text(m.communDetail, style: textes.bodyMedium),
              ],
            ),
          ),
          Ecart.vLg,
        ],
        if (besoin.isNotEmpty) ...<Widget>[
          GrilleCartes(
            largeurMinimale: 290,
            colonnesMax: 4,
            children: <Widget>[
              for (final CoursDirect c in besoin)
                CarteBesoin(key: EnCeMoment.cleCours(c.seanceId), cours: c),
            ],
          ),
          Ecart.vXl,
        ],
        if (bien.isNotEmpty) ...<Widget>[
          if (telephone)
            _ListeTelephone(
              titre: besoin.isEmpty ? null : m.passentBien(n: bien.length),
              cours: bien,
            )
          else ...<Widget>[
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.lg,
              children: <Widget>[
                if (besoin.isNotEmpty)
                  Semantics(
                    header: true,
                    child: Text(
                      m.passentBien(n: bien.length),
                      style: soustitre,
                    ),
                  ),
                if (bientot.isNotEmpty)
                  Text(m.bientot(n: bientot.length), style: doux),
              ],
            ),
            if (besoin.isNotEmpty || bientot.isNotEmpty) Ecart.vMd,
            _Tuiles(cours: bien),
          ],
        ],
        if (bientot.isNotEmpty && (telephone || bien.isEmpty)) ...<Widget>[
          if (bien.isNotEmpty) Ecart.vLg,
          if (telephone)
            _ListeTelephone(titre: m.bientotTitre, cours: bientot)
          else ...<Widget>[
            Semantics(
              header: true,
              child: Text(m.bientotTitre, style: soustitre),
            ),
            Ecart.vMd,
            _Tuiles(cours: bientot),
          ],
        ],
      ],
    );
  }
}

/// « 17 min », ou l'heure de debut d'un cours a venir.
String _temps(CoursDirect c) => LibellesGroupe.insecable(
  c.termineTotLe != null
      ? t.coursDirect.moment.pastille.termine
      : c.commence
      ? t.coursDirect.moment.min(n: '${c.minutesRestantes}')
      : heureDuCours(c.debut),
);

void _ouvrir(BuildContext context, CoursDirect c) =>
    unawaited(ouvrirApercuCours(context, c));

/// Un cours qui a besoin de la direction.
class CarteBesoin extends StatelessWidget {
  /// Cree la carte.
  const CarteBesoin({required this.cours, super.key});

  /// Le cours.
  final CoursDirect cours;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final ({String libelle, TonEtat ton}) p = pastilleDuCours(cours);
    return AppCard(
      onPress: () => _ouvrir(context, cours),
      libelleSemantique: t.coursDirect.moment.ouvrir(
        deClasse: deDevant(cours.classe),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: <Widget>[
              Text(cours.classe, style: textes.titleMedium),
              StatusPill(libelle: p.libelle, ton: p.ton),
            ],
          ),
          Ecart.vSm,
          TexteSansCoupure(faitDuCours(cours), style: textes.bodyLarge),
          Ecart.vMd,
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: <Widget>[
              VisagesDuCours(cours: cours, cote: 28, avecEnseignant: true),
              if (enCoursDuCours(cours) case final String e)
                Text(
                  e,
                  style: palette.inkMuted.applyTo(
                    textes.bodyMedium ?? const TextStyle(),
                  ),
                ),
            ],
          ),
          Ecart.vMd,
          GestesDuCours(cours: cours),
        ],
      ),
    );
  }
}

/// Les petites cartes, cote a cote, serrees : cinquante cours tiennent sur un
/// ecran de 1440.
class _Tuiles extends StatelessWidget {
  const _Tuiles({required this.cours});

  final List<CoursDirect> cours;

  static const double _ecart = AppSpacing.sm;
  static const double _largeur = 148;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext contexte, BoxConstraints c) {
      final double mini = _largeur * MediaQuery.textScalerOf(contexte).scale(1);
      final int n = ((c.maxWidth + _ecart) / (mini + _ecart)).floor().clamp(
        1,
        8,
      );
      final double largeur = (c.maxWidth - _ecart * (n - 1)) / n;
      return Wrap(
        spacing: _ecart,
        runSpacing: _ecart,
        children: <Widget>[
          for (final CoursDirect x in cours)
            SizedBox(
              // Un rien de moins : l'arrondi ne fait pas passer la
              // derniere carte a la ligne.
              width: largeur - 0.01,
              child: _Tuile(key: EnCeMoment.cleCours(x.seanceId), cours: x),
            ),
        ],
      );
    },
  );
}

class _Tuile extends StatelessWidget {
  const _Tuile({required this.cours, super.key});

  final CoursDirect cours;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final TextStyle doux = palette.inkMuted.applyTo(
      textes.bodySmall ?? const TextStyle(),
    );
    return Pressable(
      onPress: () => _ouvrir(context, cours),
      libelleSemantique:
          '${t.coursDirect.moment.ouvrir(deClasse: deDevant(cours.classe))}. '
          '${veriteDuCours(cours)}',
      arrondiFocus: AppRadius.arrondiMd,
      child: DecoratedBox(
        decoration: palette.surfaceRaised.decoration(
          borderRadius: AppRadius.arrondiMd,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.xs,
            children: <Widget>[
              Row(
                spacing: AppSpacing.xs,
                children: <Widget>[
                  Expanded(
                    child: NomEntier(
                      cours.classe,
                      style: textes.labelLarge ?? const TextStyle(),
                    ),
                  ),
                  Text(_temps(cours), style: doux),
                ],
              ),
              NomEtVisages(cours: cours, style: doux, cote: 20),
            ],
          ),
        ),
      ),
    );
  }
}

/// Au telephone : une ligne par cours, dans une seule carte.
class _ListeTelephone extends StatelessWidget {
  const _ListeTelephone({required this.titre, required this.cours});

  final String? titre;
  final List<CoursDirect> cours;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final TextStyle doux = palette.inkMuted.applyTo(
      textes.bodyMedium ?? const TextStyle(),
    );
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (titre case final String s) ...<Widget>[
            Semantics(header: true, child: Text(s, style: textes.titleMedium)),
            Ecart.vSm,
          ],
          for (int i = 0; i < cours.length; i++) ...<Widget>[
            if (i > 0 || titre != null) const FiletCarte(),
            Pressable(
              key: EnCeMoment.cleCours(cours[i].seanceId),
              onPress: () => _ouvrir(context, cours[i]),
              libelleSemantique:
                  '${t.coursDirect.moment.ouvrir(deClasse: deDevant(cours[i].classe))}. '
                  '${veriteDuCours(cours[i])}',
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                child: Row(
                  spacing: AppSpacing.sm,
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            cours[i].classe,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textes.labelLarge,
                          ),
                          Text(
                            cours[i].tenuAppel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: doux,
                          ),
                        ],
                      ),
                    ),
                    VisagesDuCours(cours: cours[i], cote: 26),
                    Text(_temps(cours[i]), style: doux),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// « Le prochain commence lundi a 21 h, a Paris » : lu dans les classes
/// ouvertes, seulement quand aucun cours ne se tient.
class _Prochain extends ConsumerWidget {
  const _Prochain();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final PageListeClasses? page = ref
        .watch(listeClassesProvider(const RequeteListeClasses(taille: 100)))
        .value;
    DateTime? premier;
    for (final LigneClasse c in page?.lignes ?? const <LigneClasse>[]) {
      final DateTime? d = c.prochainCours?.debut;
      if (d != null && (premier == null || d.isBefore(premier))) premier = d;
    }
    if (premier == null) return const SizedBox.shrink();
    final DateTime ici = chezMoi(premier);
    final String? fuseau = fuseauChezMoi(premier);
    final String heure = heureDuCours(premier);
    final String jour = t.commun.dates.jours[ici.weekday - 1];
    final String aVille = fuseau == null
        ? t.tuteur.accueil.heureAppareil
        : dansLaVille(fuseau);
    final DateTime ce = chezMoi(maintenantDesCreneaux().toUtc());
    final bool memeJour =
        ce.year == ici.year && ce.month == ici.month && ce.day == ici.day;
    final m = t.coursDirect.moment;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: TexteSansCoupure(
        m.prochain(
          quand: memeJour
              ? m.prochainAujourdhui(heure: heure, aVille: aVille)
              : m.prochainQuand(
                  jour: LocaleSettings.currentLocale == AppLocale.fr
                      ? jour.toLowerCase()
                      : jour,
                  heure: heure,
                  aVille: aVille,
                ),
        ),
        style: AppPalette.of(context).inkMuted
            .applyTo(Theme.of(context).textTheme.bodyLarge!),
      ),
    );
  }
}
