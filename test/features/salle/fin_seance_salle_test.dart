// FERMETURE-15 (directeur, 03/12/2026) : « Il faut que le chrono et la
// coupure coincident. [...] Il faut aussi la cloche qui sonne. »
//
// Une seule horloge : l'heure de la coupure (fin prevue + depassement servi
// par le serveur) arrete le chrono, place l'avertissement, le compte a
// rebours, et la demande de verification au serveur. La cloche sonne une
// fois par seance, jamais a la reconnexion.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/tc_groupe/libelles_tc_groupe.dart';
import 'package:rewayah_academy/core/tc_horloge/chrono_seance.dart';
import 'package:rewayah_academy/features/salle/fin_seance_salle.dart';
import 'package:rewayah_academy/features/salle_seance/chrono_salle.dart'
    show horlogeChronoProvider;

import '../../capture/outil_capture.dart';

class _ClocheFactice implements JoueurCloche {
  _ClocheFactice({this.jouee = true});

  final bool jouee;
  int sonneries = 0;

  @override
  Future<bool> sonner() async {
    sonneries++;
    return jouee;
  }
}

/// Une horloge que le test avance.
class _Horloge {
  _Horloge(this.maintenant);
  DateTime maintenant;
  DateTime lire() => maintenant;
}

final DateTime _debut = DateTime.utc(2026, 12, 3, 17);
final DateTime _fin = DateTime.utc(2026, 12, 3, 18);

BornesChrono _bornes(int graceMinutes) => BornesChrono(
  debutUtc: _debut,
  finPrevueUtc: _fin,
  depassementMax: Duration(minutes: graceMinutes),
);

Future<void> _monter(
  WidgetTester tester, {
  required _Horloge horloge,
  required _ClocheFactice cloche,
  required BornesChrono bornes,
  bool enseignant = false,
  ProviderContainer? conteneur,
  String seanceId = 's1',
}) async {
  fixerVueCapture(tester, const Size(412, 900), 1);
  final Widget couche = CoucheFinSeance(
    seanceId: seanceId,
    bornes: bornes,
    enseignant: enseignant,
    child: const SizedBox.expand(),
  );
  // Avec [conteneur], la salle se remonte dans le meme conteneur que la
  // premiere fois : c'est ce que fait une reconnexion dans l'application.
  await tester.pumpWidget(
    conteneur == null
        ? hoteCapture(
            couche,
            surcharges: <Override>[
              horlogeChronoProvider.overrideWithValue(horloge.lire),
              joueurClocheProvider.overrideWithValue(cloche),
            ],
          )
        : UncontrolledProviderScope(
            container: conteneur,
            child: hoteCapture(couche),
          ),
  );
  await tester.pump();
}

/// Avance l'horloge et le temps du test ensemble.
Future<void> _avancer(
  WidgetTester tester,
  _Horloge horloge,
  Duration duree,
) async {
  horloge.maintenant = horloge.maintenant.add(duree);
  await tester.pump(duree);
  await tester.pump();
}

void main() {
  group('Phase de fin de seance (logique pure)', () {
    test('grace 15 : finie a la fin, avertissement a coupure - 5 min, '
        'compte a rebours a coupure - 60 s, coupure a fin + 15', () {
      final BornesChrono b = _bornes(15);
      expect(heureDeCoupure(b), _fin.add(const Duration(minutes: 15)));
      PhaseFinSalle a(Duration apresFin) =>
          phaseFinSalle(b, _fin.add(apresFin));
      expect(a(const Duration(seconds: -1)), PhaseFinSalle.avant);
      expect(a(Duration.zero), PhaseFinSalle.finie);
      expect(a(const Duration(minutes: 9, seconds: 59)), PhaseFinSalle.finie);
      expect(a(const Duration(minutes: 10)), PhaseFinSalle.avertissement);
      expect(a(const Duration(minutes: 14)), PhaseFinSalle.compteARebours);
      expect(
        a(const Duration(minutes: 14, seconds: 59)),
        PhaseFinSalle.compteARebours,
      );
      expect(a(const Duration(minutes: 15)), PhaseFinSalle.coupure);
    });

    test('grace reglee a 10 : le chrono, le bandeau et la coupure se '
        'decalent ensemble', () {
      for (final int grace in <int>[15, 10]) {
        final BornesChrono b = _bornes(grace);
        final DateTime coupure = _fin.add(Duration(minutes: grace));
        // La coupure, c'est l'arret du chrono.
        expect(heureDeCoupure(b), b.finDepassementUtc);
        expect(heureDeCoupure(b), coupure);
        const Duration seconde = Duration(seconds: 1);
        expect(
          ChronoSeance.a(b, coupure.subtract(seconde)).phase,
          PhaseChrono.depassement,
        );
        expect(ChronoSeance.a(b, coupure).phase, PhaseChrono.prevuEcoule);
        expect(
          phaseFinSalle(b, coupure.subtract(seconde)),
          isNot(PhaseFinSalle.coupure),
        );
        expect(phaseFinSalle(b, coupure), PhaseFinSalle.coupure);
        // Le bandeau des cinq minutes, sur la meme heure.
        final DateTime bandeau = coupure.subtract(const Duration(minutes: 5));
        expect(
          phaseFinSalle(b, bandeau.subtract(seconde)),
          PhaseFinSalle.finie,
        );
        expect(phaseFinSalle(b, bandeau), PhaseFinSalle.avertissement);
      }
    });

    test('sans depassement, tout tombe a la fin prevue', () {
      final BornesChrono b = _bornes(0);
      expect(heureDeCoupure(b), _fin);
      expect(
        phaseFinSalle(b, _fin.subtract(const Duration(minutes: 5))),
        PhaseFinSalle.avertissement,
      );
      expect(phaseFinSalle(b, _fin), PhaseFinSalle.coupure);
    });

    test('les secondes restantes s\'arrondissent au-dessus, jamais sous '
        'zero', () {
      expect(
        secondesAvantCoupure(
          _fin,
          _fin.subtract(const Duration(milliseconds: 1)),
        ),
        1,
      );
      expect(
        secondesAvantCoupure(_fin, _fin.subtract(const Duration(seconds: 42))),
        42,
      );
      expect(
        secondesAvantCoupure(_fin, _fin.add(const Duration(seconds: 3))),
        0,
      );
    });

    test('l\'heure du serveur se dit sur l\'horloge de l\'appareil', () {
      expect(heureServeurSurAppareil(null, DateTime.now), isNull);
      // Le serveur avance de 90 s sur l'appareil.
      final DateTime pour = heureServeurSurAppareil(
        _fin,
        () => DateTime.now().toUtc().add(const Duration(seconds: 90)),
      )!;
      expect(
        (_fin.difference(pour) - const Duration(seconds: 90)).abs(),
        lessThan(const Duration(seconds: 1)),
      );
    });
  });

  group('La couche de fin de seance', () {
    setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

    testWidgets('la cloche sonne une fois a la fin prevue, pour tous, avec '
        '« La seance est finie. La salle ferme a HH:MM. »', (
      WidgetTester tester,
    ) async {
      final _Horloge horloge = _Horloge(
        _fin.subtract(const Duration(seconds: 2)),
      );
      final _ClocheFactice cloche = _ClocheFactice();
      await _monter(
        tester,
        horloge: horloge,
        cloche: cloche,
        bornes: _bornes(15),
      );
      expect(find.byKey(CoucheFinSeance.cleFinie), findsNothing);
      expect(cloche.sonneries, 0);
      await _avancer(tester, horloge, const Duration(seconds: 2));
      expect(cloche.sonneries, 1);
      expect(find.text(t.salle.finSeance.finieTitre), findsOneWidget);
      expect(
        find.textContaining(
          t.salle.finSeance.fermeA(heure: '').replaceAll('.', ''),
        ),
        findsOneWidget,
      );
      // L'eleve n'a pas l'avertissement des cinq minutes.
      await _avancer(tester, horloge, const Duration(minutes: 10));
      expect(find.byKey(CoucheFinSeance.cleAvertissement), findsNothing);
      expect(cloche.sonneries, 1);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('une reconnexion (la couche remontee) ne rejoue pas la '
        'cloche', (WidgetTester tester) async {
      final _Horloge horloge = _Horloge(
        _fin.subtract(const Duration(seconds: 1)),
      );
      final _ClocheFactice cloche = _ClocheFactice();
      final ProviderContainer conteneur = ProviderContainer(
        overrides: <Override>[
          horlogeChronoProvider.overrideWithValue(horloge.lire),
          joueurClocheProvider.overrideWithValue(cloche),
        ],
      );
      addTearDown(conteneur.dispose);
      await _monter(
        tester,
        horloge: horloge,
        cloche: cloche,
        bornes: _bornes(15),
        conteneur: conteneur,
      );
      await _avancer(tester, horloge, const Duration(seconds: 1));
      expect(cloche.sonneries, 1);
      // La salle se demonte (reconnexion) puis revient, juste apres la fin.
      await tester.pumpWidget(const SizedBox());
      await _avancer(tester, horloge, const Duration(seconds: 3));
      await _monter(
        tester,
        horloge: horloge,
        cloche: cloche,
        bornes: _bornes(15),
        conteneur: conteneur,
      );
      expect(cloche.sonneries, 1);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('une salle ouverte bien apres la fin ne fait pas sonner la '
        'cloche', (WidgetTester tester) async {
      final _Horloge horloge = _Horloge(_fin.add(const Duration(minutes: 3)));
      final _ClocheFactice cloche = _ClocheFactice();
      await _monter(
        tester,
        horloge: horloge,
        cloche: cloche,
        bornes: _bornes(15),
      );
      expect(cloche.sonneries, 0);
      expect(find.byKey(CoucheFinSeance.cleFinie), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('son refuse par l\'appareil : la phrase reste a l\'ecran '
        'jusqu\'au compte a rebours', (WidgetTester tester) async {
      final _Horloge horloge = _Horloge(_fin);
      final _ClocheFactice cloche = _ClocheFactice(jouee: false);
      await _monter(
        tester,
        horloge: horloge,
        cloche: cloche,
        bornes: _bornes(15),
      );
      await tester.pump();
      expect(cloche.sonneries, 1);
      await _avancer(tester, horloge, const Duration(minutes: 5));
      expect(find.byKey(CoucheFinSeance.cleFinie), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('l\'enseignant lit « La salle ferme dans 5 minutes » a la '
        'coupure - 5 min (grace 10 : a fin + 5)', (WidgetTester tester) async {
      final _Horloge horloge = _Horloge(
        _fin.add(const Duration(minutes: 4, seconds: 59)),
      );
      await _monter(
        tester,
        horloge: horloge,
        cloche: _ClocheFactice(),
        bornes: _bornes(10),
        enseignant: true,
      );
      expect(find.byKey(CoucheFinSeance.cleAvertissement), findsNothing);
      await _avancer(tester, horloge, const Duration(seconds: 1));
      expect(find.byKey(CoucheFinSeance.cleAvertissement), findsOneWidget);
      expect(find.text(t.salle.finSeance.fermeDansCinqTitre), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('la derniere minute : le compte a rebours descend chaque '
        'seconde, en grand chez l\'enseignant', (WidgetTester tester) async {
      final _Horloge horloge = _Horloge(_fin.add(const Duration(minutes: 14)));
      await _monter(
        tester,
        horloge: horloge,
        cloche: _ClocheFactice(),
        bornes: _bornes(15),
        enseignant: true,
      );
      expect(find.byKey(CoucheFinSeance.cleCompteFort), findsOneWidget);
      expect(find.text('1:00'), findsOneWidget);
      await _avancer(tester, horloge, const Duration(seconds: 18));
      expect(find.text('0:42'), findsOneWidget);
      await _avancer(tester, horloge, const Duration(seconds: 42));
      // La sortie du compte a rebours se joue (AnimatedSwitcher).
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byKey(CoucheFinSeance.cleCompteFort), findsNothing);
      expect(find.byKey(CoucheFinSeance.cleCoupure), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('l\'eleve voit le compte a rebours en bandeau, une seule '
        'annonce pour le lecteur d\'ecran', (WidgetTester tester) async {
      final SemanticsHandle semantique = tester.ensureSemantics();
      final _Horloge horloge = _Horloge(
        _fin.add(const Duration(minutes: 14, seconds: 30)),
      );
      await _monter(
        tester,
        horloge: horloge,
        cloche: _ClocheFactice(),
        bornes: _bornes(15),
      );
      expect(find.byKey(CoucheFinSeance.cleCompte), findsOneWidget);
      expect(find.byKey(CoucheFinSeance.cleCompteFort), findsNothing);
      expect(
        find.text(
          LibellesGroupe.insecable(t.salle.finSeance.compteTitre(secondes: 30)),
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(t.salle.finSeance.compteSemantique),
        findsOneWidget,
      );
      semantique.dispose();
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('hors de la salle (actif faux), rien n\'est dit et rien ne '
        'sonne', (WidgetTester tester) async {
      final _Horloge horloge = _Horloge(_fin);
      final _ClocheFactice cloche = _ClocheFactice();
      fixerVueCapture(tester, const Size(412, 900), 1);
      await tester.pumpWidget(
        hoteCapture(
          CoucheFinSeance(
            seanceId: 's1',
            bornes: _bornes(15),
            enseignant: true,
            actif: false,
            child: const SizedBox.expand(),
          ),
          surcharges: <Override>[
            horlogeChronoProvider.overrideWithValue(horloge.lire),
            joueurClocheProvider.overrideWithValue(cloche),
          ],
        ),
      );
      await tester.pump();
      expect(cloche.sonneries, 0);
      expect(find.byKey(CoucheFinSeance.cleFinie), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
