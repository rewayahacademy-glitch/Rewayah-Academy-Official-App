import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/fraicheur/avis_ephemere.dart' show avisEphemereProvider;
import '../../core/i18n/strings.g.dart';
import '../../core/preferences/preferences_locales.dart';
import '../../core/session/session_controleur.dart';
import '../../core/tc_coran/signets_mushaf.dart';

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

/// Les reglages du lecteur, pour la personne connectee.
///
/// Le choix d'affichage reste sur l'appareil ([stockagePreferencesProvider],
/// sous une cle propre au profil). Les signets y sont gardes aussi, pour servir
/// hors ligne, et suivent le compte d'un appareil a l'autre
/// ([portSignetsProvider]). La position de reprise a sa propre table.
@immutable
class PreferencesMushaf {
  /// Cree les reglages.
  const PreferencesMushaf({
    this.affichage,
    this.marquePages = const <MarquePageMushaf>[],
    this.dansLeCompte,
  });

  /// Vrai quand le compte a tous les signets ; faux quand des gestes attendent
  /// encore ; `null` tant qu'on ne sait pas.
  final bool? dansLeCompte;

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
    bool? dansLeCompte,
  }) => PreferencesMushaf(
    affichage: affichage ?? this.affichage,
    marquePages: marquePages ?? this.marquePages,
    dansLeCompte: dansLeCompte ?? this.dansLeCompte,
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

/// La date donnee aux signets d'avant les dates : assez ancienne pour qu'un
/// geste fait depuis, sur un autre appareil, l'emporte.
final DateTime _avantLesDates = DateTime.utc(2026, 12, 23);

/// Porte les reglages du lecteur, les garde sur l'appareil et echange les
/// signets avec le compte.
class ControleurPreferencesMushaf extends Notifier<PreferencesMushaf> {
  bool _choisi = false;

  /// Le dernier geste de chaque signet, retires compris.
  final Map<String, GesteSignet> _gestes = <String, GesteSignet>{};
  bool _echange = false;
  bool _aRefaire = false;

  /// Le profil connecte, lu une fois a l'ouverture du lecteur (le reglage
  /// vit le temps de l'ecran : un autre compte relit les siens).
  late final String _suffixe = _profil() ?? 'anonyme';

  String? _profil() {
    try {
      return ref.read(sessionProvider).profileId;
    } on Object {
      // Aucune session lisible (harnais, demarrage) : les reglages de
      // l'appareil sans profil.
      return null;
    }
  }

  String get _cleAffichage => 'mushaf.affichage.$_suffixe';

  String get _cleSignets => 'mushaf.signets.$_suffixe';

  /// Les signets d'avant les dates (`page` ou `page|sourate:rang`).
  String get _cleMarques => 'mushaf.marquePages.$_suffixe';

  @override
  PreferencesMushaf build() {
    _choisi = false;
    _gestes.clear();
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
    if (stockage != null) {
      try {
        final String? affichage = await stockage.lire(_cleAffichage);
        final String? signets = await stockage.lire(_cleSignets);
        final String? marques = signets == null
            ? await stockage.lire(_cleMarques)
            : null;
        if (!ref.mounted) return;
        final List<GesteSignet> gardes = signets != null
            ? GesteSignet.lire(signets)
            : _depuisAvant(marques ?? '');
        // Un geste fait pendant la lecture est plus recent : il reste.
        for (final GesteSignet g in gardes) {
          _gestes.putIfAbsent(g.cle, () => g);
        }
        if (!_choisi) {
          state = state.avec(affichage: AffichagePagesMushaf.depuis(affichage));
        }
        _montrer();
      } on Object {
        // Un stockage illisible laisse les reglages par defaut : le lecteur
        // s'ouvre quand meme.
      }
    }
    await _echanger();
  }

  static List<GesteSignet> _depuisAvant(String marques) {
    final List<MarquePageMushaf> liste = <MarquePageMushaf>[
      for (final String brut
          in marques.split(',').where((String s) => s.isNotEmpty))
        ?MarquePageMushaf.depuis(brut),
    ];
    return <GesteSignet>[
      for (final (int i, MarquePageMushaf m) in liste.indexed)
        GesteSignet(
          page: m.page,
          verset: m.verset,
          pose: true,
          // Le plus recent etait en premier : l'ordre se garde.
          le: _avantLesDates.subtract(Duration(seconds: i)),
          aEnvoyer: true,
        ),
    ];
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
    final bool pose = !state.marquePages.contains(marque);
    _noter(<MarquePageMushaf>[marque], pose: pose);
    return pose;
  }

  /// Retire tous les marque-pages de la page [page] (l'icone de l'en-tete).
  void retirerPage(int page) => _noter(<MarquePageMushaf>[
    for (final MarquePageMushaf m in state.marquePages)
      if (m.page == page) m,
  ], pose: false);

  /// Retire [marque].
  void retirer(MarquePageMushaf marque) =>
      _noter(<MarquePageMushaf>[marque], pose: false);

  void _noter(List<MarquePageMushaf> marques, {required bool pose}) {
    final DateTime maintenant = DateTime.now().toUtc();
    for (final MarquePageMushaf m in marques) {
      final GesteSignet neuf = GesteSignet(
        page: m.page,
        verset: m.verset,
        pose: pose,
        le: maintenant,
        aEnvoyer: true,
      );
      // Sur un appareil dont l'horloge retarde, le geste reste plus recent que
      // celui qu'il corrige.
      final DateTime? avant = _gestes[neuf.cle]?.le;
      _gestes[neuf.cle] = avant == null || maintenant.isAfter(avant)
          ? neuf
          : GesteSignet(
              page: m.page,
              verset: m.verset,
              pose: pose,
              le: DateTime.fromMicrosecondsSinceEpoch(
                avant.microsecondsSinceEpoch + 1000,
                isUtc: true,
              ),
              aEnvoyer: true,
            );
      _aLInstant.add(_gestes[neuf.cle]!);
    }
    _montrer();
    _garder();
    unawaited(_echanger());
  }

  /// Les gestes faits a l'instant, jamais encore envoyes.
  final Set<GesteSignet> _aLInstant = Set<GesteSignet>.identity();

  /// Les gestes de l'instant renvoyes une fois, parce que l'horloge de cet
  /// appareil retarde ([_depasses]) : le meme avis leur est du.
  final Set<GesteSignet> _renvoyes = Set<GesteSignet>.identity();

  List<GesteSignet> get _enAttente => <GesteSignet>[
    for (final GesteSignet g in _gestes.values)
      if (g.aEnvoyer) g,
  ];

  /// L'ecran suit les gestes. Le nombre garde est un reglage du serveur
  /// (`mushaf.signets_max`) : au-dela, c'est lui qui retire le plus ancien, et
  /// sa reponse le dit a chaque appareil.
  void _montrer() {
    final List<GesteSignet> poses =
        <GesteSignet>[
          for (final GesteSignet g in _gestes.values)
            if (g.pose) g,
        ]..sort((GesteSignet a, GesteSignet b) {
          final int par = b.le.compareTo(a.le);
          return par != 0 ? par : a.cle.compareTo(b.cle);
        });
    state = state.avec(
      marquePages: List<MarquePageMushaf>.unmodifiable(<MarquePageMushaf>[
        for (final GesteSignet g in poses)
          MarquePageMushaf(page: g.page, verset: g.verset),
      ]),
      dansLeCompte: _enAttente.isEmpty ? null : false,
    );
  }

  /// La pose faite ici a-t-elle fait sortir le plus ancien signet ? Le serveur
  /// ne le dit pas a part, mais cela se lit : dans sa reponse, le plus ancien des
  /// signets poses ici est retire, sans qu'on l'ait demande, et par le dernier de
  /// tous les gestes (celui de cet echange).
  bool _plusAncienSorti(
    Iterable<GesteSignet> envoyes,
    List<GesteSignet> compte,
  ) {
    if (!envoyes.any((GesteSignet g) => g.pose)) return false;
    // Un geste rejoue apres une coupure n'en dit rien : la liste a pu changer
    // ailleurs entre-temps.
    if (!envoyes.every(
      (GesteSignet g) => _aLInstant.contains(g) || _renvoyes.contains(g),
    )) {
      return false;
    }
    int nombre(Iterable<GesteSignet> gestes) =>
        gestes.where((GesteSignet g) => g.pose).length;
    if (nombre(compte) > nombre(_gestes.values) - nombre(envoyes)) return false;
    final Set<String> demandes = <String>{
      for (final GesteSignet g in envoyes) g.cle,
    };
    GesteSignet? ancien;
    for (final GesteSignet g in _gestes.values) {
      if (g.pose && (ancien == null || g.le.isBefore(ancien.le))) ancien = g;
    }
    if (ancien == null || demandes.contains(ancien.cle)) return false;
    final GesteSignet? rendu = compte
        .where((GesteSignet g) => g.cle == ancien!.cle)
        .firstOrNull;
    return rendu != null &&
        !rendu.pose &&
        !compte.any((GesteSignet g) => g.le.isAfter(rendu.le));
  }

  /// Les gestes faits a l'instant que le compte n'a pas retenus, parce que
  /// l'horloge de cet appareil retarde sur la sienne : ils repartent, dates
  /// juste apres celui que le compte garde. Un geste d'avant une coupure n'en
  /// est pas : le plus recent l'emporte.
  List<GesteSignet> _depasses(
    Iterable<GesteSignet> envoyes,
    List<GesteSignet> compte,
  ) {
    final Map<String, GesteSignet> gardes = <String, GesteSignet>{
      for (final GesteSignet g in compte) g.cle: g,
    };
    return <GesteSignet>[
      for (final GesteSignet g in envoyes)
        if (_aLInstant.contains(g) && !(_gestes[g.cle]?.aEnvoyer ?? false))
          if (gardes[g.cle] case final GesteSignet garde
              when garde.pose != g.pose && garde.le.isAfter(g.le))
            GesteSignet(
              page: g.page,
              verset: g.verset,
              pose: g.pose,
              le: DateTime.fromMicrosecondsSinceEpoch(
                garde.le.microsecondsSinceEpoch + 1000,
                isUtc: true,
              ),
              aEnvoyer: true,
            ),
    ];
  }

  void _garder() =>
      unawaited(_ecrire(_cleSignets, GesteSignet.ecrire(_gestes.values)));

  /// Envoie les gestes en attente et recoit ceux des autres appareils. Sans
  /// geste, une simple lecture. Un echec ne perd rien : les gestes attendent le
  /// prochain geste ou la prochaine ouverture.
  Future<void> _echanger() async {
    if (!ref.mounted) return;
    if (_echange) {
      _aRefaire = true;
      return;
    }
    // Un autre compte s'est connecte depuis : ces signets ne sont pas les siens.
    if (_profil() != _suffixe) return;
    _echange = true;
    bool perdu = false;
    try {
      final PortSignets port = ref.read(portSignetsProvider);
      final Map<String, GesteSignet> envoyes = <String, GesteSignet>{
        for (final GesteSignet g in _enAttente.take(
          SignetsSupabase.gestesParEnvoi,
        ))
          g.cle: g,
      };
      final List<GesteSignet>? compte = await port.echanger(
        envoyes.values.toList(),
      );
      if (!ref.mounted || _profil() != _suffixe) return;
      if (compte == null) return;
      for (final GesteSignet g in envoyes.values) {
        if (identical(_gestes[g.cle], g)) {
          _gestes[g.cle] = g.marque(aEnvoyer: false);
        }
      }
      final bool sorti = _plusAncienSorti(envoyes.values, compte);
      final List<GesteSignet> depasses = _depasses(envoyes.values, compte);
      _aLInstant.removeAll(envoyes.values);
      _renvoyes.removeAll(envoyes.values);
      for (final GesteSignet g in compte) {
        final GesteSignet? ici = _gestes[g.cle];
        // Un geste fait ici pendant l'echange attend son tour.
        if (ici == null || !ici.aEnvoyer) _gestes[g.cle] = g;
      }
      for (final GesteSignet g in depasses) {
        _gestes[g.cle] = g;
        _renvoyes.add(g);
        _aRefaire = true;
      }
      _montrer();
      state = state.avec(dansLeCompte: _enAttente.isEmpty);
      _garder();
      if (sorti) {
        ref
            .read(avisEphemereProvider.notifier)
            .dire(t.tc.coran.marquePages.plusAncienRetire);
      }
    } on Object {
      // Hors ligne : ce que le compte a deja recu y est toujours.
      if (ref.mounted) state = state.avec(dansLeCompte: _enAttente.isEmpty);
      perdu = true;
      _aLInstant.clear();
      _renvoyes.clear();
    } finally {
      _echange = false;
    }
    // Hors du `catch` pour le compilateur web : tool/compilateur_web/garde.dart.
    if (perdu) _aRefaire = false;
    if (_aRefaire && ref.mounted) {
      _aRefaire = false;
      await _echanger();
    }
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
