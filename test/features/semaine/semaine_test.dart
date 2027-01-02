// « La semaine » : l'heure de chacun, le jour qui change, les heures libres,
// une seule chose par cours, et les etats de la page.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/admin/port_seances_reportees.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/tc_horloge/fuseaux_interlocuteurs.dart';
import 'package:rewayah_academy/core/tc_horloge/mon_horloge.dart';
import 'package:rewayah_academy/features/semaine/lignes_semaine.dart';
import 'package:rewayah_academy/features/semaine/modele_semaine.dart';
import 'package:rewayah_academy/features/semaine/semaine_donnees.dart';
import 'package:rewayah_academy/features/semaine/semaine_page.dart';

import '../../router/support_routeur.dart';
import '../../support/harnais.dart';
import 'jeu_semaine.dart';

/// Les espaces insecables se lisent comme des espaces.
String lu(String? s) => (s ?? '').replaceAll('\u00A0', ' ');

Finder texte(String attendu) =>
    find.byWidgetPredicate((Widget w) => w is Text && lu(w.data) == attendu);

void main() {
  tearDown(() {
    poserMonHorlogePourTest(null);
    LocaleSettings.setLocaleSync(AppLocale.fr);
  });

  group('l heure de l autre', () {
    setUp(() => poserMonHorlogePourTest(horloge(mecque)));

    test('sa ville, jamais le nom technique de son fuseau', () {
      final DateTime d = DateTime.utc(2027, 1, 6, 17);
      expect(lu(heureAilleurs(d, paris)), '18 h à Paris');
      expect(lu(heureAilleurs(d, londres)), '17 h à Londres');
      expect(lu(heureAilleurs(d, paris, prenom: 'Omar')), '18 h chez Omar');
      expect(lu(dansLaVille('Africa/Cairo')), 'au Caire');
      expect(lu(dansLaVille('Asia/Riyadh')), 'à La Mecque');
    });

    test('rien quand c est la meme heure', () {
      expect(heureAilleurs(DateTime.utc(2027, 1, 6, 17), mecque), isNull);
    });

    test('le jour quand il change', () {
      expect(
        lu(heureAilleurs(DateTime.utc(2027, 1, 9, 22, 30), paris)),
        'Samedi, 23 h 30 à Paris',
      );
    });

    test('rien quand l heure n est pas sure', () {
      final FuseauVu f = FuseauVu(
        fuseau: 'Europe/Paris',
        decalage: const Duration(hours: 1),
        prochainChangement: DateTime.utc(2027, 1, 7),
      );
      expect(heureAilleurs(DateTime.utc(2027, 1, 9, 22), f), isNull);
    });
  });

  group('les heures libres', () {
    setUp(() => poserMonHorlogePourTest(horloge(mecque)));
    String phrase(List<Intervalle> occupes, {DateTime? a}) => lu(
      phraseLibre(
        heuresLibres(
          creneaux: heuresDeclarees,
          fuseau: mecque,
          occupes: occupes,
          maintenant: a ?? maintenantSemaine,
        ).where((Intervalle i) => i.debut.day == 6).toList(),
      ),
    );
    DateTime h(int heure, [int minute = 0]) =>
        DateTime.utc(2027, 1, 6, heure, minute);

    test('declarees moins les cours ; une pause entre deux cours n en est '
        'pas une', () {
      expect(phrase(const <Intervalle>[]), 'Libre de 20 h à 23 h');
      expect(
        phrase(<Intervalle>[
          (debut: h(17), fin: h(17, 45)),
          (debut: h(18), fin: h(19, 15)),
        ]),
        'Libre de 22 h 15 à 23 h',
      );
      expect(
        phrase(<Intervalle>[(debut: h(17, 45), fin: h(18, 30))]),
        'Libre de 20 h à 20 h 45 et de 21 h 30 à 23 h',
      );
    });

    test('ce qui est passe ne reste pas libre', () {
      expect(
        phrase(const <Intervalle>[], a: h(18, 7)),
        'Libre de 21 h 15 à 23 h',
      );
    });

    test('une case d un autre fuseau n est pas montree a une heure fausse', () {
      expect(
        heuresLibres(
          creneaux: const <Creneau>[
            Creneau(jour: 3, heure: 20, fuseau: 'Europe/Paris'),
          ],
          fuseau: mecque,
          occupes: const <Intervalle>[],
          maintenant: maintenantSemaine,
        ),
        isEmpty,
      );
    });
  });

  group('la famille', () {
    setUp(() => poserMonHorlogePourTest(horloge(paris)));
    final Map<String, InterlocuteursClasse> lus =
        <String, InterlocuteursClasse>{
          'g': chezEnseignant('Omar', TitreInterlocuteur.sayyid),
        };
    LigneSemaine ligne(
      Seance s, {
      Set<AbsenceDuCours> absences = const <AbsenceDuCours>{},
      List<ReportFamille> reports = const <ReportFamille>[],
      bool pourSoi = false,
    }) => lignesFamille(
      <Seance>[s],
      maintenant: maintenantSemaine,
      absences: absences,
      interlocuteurs: lus,
      reports: reports,
      pourSoi: pourSoi,
    ).single;
    final DateTime d = DateTime.utc(2027, 1, 8, 17);

    test('un remplacant : son nom, et aucune heure qu on ne connait pas', () {
      final LigneSemaine l = ligne(
        seance(
          's',
          'g',
          d,
          eleveId: 'e',
          prenom: 'Mariam',
          enseignant: 'Hafsa',
          remplacee: true,
        ),
      );
      expect(l.detail, 'Avec Hafsa, en remplacement');
      expect(l.ailleurs, isEmpty);
    });

    test('reportee : la nouvelle date, ou qu elle viendra', () {
      final Seance s = seance(
        's',
        'g',
        d,
        eleveId: 'e',
        prenom: 'Mariam',
        statut: StatutSeance.enseignantAbsent,
      );
      ReportFamille r(DateTime? le, {String eleve = 'e'}) => ReportFamille(
        id: 'r',
        classe: 'c',
        debut: d,
        eleves: <String>[eleve],
        nouvelleDebut: le,
        fixeeLe: le,
      );
      expect(
        ligne(s, reports: <ReportFamille>[r(null)]).detail,
        t.semaine.reportee,
      );
      expect(
        lu(
          ligne(
            s,
            reports: <ReportFamille>[r(DateTime.utc(2027, 1, 12, 17))],
          ).detail,
        ),
        'Séance reportée au mardi 12 janvier à 18 h',
      );
      // Le report du cours d'un autre enfant n'est pas le sien.
      expect(
        ligne(s, reports: <ReportFamille>[r(null, eleve: 'autre')]).detail,
        t.snt.regles.nonTenue,
      );
    });

    test('l absence annoncee est celle de cet enfant, pas de son frere', () {
      final Seance s = seance('s', 'g', d, eleveId: 'e', prenom: 'Mariam');
      expect(
        ligne(s, absences: <AbsenceDuCours>{(seance: 's', eleve: 'frere')}).ton,
        TonLigne.calme,
      );
      expect(
        ligne(s, absences: <AbsenceDuCours>{(seance: 's', eleve: 'e')}).detail,
        t.semaine.absence,
      );
    });

    test('l adulte lit son enseignant, pas son propre prenom', () {
      final LigneSemaine l = ligne(
        seance('s', 'g', d, eleveId: 'moi', prenom: 'Karim'),
        pourSoi: true,
      );
      expect(l.titre, '${t.tc.groupe.enseignant.sayyid} Omar');
      expect(l.personneId, 'ens-Omar');
    });
  });

  group('la page', () {
    Future<GoRouter> monter(
      WidgetTester tester, {
      required bool enseignant,
      Object? donnees,
      Size taille = const Size(390, 844),
      double echelle = 1,
      TextDirection? direction,
      String? depart,
    }) => monterRouteur(
      tester,
      depart ?? (enseignant ? Routes.enseignantSemaine : Routes.tuteurSemaine),
      source: FausseSourceSession(
        sessionActive(enseignant ? AppRole.teacher : AppRole.guardian),
      ),
      taille: taille,
      echelle: echelle,
      direction: direction,
      surcharges: enseignant
          ? surchargesEnseignante(
              seances: donnees == 'vide' ? const <Never>[] : null,
            )
          : surchargesFoyer(
              seances: donnees == 'vide' ? const <Never>[] : null,
              erreur: donnees is Exception ? donnees : null,
            ),
    );

    testWidgets('l enseignant : cette semaine puis la suivante, rien au dela', (
      WidgetTester tester,
    ) async {
      await monter(tester, enseignant: true);
      expect(find.text(t.tc.groupe.horloges.heureMecque), findsOneWidget);
      expect(texte("Aujourd'hui, mercredi"), findsOneWidget);
      expect(texte('18 h à Paris'), findsWidgets);
      expect(texte('Page 12, Al-Baqara'), findsOneWidget);
      expect(find.text(t.semaine.premierCours), findsOneWidget);
      expect(find.text(t.absenceEleve.absente), findsOneWidget);
      expect(texte('Libre de 22 h 15 à 23 h'), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('semaine-a9')), findsNothing);
      expect(find.byKey(const ValueKey<String>('semaine-a0')), findsNothing);
      // Le papier n'existe pas encore : aucun bouton ne le promet.
      expect(find.textContaining('Imprimer'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('toucher un cours ouvre la classe de cet enfant', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await monter(tester, enseignant: false);
      await tester.tap(find.text('Mariam').first);
      await stabiliser(tester);
      expect(
        routeur.routerDelegate.currentConfiguration.last.matchedLocation,
        '${Routes.tuteurClasses}/g-m',
      );
    });

    testWidgets('l ancien planning d une classe mene a la semaine', (
      WidgetTester tester,
    ) async {
      await monter(
        tester,
        enseignant: false,
        depart: '${Routes.tuteurClasses}/g-m/${Routes.segmentPlanning}?eleve=e',
      );
      expect(find.byType(SemainePage), findsOneWidget);
    });

    for (final bool adulte in <bool>[true, false]) {
      testWidgets(
        adulte
            ? 'un adulte lit sa semaine'
            : 'un enfant en est '
                  'renvoye a son accueil',
        (WidgetTester tester) async {
          final GoRouter routeur = await monterRouteur(
            tester,
            Routes.eleveAdulteSemaine,
            source: FausseSourceSession(sessionEleve),
            surcharges: surchargesAdulte(autonome: adulte),
          );
          expect(
            find.byType(SemainePage),
            adulte ? findsOneWidget : findsNothing,
          );
          if (!adulte) {
            expect(
              routeur.routerDelegate.currentConfiguration.uri.path,
              Routes.eleve,
            );
          }
        },
      );
    }

    testWidgets('vide : une phrase utile, et le lien des heures libres', (
      WidgetTester tester,
    ) async {
      await monter(tester, enseignant: true, donnees: 'vide');
      expect(find.text(t.semaine.videTitre), findsOneWidget);
      expect(find.text(t.semaine.changerHeures), findsOneWidget);
    });

    testWidgets('echec : il se dit, jamais « aucun cours »', (
      WidgetTester tester,
    ) async {
      await monter(
        tester,
        enseignant: false,
        donnees: const HttpException('x'),
      );
      await tester.pump(const Duration(seconds: 30));
      expect(find.text(t.semaine.videTitre), findsNothing);
      expect(find.text(t.semaine.erreur), findsOneWidget);
      expect(find.text(t.commun.reessayer), findsOneWidget);
    });

    testWidgets('1280 : les deux semaines cote a cote', (
      WidgetTester tester,
    ) async {
      await monter(tester, enseignant: false, taille: const Size(1280, 900));
      final Offset a = tester.getTopLeft(find.text(t.semaine.cetteSemaine));
      final Offset b = tester.getTopLeft(find.text(t.semaine.suivante));
      expect(a.dy, b.dy);
      expect(b.dx - a.dx, greaterThan(400));
    });

    for (final bool enseignant in <bool>[true, false]) {
      for (final TextDirection sens in TextDirection.values) {
        testWidgets('320 px, texte x2, ${sens.name}, '
            '${enseignant ? 'enseignant' : 'famille'} : rien ne deborde', (
          WidgetTester tester,
        ) async {
          await monter(
            tester,
            enseignant: enseignant,
            taille: const Size(320, 640),
            echelle: 2,
            direction: sens,
          );
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
