// Une relecture rate : ce qui garde l'ecran, ce qui le remplace, et l'heure de
// la derniere lecture quand la panne dure (pilote, 25/12/2026).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/port_chiffres_academie.dart'
    show ChiffresReserves;
import 'package:rewayah_academy/core/candidature/gestes_candidature.dart'
    show CandidatureHorsPortee, CandidatureIntrouvable;
import 'package:rewayah_academy/core/candidature/port_candidatures_direction.dart'
    as direction;
import 'package:rewayah_academy/core/capacites/permission_insuffisante.dart';
import 'package:rewayah_academy/core/capacites/port_revue_dossiers.dart'
    show CodeErreurRevue, ErreurRevueDossier;
import 'package:rewayah_academy/core/dossier/service_validation.dart'
    as validation;
import 'package:rewayah_academy/core/fraicheur/avis_flottant.dart';
import 'package:rewayah_academy/core/fraicheur/ecran_garde.dart';
import 'package:rewayah_academy/core/fraicheur/lectures_vivantes.dart';
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart'
    show CapaciteManquante;
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/recrutement/port_invitations_enseignant.dart'
    show HorsLigne, NonAutorise;
import 'package:rewayah_academy/core/reseau/etat_sans_donnees.dart'
    show lectureHorsLigne;
import 'package:rewayah_academy/core/theme/app_delais.dart';
import 'package:rewayah_academy/core/widgets/bloc_asynchrone.dart';
import 'package:rewayah_academy/features/com_communaute/port_communaute.dart'
    show PublicationIntrouvable;
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../support/harnais.dart';

PostgrestException _code(String code) =>
    PostgrestException(message: 'x', code: code);

/// Une lecture qui avait reussi, puis qui rate avec [erreur].
Future<AsyncValue<int>> _ratee(Object erreur) async {
  bool rate = false;
  final FutureProvider<int> source = FutureProvider<int>((Ref _) async {
    // ignore: only_throw_errors
    if (rate) throw erreur;
    return 7;
  }, retry: (int _, Object _) => null);
  final FutureProvider<int> suivante = FutureProvider<int>(
    (Ref ref) => ref.watch(source.future),
    retry: (int _, Object _) => null,
  );
  final ProviderContainer c = ProviderContainer();
  addTearDown(c.dispose);
  final ProviderSubscription<AsyncValue<int>> vue = c.listen(
    suivante,
    (_, _) {},
  );
  await c.read(suivante.future);
  rate = true;
  c.invalidate(source);
  await pumpEventQueue();
  expect(vue.read().hasError, isTrue);
  expect(vue.read().hasValue, isTrue);
  return vue.read();
}

void main() {
  test('un refus remplace l ecran, une panne le garde', () async {
    for (final String refus in <String>['42501', '403', 'P0001', 'PGRST202']) {
      expect(
        erreurARemplacer(await _ratee(_code(refus))),
        isTrue,
        reason: refus,
      );
    }
    // Un refus que l'application a traduit, a la place du code du serveur.
    for (final Object refus in <Object>[
      const PermissionInsuffisante('x'),
      const direction.GenreLecteurInconnu(),
      const validation.GenreLecteurInconnu(),
      const CandidatureHorsPortee(),
      const CandidatureIntrouvable(),
      const ErreurRevueDossier(CodeErreurRevue.interdit),
      const ChiffresReserves(),
      const CapaciteManquante(),
      const NonAutorise(),
      const PublicationIntrouvable('x'),
    ]) {
      expect(erreurARemplacer(await _ratee(refus)), isTrue, reason: '$refus');
    }
    for (final Object panne in <Object>[
      TimeoutException('reseau'),
      const HorsLigne(),
      _code('57014'),
      _code('PGRST301'),
      _code('503'),
    ]) {
      expect(erreurARemplacer(await _ratee(panne)), isFalse, reason: '$panne');
    }
    expect(
      erreurARemplacer(
        AsyncError<int>(TimeoutException('reseau'), StackTrace.empty),
      ),
      isTrue,
      reason: 'rien n a encore ete lu',
    );
  });

  testWidgets('un bloc de page garde son contenu en panne, dit l heure apres '
      'trois minutes, et le refus le remplace', (WidgetTester tester) async {
    Object? erreur;
    int lectures = 0;
    final FutureProvider<String> source = FutureProvider<String>((Ref _) async {
      lectures++;
      final Object? e = erreur;
      // ignore: only_throw_errors
      if (e != null) throw e;
      return 'le contenu';
    }, retry: (int _, Object _) => null);
    late WidgetRef lecteur;
    await tester.pumpWidget(
      hote(
        Scaffold(
          body: Consumer(
            builder: (BuildContext _, WidgetRef ref, Widget? _) {
              lecteur = ref;
              return BlocAsynchrone<String>(
                valeur: ref.watch(source),
                squelette: const SizedBox(),
                onReessayer: () => ref.invalidate(source),
                construire: (String v) =>
                    TextField(decoration: InputDecoration(labelText: v)),
              );
            },
          ),
        ),
        avis: true,
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'ce que je tape');
    erreur = TimeoutException('reseau');
    lecteur.invalidate(source);
    await tester.pumpAndSettle();
    expect(find.text('le contenu'), findsOneWidget);
    expect(find.byKey(LectureAncienne.cle), findsNothing);
    final Rect place = tester.getRect(find.byType(TextField));
    // Une relecture ratee par minute : le compte part de la premiere.
    for (int i = 0; i < 3; i++) {
      await tester.pump(const Duration(minutes: 1));
      lecteur.invalidate(source);
      await tester.pump();
    }
    await tester.pump(const Duration(seconds: 1));
    expect(AppDelais.lectureAncienne, const Duration(minutes: 3));
    expect(find.byKey(LectureAncienne.cle), findsOneWidget);
    expect(tester.getRect(find.byType(TextField)), place);
    // Ce que la personne ecrit n'est pas perdu quand la ligne arrive.
    expect(find.text('ce que je tape'), findsOneWidget);
    final int avant = lectures;
    erreur = null;
    await tester.tap(find.text(t.commun.reessayer));
    await tester.pumpAndSettle();
    expect(lectures, avant + 1);
    expect(find.byKey(LectureAncienne.cle), findsNothing);
    expect(find.text('ce que je tape'), findsOneWidget);

    erreur = _code('42501');
    lecteur.invalidate(source);
    await tester.pumpAndSettle();
    expect(find.text('le contenu'), findsNothing);
    expect(find.text(t.commun.reessayer), findsOneWidget);
  });

  group('la ligne « Lu a »', () {
    late Object? erreur;
    late Completer<void>? porte;
    late FutureProvider<int> source;
    late WidgetRef lecteur;

    setUp(() {
      erreur = null;
      porte = null;
      int lectures = 0;
      source = FutureProvider<int>((Ref _) async {
        lectures++;
        await porte?.future;
        final Object? e = erreur;
        // ignore: only_throw_errors
        if (e != null) throw e;
        return lectures;
      }, retry: (int _, Object _) => null);
    });

    // Une page qui mesure ses enfants avant de les poser.
    Future<void> monter(WidgetTester tester) async {
      await tester.pumpWidget(
        hote(
          Scaffold(
            body: Consumer(
              builder: (BuildContext _, WidgetRef ref, Widget? _) {
                lecteur = ref;
                return IntrinsicHeight(
                  child: Row(
                    children: <Widget>[
                      LectureAncienne(
                        valeurs: <AsyncValue<Object?>>[ref.watch(source)],
                        onReessayer: () => ref.invalidate(source),
                        child: const Text('page'),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          avis: true,
        ),
      );
      await tester.pump();
      await tester.pump();
    }

    LigneAncienne ligne(WidgetTester tester) =>
        PorteeAvis.lecturesDe(tester.element(find.text('page')))!.lignes.single;

    Future<void> relire(WidgetTester tester) async {
      final Completer<void> p = porte = Completer<void>();
      lecteur.invalidate(source);
      await tester.pump();
      p.complete();
      await tester.pump();
      await tester.pump();
    }

    testWidgets('dit l heure de la derniere valeur, pas celle de la relecture '
        'qui rate', (WidgetTester tester) async {
      final Completer<void> premiere = porte = Completer<void>();
      await monter(tester);
      premiere.complete();
      await tester.pump();
      await tester.pump();
      final DateTime lue = DateTime.now();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      erreur = TimeoutException('reseau');
      await relire(tester);
      await tester.pump(AppDelais.lectureAncienne);
      await tester.pump();
      expect(ligne(tester).exacte, isTrue);
      expect(ligne(tester).quand.isAfter(lue), isFalse);
      expect(tester.takeException(), isNull);

      // Une valeur nouvelle, elle, change l'heure.
      erreur = null;
      await relire(tester);
      erreur = TimeoutException('reseau');
      await relire(tester);
      await tester.pump(AppDelais.lectureAncienne);
      expect(ligne(tester).quand.isAfter(lue), isTrue);
    });

    testWidgets('hors ligne, la meme valeur redonnee sans erreur ne change pas '
        'l heure', (WidgetTester tester) async {
      Future<void> montrer(AsyncValue<Object?> v) async {
        await tester.pumpWidget(
          hote(
            LectureAncienne(
              valeurs: <AsyncValue<Object?>>[v],
              onReessayer: null,
              child: const Text('page'),
            ),
            avis: true,
          ),
        );
        await tester.pump();
      }

      final AsyncValue<int> ratee = (await tester.runAsync(
        () => _ratee(TimeoutException('reseau')),
      ))!;
      await montrer(const AsyncLoading<int>());
      await montrer(AsyncData<int>(ratee.requireValue));
      final DateTime lue = DateTime.now();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      // ignore: invalid_use_of_internal_member
      await montrer(const AsyncLoading<int>().copyWithPrevious(ratee));
      await montrer(lectureHorsLigne<int>(ratee, horsLigne: true));
      await montrer(ratee);
      await tester.pump(AppDelais.lectureAncienne);
      await tester.pump();
      expect(ligne(tester).exacte, isTrue);
      expect(ligne(tester).quand.isAfter(lue), isFalse);
    });

    // Deux enfants sans aucune seance ont la meme lecture vide : seul le nom de
    // la source les distingue.
    for (final (bool nommee, bool vide) in <(bool, bool)>[
      (true, false),
      (false, false),
      (true, true),
    ]) {
      testWidgets('d un enfant a l autre, deux relectures ratees : jamais '
          'l heure du premier (${nommee ? 'source nommee' : 'sans nom'}'
          '${vide ? ', vide' : ''})', (WidgetTester tester) async {
        bool panne = false;
        final lire = FutureProvider.family<Object?, String>((
          Ref _,
          String e,
        ) async {
          if (panne) throw TimeoutException('reseau');
          return vide ? null : <String>[e];
        }, retry: (int _, Object _) => null);
        String eleve = 'a';
        late StateSetter choisir;
        late WidgetRef lecteur;
        await tester.pumpWidget(
          hote(
            StatefulBuilder(
              builder: (BuildContext _, StateSetter set) {
                choisir = set;
                return Consumer(
                  builder: (BuildContext _, WidgetRef ref, Widget? _) {
                    lecteur = ref;
                    // B a deja ete lu, plus tot.
                    ref.watch(lire('b'));
                    return LectureAncienne(
                      source: nommee ? eleve : null,
                      valeurs: <AsyncValue<Object?>>[ref.watch(lire(eleve))],
                      onReessayer: null,
                      child: const Text('page'),
                    );
                  },
                );
              },
            ),
            avis: true,
          ),
        );
        await tester.pump();
        await tester.pump();
        panne = true;
        lecteur
          ..invalidate(lire('a'))
          ..invalidate(lire('b'));
        await tester.pump(const Duration(milliseconds: 1));
        await tester.pump();
        await tester.pump(AppDelais.lectureAncienne);
        await tester.pump();
        expect(ligne(tester).exacte, isTrue);
        final DateTime lueA = ligne(tester).quand;
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        choisir(() => eleve = 'b');
        await tester.pump();
        await tester.pump(AppDelais.lectureAncienne);
        await tester.pump();
        expect(ligne(tester).exacte, isFalse);
        expect(ligne(tester).quand.isAfter(lueA), isTrue);
      });
    }

    testWidgets('une valeur deja la a l ouverture : « lu avant »', (
      WidgetTester tester,
    ) async {
      final ProviderContainer c = ProviderContainer();
      addTearDown(c.dispose);
      c.listen(source, (_, _) {});
      await c.read(source.future);
      final AsyncValue<int> deja = c.read(source);
      erreur = TimeoutException('reseau');
      c.invalidate(source);
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump();
      final AsyncValue<int> ratee = c.read(source);
      expect(ratee.hasError && ratee.hasValue, isTrue);
      for (final AsyncValue<int> v in <AsyncValue<int>>[deja, ratee]) {
        await tester.pumpWidget(
          hote(
            LectureAncienne(
              valeurs: <AsyncValue<Object?>>[v],
              onReessayer: null,
              child: const Text('page'),
            ),
            avis: true,
          ),
        );
      }
      await tester.pump(AppDelais.lectureAncienne);
      await tester.pump();
      expect(ligne(tester).exacte, isFalse);
      expect(find.text(t.commun.reessayer), findsNothing);
    });

    testWidgets('apres un geste, une relecture ratee se dit tout de suite ; '
        'fermee, elle ne revient qu au geste suivant', (
      WidgetTester tester,
    ) async {
      await monter(tester);
      erreur = TimeoutException('reseau');
      await relire(tester);
      await tester.pumpAndSettle();
      expect(find.byKey(LectureAncienne.cle), findsNothing);

      tirageDePage.signaler();
      await relire(tester);
      await tester.pumpAndSettle();
      expect(find.byKey(LectureAncienne.cle), findsOneWidget);

      await tester.tap(find.byKey(AvisFlottant.cleFermer));
      await tester.pumpAndSettle();
      expect(find.byKey(LectureAncienne.cle), findsNothing);
      await relire(tester);
      await tester.pump(AppDelais.lectureAncienne);
      await tester.pumpAndSettle();
      expect(find.byKey(LectureAncienne.cle), findsNothing);

      tirageDePage.signaler();
      await relire(tester);
      await tester.pumpAndSettle();
      expect(find.byKey(LectureAncienne.cle), findsOneWidget);
    });
  });
}
