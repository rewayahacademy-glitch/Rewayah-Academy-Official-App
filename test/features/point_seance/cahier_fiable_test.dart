// Le cahier de fin de seance ne se perd pas (directeur, 25/12/2026 : « Il ne
// faudrait pas que ca marche seulement un jour sur 2 ») : application fermee au
// milieu, reseau coupe, reponse du serveur perdue, autre appareil, autre compte,
// deconnexion.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/fraicheur/avis_ephemere.dart'
    show avisEphemereProvider;
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/passage/passage.dart';
import 'package:rewayah_academy/core/passage/suite_reperes.dart';
import 'package:rewayah_academy/core/point_seance/coffre_cahiers.dart';
import 'package:rewayah_academy/core/point_seance/envois_cahier.dart';
import 'package:rewayah_academy/core/point_seance/point_seance_supabase.dart';
import 'package:rewayah_academy/core/point_seance/port_point_seance.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/deconnexion.dart';
import 'package:rewayah_academy/core/theme/app_delais.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/features/passage/passage_coran.dart';
import 'package:rewayah_academy/features/point_seance/cartes_cahier.dart';
import 'package:rewayah_academy/features/point_seance/point_seance_page.dart';

import '../../capture/outil_capture.dart' hide stabiliser;
import '../../router/support_routeur.dart';
import '../../support/harnais.dart';
import 'cartes_cahier_test.dart' show cahierBrut;
import 'faux_point_seance.dart';
import 'gestes_cahier.dart';

Finder _cle(String cle) => find.byKey(ValueKey<String>(cle));

ProviderContainer _boite(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(Navigator).first));

String? _avis(WidgetTester tester) => _boite(tester).read(avisEphemereProvider);

/// L'appareil de l'enseignant : son coffre survit a l'application, son reseau
/// se coupe et revient.
class _Appareil {
  final CoffreCahiersMemoire coffre = CoffreCahiersMemoire();
  final StreamController<bool> reseau = StreamController<bool>.broadcast();
  bool coupe = false;

  /// Coupe ou rend le reseau ; le serveur ne repond plus tant qu'il manque.
  Future<void> couper(
    WidgetTester tester,
    FauxPointSeance port, {
    required bool vraiment,
  }) async {
    coupe = vraiment;
    port.refus = vraiment ? RefusPoint.reseau : null;
    reseau.add(vraiment);
    await stabiliser(tester);
  }

  Stream<bool> _etat() async* {
    yield coupe;
    yield* reseau.stream;
  }

  Future<GoRouter> ouvrir(
    WidgetTester tester,
    FauxPointSeance port, {
    String? chemin,
    String? profil,
    Size taille = const Size(390, 2400),
    TextDirection? direction,
    bool avis = false,
    bool aTerminer = false,
  }) async {
    final GoRouter routeur = await monterRouteur(
      tester,
      avis: avis,
      chemin ?? Routes.pointSeancePour('s1'),
      source: FausseSourceSession(
        profil == null
            ? sessionActive(AppRole.teacher)
            : sessionActive(AppRole.teacher).copyWith(profileId: profil),
      ),
      taille: taille,
      direction: direction,
      enseignant: FauxServiceEnseignant()
        ..aTerminerRendu = <LigneATerminer>[
          if (aTerminer)
            LigneATerminer(
              seanceId: 's1',
              classe: 'An-Nour',
              debut: DateTime.utc(2026, 11, 12, 17),
              point: true,
            ),
        ],
      surcharges: <Override>[
        portPointSeanceProvider.overrideWithValue(port),
        coffreCahiersProvider.overrideWithValue(coffre),
        horsLigneProvider.overrideWith((Ref _) => _etat()),
      ],
    );
    // `RewayahApp` la monte dans l'application.
    _boite(tester).listen<void>(veilleEnvoisCahierProvider, (_, _) {});
    await stabiliser(tester);
    return routeur;
  }

  /// L'application est tuee : plus rien ne reste en memoire.
  Future<void> fermer(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  }
}

void main() {
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  testWidgets('application fermee au milieu : chaque geste est retrouve', (
    WidgetTester tester,
  ) async {
    final _Appareil appareil = _Appareil();
    final FauxPointSeance port = FauxPointSeance(point: pointAFaireBrut());
    await appareil.ouvrir(tester, port);
    await repondre(tester, 'e1', ReponsePoint.acquis);
    await repondre(tester, 'e2', ReponsePoint.aRenforcer);
    await ecrireLaNote(tester, 'Revoir la page 13.');
    // Rien d'autre qu'un toucher : aucun delai avant de fermer.
    await appareil.fermer(tester);
    expect(port.envois, isEmpty);

    await appareil.ouvrir(tester, port);
    expect(find.text('Revoir la page 13.'), findsOneWidget);
    await envoyerLeCahier(tester);
    await stabiliser(tester);
    expect(port.envois.single, <String, ReponsePoint>{
      'e1': ReponsePoint.acquis,
      'e2': ReponsePoint.aRenforcer,
      'e3': ReponsePoint.aSuivi,
    });
    expect(appareil.coffre.contenu, isEmpty);
  });

  testWidgets(
    'reseau coupe : garde, dit, puis parti seul au retour, une fois',
    (WidgetTester tester) async {
      final _Appareil appareil = _Appareil();
      final FauxPointSeance port = FauxPointSeance(point: pointAFaireBrut());
      final GoRouter routeur = await appareil.ouvrir(
        tester,
        port,
        aTerminer: true,
      );
      await repondre(tester, 'e1', ReponsePoint.acquis);
      await appareil.couper(tester, port, vraiment: true);
      await envoyerLeCahier(tester);
      await stabiliser(tester);
      expect(port.envois, isEmpty);
      expect(_avis(tester), t.pointSeance.enRoute);
      expect(find.byType(PointSeancePage), findsNothing);

      // Il reste dans « A terminer », et dit ce qu'il attend.
      routeur.go(Routes.enseignantATerminer);
      await stabiliser(tester);
      expect(find.text(t.pointSeance.enRouteLigne), findsOneWidget);

      // Rouvert avant le depart : les gestes sont la, la page dit ou il en est.
      unawaited(routeur.push<void>(Routes.pointSeancePour('s1')));
      await stabiliser(tester);
      expect(_cle('point-seance-en-route'), findsOneWidget);
      expect(_cle('point-seance-envoyer'), findsOneWidget);
      routeur.pop();
      await stabiliser(tester);

      await appareil.couper(tester, port, vraiment: false);
      expect(port.envois, hasLength(1));
      expect(port.envois.single['e1'], ReponsePoint.acquis);
      expect(_avis(tester), t.pointSeance.partis(n: 1));
      expect(appareil.coffre.contenu, isEmpty);
      // Un seul identifiant pour tous les essais.
      expect(port.essais.map((e) => e.envoi).toSet(), hasLength(1));
      await tester.pump(AppDelais.nouvelEssaiCahier * 3);
      expect(port.envois, hasLength(1));
    },
  );

  testWidgets('passage change pendant l attente : la ligne de l eleve dit '
      'qu il n est pas encore envoye', (WidgetTester tester) async {
    final _Appareil appareil = _Appareil();
    final FauxPointSeance port = FauxPointSeance(point: cahierBrut());
    final GoRouter routeur = await appareil.ouvrir(tester, port);
    await repondre(tester, 'e1', ReponsePoint.acquis);
    await appareil.couper(tester, port, vraiment: true);
    await envoyerLeCahier(tester);
    await stabiliser(tester);
    routeur.go(Routes.enseignantATerminer);
    await stabiliser(tester);
    unawaited(routeur.push<void>(Routes.pointSeancePour('s1')));
    await stabiliser(tester);
    final Finder pasParti = find.textContaining(t.cahierEleve.pasEnregistre);
    await relireLeCahier(tester);
    expect(_cle('cahier-ligne-e2'), findsOneWidget);
    expect(pasParti, findsNothing);
    await ouvrirCarte(tester, 'e2');
    tester.widget<PassageCoran>(find.byType(PassageCoran)).onPassage!(
      const Passage(
        support: supportCoran,
        debut: Borne(17, ou: '2'),
        fin: Borne(19, ou: '2'),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await relireLeCahier(tester);
    expect(
      find.descendant(of: _cle('cahier-ligne-e2'), matching: pasParti),
      findsOneWidget,
    );
    expect(pasParti, findsOneWidget);
  });

  testWidgets('reseau coupe, application tuee : il part a la reouverture, sans '
      'ouvrir le cahier', (WidgetTester tester) async {
    final _Appareil appareil = _Appareil();
    final FauxPointSeance port = FauxPointSeance(point: pointAFaireBrut());
    await appareil.ouvrir(tester, port);
    await repondre(tester, 'e1', ReponsePoint.aRenforcer);
    await appareil.couper(tester, port, vraiment: true);
    await envoyerLeCahier(tester);
    await stabiliser(tester);
    await appareil.fermer(tester);
    appareil.coupe = false;
    port.refus = null;
    await appareil.ouvrir(tester, port, chemin: Routes.enseignantJournee);
    expect(port.envois.single['e1'], ReponsePoint.aRenforcer);
  });

  testWidgets(
    'le serveur a recu, sa reponse s est perdue : jamais deux envois',
    (WidgetTester tester) async {
      final _Appareil appareil = _Appareil();
      final FauxPointSeance port = FauxPointSeance(point: pointAFaireBrut())
        ..reponsePerdue = true;
      await appareil.ouvrir(tester, port);
      await repondre(tester, 'e1', ReponsePoint.acquis);
      await envoyerLeCahier(tester);
      await stabiliser(tester);
      expect(_avis(tester), t.pointSeance.enRoute);
      await tester.pump(AppDelais.nouvelEssaiCahier);
      await stabiliser(tester);
      expect(port.essais, hasLength(2));
      expect(port.envois, hasLength(1));
      expect(appareil.coffre.contenu, isEmpty);
    },
  );

  testWidgets(
    'un autre appareil l a deja envoye : rien n est recouvert, ce qui '
    'est saisi ici reste, propose en correction',
    (WidgetTester tester) async {
      final _Appareil appareil = _Appareil();
      final FauxPointSeance port = FauxPointSeance(point: pointAFaireBrut());
      await appareil.ouvrir(tester, port);
      await repondre(tester, 'e1', ReponsePoint.aRenforcer);
      port
        ..refus = RefusPoint.dejaEnvoye
        ..point = pointAFaireBrut(envoye: true);
      await envoyerLeCahier(tester);
      await stabiliser(tester);
      expect(_avis(tester), t.pointSeance.refusDejaEnvoye);
      expect(port.envois, isEmpty);
      expect(port.essais.single.correction, isFalse);
      expect(_cle('point-seance-envoye'), findsOneWidget);
      expect(appareil.coffre.contenu.keys.single, contains('/brouillons/'));
      // La page montre ce que le serveur a, et le dit ; rien a envoyer tant que
      // les siennes ne sont pas revues.
      expect(find.byKey(CartesCahier.cleDeCote), findsOneWidget);
      expect(find.text(t.pointSeance.deCote.titre), findsOneWidget);
      expect(_cle('point-seance-envoyer'), findsNothing);
      // Il les revoit, puis enregistre : la, il corrige.
      port.refus = null;
      await toucherVisible(tester, find.byKey(CartesCahier.cleEchanger));
      expect(find.text(t.pointSeance.deCote.miennes), findsOneWidget);
      expect(_cle('point-seance-envoye'), findsNothing);
      await envoyerLeCahier(tester);
      await stabiliser(tester);
      expect(port.essais.last.correction, isTrue);
      expect(port.envois.single['e1'], ReponsePoint.aRenforcer);
      expect(appareil.coffre.contenu, isEmpty);
    },
  );

  testWidgets(
    'deja envoye d un autre appareil, avec la vraie couche des avis : '
    'la phrase reste, un double appui ne recouvre rien, les siennes se '
    'revoient et ne se perdent pas',
    (WidgetTester tester) async {
      final _Appareil appareil = _Appareil();
      final Map<String, Object?> deLautre = cahierBrut(envoye: true);
      final FauxPointSeance port = FauxPointSeance(point: cahierBrut());
      await appareil.ouvrir(tester, port, avis: true);
      await repondre(tester, 'e1', ReponsePoint.acquis);
      await repondre(tester, 'e3', ReponsePoint.aRenforcer);
      await relireLeCahier(tester);
      port
        ..refus = RefusPoint.dejaEnvoye
        ..point = deLautre;
      final Finder envoyer = find.byKey(CartesCahier.cleEnvoyer);
      await tester.ensureVisible(envoyer);
      await tester.pump();
      final Offset la = tester.getCenter(envoyer);
      await tester.tapAt(la);
      port.refus = null;
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 60));
        await tester.tapAt(la);
      }
      await stabiliser(tester);
      await tester.pump(const Duration(seconds: 8));
      expect(port.essais, hasLength(1));
      // En haut, et dans la page.
      expect(find.text(t.pointSeance.refusDejaEnvoye), findsOneWidget);
      expect(find.text(t.pointSeance.deCote.titre), findsOneWidget);
      expect(find.byType(PointSeancePage), findsOneWidget);
      // Ce que le serveur a : Chams « A suivi ».
      Finder ligne(String e, String mots) => find.descendant(
        of: _cle('cahier-ligne-$e'),
        matching: find.textContaining(mots),
      );
      expect(ligne('e3', t.pointSeance.aSuivi), findsOneWidget);
      expect(find.textContaining(t.cahierEleve.pasEnregistre), findsNothing);

      // L'application fermee, elles attendent encore.
      await appareil.fermer(tester);
      await appareil.ouvrir(tester, port, avis: true);
      expect(find.text(t.pointSeance.deCote.titre), findsOneWidget);
      // Un double appui sur « Revoir » n'y revient pas aussitot.
      final Finder revoir = find.byKey(CartesCahier.cleEchanger);
      await tester.ensureVisible(revoir);
      await tester.tap(revoir);
      await tester.pump(const Duration(milliseconds: 250));
      await tester.tap(revoir);
      await stabiliser(tester);
      expect(find.text(t.pointSeance.deCote.miennes), findsOneWidget);
      expect(ligne('e3', t.pointSeance.aRenforcer), findsOneWidget);
      expect(ligne('e3', t.cahierEleve.pasEnregistre), findsOneWidget);
      // Revenir a ce qui est enregistre, puis encore aux siennes : rien ne se perd.
      await toucherVisible(tester, revoir);
      expect(ligne('e3', t.pointSeance.aSuivi), findsOneWidget);
      await toucherVisible(tester, revoir);
      await envoyerLeCahier(tester);
      await stabiliser(tester);
      expect(port.essais.last.correction, isTrue);
      expect(port.envois.single['e3'], ReponsePoint.aRenforcer);
      expect(appareil.coffre.contenu, isEmpty);
    },
  );

  testWidgets('delai passe : la page montre le serveur, dit que rien n est '
      'parti, et laisse relire les siennes', (WidgetTester tester) async {
    final _Appareil appareil = _Appareil();
    final FauxPointSeance port = FauxPointSeance(
      point: cahierBrut(envoye: true),
    );
    await appareil.ouvrir(tester, port, avis: true);
    await repondre(tester, 'e3', ReponsePoint.aRenforcer);
    port
      ..refus = RefusPoint.delaiDepasse
      ..point = <String, Object?>{
        ...cahierBrut(envoye: true),
        'peut_envoyer': false,
      };
    await envoyerLeCahier(tester);
    await stabiliser(tester);
    await tester.pump(const Duration(seconds: 8));
    expect(port.envois, isEmpty);
    expect(find.text(t.pointSeance.deCote.titre), findsOneWidget);
    expect(find.text(t.pointSeance.refusDelai), findsNWidgets(2));
    expect(find.textContaining(t.cahierEleve.pasEnregistre), findsNothing);
    await toucherVisible(tester, find.byKey(CartesCahier.cleEchanger));
    expect(
      find.descendant(
        of: _cle('cahier-ligne-e3'),
        matching: find.textContaining(t.pointSeance.aRenforcer),
      ),
      findsOneWidget,
    );
    expect(_cle('point-seance-envoyer'), findsNothing);
  });

  testWidgets('reponse changee pendant l attente : dite « pas enregistree », '
      'encore apres le depart de l ancienne', (WidgetTester tester) async {
    final _Appareil appareil = _Appareil();
    final FauxPointSeance port = FauxPointSeance(point: cahierBrut());
    final GoRouter routeur = await appareil.ouvrir(tester, port);
    await repondre(tester, 'e1', ReponsePoint.acquis);
    await appareil.couper(tester, port, vraiment: true);
    await envoyerLeCahier(tester);
    await stabiliser(tester);
    routeur.go(Routes.enseignantATerminer);
    await stabiliser(tester);
    unawaited(routeur.push<void>(Routes.pointSeancePour('s1')));
    await stabiliser(tester);
    await repondre(tester, 'e3', ReponsePoint.aRenforcer);
    await relireLeCahier(tester);
    final Finder dit = find.descendant(
      of: _cle('cahier-ligne-e3'),
      matching: find.textContaining(t.cahierEleve.pasEnregistre),
    );
    expect(dit, findsOneWidget);
    await appareil.couper(tester, port, vraiment: false);
    expect(port.envois, hasLength(1));
    expect(_cle('point-seance-en-route'), findsNothing);
    expect(dit, findsOneWidget);
    await envoyerLeCahier(tester);
    await stabiliser(tester);
    expect(port.envois.last['e3'], ReponsePoint.aRenforcer);
    expect(port.essais.last.correction, isTrue);
  });

  testWidgets(
    'parti sans la personne et refuse : ses reponses lui reviennent',
    (WidgetTester tester) async {
      final _Appareil appareil = _Appareil();
      final FauxPointSeance port = FauxPointSeance(point: pointAFaireBrut());
      final GoRouter routeur = await appareil.ouvrir(tester, port);
      await repondre(tester, 'e1', ReponsePoint.acquis);
      await appareil.couper(tester, port, vraiment: true);
      await envoyerLeCahier(tester);
      await stabiliser(tester);
      port.refus = RefusPoint.presentsChanges;
      appareil.reseau.add(false);
      await stabiliser(tester);
      expect(_avis(tester), t.pointSeance.departRefuse);
      port.refus = null;
      routeur.go(Routes.pointSeancePour('s1'));
      await stabiliser(tester);
      expect(_cle('point-seance-en-route'), findsNothing);
      await envoyerLeCahier(tester);
      await stabiliser(tester);
      expect(port.envois.single['e1'], ReponsePoint.acquis);
    },
  );

  testWidgets(
    'sans reseau, la derniere lecture ouvre la page ; elle se relit au '
    'retour',
    (WidgetTester tester) async {
      final _Appareil appareil = _Appareil();
      final FauxPointSeance port = FauxPointSeance(point: pointAFaireBrut());
      await appareil.ouvrir(tester, port);
      await appareil.fermer(tester);
      appareil.coupe = true;
      port.refus = RefusPoint.reseau;
      await appareil.ouvrir(tester, port);
      expect(find.text('Bilal'), findsOneWidget);
      port.point = pointUnSeulPresent();
      await appareil.couper(tester, port, vraiment: false);
      expect(find.text('Bilal'), findsNothing);
      expect(_cle('point-seance-choix-e1'), findsOneWidget);
    },
  );

  testWidgets('jamais ouvert, sans reseau : la page le dit, puis se remplit '
      'seule au retour', (WidgetTester tester) async {
    final _Appareil appareil = _Appareil()..coupe = true;
    final FauxPointSeance port = FauxPointSeance(
      point: pointAFaireBrut(),
      refus: RefusPoint.reseau,
    );
    await appareil.ouvrir(tester, port);
    expect(_cle('point-seance-erreur'), findsOneWidget);
    await appareil.couper(tester, port, vraiment: false);
    expect(find.text('Bilal'), findsOneWidget);
  });

  testWidgets('un seul eleve, sans reseau : un toucher, garde, puis parti', (
    WidgetTester tester,
  ) async {
    final _Appareil appareil = _Appareil();
    final FauxPointSeance port = FauxPointSeance(point: pointUnSeulPresent());
    await appareil.ouvrir(tester, port);
    await appareil.couper(tester, port, vraiment: true);
    await repondre(tester, 'e1', ReponsePoint.acquis);
    await envoyerLeCahier(tester);
    await stabiliser(tester);
    expect(_avis(tester), t.pointSeance.enRoute);
    await appareil.couper(tester, port, vraiment: false);
    expect(port.envois, hasLength(1));
  });

  testWidgets('« Ecrire le point » ne revient plus quand le point est '
      'confirme par un autre chemin', (WidgetTester tester) async {
    for (final String seance in <String>['s1', 's2']) {
      final FauxPointSeance port = FauxPointSeance(point: pointAFaireBrut());
      await _Appareil().ouvrir(tester, port);
      _boite(tester)
          .read(avisEphemereProvider.notifier)
          .attendre(
            t.pointSeance.finAilleurs,
            cle: cleAvisCahier(seance),
            libelle: t.pointSeance.finAilleursOuvrir,
            geste: () {},
          );
      await repondre(tester, 'e1', ReponsePoint.acquis);
      await envoyerLeCahier(tester);
      await stabiliser(tester);
      await tester.pump(AppMouvement.avisMaintien);
      await tester.pump(const Duration(seconds: 1));
      // Celui d'une autre seance attend toujours.
      expect(
        _avis(tester),
        seance == 's1' ? isNull : t.pointSeance.finAilleurs,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    }
  });

  testWidgets('un autre compte sur le meme appareil ne lit rien', (
    WidgetTester tester,
  ) async {
    final _Appareil appareil = _Appareil();
    final FauxPointSeance port = FauxPointSeance(point: pointAFaireBrut());
    await appareil.ouvrir(tester, port);
    await repondre(tester, 'e1', ReponsePoint.acquis);
    await ecrireLaNote(tester, 'Revoir la page 13.');
    await appareil.fermer(tester);
    await appareil.ouvrir(tester, port, profil: 'autre');
    expect(find.text('Revoir la page 13.'), findsNothing);
  });

  testWidgets('se deconnecter : ce qui n est pas parti se compte, puis tout '
      's efface', (WidgetTester tester) async {
    final _Appareil appareil = _Appareil();
    final FauxPointSeance port = FauxPointSeance(point: pointAFaireBrut());
    await appareil.ouvrir(tester, port);
    await repondre(tester, 'e1', ReponsePoint.acquis);
    await appareil.couper(tester, port, vraiment: true);
    await envoyerLeCahier(tester);
    await stabiliser(tester);
    final EnvoisCahier file = _boite(tester)
        .read(envoisCahierProvider.notifier);
    expect(await cahiersRestantsApresEnvoi(file), 1);
    port.refus = null;
    expect(await cahiersRestantsApresEnvoi(file), 0);
    expect(port.envois, hasLength(1));

    appareil.coffre.contenu['p/brouillons/s1'] = '{}';
    appareil.coffre.contenu['p/envois/s1'] = '{}';
    appareil.coffre.contenu['q/envois/s1'] = '{}';
    await appareil.coffre.vider('p');
    expect(
      appareil.coffre.contenu.keys.where((String k) => k.startsWith('p/')),
      isEmpty,
    );
    expect(appareil.coffre.contenu, contains('q/envois/s1'));
  });

  test('une panne se retente, un refus se dit', () {
    for (final String c in <String>[
      '',
      '503',
      '429',
      '401',
      '57014',
      '40001',
      // La fonction manque encore : jamais l'ancien chemin.
      'PGRST202',
      '42883',
    ]) {
      expect(
        PointSeanceSupabase.refusDepuis(c, 'x'),
        RefusPoint.reseau,
        reason: c,
      );
    }
    for (final String c in <String>['P0001', '22023', '23514', '404']) {
      expect(
        PointSeanceSupabase.refusDepuis(c, 'x'),
        RefusPoint.autre,
        reason: c,
      );
    }
  });

  // CAPTURE_DIR=docs/current/captures/E2E/CAHIER-FIABLE flutter test \
  //   test/features/point_seance/cahier_fiable_test.dart
  group('CAHIER-FIABLE captures', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    for (final Size taille in const <Size>[
      Size(320, 1100),
      Size(390, 1100),
      Size(1440, 900),
    ]) {
      for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
        final String nom = '${taille.width.toInt()}-${langue.languageCode}';
        testWidgets(nom, (WidgetTester tester) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          final _Appareil appareil = _Appareil();
          final FauxPointSeance port = FauxPointSeance(
            point: pointAFaireBrut(),
          );
          final GoRouter routeur = await appareil.ouvrir(
            tester,
            port,
            taille: taille,
            direction: langue == AppLocale.ar ? TextDirection.rtl : null,
            aTerminer: true,
          );
          await repondre(tester, 'e1', ReponsePoint.acquis);
          await appareil.couper(tester, port, vraiment: true);
          await envoyerLeCahier(tester);
          await stabiliser(tester);
          routeur.go(Routes.enseignantATerminer);
          await stabiliser(tester);
          await capturerVue(tester, 'a-terminer-$nom');
          unawaited(routeur.push<void>(Routes.pointSeancePour('s1')));
          await stabiliser(tester);
          await capturerVue(tester, 'en-attente-$nom');
          // L'appareil n'a pas pu l'ecrire, puis un cahier garde trop longtemps.
          _boite(tester)
              .read(pasGardesProvider.notifier)
              .noter((RayonCahier.envois, 's1'), ecrit: false);
          await stabiliser(tester);
          await capturerVue(tester, 'pas-garde-$nom');
          _boite(tester)
              .read(pasGardesProvider.notifier)
              .noter((RayonCahier.envois, 's1'), ecrit: true);
          final String cle = appareil.coffre.contenu.keys.singleWhere(
            (String k) => k.contains('/envois/'),
          );
          final Map<String, Object?> garde =
              jsonDecode(appareil.coffre.contenu[cle]!) as Map<String, Object?>;
          appareil.coffre.contenu[cle] = jsonEncode(<String, Object?>{
            ...garde,
            'le': '2026-12-01T10:00:00Z',
          });
          await appareil.fermer(tester);
          await appareil.ouvrir(
            tester,
            port,
            taille: taille,
            direction: langue == AppLocale.ar ? TextDirection.rtl : null,
          );
          await capturerVue(tester, 'ancien-$nom');
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
