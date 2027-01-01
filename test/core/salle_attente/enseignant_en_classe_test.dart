// « Votre enseignant est en classe. » : la phrase selon l'etat servi, la
// cadence de relecture, et jamais une ancienne reponse.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/capacite_indisponible.dart';
import 'package:rewayah_academy/core/communications/visibilite_onglet.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/salle_attente/ligne_enseignant_en_classe.dart';
import 'package:rewayah_academy/core/salle_attente/port_salle_attente.dart';

import '../../support/harnais.dart';

EtatAttenteSalle _etat({
  SituationAttente situation = SituationAttente.attenteTitulaire,
  bool? present = false,
  bool venu = false,
  bool remplacant = false,
  bool absent = false,
}) => EtatAttenteSalle(
  situation: situation,
  enseignantPresent: present,
  enseignantVenu: venu,
  parRemplacant: remplacant,
  enseignantAbsent: absent,
);

class _Port implements PortSalleAttente {
  EtatAttenteSalle etat = _etat();
  Object? erreur;
  int lectures = 0;

  @override
  Future<EtatAttenteSalle> lire(String seanceId) async {
    lectures++;
    final Object? e = erreur;
    return e == null ? etat : Future<EtatAttenteSalle>.error(e);
  }
}

class _Vue implements PortVisibilite {
  final StreamController<bool> flux = StreamController<bool>.broadcast();

  @override
  bool visible = true;

  @override
  Stream<bool> changements() => flux.stream;

  void change({required bool vue}) {
    visible = vue;
    flux.add(vue);
  }
}

void main() {
  group('la phrase', () {
    String? dit(
      EtatAttenteSalle? e, {
      bool tutoie = false,
      bool entree = true,
    }) => phraseEnseignantEnClasse(e, tutoie: tutoie, entreePossible: entree);
    final p = t.classe.enseignantEnClasse;

    test('present : dit meme avant l entree possible, l enfant tutoye', () {
      expect(dit(_etat(present: true, venu: true), entree: false), p.present);
      expect(
        dit(_etat(present: true, venu: true), tutoie: true),
        p.presentTutoie,
      );
    });

    test('il arrive pendant la recherche d un remplacant : il est la', () {
      expect(
        dit(
          _etat(
            present: true,
            venu: true,
            situation: SituationAttente.remplacantCherche,
          ),
        ),
        p.present,
      );
    });

    test('absence declaree, personne ne cherche : absent, nouvelle date', () {
      expect(
        dit(_etat(absent: true)),
        "L'enseignant est absent pour cette séance. "
        "L'académie fixera une nouvelle date.",
      );
      expect(dit(_etat(absent: true), entree: false), isNull);
      expect(dit(_etat(absent: true, present: true)), p.present);
    });

    test('absent : rien tant que l eleve ne peut pas entrer, puis dit', () {
      expect(dit(_etat(), entree: false), isNull);
      expect(dit(_etat()), p.pasEncore);
      expect(dit(_etat(), tutoie: true), p.pasEncoreTutoie);
    });

    test('venu puis sorti : jamais « pas encore »', () {
      expect(dit(_etat(venu: true)), p.sorti);
      expect(
        dit(_etat(venu: true, situation: SituationAttente.remplacantCherche)),
        p.remplacantCherche,
      );
    });

    test('remplacant : cherche, arrive, present', () {
      expect(
        dit(_etat(situation: SituationAttente.remplacantCherche)),
        t.h18.notifications.titulaireEnRetardFoyer,
      );
      expect(
        dit(
          _etat(situation: SituationAttente.remplacantArrive, remplacant: true),
        ),
        t.h18.notifications.remplacantArriveFoyer,
      );
      expect(
        dit(
          _etat(
            situation: SituationAttente.remplacantArrive,
            present: true,
            venu: true,
            remplacant: true,
          ),
        ),
        p.remplacant,
      );
    });

    test('pas lu, serveur plus ancien, seance qui n aura pas lieu : rien', () {
      expect(dit(null), isNull);
      expect(dit(_etat(present: null)), isNull);
      for (final SituationAttente s in <SituationAttente>[
        SituationAttente.annulee,
        SituationAttente.reportee,
        SituationAttente.terminee,
      ]) {
        expect(dit(_etat(situation: s)), isNull);
      }
    });

    test('la reponse du serveur se lit, les champs absents aussi', () {
      final EtatAttenteSalle e = EtatAttenteSalle.depuisJson(
        const <String, dynamic>{
          'etat': 'attente_titulaire',
          'enseignant_present': true,
          'enseignant_venu': true,
          'par_remplacant': false,
        },
      );
      expect(e.enseignantPresent, isTrue);
      expect(e.enseignantVenu, isTrue);
      expect(
        EtatAttenteSalle.depuisJson(const <String, dynamic>{
          'etat': 'attente_titulaire',
        }).enseignantPresent,
        isNull,
      );
    });
  });

  group('la ligne se tient a jour seule', () {
    late _Port port;
    late _Vue vue;
    late StreamController<bool> reseau;

    setUp(() {
      port = _Port();
      vue = _Vue();
      reseau = StreamController<bool>.broadcast();
    });
    tearDown(() async {
      await vue.flux.close();
      await reseau.close();
    });

    Future<void> monter(WidgetTester tester, {String? seance = 's1'}) async {
      await tester.pumpWidget(
        hote(
          Scaffold(
            body: LigneEnseignantEnClasse(
              seanceId: seance,
              entreePossible: true,
            ),
          ),
          surcharges: <Override>[
            portSalleAttenteProvider.overrideWithValue(port),
            portVisibiliteProvider.overrideWithValue(vue),
            horsLigneProvider.overrideWith((Ref _) => reseau.stream),
          ],
        ),
      );
      await tester.pump();
      await tester.pump();
    }

    final Finder phrase = find.byKey(LigneEnseignantEnClasse.phraseKey);
    final p = t.classe.enseignantEnClasse;

    testWidgets('il entre : la phrase change sans geste en une cadence', (
      WidgetTester tester,
    ) async {
      await monter(tester);
      expect(find.text(p.pasEncore), findsOneWidget);
      port.etat = _etat(present: true, venu: true);
      await tester.pump(cadenceEnseignantEnClasse);
      await tester.pump();
      expect(find.text(p.present), findsOneWidget);
    });

    testWidgets('echec ou hors ligne : la phrase s efface, puis revient', (
      WidgetTester tester,
    ) async {
      port.etat = _etat(present: true, venu: true);
      await monter(tester);
      expect(phrase, findsOneWidget);
      port.erreur = StateError('coupure');
      await tester.pump(cadenceEnseignantEnClasse);
      await tester.pump();
      expect(phrase, findsNothing);
      port.erreur = null;
      await tester.pump(cadenceEnseignantEnClasse);
      await tester.pump();
      expect(phrase, findsOneWidget);

      reseau.add(true);
      await tester.pump();
      await tester.pump();
      expect(phrase, findsNothing);
      final int avant = port.lectures;
      await tester.pump(cadenceEnseignantEnClasse * 3);
      expect(port.lectures, avant);
      reseau.add(false);
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(phrase, findsOneWidget);
    });

    testWidgets('page cachee : rien n est demande ; au retour, tout de suite', (
      WidgetTester tester,
    ) async {
      await monter(tester);
      vue.change(vue: false);
      await tester.pump();
      final int avant = port.lectures;
      await tester.pump(cadenceEnseignantEnClasse * 5);
      expect(port.lectures, avant);
      port.etat = _etat(present: true, venu: true);
      vue.change(vue: true);
      await tester.pump();
      await tester.pump();
      expect(find.text(p.present), findsOneWidget);
    });

    // L'eleve est entre dans la salle : son accueil reste monte dessous.
    testWidgets('un autre ecran par-dessus : rien n est demande ; au retour, '
        'tout de suite', (WidgetTester tester) async {
      await monter(tester);
      final NavigatorState pile = tester.state(find.byType(Navigator).first);
      unawaited(
        pile.push(
          MaterialPageRoute<void>(
            builder: (BuildContext _) => const Scaffold(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final int avant = port.lectures;
      // L'onglet cache puis revu, toujours couvert : rien non plus.
      vue
        ..change(vue: false)
        ..change(vue: true);
      await tester.pump(cadenceEnseignantEnClasse * 5);
      expect(port.lectures, avant);
      port.etat = _etat(present: true, venu: true);
      pile.pop();
      await tester.pumpAndSettle();
      expect(find.text(p.present), findsOneWidget);
    });

    testWidgets('trois lectures par minute et par ecran, pas plus', (
      WidgetTester tester,
    ) async {
      await monter(tester);
      final int avant = port.lectures;
      for (int i = 0; i < 60; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      expect(port.lectures - avant, 3);
    });

    testWidgets('sans seance, ou sans source : rien, et plus de question', (
      WidgetTester tester,
    ) async {
      await monter(tester, seance: null);
      expect(phrase, findsNothing);
      expect(port.lectures, 0);
      port.erreur = const CapaciteIndisponible('test');
      await monter(tester);
      expect(phrase, findsNothing);
      await tester.pump(cadenceEnseignantEnClasse * 3);
      expect(port.lectures, 1);
    });
  });
}
