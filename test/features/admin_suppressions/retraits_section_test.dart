// SUPPRIMER-bis : Personnes > Suppressions, section « Comptes supprimes ».
// Une ligne par compte, vingt a la fois avec leur nombre, un filtre d'etat ; le
// dossier ouvert, « Restaurer » rendu seulement quand le serveur le permet, les
// classes a reprendre, les etats vide, erreur, refus et indisponible. 390 et
// 1440, un seul bouton plein au plus.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/admin/personnes_modifiees.dart';
import 'package:rewayah_academy/core/capacites/permission_insuffisante.dart';
import 'package:rewayah_academy/core/capacites/port_retraits_comptes.dart';
import 'package:rewayah_academy/core/capacites/port_suppressions_admin.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/fraicheur/avis_flottant.dart';
import 'package:rewayah_academy/core/fraicheur/ecran_garde.dart';
import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/i18n/identifiant_insecable.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/core/widgets/champ_date.dart'
    show horlogeFormulairesProvider;
import 'package:rewayah_academy/features/admin_suppressions/retraits_section.dart';
import 'package:rewayah_academy/features/admin_suppressions/suppressions_page.dart';

import '../../support/garde_interface.dart';
import '../../support/harnais.dart' show attendreAvisEchec;
import '../../support/listes_par_pages.dart';
import '../../support/monter_recrutement.dart';
import '../../support/navigateur_simule.dart';
import '../../support/relecture_ratee.dart' show epuiserLesRelances;

class _Demandes implements PortSuppressionsAdmin {
  @override
  Future<PageAvecAttente<DemandeSuppressionAdmin>> lister({
    String? curseur,
  }) async => PageAvecAttente<DemandeSuppressionAdmin>(
    const PageCurseur<DemandeSuppressionAdmin>.vide(),
    attendent: 0,
  );

  @override
  Future<ResultatTraitementSuppression> traiter(String id) async =>
      ResultatTraitementSuppression.traitee;
}

RetraitCompte _r(
  String id, {
  String nom = 'Awa Bah',
  bool restaurable = true,
  DateTime? anonymise,
  DateTime? restaure,
  SourceRetrait source = SourceRetrait.direction,
}) => RetraitCompte(
  retraitId: 'r-$id',
  profilId: 'p-$id',
  matricule: 'RA-26-4817',
  nom: nom,
  role: AppRole.student,
  source: source,
  retireLe: DateTime(2026, 11, 3, 10),
  anonymiserLe: DateTime(2026, 12, 3, 10),
  anonymiseLe: anonymise,
  restaureLe: restaure,
  restaurable: restaurable,
);

class _Port implements PortRetraitsComptes {
  _Port(this.comptes);

  /// Les comptes, par etat.
  Map<EtatRetraits, List<RetraitCompte>> comptes;
  Object? erreur;
  List<ResultatRestauration> Function(List<String>)? restauration;
  Object? erreurRestauration;

  /// La restauration attend qu'elle se termine.
  Completer<void>? attente;
  final List<(EtatRetraits, String?)> lectures = <(EtatRetraits, String?)>[];
  final List<List<String>> restaurations = <List<String>>[];

  @override
  Future<PageCurseur<RetraitCompte>> lister({
    EtatRetraits etat = EtatRetraits.enCours,
    String? curseur,
  }) async {
    lectures.add((etat, curseur));
    if (erreur case final Object e) {
      return Future<PageCurseur<RetraitCompte>>.error(e);
    }
    return pageDe<RetraitCompte>(
      comptes[etat] ?? <RetraitCompte>[],
      curseur: curseur,
    );
  }

  @override
  Future<List<ResultatRestauration>> restaurer(List<String> ids) async {
    restaurations.add(ids);
    await attente?.future;
    if (erreurRestauration case final Object e) {
      return Future<List<ResultatRestauration>>.error(e);
    }
    return restauration!(ids);
  }

  @override
  Future<List<ResultatRetrait>> retirer(
    List<String> ids, {
    String? motif,
    bool anonymiserMaintenant = false,
  }) => throw UnimplementedError();

  @override
  Future<ResultatSuppressionEnfant> supprimerProfilEnfant(String eleveId) =>
      throw UnimplementedError();
}

Future<void> _monter(
  WidgetTester tester,
  _Port port, {
  double largeur = 390,
  bool horsLigne = false,
  ReseauQuiSeCoupe? reseau,
  String? depart,
  List<Override> plus = const <Override>[],
}) async {
  await monterRecrutement(
    tester,
    chemin: '/admin/personnes/suppressions',
    ecran: (_) => const SuppressionsPage(),
    depart: depart,
    autres: <String>[
      '/admin/personnes/dossiers',
      '/admin/personnes/comptes',
      '/admin/personnes/invitations',
      '/admin/personnes/reprises',
      '/admin/personnes/import',
    ],
    surcharges: <Override>[
      horlogeFormulairesProvider.overrideWithValue(
        () => DateTime(2026, 11, 20),
      ),
      portSuppressionsAdminProvider.overrideWithValue(_Demandes()),
      portRetraitsComptesProvider.overrideWithValue(port),
      ...plus,
    ],
    horsLigne: horsLigne,
    reseau: reseau,
    largeur: largeur,
    avis: true,
  );
  if (depart != null) {
    GoRouter.of(tester.element(find.text('temoin:$depart')))
        .go('/admin/personnes/suppressions');
  }
  await laisser(tester);
  await tester.tap(find.text('Comptes supprimés'));
  await laisser(tester);
}

Finder _ligne(String id) => find.byKey(RetraitsSection.ligneKey('r-$id'));

Finder _dansLaLigne(String id, String texte) =>
    find.descendant(of: _ligne(id), matching: find.textContaining(texte));

final Finder _restaurer = find.byKey(RetraitsSection.restaurerKey('r-a'));

Future<void> _taper(WidgetTester tester, Finder cible) async {
  await tester.ensureVisible(cible);
  await tester.pump();
  await tester.tap(cible);
  await laisser(tester);
}

List<ResultatRestauration> _restaures(List<String> ids, {int classes = 0}) =>
    <ResultatRestauration>[
      for (final String id in ids)
        ResultatRestauration(id: id, restaure: true, classesQuittees: classes),
    ];

void main() {
  final a = t.admin.suppressions.retraits;

  testWidgets('une ligne par compte : la personne, son role, le jour, l etat ; '
      'aucun geste', (tester) async {
    await _monter(
      tester,
      _Port(<EtatRetraits, List<RetraitCompte>>{
        EtatRetraits.enCours: <RetraitCompte>[_r('a'), _r('b', nom: 'Sara Ba')],
      }),
    );
    expect(_dansLaLigne('a', 'Awa Bah'), findsOneWidget);
    expect(
      _dansLaLigne('a', '${t.admin.comptes.roleEleve} · 3 nov.'),
      findsOneWidget,
    );
    expect(_dansLaLigne('a', a.etat.supprime), findsOneWidget);
    expect(trancheMontree(tester), '1-2 sur 2');
    expect(find.textContaining('Restaurer le compte'), findsNothing);
  });

  testWidgets('vingt comptes a la fois, leur nombre ; ouvrir un compte de la '
      'page 2 et revenir, par la fleche, le telephone ou le navigateur : la '
      'page 2, sans relire', (tester) async {
    final NavigateurSimule navigateur = NavigateurSimule.avecFeuilles(tester);
    final _Port port = _Port(<EtatRetraits, List<RetraitCompte>>{
      EtatRetraits.enCours: <RetraitCompte>[
        for (int i = 1; i <= 45; i++) _r('$i', nom: 'Compte $i'),
      ],
    });
    await _monter(tester, port, depart: '/admin/personnes/comptes');
    expect(trancheMontree(tester), '1-20 sur 45');
    expect(_ligne('20'), findsOneWidget);
    expect(_ligne('21'), findsNothing);
    await _taper(tester, pageSuivante);
    expect(trancheMontree(tester), '21-40 sur 45');
    expect(_ligne('20'), findsNothing);
    final int lectures = port.lectures.length;
    for (final Future<void> Function() revenir in <Future<void> Function()>[
      () => revenirALaListe(tester),
      tester.binding.handlePopRoute,
      navigateur.retour,
    ]) {
      await _taper(tester, _ligne('38'));
      expect(find.text(a.par), findsOneWidget);
      await revenir();
      await laisser(tester);
      expect(trancheMontree(tester), '21-40 sur 45');
      expect(_ligne('38'), findsOneWidget);
    }
    expect(port.lectures.length, lectures);
  });

  for (final double largeur in <double>[390, 1440]) {
    testWidgets('$largeur : restaurer dit les classes a reprendre', (
      tester,
    ) async {
      final _Port port = _Port(<EtatRetraits, List<RetraitCompte>>{
        EtatRetraits.enCours: <RetraitCompte>[_r('a')],
      })..restauration = (List<String> ids) => _restaures(ids, classes: 2);
      await _monter(tester, port, largeur: largeur);
      expect(
        find.textContaining('sans remettre l\'élève dans ses classes'),
        findsOneWidget,
      );
      await _taper(tester, _ligne('a'));
      expect(_restaurer, findsOneWidget);
      expect(find.text("Restaurer le compte d'Awa Bah"), findsOneWidget);
      verifierUnSeulBoutonPlein(tester);
      port.comptes = <EtatRetraits, List<RetraitCompte>>{};
      await _taper(tester, _restaurer);
      expect(port.restaurations.single, <String>['p-a']);
      expect(
        avisEnHaut(
          "Le compte d'Awa Bah est restauré. La personne peut se reconnecter.",
        ),
        findsOneWidget,
      );
      // Le dossier garde ce qui reste a faire, le message parti.
      await tester.pump(AppMouvement.avisMaintien);
      await tester.pumpAndSettle();
      expect(find.byType(AvisFlottant), findsNothing);
      expect(find.text(a.etat.restaure), findsOneWidget);
      expect(find.text(a.classesTitre), findsOneWidget);
      expect(find.textContaining('Il avait quitté 2 classes'), findsOneWidget);
      expect(_restaurer, findsNothing);
      // La liste est relue apres le geste ; le compte n'y est plus.
      expect(port.lectures.length, 2);
      // Les autres listes de personnes (Comptes d'abord) sont relues.
      expect(
        ProviderScope.containerOf(tester.element(find.byType(SuppressionsPage)))
            .read(personnesModifieesProvider),
        1,
      );
      await revenirALaListe(tester);
      expect(find.text('Aucun compte supprimé en cours.'), findsOneWidget);
    });
  }

  testWidgets('le reseau se coupe pendant une restauration : non confirmee, '
      'jamais « rien n est parti »', (tester) async {
    final ReseauQuiSeCoupe reseau = ReseauQuiSeCoupe();
    final _Port port =
        _Port(<EtatRetraits, List<RetraitCompte>>{
            EtatRetraits.enCours: <RetraitCompte>[_r('a')],
          })
          ..attente = Completer<void>()
          ..erreurRestauration = Exception('coupure');
    await _monter(tester, port, reseau: reseau);
    await _taper(tester, _ligne('a'));
    await _taper(tester, _restaurer);
    reseau.couper();
    port.attente!.complete();
    await laisser(tester);
    attendreAvisEchec(tester, a.refus.erreur);
    expect(find.text(t.admin.suppressions.horsLigne), findsNothing);
    expect(_ligne('a'), findsOneWidget);
  });

  testWidgets('restaure, mais la relecture rate : la ligne dit quand meme '
      '« Restauré » ; sans classe quittee, rien a reprendre', (tester) async {
    final _Port port = _Port(<EtatRetraits, List<RetraitCompte>>{
      EtatRetraits.enCours: <RetraitCompte>[_r('a')],
    })..restauration = _restaures;
    await _monter(tester, port);
    await _taper(tester, _ligne('a'));
    port.erreur = Exception('panne');
    await _taper(tester, _restaurer);
    expect(port.lectures.length, 2);
    expect(find.text(a.classesTitre), findsNothing);
    await revenirALaListe(tester);
    expect(_dansLaLigne('a', a.etat.restaure), findsOneWidget);
  });

  // Le compte n'est plus tel qu'on le voyait : la liste relue dit ou il en est.
  for (final (String nom, RaisonRefusRetrait? raison, String phrase)
      in <(String, RaisonRefusRetrait?, String)>[
        (
          'plus supprime',
          RaisonRefusRetrait.aucunRetrait,
          a.refus.aucunRetrait,
        ),
        (
          'deja anonymise',
          RaisonRefusRetrait.dejaAnonymise,
          a.refus.dejaAnonymise,
        ),
        (
          'etat d avant inconnu',
          RaisonRefusRetrait.etatAvantInconnu,
          a.refus.etatAvantInconnu,
        ),
        ('reponse perdue', null, a.refus.erreur),
      ]) {
    testWidgets('restauration, $nom : retour a la liste relue, avec la '
        'phrase', (tester) async {
      final _Port port = _Port(<EtatRetraits, List<RetraitCompte>>{
        EtatRetraits.enCours: <RetraitCompte>[_r('a')],
      });
      if (raison == null) {
        port.erreurRestauration = Exception('coupure');
      } else {
        port.restauration = (List<String> ids) => <ResultatRestauration>[
          ResultatRestauration(id: ids.single, restaure: false, raison: raison),
        ];
      }
      await _monter(tester, port);
      await _taper(tester, _ligne('a'));
      await _taper(tester, _restaurer);
      attendreAvisEchec(tester, phrase);
      expect(port.lectures.length, 2);
      expect(_dansLaLigne('a', a.etat.supprime), findsOneWidget);
    });
  }

  testWidgets('restauration sans reponse, et la liste ne se relit plus : elle '
      'dit l heure ou elle a ete lue', (tester) async {
    final _Port port = _Port(<EtatRetraits, List<RetraitCompte>>{
      EtatRetraits.enCours: <RetraitCompte>[_r('a')],
    })..erreurRestauration = Exception('coupure');
    await _monter(tester, port);
    await _taper(tester, _ligne('a'));
    expect(find.byKey(LectureAncienne.cle), findsNothing);
    port.erreur = TimeoutException('panne');
    await _taper(tester, _restaurer);
    await epuiserLesRelances(tester);
    attendreAvisEchec(tester, a.refus.erreur);
    expect(find.byKey(LectureAncienne.cle), findsOneWidget);
  });

  for (final (String nom, bool horsLigne, String phrase)
      in <(String, bool, String)>[
        ('droit refuse', false, t.admin.suppressions.refuse),
        ('hors ligne, rien ne part', true, t.admin.suppressions.horsLigne),
      ]) {
    testWidgets('restauration, $nom : le dossier reste ouvert', (tester) async {
      final _Port port = _Port(<EtatRetraits, List<RetraitCompte>>{
        EtatRetraits.enCours: <RetraitCompte>[_r('a')],
      })..erreurRestauration = const PermissionInsuffisante('SUPPRIMER');
      await _monter(tester, port, horsLigne: horsLigne);
      await _taper(tester, _ligne('a'));
      await _taper(tester, _restaurer);
      attendreAvisEchec(tester, phrase);
      expect(port.restaurations.length, horsLigne ? 0 : 1);
      expect(_restaurer, findsOneWidget);
    });
  }

  testWidgets(
    'deux appuis dans le meme instant : une seule restauration part',
    (tester) async {
      final _Port port = _Port(<EtatRetraits, List<RetraitCompte>>{
        EtatRetraits.enCours: <RetraitCompte>[_r('a')],
      })..attente = Completer<void>();
      port.restauration = (List<String> ids) => <ResultatRestauration>[
        ResultatRestauration(id: ids.single, restaure: true),
      ];
      await _monter(tester, port);
      await _taper(tester, _ligne('a'));
      final Finder geste = find.byKey(RetraitsSection.restaurerKey('r-a'));
      await tester.ensureVisible(geste);
      await tester.pump();
      await tester.tap(geste);
      await tester.tap(geste);
      await laisser(tester);
      expect(port.restaurations, hasLength(1));
      port.attente!.complete();
      await laisser(tester);
    },
  );

  testWidgets('ouvrir un autre compte pendant la restauration : il reste '
      'ouvert', (tester) async {
    final _Port port =
        _Port(<EtatRetraits, List<RetraitCompte>>{
            EtatRetraits.enCours: <RetraitCompte>[
              _r('a'),
              _r('b', nom: 'Sara Ba'),
            ],
          })
          ..restauration = _restaures
          ..attente = Completer<void>();
    await _monter(tester, port);
    await _taper(tester, _ligne('a'));
    await _taper(tester, _restaurer);
    expect(tester.widget<ActionPrincipale>(_restaurer).enCours, isTrue);
    await revenirALaListe(tester);
    await _taper(tester, _ligne('b'));
    port
      ..comptes = <EtatRetraits, List<RetraitCompte>>{
        EtatRetraits.enCours: <RetraitCompte>[_r('b', nom: 'Sara Ba')],
      }
      ..attente!.complete();
    await laisser(tester);
    expect(find.text('Restaurer le compte de Sara Ba'), findsOneWidget);
    expect(find.text(a.etat.supprime), findsOneWidget);
    await revenirALaListe(tester);
    expect(_ligne('a'), findsNothing);
    expect(trancheMontree(tester), '1-1 sur 1');
  });

  testWidgets('un retrait non restaurable dit pourquoi, sans bouton', (
    tester,
  ) async {
    await _monter(
      tester,
      _Port(<EtatRetraits, List<RetraitCompte>>{
        EtatRetraits.enCours: <RetraitCompte>[_r('a', restaurable: false)],
      }),
    );
    await _taper(tester, _ligne('a'));
    expect(_restaurer, findsNothing);
    expect(
      find.textContaining('Il ne peut pas être restauré ici'),
      findsOneWidget,
    );
  });

  testWidgets('changer de filtre depuis la page 2 repart de la premiere', (
    tester,
  ) async {
    final _Port port = _Port(<EtatRetraits, List<RetraitCompte>>{
      EtatRetraits.enCours: <RetraitCompte>[
        for (int i = 1; i <= 25; i++) _r('a$i'),
      ],
      EtatRetraits.restaures: <RetraitCompte>[
        for (int i = 1; i <= 45; i++)
          _r('t$i', restaure: DateTime(2026, 11, 5)),
      ],
    });
    await _monter(tester, port, largeur: 1440);
    await _taper(tester, pageSuivante);
    expect(trancheMontree(tester), '21-25 sur 25');
    await tester.tap(
      find.byKey(RetraitsSection.filtreKey(EtatRetraits.restaures)),
    );
    await laisser(tester);
    expect(port.lectures.last, (EtatRetraits.restaures, null));
    expect(trancheMontree(tester), '1-20 sur 45');
    expect(_ligne('t1'), findsOneWidget);
  });

  testWidgets('filtre Anonymises : relit cet etat, sans bouton', (
    tester,
  ) async {
    final _Port port = _Port(<EtatRetraits, List<RetraitCompte>>{
      EtatRetraits.enCours: <RetraitCompte>[_r('a')],
      EtatRetraits.anonymises: <RetraitCompte>[
        _r(
          'b',
          nom: '',
          restaurable: false,
          anonymise: DateTime(2026, 12, 3),
          source: SourceRetrait.tuteur,
        ),
      ],
    });
    // Au bureau, les trois premieres puces tiennent sur la rangee.
    await _monter(tester, port, largeur: 1440);
    await tester.tap(
      find.byKey(RetraitsSection.filtreKey(EtatRetraits.anonymises)),
    );
    await laisser(tester);
    expect(port.lectures.last.$1, EtatRetraits.anonymises);
    // Le matricule reste, et distingue deux comptes sans nom.
    expect(
      _dansLaLigne('b', 'Nom effacé · ${identifiantInsecable('RA-26-4817')}'),
      findsOneWidget,
    );
    expect(_dansLaLigne('b', 'Anonymisé'), findsOneWidget);
    await _taper(tester, _ligne('b'));
    expect(find.textContaining('Nom effacé'), findsOneWidget);
    expect(find.text('Un tuteur'), findsOneWidget);
    expect(find.byKey(RetraitsSection.restaurerKey('r-b')), findsNothing);
  });

  testWidgets('vide', (tester) async {
    final _Port port = _Port(<EtatRetraits, List<RetraitCompte>>{});
    await _monter(tester, port);
    expect(find.text('Aucun compte supprimé en cours.'), findsOneWidget);
  });

  testWidgets('erreur : Reessayer relit', (tester) async {
    final _Port port = _Port(<EtatRetraits, List<RetraitCompte>>{
      EtatRetraits.enCours: <RetraitCompte>[_r('a')],
    })..erreur = Exception('panne');
    await _monter(tester, port);
    expect(find.text(a.erreur), findsOneWidget);
    port.erreur = null;
    await tester.tap(find.text(t.commun.reessayer));
    await laisser(tester);
    expect(_ligne('a'), findsOneWidget);
  });

  testWidgets('refus de droit : la phrase dit quoi faire', (tester) async {
    final _Port port = _Port(<EtatRetraits, List<RetraitCompte>>{})
      ..erreur = const PermissionInsuffisante('SUPPRIMER');
    await _monter(tester, port);
    expect(
      find.byKey(const ValueKey<String>('retraits-refuse')),
      findsOneWidget,
    );
  });

  testWidgets('port absent : indisponible', (tester) async {
    await monterRecrutement(
      tester,
      chemin: '/admin/personnes/suppressions',
      ecran: (_) => const SuppressionsPage(),
      autres: <String>['/admin/personnes/comptes'],
      surcharges: <Override>[
        portSuppressionsAdminProvider.overrideWithValue(_Demandes()),
      ],
    );
    await laisser(tester);
    await tester.tap(find.text('Comptes supprimés'));
    await laisser(tester);
    expect(
      find.byKey(const ValueKey<String>('retraits-indisponible')),
      findsOneWidget,
    );
  });

  testWidgets(
    'direction en aal1 : la liste refusee propose de saisir le code',
    (tester) async {
      final _Port port = _Port(<EtatRetraits, List<RetraitCompte>>{})
        ..erreur = const PermissionInsuffisante('SUPPRIMER');
      await _monter(
        tester,
        port,
        plus: <Override>[sessionProvider.overrideWith(_Direction.new)],
      );
      expect(
        find.byKey(const ValueKey<String>('retraits-refuse')),
        findsOneWidget,
      );
      expect(find.text('Saisir mon code de vérification'), findsOneWidget);
    },
  );
}

class _Direction extends SessionControleur {
  @override
  SessionState build() => const SessionState(
    resolue: true,
    role: AppRole.admin,
    profileId: 'p-direction',
    accountStatus: AccountStatus.active,
    lectureProfil: LectureProfil.presente,
  );
}
