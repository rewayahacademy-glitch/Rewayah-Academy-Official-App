// L'avant-salle, de T-20 a T-5, sans aucune connexion a LiveKit.
//
// Ce que ces tests prouvent :
// - avant l'ouverture, aucun bouton pour entrer ; a l'heure, « Rejoindre la
// salle » apparait SANS recharger et sans aucune requete (un minuteur local) ;
// - l'essai de la camera et du micro : ouvert, refuse, sans micro, arrete ;
// - qui entre muet (tuteur, controle) n'a pas d'essai ;
// - les conseils de Praxis tournent ;
// - un seul bouton plein, aucun debordement, de 320 a 1440, texte x1 et x2.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/features/accueil_famille/ancre_horloge_serveur.dart';
import 'package:rewayah_academy/features/salle/avant_salle.dart';
import 'package:rewayah_academy/features/salle/essai_materiel.dart';

import '../../capture/outil_capture.dart';
import '../../support/garde_interface.dart';
import '../../support/harnais.dart';

/// Des pistes d'essai en memoire.
class _FaussesPistes implements PistesEssai {
  _FaussesPistes({
    required this.avecCamera,
    this.cameraId,
    this.microId,
    this.cameraRefusee = false,
  });

  final bool avecCamera;

  @override
  final bool cameraRefusee;
  bool fermee = false;
  final ValueNotifier<double> _niveau = ValueNotifier<double>(0);

  @override
  final String? cameraId;

  @override
  final String? microId;

  @override
  Widget? apercu() => avecCamera
      ? const SizedBox.expand(key: ValueKey<String>('faux-apercu'))
      : null;

  @override
  ValueListenable<double> get niveau => _niveau;

  /// Le micro « entend ».
  set entendre(double v) => _niveau.value = v;

  @override
  Future<void> fermer() async {
    fermee = true;
  }
}

/// Un essai en memoire : il rend des pistes, ou leve la cause donnee.
class _FauxEssai implements EssaiMateriel {
  _FauxEssai({
    this.echec,
    this.avecCamera = true,
    this.liste,
    this.cameraRefusee = false,
  });

  final EchecEssai? echec;
  final bool avecCamera;
  final bool cameraRefusee;
  final List<AppareilEssai>? liste;
  final List<_FaussesPistes> ouvertes = <_FaussesPistes>[];

  @override
  Future<List<AppareilEssai>> appareils() async =>
      liste ?? const <AppareilEssai>[];

  @override
  Future<PistesEssai> ouvrir({String? cameraId, String? microId}) async {
    final EchecEssai? cause = echec;
    if (cause != null) throw EssaiImpossible(cause);
    final _FaussesPistes p = _FaussesPistes(
      avecCamera: avecCamera,
      cameraId: cameraId,
      microId: microId,
      cameraRefusee: cameraRefusee,
    );
    ouvertes.add(p);
    return p;
  }
}

final DateTime _maintenant = DateTime.utc(2026, 12, 3, 17, 30);

Future<void> _monter(
  WidgetTester tester, {
  required _FauxEssai essai,
  DateTime? ouverture,
  bool testerMateriel = true,
  ValueChanged<ChoixCamera?>? onRejoindre,
  Size taille = const Size(412, 915),
  double echelle = 1,
  bool horsLigne = false,
  DateTime Function()? horlogeImposee,
  bool tutoiement = false,
  bool suitLeCours = true,
  TextDirection? direction,
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  // L'horloge du widget avance avec le temps simule du test.
  final DateTime zero = _horlogeZero;
  DateTime horloge() =>
      _maintenant.add(tester.binding.clock.now().difference(zero));
  await tester.pumpWidget(
    hote(
      Directionality(
        textDirection: direction ?? TextDirection.ltr,
        child: MediaQuery.withClampedTextScaling(
          minScaleFactor: echelle,
          maxScaleFactor: echelle,
          child: Scaffold(
            body: AvantSalle(
              ouvertureUtc:
                  ouverture ?? _maintenant.add(const Duration(minutes: 10)),
              testerMateriel: testerMateriel,
              onRejoindre: onRejoindre ?? (_) {},
              onRetour: () {},
              horloge: horlogeImposee ?? horloge,
              tutoiement: tutoiement,
              suitLeCours: suitLeCours,
            ),
          ),
        ),
      ),
      surcharges: <Override>[
        essaiMaterielProvider.overrideWithValue(essai),
        horsLigneProvider.overrideWith(
          (Ref _) => Stream<bool>.value(horsLigne),
        ),
      ],
    ),
  );
  await tester.pump();
}

/// L'avant-salle ancree : l'ancre du serveur se lit par [lire] (compte des
/// lectures), le reseau suit [reseau].
Future<void> _monterAncree(
  WidgetTester tester, {
  required DateTime ouverture,
  required FutureOr<AncreServeur?> Function(DateTime appareil) lire,
  required Stream<bool> reseau,
  required DateTime Function() horloge,
}) async {
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    hote(
      Scaffold(
        body: AvantSalleAncree(
          ouvertureUtc: ouverture,
          testerMateriel: true,
          onRejoindre: (_) {},
          onRetour: () {},
        ),
      ),
      surcharges: <Override>[
        essaiMaterielProvider.overrideWithValue(_FauxEssai()),
        horsLigneProvider.overrideWith((Ref _) => reseau),
        horlogeAppareilProvider.overrideWithValue(horloge),
        ancreServeurMesureeProvider.overrideWith(
          (Ref _) async => lire(horloge()),
        ),
      ],
    ),
  );
  await tester.pump();
  await tester.pump();
}

/// Touche un element de l'avant-salle, apres l'avoir fait venir a l'ecran (la
/// page defile).
Future<void> _toucher(WidgetTester tester, String cle) async {
  final Finder f = find.byKey(ValueKey<String>(cle));
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
}

/// L'instant zero de l'horloge simulee, pris au premier montage.
late DateTime _horlogeZero;

void main() {
  setUp(() {
    LocaleSettings.setLocaleSync(AppLocale.fr);
  });

  testWidgets('avant l heure : l heure d ouverture, aucun bouton pour entrer', (
    WidgetTester tester,
  ) async {
    _horlogeZero = tester.binding.clock.now();
    await _monter(tester, essai: _FauxEssai());
    expect(find.text(t.avantSalle.titre), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('avant-salle-heure')),
      findsOneWidget,
    );
    expect(find.text(t.avantSalle.dansMinutes(n: 10)), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('avant-salle-rejoindre')),
      findsNothing,
    );
  });

  // Revue du pilote (04/12/2026) : en production, l'avant-salle bascule
  // seule a l'ouverture, sans geste. L'ouverture ne tombe pas sur une minute
  // pleine : un reveil de minute relit l'heure avant (rien ne s'ouvre), puis
  // le minuteur de l'ouverture ouvre la salle a la seconde pres. L'horloge
  // avance avec le temps simule ; l'ancre suit un chronometre.
  testWidgets('l avant-salle bascule seule a l ouverture, sans geste, a la '
      'seconde pres', (WidgetTester tester) async {
    final DateTime base = DateTime.utc(2026, 12, 3, 17, 29, 50);
    final DateTime zero = tester.binding.clock.now();
    Duration ecoule() => tester.binding.clock.now().difference(zero);
    final _ChronoTest chrono = _ChronoTest(ecoule);
    await _monterAncree(
      tester,
      // Ouverture a 17:30:40 : un reveil de minute a 17:30:00 d'abord.
      ouverture: base.add(const Duration(seconds: 50)),
      horloge: () => base.add(ecoule()),
      reseau: Stream<bool>.value(false),
      lire: (DateTime appareil) =>
          AncreServeur(serveurUtc: base, appareil: appareil, chrono: chrono),
    );
    final Finder rejoindre = find.byKey(
      const ValueKey<String>('avant-salle-rejoindre'),
    );
    expect(rejoindre, findsNothing);
    // 17:30:00 : le reveil de minute relit l'heure ; pas encore ouverte.
    await tester.pump(const Duration(seconds: 15));
    expect(rejoindre, findsNothing);
    // 17:30:39 : toujours pas.
    await tester.pump(const Duration(seconds: 34));
    expect(rejoindre, findsNothing);
    // 17:30:40 : la salle s'ouvre seule.
    await tester.pump(const Duration(seconds: 1));
    expect(rejoindre, findsOneWidget);
    expect(find.text(t.avantSalle.ouverte), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a l heure : « Rejoindre la salle » apparait sans recharger', (
    WidgetTester tester,
  ) async {
    _horlogeZero = tester.binding.clock.now();
    int entrees = 0;
    final _FauxEssai essai = _FauxEssai();
    await _monter(
      tester,
      essai: essai,
      ouverture: _maintenant.add(const Duration(minutes: 2)),
      onRejoindre: (_) => entrees++,
    );
    expect(
      find.byKey(const ValueKey<String>('avant-salle-rejoindre')),
      findsNothing,
    );
    // L'essai est ouvert pendant l'attente. L'essai s'ouvre a l'arrivee, sans
    // geste.
    await tester.pump();
    await tester.pump();
    expect(essai.ouvertes, hasLength(1));
    await tester.pump(const Duration(minutes: 2, seconds: 1));
    expect(
      find.byKey(const ValueKey<String>('avant-salle-rejoindre')),
      findsOneWidget,
    );
    expect(find.text(t.avantSalle.ouverte), findsOneWidget);
    await _toucher(tester, 'avant-salle-rejoindre');
    await tester.pump();
    await tester.pump();
    // L'image et le micro restent devant la personne pendant l'entree (le
    // moteur n'ouvre ni l'un ni l'autre en rejoignant) ; ils sont rendus quand
    // l'ecran s'en va.
    expect(entrees, 1);
    // H11-TER (regle 9) : « Rejoindre » est une entree (presence) : il attend
    // avec l'anneau commun, et un second appui ne rentre pas une seconde fois.
    expect(find.byType(AttenteVivante), findsOneWidget);
    await _toucher(tester, 'avant-salle-rejoindre');
    expect(entrees, 1);
    expect(essai.ouvertes.single.fermee, isFalse);
    await tester.pumpWidget(const SizedBox());
    expect(essai.ouvertes.single.fermee, isTrue);
  });

  // Relecture du pilote (03/12/2026, point 4) : un appareil mis en veille a
  // T-12 et rouvert a T-3 ne voit aucun minuteur sonner ; l'heure est relue
  // au retour au premier plan, et « Rejoindre » apparait aussitot.
  testWidgets('saut d horloge de T-12 a T-3 : au retour, « Rejoindre »', (
    WidgetTester tester,
  ) async {
    _horlogeZero = tester.binding.clock.now();
    // L'ouverture (debut - 5) dans 7 minutes : nous sommes a T-12.
    final DateTime ouverture = _maintenant.add(const Duration(minutes: 7));
    DateTime instant = _maintenant;
    await _monter(
      tester,
      essai: _FauxEssai(),
      ouverture: ouverture,
      horlogeImposee: () => instant,
    );
    expect(
      find.byKey(const ValueKey<String>('avant-salle-rejoindre')),
      findsNothing,
    );
    // L'appareil dort : l'horloge saute a T-3, aucun minuteur n'a sonne.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    instant = ouverture.add(const Duration(minutes: 2));
    await tester.pump(const Duration(milliseconds: 10));
    expect(
      find.byKey(const ValueKey<String>('avant-salle-rejoindre')),
      findsNothing,
    );
    // Retour au premier plan : l'heure est relue.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(
      find.byKey(const ValueKey<String>('avant-salle-rejoindre')),
      findsOneWidget,
    );
  });

  // Point 4, second volet : le recompte de la minute relit l'heure ; si
  // l'ouverture est passee, il s'arrete et ouvre, sans attendre le minuteur
  // d'ouverture (arme avant le saut).
  testWidgets('saut d horloge : le recompte de la minute ouvre la salle', (
    WidgetTester tester,
  ) async {
    _horlogeZero = tester.binding.clock.now();
    final DateTime ouverture = _maintenant.add(const Duration(minutes: 7));
    DateTime instant = _maintenant;
    await _monter(
      tester,
      essai: _FauxEssai(),
      ouverture: ouverture,
      horlogeImposee: () => instant,
    );
    instant = ouverture.add(const Duration(minutes: 2));
    await tester.pump(const Duration(minutes: 1, seconds: 1));
    expect(
      find.byKey(const ValueKey<String>('avant-salle-rejoindre')),
      findsOneWidget,
    );
  });

  testWidgets('essai ouvert : l apercu, la barre du micro, « Arreter »', (
    WidgetTester tester,
  ) async {
    _horlogeZero = tester.binding.clock.now();
    final _FauxEssai essai = _FauxEssai(
      liste: const <AppareilEssai>[
        AppareilEssai(id: 'c1', libelle: 'Camera A', camera: true),
        AppareilEssai(id: 'c2', libelle: 'Camera B', camera: true),
        AppareilEssai(id: 'm1', libelle: 'Micro A', camera: false),
      ],
    );
    await _monter(tester, essai: essai);
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const ValueKey<String>('faux-apercu')), findsOneWidget);
    expect(find.text(t.avantSalle.microParlez), findsOneWidget);
    // Deux cameras : on peut changer ; un seul micro : rien a choisir.
    expect(find.text(t.avantSalle.changerCamera), findsOneWidget);
    expect(find.text(t.avantSalle.changerMicro), findsNothing);
    essai.ouvertes.single.entendre = 0.8;
    await tester.pump();
    await _toucher(tester, 'avant-salle-arreter');
    await tester.pump();
    await tester.pump();
    expect(essai.ouvertes.single.fermee, isTrue);
    expect(
      find.byKey(const ValueKey<String>('avant-salle-essayer')),
      findsOneWidget,
    );
  });

  testWidgets('CAM-05 et CAM-04 : une seule camera sur mobile, le cote choisi '
      'est celui de l entree', (WidgetTester tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    _horlogeZero = tester.binding.clock.now();
    final _FauxEssai essai = _FauxEssai(
      liste: const <AppareilEssai>[
        AppareilEssai(id: 'c1', libelle: 'Camera A', camera: true),
      ],
    );
    ChoixCamera? entree;
    await _monter(
      tester,
      essai: essai,
      ouverture: _maintenant.subtract(const Duration(minutes: 1)),
      onRejoindre: (ChoixCamera? c) => entree = c,
    );
    await tester.pump();
    await tester.pump();
    // Une seule camera enumeree, le changement est propose.
    expect(find.text(t.avantSalle.changerCamera), findsOneWidget);
    await tester.ensureVisible(find.text(t.avantSalle.changerCamera));
    await tester.tap(find.text(t.avantSalle.changerCamera));
    await tester.pumpAndSettle(const Duration(milliseconds: 50));
    await tester.tap(find.text(t.avantSalle.appareils.cameraArriere).last);
    await tester.pump();
    await tester.pump();
    expect(essai.ouvertes.last.cameraId, cameraArriereId);
    await _toucher(tester, 'avant-salle-rejoindre');
    // Le cote choisi part avec l'entree.
    expect(entree?.arriere, isTrue);
    // La plateforme simulee doit etre rendue avant la fin du corps du test :
    // flutter_test verifie les variables de debogage avant les addTearDown.
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('sans camera : l essai continue a la voix', (
    WidgetTester tester,
  ) async {
    _horlogeZero = tester.binding.clock.now();
    await _monter(tester, essai: _FauxEssai(avecCamera: false));
    await tester.pump();
    await tester.pump();
    expect(
      find.byKey(const ValueKey<String>('avant-salle-sans-camera')),
      findsOneWidget,
    );
    expect(find.text(t.avantSalle.microParlez), findsOneWidget);
  });

  // Revue adverse finale : la camera refusee par le navigateur, micro accorde,
  // se nomme (reparable dans les reglages du site), avec « Reessayer » ; ce
  // n'est pas « Aucune camera ne s'ouvre ».
  for (final bool tutoiement in <bool>[false, true]) {
    testWidgets('camera refusee, micro accorde : le refus se nomme, '
        '« Reessayer » rouvre l essai (tutoiement : $tutoiement)', (
      WidgetTester tester,
    ) async {
      _horlogeZero = tester.binding.clock.now();
      final _FauxEssai essai = _FauxEssai(
        avecCamera: false,
        cameraRefusee: true,
      );
      await _monter(tester, essai: essai, tutoiement: tutoiement);
      await tester.pump();
      await tester.pump();
      expect(
        find.text(
          tutoiement
              ? t.avantSalle.tu.cameraRefusee
              : t.avantSalle.cameraRefusee,
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('avant-salle-sans-camera')),
        findsNothing,
      );
      // Le micro reste essaye.
      expect(
        find.text(
          tutoiement ? t.avantSalle.tu.microParlez : t.avantSalle.microParlez,
        ),
        findsOneWidget,
      );
      await _toucher(tester, 'avant-salle-camera-reessayer');
      await tester.pump();
      await tester.pump();
      expect(essai.ouvertes, hasLength(2));
      expect(essai.ouvertes.first.fermee, isTrue);
    });
  }

  for (final (EchecEssai cause, String phrase) cas in <(EchecEssai, String)>[
    (EchecEssai.refus, t.avantSalle.essaiRefus),
    (EchecEssai.aucunMicro, t.avantSalle.essaiAucunMicro),
  ]) {
    testWidgets(
      'essai impossible (${cas.$1.name}) : la cause et « Reessayer »',
      (WidgetTester tester) async {
        _horlogeZero = tester.binding.clock.now();
        await _monter(tester, essai: _FauxEssai(echec: cas.$1));
        await tester.pump();
        await tester.pump();
        expect(find.text(cas.$2), findsOneWidget);
        expect(find.text(t.avantSalle.reessayer), findsOneWidget);
      },
    );
  }

  testWidgets('qui entre muet n a pas d essai', (WidgetTester tester) async {
    _horlogeZero = tester.binding.clock.now();
    await _monter(tester, essai: _FauxEssai(), testerMateriel: false);
    expect(
      find.byKey(const ValueKey<String>('avant-salle-essayer')),
      findsNothing,
    );
    expect(find.text(t.avantSalle.introSansEssai), findsOneWidget);
  });

  // Revue du pilote (04/12/2026) : la forme tutoyee hors ligne, et un seul
  // bouton plein (l'essai, action de l'instant).
  testWidgets('hors ligne, tutoye : la phrase tutoyee, un seul bouton plein', (
    WidgetTester tester,
  ) async {
    _horlogeZero = tester.binding.clock.now();
    await _monter(
      tester,
      essai: _FauxEssai(),
      horsLigne: true,
      tutoiement: true,
    );
    await tester.pump();
    expect(find.text(t.avantSalle.tu.horsLigne), findsOneWidget);
    expect(find.text(t.avantSalle.horsLigne), findsNothing);
    verifierUnSeulBoutonPlein(tester);
  });

  // Revue finale du pilote (04/12/2026, point 3) : les conseils et
  // l'introduction dependent de la capacite de suivre le cours, jamais du
  // role. Qui enseigne ou observe lit sa variante, sans conseil d'eleve, et
  // n'est jamais tutoye.
  testWidgets('qui enseigne ou observe : son introduction, ses conseils, '
      'aucun conseil d eleve', (WidgetTester tester) async {
    _horlogeZero = tester.binding.clock.now();
    await _monter(
      tester,
      essai: _FauxEssai(),
      suitLeCours: false,
      tutoiement: true,
    );
    expect(find.text(t.avantSalle.introEncadrement), findsOneWidget);
    expect(find.text(t.avantSalle.intro), findsNothing);
    expect(find.text(t.avantSalle.tu.intro), findsNothing);
    final List<String> siens = conseilsAvantSalle(suitLeCours: false);
    final Set<String> eleve = <String>{
      ...conseilsAvantSalle(),
      ...conseilsAvantSalle(tutoiement: true),
    }..removeAll(siens);
    expect(eleve, isNotEmpty);
    final Set<String> vus = <String>{};
    for (int i = 0; i < siens.length * 2; i++) {
      final String conseil = tester
          .widget<Text>(
            find.byKey(const ValueKey<String>('avant-salle-conseil')),
          )
          .data!;
      vus.add(conseil);
      await _toucher(tester, 'avant-salle-conseil-suivant');
      await tester.pump();
    }
    expect(vus, siens.toSet());
    expect(vus.intersection(eleve), isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('qui suit le cours : l introduction et les conseils d eleve', (
    WidgetTester tester,
  ) async {
    _horlogeZero = tester.binding.clock.now();
    await _monter(tester, essai: _FauxEssai());
    expect(find.text(t.avantSalle.intro), findsOneWidget);
    expect(find.text(t.avantSalle.introEncadrement), findsNothing);
    expect(
      conseilsAvantSalle(),
      containsAll(<String>[
        t.avantSalle.conseils.chaqueJour,
        t.avantSalle.conseils.sommeil,
      ]),
    );
    expect(
      conseilsAvantSalle(suitLeCours: false),
      isNot(contains(t.avantSalle.conseils.chaqueJour)),
    );
    await tester.pumpWidget(const SizedBox());
  });

  // Revue finale du pilote (04/12/2026, point 5) : salle ouverte, appareil
  // hors ligne, un seul bouton plein, l'essai ; au retour du reseau,
  // « Rejoindre la salle » plein et l'essai en contour.
  testWidgets('salle ouverte hors ligne : l essai seul bouton plein ; au '
      'retour du reseau, Rejoindre plein et l essai en contour', (
    WidgetTester tester,
  ) async {
    final StreamController<bool> reseau = StreamController<bool>();
    addTearDown(reseau.close);
    await _monterAncree(
      tester,
      ouverture: _maintenant.subtract(const Duration(minutes: 1)),
      horloge: () => _maintenant,
      reseau: reseau.stream,
      lire: (DateTime appareil) =>
          AncreServeur(serveurUtc: appareil, appareil: appareil),
    );
    reseau.add(true);
    await tester.pump();
    await tester.pump();
    NiveauAction niveau(String cle) => tester
        .widget<ActionPrincipale>(find.byKey(ValueKey<String>(cle)))
        .niveau;
    expect(
      find.byKey(const ValueKey<String>('avant-salle-hors-ligne')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('avant-salle-rejoindre')),
      findsNothing,
    );
    // L'essai s'ouvre seul, il n'y a plus de bouton « Essayer » tant qu'on ne
    // l'a pas arrete ; hors ligne, aucun bouton plein.
    expect(
      find.byKey(const ValueKey<String>('avant-salle-essayer')),
      findsNothing,
    );
    verifierUnSeulBoutonPlein(tester);

    reseau.add(false);
    await tester.pump();
    await tester.pump();
    expect(
      find.byKey(const ValueKey<String>('avant-salle-hors-ligne')),
      findsNothing,
    );
    expect(niveau('avant-salle-rejoindre'), NiveauAction.principale);
    expect(
      find.byKey(const ValueKey<String>('avant-salle-essayer')),
      findsNothing,
    );
    verifierUnSeulBoutonPlein(tester);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('hors ligne : la phrase le dit', (WidgetTester tester) async {
    _horlogeZero = tester.binding.clock.now();
    await _monter(tester, essai: _FauxEssai(), horsLigne: true);
    await tester.pump();
    expect(
      find.byKey(const ValueKey<String>('avant-salle-hors-ligne')),
      findsOneWidget,
    );
  });

  testWidgets('retour de veille : l ancre est relue, le nouvel ecart ouvre', (
    WidgetTester tester,
  ) async {
    final DateTime ouverture = _maintenant.add(const Duration(minutes: 3));
    int lectures = 0;
    Duration ecart = Duration.zero;
    await _monterAncree(
      tester,
      ouverture: ouverture,
      horloge: () => _maintenant,
      reseau: Stream<bool>.value(false),
      lire: (DateTime appareil) {
        lectures++;
        return AncreServeur(
          serveurUtc: appareil.add(ecart),
          appareil: appareil,
        );
      },
    );
    expect(lectures, 1);
    expect(
      find.byKey(const ValueKey<String>('avant-salle-rejoindre')),
      findsNothing,
    );
    // Pendant la veille, l'heure de l'appareil a ete corrigee : il retarde
    // desormais de 4 minutes sur le serveur.
    ecart = const Duration(minutes: 4);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump();
    expect(lectures, 2);
    expect(
      find.byKey(const ValueKey<String>('avant-salle-rejoindre')),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox());
  });

  // Revue du pilote (04/12/2026, point 4) : hors ligne, une seule cause ; au
  // retour du reseau, l'heure du serveur est relue.
  testWidgets('hors ligne sans heure du serveur : la seule phrase hors ligne ; '
      'au retour du reseau, l ancre est relue', (WidgetTester tester) async {
    final StreamController<bool> reseau = StreamController<bool>();
    addTearDown(reseau.close);
    int lectures = 0;
    bool lisible = false;
    await _monterAncree(
      tester,
      ouverture: _maintenant.subtract(const Duration(minutes: 1)),
      horloge: () => _maintenant,
      reseau: reseau.stream,
      lire: (DateTime appareil) {
        lectures++;
        return lisible
            ? AncreServeur(serveurUtc: appareil, appareil: appareil)
            : null;
      },
    );
    reseau.add(true);
    await tester.pump();
    await tester.pump();
    expect(
      find.byKey(const ValueKey<String>('avant-salle-hors-ligne')),
      findsOneWidget,
    );
    expect(find.text(t.avantSalle.heureInconnue), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('avant-salle-demander')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey<String>('avant-salle-rejoindre')),
      findsNothing,
    );
    expect(lectures, 1);
    lisible = true;
    reseau.add(false);
    await tester.pump();
    await tester.pump();
    expect(lectures, 2);
    expect(
      find.byKey(const ValueKey<String>('avant-salle-hors-ligne')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey<String>('avant-salle-rejoindre')),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox());
  });

  // L'heure du serveur se relit d'elle-meme : pendant qu'elle tarde, le bouton
  // que la personne a sous les yeux ne part pas et ne revient pas.
  testWidgets('l heure du serveur manque, puis tarde : « Demander a entrer » '
      'reste a l ecran', (WidgetTester tester) async {
    final Completer<AncreServeur?> tarde = Completer<AncreServeur?>();
    int lectures = 0;
    await _monterAncree(
      tester,
      ouverture: _maintenant.subtract(const Duration(minutes: 1)),
      horloge: () => _maintenant,
      reseau: Stream<bool>.value(false),
      lire: (DateTime _) => ++lectures == 1 ? null : tarde.future,
    );
    final Finder demander = find.byKey(
      const ValueKey<String>('avant-salle-demander'),
    );
    expect(demander, findsOneWidget);
    ProviderScope.containerOf(tester.element(find.byType(AvantSalleAncree)))
        .invalidate(ancreServeurMesureeProvider);
    await tester.pump();
    await tester.pump();
    expect(lectures, 2);
    expect(demander, findsOneWidget);
    // L'heure arrive : la salle est ouverte, « Rejoindre » la remplace.
    tarde.complete(
      AncreServeur(serveurUtc: _maintenant, appareil: _maintenant),
    );
    await tester.pump();
    await tester.pump();
    expect(demander, findsNothing);
    expect(
      find.byKey(const ValueKey<String>('avant-salle-rejoindre')),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox());
  });

  // Relecture de #1165 (M1) : a chaque retour au premier plan, l'heure se
  // relit ; « Rejoindre » ne part pas le temps de la relecture.
  testWidgets('heure connue, puis relecture lente, puis echouee : « Rejoindre '
      'la salle » reste a l ecran', (WidgetTester tester) async {
    final AncreServeur connue = AncreServeur(
      serveurUtc: _maintenant,
      appareil: _maintenant,
    );
    final Completer<AncreServeur?> tarde = Completer<AncreServeur?>();
    int lectures = 0;
    await _monterAncree(
      tester,
      ouverture: _maintenant.subtract(const Duration(minutes: 1)),
      horloge: () => _maintenant,
      reseau: Stream<bool>.value(false),
      lire: (DateTime _) => ++lectures == 1 ? connue : tarde.future,
    );
    final Finder rejoindre = find.byKey(
      const ValueKey<String>('avant-salle-rejoindre'),
    );
    expect(rejoindre, findsOneWidget);
    ProviderScope.containerOf(tester.element(find.byType(AvantSalleAncree)))
        .invalidate(ancreServeurMesureeProvider);
    for (int i = 0; i < 5; i++) {
      await tester.pump(const Duration(seconds: 1));
      expect(rejoindre, findsOneWidget);
    }
    expect(lectures, 2);
    // La relecture echoue : l'heure d'avant est gardee.
    tarde.complete(connue);
    await tester.pump();
    await tester.pump();
    expect(rejoindre, findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('apres un refus « pas encore ouverte », aucun bouton tant que '
      'l heure n est pas relue', (WidgetTester tester) async {
    await tester.pumpWidget(
      hote(
        Scaffold(
          body: AvantSalleAncree(
            ouvertureUtc: _maintenant.subtract(const Duration(minutes: 1)),
            testerMateriel: false,
            heureEnDoute: true,
            onRejoindre: (_) {},
            onRetour: () {},
          ),
        ),
        surcharges: <Override>[
          horlogeAppareilProvider.overrideWithValue(() => _maintenant),
          horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
          ancreServeurMesureeProvider.overrideWith(
            (Ref _) async =>
                AncreServeur(serveurUtc: _maintenant, appareil: _maintenant),
          ),
        ],
      ),
    );
    await tester.pump();
    await tester.pump();
    for (final String cle in <String>[
      'avant-salle-rejoindre',
      'avant-salle-demander',
    ]) {
      expect(find.byKey(ValueKey<String>(cle)), findsNothing);
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('les conseils de Praxis tournent, et « Conseil suivant »', (
    WidgetTester tester,
  ) async {
    _horlogeZero = tester.binding.clock.now();
    await _monter(tester, essai: _FauxEssai());
    final List<String> conseils = conseilsAvantSalle();
    expect(find.text(conseils[0]), findsOneWidget);
    await tester.pump(AvantSalle.rythmeConseils);
    expect(find.text(conseils[1]), findsOneWidget);
    await _toucher(tester, 'avant-salle-conseil-suivant');
    await tester.pump();
    expect(find.text(conseils[2]), findsOneWidget);
  });

  testWidgets('le conseil de Praxis, qui change toutes les 15 s, n est dans '
      'aucune region live (revue adverse, 03/12/2026, point 6)', (
    WidgetTester tester,
  ) async {
    _horlogeZero = tester.binding.clock.now();
    await _monter(tester, essai: _FauxEssai());
    final String conseil = conseilsAvantSalle()[0];
    final Finder live = find.ancestor(
      of: find.text(conseil),
      matching: find.byWidgetPredicate(
        (Widget w) => w is Semantics && (w.properties.liveRegion ?? false),
      ),
    );
    expect(live, findsNothing);
  });

  group('demarrerOuLiberer (revue adverse, 03/12/2026, point 6)', () {
    test('un demarrage reussi rend la piste sans la liberer', () async {
      bool liberee = false;
      final String piste = await demarrerOuLiberer(
        'micro',
        demarrer: () async {},
        liberer: () async => liberee = true,
      );
      expect(piste, 'micro');
      expect(liberee, isFalse);
    });

    test('un echec du demarrage arrete et libere la piste, puis relance '
        'l erreur : le micro ne reste jamais ouvert', () async {
      bool liberee = false;
      await expectLater(
        demarrerOuLiberer(
          'micro',
          demarrer: () async => throw StateError('start'),
          liberer: () async => liberee = true,
        ),
        throwsStateError,
      );
      expect(liberee, isTrue);
    });

    test('un echec de la liberation n efface pas l erreur d origine', () async {
      await expectLater(
        demarrerOuLiberer(
          'micro',
          demarrer: () async => throw StateError('start'),
          liberer: () async => throw ArgumentError('stop'),
        ),
        throwsStateError,
      );
    });
  });

  for (final Size taille in const <Size>[
    Size(320, 800),
    Size(412, 915),
    Size(1280, 800),
    Size(1440, 900),
  ]) {
    for (final double echelle in const <double>[1, 2]) {
      testWidgets('${taille.width.toInt()} px, texte x$echelle : un seul '
          'bouton plein, aucun debordement', (WidgetTester tester) async {
        _horlogeZero = tester.binding.clock.now();
        await _monter(
          tester,
          essai: _FauxEssai(),
          taille: taille,
          echelle: echelle,
        );
        expect(tester.takeException(), isNull);
        verifierUnSeulBoutonPlein(tester);
        // Sur ordinateur, jamais une colonne de telephone etiree : le contenu
        // reste borne.
        final double largeur = tester
            .getSize(find.byKey(const ValueKey<String>('avant-salle-heure')))
            .width;
        expect(largeur, lessThan(taille.width));
        // Ouvert : toujours un seul bouton plein (« Rejoindre la salle »).
        await tester.pump(const Duration(minutes: 11));
        expect(tester.takeException(), isNull);
        verifierUnSeulBoutonPlein(tester);
      });
    }
  }

  // H11-TER (regle 9) : captures R3 de « Rejoindre la salle » qui attend.
  // Vraies polices. Sautees sans CAPTURE_DIR.
  group('H11-TER : captures de l entree', () {
    setUpAll(chargerPolicesDuDepot);
    tearDown(() async {
      await LocaleSettings.setLocale(AppLocale.fr);
    });
    for (final (String nom, Size taille, AppLocale langue) cas
        in <(String, Size, AppLocale)>[
          ('390-fr', const Size(390, 844), AppLocale.fr),
          ('1440-fr', const Size(1440, 900), AppLocale.fr),
          ('1440-ar', const Size(1440, 900), AppLocale.ar),
        ]) {
      testWidgets('rejoindre attend, ${cas.$1}', (WidgetTester tester) async {
        masquerRubanDebug();
        await tester.runAsync(() => LocaleSettings.setLocale(cas.$3));
        _horlogeZero = tester.binding.clock.now();
        await _monter(
          tester,
          essai: _FauxEssai(),
          ouverture: _maintenant.subtract(const Duration(minutes: 1)),
          taille: cas.$2,
          direction: cas.$3 == AppLocale.ar ? TextDirection.rtl : null,
        );
        await tester.pump();
        await tester.pump();
        await capturerVue(tester, 'entrer-${cas.$1}-1-repos');
        await _toucher(tester, 'avant-salle-rejoindre');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(AttenteVivante), findsOneWidget);
        await capturerVue(tester, 'entrer-${cas.$1}-2-attente');
        await tester.pumpWidget(const SizedBox());
      });
    }
  }, skip: sautSansCapture);
}

/// Un chronometre monotone qui suit le temps simule du test.
class _ChronoTest implements Stopwatch {
  _ChronoTest(this._ecoule);

  final Duration Function() _ecoule;

  @override
  Duration get elapsed => _ecoule();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
