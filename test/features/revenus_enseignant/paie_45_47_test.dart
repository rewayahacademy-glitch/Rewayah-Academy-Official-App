// L'ecran de paie de l'enseignant dit, pour chaque seance, le motif ecrit par
// le serveur (`mes_motifs_paie_enseignant`) : present, absent mois paye
// (moitie), absent mois non paye (rien), presence partielle ; la phrase de la
// regle, avec ses seuils lus du serveur ; les classes ou personne n'est venu.
// L'application ne calcule rien : elle affiche ce que le serveur rend.
//
// Captures R3 (`CAPTURE_DIR`, sautees sinon) : francais, arabe et anglais, 390
// et 1440, donnees de demonstration.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/capacite_indisponible.dart';
import 'package:rewayah_academy/core/capacites/port_revenus_enseignant.dart';
import 'package:rewayah_academy/core/capacites/revenus_enseignant_supabase.dart';
import 'package:rewayah_academy/core/finance/format_montant.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/presence/presence_finie.dart';
import 'package:rewayah_academy/core/presence/service_presence.dart'
    show PresenceTemps;
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/tc_groupe/libelles_tc_groupe.dart';
import 'package:rewayah_academy/core/widgets/ligne_cle_valeur.dart';
import 'package:rewayah_academy/core/widgets/ligne_finance.dart';
import 'package:rewayah_academy/core/widgets/pressable.dart';
import 'package:rewayah_academy/features/revenus_enseignant/revenus_enseignant_page.dart';

import '../../capture/outil_capture.dart';
import '../../support/demo/finance_demo.dart';
import '../../support/harnais.dart';

const RegleAbsence _regle = RegleAbsence(
  presenceMinutes: 10,
  classeVideMinutes: 15,
);

RevenusEleveSeance _eleve(
  String id,
  String prenom,
  MotifPaieEleve motif,
  int minutes,
  int part,
) => RevenusEleveSeance(
  eleveId: id,
  prenom: prenom,
  present: motif == MotifPaieEleve.present,
  montant: Montant(part, 'USD'),
  motif: motif,
  minutesConnecte: minutes,
);

/// Une seance de la Classe de la demonstration, avec ses eleves et son motif.
RevenusSeance _seance(
  String id,
  int jour,
  List<RevenusEleveSeance> eleves,
  int montant, {
  MotifPaieSeance motif = MotifPaieSeance.normale,
  int? minutesEnseignant,
}) {
  final RevenusClasse c = DonneesFinanceDemo.revenus().classes.first;
  return RevenusSeance(
    seanceId: id,
    debut: DateTime(2027, 1, jour, 18),
    classeId: c.classeId,
    classe: c.classe,
    type: c.type,
    minutes: 60,
    minutesPayees: 60,
    minutesConnectees: 60,
    montant: Montant(montant, 'USD'),
    eleves: eleves,
    motifPaie: motif,
    minutesEnseignantPreuve: minutesEnseignant,
    minutesPreuveRequises: 15,
  );
}

/// Le mois de demonstration : quatre seances, une par motif de seance.
RevenusEnseignant _mois({RegleAbsence? regle = _regle}) {
  final RevenusEnseignant b = DonneesFinanceDemo.revenus();
  return RevenusEnseignant(
    debut: DateTime(2027, 1),
    fin: DateTime(2027, 1, 31),
    classes: b.classes,
    total: b.total,
    totalEstime: b.totalEstime,
    versement: b.versement,
    regleAbsence: regle,
    seances: <RevenusSeance>[
      _seance('p-1', 4, <RevenusEleveSeance>[
        _eleve('e1', 'Lina', MotifPaieEleve.present, 60, 190),
        _eleve('e2', 'Omar', MotifPaieEleve.absentMoitie, 0, 95),
        _eleve('e3', 'Hana', MotifPaieEleve.absentRien, 0, 0),
        _eleve('e4', 'Salma', MotifPaieEleve.partielleRien, 9, 0),
      ], 285),
      _seance(
        'p-2',
        6,
        <RevenusEleveSeance>[
          _eleve('e2', 'Omar', MotifPaieEleve.absentMoitie, 0, 95),
          _eleve('e4', 'Salma', MotifPaieEleve.partielleMoitie, 9, 95),
        ],
        190,
        motif: MotifPaieSeance.classeAbsenteComptee,
        minutesEnseignant: 60,
      ),
      _seance(
        'p-3',
        8,
        <RevenusEleveSeance>[
          _eleve('e2', 'Omar', MotifPaieEleve.absentMoitie, 0, 0),
        ],
        0,
        motif: MotifPaieSeance.classeAbsenteSansPreuve,
        minutesEnseignant: 10,
      ),
      _seance(
        'p-4',
        11,
        <RevenusEleveSeance>[
          _eleve('e3', 'Hana', MotifPaieEleve.absentRien, 0, 0),
        ],
        0,
        motif: MotifPaieSeance.classeAbsenteAucunEleveAJour,
      ),
    ],
  );
}

class _PortFige implements PortRevenusEnseignant {
  const _PortFige(this.r);

  final RevenusEnseignant r;

  @override
  Future<RevenusEnseignant> moisEnCours() async => r;

  @override
  Future<RevenusEnseignant> duMois(DateTime mois) async => r;

  @override
  Future<List<DateTime>> moisDisponibles() =>
      Future<List<DateTime>>.error(const CapaciteIndisponible('FI-BR-11'));

  @override
  Future<List<LigneReleve>> releve() =>
      Future<List<LigneReleve>>.error(const CapaciteIndisponible('FI-BR-11'));
}

Future<void> _attendre(WidgetTester tester) async {
  for (int i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _monter(
  WidgetTester tester,
  RevenusEnseignant r, {
  Size taille = const Size(390, 4000),
  ThemeMode theme = ThemeMode.light,
}) async {
  fixerVueCapture(tester, taille, 1);
  await tester.pumpWidget(
    hoteCapture(
      RevenusEnseignantPage(onRetour: () {}),
      themeMode: theme,
      surcharges: <Override>[
        sansPersonneConnectee(),
        serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
        portRevenusEnseignantProvider.overrideWithValue(_PortFige(r)),
      ],
    ),
  );
  await tester.pump();
  await _attendre(tester);
}

Future<void> _deplierClasse(WidgetTester tester, String classeId) async {
  final Finder ligne = find.byKey(ValueKey<String>('revenus-classe-$classeId'));
  await tester.scrollUntilVisible(
    ligne,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.tap(
    find.descendant(of: ligne, matching: find.byType(Pressable)).first,
  );
  await _attendre(tester);
}

Finder _ligne(String seance, String eleve) =>
    find.byKey(ValueKey<String>('revenus-eleve-$seance-$eleve'));

void main() {
  setUpAll(chargerPolicesDuDepot);

  group('PAIE-45-47 : le motif de chaque eleve et de chaque seance', () {
    testWidgets('present, absent mois paye, absent mois non paye, presence '
        'partielle : le motif du serveur, avec sa part', (
      WidgetTester tester,
    ) async {
      final RevenusEnseignant r = _mois();
      await _monter(tester, r);
      await _deplierClasse(tester, r.seances.first.classeId);
      final r_ = t.enseignant.revenus;

      // Present : ses minutes, sa part (une ligne d'argent).
      expect(tester.widget(_ligne('p-1', 'e1')), isA<LigneFinance>());
      expect(
        find.descendant(
          of: _ligne('p-1', 'e1'),
          matching: find.text('${t.historique.etat.presence} · 60\u00A0min'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _ligne('p-1', 'e1'),
          matching: find.text(formaterMontant(const Montant(190, 'USD'))),
        ),
        findsOneWidget,
      );
      // Absent, mois paye : la moitie, avec sa part.
      expect(tester.widget(_ligne('p-1', 'e2')), isA<LigneFinance>());
      expect(
        find.descendant(
          of: _ligne('p-1', 'e2'),
          matching: find.text('${t.presence.absente} · ${r_.motifMoitie}'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _ligne('p-1', 'e2'),
          matching: find.text(formaterMontant(const Montant(95, 'USD'))),
        ),
        findsOneWidget,
      );
      // Absent, mois non paye : rien, sans montant.
      expect(tester.widget(_ligne('p-1', 'e3')), isA<LigneCleValeur>());
      expect(
        find.descendant(
          of: _ligne('p-1', 'e3'),
          matching: find.text('${t.presence.absente} · ${r_.motifRien}'),
        ),
        findsOneWidget,
      );
      // Presence partielle : ses minutes, et rien.
      expect(
        find.descendant(
          of: _ligne('p-1', 'e4'),
          matching: find.text(
            '${phrasePresenceFinie(PresenceTemps.partielle, minutesConnectees: 9)}'
            ' · ${r_.motifRien}',
          ),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('une classe ou personne n\'est venu : la phrase du motif de '
        'la seance, jamais « aucun montant » sans cause', (
      WidgetTester tester,
    ) async {
      final RevenusEnseignant r = _mois();
      await _monter(tester, r);
      await _deplierClasse(tester, r.seances.first.classeId);
      final r_ = t.enseignant.revenus;
      expect(
        find.text(
          LibellesGroupe.insecable(r_.seanceClasseComptee(minutes: 60)),
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          LibellesGroupe.insecable(r_.seanceClasseSansPreuve(minutes: 15)),
        ),
        findsOneWidget,
      );
      expect(find.text(r_.seanceClasseAucunEleve), findsOneWidget);
      // Les seances sans montant n'affichent pas la phrase generique.
      expect(find.text(r_.aucunMontant), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('la regle en une phrase avec le seuil du serveur, et deux '
        'etapes de plus dans « Comment c\'est calcule »', (
      WidgetTester tester,
    ) async {
      final RevenusEnseignant r = _mois(
        regle: const RegleAbsence(presenceMinutes: 12, classeVideMinutes: 20),
      );
      await _monter(tester, r);
      final r_ = t.enseignant.revenus;
      expect(
        find.text(LibellesGroupe.insecable(r_.regleUnePhrase(minutes: 12))),
        findsOneWidget,
        reason: 'le seuil vient du serveur, jamais d\'un nombre de l\'ecran',
      );
      await tester.scrollUntilVisible(
        find.byKey(RevenusEnseignantPage.calculKey),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(RevenusEnseignantPage.calculKey));
      await _attendre(tester);
      expect(find.text(t.commun.paieEnseignant.absent), findsOneWidget);
      expect(find.text(r_.partielleCourte), findsOneWidget);
      expect(
        find.text(
          LibellesGroupe.insecable(r_.partielleCourteDetail(minutes: 12)),
        ),
        findsOneWidget,
      );
      expect(find.text(r_.classeVide), findsOneWidget);
      expect(
        find.text(LibellesGroupe.insecable(r_.classeVideDetail(minutes: 20))),
        findsOneWidget,
      );
      expect(find.text(r_.absentAvant), findsNothing);
    });

    testWidgets('un mois paye avec l\'ancienne regle : aucune phrase nouvelle, '
        'l\'ancienne regle dite telle quelle', (WidgetTester tester) async {
      final RevenusEnseignant r = _mois(regle: null);
      await _monter(tester, r);
      final r_ = t.enseignant.revenus;
      expect(
        find.byKey(const ValueKey<String>('revenus-regle-une-phrase')),
        findsNothing,
      );
      await tester.scrollUntilVisible(
        find.byKey(RevenusEnseignantPage.calculKey),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(RevenusEnseignantPage.calculKey));
      await _attendre(tester);
      expect(find.text(r_.absentAvant), findsOneWidget);
      expect(find.text(r_.classeVide), findsNothing);
    });
  });

  group('PAIE-45-47 : la lecture du serveur', () {
    Map<String, Object?> base() => <String, Object?>{
      'debut': '2027-01-01',
      'fin': '2027-01-31',
      'devise': 'USD',
      'regle': <String, Object?>{'parElevePresent': true},
      'classes': <Object?>[],
      'total': <String, Object?>{
        'minutesAssurees': 0,
        'capacite': 0,
        'tauxHoraireMoyen': <String, Object?>{'mineur': 0, 'devise': 'USD'},
      },
      'totalEstime': <String, Object?>{'mineur': 285, 'devise': 'USD'},
      'seances': <Object?>[
        <String, Object?>{
          'seanceId': 's1',
          'debut': '2027-01-04T17:00:00+00:00',
          'classeId': 'c1',
          'classe': 'An-Nour',
          'type': 'enfants',
          'enRemplacement': false,
          'minutes': 60,
          'attente': null,
          'montant': <String, Object?>{'mineur': 285, 'devise': 'USD'},
          'eleves': <Object?>[
            <String, Object?>{
              'eleveId': 'e1',
              'prenom': 'Lina',
              'present': true,
              'presence': 'presente',
              'montant': <String, Object?>{'mineur': 285, 'devise': 'USD'},
            },
            <String, Object?>{
              'eleveId': 'e2',
              'prenom': 'Omar',
              'present': false,
              'presence': 'absente',
              'montant': <String, Object?>{'mineur': 0, 'devise': 'USD'},
            },
          ],
        },
      ],
    };

    Map<String, dynamic> motifs() => <String, dynamic>{
      'regle': <String, dynamic>{
        'presenceMinutes': 10,
        'absentMoisPayePourMille': 500,
        'absentMoisNonPayePourMille': 0,
        'classeVideMinutes': 15,
      },
      'seances': <Object?>[
        <String, dynamic>{
          'seanceId': 's1',
          'motif': 'normale',
          'enseignantMinutes': null,
          'eleves': <Object?>[
            <String, dynamic>{
              'eleveId': 'e1',
              'motif': 'present',
              'minutes': 60,
              'poidsPourMille': 1000,
              'part': <String, dynamic>{'mineur': 190, 'devise': 'USD'},
            },
            <String, dynamic>{
              'eleveId': 'e2',
              'motif': 'absent_moitie',
              'minutes': 0,
              'poidsPourMille': 500,
              'part': <String, dynamic>{'mineur': 95, 'devise': 'USD'},
            },
          ],
        },
      ],
    };

    test('le motif et la part de chaque eleve viennent des motifs ecrits par '
        'le serveur', () {
      final RevenusEnseignant r = RevenusEnseignantSupabase.decoderRevenus(
        base(),
        const <String, Map<String, dynamic>>{},
        motifs(),
      );
      expect(r.regleAbsence?.presenceMinutes, 10);
      expect(r.regleAbsence?.classeVideMinutes, 15);
      final RevenusSeance s = r.seances.single;
      expect(s.motifPaie, MotifPaieSeance.normale);
      expect(s.minutesPreuveRequises, 15);
      final RevenusEleveSeance e1 = s.eleves.first;
      final RevenusEleveSeance e2 = s.eleves.last;
      expect(e1.motif, MotifPaieEleve.present);
      expect(e1.minutesConnecte, 60);
      expect(e1.montant, const Montant(190, 'USD'));
      expect(e2.motif, MotifPaieEleve.absentMoitie);
      expect(e2.montant, const Montant(95, 'USD'));
      // La somme des parts est celle de la seance : le serveur l'a ecrit.
      expect(e1.montant!.mineur + e2.montant!.mineur, s.montant!.mineur);
    });

    test('sans lecture des motifs (migration absente) : la lecture d\'avant, '
        'sans motif ni regle', () {
      final RevenusEnseignant r = RevenusEnseignantSupabase.decoderRevenus(
        base(),
      );
      expect(r.regleAbsence, isNull);
      expect(r.seances.single.motifPaie, isNull);
      expect(r.seances.single.eleves.first.motif, isNull);
      expect(r.seances.single.eleves.first.montant, const Montant(285, 'USD'));
    });

    test('une valeur inconnue du serveur n\'invente aucun motif', () {
      expect(MotifPaieEleve.depuisJson('autre'), isNull);
      expect(MotifPaieSeance.depuisJson(null), isNull);
    });
  });

  group('Captures PAIE-45-47', skip: sautSansCapture, () {
    setUp(masquerRubanDebug);

    for (final AppLocale langue in <AppLocale>[
      AppLocale.fr,
      AppLocale.ar,
      AppLocale.en,
    ]) {
      for (final (Size taille, ThemeMode theme, String suffixe) cas
          in <(Size, ThemeMode, String)>[
            (const Size(390, 844), ThemeMode.light, 'clair'),
            (const Size(1440, 900), ThemeMode.dark, 'sombre'),
          ]) {
        // « seances » : le detail de la Classe, un motif par eleve ; « regle » :
        // le haut de la page, la phrase de la regle et « Comment c'est
        // calcule » deplie.
        for (final bool regle in <bool>[false, true]) {
          final String nom =
              'paie_45_47_${regle ? 'regle' : 'seances'}_${langue.languageCode}_'
              '${cas.$1.width.toInt()}x${cas.$1.height.toInt()}_${cas.$3}';
          testWidgets(nom, (WidgetTester tester) async {
            await tester.runAsync(() => LocaleSettings.setLocale(langue));
            addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
            final RevenusEnseignant r = _mois();
            await _monter(tester, r, taille: cas.$1, theme: cas.$2);
            if (regle) {
              await tester.scrollUntilVisible(
                find.byKey(RevenusEnseignantPage.calculKey),
                200,
                scrollable: find.byType(Scrollable).first,
              );
              await tester.tap(find.byKey(RevenusEnseignantPage.calculKey));
              await _attendre(tester);
              final BuildContext phrase = tester.element(
                find.byKey(const ValueKey<String>('revenus-regle-une-phrase')),
              );
              await tester.runAsync(
                () => Scrollable.ensureVisible(phrase, alignment: 0.2),
              );
            } else {
              await _deplierClasse(tester, r.seances.first.classeId);
              final BuildContext classe = tester.element(
                find.byKey(
                  ValueKey<String>(
                    'revenus-classe-${r.seances.first.classeId}',
                  ),
                ),
              );
              await tester.runAsync(
                () => Scrollable.ensureVisible(classe, alignment: 0),
              );
            }
            await _attendre(tester);
            expect(tester.takeException(), isNull);
            debugPrint('PNG ${await capturerVue(tester, nom)}');
          });
        }
      }
    }
  });
}
