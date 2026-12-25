// La famille lit pourquoi une seance est annulee, partout ou elle la voit
// (Accueil, Classe) ; un motif long se resume puis « Lire la suite » ; un code
// connu se traduit, un texte libre se montre tel quel.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/isolat_bidi.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/seance_annulee/motif_annulation.dart';
import 'package:rewayah_academy/core/seance_famille/seance_famille.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/pastille_etat_seance.dart';
import 'package:rewayah_academy/features/accueil_famille/bloc_seance.dart';
import 'package:rewayah_academy/features/accueil_famille/carte_classe_seance.dart';
import 'package:rewayah_academy/features/classe_tuteur/carte_seance_classe.dart'
    show bandeauSeance;

import '../../fixtures/tuteur/faux_seances_famille.dart';

SeanceFamille _seance({StatutSeance? statut, MotifAnnulation? motif}) {
  final SeanceFamille base = seanceFictive(
    debutUtc: instantServeurFige.add(const Duration(hours: 2)),
    statut: statut,
  );
  return SeanceFamille(
    seanceId: base.seanceId,
    eleveId: base.eleveId,
    debutUtc: base.debutUtc,
    finPrevueUtc: base.finPrevueUtc,
    enseignant: base.enseignant,
    statutServeur: base.statutServeur,
    fenetre: base.fenetre,
    motifAnnulation: motif,
  );
}

AffichageSeance _affichage(SeanceFamille s) =>
    AffichageSeance.depuis(s, maintenantServeurUtc: instantServeurFige);

Future<void> _monter(WidgetTester tester, Widget enfant) async {
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
        home: Scaffold(
          body: SingleChildScrollView(
            child: Padding(padding: const EdgeInsets.all(16), child: enfant),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  const MotifAnnulation libre = MotifAnnulation(texte: 'Changement de jour');

  test('une seance annulee dit son motif ; une autre seance n en a pas', () {
    expect(
      _affichage(_seance(statut: StatutSeance.annulee, motif: libre))
          .raisonAnnulation,
      isolerSens('Changement de jour'),
    );
    expect(
      _affichage(_seance(statut: StatutSeance.planifiee, motif: libre))
          .raisonAnnulation,
      isNull,
    );
    expect(
      _affichage(_seance(statut: StatutSeance.annulee)).raisonAnnulation,
      isNull,
    );
    // La famille lit la phrase qui la vouvoie, jamais celle de l'enseignant.
    expect(
      _affichage(
        _seance(
          statut: StatutSeance.annulee,
          motif: const MotifAnnulation(code: CodeMotifAnnulation.accesSuspendu),
        ),
      ).raisonAnnulation,
      t.etat.motifs.accesSuspenduFamille,
    );
  });

  test(
    'Classe : sous « Annulée », le motif ; sans motif, la phrase d avant',
    () {
      final AffichageSeance avec = _affichage(
        _seance(statut: StatutSeance.annulee, motif: libre),
      );
      expect(bandeauSeance(avec).gauche, isolerSens('Changement de jour'));
      final AffichageSeance sans = _affichage(
        _seance(statut: StatutSeance.annulee),
      );
      expect(bandeauSeance(sans).gauche, sans.ligneEtat);
    },
  );

  testWidgets('Accueil : la ligne du motif sous l etat de la seance', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      RendezVousFamille(
        surtitre: 'Yanis',
        maintenantUtc: null,
        affichage: _affichage(
          _seance(statut: StatutSeance.annulee, motif: libre),
        ),
      ),
    );
    final Finder motif = find.byKey(ClesSeance.motif);
    expect(motif, findsOneWidget);
    expect(
      find.descendant(
        of: motif,
        matching: find.text(isolerSens('Changement de jour')),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Accueil : pas de ligne de motif pour une seance a venir', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      RendezVousFamille(
        surtitre: 'Yanis',
        maintenantUtc: null,
        affichage: _affichage(
          _seance(statut: StatutSeance.planifiee, motif: libre),
        ),
      ),
    );
    expect(find.byKey(ClesSeance.motif), findsNothing);
  });

  group('LigneRaisonSeance repliable (regle 7)', () {
    testWidgets('un motif long : quelques lignes, puis « Lire la suite » qui '
        'deplie le texte entier', (WidgetTester tester) async {
      final String long = List<String>.filled(
        14,
        'La direction a ferme cette classe pour la fin de l annee.',
      ).join(' ');
      await _monter(
        tester,
        SizedBox(
          width: 320,
          child: LigneRaisonSeance(raison: long, repliable: true),
        ),
      );
      expect(find.text(t.commun.texteLong.lireLaSuite), findsOneWidget);
      expect(find.text(t.commun.texteLong.toutLire), findsNothing);
      await tester.tap(find.text(t.commun.texteLong.lireLaSuite));
      await tester.pumpAndSettle();
      expect(find.text(t.commun.texteLong.lireLaSuite), findsNothing);
      expect(find.text(long), findsOneWidget);
    });

    testWidgets('un motif court reste tel quel, sans lien', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        const LigneRaisonSeance(raison: 'Changement de jour', repliable: true),
      );
      expect(find.text('Changement de jour'), findsOneWidget);
      expect(find.text(t.commun.texteLong.lireLaSuite), findsNothing);
    });
  });
}
