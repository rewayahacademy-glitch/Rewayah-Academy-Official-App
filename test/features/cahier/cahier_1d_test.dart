// SALLE-1D (reprise du 10/12/2026, `fonctions.json` F03) : le cahier montre
// « Obligatoire » une seule fois et une seule action principale, qui dit quoi
// faire en premier. Chaque critere est joue sur le VRAI `CahierPage`, aux six
// tailles de la recette, dans chaque etat (constat, exception, sans constat,
// erreur, deja depose).
//
// Les tests ECHOUENT sur le cahier d'avant : « Obligatoire » se lisait deux
// fois (la pastille et « Obligatoire apres chaque seance »), et « A valider »
// ne disait pas quoi faire en premier.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/coran/service_coran.dart'
    show PositionLecture;
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignant/depot_cahiers.dart';
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/enseignant/service_enseignant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/presence/service_presence.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/features/cahier/cahier_page.dart';

import '../../capture/outil_capture.dart';
import '../../support/harnais.dart';

const Size t390 = Size(390, 844);
const Size t844 = Size(844, 390);
const Size t768 = Size(768, 1024);
const Size t1024 = Size(1024, 768);
const Size t1280 = Size(1280, 800);
const Size t1440 = Size(1440, 900);
const List<Size> toutes = <Size>[t390, t844, t768, t1024, t1280, t1440];

String _n(Size s) => '${s.width.toInt()}x${s.height.toInt()}';

final DateTime _debut = DateTime(2026, 9, 20, 17);

ParticipantBrouillon _eleve(
  String id,
  String prenom, {
  EtatPresence presence = EtatPresence.presente,
  bool lu = true,
}) => ParticipantBrouillon(
  membre: membreDeTest(studentId: id, identifiant: 'RA-$id', prenom: prenom),
  presence: presence,
  suspensionPermise: true,
  entreLe: _debut,
  derniereTraceLe: _debut.add(const Duration(minutes: 40)),
  position: lu ? const PositionLecture(page: 2, sourate: 2, verset: 5) : null,
);

BrouillonCahier _brouillon(
  List<ParticipantBrouillon> participants, {
  bool dejaDepose = false,
}) => BrouillonCahier(
  seanceId: 's1',
  debut: _debut,
  fin: _debut.add(const Duration(minutes: 45)),
  statut: StatutSeance.terminee,
  dureeMinutes: 45,
  minutesInterruption: 0,
  dejaDepose: dejaDepose,
  participants: participants,
  evenements: const <EvenementSeance>[],
);

Future<void> monterCahier1d(
  WidgetTester tester, {
  required FauxServiceEnseignant service,
  Size taille = t390,
  ThemeMode theme = ThemeMode.light,
}) async {
  fixerVueCapture(tester, taille, 1);
  await tester.pumpWidget(
    hoteCapture(
      const CahierPage(seanceId: 's1'),
      themeMode: theme,
      surcharges: <Override>[
        serviceEnseignantProvider.overrideWithValue(service),
        depotRapportsProvider.overrideWithValue(FauxDepotRapports()),
        serviceReseauProvider.overrideWithValue(
          FauxServiceReseau(horsLigneRendu: false),
        ),
      ],
    ),
  );
  await tester.pumpAndSettle();
}

/// Les actions pleines (niveau principal) a l'ecran.
List<String> _pleines(WidgetTester tester) => <String>[
  for (final Element e in find.byType(ActionPrincipale).evaluate())
    if ((e.widget as ActionPrincipale).niveau == NiveauAction.principale)
      (e.widget as ActionPrincipale).libelle,
];

/// Chaque etat que le cahier peut montrer.
final Map<String, FauxServiceEnseignant Function()> etats1d =
    <String, FauxServiceEnseignant Function()>{
      'constat nominal': () => FauxServiceEnseignant()
        ..brouillonRendu = _brouillon(<ParticipantBrouillon>[
          _eleve('e1', 'Khadija'),
          _eleve('e2', 'Bilal'),
        ]),
      'une exception': () => FauxServiceEnseignant()
        ..brouillonRendu = _brouillon(<ParticipantBrouillon>[
          _eleve('e1', 'Khadija', presence: EtatPresence.inconnu),
          _eleve('e2', 'Bilal'),
        ]),
      'deux exceptions': () => FauxServiceEnseignant()
        ..brouillonRendu = _brouillon(<ParticipantBrouillon>[
          _eleve('e1', 'Khadija', presence: EtatPresence.inconnu),
          _eleve('e2', 'Bilal', presence: EtatPresence.inconnu),
        ]),
      'sans constat': () =>
          FauxServiceEnseignant()
            ..brouillonRendu = _brouillon(const <ParticipantBrouillon>[]),
      'erreur de lecture': () =>
          FauxServiceEnseignant()..erreurLecture = StateError('hors ligne'),
      'deja depose': () => FauxServiceEnseignant()
        ..brouillonRendu = _brouillon(<ParticipantBrouillon>[
          _eleve('e1', 'Khadija'),
        ], dejaDepose: true),
    };

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    LocaleSettings.setLocaleSync(AppLocale.fr);
  });
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  group('F03 : « Obligatoire » une seule fois, une seule action pleine', () {
    for (final MapEntry<String, FauxServiceEnseignant Function()> etat
        in etats1d.entries) {
      for (final Size taille in toutes) {
        testWidgets('${etat.key} ${_n(taille)} : « Obligatoire » au plus '
            'une fois, une seule action pleine', (WidgetTester tester) async {
          await monterCahier1d(tester, service: etat.value(), taille: taille);
          expect(
            find.textContaining('bligatoire'),
            etat.key == 'deja depose' ? findsNothing : findsOneWidget,
            reason: '« Obligatoire » dit une seule fois',
          );
          expect(
            _pleines(tester),
            hasLength(1),
            reason: 'une seule action pleine : ${_pleines(tester)}',
          );
          expect(tester.takeException(), isNull);
        });
      }
    }

    for (final Size taille in toutes) {
      testWidgets('${_n(taille)} : la consigne dit quoi faire en premier, '
          'avant les chiffres', (WidgetTester tester) async {
        await monterCahier1d(
          tester,
          service: etats1d['une exception']!(),
          taille: taille,
        );
        final Finder consigne = find.byKey(
          const ValueKey<String>('cahier-consigne'),
        );
        expect(consigne, findsOneWidget);
        expect(
          find.descendant(
            of: consigne,
            matching: find.text(t.enseignant.cahier.premierException),
          ),
          findsNothing,
        );
        expect(
          tester.widget<Text>(consigne).data,
          t.enseignant.cahier.premierException,
        );
        // Elle est au-dessus du resume, donc lue avant lui.
        expect(
          tester.getTopLeft(consigne).dy,
          lessThan(tester.getTopLeft(find.textContaining('45').first).dy),
        );
        // Et l'ancien « A valider » muet n'est plus la.
        expect(find.text('À valider'), findsNothing);
      });
    }

    testWidgets('la consigne suit l etat : exceptions, reprise a donner, '
        'tout est pret', (WidgetTester tester) async {
      Future<String?> lire(FauxServiceEnseignant s) async {
        // Un cahier neuf a chaque fois : l'etat de la page ne survit pas.
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
        await monterCahier1d(tester, service: s);
        final Finder f = find.byKey(const ValueKey<String>('cahier-consigne'));
        return f.evaluate().isEmpty ? null : tester.widget<Text>(f).data;
      }

      expect(
        await lire(etats1d['deux exceptions']!()),
        t.enseignant.cahier.premierExceptions,
      );
      expect(
        await lire(
          FauxServiceEnseignant()
            ..brouillonRendu = _brouillon(<ParticipantBrouillon>[
              _eleve('e1', 'Khadija', lu: false),
            ]),
        ),
        t.enseignant.cahier.premierReprise,
      );
      expect(
        await lire(etats1d['constat nominal']!()),
        t.enseignant.cahier.premierValider,
      );
      // Deja depose : rien a faire, aucune consigne.
      expect(await lire(etats1d['deja depose']!()), isNull);
    });
  });
}
