// VT-STOCK-E (directeur, 01/12/2026) : la recherche des places. Elle tourne
// PENDANT que le serveur range les places (`vitrine_pour_eleve` avec les jours
// et l'heure), au moins [AppMouvement.vitrineRechercheMin] pour qu'on la voie,
// et s'arrete quand le serveur repond. Au-dela de
// [AppMouvement.vitrineRechercheTrop] sans reponse : la phrase vraie et
// « Reessayer ». Le mouvement : un balayage passe sur les sept jours de la
// semaine (les trois jours choisis allumes), les lignes se cochent. Sous
// « reduire les animations » : aucun balayage, aucune attente minimale, les
// coches s'affichent fixes.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/offres/port_vitrine.dart';
import '../../core/offres/vitrine.dart';
import '../../core/reseau/etat_sans_donnees.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/etat_systeme.dart';
import 'libelles_vitrine.dart';

/// La recherche des places d'un eleve.
class RechercheVitrine extends ConsumerStatefulWidget {
  /// Cree la recherche. [onTrouve] est appele une fois, quand le serveur a
  /// repondu et que l'attente minimale est passee.
  const RechercheVitrine({
    required this.cle,
    required this.prenom,
    this.soi = false,
    required this.jours,
    required this.heure,
    required this.onTrouve,
    this.langue,
    this.tranche,
    super.key,
  });

  /// La lecture : l'eleve, le fuseau, le voeu (trois jours, une heure).
  final CleVitrine cle;

  /// Le prenom de l'eleve.
  final String prenom;

  /// Vrai quand l'eleve est la personne qui regarde (un adulte pour lui-meme) :
  /// la phrase lui parle a la deuxieme personne.
  final bool soi;

  /// Les jours choisis (ISO).
  final List<int> jours;

  /// L'heure choisie, ecrite (« 17:00 »).
  final String heure;

  /// Le nom de la langue du cours, si connu.
  final String? langue;

  /// La tranche d'age, ecrite par l'application, si connue.
  final String? tranche;

  /// La fin de la recherche.
  final VoidCallback onTrouve;

  /// La cle du message « La recherche prend plus de temps que prevu ».
  static const Key longueKey = ValueKey<String>('vitrine-recherche-longue');

  @override
  ConsumerState<RechercheVitrine> createState() => _RechercheVitrineState();
}

class _RechercheVitrineState extends ConsumerState<RechercheVitrine>
    with SingleTickerProviderStateMixin {
  AnimationController? _balayage;
  Timer? _min;
  Timer? _trop;
  Timer? _coches;
  bool _minPasse = false;
  bool _tropLong = false;
  int _cochees = 0;
  bool _fini = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_balayage != null) return;
    final bool reduit = AppMouvement.mouvementReduit(context);
    final AnimationController c = AnimationController(
      vsync: this,
      duration: AppMouvement.vitrineBalayage,
    );
    _balayage = c;
    if (!reduit) unawaited(c.repeat());
    _armer(reduit: reduit);
  }

  void _armer({required bool reduit}) {
    _min?.cancel();
    _trop?.cancel();
    _coches?.cancel();
    _minPasse = reduit;
    _tropLong = false;
    _cochees = reduit ? 3 : 0;
    if (!reduit) {
      _min = Timer(AppMouvement.vitrineRechercheMin, () {
        if (mounted) setState(() => _minPasse = true);
      });
      _coches = Timer.periodic(AppMouvement.vitrineEtape, (Timer x) {
        if (!mounted) return;
        setState(() => _cochees++);
        if (_cochees >= 3) x.cancel();
      });
    }
    _trop = Timer(AppMouvement.vitrineRechercheTrop, () {
      if (mounted) setState(() => _tropLong = true);
    });
  }

  void _reessayer() {
    ref.invalidate(vitrineProvider(widget.cle));
    setState(() => _armer(reduit: AppMouvement.mouvementReduit(context)));
  }

  @override
  void dispose() {
    _min?.cancel();
    _trop?.cancel();
    _coches?.cancel();
    _balayage?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<PageVitrine> lecture = ref.watch(
      vitrineProvider(widget.cle),
    );
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    final bool repondu = lecture.hasValue && !lecture.isLoading;
    if (repondu && _minPasse && !_fini) {
      _fini = true;
      _trop?.cancel();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onTrouve();
      });
    }
    if (lecture.hasError && !lecture.isLoading) {
      final Object e = lecture.error!;
      if (e is VitrineIndisponible) {
        return EmptyState(
          key: const ValueKey<String>('vitrine-indisponible'),
          message: t.vitrine.indisponible,
          icone: AppIcons.creneaux,
          registre: RegistreVide.subi,
        );
      }
      return horsLigne
          ? EtatSansDonnees(
              key: const ValueKey<String>('vitrine-sans-donnees'),
              quoi: t.vitrine.sansDonnees,
              onAction: _reessayer,
            )
          : EtatSysteme(
              key: const ValueKey<String>('vitrine-erreur'),
              nature: NatureEtat.echecServeur,
              phrase: t.vitrine.erreur,
              onAction: _reessayer,
            );
    }
    if (_tropLong && !repondu) {
      return EtatSysteme(
        key: RechercheVitrine.longueKey,
        nature: NatureEtat.echecServeur,
        phrase: t.vitrine.rechercheLongue,
        onAction: _reessayer,
      );
    }
    final List<String> lignes = <String>[
      t.vitrine.rechercheJours(heure: widget.heure),
      if (widget.langue != null)
        t.vitrine.rechercheEnseignants(langue: widget.langue!)
      else
        t.vitrine.rechercheEnseignantsTous,
      if (widget.tranche != null)
        t.vitrine.rechercheClasses(tranche: widget.tranche!)
      else
        t.vitrine.rechercheClassesAge,
      t.vitrine.rechercheRangees,
    ];
    final AnimationController c = _balayage!;
    final bool large = MediaQuery.sizeOf(context).width >= 720;
    final Widget liste = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (int i = 0; i < lignes.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: _LigneRecherche(
              texte: lignes[i],
              // La derniere ligne ne se coche qu'a la reponse du serveur.
              cochee: i < lignes.length - 1
                  ? _cochees > i
                  : repondu && _minPasse,
              enCours:
                  (i < lignes.length - 1 ? _cochees == i : _cochees >= i) &&
                  !(repondu && _minPasse),
              balayage: c,
            ),
          ),
      ],
    );
    final Widget semaine = _Semaine(jours: widget.jours, balayage: c);
    return Semantics(
      key: const ValueKey<String>('vitrine-recherche'),
      liveRegion: true,
      label: widget.soi
          ? t.vitrine.rechercheTitreSoi
          : t.vitrine.rechercheTitre(prenom: widget.prenom),
      child: AppCard(
        child: large
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  Expanded(child: liste),
                  Ecart.hXxl,
                  Expanded(child: semaine),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[semaine, Ecart.vXl, liste],
              ),
      ),
    );
  }
}

/// Une ligne de la recherche : une coche (ou un disque qui tourne) et sa
/// phrase. La coche se lit en clair comme en sombre : paire du theme, jamais
/// une couleur seule (l'icone change aussi).
class _LigneRecherche extends StatelessWidget {
  const _LigneRecherche({
    required this.texte,
    required this.cochee,
    required this.enCours,
    required this.balayage,
  });

  final String texte;
  final bool cochee;
  final bool enCours;
  final Animation<double> balayage;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final Widget disque = SizedBox.square(
      dimension: AppSpacing.xxxl,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: cochee
              ? palette.surfaceSuccess.background
              : palette.surfaceSunken.background,
        ),
        child: Icon(
          cochee ? AppIcons.succes.repos : AppIcons.horloge.repos,
          size: AppSpacing.lg,
          color: cochee
              ? palette.surfaceSuccess.onBackground
              : palette.inkMuted.asIconTheme().color,
        ),
      ),
    );
    return Row(
      children: <Widget>[
        ExcludeSemantics(
          child: enCours && !cochee
              ? RotationTransition(turns: balayage, child: disque)
              : disque,
        ),
        Ecart.hMd,
        Expanded(
          child: TexteSansCoupure(
            texte,
            style: (cochee ? palette.inkStrong : palette.inkMuted).applyTo(
              textes.titleSmall ?? const TextStyle(),
            ),
          ),
        ),
      ],
    );
  }
}

/// La semaine : sept jours, les trois choisis allumes, un balayage qui passe
/// tant que le serveur cherche.
class _Semaine extends StatelessWidget {
  const _Semaine({required this.jours, required this.balayage});

  final List<int> jours;
  final Animation<double> balayage;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    return ExcludeSemantics(
      child: AnimatedBuilder(
        animation: balayage,
        builder: (BuildContext context, Widget? _) {
          final double position = balayage.value * 7;
          return Row(
            children: <Widget>[
              for (int j = 1; j <= 7; j++) ...<Widget>[
                if (j > 1) Ecart.hXs,
                Expanded(
                  child: Column(
                    children: <Widget>[
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          LocaleSettings.currentLocale == AppLocale.ar
                              ? libelleJourVitrine(j)
                              : majuscule(
                                  libelleJourVitrine(j).characters
                                      .take(3)
                                      .toString(),
                                ),
                          style: palette.inkMuted.applyTo(
                            textes.labelSmall ?? const TextStyle(),
                          ),
                        ),
                      ),
                      Ecart.vXs,
                      SizedBox(
                        width: double.infinity,
                        height: AppSpacing.section,
                        child: ClipRRect(
                          borderRadius: AppRadius.arrondiSm,
                          child: ColoredBox(
                            color: jours.contains(j)
                                ? palette.surfacePrimary.background
                                : (position - (j - 1)).abs() < 1
                                ? palette.surfaceSuccess.background
                                : palette.surfaceSunken.background,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
