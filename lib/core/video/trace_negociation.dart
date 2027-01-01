// Quand quelqu'un entre, sort ou allume sa camera, LiveKit propose une nouvelle
// liaison a chaque appareil. Le 01/01/2027, le navigateur d'une eleve refusait
// ces propositions : sans reponse, LiveKit la faisait sortir 15 secondes plus
// tard, une trentaine de fois. `livekit_client` 2.12.0 attrape l'erreur et ne
// l'ecrit que dans son propre journal (`transport.dart`, `engine.dart`) : rien
// n'arrivait a la supervision. Cette trace lit ce journal et envoie la phrase
// du navigateur ; Sentry y joint le navigateur et la version de l'application.

import 'dart:async';

import 'package:livekit_client/livekit_client.dart' as lk;

import '../observabilite/supervision.dart';
import 'diagnostic_transport.dart';

/// Ou la negociation s'est arretee, et la phrase du navigateur s'il y en a une.
typedef RefusNegociation = ({String etape, String phrase});

const String _refusOffre = 'setRemoteDescription() failed with error: ';
const String _refusReponse = 'Failed to createAnswer()';

/// Le refus que dit une ligne du journal de LiveKit, ou `null`.
///
/// Une phrase du navigateur peut citer la ligne fautive de la description, donc
/// une adresse : les adresses et les suites hexadecimales longues sont
/// masquees, et la phrase coupee a 180 caracteres.
RefusNegociation? refusNegociation(String ligne) {
  if (ligne.contains(_refusReponse)) return (etape: 'reponse', phrase: '');
  final int debut = ligne.indexOf(_refusOffre);
  if (debut < 0) return null;
  final String phrase = ligne
      .substring(debut + _refusOffre.length)
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(RegExp(r'\b\d{1,3}(\.\d{1,3}){3}\b'), '<adresse>')
      .replaceAll(
        RegExp(
          r'\b(?:[0-9a-f]{0,4}:){2,}[0-9a-f]{0,4}\b',
          caseSensitive: false,
        ),
        '<adresse>',
      )
      .replaceAll(RegExp(r'\b[0-9a-f-]{16,}\b', caseSensitive: false), '<id>');
  return (
    etape: 'description',
    phrase: phrase.length > 180 ? phrase.substring(0, 180) : phrase,
  );
}

/// Suit le journal de LiveKit le temps d'une salle. Chaque refus laisse une
/// miette ; chaque phrase differente part une seule fois en avertissement.
class TraceNegociation {
  /// Commence a suivre la salle [salleOpaque] (jamais l'identite d'une
  /// personne).
  TraceNegociation({required this.salleOpaque, this.sansReponse}) {
    _ecoute = lk.logger.onRecord.listen((ligne) => lire(ligne.message));
  }

  /// Le nom opaque de la salle.
  final String salleOpaque;

  /// Appele quand aucune reponse n'est partie : LiveKit sortirait la personne
  /// quinze secondes plus tard.
  final void Function()? sansReponse;

  late final StreamSubscription<Object?> _ecoute;
  final Set<RefusNegociation> _dits = <RefusNegociation>{};

  /// Lit une ligne du journal.
  void lire(String ligne) {
    final RefusNegociation? refus = refusNegociation(ligne);
    if (refus == null) return;
    final Map<String, Object?> donnees = <String, Object?>{
      'salle': salleOpaque,
      'etape': refus.etape,
      if (refus.phrase.isNotEmpty) 'phrase': refus.phrase,
    };
    signalerTransport('negociation_refusee', donnees);
    if (refus.etape == 'reponse') sansReponse?.call();
    if (!_dits.add(refus)) return;
    Supervision.signaler(
      categorie: categorieTransport,
      message: 'negociation_refusee',
      donnees: donnees,
    );
  }

  /// Cesse de suivre (sortie de la salle).
  void arreter() => unawaited(_ecoute.cancel());
}

/// Faut-il rouvrir la liaison tout de suite apres un refus, sans attendre les
/// quinze secondes de LiveKit ?
///
/// Pendant ces quinze secondes, l'appareil ne recoit rien de ce qui vient de
/// changer (le micro que l'enseignant ouvre, par exemple). Une liaison neuve
/// prend une seconde. Mais un appareil qui refuse encore juste apres ne serait
/// pas aide par une autre : on rend alors la main a LiveKit, pour toute la
/// seance, et la personne n'est jamais coupee plus souvent qu'avant.
class RepriseApresRefus {
  /// L'horloge se remplace dans les essais.
  RepriseApresRefus({DateTime Function()? maintenant})
    : _maintenant = maintenant ?? DateTime.now;

  /// Un refus plus tot que cela apres une liaison neuve : elle n'aide pas.
  static const Duration stabiliteAttendue = Duration(seconds: 12);

  final DateTime Function() _maintenant;
  DateTime? _derniere;
  bool _inutile = false;

  /// Vrai si la liaison doit etre rouverte maintenant ; le retient.
  bool demander() {
    if (_inutile) return false;
    final DateTime ici = _maintenant();
    final DateTime? avant = _derniere;
    if (avant != null && ici.difference(avant) < stabiliteAttendue) {
      _inutile = true;
      return false;
    }
    _derniere = ici;
    return true;
  }
}
