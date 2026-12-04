// Captures de recette FERMETURE-15 (directeur, 03/12/2026) : « Il faut que le
// chrono et la coupure coincident. Mais avant la coupure, il faut peut-etre
// un compte a rebours ou bien un signal fort pour signaler a l'enseignant que
// c'est bon. Il faut aussi la cloche qui sonne. »
//
// Scenes, a 412 (telephone) et 1280 (ordinateur), en francais et en arabe :
//   cloche       a la fin prevue, chez tous (l'eleve ici) ;
//   cinq         « La salle ferme dans 5 minutes », chez l'enseignant ;
//   (le bandeau et le compte a rebours sous l'en-tete et le chrono : D)
//   compte_ens   la derniere minute, en grand, chez l'enseignant ;
//   compte_eleve la derniere minute, en bandeau, chez l'eleve ;
//   coupe_ens    la salle coupee par le serveur : l'ecran de fin de
//                l'enseignant (cahier de transmission), sans « Retourner dans
//                la salle » ; c'est l'ecran que la vraie salle monte (test
//                « FERMETURE-15 » de `test/features/salle_test.dart`) ;
//   coupe_eleve  la salle coupee par le serveur : « Seance terminee ».
//
// **Captures de test, pas de la vraie application** : la salle est celle des
// donnees de demonstration (`DonneesSeanceDemo`), sans serveur ; l'horloge
// est figee a l'instant de la scene. Sautees sans CAPTURE_DIR.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/tc_horloge/chrono_seance.dart';
import 'package:rewayah_academy/features/salle/fin_seance_salle.dart';
import 'package:rewayah_academy/features/salle_seance/actions_seance.dart';
import 'package:rewayah_academy/features/salle_seance/chrono_salle.dart'
    show heureServeurConnueProvider, horlogeChronoProvider;
import 'package:rewayah_academy/features/salle_seance/resultat_seance.dart';
import 'package:rewayah_academy/features/salle_seance/salle_seance.dart';
import 'package:rewayah_academy/features/salle_seance/vue_seance.dart';

import '../support/demo/seance_demo.dart';
import 'outil_capture.dart';

class _Cloche implements JoueurCloche {
  @override
  Future<bool> sonner() async => true;
}

void _rien() {}

final DateTime _fin = DateTime.utc(2026, 12, 3, 18);
final BornesChrono _bornes = BornesChrono(
  debutUtc: DateTime.utc(2026, 12, 3, 17),
  finPrevueUtc: _fin,
  depassementMax: const Duration(minutes: 15),
);

const List<(Size, double, String)> _cadres = <(Size, double, String)>[
  (Size(412, 915), 3, '412'),
  (Size(1280, 800), 1, '1280'),
];

// Revue adverse du 04/12 (F) : le chrono de la salle lit les memes bornes
// et la meme horloge que la couche de fin (jamais « 32 min restantes » a
// cote de « 0:42 »).
Widget _salle(RoleSeance role) => SalleSeance(
  vue: DonneesSeanceDemo.vue(
    role,
    EtatDemoSalle.repos,
  ).copyWith(chrono: _bornes),
  local: const EtatLocalSeance(microOuvert: true, cameraAllumee: true),
  actions: const ActionsSeance(onRetour: _rien, onQuitter: _rien),
);

Widget _couche(RoleSeance role) => CoucheFinSeance(
  seanceId: 's1',
  fin: FinDeSalle.depuisBornes(_bornes),
  enseignant: role == RoleSeance.enseignant,
  child: _salle(role),
);

/// (nom, ecran, instant de l'horloge apres la fin prevue).
final List<(String, Widget Function(), Duration)> _scenes =
    <(String, Widget Function(), Duration)>[
      ('cloche', () => _couche(RoleSeance.eleve), Duration.zero),
      (
        'cinq',
        () => _couche(RoleSeance.enseignant),
        const Duration(minutes: 10),
      ),
      (
        'compte_ens',
        () => _couche(RoleSeance.enseignant),
        const Duration(minutes: 14, seconds: 18),
      ),
      (
        'compte_eleve',
        () => _couche(RoleSeance.eleve),
        const Duration(minutes: 14, seconds: 18),
      ),
      (
        'coupe_ens',
        () => FinSeanceEnseignant(
          vue: DonneesSeanceDemo.vue(RoleSeance.enseignant, EtatDemoSalle.fin)
              .copyWith(
                fin: FinSeance(
                  finA: _fin.add(const Duration(minutes: 15)),
                  cahierACompleter: true,
                ),
              ),
          actions: ActionsSeance(onRetour: _rien, onNaviguer: (String _) {}),
          onOuvrirCahier: _rien,
          onRevenirJournee: _rien,
          // Salle close par le serveur : aucun retour dans la salle.
        ),
        const Duration(minutes: 15),
      ),
      (
        'coupe_eleve',
        () => ResultatSeance(
          issue: IssueSeance.terminee,
          finA: _fin.add(const Duration(minutes: 15)),
          onRetour: _rien,
        ),
        const Duration(minutes: 15),
      ),
    ];

Future<void> _prendre(
  WidgetTester tester,
  String nom,
  Widget ecran,
  Duration apresFin, {
  required Size cadre,
  required double densite,
}) async {
  fixerVueCapture(tester, cadre, densite);
  final DateTime instant = _fin.add(apresFin);
  await tester.pumpWidget(
    hoteCapture(
      ecran,
      surcharges: <Override>[
        horlogeChronoProvider.overrideWithValue(() => instant),
        heureServeurConnueProvider.overrideWithValue(true),
        joueurClocheProvider.overrideWithValue(_Cloche()),
        memoireClochesProvider.overrideWithValue(
          MemoireClochesAppareil(
            lire: (String _) => null,
            ecrire: (String _, String _) {},
          ),
        ),
      ],
    ),
  );
  await stabiliser(tester);
  expect(tester.takeException(), isNull);
  debugPrint('PNG ${await capturer(tester, nom)}');
  await tester.pumpWidget(const SizedBox());
}

void main() {
  group('Capture : FERMETURE-15', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      for (final (String scene, Widget Function() ecran, Duration apres)
          in _scenes) {
        for (final (Size cadre, double densite, String largeur) in _cadres) {
          final String nom = 'fermeture15_${scene}_${largeur}_${langue.name}';
          testWidgets(nom, (WidgetTester tester) async {
            await tester.runAsync(() => LocaleSettings.setLocale(langue));
            await _prendre(
              tester,
              nom,
              ecran(),
              apres,
              cadre: cadre,
              densite: densite,
            );
          });
        }
      }
    }
  });
}
