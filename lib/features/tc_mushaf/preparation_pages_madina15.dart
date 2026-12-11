// MUSHAF-FLUIDE (directeur, 10/12/2026) : « le changement de page du Moushaf
// est devenu plus lourd, comme de l'elastique [...] une sorte de blocage
// comme si ca plantait un peu avant d'afficher l'autre page ».
//
// Mesure dans un navigateur (10/12, `tool/mesure_mushaf/`) : a chaque tour,
// une image longue au premier point du glisser, ou le feuilletage monte la
// page N+2 et la compose mot par mot (`mesurerLignesMadina15`, un
// `TextPainter` par mot), alors qu'elle ne parait pas pendant un tour d'une
// page. Ici :
// - une page montee pendant le glisser, hors de la vue, se compose au repos
//   ([PageConstruiteAuRepos]) ;
// - les mesures d'une page vivent hors des ecrans ([MesuresMadina15]) ; la
//   salle, qui garde la meme page et en change le numero, fait mesurer la
//   precedente et la suivante apres le tour ([PreparationPagesMadina15]).

import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/coran/service_coran.dart' show pagesMushafMedine;
import '../../core/tc_coran/moteur_mushaf.dart';
import '../../core/tc_coran/page_mushaf_vm.dart';
import '../../core/theme/app_mouvement.dart';
import 'page_madina_15.dart';
import 'police_mushaf.dart';

/// Les pages a preparer autour de [page] : jusqu'a [portee] pages de chaque
/// cote, les plus proches d'abord, bornees a l'edition.
List<int> pagesAPreparer(int page, {int portee = 1}) => <int>[
  for (int d = 1; d <= portee; d++) ...<int>[
    if (page + d <= pagesMushafMedine) page + d,
    if (page - d >= 1) page - d,
  ],
];

/// Prepare, a l'avance et apres le tour, les mesures des pages voisines de
/// [page] ([MesuresMadina15]), une fois la police de l'edition prete.
///
/// Posee sur la page du Coran de la salle, qui lit deja en avance la page
/// precedente et la suivante (PAGES-FLUIDES, « pas plus loin ») : le tour de
/// page n'y mesure plus la page qui arrive dans l'image ou elle doit
/// paraitre. Aucune lecture de plus : seules les pages deja demandees sont
/// mesurees.
class PreparationPagesMadina15 extends ConsumerStatefulWidget {
  /// Prepare autour de [page] ; [portee] pages de chaque cote.
  const PreparationPagesMadina15({
    required this.page,
    required this.child,
    this.portee = 1,
    super.key,
  });

  /// La page ouverte (celle de droite en double page).
  final int page;

  /// Jusqu'ou preparer, de chaque cote.
  final int portee;

  /// L'ecran.
  final Widget child;

  @override
  ConsumerState<PreparationPagesMadina15> createState() =>
      _PreparationPagesMadina15Etat();
}

class _PreparationPagesMadina15Etat
    extends ConsumerState<PreparationPagesMadina15> {
  Timer? _minuteur;
  int _essais = 0;

  /// Combien de fois on revient voir une voisine qui n'est pas encore lue.
  static const int _essaisMax = 10;

  @override
  void initState() {
    super.initState();
    _planifier(AppMouvement.preparationPagesVoisines);
  }

  @override
  void didUpdateWidget(PreparationPagesMadina15 ancien) {
    super.didUpdateWidget(ancien);
    if (ancien.page != widget.page || ancien.portee != widget.portee) {
      _essais = 0;
      _planifier(AppMouvement.preparationPagesVoisines);
    }
  }

  @override
  void dispose() {
    _minuteur?.cancel();
    super.dispose();
  }

  /// Apres le tour ([AppMouvement.preparationPagesVoisines]), une page a la fois
  /// ([AppMouvement.preparationEntrePages] entre deux) : jamais dans une image
  /// du geste ni de l'animation du feuilletage. Les pages sont lues, jamais
  /// ecoutees : la preparation ne reconstruit rien, et une relecture (une
  /// voisine en echec relue au tour de page) ne la touche pas.
  void _planifier(Duration delai) {
    _minuteur?.cancel();
    _minuteur = Timer(delai, _preparerUne);
  }

  void _preparerUne() {
    if (!mounted) return;
    if (!(ref.read(policeMushafDisponibleProvider).value ?? false)) {
      if (_essais++ < _essaisMax) {
        _planifier(AppMouvement.preparationPagesVoisines);
      }
      return;
    }
    bool enAttente = false;
    for (final int numero in pagesAPreparer(
      widget.page,
      portee: widget.portee,
    )) {
      final AsyncValue<PageMushafVM> lecture = ref.read(
        pageMushafProvider(numero),
      );
      if (!lecture.hasValue) {
        enAttente = true;
        continue;
      }
      final PageMushafVM vue = lecture.value!;
      if (!vue.estMadina15 || MesuresMadina15.estPrete(vue)) continue;
      MesuresMadina15.preparer(vue);
      _planifier(AppMouvement.preparationEntrePages);
      return;
    }
    if (enAttente && _essais++ < _essaisMax) {
      _planifier(AppMouvement.preparationPagesVoisines);
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Une page du feuilletage construite au repos quand elle n'est pas a
/// l'ecran.
///
/// Le `PageView` monte la page N+2 des le premier point du glisser (elle entre
/// dans la zone qu'il prepare), alors qu'elle ne peut pas paraitre pendant un
/// tour d'une page. La construire la, c'est composer une centaine de mots dans
/// l'image ou la page devait suivre le doigt : c'etait le « blocage ». Ici,
/// une page montee pendant un mouvement, a plus d'une page de la position,
/// reste un papier vide, sans rien a composer ; elle se compose quand le
/// mouvement s'arrete, ou des qu'elle approche a
/// moins d'une page de la position. Une page montee au repos, ou deja
/// composee, l'est tout de suite et le reste.
class PageConstruiteAuRepos extends StatefulWidget {
  /// Enveloppe la page [feuillet] du feuilletage de [controleur].
  const PageConstruiteAuRepos({
    required this.controleur,
    required this.feuillet,
    required this.child,
    super.key,
  });

  /// Le controleur du feuilletage.
  final PageController controleur;

  /// Le rang de cette page dans le feuilletage.
  final int feuillet;

  /// La page.
  final Widget child;

  @override
  State<PageConstruiteAuRepos> createState() => _PageConstruiteAuReposEtat();
}

class _PageConstruiteAuReposEtat extends State<PageConstruiteAuRepos> {
  bool _composee = false;
  ValueListenable<bool>? _mouvement;

  @override
  void initState() {
    super.initState();
    _composee = !_enMouvement() || _proche();
    if (!_composee) {
      widget.controleur.addListener(_verifier);
      _mouvement = widget.controleur.position.isScrollingNotifier
        ..addListener(_verifier);
    }
  }

  bool _enMouvement() =>
      widget.controleur.hasClients &&
      widget.controleur.position.isScrollingNotifier.value;

  bool _proche() {
    final double? position = widget.controleur.hasClients
        ? widget.controleur.page
        : null;
    return position == null || (position - widget.feuillet).abs() < 1;
  }

  void _verifier() {
    if (_composee || !mounted) return;
    // Le mouvement s'arrete, ou la page approche : elle se compose.
    if (_proche() || !_enMouvement()) _composer();
  }

  void _composer() {
    _arreterEcoute();
    // Une position peut changer pendant une mise en page (correction de
    // dimensions) : la page se compose alors a l'image suivante.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((Duration _) {
        if (mounted) setState(() => _composee = true);
      });
      return;
    }
    setState(() => _composee = true);
  }

  void _arreterEcoute() {
    widget.controleur.removeListener(_verifier);
    _mouvement?.removeListener(_verifier);
    _mouvement = null;
  }

  @override
  void dispose() {
    _arreterEcoute();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _composee ? widget.child : const SizedBox.expand();
}
