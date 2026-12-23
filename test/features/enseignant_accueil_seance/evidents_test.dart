// De l'accueil de l'enseignant a la seance (directeur, 23/12/2026) : les
// defauts evidents releves dans
// `docs/current/ENSEIGNANT-ACCUEIL-SEANCE-2026-12-23/00-CE-QUE-JE-VOIS.md`.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignant/absence_remplacement.dart';
import 'package:rewayah_academy/core/enseignant/cta_seance.dart';
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/enseignant/service_enseignant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/lieu/lieu.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_horloge/emplacement_entree.dart';
import 'package:rewayah_academy/core/widgets/cadre_visage.dart';
import 'package:rewayah_academy/features/journee/absence_remplacement_vue.dart';
import 'package:rewayah_academy/features/journee/journee_page.dart';
import 'package:rewayah_academy/features/remplacements/remplacements_page.dart';
import 'package:rewayah_academy/features/salle_seance/actions_seance.dart';
import 'package:rewayah_academy/features/salle_seance/resultat_seance.dart';
import 'package:rewayah_academy/features/salle_seance/vue_seance.dart';

import '../../capture/outil_capture.dart';
import '../../support/demo/seance_demo.dart';

final DateTime _maintenant = DateTime(2026, 12, 23, 11, 40);

OffreRemplacement _offre(DateTime debut) => OffreRemplacement(
  seanceId: 's1',
  classe: 'Ar-Rahman',
  debut: debut,
  fin: debut.add(const Duration(minutes: 90)),
  nbEleves: 3,
  groupeId: 'g1',
);

class _DoitSaVille extends LieuAbsent {
  const _DoitSaVille();

  @override
  Future<EtatLieu> aFournir() async =>
      const EtatLieu(requis: true, reportsRestants: 2, reportsMax: 3);
}

class _Session extends SessionControleur {
  @override
  SessionState build() => const SessionState(
    resolue: true,
    profileId: 'moi',
    role: AppRole.teacher,
  );
}

SeanceEnseignant _seance(DateTime debut) => SeanceEnseignant(
  id: 's1',
  debut: debut,
  fin: debut.add(const Duration(minutes: 90)),
  statut: StatutSeance.planifiee,
  nbParticipants: 3,
  cahierDepose: false,
);

void main() {
  group('un remplacement accepte ouvre la porte de la salle', () {
    Future<int> monter(WidgetTester tester, DateTime debut) async {
      int entrees = 0;
      await tester.pumpWidget(
        hoteCapture(
          Scaffold(
            body: CarteRemplacement(
              offre: _offre(debut),
              date: 'Mercredi 23 décembre',
              horloge: () => _maintenant,
              onRejoindre: () => entrees++,
            ),
          ),
        ),
      );
      await tester.pump();
      final Finder porte = find.text(t.enseignant.journee.rejoindreSalle);
      if (porte.evaluate().isNotEmpty) await tester.tap(porte);
      return entrees;
    }

    testWidgets('12 minutes avant : « Rejoindre la salle » entre', (
      WidgetTester tester,
    ) async {
      expect(
        await monter(tester, _maintenant.add(const Duration(minutes: 12))),
        1,
      );
      expect(find.text(t.enseignant.journee.voirClasse), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('trois heures avant : « Voir la classe »', (
      WidgetTester tester,
    ) async {
      expect(
        await monter(tester, _maintenant.add(const Duration(hours: 3))),
        0,
      );
      expect(find.text(t.enseignant.journee.voirClasse), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  test('aujourd hui et demain se disent, un autre jour garde sa date', () {
    String titre(Duration d) =>
        titreRemplacementUrgent(_maintenant.add(d), maintenant: _maintenant);
    expect(
      titre(const Duration(minutes: 12)),
      "Remplacement urgent\u00a0: aujourd'hui à 11:52",
    );
    expect(
      titre(const Duration(days: 1)),
      'Remplacement urgent\u00a0: demain à 11:40',
    );
    expect(titre(const Duration(days: 3)), contains('26'));
  });

  group('le retard se dit', () {
    EmplacementEntree entree(Duration? retard) => emplacementJournee(
      const EmplacementEntree(
        role: RoleEntree.enseignant,
        etat: EtatEntree.enDirect,
        forme: FormeEntree.bouton,
        libelle: 'x',
        detail: 'Séance en direct',
        annonce: 'x',
      ),
      nomClasse: 'An-Nour',
      cta: EtatCtaSeance.rejoindre,
      retard: retard,
    );

    test('dix minutes apres le debut', () {
      final EmplacementEntree e = entree(const Duration(minutes: 10));
      expect(e.detail, contains('Votre cours a commencé il y a'));
      expect(e.detail, contains('10'));
      expect(e.etat, EtatEntree.attente);
      expect(e.libelle, t.enseignant.journee.rejoindreSalle);
    });

    test('deja entre, ou a l heure juste : rien de plus', () {
      expect(entree(null).detail, 'Séance en direct');
      expect(entree(const Duration(seconds: 20)).detail, 'Séance en direct');
    });
  });

  group('sortir avant le debut est une simple sortie', () {
    test('la question ne parle pas du point de fin de seance', () {
      final VueSeance vue = DonneesSeanceDemo.vue(
        RoleSeance.enseignant,
        EtatDemoSalle.repos,
      );
      expect(vue.quitterOuvreCahier, isTrue);
      expect(vue.copyWith(avantLeDebut: true).quitterOuvreCahier, isFalse);
    });

    testWidgets('aucun eleve venu : ni point a ecrire, ni paie en attente', (
      WidgetTester tester,
    ) async {
      fixerVueCapture(tester, const Size(1280, 800), 1);
      await tester.pumpWidget(
        hoteCapture(
          FinSeanceEnseignant(
            vue: DonneesSeanceDemo.vue(RoleSeance.enseignant, EtatDemoSalle.fin)
                .copyWith(
                  fin: FinSeance(
                    finA: _maintenant,
                    cahierACompleter: false,
                    close: false,
                  ),
                ),
            actions: const ActionsSeance(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(t.salle.fin.enseignant.phraseSansEleve), findsOneWidget);
      expect(find.text(t.salle.fin.enseignant.phrase), findsNothing);
      expect(find.text(t.salle.fin.enseignant.cahierSeance), findsNothing);
      // Le titre de l'en-tete n'est pas repete dans la page.
      expect(find.text(t.salle.fin.quitteTitre), findsOneWidget);
    });
  });

  group('la ville ne barre jamais la route d un cours', () {
    Future<bool> demandee(FutureOr<List<SeanceEnseignant>> seances) async {
      final ProviderContainer c = ProviderContainer(
        overrides: [
          sessionProvider.overrideWith(_Session.new),
          portLieuProvider.overrideWithValue(const _DoitSaVille()),
          seancesEnseignantProvider.overrideWith((Ref _) => seances),
        ],
      );
      addTearDown(c.dispose);
      c.listen(villeAFournirProvider, (bool? _, bool _) {});
      await c.read(etatLieuProvider.future);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      return c.read(villeAFournirProvider);
    }

    test('salle ouverte : pas de question', () async {
      final DateTime m = DateTime.now();
      expect(
        await demandee(<SeanceEnseignant>[
          _seance(m.add(const Duration(minutes: 2))),
        ]),
        isFalse,
      );
      expect(
        await demandee(<SeanceEnseignant>[
          _seance(m.subtract(const Duration(minutes: 10))),
        ]),
        isFalse,
      );
    });

    test('aucun cours proche : la question revient', () async {
      expect(await demandee(const <SeanceEnseignant>[]), isTrue);
      expect(
        await demandee(<SeanceEnseignant>[
          _seance(DateTime.now().add(const Duration(hours: 5))),
        ]),
        isTrue,
      );
    });

    test('seances en cours de lecture : pas encore', () async {
      expect(
        await demandee(Completer<List<SeanceEnseignant>>().future),
        isFalse,
      );
    });
  });

  testWidgets('sa propre image, camera eteinte : le nom se lit', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      hoteCapture(
        const Center(
          child: SizedBox(
            width: 280,
            height: 48,
            child: CadreVisage(nom: 'Vous', prenom: 'Idris', microCoupe: true),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.text('Vous')).height,
      greaterThanOrEqualTo(12),
      reason: 'empile sous le visage, le nom se reduisait a quelques points',
    );
    expect(tester.takeException(), isNull);
  });
}
