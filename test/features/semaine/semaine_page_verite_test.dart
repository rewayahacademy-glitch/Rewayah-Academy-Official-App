// Relecture du 02/01/2027, sur la page montee par le vrai routeur : ce qui
// change au-dela de deux semaines, un echec partiel, l'attente, et les mots
// entiers a 320 px avec les vraies polices.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/port_seances_reportees.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/enseignant/port_absences_periode.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/seance_annulee/motif_annulation.dart';
import 'package:rewayah_academy/core/tc_horloge/fuseaux_interlocuteurs.dart';
import 'package:rewayah_academy/core/tc_horloge/mon_horloge.dart';
import 'package:rewayah_academy/core/tc_horloge/port_interlocuteurs.dart';
import 'package:rewayah_academy/features/semaine/semaine_page.dart';

import '../../capture/outil_capture.dart' show chargerPolicesDuDepot;
import '../../router/support_routeur.dart';
import '../../support/aucun_mot_coupe.dart';
import '../../support/harnais.dart';
import 'jeu_semaine.dart';

const MotifAnnulation _fermee = MotifAnnulation(
  texte: 'Vacances de l’académie.',
);
final Finder _partiel = find.byKey(
  const ValueKey<String>('semaine-echec-partiel'),
);

Future<void> _monter(
  WidgetTester tester, {
  required List<Override> surcharges,
  bool enseignant = false,
  Size taille = const Size(390, 2400),
  double echelle = 1,
  AppLocale langue = AppLocale.fr,
}) async {
  await LocaleSettings.setLocale(langue);
  await monterRouteur(
    tester,
    enseignant ? Routes.enseignantSemaine : Routes.tuteurSemaine,
    source: FausseSourceSession(
      sessionActive(enseignant ? AppRole.teacher : AppRole.guardian),
    ),
    taille: taille,
    echelle: echelle,
    direction: langue == AppLocale.ar ? TextDirection.rtl : TextDirection.ltr,
    surcharges: surcharges,
  );
  await stabiliser(tester);
}

class _HeuresEnPanne implements PortInterlocuteurs {
  int lectures = 0;
  bool enPanne = true;

  @override
  Future<InterlocuteursClasse?> lire(String groupeId) async {
    lectures++;
    if (enPanne) throw Exception('panne');
    return chezEnseignant('Omar', TitreInterlocuteur.sayyid);
  }
}

void main() {
  tearDown(() {
    poserMonHorlogePourTest(null);
    LocaleSettings.setLocaleSync(AppLocale.fr);
  });

  testWidgets('M1, famille : au-dela de deux semaines, le cours annule se '
      'voit avec sa raison, pas les cours ordinaires', (
    WidgetTester tester,
  ) async {
    Seance loin(String id, int jour, StatutSeance statut) => seance(
      id,
      'g-m',
      DateTime.utc(2027, 1, jour, 17),
      eleveId: 'e-m',
      prenom: 'Mariam',
      statut: statut,
      motif: statut.estAnnulee ? _fermee : null,
    );
    await _monter(
      tester,
      surcharges: surchargesFoyer(
        seances: <Seance>[
          ...coursFoyer,
          loin('loin', 27, StatutSeance.annulee),
          loin('normal', 28, StatutSeance.planifiee),
        ],
      ),
    );
    expect(find.text(t.semaine.plusTard), findsOneWidget);
    expect(find.text('Mercredi 27 janvier'), findsOneWidget);
    expect(find.text('Jeudi 28 janvier'), findsNothing);
    final Finder ligne = find.byKey(const ValueKey<String>('semaine-loin:e-m'));
    expect(
      find.descendant(of: ligne, matching: find.text(t.semaine.annulee)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: ligne, matching: find.textContaining('Vacances')),
      findsOneWidget,
    );
  });

  testWidgets('M1, enseignant : la meme suite', (WidgetTester tester) async {
    await _monter(
      tester,
      enseignant: true,
      surcharges: surchargesEnseignante(
        seances: <SeanceEnseignant>[
          ...coursEnseignante,
          cours(
            'loin',
            'adam',
            DateTime.utc(2027, 1, 27, 17),
            statut: StatutSeance.annulee,
            motif: _fermee,
          ),
        ],
      ),
    );
    expect(find.text(t.semaine.plusTard), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('semaine-loin')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('semaine-a9')), findsNothing);
  });

  testWidgets('sans changement au-dela : pas de « Plus tard »', (
    WidgetTester tester,
  ) async {
    await _monter(tester, surcharges: surchargesFoyer());
    expect(find.text(t.semaine.plusTard), findsNothing);
    expect(_partiel, findsNothing);
  });

  testWidgets('M2 : les eleves illisibles se disent, la liste reste', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      enseignant: true,
      surcharges: surchargesEnseignante(elevesEnPanne: Exception('panne')),
    );
    expect(find.text(t.semaine.partielle), findsOneWidget);
    expect(find.text('Adam'), findsWidgets);
  });

  testWidgets('M2 : « Réessayer » relit aussi l heure de l autre', (
    WidgetTester tester,
  ) async {
    final _HeuresEnPanne port = _HeuresEnPanne();
    await _monter(tester, surcharges: surchargesFoyer(heures: port));
    expect(find.text(t.semaine.partielle), findsOneWidget);
    final int avant = port.lectures;
    port.enPanne = false;
    await tester.tap(
      find.descendant(of: _partiel, matching: find.text(t.commun.reessayer)),
    );
    await stabiliser(tester);
    expect(port.lectures, greaterThan(avant));
    expect(_partiel, findsNothing);
    expect(find.textContaining('chez'), findsWidgets);
  });

  testWidgets('M5 : rien ne s affiche avant les reports ni les heures libres', (
    WidgetTester tester,
  ) async {
    final Completer<List<ReportFamille>?> reports =
        Completer<List<ReportFamille>?>();
    await _monter(tester, surcharges: surchargesFoyer(reports: reports.future));
    expect(find.text('Mariam'), findsNothing);
    reports.complete(const <ReportFamille>[]);
    await stabiliser(tester);
    expect(find.text('Mariam'), findsWidgets);

    final Completer<List<Creneau>> libres = Completer<List<Creneau>>();
    await tester.pumpWidget(const SizedBox());
    await _monter(
      tester,
      enseignant: true,
      surcharges: surchargesEnseignante(libres: libres.future),
    );
    expect(find.text('Adam'), findsNothing);
    libres.complete(heuresDeclarees);
    await stabiliser(tester);
    expect(find.text('Adam'), findsWidgets);
  });

  testWidgets('M4 : pendant une absence declaree sur plusieurs jours, aucune '
      'heure libre', (WidgetTester tester) async {
    await _monter(
      tester,
      enseignant: true,
      surcharges: <Override>[
        ...surchargesEnseignante(),
        mesAbsencesPeriodeProvider.overrideWith(
          (_) async => MesAbsencesPeriode(
            aujourdhui: DateTime.utc(2027, 1, 6),
            preavisJours: 0,
            dureeMaxJours: 30,
            anticipationMaxJours: 90,
            ouvertureHeures: 24,
            absences: <AbsencePeriode>[
              AbsencePeriode(
                id: 'p',
                depart: DateTime.utc(2027, 1, 8),
                retour: DateTime.utc(2027, 1, 15),
                retourInitial: DateTime.utc(2027, 1, 15),
                etat: EtatAbsencePeriode.aVenir,
                ecourtee: false,
                seances: 2,
                seancesDeclarees: 2,
                seancesRemplacees: 0,
              ),
            ],
          ),
        ),
      ],
    );
    // Le 6 (avant) et le 15 (le retour) seulement ; ni le 8, ni le 13.
    expect(find.textContaining(RegExp('^Libre')), findsNWidgets(2));
  });

  group('320 px, vraies polices : aucun mot coupe', () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      // Chargees hors du temps simule des essais.
      for (final AppLocale langue in AppLocale.values) {
        await LocaleSettings.setLocale(langue);
      }
      await LocaleSettings.setLocale(AppLocale.fr);
    });
    for (final bool enseignant in <bool>[true, false]) {
      for (final double echelle in <double>[1, 2]) {
        for (final AppLocale langue in AppLocale.values) {
          testWidgets('${enseignant ? 'enseignant' : 'famille'}, '
              'texte x$echelle, ${langue.name}', (WidgetTester tester) async {
            await _monter(
              tester,
              enseignant: enseignant,
              taille: const Size(320, 640),
              echelle: echelle,
              langue: langue,
              surcharges: enseignant
                  ? surchargesEnseignante()
                  : surchargesFoyer(),
            );
            expect(tester.takeException(), isNull);
            expect(
              motsCoupes(
                tester,
                find.byType(SemainePage),
                traitDUnionPermis: true,
              ),
              isEmpty,
            );
          });
        }
      }
    }
  });
}
