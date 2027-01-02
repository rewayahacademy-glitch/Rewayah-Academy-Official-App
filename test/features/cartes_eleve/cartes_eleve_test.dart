// Les cartes « Le rendez-vous » et « Le chemin » de l'eleve adulte, du parent
// et de l'enfant (pilote, 24/12/2026, images de la PR 1072). Prenoms, classe et
// pages inventes. Les images s'ecrivent avec CAPTURE_DIR.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/accessibilite/port_accueil_accessibilite.dart';
import 'package:rewayah_academy/core/capacites/port_acces_foyer.dart';
import 'package:rewayah_academy/core/coran/noms_sourates.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/salle_attente/port_salle_attente.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/suivi/ma_progression.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/couvertures_livres.dart';
import 'package:rewayah_academy/core/tc_groupe/group_home_vm.dart';
import 'package:rewayah_academy/core/tc_groupe/group_summary_vm.dart';
import 'package:rewayah_academy/core/tc_groupe/port_groupes.dart';
import 'package:rewayah_academy/core/tc_horloge/fuseaux_interlocuteurs.dart';
import 'package:rewayah_academy/core/tc_horloge/mon_horloge.dart';
import 'package:rewayah_academy/core/tc_horloge/port_horloge_seance.dart';
import 'package:rewayah_academy/core/tc_horloge/session_clock_vm.dart';
import 'package:rewayah_academy/core/tc_outils/intention_pedagogique.dart';
import 'package:rewayah_academy/core/tc_parcours/libelles_parcours.dart';
import 'package:rewayah_academy/core/tc_parcours/port_travail_a_venir.dart';
import 'package:rewayah_academy/core/widgets/image_livre.dart';
import 'package:rewayah_academy/core/widgets/page_shell.dart';
import 'package:rewayah_academy/core/widgets/texte_tout_lire.dart';
import 'package:rewayah_academy/features/acces_finance/acces_finance.dart';
import 'package:rewayah_academy/features/accueil_adulte/accueil_adulte_page.dart';
import 'package:rewayah_academy/features/accueil_eleve/accueil_accessibilite.dart';
import 'package:rewayah_academy/features/cartes_eleve/carte_chemin.dart';
import 'package:rewayah_academy/features/cartes_eleve/carte_rendez_vous.dart';

import '../../capture/outil_capture.dart';
import '../../support/demo/classe_demo.dart';
import '../../support/fausse_presence_enseignant.dart';
import '../../support/progression_factice.dart';

const String _soi = 'p-adulte';
const String _classe = 'classe-a1';

class _Session extends SessionControleur {
  @override
  SessionState build() => const SessionState(
    resolue: true,
    role: AppRole.guardian,
    profileId: _soi,
    accountStatus: AccountStatus.active,
    lectureProfil: LectureProfil.presente,
  );
}

class _Travail implements PortTravailAVenir {
  const _Travail(this.actions);

  final List<SlotAction> actions;

  @override
  Future<List<SlotAction>> avantProchainCours({
    required String groupeId,
    String? studentId,
  }) async => actions;
}

/// « Sourate Al-Maun, versets 1 à 7 », dans la langue de l'interface.
String _passage() => t.tc.parcours.plage.versets(
  sourate: nomDeSourate(107),
  premier: 1,
  dernier: 7,
);

/// Le meme travail que celui de l'application, dans sa langue.
SlotAction get _aRevoir => SlotAction(
  id: 't1',
  libelle: avecDeuxPoints(
    libelleIntentionParcours(IntentionPedagogique.aRevoir),
    _passage(),
  ),
  intention: IntentionPedagogique.aRevoir,
);

Future<void> _adulte(
  WidgetTester tester, {
  required Size taille,
  EtatDemoClasse etat = EtatDemoClasse.fenetreOuverte,
  MaProgression? progression,
  List<SlotAction> travail = const <SlotAction>[],
  bool enseignant = true,
  VoidCallback? onVoirTravail,
  HorlogeAffichee? heureDeLaClasse,
  ThemeMode theme = ThemeMode.light,
  double echelle = 1,
}) async {
  fixerVueCapture(tester, taille, dossierCapture == null ? 1 : 2);
  final SessionClockVM horloge = heureDeLaClasse == null
      ? DonneesClasseDemo.horloge(etat)
      : SessionClockVM.depuisFenetre(
          fenetre: DonneesClasseDemo.fenetre,
          maintenantServeurUtc: DonneesClasseDemo.instant(etat),
          horlogeUtilisateur: DonneesClasseDemo.horlogeUtilisateur,
          horlogeContrepartie: heureDeLaClasse,
          sessionId: 'demo-seance-an-nour',
        );
  await tester.pumpWidget(
    hoteCapture(
      AccueilAdultePage(
        onRejoindre: (GroupSummaryVM _) {},
        onVoirMaClasse: () {},
        onVoirTravail: onVoirTravail ?? () {},
      ),
      themeMode: theme,
      echelleTexte: echelle,
      surcharges: <Override>[
        sessionProvider.overrideWith(_Session.new),
        accueilAdulteProvider.overrideWith(
          (Ref _) async =>
              const AccueilAdulteVM(prenom: 'Karim', groupeId: _classe),
        ),
        seancesProvider.overrideWith((Ref _) async => const <Seance>[]),
        groupeProvider(_classe).overrideWith(
          (Ref _) async => DonneesClasseDemo.groupe(etat).avecHorloge(horloge),
        ),
        horlogeGroupeProvider(_classe)
            .overrideWith((Ref _) => Stream<SessionClockVM>.value(horloge)),
        horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
        portSalleAttenteProvider.overrideWithValue(
          FaussePresenceEnseignant(present: enseignant),
        ),
        accesAppelantProvider.overrideWithValue(
          const AsyncData<AccesBeneficiaire?>(null),
        ),
        maProgressionProvider(_soi).overrideWith((Ref _) async => progression),
        portTravailAVenirProvider.overrideWithValue(_Travail(travail)),
      ],
    ),
  );
  for (int i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _image(WidgetTester tester, String nom) async {
  if (dossierCapture != null) await capturer(tester, nom);
}

Future<void> _seule(
  WidgetTester tester,
  Widget carte, {
  required MaProgression progression,
  double largeur = 390,
  InterfaceMode mode = InterfaceMode.standard,
  double echelle = 1,
}) async {
  fixerVueCapture(tester, Size(largeur, 700), dossierCapture == null ? 1 : 2);
  await tester.pumpWidget(
    hoteCapture(
      PageShell(child: carte),
      interfaceMode: mode,
      echelleTexte: echelle,
      surcharges: <Override>[
        horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
        maProgressionProvider(_soi).overrideWith((Ref _) async => progression),
      ],
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(chargerPolicesDuDepot);
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
  final c = t.cartesEleve;

  group('l eleve adulte', () {
    for (final (String nom, Size taille, AppLocale langue, ThemeMode theme)
        in <(String, Size, AppLocale, ThemeMode)>[
          ('390', const Size(390, 1100), AppLocale.fr, ThemeMode.light),
          ('390-ar', const Size(390, 1100), AppLocale.ar, ThemeMode.light),
          ('390-sombre', const Size(390, 1100), AppLocale.fr, ThemeMode.dark),
          ('1440', const Size(1440, 900), AppLocale.fr, ThemeMode.light),
          ('1440-en', const Size(1440, 900), AppLocale.en, ThemeMode.light),
        ]) {
      testWidgets('salle ouverte, enseignant en classe : $nom', (
        WidgetTester tester,
      ) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        await _adulte(
          tester,
          taille: taille,
          theme: theme,
          progression: progressionFactice(validees: 9),
          travail: <SlotAction>[_aRevoir],
        );
        expect(tester.takeException(), isNull);
        expect(find.byKey(EnTeteRendezVous.heureKey), findsOneWidget);
        expect(find.text(t.cartesEleve.page(page: 602)), findsOneWidget);
        // La couverture du 23/12, jamais l'ancienne (02/01/2027).
        expect(
          find.descendant(
            of: find.byKey(const ValueKey<String>('rendez-vous-reprise')),
            matching: find.byWidgetPredicate(
              (Widget w) =>
                  w is ImageLivre && w.livre == CouvertureLivre.moushaf,
            ),
          ),
          findsOneWidget,
        );
        expect(find.byKey(CarteChemin.cleCarte), findsOneWidget);
        expect(find.text(t.cartesEleve.validees(n: 9)), findsOneWidget);
        // Le travail deja dans la carte ne se redit pas plus bas.
        // L'intention est dans le titre, jamais redite devant le passage.
        expect(find.text(_passage()), findsOneWidget);
        await _image(tester, 'adulte-$nom');
      });
    }

    for (final AppLocale langue in <AppLocale>[
      AppLocale.fr,
      AppLocale.en,
      AppLocale.ar,
    ]) {
      final String l = langue.languageCode;
      testWidgets('premiere seance : ni page ni travail, l etape par laquelle '
          'on commence ($l)', (WidgetTester tester) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        final c = t.cartesEleve;
        await _adulte(
          tester,
          taille: const Size(390, 1100),
          etat: EtatDemoClasse.aVenir,
          progression: progressionFactice(validees: 0, rang: 0, page: null),
        );
        expect(find.text(c.premierCours), findsOneWidget);
        expect(find.text(c.onReprend), findsNothing);
        expect(find.text(c.etapeSur(n: 1, total: 4)), findsOneWidget);
        expect(
          find.textContaining(t.programmeBases.bases2.nom),
          findsOneWidget,
        );
        await _image(
          tester,
          langue == AppLocale.fr
              ? 'adulte-premiere-seance'
              : 'adulte-premiere-seance-$l',
        );
      });
    }

    testWidgets('sans progression lue : l heure et l enseignant, rien '
        'd invente', (WidgetTester tester) async {
      await _adulte(tester, taille: const Size(390, 1100), enseignant: false);
      expect(find.byKey(EnTeteRendezVous.heureKey), findsOneWidget);
      expect(find.byType(CarteChemin), findsNothing);
      expect(find.text(c.onReprend), findsNothing);
      expect(find.text(c.premierCours), findsNothing);
      await _image(tester, 'adulte-sans-rien');
    });

    for (final double echelle in <double>[1, 2]) {
      testWidgets('320 px, texte x$echelle : rien ne deborde', (
        WidgetTester tester,
      ) async {
        await _adulte(
          tester,
          taille: const Size(320, 2400),
          echelle: echelle,
          progression: progressionFactice(validees: 9),
          travail: <SlotAction>[_aRevoir],
        );
        expect(tester.takeException(), isNull);
        await _image(tester, 'adulte-320-x${echelle.toInt()}');
      });
    }
  });

  for (final bool tu in <bool>[true, false]) {
    testWidgets('l Accueil de l Interface guidee : ${tu ? 'tu' : 'vous'} '
        'jusque sur le chemin', (WidgetTester tester) async {
      fixerVueCapture(tester, const Size(390, 1600), 1);
      await tester.pumpWidget(
        hoteCapture(
          AccueilAccessibilite.lu(
            onVoirClasse: () {},
            onCoran: () {},
            onAide: () {},
          ),
          surcharges: <Override>[
            sessionProvider.overrideWith(_Session.new),
            horsLigneProvider.overrideWith(
              (Ref _) => Stream<bool>.value(false),
            ),
            maProgressionProvider(_soi)
                .overrideWith((Ref _) async => progressionFactice(validees: 5)),
            donneesAccueilAccessibiliteProvider.overrideWith(
              (Ref _) async => DonneesAccueilAccessibilite(
                prenom: 'Karim',
                tutoiement: tu,
                espace: null,
              ),
            ),
          ],
        ),
      );
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text(c.tuAsValide(n: 5)), tu ? findsOneWidget : findsNothing);
      expect(find.text(c.validees(n: 5)), tu ? findsNothing : findsOneWidget);
    });
  }

  group('le chemin', () {
    testWidgets('l enfant : ses sourates a « tu », et la prochaine a ouvrir', (
      WidgetTester tester,
    ) async {
      SourateDuChemin? ouverte;
      await _seule(
        tester,
        CarteChemin.enfant(
          eleveId: _soi,
          onOuvrir: (SourateDuChemin s) => ouverte = s,
        ),
        progression: progressionFactice(validees: 5),
        mode: InterfaceMode.enfant,
      );
      expect(find.text(c.tuAsValide(n: 5)), findsOneWidget);
      expect(find.textContaining('An-Nasr'), findsOneWidget);
      await _image(tester, 'enfant-chemin');
      await tester.tap(find.text(c.ouvrir));
      expect(ouverte?.numero, 110);
    });

    testWidgets('le parent : le chemin de l enfant, a son nom', (
      WidgetTester tester,
    ) async {
      await _seule(
        tester,
        const CarteChemin(eleveId: _soi, prenom: 'Yasmine'),
        progression: progressionFactice(validees: 5),
      );
      expect(find.text(c.cheminDe(dePrenom: 'de Yasmine')), findsOneWidget);
      expect(find.textContaining('An-Nasr'), findsOneWidget);
    });

    testWidgets('avant les sourates : les quatre etapes', (
      WidgetTester tester,
    ) async {
      await _seule(
        tester,
        const CarteChemin(eleveId: _soi),
        progression: progressionFactice(validees: 0, rang: 1),
      );
      expect(find.text('Lire avec les voyelles'), findsNothing);
      expect(find.textContaining('Lire avec les voyelles'), findsOneWidget);
      expect(find.text(c.etapeSur(n: 2, total: 4)), findsOneWidget);
      await _image(tester, 'chemin-etapes');
    });

    testWidgets('toutes validees : aucune prochaine', (
      WidgetTester tester,
    ) async {
      await _seule(
        tester,
        const CarteChemin(eleveId: _soi),
        progression: progressionFactice(validees: 17),
      );
      expect(find.text(c.validees(n: 17)), findsOneWidget);
      expect(find.textContaining('Prochaine'), findsNothing);
    });

    for (final double largeur in <double>[320, 390]) {
      testWidgets('${largeur.toInt()} px, texte x2 : rien ne deborde', (
        WidgetTester tester,
      ) async {
        await _seule(
          tester,
          CarteChemin.enfant(eleveId: _soi, onOuvrir: (SourateDuChemin _) {}),
          progression: progressionFactice(validees: 5),
          largeur: largeur,
          echelle: 2,
          mode: InterfaceMode.enfant,
        );
        expect(tester.takeException(), isNull);
      });
    }
  });

  test('la page ou l on reprend ne nomme sa sourate que si elle n en porte '
      'qu une', () {
    // 602, 603 et 604 en portent trois : la page seule.
    for (final int page in <int>[602, 603, 604]) {
      expect(repriseDe(progressionFactice(validees: 9, page: page)), (
        page: page,
        sourate: null,
      ));
    }
    expect(repriseDe(progressionFactice(validees: 9, page: null)), isNull);
  });

  testWidgets(
    'sans l enseignant, la carte ne dit pas que le cours a commence',
    (WidgetTester tester) async {
      await _adulte(
        tester,
        taille: const Size(390, 1100),
        etat: EtatDemoClasse.enDirect,
        enseignant: false,
      );
      expect(find.textContaining('depuis'), findsNothing);
      expect(find.textContaining(t.classe.entree.enDirect), findsNothing);
      expect(find.textContaining(t.classe.entree.heureDuCours), findsOneWidget);
    },
  );

  testWidgets(
    'apres l heure de fin, sans l enseignant : jamais « en direct »',
    (WidgetTester tester) async {
      for (final bool present in <bool>[false, true]) {
        await _adulte(
          tester,
          taille: const Size(390, 1100),
          etat: EtatDemoClasse.tempsEcoule,
          enseignant: present,
        );
        expect(
          find.textContaining(t.classe.entree.enDirect),
          present ? findsWidgets : findsNothing,
        );
        expect(find.textContaining(t.classe.entree.tempsEcoule), findsWidgets);
        await tester.pumpWidget(const SizedBox());
      }
    },
  );

  testWidgets('l adulte aussi lit l heure du cours quand elle differe de la '
      'sienne, et jamais quand c est la meme', (WidgetTester tester) async {
    for (final (HorlogeAffichee? autre, bool dite)
        in <(HorlogeAffichee?, bool)>[
          (
            const HorlogeAffichee(
              fuseauIana: 'Africa/Abidjan',
              libelleVille: 'Abidjan',
              heureLocaleRendue: '16:00',
              dateLocaleRendue: 'Lundi 28 septembre',
            ),
            true,
          ),
          (null, false),
        ]) {
      await _adulte(
        tester,
        taille: const Size(390, 1100),
        heureDeLaClasse: autre,
      );
      expect(
        find.byKey(EnTeteRendezVous.classeKey),
        dite ? findsOneWidget : findsNothing,
      );
      if (dite) {
        expect(
          find.text(
            t.tuteur.accueil.heureClasse(heure: '16:00', ville: 'Abidjan'),
          ),
          findsOneWidget,
        );
      }
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('« Reviser » ouvre le travail lui-meme', (
    WidgetTester tester,
  ) async {
    int ouvert = 0;
    await _adulte(
      tester,
      taille: const Size(390, 1100),
      travail: <SlotAction>[_aRevoir],
      onVoirTravail: () => ouvert++,
    );
    await tester.tap(find.text(c.reviser));
    expect(ouvert, 1);
  });

  testWidgets('une longue consigne se replie, « Lire la suite » l ouvre', (
    WidgetTester tester,
  ) async {
    final String consigne = List<String>.filled(
      12,
      'relire lentement chaque verset',
    ).join(', ');
    for (final double largeur in <double>[390, 1440]) {
      await _adulte(
        tester,
        taille: Size(largeur, 1400),
        progression: progressionFactice(validees: 9),
        travail: <SlotAction>[
          SlotAction(
            id: 't1',
            libelle: 'À revoir\u00a0: $consigne',
            intention: IntentionPedagogique.aRevoir,
          ),
        ],
      );
      expect(tester.takeException(), isNull);
      final Finder texte = find.text(consigne);
      expect(tester.widget<Text>(texte).maxLines, TexteToutLire.lignes);
      await _image(tester, 'adulte-longue-consigne-${largeur.toInt()}');
      await tester.tap(find.text(t.commun.texteLong.lireLaSuite));
      await tester.pump(const Duration(seconds: 1));
      expect(tester.widget<Text>(texte).maxLines, isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });

  test('l heure change entre maintenant et le cours : le bon jour', () {
    // Paris passe de +2 a +1 le 25/10/2026 a 01:00 UTC.
    final DateTime bascule = DateTime.utc(2026, 10, 25, 1);
    poserMonHorlogePourTest(
      MonHorloge(
        maintenantServeur: DateTime.utc(2026, 10, 24, 12),
        moi: FuseauVu(
          fuseau: 'Europe/Paris',
          decalage: const Duration(hours: 2),
          prochainChangement: bascule,
          decalageApres: const Duration(hours: 1),
          decalageApresConnu: true,
        ),
      ),
    );
    addTearDown(() => poserMonHorlogePourTest(null));
    // Il est 00:30 le 25 a Paris (22:30 UTC le 24) ; le cours est le 25 a
    // 18:00 (17:00 UTC). Au decalage du cours, on lirait 23:30 le 24.
    expect(
      maintenantMural(
        DateTime.utc(2026, 10, 24, 22, 30),
        debutUtc: DateTime.utc(2026, 10, 25, 17),
        debut: DateTime.utc(2026, 10, 25, 18),
      ),
      DateTime.utc(2026, 10, 25, 0, 30),
    );
    // Une heure affichee qui n'est pas la sienne : le decalage du cours.
    expect(
      maintenantMural(
        DateTime.utc(2026, 10, 24, 22, 30),
        debutUtc: DateTime.utc(2026, 10, 25, 17),
        debut: DateTime.utc(2026, 10, 25, 20),
      ),
      DateTime.utc(2026, 10, 25, 1, 30),
    );
  });

  test('le debut mural : le jour rendu par le serveur tranche', () {
    final DateTime utc = DateTime.utc(2026, 12, 24, 23);
    // Paris : minuit, le lendemain. Montreal : 18:00, le jour meme.
    expect(
      debutMural(utc, heure: '00:00', date: 'Vendredi 25 décembre'),
      DateTime.utc(2026, 12, 25),
    );
    expect(
      debutMural(utc, heure: '18:00', date: 'Jeudi 24 décembre'),
      DateTime.utc(2026, 12, 24, 18),
    );
    // Deux jours possibles pour la meme heure : la date tranche.
    final DateTime onze = DateTime.utc(2026, 12, 24, 11);
    expect(
      debutMural(onze, heure: '00:00', date: 'Vendredi 25 décembre'),
      DateTime.utc(2026, 12, 25),
    );
    expect(
      debutMural(onze, heure: '00:00', date: 'Jeudi 24 décembre'),
      DateTime.utc(2026, 12, 24),
    );
    expect(debutMural(utc, heure: 'bientôt'), isNull);
  });
}
