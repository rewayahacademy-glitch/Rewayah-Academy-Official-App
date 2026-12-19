import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/foyer/selection_eleve.dart';
import '../../core/router/etat_routeur_sur.dart' show adresseRouteurSur;
import '../../core/router/retour_bureau.dart' show sansEntreeNouvelle;

/// H19-F (S1-07, S1-08 ; directeur, 18/12/2026 : « ratisser large ») :
/// l'enfant que la famille regarde a UN seul detenteur, la memoire de la
/// session (`selectionEleveProvider`), et l'adresse de la page qui le montre
/// (l'Accueil `/tuteur`, le Suivi `/tuteur/suivi`, ses observations) le dit
/// (`?eleve=`).
///
/// Avant, l'Accueil reecrivait la memoire depuis SON adresse a chaque
/// redessin : l'enfant choisi dans Suivi revenait au precedent des le retour
/// sur l'onglet Accueil (S1-07) ; et le Suivi ne lisait sa demande
/// (`?eleve=&classe=`) qu'a sa premiere ouverture : « Historique » depuis la
/// Classe d'un autre enfant montrait le mauvais enfant (S1-08).
///
/// Trois regles, une seule fois ici :
///
///   * **une ouverture est une demande** : un `go`, un `push`, un lien, une
///     notification ou une adresse tapee qui arrive sur [chemin] avec
///     `?eleve=` fait de cet enfant le choix ; [surDemande] lit le reste (la
///     classe du Suivi). Relue a CHAQUE ouverture, jamais seulement la
///     premiere ;
///   * **revenir n'est pas demander** (FAM-6 : on ne change d'enfant que par
///     le selecteur ; « regarder n'ecrit jamais ») : le retour sur l'onglet
///     (restauration de sa branche) ou une marche du navigateur garde le
///     choix ; l'adresse est realignee sur lui ;
///   * **l'adresse le dit** : quand le choix change (le selecteur, ici ou
///     dans un autre onglet) et que la page est a l'ecran, son adresse est
///     remplacee, sans marche de retour ; un rechargement garde l'enfant.
class EnfantDeLAdresse extends ConsumerStatefulWidget {
  /// Enveloppe la page de [chemin].
  const EnfantDeLAdresse({
    required this.chemin,
    required this.builder,
    this.surDemande,
    super.key,
  });

  /// Le chemin de la page, sans requete (`/tuteur`, `/tuteur/suivi`).
  final String chemin;

  /// Construit la page. `enfantDemande` : l'enfant que l'adresse vient de
  /// demander, tant qu'il n'est pas encore le choix (la premiere image de la
  /// page montre deja le bon enfant) ; nul ensuite.
  final Widget Function(BuildContext context, String? enfantDemande) builder;

  /// Le reste d'une demande (tous les parametres de l'adresse), apres que
  /// l'enfant demande est devenu le choix.
  final void Function(Map<String, String> parametres)? surDemande;

  @override
  ConsumerState<EnfantDeLAdresse> createState() => _EnfantDeLAdresseEtat();
}

class _EnfantDeLAdresseEtat extends ConsumerState<EnfantDeLAdresse> {
  GoRouter? _routeur;

  /// L'enfant demande par l'adresse, pas encore ecrit dans le choix.
  String? _enAttente;

  /// L'adresse que cette page vient d'ecrire pour se realigner : sa
  /// notification n'est pas une demande.
  String? _ecrite;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final GoRouter? routeur = GoRouter.maybeOf(context);
    if (identical(routeur, _routeur)) return;
    _routeur?.routeInformationProvider.removeListener(_surNavigation);
    _routeur = routeur;
    if (routeur == null) return;
    routeur.routeInformationProvider.addListener(_surNavigation);
    // La page s'ouvre : son adresse est une demande.
    final Uri? adresse = adresseRouteurSur(context);
    if (adresse != null && adresse.path == widget.chemin) {
      _demander(adresse.queryParameters);
    } else {
      _alignerApresImage();
    }
  }

  @override
  void dispose() {
    _routeur?.routeInformationProvider.removeListener(_surNavigation);
    super.dispose();
  }

  void _surNavigation() {
    final GoRouter? routeur = _routeur;
    if (routeur == null || !mounted) return;
    final RouteInformation info = routeur.routeInformationProvider.value;
    final bool notreEcriture = info.uri.toString() == _ecrite;
    _ecrite = null;
    if (info.uri.path != widget.chemin || notreEcriture) return;
    final Object? etat = info.state;
    // Une navigation de l'application porte son genre ; le retour sur un
    // onglet est une restauration. Une marche du navigateur porte l'etat
    // qu'il a garde (pas un `RouteInformationState`) : un retour, pas une
    // demande.
    final bool ouverture =
        etat is RouteInformationState<Object?> &&
        etat.type != NavigatingType.restore;
    if (ouverture) {
      _demander(info.uri.queryParameters);
    } else {
      _alignerApresImage();
    }
  }

  /// [parametres] est une demande : l'enfant nomme devient le choix, puis
  /// [EnfantDeLAdresse.surDemande] lit le reste. Hors de la construction :
  /// un provider ne change pas pendant un build.
  void _demander(Map<String, String> parametres) {
    final String? eleve = parametres['eleve'];
    final String? demande = eleve == null || eleve.isEmpty ? null : eleve;
    _enAttente = demande;
    scheduleMicrotask(() {
      if (!mounted) return;
      if (demande != null) {
        ref.read(selectionEleveProvider.notifier).choisir(demande);
      }
      widget.surDemande?.call(parametres);
      if (_enAttente != null) setState(() => _enAttente = null);
      // Une ouverture sans enfant (l'onglet retape, le segment) : l'adresse
      // dit l'enfant deja choisi.
      if (demande == null) _alignerApresImage();
    });
  }

  void _alignerApresImage() {
    WidgetsBinding.instance.addPostFrameCallback((Duration _) => _aligner());
  }

  /// L'adresse de la page, a l'ecran, dit l'enfant choisi. Sans marche de
  /// retour (`replace`), et seulement quand la page est celle du dessus.
  void _aligner() {
    final GoRouter? routeur = _routeur;
    if (routeur == null || !mounted) return;
    final String? choisi = ref.read(selectionEleveProvider);
    if (choisi == null) return;
    final Uri courante = routeur.routeInformationProvider.value.uri;
    if (courante.path != widget.chemin ||
        routeur.state.uri.path != widget.chemin ||
        courante.queryParameters['eleve'] == choisi) {
      return;
    }
    final String alignee = courante
        .replace(
          queryParameters: <String, String>{
            ...courante.queryParameters,
            'eleve': choisi,
          },
        )
        .toString();
    _ecrite = alignee;
    // H19-G (famille S2-05) : ni dans le navigateur ; changer d'enfant
    // n'ajoute aucun pas au retour (a l'Accueil, au telephone, on quitte).
    sansEntreeNouvelle(
      context,
      () => unawaited(routeur.replace<void>(alignee)),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Le choix change (le selecteur, ici ou dans un autre onglet) : la page
    // a l'ecran le dit dans son adresse.
    ref.listen<String?>(
      selectionEleveProvider,
      (String? _, String? _) => _alignerApresImage(),
    );
    return widget.builder(context, _enAttente);
  }
}
