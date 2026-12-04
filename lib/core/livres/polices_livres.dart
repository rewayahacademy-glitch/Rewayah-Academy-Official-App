import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show visibleForTesting;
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

/// Les preparations en cours ou finies, pour tout le processus : une police
/// enregistree l'est pour toute l'application, une seule fois.
final Map<String, Future<bool>> _pretes = <String, Future<bool>>{};

/// Les familles pretes. Lues avant [_pretes] : une famille deja prete repond
/// sans attendre un futur ne dans une autre zone (sous `flutter test`, un
/// futur du demarrage ne se resout pas dans l'horloge simulee d'un test).
final Set<String> _famillesPretes = <String>{};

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

  /// « Reessayer » : oublie les preparations en cours (celles qui ne sont pas
  /// finies), pour que la prochaine demande reparte d'une nouvelle tentative
  /// au lieu de s'accrocher a une lecture bloquee. Les polices pretes restent
  /// pretes.
  static void relancer() => _pretes.clear();

  static String _famille(RessourceLivre police) => police.famille ?? police.id;

  Future<bool> _preparer(RessourceLivre police) {
    final String famille = _famille(police);
    final Future<bool>? deja = _pretes[famille];
    if (deja != null) return deja;
    late final Future<bool> preparation;
    preparation = _preparerUne(famille, police).then((bool prete) {
      if (prete) {
        _famillesPretes.add(famille);
      } else if (identical(_pretes[famille], preparation)) {
        // Ne retire que sa propre entree : apres `relancer`, la famille porte
        // la nouvelle preparation.
        _pretes.remove(famille);
      }
      return prete;
    });
    _pretes[famille] = preparation;
    return preparation;
  }

  Future<bool> _preparerUne(String famille, RessourceLivre police) async {
    if ((await _famillesDuManifeste()).contains(famille)) return true;
    try {
      // Revue de rework (04/12, point 3) : la preparation a une borne, comme
      // le transport. Une police muette echoue, et une nouvelle demande
      // repart de zero.
      await Future<void>(() async {
        await _enregistrer(famille, await _chargeur.obtenir(police));
      }).timeout(AppDelais.requeteMax);
      return true;
    } on Object catch (erreur) {
      journalDev('Police $famille non chargee : $erreur');
      return false;
    }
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

/// Oublie les polices pretes et le manifeste lu (tests).
@visibleForTesting
void oublierPolicesLivres() {
  _pretes.clear();
  _famillesPretes.clear();
  _manifeste = null;
}
