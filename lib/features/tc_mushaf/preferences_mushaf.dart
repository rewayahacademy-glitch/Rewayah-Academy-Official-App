import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/preferences/preferences_locales.dart';
import '../../core/session/session_controleur.dart';

/// L'affichage de la page du mushaf choisi par la personne : une page par
/// ecran, ou deux pages en vis-a-vis la ou elles tiennent.
///
/// `null` (rien de choisi) : deux pages la ou elles tiennent, une ailleurs,
/// comme avant ce lot.
enum AffichagePagesMushaf {
  /// Une page par ecran, partout.
  unePage,

  /// Deux pages en vis-a-vis, quand elles tiennent (sinon une).
  deuxPages;

  /// Relit une valeur gardee ; `null` si absente ou inconnue.
  static AffichagePagesMushaf? depuis(String? valeur) {
    for (final AffichagePagesMushaf a in values) {
      if (a.name == valeur) return a;
    }
    return null;
  }
}

/// Un marque-page pose a la main : une page, et le verset quand il a ete pose
/// depuis le menu d'un verset.
@immutable
class MarquePageMushaf {
  /// Cree un marque-page.
  const MarquePageMushaf({required this.page, this.verset});

  /// La page du mushaf (1 a 604).
  final int page;

  /// Le verset, au format `sourate:rang`, ou `null` pour la page entiere.
  final String? verset;

  /// La forme gardee : `page` ou `page|sourate:rang`.
  String get cle => verset == null ? '$page' : '$page|$verset';

  /// Relit une forme gardee ; `null` si elle est illisible.
  static MarquePageMushaf? depuis(String brut) {
    final List<String> parts = brut.split('|');
    final int? page = int.tryParse(parts.first);
    if (page == null || page < 1 || page > 604) return null;
    final String? verset = parts.length > 1 && parts[1].contains(':')
        ? parts[1]
        : null;
    return MarquePageMushaf(page: page, verset: verset);
  }

  @override
  bool operator ==(Object other) =>
      other is MarquePageMushaf && other.page == page && other.verset == verset;

  @override
  int get hashCode => Object.hash(page, verset);
}

/// Les reglages du lecteur gardes sur cet appareil, pour la personne connectee.
///
/// **Gardes sur l'appareil seulement** (consigne du pilote, 11/12/2026 :
/// aucune migration dans ce lot) : il n'existe aucune table des marque-pages
/// en base. Ils passent par le stockage des preferences d'affichage
/// ([stockagePreferencesProvider] : le navigateur sur le web, la base locale
/// ailleurs), sous une cle propre au profil connecte. Un autre appareil ne les
/// voit pas. La position de reprise, elle, reste au serveur (migration `0007`).
@immutable
class PreferencesMushaf {
  /// Cree les reglages.
  const PreferencesMushaf({
    this.affichage,
    this.marquePages = const <MarquePageMushaf>[],
  });

  /// Le choix d'affichage ; `null` sans choix.
  final AffichagePagesMushaf? affichage;

  /// Les marque-pages, le plus recent en premier.
  final List<MarquePageMushaf> marquePages;

  /// Vrai quand la page [page] porte un marque-page (de page ou de verset).
  bool pageMarquee(int page) =>
      marquePages.any((MarquePageMushaf m) => m.page == page);

  /// Une copie modifiee.
  PreferencesMushaf avec({
    AffichagePagesMushaf? affichage,
    List<MarquePageMushaf>? marquePages,
  }) => PreferencesMushaf(
    affichage: affichage ?? this.affichage,
    marquePages: marquePages ?? this.marquePages,
  );
}

/// Fabrique le stockage des reglages du lecteur a la place de celui de
/// l'appareil (la suite de tests : `test/flutter_test_config.dart` pose une
/// memoire neuve par conteneur, la base locale ne repond jamais sous test).
@visibleForTesting
StockagePreferences Function()? fabriqueStockageMushaf;

/// Le stockage des reglages du lecteur : celui des preferences d'affichage
/// de l'appareil ([stockagePreferencesProvider]).
final Provider<StockagePreferences> stockageMushafProvider =
    Provider<StockagePreferences>(
      (Ref ref) =>
          fabriqueStockageMushaf?.call() ??
          ref.watch(stockagePreferencesProvider),
    );

/// Le nombre de marque-pages gardes au plus : au-dela, le plus ancien sort.
const int marquePagesMaximum = 50;

/// Porte les reglages du lecteur et les garde sur l'appareil.
class ControleurPreferencesMushaf extends Notifier<PreferencesMushaf> {
  bool _choisi = false;

  /// Le profil connecte, lu une fois a l'ouverture du lecteur (le reglage
  /// vit le temps de l'ecran : un autre compte relit les siens).
  late final String _suffixe = () {
    try {
      return ref.read(sessionProvider).profileId ?? 'anonyme';
    } on Object {
      // Aucune session lisible (harnais, demarrage) : les reglages de
      // l'appareil sans profil.
      return 'anonyme';
    }
  }();

  String get _cleAffichage => 'mushaf.affichage.$_suffixe';

  String get _cleMarques => 'mushaf.marquePages.$_suffixe';

  @override
  PreferencesMushaf build() {
    _choisi = false;
    unawaited(_lire());
    return const PreferencesMushaf();
  }

  StockagePreferences? get _stockage {
    try {
      return ref.read(stockageMushafProvider);
    } on Object {
      return null;
    }
  }

  Future<void> _lire() async {
    final StockagePreferences? stockage = _stockage;
    if (stockage == null) return;
    try {
      final String? affichage = await stockage.lire(_cleAffichage);
      final String? marques = await stockage.lire(_cleMarques);
      if (!ref.mounted || _choisi) return;
      state = PreferencesMushaf(
        affichage: AffichagePagesMushaf.depuis(affichage),
        marquePages: <MarquePageMushaf>[
          for (final String brut
              in (marques ?? '').split(',').where((String s) => s.isNotEmpty))
            ?MarquePageMushaf.depuis(brut),
        ],
      );
    } on Object {
      // Un stockage illisible laisse les reglages par defaut : le lecteur
      // s'ouvre quand meme.
    }
  }

  Future<void> _ecrire(String cle, String valeur) async {
    final StockagePreferences? stockage = _stockage;
    if (stockage == null) return;
    try {
      await stockage.ecrire(cle, valeur);
    } on Object {
      // Garde en memoire pour la visite ; rien de perdu a l'ecran.
    }
  }

  /// Choisit l'affichage, garde sur l'appareil.
  void choisirAffichage(AffichagePagesMushaf affichage) {
    _choisi = true;
    state = state.avec(affichage: affichage);
    unawaited(_ecrire(_cleAffichage, affichage.name));
  }

  /// Pose [marque] s'il n'existe pas, le retire sinon. Rend vrai s'il est
  /// pose.
  bool basculer(MarquePageMushaf marque) {
    _choisi = true;
    final List<MarquePageMushaf> liste = <MarquePageMushaf>[
      ...state.marquePages,
    ];
    final bool pose = !liste.remove(marque);
    if (pose) {
      liste.insert(0, marque);
      if (liste.length > marquePagesMaximum) {
        liste.removeRange(marquePagesMaximum, liste.length);
      }
    }
    _poser(liste);
    return pose;
  }

  /// Retire tous les marque-pages de la page [page] (l'icone de l'en-tete).
  void retirerPage(int page) {
    _choisi = true;
    _poser(<MarquePageMushaf>[
      for (final MarquePageMushaf m in state.marquePages)
        if (m.page != page) m,
    ]);
  }

  /// Retire [marque].
  void retirer(MarquePageMushaf marque) {
    _choisi = true;
    _poser(<MarquePageMushaf>[
      for (final MarquePageMushaf m in state.marquePages)
        if (m != marque) m,
    ]);
  }

  void _poser(List<MarquePageMushaf> liste) {
    state = state.avec(marquePages: List<MarquePageMushaf>.unmodifiable(liste));
    unawaited(
      _ecrire(_cleMarques, liste.map((MarquePageMushaf m) => m.cle).join(',')),
    );
  }
}

/// Les reglages du lecteur sur cet appareil.
final NotifierProvider<ControleurPreferencesMushaf, PreferencesMushaf>
preferencesMushafProvider =
    NotifierProvider.autoDispose<
      ControleurPreferencesMushaf,
      PreferencesMushaf
    >(ControleurPreferencesMushaf.new);

/// Le verset dont le menu est ouvert, au format `sourate:rang` : il se surligne
/// le temps du menu. `null` hors menu.
class ControleurVersetChoisi extends Notifier<String?> {
  @override
  String? build() => null;

  /// Pose (ou efface, avec `null`) le verset choisi.
  void poser(String? verset) => state = verset;

  /// Efface le verset choisi, si le controleur vit encore (l'ecran s'est ferme
  /// pendant le surlignage).
  void effacerSiMonte() {
    if (ref.mounted) state = null;
  }
}

/// Voir [ControleurVersetChoisi].
final NotifierProvider<ControleurVersetChoisi, String?>
versetChoisiMushafProvider = NotifierProvider<ControleurVersetChoisi, String?>(
  ControleurVersetChoisi.new,
);
