// CHARGEMENT-CODE-1 (03/12/2026) : une page du Coran qui n'arrive pas dit sa
// vraie cause (K-59 ; LOT-DEPOT-SIMPLE : « jamais « connexion » pour un refus
// du serveur »). Phrases : `REFONTE-ESPACES/chargement-supports/SPEC.md` §3.2
// a §3.4, arbitrages A4, A5, A8, A13.
//
// Les erreurs sont fabriquees par le VRAI chargeur des livres (reponse 403,
// coupure du transport, fichier qui ne correspond pas a son empreinte), puis
// levees par la mise en page : le chemin est celui de l'application, de la
// reponse du serveur jusqu'a la phrase a l'ecran.
//
// Les phrases attendues sont ecrites en clair (francais) : ces tests se
// compilent aussi sur `main`, ou ils echouent, ce qui prouve le defaut.
//
// Ce que ces tests ne prouvent pas : la production (seul le directeur la
// prouve), un vrai reseau, un vrai navigateur.

import 'dart:async';
import 'dart:convert';
import 'dart:io' show SocketException;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rewayah_academy/core/coran/vue_lecteur.dart'
    show CauseEchecPage;
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres/chargeur_livres.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/tc_coran/layout_lignes_indisponible.dart';
import 'package:rewayah_academy/core/tc_coran/layout_madina_15.dart';
import 'package:rewayah_academy/core/tc_coran/moteur_mushaf.dart'
    show causeEchecDe;
import 'package:rewayah_academy/core/tc_coran/port_corpus_coran.dart';
import 'package:rewayah_academy/core/tc_coran/port_layout_mushaf.dart';
import 'package:rewayah_academy/core/widgets/skeleton.dart';
import 'package:rewayah_academy/features/salle_enseignant/page_coran_salle.dart';
import 'package:rewayah_academy/features/tc_mushaf/page_madina_15.dart';
import 'package:rewayah_academy/features/tc_mushaf/vue_focus_classe.dart';
import 'package:rewayah_academy/features/tc_mushaf/vue_page_mushaf.dart';

import '../../capture/outil_capture.dart';
import '../../support/mushaf_15l.dart';

const int _page = 544;

/// Une ressource qu'on va chercher a une adresse (le telechargement reel du
/// chargeur, `http.get`).
RessourceLivre _aAdresse() => RessourceLivre(
  id: 'madina15-test',
  nature: NatureRessource.donnees,
  source: SourceAdresse(
    () async => Uri.parse('https://livres.invalid/madina15.json'),
  ),
  empreinte: 'a' * 64,
  taille: 4,
);

/// L'erreur que le vrai chargeur leve quand le client HTTP repond par
/// [reponse].
Future<Object> _erreurDuChargeur(MockClientHandler reponse) async {
  try {
    await http.runWithClient(
      () => ChargeurLivres(depot: DepotLivresMemoire()).obtenir(_aAdresse()),
      () => MockClient(reponse),
    );
  } on Object catch (erreur) {
    return erreur;
  }
  throw StateError('le chargeur aurait du echouer');
}

/// L'erreur que le vrai chargeur leve pour un fichier du site qui ne
/// correspond pas a son empreinte.
Future<Object> _erreurIntegrite() async {
  try {
    await ChargeurLivres(
      depot: DepotLivresMemoire(),
      lireWeb: (String _) async => Uint8List.fromList(utf8.encode('faux')),
    ).obtenir(
      RessourceLivre(
        id: 'madina15-p541',
        nature: NatureRessource.donnees,
        source: const SourceWeb('livres/madina15-p541.json'),
        empreinte: 'b' * 64,
        taille: 4,
      ),
    );
  } on Object catch (erreur) {
    return erreur;
  }
  throw StateError('le chargeur aurait du refuser le fichier');
}

/// Un client qui rend une reponse en flux, telle quelle (le flux d'un
/// `MockClient.streaming` ne transmet pas sa fin sous l'horloge du test).
class _ClientLent extends http.BaseClient {
  _ClientLent(this.reponse);

  final http.StreamedResponse Function() reponse;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async =>
      reponse();
}

late Object _refus;
late Object _coupure;
late Object _integrite;

/// La mise en page de l'application, en panne a la demande, ou retenue.
class _MiseEnPagePilotable extends LayoutMadina15 {
  _MiseEnPagePilotable({this.panne, this.panneComposition})
    : super(chargeur: ChargeurLivres(depot: DepotLivresMemoire()));

  Object? panne;

  /// Ce que la source promet (la composition de Medine) ne se lit pas ; le
  /// texte, lui, arrive.
  Object? panneComposition;

  @override
  Future<DisponibiliteLayout> disponibilite() async {
    final Object? p = panneComposition;
    // ignore: only_throw_errors
    if (p != null) throw p;
    return super.disponibilite();
  }

  int lectures = 0;
  Completer<void>? retenue;

  @override
  Future<LayoutPage?> layoutDe(int numeroPage) async {
    lectures++;
    final Completer<void>? r = retenue;
    if (r != null) await r.future;
    final Object? p = panne;
    // Les vraies erreurs du chargeur, telles quelles.
    // ignore: only_throw_errors
    if (p != null) throw p;
    return super.layoutDe(numeroPage);
  }
}

/// Le reseau de l'appareil, que le test coupe et retablit.
final class _Reseau {
  final StreamController<bool> flux = StreamController<bool>.broadcast();
  bool horsLigne = false;

  Override get surcharge => horsLigneProvider.overrideWith((Ref _) async* {
    yield horsLigne;
    yield* flux.stream;
  });

  void poser({required bool horsLigne}) {
    this.horsLigne = horsLigne;
    flux.add(horsLigne);
  }
}

/// Un corpus dont la page est lue mais vide : le texte n'est pas installe.
class _CorpusSansTexte extends CorpusDepuisLayout {
  _CorpusSansTexte() : super(layoutMadina15DesTests());

  @override
  Future<PageCorpus?> page(int numeroPage) async =>
      PageCorpus(numero: numeroPage, versets: const <VersetCorpus>[]);
}

/// Monte le lecteur (`VuePageMushaf`) ou la page de la salle.
Future<void> _monter(
  WidgetTester tester, {
  required PortLayoutMushaf miseEnPage,
  bool salle = false,
  bool police = true,
  _Reseau? reseau,
  Size taille = const Size(412, 915),
  Widget? vue,
  ValueListenable<int>? numeroSalle,
  PortCorpusCoran? corpus,
}) async {
  fixerVueCapture(tester, taille, 1);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    hoteCapture(
      Scaffold(
        body: SizedBox(
          height: taille.height,
          child: salle
              ? ValueListenableBuilder<int>(
                  valueListenable: numeroSalle ?? ValueNotifier<int>(_page),
                  builder: (BuildContext _, int numero, Widget? _) =>
                      PageCoranSalle(numero: numero, surCarte: true),
                )
              : vue ?? const VuePageMushaf(),
        ),
      ),
      surcharges: <Override>[
        ...surchargesMadina15(
          page: _page,
          layout: miseEnPage,
          policeMushaf: police,
          corpus: corpus,
        ),
        (reseau ?? _Reseau()).surcharge,
      ],
    ),
  );
  for (int i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Le texte de [finder] qui contient [extrait], pour un message d'echec.
Finder _contient(String extrait) => find.textContaining(extrait);

const String _phraseReseauDAvant = 'Dès que le réseau revient';
const String _reessayer = 'Réessayer';

void main() {
  setUpAll(() async {
    await chargerPoliceMadina15();
    _refus = await _erreurDuChargeur(
      (http.Request _) async => http.Response('refus', 403),
    );
    _coupure = await _erreurDuChargeur(
      (http.Request _) async => throw http.ClientException('coupure'),
    );
    _integrite = await _erreurIntegrite();
  });

  setUp(() => LocaleSettings.setLocale(AppLocale.fr));

  group('Le chargeur des livres range chaque echec sous sa vraie cause', () {
    test('un refus du serveur (403) est un refus, jamais le reseau', () {
      expect(_refus, isA<EchecLivre>());
      expect((_refus as EchecLivre).motif.name, 'serveur');
    });

    test('une coupure du transport est le reseau', () {
      expect((_coupure as EchecLivre).motif.name, 'reseau');
    });

    test('un fichier qui ne correspond pas a son empreinte est refuse', () {
      expect((_integrite as EchecLivre).motif.name, 'integrite');
    });

    // Revue du pilote (04/12) : dans le navigateur, un 403 de R2 ou du CDN
    // sans en-tete CORS arrive en ClientException ; l'eleve est en ligne.
    test('navigateur : une ClientException ne prouve pas une coupure', () {
      final http.ClientException e = http.ClientException('Failed to fetch');
      expect(motifEchecDe(e, navigateur: true), MotifEchecLivre.inconnue);
      expect(motifEchecDe(e, navigateur: false), MotifEchecLivre.reseau);
    });

    test('sans cause connue, le reseau seulement si l appareil se sait hors '
        'ligne', () {
      const EchecLivre e = EchecLivre(MotifEchecLivre.inconnue, 'p544');
      expect(causeEchecDe(e), CauseEchecPage.inconnue);
      expect(causeEchecDe(e, horsLigne: true), CauseEchecPage.reseau);
      // Un refus reste un refus, meme hors ligne.
      expect(causeEchecDe(_refus, horsLigne: true), CauseEchecPage.serveur);
    });

    test(
      '511 (portail captif, RFC 6585) est le reseau ; 403 reste un refus',
      () async {
        final Object captif = await _erreurDuChargeur(
          (http.Request _) async => http.Response('', 511),
        );
        expect((captif as EchecLivre).motif, MotifEchecLivre.reseau);
      },
    );

    // Revue du pilote (04/12, point 1) : une requete muette ne garde pas sa
    // place ; « Reessayer » relance vraiment.
    testWidgets('une requete muette echoue a 20 s, sans cause, et la '
        'suivante repart', (WidgetTester tester) async {
      int envois = 0;
      final ChargeurLivres c = ChargeurLivres(depot: DepotLivresMemoire());
      Object? echec;
      await http.runWithClient(
        () async {
          unawaited(
            c
                .obtenir(_aAdresse())
                .then<void>((_) {}, onError: (Object e) => echec = e),
          );
          await tester.pump(const Duration(seconds: 19));
          expect(echec, isNull);
          await tester.pump(const Duration(seconds: 2));
          expect((echec! as EchecLivre).motif, MotifEchecLivre.inconnue);
          unawaited(c.obtenir(_aAdresse()).then<void>((_) {}, onError: (_) {}));
          await tester.pump();
          expect(envois, 2, reason: 'la place en vol est liberee');
          await tester.pump(const Duration(seconds: 21));
        },
        () => MockClient((http.Request _) {
          envois++;
          return Completer<http.Response>().future;
        }),
      );
    });

    testWidgets('un telechargement lent qui avance n est jamais coupe', (
      WidgetTester tester,
    ) async {
      final Uint8List contenu = Uint8List.fromList(utf8.encode('abcdef'));
      final String empreinte =
          await tester.runAsync(() => empreinteSha256(contenu)) ?? '';
      final RessourceLivre r = RessourceLivre(
        id: 'lent',
        nature: NatureRessource.donnees,
        source: SourceAdresse(
          () async => Uri.parse('https://livres.invalid/l'),
        ),
        empreinte: empreinte,
        taille: contenu.length,
      );
      Uint8List? recu;
      await http.runWithClient(
        () async {
          unawaited(
            ChargeurLivres(depot: DepotLivresMemoire())
                .obtenir(r)
                .then((Uint8List o) => recu = o),
          );
          // Trois morceaux, 15 s d'ecart : 45 s en tout, jamais 20 s muettes.
          for (int i = 0; i < 4; i++) {
            await tester.pump(const Duration(seconds: 15));
          }
          // La fin du flux et le controle de l empreinte suivent.
          for (int i = 0; i < 3; i++) {
            await tester.pump(const Duration(seconds: 1));
          }
          expect(recu, contenu);
        },
        () => _ClientLent(() {
          final StreamController<List<int>> flux =
              StreamController<List<int>>();
          unawaited(() async {
            for (int i = 0; i < 3; i++) {
              await Future<void>.delayed(const Duration(seconds: 15));
              flux.add(contenu.sublist(i * 2, i * 2 + 2));
            }
            await flux.close();
          }());
          return http.StreamedResponse(flux.stream, 200);
        }),
      );
    });

    test('une SocketException brute est une coupure prouvee', () {
      expect(
        motifEchecDe(const SocketException('hors ligne')),
        MotifEchecLivre.reseau,
      );
      expect(motifEchecDe(StateError('autre')), MotifEchecLivre.inconnue);
    });
  });

  group('Le lecteur dit une phrase vraie par cause', () {
    testWidgets('reseau : la page n est pas arrivee, le reseau est peut-etre '
        'lent ou coupe, et « Reessayer »', (WidgetTester tester) async {
      await _monter(tester, miseEnPage: _MiseEnPagePilotable(panne: _coupure));
      expect(find.text("La page $_page n'est pas arrivée"), findsOneWidget);
      expect(
        _contient('le réseau est peut-être lent ou coupé'),
        findsOneWidget,
      );
      expect(find.text(_reessayer), findsOneWidget);
      expect(_contient(_phraseReseauDAvant), findsNothing);
    });

    testWidgets('refus du serveur : jamais le reseau de l eleve', (
      WidgetTester tester,
    ) async {
      await _monter(tester, miseEnPage: _MiseEnPagePilotable(panne: _refus));
      expect(
        find.text("La page $_page ne s'ouvre pas pour l'instant"),
        findsOneWidget,
      );
      expect(_contient("Ce n'est pas ton réseau"), findsOneWidget);
      expect(_contient(_phraseReseauDAvant), findsNothing);
      expect(_contient('lent ou coupé'), findsNothing);
      expect(find.text(_reessayer), findsOneWidget);
    });

    testWidgets('integrite : le fichier recu n a pas ete utilise', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        miseEnPage: _MiseEnPagePilotable(panne: _integrite),
      );
      expect(
        find.text("La page $_page n'a pas pu être vérifiée"),
        findsOneWidget,
      );
      expect(_contient("il n'a pas été utilisé"), findsOneWidget);
      expect(_contient(_phraseReseauDAvant), findsNothing);
      expect(find.text(_reessayer), findsOneWidget);
    });

    testWidgets('20 s sans reponse : la page n est pas arrivee, sans cause, '
        'et « Reessayer » relit la page', (WidgetTester tester) async {
      final _MiseEnPagePilotable miseEnPage = _MiseEnPagePilotable()
        ..retenue = Completer<void>();
      await _monter(tester, miseEnPage: miseEnPage);
      expect(find.byType(Skeleton), findsWidgets);

      await tester.pump(const Duration(seconds: 19));
      expect(find.text("La page $_page n'est pas arrivée"), findsNothing);

      await tester.pump(const Duration(seconds: 2));
      expect(find.text("La page $_page n'est pas arrivée"), findsOneWidget);
      // Aucune cause : on ne la connait pas (A8).
      expect(find.text('Réessaie.'), findsOneWidget);
      expect(_contient('réseau'), findsNothing);
      expect(_contient('académie'), findsNothing);

      miseEnPage.retenue = null;
      await tester.tap(find.text(_reessayer));
      await stabiliser(tester);
      expect(find.byType(PageMadina15), findsOneWidget);
      await tester.pump(const Duration(seconds: 30));
      expect(tester.takeException(), isNull);
    });

    // Revue du pilote (04/12, point 6) : le rendu focus ne dit plus « page
    // vide » pendant que la page arrive.
    testWidgets('focus : la page qui arrive attend, puis 20 s, puis '
        '« Reessayer »', (WidgetTester tester) async {
      final _MiseEnPagePilotable miseEnPage = _MiseEnPagePilotable()
        ..retenue = Completer<void>();
      await _monter(
        tester,
        miseEnPage: miseEnPage,
        vue: const VueFocusClasse(pageFeuilletee: _page),
      );
      expect(find.byType(Skeleton), findsWidgets);
      expect(find.text(t.eleve.coran.absent), findsNothing);

      await tester.pump(const Duration(seconds: 21));
      expect(find.text("La page $_page n'est pas arrivée"), findsOneWidget);
      expect(find.text(_reessayer), findsOneWidget);

      miseEnPage.retenue = null;
      await tester.tap(find.text(_reessayer));
      await stabiliser(tester);
      expect(find.text("La page $_page n'est pas arrivée"), findsNothing);
      await tester.pump(const Duration(seconds: 30));
      expect(tester.takeException(), isNull);
    });

    testWidgets('hors ligne : pas de bouton, et la page se rouvre d elle-meme '
        'au retour du reseau', (WidgetTester tester) async {
      final _Reseau reseau = _Reseau()..horsLigne = true;
      final _MiseEnPagePilotable miseEnPage = _MiseEnPagePilotable(
        panne: _coupure,
      );
      await _monter(tester, miseEnPage: miseEnPage, reseau: reseau);
      expect(
        find.text("La page $_page n'est pas encore gardée sur cet appareil"),
        findsOneWidget,
      );
      expect(find.text(_reessayer), findsNothing);

      miseEnPage.panne = null;
      reseau.poser(horsLigne: false);
      await stabiliser(tester);
      expect(find.byType(PageMadina15), findsOneWidget);
      await tester.pump(const Duration(seconds: 30));
      expect(tester.takeException(), isNull);
    });

    // Revue du pilote (04/12) : une relecture par retour du reseau, a chaque
    // retour, et jamais de boucle.
    testWidgets('deux coupures, deux retours : deux relectures, pas plus', (
      WidgetTester tester,
    ) async {
      final _Reseau reseau = _Reseau()..horsLigne = true;
      final _MiseEnPagePilotable miseEnPage = _MiseEnPagePilotable(
        // Une Error : Riverpod ne la relance pas seul, on ne compte que les
        // relectures de l'ecran.
        panne: StateError('coupure'),
      );
      await _monter(tester, miseEnPage: miseEnPage, reseau: reseau);
      // Une relecture relit toutes les sources de la page (RECHARGE-1) : on
      // compare les retours entre eux, pas a un nombre fixe d'appels.
      final List<int> parRetour = <int>[];
      for (int cycle = 1; cycle <= 2; cycle++) {
        final int avant = miseEnPage.lectures;
        reseau.poser(horsLigne: false);
        await stabiliser(tester);
        await tester.pump(const Duration(seconds: 30));
        parRetour.add(miseEnPage.lectures - avant);
        reseau.poser(horsLigne: true);
        await stabiliser(tester);
      }
      expect(parRetour.first, greaterThan(0), reason: 'premier retour');
      expect(parRetour.last, parRetour.first, reason: 'second retour');
      final int fin = miseEnPage.lectures;
      await tester.pump(const Duration(seconds: 30));
      expect(miseEnPage.lectures, fin, reason: 'aucune boucle');
      expect(tester.takeException(), isNull);
    });
  });

  group('La salle', () {
    testWidgets('police : sa phrase seulement quand c est la police qui '
        'manque ; une page refusee dit sa cause', (WidgetTester tester) async {
      // La police manque, la page est la : la phrase de l'ecriture.
      await _monter(
        tester,
        miseEnPage: _MiseEnPagePilotable(),
        salle: true,
        police: false,
      );
      expect(find.text(t.salle.coran.indisponible), findsOneWidget);

      // La police est la, la page est refusee : la cause de la page, jamais
      // la phrase de l'ecriture (le defaut de `page_coran_salle.dart`).
      await tester.pumpWidget(const SizedBox());
      await _monter(
        tester,
        miseEnPage: _MiseEnPagePilotable(panne: _refus),
        salle: true,
      );
      expect(find.text(t.salle.coran.indisponible), findsNothing);
      expect(
        find.text("La page $_page ne s'ouvre pas pour l'instant"),
        findsOneWidget,
      );
      expect(_contient('Le cours continue'), findsOneWidget);
      expect(find.text(_reessayer), findsOneWidget);
    });

    // Revue du pilote (04/12, point 5) : sur `main`, ce cas disait la phrase
    // de l'ecriture ; avant ce correctif, « La page N n'est pas arrivee »,
    // alors que le texte etait arrive.
    testWidgets('texte arrive, composition de Medine refusee : la phrase le '
        'dit, avec sa cause', (WidgetTester tester) async {
      await _monter(
        tester,
        miseEnPage: _MiseEnPagePilotable(panneComposition: _refus),
        salle: true,
      );
      expect(find.byKey(PageCoranSalle.cleIndisponible), findsOneWidget);
      expect(
        find.text('La page $_page est arrivée sans sa composition de Médine'),
        findsOneWidget,
      );
      expect(
        _contient("l'académie n'a pas pu donner la composition"),
        findsOneWidget,
      );
      expect(_contient("n'est pas arrivée"), findsNothing);
      expect(find.text(t.salle.coran.indisponible), findsNothing);
      expect(find.text(_reessayer), findsOneWidget);
    });

    testWidgets('texte arrive, composition coupee par le reseau', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        miseEnPage: _MiseEnPagePilotable(panneComposition: _coupure),
        salle: true,
      );
      expect(
        _contient("la composition n'a pas pu être téléchargée"),
        findsOneWidget,
      );
    });

    // Revue du pilote (04/12, point mineur) : ni « pas arrivee », ni un
    // « Reessayer » qui ne ferait rien.
    testWidgets('texte non installe : la phrase le dit, sans Reessayer', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        // Sans composition de Medine (avec elle, la page se lit dans ses
        // lignes) et sans texte.
        miseEnPage: const LayoutLignesIndisponible(),
        salle: true,
        corpus: _CorpusSansTexte(),
      );
      expect(
        find.text("Le texte de la page $_page n'est pas installé"),
        findsOneWidget,
      );
      expect(_contient("n'est pas arrivée"), findsNothing);
      expect(find.text(_reessayer), findsNothing);
    });

    testWidgets('numero hors de l edition : la phrase le dit, sans '
        'Reessayer', (WidgetTester tester) async {
      await _monter(
        tester,
        miseEnPage: _MiseEnPagePilotable(),
        salle: true,
        numeroSalle: ValueNotifier<int>(605),
      );
      expect(
        find.text("La page 605 n'existe pas dans cette édition"),
        findsOneWidget,
      );
      expect(_contient("n'est pas arrivée"), findsNothing);
      expect(find.text(_reessayer), findsNothing);
    });

    // Revue du pilote (04/12, point 2) : l'ancienne page restait sans signe
    // et sans delai.
    testWidgets('page suivante qui ne vient pas : l ancienne reste avec la '
        'barre, puis 20 s, puis la page n est pas arrivee', (
      WidgetTester tester,
    ) async {
      final _MiseEnPagePilotable miseEnPage = _MiseEnPagePilotable();
      final ValueNotifier<int> numero = ValueNotifier<int>(_page);
      await _monter(
        tester,
        miseEnPage: miseEnPage,
        salle: true,
        numeroSalle: numero,
      );
      expect(find.byType(PageMadina15), findsOneWidget);
      expect(find.byKey(PageCoranSalle.clePreparation), findsNothing);

      // Une page qui n'est pas une voisine (pas lue en avance), retenue.
      miseEnPage.retenue = Completer<void>();
      numero.value = _page + 4;
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(PageMadina15), findsOneWidget);
      expect(find.byKey(PageCoranSalle.clePreparation), findsOneWidget);
      expect(_contient("n'est pas arrivée"), findsNothing);

      await tester.pump(const Duration(seconds: 20));
      expect(find.byType(PageMadina15), findsNothing);
      expect(
        find.text("La page ${_page + 4} n'est pas arrivée"),
        findsOneWidget,
      );
      expect(find.text(_reessayer), findsOneWidget);

      // La page arrive : elle se compose.
      miseEnPage.retenue!.complete();
      miseEnPage.retenue = null;
      await tester.tap(find.text(_reessayer));
      for (int i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byType(PageMadina15), findsOneWidget);
      expect(find.byKey(PageCoranSalle.clePreparation), findsNothing);
    });
  });

  group('Captures CHARGEMENT-CODE-1', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);

    final Map<String, Object> pannes = <String, Object>{};
    setUpAll(() {
      pannes
        ..['reseau'] = _coupure
        ..['serveur'] = _refus
        ..['integrite'] = _integrite;
    });

    for (final Size taille in const <Size>[Size(412, 915), Size(1280, 800)]) {
      final int l = taille.width.toInt();
      for (final String cause in <String>['reseau', 'serveur', 'integrite']) {
        testWidgets('lecteur $cause $l', (WidgetTester tester) async {
          await _monter(
            tester,
            miseEnPage: _MiseEnPagePilotable(panne: pannes[cause]),
            taille: taille,
          );
          await capturer(tester, 'lecteur-${cause}_$l');
        });
      }
      testWidgets('lecteur sans reponse $l', (WidgetTester tester) async {
        await _monter(
          tester,
          miseEnPage: _MiseEnPagePilotable()..retenue = Completer<void>(),
          taille: taille,
        );
        await tester.pump(const Duration(seconds: 21));
        await capturer(tester, 'lecteur-sans-reponse_$l');
      });
      testWidgets('lecteur hors ligne $l', (WidgetTester tester) async {
        await _monter(
          tester,
          miseEnPage: _MiseEnPagePilotable(panne: _coupure),
          reseau: _Reseau()..horsLigne = true,
          taille: taille,
        );
        await capturer(tester, 'lecteur-hors-ligne_$l');
      });
      testWidgets('salle serveur $l', (WidgetTester tester) async {
        await _monter(
          tester,
          miseEnPage: _MiseEnPagePilotable(panne: _refus),
          salle: true,
          taille: taille,
        );
        await capturer(tester, 'salle-serveur_$l');
      });
      testWidgets('salle police $l', (WidgetTester tester) async {
        await _monter(
          tester,
          miseEnPage: _MiseEnPagePilotable(),
          salle: true,
          police: false,
          taille: taille,
        );
        await capturer(tester, 'salle-police_$l');
      });
    }

    group('en arabe', () {
      // La langue se charge hors du `FakeAsync` de `testWidgets`.
      setUp(() => LocaleSettings.setLocale(AppLocale.ar));
      tearDown(() => LocaleSettings.setLocale(AppLocale.fr));
      for (final Size taille in const <Size>[Size(412, 915), Size(1280, 800)]) {
        final int l = taille.width.toInt();
        testWidgets('lecteur serveur arabe $l', (WidgetTester tester) async {
          await _monter(
            tester,
            miseEnPage: _MiseEnPagePilotable(panne: _refus),
            taille: taille,
          );
          await capturer(tester, 'lecteur-serveur_${l}_ar');
        });
        testWidgets('salle hors ligne arabe $l', (WidgetTester tester) async {
          await _monter(
            tester,
            miseEnPage: _MiseEnPagePilotable(panne: _coupure),
            salle: true,
            reseau: _Reseau()..horsLigne = true,
            taille: taille,
          );
          await capturer(tester, 'salle-hors-ligne_${l}_ar');
        });
      }
    });
  });
}
