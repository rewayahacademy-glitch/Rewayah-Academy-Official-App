// Les signets suivent la personne d'un appareil a l'autre. Un compte en memoire
// applique la regle du serveur (`signets_mushaf` : le geste le plus recent
// gagne) ; chaque appareil a son propre stockage.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/fraicheur/avis_ephemere.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_coran/signets_mushaf.dart';
import 'package:rewayah_academy/features/tc_mushaf/preferences_mushaf.dart';

import '../../support/harnais.dart';

class _Compte implements PortSignets {
  final Map<String, GesteSignet> _gestes = <String, GesteSignet>{};
  final List<int> envois = <int>[];
  bool enPanne = false;

  /// Le reglage du serveur (`mushaf.signets_max`).
  int maximum = 50;

  /// L'avance de l'horloge du serveur sur celle de l'appareil.
  Duration avance = Duration.zero;

  @override
  Future<List<GesteSignet>?> echanger(List<GesteSignet> gestes) async {
    if (enPanne) throw StateError('hors ligne');
    envois.add(gestes.length);
    for (final GesteSignet g in gestes) {
      final GesteSignet? ici = _gestes[g.cle];
      if (ici == null || g.le.isAfter(ici.le)) {
        _gestes[g.cle] = g.marque(aEnvoyer: false);
      }
    }
    final List<GesteSignet> poses =
        _gestes.values.where((GesteSignet g) => g.pose).toList()
          ..sort((GesteSignet a, GesteSignet b) => b.le.compareTo(a.le));
    for (final GesteSignet g in poses.skip(maximum)) {
      _gestes[g.cle] = GesteSignet(
        page: g.page,
        verset: g.verset,
        pose: false,
        le: DateTime.now().toUtc().add(avance),
      );
    }
    return _gestes.values.toList();
  }
}

class _Appareil implements StockagePreferences {
  final Map<String, String> valeurs = <String, String>{};

  @override
  Future<String?> lire(String clef) async => valeurs[clef];

  @override
  Future<void> ecrire(String clef, String valeur) async =>
      valeurs[clef] = valeur;
}

SessionState _session(String profil) => SessionState(
  resolue: true,
  role: AppRole.teacher,
  profileId: profil,
  accountStatus: AccountStatus.active,
  lectureProfil: LectureProfil.presente,
);

/// Le geste que le compte garde pour la page [page], fait [dans] cette duree
/// selon l'horloge du compte.
GesteSignet _garde(int page, {required bool pose, required Duration dans}) =>
    GesteSignet(page: page, pose: pose, le: DateTime.now().toUtc().add(dans));

/// Ouvre le Moushaf sur [appareil], pour [profil] ; le ferme a la fin.
Future<T> _ouvrir<T>(
  _Appareil appareil,
  _Compte compte,
  Future<T> Function(
    ControleurPreferencesMushaf signets,
    PreferencesMushaf Function() etat,
  )
  geste, {
  String profil = 'p1',
  void Function(ProviderContainer c)? avantDeFermer,
}) async {
  final ProviderContainer c = ProviderContainer(
    overrides: <Override>[
      sourceSessionProvider.overrideWithValue(
        FausseSourceSession(_session(profil)),
      ),
      stockageMushafProvider.overrideWithValue(appareil),
      portSignetsProvider.overrideWithValue(compte),
    ],
  );
  c.listen(sessionProvider, (_, _) {});
  await pumpEventQueue();
  c.listen(preferencesMushafProvider, (_, _) {});
  await pumpEventQueue();
  final T rendu = await geste(
    c.read(preferencesMushafProvider.notifier),
    () => c.read(preferencesMushafProvider),
  );
  await pumpEventQueue();
  avantDeFermer?.call(c);
  c.dispose();
  return rendu;
}

Future<List<String>> _lus(
  _Appareil appareil,
  _Compte compte, {
  String profil = 'p1',
}) => _ouvrir(
  appareil,
  compte,
  (_, PreferencesMushaf Function() etat) async => <String>[
    for (final MarquePageMushaf m in etat().marquePages) m.cle,
  ],
  profil: profil,
);

void main() {
  const MarquePageMushaf page50 = MarquePageMushaf(page: 50);
  const MarquePageMushaf kursi = MarquePageMushaf(page: 42, verset: '2:255');
  late _Compte compte;
  late _Appareil telephone;
  late _Appareil ordinateur;
  setUp(() {
    compte = _Compte();
    telephone = _Appareil();
    ordinateur = _Appareil();
  });

  test('pose sur le telephone, vu sur l ordinateur ; retire la, il ne revient '
      'pas', () async {
    await _ouvrir(telephone, compte, (ControleurPreferencesMushaf s, _) async {
      s
        ..basculer(page50)
        ..basculer(kursi);
    });
    expect(
      await _lus(ordinateur, compte),
      unorderedEquals(<String>['50', '42|2:255']),
    );
    await _ouvrir(ordinateur, compte, (ControleurPreferencesMushaf s, _) async {
      s.retirerPage(50);
    });
    expect(await _lus(telephone, compte), <String>['42|2:255']);
    expect(await _lus(ordinateur, compte), <String>['42|2:255']);
  });

  test('ouvrir ne fait que lire', () async {
    await _lus(telephone, compte);
    await _lus(telephone, compte);
    expect(compte.envois, <int>[0, 0]);
  });

  test('hors ligne : garde ici et dit vrai, envoye a la prochaine '
      'ouverture', () async {
    compte.enPanne = true;
    await _ouvrir(telephone, compte, (
      ControleurPreferencesMushaf s,
      PreferencesMushaf Function() etat,
    ) async {
      s.basculer(page50);
      await pumpEventQueue();
      expect(etat().pageMarquee(50), isTrue);
      expect(etat().dansLeCompte, isFalse);
    });
    expect(await _lus(telephone, compte), <String>['50']);
    compte.enPanne = false;
    await _ouvrir(
      telephone,
      compte,
      (_, PreferencesMushaf Function() etat) async =>
          expect(etat().dansLeCompte, isTrue),
    );
    expect(await _lus(ordinateur, compte), <String>['50']);
  });

  test(
    'hors ligne, rien n attend : ils sont toujours dans le compte',
    () async {
      await _ouvrir(telephone, compte, (
        ControleurPreferencesMushaf s,
        _,
      ) async {
        s.basculer(page50);
      });
      compte.enPanne = true;
      await _ouvrir(telephone, compte, (
        _,
        PreferencesMushaf Function() etat,
      ) async {
        expect(etat().pageMarquee(50), isTrue);
        expect(etat().dansLeCompte, isTrue);
      });
    },
  );

  test('les signets d avant ce lot entrent dans le compte, dans leur '
      'ordre', () async {
    telephone.valeurs['mushaf.marquePages.p1'] = '293,42|2:255,7';
    expect(await _lus(telephone, compte), <String>['293', '42|2:255', '7']);
    expect(await _lus(ordinateur, compte), <String>['293', '42|2:255', '7']);
  });

  test(
    'un vieux signet ne fait pas revenir ce qui a ete retire depuis',
    () async {
      await _ouvrir(ordinateur, compte, (
        ControleurPreferencesMushaf s,
        _,
      ) async {
        s
          ..basculer(page50)
          ..basculer(page50);
      });
      telephone.valeurs['mushaf.marquePages.p1'] = '50';
      expect(await _lus(telephone, compte), isEmpty);
    },
  );

  test('un geste fait pendant l echange n est pas perdu', () async {
    await _ouvrir(telephone, compte, (ControleurPreferencesMushaf s, _) async {
      s.basculer(page50);
      await Future<void>.value();
      s.basculer(page50);
      await Future<void>.value();
      s.basculer(kursi);
    });
    expect(await _lus(ordinateur, compte), <String>['42|2:255']);
  });

  // L'horloge de cet appareil retarde de dix minutes ; un autre appareil a
  // change le signet depuis l'ouverture.
  for (final bool pose in <bool>[true, false]) {
    test('horloge en retard : ${pose ? 'poser' : 'retirer'} a l instant '
        'n est pas efface en silence', () async {
      if (!pose) {
        await _ouvrir(telephone, compte, (
          ControleurPreferencesMushaf s,
          _,
        ) async {
          s.basculer(page50);
        });
      }
      await _ouvrir(telephone, compte, (
        ControleurPreferencesMushaf s,
        PreferencesMushaf Function() etat,
      ) async {
        compte._gestes['50|'] = _garde(
          50,
          pose: !pose,
          dans: const Duration(minutes: 10),
        );
        s.basculer(page50);
        await pumpEventQueue();
        expect(etat().marquePages, pose ? <Object>[page50] : isEmpty);
      });
      expect(await _lus(ordinateur, compte), pose ? <String>['50'] : isEmpty);
    });
  }

  test('un geste d avant une coupure, plus vieux que celui du compte, ne '
      'l emporte pas', () async {
    compte.enPanne = true;
    await _ouvrir(telephone, compte, (ControleurPreferencesMushaf s, _) async {
      s.basculer(page50);
    });
    compte
      ..enPanne = false
      .._gestes['50|'] = _garde(
        50,
        pose: false,
        dans: const Duration(minutes: 10),
      );
    expect(await _lus(telephone, compte), isEmpty);
  });

  test('un autre compte sur le meme appareil ne voit ni n envoie rien '
      'd ici', () async {
    compte.enPanne = true;
    await _ouvrir(telephone, compte, (ControleurPreferencesMushaf s, _) async {
      s.basculer(page50);
    });
    final _Compte autre = _Compte();
    expect(await _lus(telephone, autre, profil: 'p2'), isEmpty);
    expect(autre.envois, <int>[0]);
  });

  test('au dela du nombre regle au serveur, le plus ancien sort '
      'partout', () async {
    compte.maximum = 3;
    await _ouvrir(telephone, compte, (ControleurPreferencesMushaf s, _) async {
      for (int p = 1; p <= 4; p++) {
        s.basculer(MarquePageMushaf(page: p));
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
    });
    final List<String> lus = await _lus(ordinateur, compte);
    expect(lus, hasLength(3));
    expect(lus, isNot(contains('1')));
    expect(await _lus(telephone, compte), hasLength(3));
  });

  group('le plus ancien sort : la personne le sait', () {
    Future<String?> avisApres(
      Future<void> Function(ControleurPreferencesMushaf s) geste,
    ) async {
      for (int p = 1; p <= 3; p++) {
        await _ouvrir(telephone, compte, (
          ControleurPreferencesMushaf s,
          _,
        ) async {
          s.basculer(MarquePageMushaf(page: p));
        });
        await Future<void>.delayed(const Duration(milliseconds: 2));
      }
      String? avis;
      await _ouvrir(
        telephone,
        compte,
        (ControleurPreferencesMushaf s, _) => geste(s),
        avantDeFermer: (ProviderContainer c) =>
            avis = c.read(avisEphemereProvider),
      );
      return avis;
    }

    test('la liste est pleine : un avis', () async {
      compte.maximum = 3;
      expect(
        await avisApres((ControleurPreferencesMushaf s) async {
          s.basculer(const MarquePageMushaf(page: 4));
        }),
        t.tc.coran.marquePages.plusAncienRetire,
      );
    });

    // L'horloge de l'appareil retarde : la premiere pose n'est pas retenue, elle
    // repart, et c'est le second envoi qui fait sortir le plus ancien.
    test('la liste est pleine au second envoi : le meme avis', () async {
      compte
        ..maximum = 3
        ..avance = const Duration(minutes: 11);
      expect(
        await avisApres((ControleurPreferencesMushaf s) async {
          compte._gestes['50|'] = _garde(
            50,
            pose: false,
            dans: const Duration(minutes: 10),
          );
          s.basculer(page50);
        }),
        t.tc.coran.marquePages.plusAncienRetire,
      );
      expect(await _lus(ordinateur, compte), <String>['50', '3', '2']);
    });

    test('il reste de la place : aucun avis', () async {
      expect(
        await avisApres((ControleurPreferencesMushaf s) async {
          s.basculer(const MarquePageMushaf(page: 4));
        }),
        isNull,
      );
    });

    test('pose hors ligne, le plus ancien retire a la main ailleurs : aucun '
        'avis au retour', () async {
      for (int p = 1; p <= 2; p++) {
        await _ouvrir(telephone, compte, (
          ControleurPreferencesMushaf s,
          _,
        ) async {
          s.basculer(MarquePageMushaf(page: p));
        });
        await Future<void>.delayed(const Duration(milliseconds: 2));
      }
      compte.enPanne = true;
      await _ouvrir(telephone, compte, (
        ControleurPreferencesMushaf s,
        _,
      ) async {
        s.basculer(const MarquePageMushaf(page: 3));
      });
      await Future<void>.delayed(const Duration(milliseconds: 2));
      compte.enPanne = false;
      await _ouvrir(ordinateur, compte, (
        ControleurPreferencesMushaf s,
        _,
      ) async {
        s.retirerPage(1);
      });
      String? avis;
      final List<String> lus = await _ouvrir(
        telephone,
        compte,
        (_, PreferencesMushaf Function() etat) async => <String>[
          for (final MarquePageMushaf m in etat().marquePages) m.cle,
        ],
        avantDeFermer: (ProviderContainer c) =>
            avis = c.read(avisEphemereProvider),
      );
      expect(lus, unorderedEquals(<String>['2', '3']));
      expect(avis, isNull);
    });

    test('une pose rejouee pendant la meme visite : aucun avis', () async {
      compte.maximum = 3;
      expect(
        await avisApres((ControleurPreferencesMushaf s) async {
          compte.enPanne = true;
          s.basculer(const MarquePageMushaf(page: 4));
          await pumpEventQueue();
          compte.enPanne = false;
          s.basculer(const MarquePageMushaf(page: 5));
        }),
        isNull,
      );
    });

    test('retirer soi-meme : aucun avis', () async {
      compte.maximum = 3;
      expect(
        await avisApres((ControleurPreferencesMushaf s) async {
          s.retirerPage(1);
        }),
        isNull,
      );
    });
  });

  test('un texte illisible garde ne casse rien', () async {
    telephone.valeurs['mushaf.signets.p1'] = '{casse';
    expect(await _lus(telephone, compte), isEmpty);
    expect(GesteSignet.depuis(<String, Object?>{'page': 605}), isNull);
  });
}
