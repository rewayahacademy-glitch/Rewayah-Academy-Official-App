// Les vrais ecrans, un livre et le Coran, au telephone et sur une tablette : des
// suites de gestes tirees au hasard pendant qu'on lit aussi ailleurs, et que le
// reseau tarde ou manque. Chaque fois que le compte recoit une page, on regarde ce
// que l'ecran a montre : personne ne l'a tournee, ou elle efface une page qu'on
// n'a pas vue, c'est une faute.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope, Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/livres_classe/livre_lu.dart'
    show LieuLivre;
import 'package:rewayah_academy/core/livres_classe/place_livre.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart'
    show StockagePreferencesMemoire;
import 'package:rewayah_academy/core/tc_bibliotheque/carnet_lecture.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/ma_lecture.dart';
import 'package:rewayah_academy/core/tc_coran/corpus_service_coran.dart';
import 'package:rewayah_academy/core/tc_coran/etat_lecture_coran.dart';
import 'package:rewayah_academy/core/tc_coran/layout_lignes_indisponible.dart';
import 'package:rewayah_academy/core/tc_coran/port_corpus_coran.dart'
    show VersetCorpus;
import 'package:rewayah_academy/features/livres_classe/acces_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/feuille_a_dire.dart';
import 'package:rewayah_academy/features/livres_classe/lecteur_livre_page.dart';
import 'package:rewayah_academy/features/livres_classe/page_livre_classe.dart';
import 'package:rewayah_academy/features/tc_mushaf/mushaf_page.dart';

import '../../capture/outil_capture.dart' show fixerVueCapture, hoteCapture;
import '../../support/faux_ma_lecture.dart';
import '../../support/livres_du_site.dart';
import '../../teaching_core/c/faux/faux_corpus_coran.dart';
import '../../teaching_core/c/goldens/corpus_reference.dart';

final CorpusReference _corpus = CorpusReference.charger();

/// Les pages du Coran que l'essai connait.
const int _derniere = 6;

typedef _Lecteur = ({
  String nom,
  String ressource,
  Widget ecran,
  PlaceLecture Function(int page) place,
  int? Function(PlaceLecture? place) numero,
  Set<int> Function(WidgetTester tester) montrees,
});

final List<_Lecteur> _lecteurs = <_Lecteur>[
  (
    nom: 'un livre',
    ressource: LivreClasse.priere.ressourceId,
    ecran: LecteurLivrePage(livre: LivreClasse.priere, onRetour: () {}),
    place: (int page) {
      final VoletLivre volet = const ReglageLivre()
          .plan(LivreClasse.priere)
          .voletDe(page);
      return PlaceLecture(
        ressource: LivreClasse.priere.ressourceId,
        le: DateTime.now().toUtc(),
        endroit: PlaceLivre(
          partie: volet.partie,
          pages: PlaceLivre.pagesDe(LivreClasse.priere, volet),
          page: page,
          lieu: const LieuLivre(1),
        ).garde,
      );
    },
    numero: (PlaceLecture? p) => PlaceLivre.depuis(p?.endroit)?.page,
    montrees: (WidgetTester tester) => <int>{
      for (final PageLivreClasse p in tester.widgetList<PageLivreClasse>(
        find.byType(PageLivreClasse).hitTestable(),
      ))
        p.numero,
    },
  ),
  (
    nom: 'le Coran',
    ressource: ressourceCoran,
    ecran: const MushafPage(),
    place: (int page) {
      final VersetCorpus premier = _corpus.page(page).versets.first;
      return PlaceLecture(
        ressource: ressourceCoran,
        le: DateTime.now().toUtc(),
        sourate: premier.sourate,
        verset: premier.numero,
        page: page,
        zoom: 1,
      );
    },
    numero: (PlaceLecture? p) => p?.page,
    montrees: (WidgetTester tester) => <int>{
      ProviderScope.containerOf(tester.element(find.byType(MushafPage)))
          .read(lectureCoranProvider)
          .page,
    },
  ),
];

/// Une suite de gestes, sur un seul ecran ; l'autre appareil n'est qu'un compte
/// qui avance.
class _Suite {
  _Suite(this.tester, this.lecteur, this.taille, int graine)
    : hasard = math.Random(graine),
      gestes = <String>['graine $graine, ${lecteur.nom}, $taille'];

  final WidgetTester tester;
  final _Lecteur lecteur;
  final Size taille;
  final math.Random hasard;
  final List<String> gestes;
  final FauxMaLecture compte = FauxMaLecture();
  final ValueNotifier<bool> ouvert = ValueNotifier<bool>(false);
  final ValueNotifier<bool> derriere = ValueNotifier<bool>(false);

  /// La page lue ailleurs que l'ecran n'a encore ni montree ni proposee.
  int? pasVue;

  /// Les pages tournees ici, que le compte n'a pas encore recues ; la meme autant
  /// de fois qu'on y est revenu.
  final List<int> tournees = <int>[];
  int recus = 0, ecrites = 0;

  bool get visible => ouvert.value && !derriere.value;

  Future<void> laisser(Duration temps) async {
    // Une page proposee ne reste a l'ecran que quelques secondes.
    for (Duration t = Duration.zero; t < temps; t += _pas) {
      await tester.pump(_pas);
      regarder();
    }
  }

  static const Duration _pas = Duration(milliseconds: 250);

  /// Ce que l'ecran montre, puis ce que le compte a recu.
  void regarder() {
    final int? autre = pasVue;
    if (autre != null &&
        visible &&
        (lecteur.montrees(tester).contains(autre) ||
            find
                .text(t.salle.coranEleve.revenirPage(page: autre))
                .hitTestable()
                .evaluate()
                .isNotEmpty)) {
      pasVue = null;
      gestes.add('   voit $autre');
    }
    for (final EchangeLecture e in compte.envois.skip(recus).toList()) {
      recus++;
      final int page = lecteur.numero(e.places.single)!;
      ecrites++;
      gestes.add('   le compte recoit $page');
      expect(
        tournees,
        contains(page),
        reason: 'personne ne l a tournee\n${gestes.join('\n')}',
      );
      tournees.remove(page);
      expect(
        pasVue,
        isNull,
        reason: '$page efface une page pas vue\n${gestes.join('\n')}',
      );
    }
  }

  Future<void> lancer() async {
    fixerVueCapture(tester, taille, 1);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      hoteCapture(
        ListenableBuilder(
          listenable: Listenable.merge(<Listenable>[ouvert, derriere]),
          builder: (BuildContext _, Widget? _) => Offstage(
            offstage: derriere.value,
            child: TickerMode(
              enabled: !derriere.value,
              child: ouvert.value ? lecteur.ecran : const SizedBox.shrink(),
            ),
          ),
        ),
        surcharges: <Override>[
          ...lecteurConnecte(
            compte: compte,
            appareil: StockagePreferencesMemoire(),
          ),
          feuilleEnseignantPermiseProvider.overrideWithValue(false),
          accesLivreClasseProvider.overrideWith(
            (Ref _, LivreClasse _) async => true,
          ),
          portCorpusCoranProvider.overrideWithValue(FauxCorpusCoran(_corpus)),
          portLayoutMushafProvider.overrideWithValue(
            const LayoutLignesIndisponible(),
          ),
        ],
      ),
    );
    ProviderScope.containerOf(tester.element(find.byType(Navigator).first))
        .listen(carnetLectureProvider, (_, _) {});
    await laisser(const Duration(seconds: 1));
  }

  Future<void> tourner({required bool enAvant}) async {
    final Finder fleche = find
        .bySemanticsLabel(
          enAvant ? t.eleve.coran.pageSuivante : t.eleve.coran.pagePrecedente,
        )
        .hitTestable();
    if (fleche.evaluate().isEmpty) return;
    final Set<int> avant = lecteur.montrees(tester);
    if (enAvant && avant.any((int p) => p >= _derniere)) return;
    await tester.tap(fleche.first);
    await laisser(const Duration(milliseconds: 750));
    final Set<int> apres = lecteur.montrees(tester);
    gestes.add('tourne : $avant, $apres');
    tournees.addAll(apres.difference(avant));
  }

  /// La personne lit ailleurs. La page ou elle en etait deja, on la connait.
  void ailleurs() {
    final int page = 1 + hasard.nextInt(_derniere);
    if (page != lecteur.numero(compte.moi.places[lecteur.ressource])) {
      pasVue = page;
    }
    compte.moi = compte.moi.avec(
      places: placesDe(<PlaceLecture>[lecteur.place(page)]),
    );
    tournees.clear();
    gestes.add('ailleurs, lit $page');
    // C'est peut-etre la page qu'elle a deja sous les yeux.
    regarder();
  }

  Future<void> jouer() async {
    await lancer();
    Completer<void>? attente;
    for (int i = 0; i < 24; i++) {
      switch (hasard.nextInt(13)) {
        case 0 || 1 when !ouvert.value:
          gestes.add('ouvre');
          ouvert.value = true;
          await laisser(const Duration(seconds: 3));
        case 2 when visible:
          gestes.add('ferme');
          ouvert.value = false;
          await laisser(const Duration(milliseconds: 500));
        case 3 || 4 || 5 || 6 when visible:
          await tourner(enAvant: hasard.nextInt(3) > 0);
        case 7:
          // Ce qu'elle vient de tourner ici part d'abord : elle ne lit pas des
          // deux mains.
          await laisser(const Duration(seconds: 9));
          if (attente == null) ailleurs();
        case 8 when ouvert.value:
          gestes.add(derriere.value ? 'revient' : 'change d onglet');
          derriere.value = !derriere.value;
          await laisser(const Duration(seconds: 1));
        case 9 when visible && attente == null:
          gestes.add('passe derriere, et revient');
          tester.binding
            ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
            ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
            ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
            ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
          await laisser(const Duration(seconds: 1));
        case 10:
          gestes.add(attente == null ? 'le compte tarde' : 'il repond');
          if (attente == null) {
            compte.attente = attente = Completer<void>();
          } else {
            compte.attente = null;
            attente.complete();
            attente = null;
          }
          // Le temps que l'ecran y aille, et qu'on le voie.
          await laisser(const Duration(seconds: 1));
        case 11:
          compte.panne = !compte.panne;
          gestes.add(compte.panne ? 'plus de reseau' : 'le reseau revient');
        default:
          await laisser(Duration(seconds: 1 + hasard.nextInt(9)));
      }
      expect(tester.takeException(), isNull, reason: gestes.join('\n'));
    }
    compte
      ..attente = null
      ..panne = false;
    attente?.complete();
    await laisser(const Duration(seconds: 9));
    ouvert.value = derriere.value = false;
    await laisser(const Duration(seconds: 9));
    // Elle rouvre, et tourne une page : tout ce qui restait a voir l'a ete, et
    // rien ne reste retenu.
    gestes.add('rouvre');
    ouvert.value = true;
    await laisser(const Duration(seconds: 3));
    final int avant = ecrites;
    for (int i = 0; i < 6 && ecrites == avant; i++) {
      await tourner(enAvant: i.isOdd);
      await laisser(const Duration(seconds: 9));
    }
    expect(ecrites, greaterThan(avant), reason: gestes.join('\n'));
    ouvert.value = false;
    await laisser(const Duration(seconds: 9));
    await tester.pumpWidget(const SizedBox.shrink());
    ouvert.dispose();
    derriere.dispose();
  }
}

void main() {
  servirLeTexteDuCoran();

  for (final _Lecteur lecteur in _lecteurs) {
    for (final Size taille in const <Size>[Size(390, 844), Size(1366, 1024)]) {
      testWidgets('${lecteur.nom}, ${taille.width.toInt()}', (
        WidgetTester tester,
      ) async {
        int ecrites = 0;
        for (int graine = 0; graine < 12; graine++) {
          final _Suite suite = _Suite(tester, lecteur, taille, graine);
          await suite.jouer();
          ecrites += suite.ecrites;
        }
        expect(ecrites, greaterThan(5));
      });
    }
  }
}
