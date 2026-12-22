import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show ValueNotifier, visibleForTesting;
import 'package:flutter/services.dart';

import '../observabilite/journal_dev.dart';
import '../theme/app_delais.dart';
import 'catalogue_livres.dart';
import 'chargeur_livres.dart';
import 'ressource_livre.dart';

/// Enregistre une police aupres du moteur de rendu.
typedef EnregistrementPolice = Future<void> Function(
  String famille,
  Uint8List octets,
);

/// Une tentative de preparation d'une famille.
class _Tentative {
  _Tentative();

  /// Le resultat borne : faux apres un echec ou apres [AppDelais.preparationPoliceMax].
  late Future<bool> resultat;

  /// Vrai quand la borne est passee : la tentative continue en arriere-plan,
  /// mais une nouvelle demande peut en lancer une autre.
  bool expiree = false;

  /// Vrai quand la tentative a fini en echec.
  bool echouee = false;
}

/// Les tentatives en cours, ou finies en echec et pas encore retirees, pour
/// tout le processus : une police enregistree l'est pour toute l'application,
/// une seule fois.
final Map<String, _Tentative> _pretes = <String, _Tentative>{};

/// Les familles pretes. Lues avant [_pretes] : une famille deja prete repond
/// sans attendre un futur ne dans une autre zone (sous `flutter test`, un
/// futur du demarrage ne se resout pas dans l'horloge simulee d'un test).
final Set<String> _famillesPretes = <String>{};

/// Les enregistrements aupres du moteur, en cours ou reussis : une famille
/// n'est JAMAIS donnee deux fois a `FontLoader`, meme quand une tentative
/// expiree finit pendant qu'une autre a deja repris (revue du 04/12, point 1c).
final Map<String, Future<void>> _enregistrements = <String, Future<void>>{};

/// Les familles de `FontManifest.json`, lues une fois.
Future<Set<String>>? _manifeste;

/// Les polices des livres, pretes avant d'afficher une page (lot LIVRES-1).
///
/// Une famille declaree par `FontManifest.json` (section `fonts` de
/// `pubspec.yaml`) est deja chargee par le moteur de Flutter avant la
/// premiere image : rien n'est charge une seconde fois. Sinon le chargeur la
/// donne (gardee sur l'appareil, ou telechargee puis gardee) et elle est
/// enregistree sous son nom de famille. L'ecran attend [preparer] : jamais un
/// texte qui s'affiche dans une police puis saute dans une autre.
class PolicesLivres {
  /// Cree les polices sur [chargeur].
  PolicesLivres({
    required this._chargeur,
    AssetBundle? paquet,
    EnregistrementPolice? enregistrer,
  }) : _paquet = paquet ?? rootBundle,
       _enregistrer = enregistrer ?? _enregistrerParDefaut;

  final ChargeurLivres _chargeur;
  final AssetBundle _paquet;
  final EnregistrementPolice _enregistrer;

  /// Vrai quand toutes les [polices] sont utilisables. Ne leve jamais : une
  /// police qui n'a pas pu se charger rend faux, et une nouvelle demande la
  /// retente (« Reessayer »).
  Future<bool> preparer(Iterable<RessourceLivre> polices) async {
    final List<RessourceLivre> manquantes = <RessourceLivre>[
      for (final RessourceLivre p in polices)
        if (!_famillesPretes.contains(_famille(p))) p,
    ];
    if (manquantes.isEmpty) return true;
    final List<bool> pretes = await Future.wait(<Future<bool>>[
      for (final RessourceLivre p in manquantes) _preparer(p),
    ]);
    return pretes.every((bool b) => b);
  }

  /// Compte les familles qui ont fini de se charger APRES l'expiration de
  /// leur tentative : l'ecran qui affichait l'echec se relit alors tout seul
  /// (`policeMushafDisponibleProvider` l'ecoute).
  static final ValueNotifier<int> recuperations = ValueNotifier<int>(0);

  /// « Reessayer » : oublie les tentatives deja finies en echec ou dont la
  /// borne est passee, pour que la prochaine demande reparte d'une nouvelle
  /// tentative. Une preparation encore dans sa borne n'est jamais touchee
  /// (revue du 04/12, point 1d), et une police deja enregistree ne l'est
  /// jamais une seconde fois. Les polices pretes restent pretes.
  static void relancer() {
    nombreDeRelances++;
    _pretes.removeWhere((String _, _Tentative t) => t.expiree || t.echouee);
  }

  /// Combien de fois « Reessayer » a relance les polices (tests).
  @visibleForTesting
  static int nombreDeRelances = 0;

  static String _famille(RessourceLivre police) => police.famille ?? police.id;

  Future<bool> _preparer(RessourceLivre police) {
    final String famille = _famille(police);
    final _Tentative? deja = _pretes[famille];
    if (deja != null) return deja.resultat;
    final _Tentative tentative = _Tentative();
    _pretes[famille] = tentative;
    final Future<bool> travail = _preparerUne(famille, police).then((
      bool prete,
    ) {
      if (prete) {
        _famillesPretes.add(famille);
        _pretes.remove(famille);
        // Une tentative expiree qui reussit enfin : l'ecran en echec se relit.
        if (tentative.expiree) recuperations.value++;
      } else {
        tentative.echouee = true;
      }
      return prete;
    });
    tentative.resultat = travail
        .timeout(
          AppDelais.preparationPoliceMax,
          onTimeout: () {
            tentative.expiree = true;
            journalDev('Police $famille : trop longue, tentative abandonnee');
            return false;
          },
        )
        .then((bool prete) {
          if (!prete && identical(_pretes[famille], tentative)) {
            // Ne retire que sa propre entree : la famille porte peut-etre une
            // tentative plus recente.
            _pretes.remove(famille);
          }
          return prete;
        });
    return tentative.resultat;
  }

  Future<bool> _preparerUne(String famille, RessourceLivre police) async {
    if ((await _famillesDuManifeste()).contains(famille)) return true;
    if (_famillesPretes.contains(famille)) return true;
    try {
      final Uint8List octets = await _chargeur.obtenir(police);
      await _enregistrerUneFois(famille, octets);
      return true;
    } on Object catch (erreur) {
      journalDev('Police $famille non chargee : $erreur');
      return false;
    }
  }

  /// Un seul `FontLoader(famille).load()` par famille : une seconde demande
  /// attend le premier enregistrement au lieu d'en lancer un autre. Un
  /// enregistrement en echec est oublie, pour que « Reessayer » le retente.
  Future<void> _enregistrerUneFois(String famille, Uint8List octets) {
    final Future<void>? en = _enregistrements[famille];
    if (en != null) return en;
    final Future<void> f = _enregistrer(famille, octets);
    _enregistrements[famille] = f;
    unawaited(
      f.then<void>(
        (_) {},
        onError: (Object _) {
          if (identical(_enregistrements[famille], f)) {
            _enregistrements.remove(famille);
          }
        },
      ),
    );
    return f;
  }

  Future<Set<String>> _famillesDuManifeste() =>
      _manifeste ??= _lireManifeste().then((Set<String>? f) {
        if (f == null) _manifeste = null;
        return f ?? const <String>{};
      });

  Future<Set<String>?> _lireManifeste() async {
    try {
      final Object? liste = jsonDecode(
        await _paquet.loadString('FontManifest.json'),
      );
      return <String>{
        if (liste is List<Object?>)
          for (final Object? f in liste)
            if (f case <String, Object?>{'family': final String famille})
              famille,
      };
    } on Object catch (erreur) {
      journalDev('Manifeste des polices illisible : $erreur');
      return null;
    }
  }

  static Future<void> _enregistrerParDefaut(String famille, Uint8List octets) =>
      (FontLoader(
        famille,
      )..addFont(Future<ByteData>.value(ByteData.sublistView(octets)))).load();
}

PolicesLivres? _parDefaut;

/// Vrai quand les polices du Coran sont pretes (chargees, ou declarees par le
/// manifeste).
bool policesCoranPretes() => policesCoran.every(
  (RessourceLivre p) => _famillesPretes.contains(PolicesLivres._famille(p)),
);

/// Demande les polices du Coran sans attendre, une fois : appele par les
/// styles qui les nomment (`AppTypography.mushaf15L`, `arabeContenu`,
/// `document`). Sans effet quand elles sont pretes ; sinon le moteur les
/// charge en arriere-plan (declarees par le manifeste : rien n'est charge) et
/// le texte se redessine dans sa police. La page du Mushaf, elle, attend
/// `preparer` avant de s'afficher.
void demanderPolicesLivres() {
  if (policesCoranPretes()) return;
  unawaited(
    (_parDefaut ??= PolicesLivres(
      chargeur: ChargeurLivres.dePlateforme(),
    )).preparer(policesCoran),
  );
}

/// Attend ces memes polices, pour peindre une image en arabe : une page figee ne
/// se redessine pas quand sa police arrive. Faux si elles ne viennent pas.
Future<bool> attendrePolicesLivres() async =>
    policesCoranPretes() ||
    await (_parDefaut ??= PolicesLivres(
      chargeur: ChargeurLivres.dePlateforme(),
    )).preparer(policesCoran);

/// Oublie les polices pretes et le manifeste lu (tests).
@visibleForTesting
void oublierPolicesLivres() {
  _pretes.clear();
  _famillesPretes.clear();
  _enregistrements.clear();
  _manifeste = null;
}

/// Declare les polices du Coran pretes, sans rien charger (tests : le texte
/// qui nomme ces polices ne lance alors aucune preparation, dont la borne de
/// 90 s resterait une minuterie en attente).
@visibleForTesting
void declarerPolicesCoranPretes() {
  for (final RessourceLivre p in policesCoran) {
    _famillesPretes.add(PolicesLivres._famille(p));
  }
}
