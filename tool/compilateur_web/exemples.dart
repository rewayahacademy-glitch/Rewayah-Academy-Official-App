// ignore_for_file: avoid_print
// Les formes que le defaut dart-lang/sdk 64706 touche, et celles qu'il epargne. Chaque geste REUSSIT : hors du web, chacun rend « juste ».
// essai.sh verifie que le detecteur nomme exactement celles dont le nom commence par « touchee ».
import 'dart:async';

class Refus implements Exception {
  Refus(this.code);
  final String code;
}

bool _jamais() => DateTime.now().millisecondsSinceEpoch == 3;

@pragma('dart2js:never-inline')
Future<void> faire() async {
  if (_jamais()) throw Refus('a');
}

@pragma('dart2js:never-inline')
void faireSansAttendre(int n) {
  if (DateTime.now().millisecondsSinceEpoch == n) throw Refus('b');
}

class Page {
  String? erreur;
  bool attend = false;
  bool horsLigne = false;
  Object? garde;
  void setState(void Function() f) => f();
  String dire() => erreur == null && !attend ? 'juste' : 'FAUX';

  /// Lue dans un test, PUIS prise par un setState : la forme touchee.
  Future<String> toucheeTestPuisSetState() async {
    if (garde != null || horsLigne) return 'FAUX';
    setState(() => attend = true);
    String? echec;
    try {
      await faire();
    } on Object {
      echec = 'echec';
    }
    if (echec != null) {
      setState(() {
        attend = false;
        erreur = echec;
      });
      return 'FAUX';
    }
    setState(() => attend = false);
    return dire();
  }

  /// Ecrire null dans le try n'y change rien.
  Future<String> toucheeNullDansLeTry() async {
    String? echec;
    try {
      await faire();
      echec = null;
    } on Object {
      echec = 'echec';
    }
    if (echec != null) {
      setState(() => erreur = echec);
      return 'FAUX';
    }
    return dire();
  }

  /// L'attente n'y est pour rien.
  String toucheeSansAttente(int n) {
    String? echec;
    faireSansAttendre(n);
    faireSansAttendre(n);
    try {
      faireSansAttendre(0);
    } on Refus catch (e) {
      echec = e.code;
    }
    if (echec != null) return 'FAUX ${(() => echec)()}';
    return dire();
  }

  /// Le remede : une copie juste apres le try, seule lue et seule prise.
  Future<String> epargneeCopie() async {
    String? echec;
    try {
      await faire();
    } on Object {
      echec = 'echec';
    }
    final String? dit = echec;
    if (dit != null) {
      setState(() => erreur = dit);
      return 'FAUX';
    }
    return dire();
  }

  /// Prise par un setState seulement.
  Future<String> epargneeSetStateSeul() async {
    String? echec;
    try {
      await faire();
    } on Object {
      echec = 'echec';
    }
    setState(() => erreur = echec);
    return dire();
  }

  /// Lue dans un test seulement.
  Future<String> epargneeTestSeul() async {
    String? echec;
    try {
      await faire();
    } on Object {
      echec = 'echec';
    }
    return echec == null ? dire() : 'FAUX';
  }

  /// Prise par un setState, puis lue : la lecture vient apres l'appel, elle est refaite.
  Future<String> epargneeSetStatePuisTest() async {
    String? echec;
    try {
      await faire();
    } on Object {
      echec = 'echec';
    }
    setState(() => erreur = echec);
    return echec == null ? dire() : 'FAUX';
  }

  /// Une fonction a part rend le resultat.
  Future<String> epargneeFonctionAPart() async {
    final String? echec = await _essayer();
    if (echec != null) {
      setState(() => erreur = echec);
      return 'FAUX';
    }
    return dire();
  }

  Future<String?> _essayer() async {
    try {
      await faire();
      return null;
    } on Object {
      return 'echec';
    }
  }
}

Future<void> main() async {
  final Map<String, FutureOr<String> Function()> gestes =
      <String, FutureOr<String> Function()>{
        'toucheeTestPuisSetState': Page().toucheeTestPuisSetState,
        'toucheeNullDansLeTry': Page().toucheeNullDansLeTry,
        'toucheeSansAttente': () => Page().toucheeSansAttente(1),
        'epargneeCopie': Page().epargneeCopie,
        'epargneeSetStateSeul': Page().epargneeSetStateSeul,
        'epargneeTestSeul': Page().epargneeTestSeul,
        'epargneeSetStatePuisTest': Page().epargneeSetStatePuisTest,
        'epargneeFonctionAPart': Page().epargneeFonctionAPart,
      };
  for (final MapEntry<String, FutureOr<String> Function()> g
      in gestes.entries) {
    try {
      print('${g.key} : ${await g.value()}');
    } on Object catch (e) {
      print('${g.key} : PLANTE ${e.runtimeType}');
    }
  }
}
