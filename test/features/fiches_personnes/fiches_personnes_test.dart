// Les fiches de personnes sous l'habillage commun (PAPIERS, 02/01/2027) :
// ce qu'elles disent et taisent, le compte rendu des manquees, et, avec
// CAPTURE_DIR, les pages et le PDF reels. Toutes les donnees sont fictives.

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/fiche_eleve_direction.dart';
import 'package:rewayah_academy/core/capacites/port_partage_pedagogique.dart';
import 'package:rewayah_academy/core/documents/ecrivain_pdf.dart';
import 'package:rewayah_academy/core/documents/habillage_papier.dart';
import 'package:rewayah_academy/core/documents/rendu_hors_ecran.dart';
import 'package:rewayah_academy/core/documents/service_papier.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/fiches_personnes/port_fiche_enseignant.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_eleves_familles.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_personnes.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_eleves.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/tc_horloge/creneau_chez_moi.dart';
import 'package:rewayah_academy/core/tc_horloge/fuseaux_interlocuteurs.dart';
import 'package:rewayah_academy/core/tc_horloge/port_interlocuteurs.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/exporter/dessin_semaine.dart';
import 'package:rewayah_academy/features/exporter/exporter.dart';
import 'package:rewayah_academy/features/fiches_personnes/imprimer_fiches.dart';
import 'package:rewayah_academy/features/fiches_personnes/lecture_fiches.dart';
import 'package:rewayah_academy/features/fiches_personnes/modele_fiche.dart';
import 'package:rewayah_academy/features/semaine/modele_semaine.dart';

import '../../capture/outil_capture.dart';
import '../fiche_partage/fiche_partage_test.dart' show direction;

final DateTime _maintenant = DateTime.utc(2027, 1, 2, 10);

class _Fiches extends Fake implements PortFicheEleveDirection {
  _Fiches(this.fiche);

  final FicheEleveDirection? fiche;

  @override
  Future<FicheEleveDirection?> lire(String eleveId) async =>
      eleveId == 'inconnu' ? null : fiche;
}

class _Eleves extends Fake implements PortEleves {
  @override
  Future<DossierEleve?> dossier(String eleveId) async => const DossierEleve(
    phase: PhaseEleve.enClasse,
    signaux: <SignalEleve>[],
    journal: <LigneJournal>[],
    anneeNaissance: 2018,
    fuseau: 'Europe/Paris',
  );
}

class _Cahiers extends Fake implements PortPartagePedagogique {
  @override
  Future<List<LigneCompteRendu>> comptesRendusEleve({
    required String classeId,
    required String eleveId,
  }) async => <LigneCompteRendu>[
    LigneCompteRendu(
      seanceId: 's1',
      seanceLe: DateTime.utc(2026, 12, 10),
      etat: EtatDiffusion.values.first,
    ),
  ];

  @override
  Future<CompteRenduFamille> compteRenduFamille({
    required String seanceId,
    required String eleveId,
  }) async => const CompteRenduFamille(
    etat: EtatCompteRendu.partage,
    travaille: 'Sourate An-Naba, versets 1 à 16',
    aRenforcer: <String>['La lettre Qaf'],
    aPreparer: <String>['Versets 17 à 20'],
  );
}

class _Fuseaux implements PortFuseauVu {
  static const Map<String, int> _h = <String, int>{
    'Asia/Riyadh': 3,
    'Europe/Paris': 1,
    'Africa/Conakry': 0,
  };

  @override
  Future<FuseauVu?> lire(String fuseau) async => _h[fuseau] == null
      ? null
      : FuseauVu(
          fuseau: fuseau,
          decalage: Duration(hours: _h[fuseau]!),
        );
}

class _Interlocuteurs implements PortInterlocuteurs {
  @override
  Future<InterlocuteursClasse?> lire(String groupeId) async =>
      InterlocuteursClasse(
        maintenantServeur: _maintenant,
        familles: const <FamillesDuFuseau>[],
        enseignant: const EnseignantInterlocuteur(
          prenom: 'Salma',
          remplacant: false,
          fuseauDeLaClasse: false,
          fuseau: FuseauVu(fuseau: 'Africa/Conakry', decalage: Duration.zero),
        ),
      );
}

class _Enseignants implements PortFicheEnseignant {
  _Enseignants({this.nom = 'Diallo', this.classes = 2});

  final String nom;
  final int classes;

  @override
  Future<DonneesEnseignant?> lire(String id) async => id == 'sans'
      ? null
      : DonneesEnseignant(
          profilId: 'p1',
          reference: 'CAND-27-0001',
          prenom: 'Salma',
          nom: nom,
          genre: 'female',
          fuseau: 'Africa/Conakry',
          mot: 'J’aime voir un enfant lire sa première ligne tout seul.',
          paysOrigine: 'GN',
          paysResidence: 'GN',
          langues: const <String>['francais', 'ar'],
          memorisation: 'coran_entier',
          riwayat: const <String>['hafs'],
          classes: <ClasseEnseignant>[
            for (int i = 0; i < classes; i++)
              (
                id: 'c$i',
                libelle: 'Classe fictive ${i + 1}',
                fuseau: 'Asia/Riyadh',
                eleves: 3,
                creneaux: <CreneauEnseignant>[
                  (jour: 1 + i, heure: 18, minute: 30, duree: 60),
                  (jour: 4 + i, heure: 18, minute: 30, duree: 60),
                ],
              ),
          ],
        );
}

List<Override> _surcharges({
  FicheEleveDirection? fiche,
  PortFicheEnseignant? enseignants,
}) => <Override>[
  portFicheEleveDirectionProvider.overrideWithValue(
    _Fiches(fiche ?? direction()),
  ),
  portElevesProvider.overrideWithValue(_Eleves()),
  portPartagePedagogiqueProvider.overrideWithValue(_Cahiers()),
  portFuseauVuProvider.overrideWithValue(_Fuseaux()),
  portInterlocuteursProvider.overrideWithValue(_Interlocuteurs()),
  portFicheEnseignantProvider.overrideWithValue(enseignants ?? _Enseignants()),
];

Future<WidgetRef> _ref(WidgetTester tester, List<Override> s) async {
  late WidgetRef lu;
  await tester.pumpWidget(
    ProviderScope(
      overrides: s,
      child: Consumer(
        builder: (BuildContext _, WidgetRef ref, Widget? _) {
          lu = ref;
          return const SizedBox.shrink();
        },
      ),
    ),
  );
  return lu;
}

/// Les pages peintes comme l'application les peint, en PNG et en un PDF.
Future<void> _capturer(
  WidgetTester tester,
  String nom,
  List<FichePersonne> fiches, {
  String? signataire,
}) async {
  await tester.runAsync(() async {
    final List<PagePdf> pages = <PagePdf>[];
    for (final (int i, FichePersonne f) in fiches.indexed) {
      final PagePeinte p = await peindrePageHorsEcran(
        pageFiche(f, date: _maintenant, signataire: signataire),
        taille: formatPapier.taille,
        echelle: formatPapier.echellePour(200),
        sens: TextDirection.ltr,
      );
      File('$dossierCapture/$nom-${i + 1}.png')
          .writeAsBytesSync(await p.enPng());
      pages.add(
        PagePdf(
          largeurMm: formatPapier.largeurMm,
          hauteurMm: formatPapier.hauteurMm,
          largeur: p.largeur,
          hauteur: p.hauteur,
          rvb: await p.enRvb(),
        ),
      );
      p.fermer();
    }
    final Uint8List pdf = await ecrirePdf(
      pages: pages,
      titre: nom,
      langue: LocaleSettings.currentLocale.languageCode,
      creeLe: _maintenant,
    );
    File('$dossierCapture/$nom.pdf').writeAsBytesSync(pdf);
  });
}

Future<ui.Image> _photo(WidgetTester tester) async =>
    (await tester.runAsync(() async {
      final ui.PictureRecorder r = ui.PictureRecorder();
      Canvas(r)
        ..drawRect(
          const Rect.fromLTWH(0, 0, 170, 206),
          Paint()..color = const Color(0xFFDCCAFD),
        )
        ..drawCircle(
          const Offset(85, 80),
          38,
          Paint()..color = const Color(0xFF8A5A3C),
        )
        ..drawOval(
          const Rect.fromLTWH(20, 128, 130, 160),
          Paint()..color = const Color(0xFF6538E4),
        );
      return r.endRecording().toImage(170, 206);
    }))!;

void main() {
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  testWidgets('la fiche d\'un enfant dit les deux heures et aucun argent', (
    WidgetTester tester,
  ) async {
    final WidgetRef ref = await _ref(tester, _surcharges());
    final FichePersonne f = (await lireFicheEleve(
      ref,
      'e1',
      maintenant: _maintenant,
    ))();
    expect(f.nom, 'Maryam Fictivenom');
    // 18:30 a La Mecque : 16:30 a Paris, 15:30 a Conakry.
    expect(f.cours.first.heure, '16\u00A0h\u00A030');
    expect(f.cours.first.autreHeure, '15\u00A0h\u00A030');
    final Iterable<String> tout = <String>[
      for (final BlocFaits b in f.blocs)
        for (final (String k, String v) in b.lignes) '$k $v',
    ];
    expect(tout.join(' '), isNot(contains(t.papiers.fiche.paiement)));
    expect(tout.join(' '), isNot(contains('+33')));
    expect(tout.join(' '), isNot(contains('@')));
  });

  testWidgets('un dossier absent et un enseignant sans compte sont refuses', (
    WidgetTester tester,
  ) async {
    final WidgetRef ref = await _ref(tester, _surcharges());
    await expectLater(
      lireFicheEleve(ref, 'inconnu', maintenant: _maintenant),
      throwsA(
        isA<RefusImpression>().having(
          (RefusImpression r) => r.raison,
          'raison',
          RaisonRefus.introuvable,
        ),
      ),
    );
    await expectLater(
      lireFicheEnseignant(ref, 'sans', maintenant: _maintenant),
      throwsA(
        isA<RefusImpression>().having(
          (RefusImpression r) => r.raison,
          'raison',
          RaisonRefus.sansCompte,
        ),
      ),
    );
  });

  testWidgets('la feuille Exporter nomme qui n\'a pas pu etre fait', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: _surcharges(),
        child: TranslationProvider(
          child: MaterialApp(
            theme: AppTheme.pour(InterfaceMode.values.first, Brightness.light),
            home: const Scaffold(
              body: SingleChildScrollView(
                child: FeuilleExporter(
                  sujet: SujetExport.enseignant,
                  ids: <String>['sans'],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey<String>('exporter-voir')));
    await tester.pumpAndSettle();
    expect(find.text(t.papiers.impression.aucune), findsOneWidget);
    expect(
      find.textContaining(t.papiers.impression.raison.sansCompte),
      findsOneWidget,
    );
    // Un geste qui ne marche pas n'est pas montre.
    expect(
      find.byKey(const ValueKey<String>('exporter-envoyer')),
      findsNothing,
    );
  });

  testWidgets('votre enseignant et votre nouvel eleve : aucun contact', (
    WidgetTester tester,
  ) async {
    final WidgetRef ref = await _ref(tester, _surcharges());
    final FichePersonne n = (await lireNouvelEleve(
      ref,
      'e1',
      maintenant: _maintenant,
    ))();
    expect(n.nom, 'Maryam');
    // L'heure de l'enseignant en grand.
    expect(n.cours.first.heure, '15\u00A0h\u00A030');
    final String tout = <String>[
      for (final BlocFaits b in n.blocs)
        for (final (String k, String v) in b.lignes) '$k $v',
    ].join(' ');
    expect(tout, isNot(contains('RA-26')));
    expect(tout, isNot(contains('Fictivenom')));
    final FichePersonne v = (await lireVotreEnseignant(
      ref,
      'e1',
      maintenant: _maintenant,
    ))();
    expect(v.nom, 'Enseignantprenom');
    expect(v.cours.first.heure, '16\u00A0h\u00A030');
  });

  testWidgets(
    'la feuille peint dans la langue choisie, l\'ecran garde la sienne',
    (WidgetTester tester) async {
      final List<AppLocale> peintes = <AppLocale>[];
      await tester.runAsync(() => AppLocale.ar.build());
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            peindrePageProvider.overrideWithValue((
              Widget page, {
              required Size taille,
              required double echelle,
              required TextDirection sens,
            }) async {
              peintes.add(LocaleSettings.currentLocale);
              throw StateError('pas de rendu en essai');
            }),
          ],
          child: TranslationProvider(
            child: MaterialApp(
              theme: AppTheme.pour(
                InterfaceMode.values.first,
                Brightness.light,
              ),
              home: Scaffold(
                body: SingleChildScrollView(
                  child: FeuilleExporter(
                    sujet: SujetExport.eleve,
                    ids: const <String>[],
                    papiers: <PapierPret>[
                      PapierPret(
                        cle: 'essai',
                        nom: (Traductions l) => l.exporter.papier.emploi,
                        service: ServicePapier.planification,
                        preparer: () async => <Widget Function()>[
                          () => const SizedBox.shrink(),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('exporter-langue-ar')),
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey<String>('exporter-voir')));
      for (int n = 0; n < 5; n++) {
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(peintes, <AppLocale>[AppLocale.ar]);
      expect(LocaleSettings.currentLocale, AppLocale.fr);
    },
  );

  group('captures', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);

    for (final AppLocale langue in AppLocale.values) {
      testWidgets('eleve et enseignant ${langue.languageCode}', (
        WidgetTester tester,
      ) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        final WidgetRef ref = await _ref(tester, _surcharges());
        final FichePersonne e = (await lireFicheEleve(
          ref,
          'e1',
          maintenant: _maintenant,
        ))();
        final FichePersonne p = (await lireFicheEnseignant(
          ref,
          'a',
          maintenant: _maintenant,
        ))();
        final ui.Image photo = await _photo(tester);
        await _capturer(
          tester,
          'fiches-${langue.languageCode}',
          <FichePersonne>[
            e,
            FichePersonne(
              service: p.service,
              nom: p.nom,
              etiquette: p.etiquette,
              photo: photo,
              ouverture: p.ouverture,
              sousOuverture: p.sousOuverture,
              blocs: p.blocs,
              suivi: p.suivi,
              titreCours: p.titreCours,
              cours: p.cours,
            ),
          ],
        );
      });
    }

    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      testWidgets('emploi du temps ${langue.languageCode}', (
        WidgetTester tester,
      ) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        Semaine semaine() => composerSemaine(
          titre: t.semaine.titre,
          maintenant: _maintenant,
          lignes: <LigneSemaine>[
            for (int j = 0; j < 5; j++)
              LigneSemaine(
                id: '$j',
                debut: _maintenant.add(Duration(days: j, hours: 7)),
                fin: _maintenant.add(Duration(days: j, hours: 8)),
                titre: j.isEven ? 'Maryam' : 'Adam',
                detail: 'Sayyida Salma',
                ailleurs: const <String>['18 h chez Salma'],
              ),
          ],
        );
        final List<Widget Function()> pages = pagesSemaine(
          semaine,
          titre: () => t.semaine.titre,
          service: ServicePapier.planification,
          date: _maintenant,
        );
        await tester.runAsync(() async {
          for (final (int i, Widget Function() page) in pages.indexed) {
            final PagePeinte p = await peindrePageHorsEcran(
              page(),
              taille: formatPapier.taille,
              echelle: formatPapier.echellePour(100),
              sens: TextDirection.ltr,
            );
            File('$dossierCapture/emploi-${langue.languageCode}-${i + 1}.png')
                .writeAsBytesSync(await p.enPng());
            p.fermer();
          }
        });
      });
    }

    testWidgets('noms tres longs et donnees absentes', (
      WidgetTester tester,
    ) async {
      final WidgetRef ref = await _ref(
        tester,
        _surcharges(
          fiche: direction(
            prenom: 'Abdourahmane-Mouhamadou-Alimou Ibrahima-Sadio',
            classe: false,
            seances: 0,
          ),
          enseignants: _Enseignants(
            nom: 'Fictivement-Tres-Long-Nom-De-Famille Barry Sow',
            classes: 0,
          ),
        ),
      );
      await _capturer(tester, 'extremes', <FichePersonne>[
        (await lireFicheEleve(ref, 'e1', maintenant: _maintenant))(),
        (await lireFicheEnseignant(ref, 'a', maintenant: _maintenant))(),
      ], signataire: 'Signataire Fictif');
    });
  });
}
