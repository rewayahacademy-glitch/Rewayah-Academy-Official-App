// H23 (18/12/2026, plainte du directeur) : « Voir la classe » ne dit plus au
// remplacant « Cette classe n'est pas l'une des votres ». La fiche montre la
// seance qu'il assure, avec les eleves que le serveur lui ouvre
// (`mon_groupe_detail`, migration 20261220300000), ou celle qu'on lui propose,
// avec seulement ce que montre sa carte. Les cinq etats : chargement, contenu,
// vide (aucune offre pour cette Classe : l'etat d'avant), erreur, hors ligne.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/enseignant/absence_remplacement.dart';
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/enseignant/port_remplacements.dart';
import 'package:rewayah_academy/core/enseignant/service_enseignant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/widgets/skeleton.dart';
import 'package:rewayah_academy/features/fiche_groupe/fiche_groupe_page.dart';

import '../../capture/outil_capture.dart';
import '../../support/harnais.dart';
import '../../support/hors_ligne_une_fois.dart';

const String _classe = 'g-remplacee';

OffreRemplacement _offre({String groupeId = _classe, String seance = 's1'}) =>
    OffreRemplacement(
      seanceId: seance,
      classe: 'Ibrahim',
      debut: DateTime(2026, 12, 19, 19),
      fin: DateTime(2026, 12, 19, 20),
      nbEleves: 2,
      groupeId: groupeId,
    );

List<MembreSeance> _eleves() => <MembreSeance>[
  membreDeTest(prenom: 'Khadija', identifiant: 'RA-26-1001'),
  membreDeTest(studentId: 'e2', prenom: 'Yanis', identifiant: 'RA-26-1002'),
];

List<Override> _surcharges({
  required Stream<List<OffreCommune>> Function() offres,
  bool horsLigne = false,
  List<MembreSeance>? membres,
}) => <Override>[
  serviceEnseignantProvider.overrideWithValue(
    FauxServiceEnseignant()
      // La Classe n'est pas dans « mes classes » : l'enseignant n'en est pas
      // le titulaire.
      ..groupesRendus = const <GroupeEnseignant>[]
      ..membresRendus = <String, List<MembreSeance>>{
        _classe: membres ?? _eleves(),
      },
  ),
  serviceReseauProvider.overrideWithValue(
    FauxServiceReseau(horsLigneRendu: horsLigne),
  ),
  offresCommunesProvider.overrideWith((Ref _) => offres()),
];

Stream<List<OffreCommune>> _une(EtatOffreCommune etat) =>
    Stream<List<OffreCommune>>.value(<OffreCommune>[
      OffreCommune(offre: _offre(), etat: etat),
    ]);

Future<void> _monter(
  WidgetTester tester,
  List<Override> surcharges, {
  Size taille = const Size(390, 844),
}) async {
  fixerVueCapture(tester, taille, 1);
  await tester.pumpWidget(
    hoteCapture(
      const FicheGroupePage(groupeId: _classe),
      surcharges: surcharges,
    ),
  );
  await stabiliser(tester);
}

void main() {
  setUp(() => LocaleSettings.setLocale(AppLocale.fr));
  tearDown(() => LocaleSettings.setLocale(AppLocale.fr));

  test('l offre retenue : la seance assuree d abord, jamais celle d un '
      'collegue', () {
    final OffreCommune assuree = OffreCommune(
      offre: _offre(seance: 's2'),
      etat: EtatOffreCommune.priseParMoi,
    );
    final List<OffreCommune> offres = <OffreCommune>[
      OffreCommune(offre: _offre(), etat: EtatOffreCommune.ouverte),
      assuree,
      OffreCommune(
        offre: _offre(groupeId: 'autre', seance: 's3'),
        etat: EtatOffreCommune.priseParMoi,
      ),
    ];
    expect(offreRemplacementDeLaClasse(offres, _classe), same(assuree));
    expect(
      offreRemplacementDeLaClasse(<OffreCommune>[
        OffreCommune(
          offre: _offre(),
          etat: EtatOffreCommune.priseParUnCollegue,
        ),
        OffreCommune(offre: _offre(), etat: EtatOffreCommune.pretParUnCollegue),
      ], _classe),
      isNull,
    );
    expect(offreRemplacementDeLaClasse(offres, 'inconnue'), isNull);
  });

  testWidgets('loading : un squelette, jamais « pas l une des votres »', (
    WidgetTester tester,
  ) async {
    final StreamController<List<OffreCommune>> flux =
        StreamController<List<OffreCommune>>();
    addTearDown(flux.close);
    await _monter(tester, _surcharges(offres: () => flux.stream));

    expect(find.byType(Skeleton), findsWidgets);
    expect(find.text(t.enseignant.ficheGroupe.introuvable), findsNothing);
  });

  testWidgets('content, seance assuree : la Classe, la phrase, la seance et '
      'ses eleves ; ni revue ni fiche d eleve', (WidgetTester tester) async {
    await _monter(
      tester,
      _surcharges(offres: () => _une(EtatOffreCommune.priseParMoi)),
    );

    expect(find.text(t.enseignant.ficheGroupe.introuvable), findsNothing);
    expect(find.text('Ibrahim'), findsOneWidget);
    expect(find.text(t.enseignant.classes.remplacement), findsOneWidget);
    expect(
      find.text(t.enseignant.ficheGroupe.remplacant.confirme),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('remplacement-panneau-s1')),
      findsOneWidget,
    );
    expect(find.text('Khadija'), findsOneWidget);
    expect(find.text('Yanis'), findsOneWidget);
    expect(find.text(t.enseignant.ficheGroupe.revue), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('fiche-remplacant-repondre')),
      findsNothing,
    );
  });

  testWidgets('content, seance proposee : ce que montre la carte, sans les '
      'eleves, et le chemin vers Remplacements', (WidgetTester tester) async {
    await _monter(
      tester,
      _surcharges(offres: () => _une(EtatOffreCommune.ouverte)),
    );

    expect(
      find.text(t.enseignant.ficheGroupe.remplacant.proposee),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('remplacement-panneau-s1')),
      findsOneWidget,
    );
    expect(find.text('Khadija'), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('fiche-remplacant-repondre')),
      findsOneWidget,
    );
    expect(find.text(t.enseignant.ficheGroupe.introuvable), findsNothing);
  });

  testWidgets('content, pret ou en preparation : la phrase de Remplacements', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      _surcharges(offres: () => _une(EtatOffreCommune.pretParMoi)),
    );
    expect(find.text(t.enseignant.remplacements.pretPhrase), findsOneWidget);
    expect(find.text('Khadija'), findsNothing);
  });

  testWidgets('empty : aucune offre pour cette Classe, l etat d avant', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      _surcharges(
        offres: () => Stream<List<OffreCommune>>.value(<OffreCommune>[
          OffreCommune(
            offre: _offre(),
            etat: EtatOffreCommune.priseParUnCollegue,
          ),
        ]),
      ),
    );
    expect(find.text(t.enseignant.ficheGroupe.introuvable), findsOneWidget);
    expect(find.text('Khadija'), findsNothing);
  });

  testWidgets('error : une phrase, et Reessayer relit vraiment', (
    WidgetTester tester,
  ) async {
    int lectures = 0;
    await _monter(
      tester,
      _surcharges(
        offres: () {
          lectures++;
          return lectures == 1
              ? Stream<List<OffreCommune>>.error(StateError('lecture coupee'))
              : _une(EtatOffreCommune.priseParMoi);
        },
      ),
    );
    expect(find.text(t.enseignant.ficheGroupe.erreur), findsOneWidget);
    expect(find.text(t.enseignant.ficheGroupe.introuvable), findsNothing);

    await tester.tap(find.text(t.commun.reessayer));
    await stabiliser(tester);
    expect(
      find.text(t.enseignant.ficheGroupe.remplacant.confirme),
      findsOneWidget,
    );
  });

  testWidgets('offline : le bandeau seul, la seance reste lisible', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      _surcharges(
        offres: () => _une(EtatOffreCommune.priseParMoi),
        horsLigne: true,
      ),
    );
    expectHorsLigneUneFois();
    expect(
      find.text(t.enseignant.ficheGroupe.remplacant.confirme),
      findsOneWidget,
    );
  });

  testWidgets('1440 : deux colonnes, la seance au debut, les eleves a la fin', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      _surcharges(offres: () => _une(EtatOffreCommune.priseParMoi)),
      taille: const Size(1440, 900),
    );
    final Rect panneau = tester.getRect(
      find.byKey(const ValueKey<String>('remplacement-panneau-s1')),
    );
    final Rect eleve = tester.getRect(find.text('Khadija'));
    // Jamais une colonne de telephone etiree sur toute la largeur.
    expect(panneau.width, lessThan(1000));
    expect(eleve.left, greaterThan(panneau.right));
  });

  testWidgets('arabe : la Classe et la phrase, de droite a gauche', (
    WidgetTester tester,
  ) async {
    await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
    await _monter(
      tester,
      _surcharges(offres: () => _une(EtatOffreCommune.priseParMoi)),
    );
    expect(
      find.text(t.enseignant.ficheGroupe.remplacant.confirme),
      findsOneWidget,
    );
    expect(
      Directionality.of(
        tester.element(
          find.byKey(const ValueKey<String>('fiche-remplacant-phrase')),
        ),
      ),
      TextDirection.rtl,
    );
  });

  group('Captures H23', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      for (final (String, Size, double) vue in <(String, Size, double)>[
        ('390', const Size(390, 844), 3),
        ('1440', const Size(1440, 900), 1),
      ]) {
        for (final (String, EtatOffreCommune) cas
            in <(String, EtatOffreCommune)>[
              ('assuree', EtatOffreCommune.priseParMoi),
              ('proposee', EtatOffreCommune.ouverte),
            ]) {
          testWidgets('h23-fiche-${cas.$1}-${vue.$1}-${langue.languageCode}', (
            WidgetTester tester,
          ) async {
            await tester.runAsync(() => LocaleSettings.setLocale(langue));
            fixerVueCapture(tester, vue.$2, vue.$3);
            await tester.pumpWidget(
              hoteCapture(
                const FicheGroupePage(groupeId: _classe),
                surcharges: _surcharges(offres: () => _une(cas.$2)),
              ),
            );
            await stabiliser(tester);
            await capturer(
              tester,
              'h23-fiche-${cas.$1}-${vue.$1}-${langue.languageCode}',
            );
          });
        }
      }
    }
  });
}
