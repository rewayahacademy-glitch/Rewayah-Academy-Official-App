// SOMMAIRE-SOURATES (directeur, 11/11/2026 : « on ne retrouve une sourate que
// par le numero de page ; la table des sourates manque, alors qu'elle est
// standard depuis 14 siecles »).
//
// LA table des sourates, une seule pour toute l'application : de 1, Al-Fatiha,
// a 114, An-Nas, dans l'ordre du mushaf. Chaque ligne porte le nom ARABE en
// premier et en grand ; en dessous le numero d'ordre, le nom dans la langue de
// l'application (`noms_sourates.dart`), le nombre de versets et la page ou la
// sourate commence dans le Mushaf de Medine.
//
// Deux lecteurs l'emploient : la feuille « Aller a » du lecteur de l'eleve
// (`navigation_coran_feuille.dart`) et la bibliotheque de la salle
// (`panneau_enseignant.dart`). Elle ne defile pas elle-meme : c'est la surface
// qui la porte qui defile (DECISION-DEFILEMENT-2026-11-01 : une seule barre de
// defilement, jamais un cadre de hauteur fixe).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../i18n/strings.g.dart';
import '../icons/app_icons.dart';
import '../theme/app_palette.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../widgets/empty_state.dart';
import '../widgets/pressable.dart';
import '../widgets/skeleton.dart';
import '../widgets/status_pill.dart';
import 'pages_depart_sourates.dart';
import 'service_coran.dart';

/// La table des 114 sourates.
class SommaireSourates extends ConsumerWidget {
  /// Cree la table.
  const SommaireSourates({
    required this.onChoisir,
    required this.libelleSemantique,
    super.key,
    this.invitationIndisponible,
    this.pageEnCours,
    this.pagesDeDepart,
  });

  /// La page ouverte : la table s'ouvre sur sa sourate, marquee « Vous etes
  /// ici ». `null` : elle part d'Al-Fatiha, sans marque.
  final int? pageEnCours;

  /// La page ou chaque sourate commence dans un autre livre que le Mushaf de
  /// Medine (le juz 'Amma en grands mots) ; seules ces sourates se montrent.
  /// `null` : le Mushaf de l'application, ses 114 sourates.
  final Map<int, int>? pagesDeDepart;

  /// Appele au toucher d'une sourate, avec la page ou elle commence.
  final void Function(Sourate sourate, int page) onChoisir;

  /// Ce que le lecteur d'ecran dit d'une ligne : l'ACTE, qui depend de
  /// l'endroit (« Aller a la sourate ... », « Presenter le debut de ... »).
  final String Function(Sourate sourate, int page) libelleSemantique;

  /// La phrase sous « La liste des sourates n'a pas pu etre lue », quand
  /// l'endroit a mieux a dire que la phrase commune (la salle : « Ce que
  /// votre classe voit n'a pas change. »).
  final String? invitationIndisponible;

  /// La cle de la ligne de la sourate [numero] (tests).
  static Key cleLigne(int numero) =>
      ValueKey<String>('sommaire-sourate-$numero');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<Sourate>?> sourates = ref.watch(souratesProvider);
    final List<Sourate>? liste = sourates.value;

    if (liste == null) {
      return sourates.isLoading
          ? const Skeleton.liste(lignes: 6)
          : EmptyState(
              message: t.tc.coran.sommaire.indisponible,
              invitation:
                  invitationIndisponible ??
                  t.tc.coran.sommaire.indisponibleDetail,
              icone: AppIcons.horsLigne,
              libelleAction: t.commun.reessayer,
              onAction: () => ref.invalidate(souratesProvider),
            );
    }
    if (liste.isEmpty) {
      return EmptyState(
        message: t.tc.coran.sommaire.absent,
        invitation: t.tc.coran.sommaire.absentDetail,
        icone: AppIcons.rienAAfficher,
        registre: RegistreVide.subi,
      );
    }

    final int? enCours = _sourateDe(ref, pageEnCours, pagesDeDepart);

    // L'ordre du mushaf, quel que soit l'ordre de la lecture.
    final List<Sourate> ordonnees = <Sourate>[...liste]
      ..sort((Sourate a, Sourate b) => a.numero.compareTo(b.numero));
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final Sourate sourate in ordonnees)
          if (_page(sourate.numero) case final int page)
            if (sourate.numero == enCours)
              AmenerDansLaVue(
                child: _LigneSourate(
                  key: cleLigne(sourate.numero),
                  sourate: sourate,
                  page: page,
                  ici: t.tc.coran.sommaire.ici(page: '$pageEnCours'),
                  libelleSemantique:
                      '${libelleSemantique(sourate, page)}. '
                      '${t.tc.coran.sommaire.ici(page: '$pageEnCours')}',
                  onPress: () => onChoisir(sourate, page),
                ),
              )
            else
              _LigneSourate(
                key: cleLigne(sourate.numero),
                sourate: sourate,
                page: page,
                libelleSemantique: libelleSemantique(sourate, page),
                onPress: () => onChoisir(sourate, page),
              ),
      ],
    );
  }

  int? _page(int sourate) => pagesDeDepart == null
      ? pageDeDepartDeLaSourate(sourate)
      : pagesDeDepart![sourate];

  /// La sourate de la page [page] : celle de son premier verset, comme
  /// l'en-tete du lecteur ; si le texte n'est pas lu, la derniere commencee
  /// avant elle. Dans un autre livre ([departs]), chaque sourate commence sa
  /// page : c'est la derniere commencee.
  static int? _sourateDe(WidgetRef ref, int? page, Map<int, int>? departs) {
    if (page == null) return null;
    if (departs == null) {
      final AsyncValue<PageCoran?> lue = ref.watch(pageCoranProvider(page));
      if (lue.value?.versets.firstOrNull case final VersetCoran premier) {
        return premier.sourateNumero;
      }
      if (lue.isLoading && !lue.hasError) return null;
    }
    int? derniere;
    int depuis = 0;
    for (int s = 1; s <= 114; s++) {
      final int? depart = departs == null
          ? pageDeDepartDeLaSourate(s)
          : departs[s];
      if (depart != null && depart <= page && depart >= depuis) {
        derniere = s;
        depuis = depart;
      }
    }
    return derniere;
  }
}

/// Amene son contenu dans la vue quand il apparait : la ligne « Vous etes ici »
/// d'une table s'ouvre sous les yeux, sans defiler.
///
/// Une fois par surface qui defile : sur ordinateur, une boite trop haute
/// devient la fenetre entiere juste apres son ouverture, et repartait en haut.
/// Une autre [key] le refait aussi : une table dont le debut se charge encore
/// pousse la ligne plus bas quand il arrive.
class AmenerDansLaVue extends StatefulWidget {
  /// Cree l'enveloppe.
  const AmenerDansLaVue({required this.child, super.key});

  /// La ligne a montrer.
  final Widget child;

  @override
  State<AmenerDansLaVue> createState() => _AmenerDansLaVueEtat();
}

class _AmenerDansLaVueEtat extends State<AmenerDansLaVue> {
  /// La surface ou la ligne a deja ete amenee.
  ScrollableState? _surface;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ScrollableState? surface = Scrollable.maybeOf(context);
    if (surface == null || identical(surface, _surface)) return;
    _surface = surface;
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted || !identical(surface, _surface)) return;
      // Un tiers de la hauteur au-dessus : la ligne d'avant reste visible.
      surface.position.ensureVisible(
        context.findRenderObject()!,
        alignment: 0.3,
      );
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Une sourate de la table : nom arabe, puis numero, nom dans la langue de
/// l'application, nombre de versets et page.
class _LigneSourate extends StatelessWidget {
  const _LigneSourate({
    required this.sourate,
    required this.page,
    required this.libelleSemantique,
    required this.onPress,
    super.key,
    this.ici,
  });

  /// La sourate de la page ouverte.
  bool get enCours => ici != null;

  /// « Vous etes ici, page 400 », sur la sourate de la page ouverte ; `null`
  /// ailleurs.
  final String? ici;

  final Sourate sourate;
  final int page;
  final String libelleSemantique;
  final VoidCallback onPress;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle discret = palette.inkMuted.applyTo(
      AppTypography.tabulaire(textes.bodySmall ?? const TextStyle()),
    );

    final Widget ligne = Pressable(
      libelleSemantique: libelleSemantique,
      onPress: onPress,
      child: Padding(
        padding: EdgeInsets.symmetric(
          vertical: AppSpacing.sm,
          horizontal: enCours ? AppSpacing.md : 0,
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  // Le nom arabe, en premier et en grand (directeur : « on
                  // doit lire le nom de la sourate, surtout en arabe ») : la
                  // police arabe des documents coraniques, de droite a
                  // gauche, quelle que soit la langue de l'ecran.
                  Text(
                    sourate.titreArabe,
                    textDirection: TextDirection.rtl,
                    style: palette.surfaceRaised.applyTo(
                      AppTypography.document(
                        taille: _tailleNomArabe,
                        interligne: _interligneNomArabe,
                      ),
                    ),
                  ),
                  // En dessous : le numero d'ordre et le nom, dans la langue
                  // de l'application ; en arabe, il est deja au-dessus.
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        '${sourate.numero}',
                        style: palette.inkMuted.applyTo(
                          AppTypography.tabulaire(
                            textes.labelLarge ?? const TextStyle(),
                          ),
                        ),
                      ),
                      if (sourate.nom != sourate.titreArabe) ...<Widget>[
                        Ecart.hSm,
                        Flexible(
                          child: Text(
                            sourate.nom,
                            style: palette.surfaceRaised.applyTo(
                              textes.labelLarge ?? const TextStyle(),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  // Puis le nombre de versets et la page ou elle commence.
                  Text(
                    t.tc.coran.sommaire.detail(
                      versets: sourate.nombreVersets,
                      page: page,
                    ),
                    style: discret,
                  ),
                  if (enCours) ...<Widget>[
                    Ecart.vXs,
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: StatusPill(libelle: ici!, ton: TonEtat.accent),
                    ),
                  ],
                ],
              ),
            ),
            Ecart.hSm,
            Icon(AppIcons.chevron.repos, size: AppSpacing.lg),
          ],
        ),
      ),
    );
    if (!enCours) return ligne;
    // Un fond doux sur toute la ligne : la sourate ouverte se trouve d'un coup
    // d'oeil dans la table.
    return DecoratedBox(
      decoration: palette.surfaceSunken.decoration(
        borderRadius: AppRadius.arrondiMd,
      ),
      child: ligne,
    );
  }

  /// Le nom arabe se lit d'abord : un cran au-dessus de l'autre.
  static const double _tailleNomArabe = 28;
  static const double _interligneNomArabe = 1.5;
}
