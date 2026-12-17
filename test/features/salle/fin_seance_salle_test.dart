// FERMETURE-15 (directeur, 03/12/2026) : « Il faut que le chrono et la
// coupure coincident. [...] Il faut aussi la cloche qui sonne. »
//
// Une seule horloge : l'heure de la coupure (fin prevue + depassement servi
// par le serveur) arrete le chrono, place l'avertissement, le compte a
// rebours, et la demande de verification au serveur. La cloche sonne une
// fois par seance, jamais a la reconnexion.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/tc_horloge/chrono_seance.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/features/accueil_famille/ancre_horloge_serveur.dart';
import 'package:rewayah_academy/features/salle/fin_seance_salle.dart';

import 'package:rewayah_academy/features/salle_seance/chrono_salle.dart'
    show heureServeurConnueProvider, horlogeChronoProvider;

import '../../capture/outil_capture.dart';

class _ClocheFactice implements JoueurCloche {
  _ClocheFactice({this.jouee = true});

  bool jouee;
  int sonneries = 0;

  @override
  Future<bool> sonner() async {
    sonneries++;
    return jouee;
  }
}

/// Une cloche dont la lecture leve une exception (navigateur).
class _ClocheEnPanne extends _ClocheFactice {
  @override
  Future<bool> sonner() async {
    sonneries++;
    throw StateError('NotAllowedError');
  }
}

/// Une memoire des cloches vide, propre a un test.
MemoireClochesAppareil memoireClochesVierge([Map<String, String>? stock]) {
  final Map<String, String> valeurs = stock ?? <String, String>{};
  return MemoireClochesAppareil(
    lire: (String c) => valeurs[c],
    ecrire: (String c, String v) => valeurs[c] = v,
  );
}

/// Aucune heure du serveur (l'horloge du test seule) : sans relecture
/// differee de l'ancre (second passage, point 1), aucun minuteur ne reste.
Future<AncreServeur?> _sansAncre(Ref _) async => null;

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

/// Ce que le lecteur d'ecran lit de la ligne de fin (contient [texte]).
Finder _lu(String texte) => find.byWidgetPredicate(
  (Widget w) => w is Semantics && (w.properties.label ?? '').contains(texte),
);

/// SALLE-DECOMPTE-BARRE : la fin se dit dans la barre du haut
/// ([DecompteFinSeance]) ; la salle de ces tests n'est que cette ligne.
class _Barre extends StatelessWidget {
  const _Barre();

  @override
  Widget build(BuildContext context) => const Align(
    alignment: AlignmentDirectional.topStart,
    child: DecompteFinSeance(),
  );
}

Future<void> _monter(
  WidgetTester tester, {
  required _Horloge horloge,
  required _ClocheFactice cloche,
  BornesChrono? bornes,
  FinDeSalle? fin,
  bool enseignant = false,
  ProviderContainer? conteneur,
  String seanceId = 's1',
  VoidCallback? surCoupure,
  bool heureServeur = true,
  Size taille = const Size(412, 900),
}) async {
  fixerVueCapture(tester, taille, 1);
  final Widget couche = CoucheFinSeance(
    seanceId: seanceId,
    fin: fin ?? FinDeSalle.depuisBornes(bornes!),
    enseignant: enseignant,
    surCoupure: surCoupure,
    child: const _Barre(),
  );
  // Avec [conteneur], la salle se remonte dans le meme conteneur que la
  // premiere fois : c'est ce que fait une reconnexion dans l'application.
  await tester.pumpWidget(
    conteneur == null
        ? hoteCapture(
            couche,
            surcharges: <Override>[
              horlogeChronoProvider.overrideWithValue(horloge.lire),
              ancreServeurMesureeProvider.overrideWith(_sansAncre),
              heureServeurConnueProvider.overrideWithValue(heureServeur),
              joueurClocheProvider.overrideWithValue(cloche),
              memoireClochesProvider.overrideWithValue(memoireClochesVierge()),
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
  // SALLE-DECOMPTE-BARRE : la ligne de la barre se mesure avec les vraies
  // polices (la phrase entiere ou rien).
  setUpAll(chargerPolicesDuDepot);
  group('Phase de fin de seance (logique pure)', () {
    test('grace 15 : finie a la fin, avertissement a coupure - 5 min, '
        'compte a rebours a coupure - 60 s, coupure a fin + 15', () {
      final BornesChrono b = _bornes(15);
      expect(b.finDepassementUtc, _fin.add(const Duration(minutes: 15)));
      PhaseFinSalle a(Duration apresFin) =>
          phaseFinSalle(FinDeSalle.depuisBornes(b), _fin.add(apresFin));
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
        expect(b.finDepassementUtc, b.finDepassementUtc);
        expect(b.finDepassementUtc, coupure);
        const Duration seconde = Duration(seconds: 1);
        expect(
          ChronoSeance.a(b, coupure.subtract(seconde)).phase,
          PhaseChrono.depassement,
        );
        expect(ChronoSeance.a(b, coupure).phase, PhaseChrono.prevuEcoule);
        expect(
          phaseFinSalle(FinDeSalle.depuisBornes(b), coupure.subtract(seconde)),
          isNot(PhaseFinSalle.coupure),
        );
        expect(
          phaseFinSalle(FinDeSalle.depuisBornes(b), coupure),
          PhaseFinSalle.coupure,
        );
        // Le bandeau des cinq minutes, sur la meme heure.
        final DateTime bandeau = coupure.subtract(const Duration(minutes: 5));
        expect(
          phaseFinSalle(FinDeSalle.depuisBornes(b), bandeau.subtract(seconde)),
          PhaseFinSalle.finie,
        );
        expect(
          phaseFinSalle(FinDeSalle.depuisBornes(b), bandeau),
          PhaseFinSalle.avertissement,
        );
      }
    });

    test('sans depassement, tout tombe a la fin prevue', () {
      final BornesChrono b = _bornes(0);
      expect(b.finDepassementUtc, _fin);
      expect(
        phaseFinSalle(
          FinDeSalle.depuisBornes(b),
          _fin.subtract(const Duration(minutes: 5)),
        ),
        PhaseFinSalle.avertissement,
      );
      expect(
        phaseFinSalle(FinDeSalle.depuisBornes(b), _fin),
        PhaseFinSalle.coupure,
      );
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
        taille: const Size(1280, 800),
      );
      expect(find.byKey(CoucheFinSeance.cleFinie), findsNothing);
      expect(cloche.sonneries, 0);
      await _avancer(tester, horloge, const Duration(seconds: 2));
      expect(cloche.sonneries, 1);
      expect(find.text(t.salle.finSeance.finieTitre), findsOneWidget);
      // SALLE-DECOMPTE-BARRE : une ligne dans la barre ; l'heure de la
      // fermeture est dite au lecteur d'ecran.
      expect(
        _lu(t.salle.finSeance.fermeA(heure: '').replaceAll('.', '')),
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
          ancreServeurMesureeProvider.overrideWith(_sansAncre),
          joueurClocheProvider.overrideWithValue(cloche),
          memoireClochesProvider.overrideWithValue(memoireClochesVierge()),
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

    // Revue adverse du 04/12 (J, arbitrage) : une fois par seance, meme
    // apres un rechargement de la page (nouveau conteneur, meme appareil).
    testWidgets('J : la cloche a sonne, la page se recharge trois secondes '
        'apres la fin : elle ne sonne pas de nouveau', (
      WidgetTester tester,
    ) async {
      final Map<String, String> appareil = <String, String>{};
      final _Horloge horloge = _Horloge(
        _fin.subtract(const Duration(seconds: 1)),
      );
      final _ClocheFactice cloche = _ClocheFactice();
      ProviderContainer page() {
        final ProviderContainer c = ProviderContainer(
          overrides: <Override>[
            horlogeChronoProvider.overrideWithValue(horloge.lire),
            ancreServeurMesureeProvider.overrideWith(_sansAncre),
            heureServeurConnueProvider.overrideWithValue(true),
            joueurClocheProvider.overrideWithValue(cloche),
            memoireClochesProvider.overrideWithValue(
              memoireClochesVierge(appareil),
            ),
          ],
        );
        addTearDown(c.dispose);
        return c;
      }

      await _monter(
        tester,
        horloge: horloge,
        cloche: cloche,
        bornes: _bornes(15),
        conteneur: page(),
      );
      await _avancer(tester, horloge, const Duration(seconds: 1));
      expect(cloche.sonneries, 1);
      // Rechargement : tout l'etat en memoire est perdu, l'appareil garde sa
      // marque.
      await tester.pumpWidget(const SizedBox());
      await _avancer(tester, horloge, const Duration(seconds: 3));
      await _monter(
        tester,
        horloge: horloge,
        cloche: cloche,
        bornes: _bornes(15),
        conteneur: page(),
      );
      await _avancer(tester, horloge, const Duration(seconds: 1));
      expect(
        cloche.sonneries,
        1,
        reason: 'rechargement : pas de seconde cloche',
      );
      // Une autre seance sonne, elle.
      await tester.pumpWidget(const SizedBox());
      await _monter(
        tester,
        horloge: horloge,
        cloche: cloche,
        bornes: _bornes(15),
        conteneur: page(),
        seanceId: 's2',
      );
      expect(cloche.sonneries, 2);
      await tester.pumpWidget(const SizedBox());
    });

    test('J : les marques de plus de deux jours sont effacees', () {
      final Map<String, String> appareil = <String, String>{};
      final MemoireClochesAppareil m = memoireClochesVierge(appareil);
      m.noter('ancienne', _fin.subtract(const Duration(days: 3)));
      m.noter('hier', _fin.subtract(const Duration(days: 1)));
      expect(m.dejaSonnee('ancienne'), isTrue);
      m.noter('aujourd_hui', _fin);
      expect(m.dejaSonnee('ancienne'), isFalse);
      expect(m.dejaSonnee('hier'), isTrue);
      expect(m.dejaSonnee('aujourd_hui'), isTrue);
      // Un stockage illisible ne casse rien.
      appareil[MemoireClochesAppareil.cle] = 'pas du json';
      expect(m.dejaSonnee('hier'), isFalse);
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
        taille: const Size(1280, 800),
      );
      await tester.pump();
      expect(cloche.sonneries, 1);
      await _avancer(tester, horloge, const Duration(minutes: 5));
      expect(find.byKey(CoucheFinSeance.cleFinie), findsOneWidget);
      // Revue finale (point 6) : le son refuse offre « Entendre la cloche ».
      expect(find.byKey(CoucheFinSeance.cleEntendreCloche), findsOneWidget);
      expect(find.text(t.salle.finSeance.entendreCloche), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    for (final Size taille in <Size>[
      const Size(412, 900),
      const Size(1280, 800),
    ]) {
      testWidgets('pilote du 04/12 (2) : la lecture leve une exception : la '
          'cloche est muette, « Entendre la cloche » est offert, et un toucher '
          'en exception ne casse rien (${taille.width.toInt()})', (
        WidgetTester tester,
      ) async {
        final _Horloge horloge = _Horloge(_fin);
        final _ClocheEnPanne cloche = _ClocheEnPanne();
        await _monter(
          tester,
          horloge: horloge,
          cloche: cloche,
          bornes: _bornes(15),
          taille: taille,
        );
        await tester.pump();
        await tester.pump();
        expect(cloche.sonneries, 1);
        expect(find.byKey(CoucheFinSeance.cleEntendreCloche), findsOneWidget);
        await tester.tap(find.byKey(CoucheFinSeance.cleEntendreCloche));
        await tester.pump();
        await tester.pump();
        expect(cloche.sonneries, 2);
        expect(tester.takeException(), isNull);
        expect(find.byKey(CoucheFinSeance.cleEntendreCloche), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      });
    }

    testWidgets('revue finale (5) : au telephone, une seule ligne, le titre '
        'seul ; le son refuse offre « Entendre la cloche », et la ligne ne '
        'reste que sa duree normale', (WidgetTester tester) async {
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
      expect(find.byKey(CoucheFinSeance.cleFinie), findsOneWidget);
      expect(find.text(t.salle.finSeance.finieTitre), findsOneWidget);
      // Le titre seul : l'heure de fermeture n'est pas dite au telephone.
      expect(
        find.textContaining(
          t.salle.finSeance.fermeA(heure: '').replaceAll('.', ''),
        ),
        findsNothing,
      );
      expect(find.byKey(CoucheFinSeance.cleEntendreCloche), findsOneWidget);
      // Une seule ligne : le lien est au bout du titre, sur le meme axe
      // (jamais dessous).
      final Offset titre = tester.getCenter(
        find.text(t.salle.finSeance.finieTitre),
      );
      final Offset lien = tester.getCenter(
        find.byKey(CoucheFinSeance.cleEntendreCloche),
      );
      expect((titre.dy - lien.dy).abs(), lessThan(1));
      // Sa duree normale, meme le son refuse.
      await _avancer(
        tester,
        horloge,
        AppMouvement.annonceGesteMaintien * 2 + const Duration(seconds: 1),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(find.byKey(CoucheFinSeance.cleFinie), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    for (final Size taille in <Size>[
      const Size(412, 900),
      const Size(1280, 800),
    ]) {
      testWidgets('revue finale (5) : « Entendre la cloche » touche joue la '
          'cloche (${taille.width.toInt()})', (WidgetTester tester) async {
        final _Horloge horloge = _Horloge(_fin);
        final _ClocheFactice cloche = _ClocheFactice(jouee: false);
        await _monter(
          tester,
          horloge: horloge,
          cloche: cloche,
          bornes: _bornes(15),
          taille: taille,
        );
        await tester.pump();
        expect(cloche.sonneries, 1);
        cloche.jouee = true;
        await tester.tap(find.byKey(CoucheFinSeance.cleEntendreCloche));
        await tester.pump();
        await tester.pump();
        expect(cloche.sonneries, 2);
        // La cloche entendue, le lien disparait.
        expect(find.byKey(CoucheFinSeance.cleEntendreCloche), findsNothing);
        await tester.pumpWidget(const SizedBox());
      });
    }

    testWidgets('arbitrage de 04:35 (3) : entree avant la fin, application '
        'en arriere-plan a la fin ; retour a fin + 30 s : la cloche sonne une '
        'fois, et un second retour ne la rejoue pas', (
      WidgetTester tester,
    ) async {
      final _Horloge horloge = _Horloge(
        _fin.subtract(const Duration(seconds: 5)),
      );
      final _ClocheFactice cloche = _ClocheFactice();
      await _monter(
        tester,
        horloge: horloge,
        cloche: cloche,
        bornes: _bornes(15),
      );
      expect(cloche.sonneries, 0);
      // L'application passe en arriere-plan ; le minuteur ne se reveille pas
      // a l'heure (le temps du test n'avance pas).
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      horloge.maintenant = _fin.add(const Duration(seconds: 30));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump();
      expect(cloche.sonneries, 1);
      // Second retour, une minute plus tard : une seule cloche.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      horloge.maintenant = _fin.add(const Duration(seconds: 90));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(cloche.sonneries, 1);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('arbitrage de 04:35 (3) : entree a fin + 30 s, pas de '
        'cloche', (WidgetTester tester) async {
      final _Horloge horloge = _Horloge(_fin.add(const Duration(seconds: 30)));
      final _ClocheFactice cloche = _ClocheFactice();
      await _monter(
        tester,
        horloge: horloge,
        cloche: cloche,
        bornes: _bornes(15),
      );
      await _avancer(tester, horloge, const Duration(seconds: 30));
      expect(cloche.sonneries, 0);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('arbitrage de 04:35 (3) : de retour apres la coupure, pas '
        'de cloche', (WidgetTester tester) async {
      final _Horloge horloge = _Horloge(
        _fin.subtract(const Duration(seconds: 5)),
      );
      final _ClocheFactice cloche = _ClocheFactice();
      await _monter(
        tester,
        horloge: horloge,
        cloche: cloche,
        fin: FinDeSalle(
          finPrevueUtc: _fin,
          coupureUtc: _fin.add(const Duration(minutes: 15)),
        ),
      );
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      horloge.maintenant = _fin.add(const Duration(minutes: 16));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump();
      expect(cloche.sonneries, 0);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('revue finale (4) : l\'avertissement expire onglet cache '
        'revient pour toute sa duree au retour', (WidgetTester tester) async {
      final DateTime coupure = _fin.add(const Duration(minutes: 10));
      final _Horloge horloge = _Horloge(
        coupure.subtract(avanceAvertissementFin),
      );
      await _monter(
        tester,
        horloge: horloge,
        cloche: _ClocheFactice(),
        fin: FinDeSalle(finPrevueUtc: _fin, coupureUtc: coupure),
        enseignant: true,
      );
      expect(find.byKey(CoucheFinSeance.cleAvertissement), findsOneWidget);
      // L'onglet est cache : l'avertissement expire sans etre lu.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await _avancer(
        tester,
        horloge,
        maintienAvertissementFin + const Duration(minutes: 1),
      );
      // Onglet cache, aucune image n'est dessinee : l'avertissement a
      // expire (30 s) sans etre vu.
      // Retour : il revient, pour toute sa duree.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byKey(CoucheFinSeance.cleAvertissement), findsOneWidget);
      await _avancer(
        tester,
        horloge,
        maintienAvertissementFin - const Duration(seconds: 2),
      );
      expect(find.byKey(CoucheFinSeance.cleAvertissement), findsOneWidget);
      await _avancer(tester, horloge, const Duration(seconds: 3));
      await tester.pump(const Duration(seconds: 1));
      expect(find.byKey(CoucheFinSeance.cleAvertissement), findsNothing);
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
      expect(find.text(t.salle.finSeance.fermeDansTitre(n: 5)), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    // Revue adverse du 04/12 (E) : le temps restant reel, jamais « 5 minutes »
    // fige.
    test('E : minutes arrondies au-dessus, puis moins d\'une minute', () {
      final DateTime c = _fin.add(const Duration(minutes: 10));
      String a(int s) => titreFermeDans(c, c.subtract(Duration(seconds: s)));
      expect(a(300), t.salle.finSeance.fermeDansTitre(n: 5));
      expect(a(241), t.salle.finSeance.fermeDansTitre(n: 5));
      expect(a(240), t.salle.finSeance.fermeDansTitre(n: 4));
      expect(a(61), t.salle.finSeance.fermeDansTitre(n: 2));
      expect(a(60), t.salle.finSeance.fermeDansTitre(n: 1));
      expect(a(59), t.salle.finSeance.fermeDansMoinsUneMinute);
      expect(
        t.salle.finSeance.fermeDansTitre(n: 2),
        'La salle ferme dans 2\u00a0minutes',
      );
      expect(
        t.salle.finSeance.fermeDansTitre(n: 1),
        'La salle ferme dans 1\u00a0minute',
      );
    });

    test('E : en anglais et en arabe, le pluriel de chaque langue', () async {
      await LocaleSettings.setLocale(AppLocale.en);
      expect(
        t.salle.finSeance.fermeDansTitre(n: 1),
        'The room closes in 1\u00a0minute',
      );
      expect(
        t.salle.finSeance.fermeDansTitre(n: 3),
        'The room closes in 3\u00a0minutes',
      );
      expect(
        t.salle.finSeance.fermeDansMoinsUneMinute,
        'The room closes in less than a minute',
      );
      await LocaleSettings.setLocale(AppLocale.ar);
      expect(
        t.salle.finSeance.fermeDansTitre(n: 2),
        'تُغلق القاعة بعد دقيقتين',
      );
      expect(t.salle.finSeance.fermeDansTitre(n: 3), contains('دقائق'));
      expect(t.salle.finSeance.fermeDansTitre(n: 3), isNot(contains('minute')));
      await LocaleSettings.setLocale(AppLocale.fr);
    });

    testWidgets('E : rechargee a coupure - 2 min 10 s, l\'enseignant lit « 3 '
        'minutes », puis « 2 minutes » onze secondes plus tard', (
      WidgetTester tester,
    ) async {
      final DateTime coupure = _fin.add(const Duration(minutes: 10));
      final _Horloge horloge = _Horloge(
        coupure.subtract(const Duration(minutes: 2, seconds: 10)),
      );
      await _monter(
        tester,
        horloge: horloge,
        cloche: _ClocheFactice(),
        bornes: _bornes(10),
        enseignant: true,
      );
      expect(find.byKey(CoucheFinSeance.cleAvertissement), findsOneWidget);
      expect(find.text(t.salle.finSeance.fermeDansTitre(n: 3)), findsOneWidget);
      await _avancer(tester, horloge, const Duration(seconds: 11));
      expect(find.text(t.salle.finSeance.fermeDansTitre(n: 2)), findsOneWidget);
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
      // SALLE-DECOMPTE-BARRE : la valeur dans la barre, a la place du temps.
      expect(find.text('0:30'), findsOneWidget);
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
            fin: FinDeSalle.depuisBornes(_bornes(15)),
            enseignant: true,
            actif: false,
            child: const _Barre(),
          ),
          surcharges: <Override>[
            horlogeChronoProvider.overrideWithValue(horloge.lire),
            ancreServeurMesureeProvider.overrideWith(_sansAncre),
            joueurClocheProvider.overrideWithValue(cloche),
            memoireClochesProvider.overrideWithValue(memoireClochesVierge()),
          ],
        ),
      );
      await tester.pump();
      expect(cloche.sonneries, 0);
      expect(find.byKey(CoucheFinSeance.cleFinie), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });
  });

  // Revue du pilote du 04/12/2026 sur la PR 816.
  group('FERMETURE-15, revue du pilote', () {
    setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

    // Point 1 : la cloche sonne une fois a la fin prevue, quelle que soit la
    // phase (avec un depassement de 0, c'est l'heure de la coupure).
    for (final int grace in <int>[0, 3, 10, 15]) {
      testWidgets('point 1 : depassement de $grace min, la cloche sonne une '
          'fois a la fin prevue, et la fin est dite', (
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
          bornes: _bornes(grace),
        );
        expect(cloche.sonneries, 0);
        await _avancer(tester, horloge, const Duration(seconds: 2));
        expect(cloche.sonneries, 1, reason: 'depassement $grace');
        if (grace == 0) {
          expect(find.byKey(CoucheFinSeance.cleCoupure), findsOneWidget);
        } else {
          // L'eleve lit la fin, meme quand l'avertissement a commence.
          expect(find.byKey(CoucheFinSeance.cleFinie), findsOneWidget);
        }
        await _avancer(tester, horloge, Duration(minutes: grace + 1));
        expect(cloche.sonneries, 1, reason: 'une seule fois');
        await tester.pumpWidget(const SizedBox());
      });
    }

    // Point 2 : une seule source pour la seance, la reponse du serveur qui
    // ouvre la salle ; jamais une valeur de repli.
    test('point 2 : la coupure ne vient que du serveur qui ouvre la salle ; '
        'le chrono s\'y aligne (depassement de 5 min servi)', () {
      final BornesChrono repli = _bornes(15);
      AccesSalle acces({DateTime? finPrevue, DateTime? coupure}) => AccesSalle(
        urlServeur: 'wss://exemple.invalid',
        jeton: 'j',
        nomSalle: 'r',
        fournisseur: FournisseurVideo.cloud,
        role: 'teacher',
        capacites: const CapacitesSalle(
          peutPublier: true,
          peutPublierVideo: true,
          peutPublierDonnees: true,
          peutRecevoir: true,
          invisible: false,
        ),
        expireLe: _fin,
        finPrevueUtc: finPrevue,
        coupureUtc: coupure,
      );
      final DateTime cinq = _fin.add(const Duration(minutes: 5));
      final AccesSalle servi = acces(finPrevue: _fin, coupure: cinq);
      expect(
        finDeSalle(acces: servi, bornes: repli),
        FinDeSalle(finPrevueUtc: _fin, coupureUtc: cinq),
      );
      expect(bornesDuChrono(repli, servi)!.finDepassementUtc, cinq);
      // Rien de servi : la fin prevue des bornes, AUCUNE coupure.
      expect(
        finDeSalle(acces: acces(), bornes: repli),
        FinDeSalle(finPrevueUtc: _fin),
      );
      expect(bornesDuChrono(repli, acces()), repli);
      // Sans Classe ni seance lue : la fin servie suffit.
      expect(
        finDeSalle(acces: servi, bornes: null),
        FinDeSalle(finPrevueUtc: _fin, coupureUtc: cinq),
      );
      expect(finDeSalle(acces: acces(), bornes: null), isNull);
      final FinDeSalle f = FinDeSalle(finPrevueUtc: _fin, coupureUtc: cinq);
      expect(phaseFinSalle(f, _fin), PhaseFinSalle.avertissement);
      expect(
        phaseFinSalle(f, cinq.subtract(const Duration(seconds: 30))),
        PhaseFinSalle.compteARebours,
      );
      expect(phaseFinSalle(f, cinq), PhaseFinSalle.coupure);
    });

    testWidgets('point 2 : depassement de 10 min servi, entree sans Classe, '
        'l\'avertissement a fin + 5', (WidgetTester tester) async {
      final _Horloge horloge = _Horloge(
        _fin.add(const Duration(minutes: 4, seconds: 59)),
      );
      await _monter(
        tester,
        horloge: horloge,
        cloche: _ClocheFactice(),
        fin: FinDeSalle(
          finPrevueUtc: _fin,
          coupureUtc: _fin.add(const Duration(minutes: 10)),
        ),
        enseignant: true,
      );
      expect(find.byKey(CoucheFinSeance.cleAvertissement), findsNothing);
      await _avancer(tester, horloge, const Duration(seconds: 1));
      expect(find.byKey(CoucheFinSeance.cleAvertissement), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('point 2 : coupure pas encore servie, ni avertissement, ni '
        'compte a rebours, ni heure promise', (WidgetTester tester) async {
      final _Horloge horloge = _Horloge(
        _fin.subtract(const Duration(seconds: 1)),
      );
      final _ClocheFactice cloche = _ClocheFactice();
      await _monter(
        tester,
        horloge: horloge,
        cloche: cloche,
        fin: FinDeSalle(finPrevueUtc: _fin),
        enseignant: true,
      );
      await _avancer(tester, horloge, const Duration(seconds: 1));
      expect(cloche.sonneries, 1);
      expect(find.byKey(CoucheFinSeance.cleFinie), findsOneWidget);
      expect(
        find.textContaining(
          t.salle.finSeance.fermeA(heure: '').replaceAll('.', ''),
        ),
        findsNothing,
      );
      for (final int minute in <int>[5, 10, 14, 15, 20]) {
        horloge.maintenant = _fin.add(Duration(minutes: minute));
        await tester.pump(const Duration(minutes: 1));
        expect(find.byKey(CoucheFinSeance.cleAvertissement), findsNothing);
        expect(find.byKey(CoucheFinSeance.cleCompteFort), findsNothing);
        expect(find.byKey(CoucheFinSeance.cleCompte), findsNothing);
        expect(find.byKey(CoucheFinSeance.cleCoupure), findsNothing);
      }
      await tester.pumpWidget(const SizedBox());
    });

    // Point 4 : hors ligne a la coupure, la salle se quitte d'elle-meme.
    testWidgets('point 4 : reseau coupe a coupure - 30 s, la coupure locale '
        'est demandee une fois, a la coupure + la marge', (
      WidgetTester tester,
    ) async {
      final DateTime coupure = _fin.add(const Duration(minutes: 10));
      final _Horloge horloge = _Horloge(
        coupure.subtract(const Duration(seconds: 30)),
      );
      int coupures = 0;
      await _monter(
        tester,
        horloge: horloge,
        cloche: _ClocheFactice(),
        bornes: _bornes(10),
        enseignant: true,
        surCoupure: () => coupures++,
      );
      // Plus de reseau : la couche ne compte que sur l'horloge.
      await _avancer(tester, horloge, const Duration(seconds: 30));
      expect(find.byKey(CoucheFinSeance.cleCoupure), findsOneWidget);
      expect(coupures, 0);
      await _avancer(tester, horloge, margeCoupureLocale);
      expect(coupures, 1);
      await _avancer(tester, horloge, const Duration(minutes: 5));
      expect(coupures, 1);
      await tester.pumpWidget(const SizedBox());
    });

    // Revue adverse du 04/12 (B, arbitrage) : sans heure du serveur, aucune
    // sortie locale ; un appareil en avance ne fait jamais sortir avant la
    // coupure.
    testWidgets('B : sans ancre du serveur, aucune sortie locale, meme '
        'longtemps apres l\'heure de la coupure', (WidgetTester tester) async {
      final DateTime coupure = _fin.add(const Duration(minutes: 10));
      final _Horloge horloge = _Horloge(
        coupure.subtract(const Duration(seconds: 30)),
      );
      int coupures = 0;
      await _monter(
        tester,
        horloge: horloge,
        cloche: _ClocheFactice(),
        bornes: _bornes(10),
        enseignant: true,
        heureServeur: false,
        surCoupure: () => coupures++,
      );
      await _avancer(tester, horloge, const Duration(seconds: 30));
      await _avancer(tester, horloge, margeCoupureLocale);
      await _avancer(tester, horloge, const Duration(minutes: 5));
      expect(coupures, 0);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('B : l\'heure du serveur arrive apres la coupure : '
        'l\'evaluation est relancee et la sortie locale a lieu une fois', (
      WidgetTester tester,
    ) async {
      final DateTime coupure = _fin.add(const Duration(minutes: 10));
      final _Horloge horloge = _Horloge(
        coupure.add(const Duration(minutes: 1)),
      );
      final Completer<AncreServeur?> reponse = Completer<AncreServeur?>();
      final ProviderContainer conteneur = ProviderContainer(
        overrides: <Override>[
          horlogeChronoProvider.overrideWithValue(horloge.lire),
          ancreServeurMesureeProvider.overrideWith((Ref _) => reponse.future),
          joueurClocheProvider.overrideWithValue(_ClocheFactice()),
          memoireClochesProvider.overrideWithValue(memoireClochesVierge()),
        ],
      );
      addTearDown(conteneur.dispose);
      int coupures = 0;
      await _monter(
        tester,
        horloge: horloge,
        cloche: _ClocheFactice(),
        bornes: _bornes(10),
        enseignant: true,
        conteneur: conteneur,
        surCoupure: () => coupures++,
      );
      await tester.pump(const Duration(minutes: 2));
      expect(coupures, 0, reason: 'pas d\'heure du serveur : pas de sortie');
      reponse.complete(
        AncreServeur(serveurUtc: horloge.maintenant, appareil: DateTime.now()),
      );
      await tester.pump();
      await tester.pump();
      expect(coupures, 1);
      await tester.pumpWidget(const SizedBox());
    });
  });

  // Revue adverse du 04/12 (K) : les cas de la cloche qui manquaient.
  group('K : la cloche, cas limites', () {
    setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

    /// Un conteneur propre au test : la couche se remonte dedans sans perdre
    /// son etat (meme position dans l'arbre).
    ProviderContainer conteneurDe(_Horloge horloge, _ClocheFactice cloche) {
      final ProviderContainer c = ProviderContainer(
        overrides: <Override>[
          horlogeChronoProvider.overrideWithValue(horloge.lire),
          ancreServeurMesureeProvider.overrideWith(_sansAncre),
          heureServeurConnueProvider.overrideWithValue(true),
          joueurClocheProvider.overrideWithValue(cloche),
          memoireClochesProvider.overrideWithValue(memoireClochesVierge()),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    Future<void> poser(
      WidgetTester tester,
      ProviderContainer c, {
      FinDeSalle? fin,
      bool actif = true,
    }) async {
      fixerVueCapture(tester, const Size(412, 900), 1);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: hoteCapture(
            CoucheFinSeance(
              seanceId: 's1',
              fin: fin,
              enseignant: false,
              actif: actif,
              child: const _Barre(),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    final FinDeSalle finServie = FinDeSalle.depuisBornes(_bornes(15));

    testWidgets('l\'horloge avance seconde par seconde de fin - 5 s a fin + '
        '15 s : la cloche sonne une fois, a la seconde de la fin', (
      WidgetTester tester,
    ) async {
      final _Horloge horloge = _Horloge(
        _fin.subtract(const Duration(seconds: 5)),
      );
      final _ClocheFactice cloche = _ClocheFactice();
      await poser(tester, conteneurDe(horloge, cloche), fin: finServie);
      for (int s = -4; s <= 15; s++) {
        await _avancer(tester, horloge, const Duration(seconds: 1));
        expect(cloche.sonneries, s < 0 ? 0 : 1, reason: 'fin ${s}s');
        if (s == 0) {
          expect(find.byKey(CoucheFinSeance.cleFinie), findsOneWidget);
        }
      }
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('actif qui passe de faux a vrai a fin + 3 s : la cloche '
        'sonne une fois ; faux puis vrai encore : pas de seconde cloche', (
      WidgetTester tester,
    ) async {
      final _Horloge horloge = _Horloge(
        _fin.subtract(const Duration(seconds: 2)),
      );
      final _ClocheFactice cloche = _ClocheFactice();
      final ProviderContainer c = conteneurDe(horloge, cloche);
      await poser(tester, c, fin: finServie, actif: false);
      await _avancer(tester, horloge, const Duration(seconds: 5));
      expect(cloche.sonneries, 0, reason: 'hors de la salle a la fin');
      await poser(tester, c, fin: finServie);
      expect(cloche.sonneries, 1);
      await poser(tester, c, fin: finServie, actif: false);
      await _avancer(tester, horloge, const Duration(seconds: 2));
      await poser(tester, c, fin: finServie);
      expect(cloche.sonneries, 1);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('actif qui passe de faux a vrai a fin + 11 s : pas de '
        'cloche, la phrase de fin seulement', (WidgetTester tester) async {
      final _Horloge horloge = _Horloge(
        _fin.subtract(const Duration(seconds: 2)),
      );
      final _ClocheFactice cloche = _ClocheFactice();
      final ProviderContainer c = conteneurDe(horloge, cloche);
      await poser(tester, c, fin: finServie, actif: false);
      await _avancer(tester, horloge, const Duration(seconds: 13));
      await poser(tester, c, fin: finServie);
      expect(cloche.sonneries, 0);
      expect(find.byKey(CoucheFinSeance.cleFinie), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('la fin passe de null a servie a fin + 3 s : la cloche '
        'sonne une fois', (WidgetTester tester) async {
      final _Horloge horloge = _Horloge(
        _fin.subtract(const Duration(seconds: 2)),
      );
      final _ClocheFactice cloche = _ClocheFactice();
      final ProviderContainer c = conteneurDe(horloge, cloche);
      await poser(tester, c);
      await _avancer(tester, horloge, const Duration(seconds: 5));
      expect(cloche.sonneries, 0, reason: 'aucune fin connue');
      expect(find.byKey(CoucheFinSeance.cleFinie), findsNothing);
      await poser(tester, c, fin: finServie);
      expect(cloche.sonneries, 1);
      await _avancer(tester, horloge, const Duration(seconds: 20));
      expect(cloche.sonneries, 1);
      await tester.pumpWidget(const SizedBox());
    });

    for (final (int apres, int attendu) in <(int, int)>[(9, 1), (11, 0)]) {
      testWidgets('entree dans la salle a fin + $apres s : '
          '${attendu == 1 ? 'la cloche sonne' : 'elle ne sonne pas'}', (
        WidgetTester tester,
      ) async {
        final _Horloge horloge = _Horloge(_fin.add(Duration(seconds: apres)));
        final _ClocheFactice cloche = _ClocheFactice();
        await poser(tester, conteneurDe(horloge, cloche), fin: finServie);
        expect(cloche.sonneries, attendu);
        expect(find.byKey(CoucheFinSeance.cleFinie), findsOneWidget);
        await _avancer(tester, horloge, const Duration(seconds: 30));
        expect(cloche.sonneries, attendu);
        await tester.pumpWidget(const SizedBox());
      });
    }

    testWidgets('mouvement reduit : la cloche sonne et la phrase de fin '
        's\'affiche, sans animation', (WidgetTester tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final _Horloge horloge = _Horloge(
        _fin.subtract(const Duration(seconds: 1)),
      );
      final _ClocheFactice cloche = _ClocheFactice();
      await poser(tester, conteneurDe(horloge, cloche), fin: finServie);
      horloge.maintenant = _fin;
      await tester.pump(const Duration(seconds: 1));
      // Sans mouvement, la phrase est la des la premiere image.
      await tester.pump();
      expect(cloche.sonneries, 1);
      expect(find.byKey(CoucheFinSeance.cleFinie), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
