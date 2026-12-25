// L'eleve adulte place dans une classe pendant que son accueil est ouvert voit
// sa classe et « Rejoindre » sans quitter la page ; une relecture ratee ne lui
// retire pas ce qui etait affiche.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/capacite_indisponible.dart';
import 'package:rewayah_academy/core/capacites/port_acces_foyer.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/fraicheur/port_veille.dart';
import 'package:rewayah_academy/core/fraicheur/veille_fraicheur.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_groupe/group_summary_vm.dart';
import 'package:rewayah_academy/core/tc_groupe/port_groupes.dart';
import 'package:rewayah_academy/core/tc_horloge/port_horloge_seance.dart';
import 'package:rewayah_academy/core/tc_horloge/session_clock_vm.dart';
import 'package:rewayah_academy/features/acces_finance/acces_finance.dart';
import 'package:rewayah_academy/features/accueil_adulte/accueil_adulte_page.dart';
import 'package:rewayah_academy/features/accueil_adulte/port_espace_adulte.dart';
import 'package:rewayah_academy/features/ma_classe_adulte/ma_classe_adulte_page.dart'
    show MaClasseAdulteVM;
import 'package:rewayah_academy/features/tc_espace_groupe/emplacements_groupe.dart';
import 'package:rewayah_academy/features/tc_espace_groupe/espace_groupe_page.dart';

import '../../support/demo/classe_demo.dart';
import '../../support/harnais.dart';

const String _classe = DonneesClasseDemo.groupeId;

/// Le port de l'adulte : sans classe, puis place, ou en echec.
class _PortAdulte implements PortEspaceAdulte {
  String? classe;
  Object? erreur;
  int lectures = 0;

  @override
  Future<AccueilAdulteVM> accueil({required int limite}) async {
    lectures++;
    final Object? e = erreur;
    if (e != null) return Future<AccueilAdulteVM>.error(e);
    return AccueilAdulteVM(prenom: 'Élève', groupeId: classe);
  }

  @override
  Future<MaClasseAdulteVM> maClasse() async => const MaClasseAdulteVM();

  @override
  Future<List<SeancePasseeAdulte>> historique() async =>
      const <SeancePasseeAdulte>[];
}

class _Veille implements PortVeille {
  @override
  Future<bool> serveurRepond() async => true;

  // Ferme dans `tearDown`.
  // ignore: close_sinks
  final StreamController<SignalVeille> flux =
      StreamController<SignalVeille>.broadcast();

  @override
  Stream<SignalVeille> ecouter() => flux.stream;
}

void main() {
  late _PortAdulte port;
  late _Veille veille;

  setUp(() {
    port = _PortAdulte();
    veille = _Veille();
  });
  tearDown(() => veille.flux.close());

  Future<void> monter(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final SessionClockVM horloge = DonneesClasseDemo.horloge(
      EtatDemoClasse.fenetreOuverte,
    );
    final GroupSummaryVM groupe = DonneesClasseDemo.groupe(
      EtatDemoClasse.fenetreOuverte,
    ).avecHorloge(horloge);
    await tester.pumpWidget(
      hote(
        Consumer(
          builder: (BuildContext _, WidgetRef ref, Widget? enfant) {
            // Comme l'application : la veille est montee au-dessus des pages.
            ref.watch(veilleFraicheurProvider);
            return enfant!;
          },
          child: AccueilAdultePage(onRejoindre: (GroupSummaryVM _) {}),
        ),
        surcharges: <Override>[
          sourceSessionProvider.overrideWithValue(
            FausseSourceSession(
              const SessionState(
                resolue: true,
                role: AppRole.guardian,
                profileId: 'p-adulte',
                accountStatus: AccountStatus.active,
                lectureProfil: LectureProfil.presente,
              ),
            ),
          ),
          portEspaceAdulteProvider.overrideWithValue(port),
          portVeilleProvider.overrideWithValue(veille),
          groupeProvider(_classe).overrideWith((Ref _) async => groupe),
          horlogeGroupeProvider(_classe)
              .overrideWith((Ref _) => Stream<SessionClockVM>.value(horloge)),
          horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
          seanceAnnuleeProvider(_classe).overrideWithValue(false),
          accesAppelantProvider.overrideWithValue(
            const AsyncData<AccesBeneficiaire?>(null),
          ),
        ],
      ),
    );
    await _laisserLire(tester);
  }

  Future<void> signaler(WidgetTester tester, String table) async {
    veille.flux.add(ChangementTable(table));
    await _laisserLire(tester);
  }

  final Finder rejoindre = find.text(t.classe.entree.rejoindre);

  testWidgets('place pendant que la page est ouverte : la classe et '
      '« Rejoindre » apparaissent', (WidgetTester tester) async {
    await monter(tester);
    expect(find.byKey(SansClasseAdulte.aucuneClasseKey), findsOneWidget);
    expect(rejoindre, findsNothing);

    port.classe = _classe;
    await signaler(tester, 'groupe_membres');

    expect(find.byKey(SansClasseAdulte.aucuneClasseKey), findsNothing);
    expect(find.byType(LecteurGroupe), findsOneWidget);
    expect(rejoindre, findsOneWidget);
  });

  testWidgets('une seance changee relit aussi l accueil', (
    WidgetTester tester,
  ) async {
    await monter(tester);
    final int avant = port.lectures;
    await signaler(tester, 'sessions');
    expect(port.lectures, avant + 1);
  });

  testWidgets('une relecture ratee garde la classe et « Rejoindre »', (
    WidgetTester tester,
  ) async {
    port.classe = _classe;
    await monter(tester);
    expect(rejoindre, findsOneWidget);

    port.erreur = StateError('coupure');
    await signaler(tester, 'sessions');
    expect(port.lectures, greaterThan(1));
    expect(rejoindre, findsOneWidget);
    expect(find.text(t.adulte.accueil.echec), findsNothing);
  });

  testWidgets('une capacite retiree par le serveur se dit', (
    WidgetTester tester,
  ) async {
    port.classe = _classe;
    await monter(tester);
    port.erreur = const CapaciteIndisponible('accueil_eleve_adulte');
    await signaler(tester, 'sessions');
    expect(rejoindre, findsNothing);
    expect(find.text(t.commun.etats.indisponible.titre), findsOneWidget);
  });
}

Future<void> _laisserLire(WidgetTester tester) async {
  for (int i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}
