// L'ecran de la direction qui traite les demandes de suppression de compte.
//
// Ce que le test prouve : les cinq etats et le port absent ; une ligne par
// demande (la personne, ce qui est demande, l'etat), sans geste ; dans le
// dossier ouvert, le geste n'existe que si le serveur dit le delai ecoule et
// qu'aucune seance n'est a venir, sinon la raison le remplace ; le solde, les
// seances et le foyer sont dits avant la confirmation ; la confirmation dit que
// l'acte est irreversible et renoncer n'envoie rien ; chaque refus du serveur a
// sa phrase, en haut de l'ecran ; une coupure ne pretend rien et relit la liste,
// meme quand le reseau est parti ; une reponse tardive n'ouvre ni ne ferme un
// autre dossier, et ne retire qu'une demande du nombre
// ; 320 px, texte x2, LTR et RTL.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/capacites/permission_insuffisante.dart';
import 'package:rewayah_academy/core/capacites/port_suppressions_admin.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/fraicheur/avis_flottant.dart';
import 'package:rewayah_academy/core/fraicheur/ecran_garde.dart';
import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/i18n/dates_appareil.dart';
import 'package:rewayah_academy/core/i18n/identifiant_insecable.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/core/widgets/champ_date.dart'
    show horlogeFormulairesProvider;
import 'package:rewayah_academy/core/widgets/empty_state.dart';
import 'package:rewayah_academy/core/widgets/etat_systeme.dart';
import 'package:rewayah_academy/core/widgets/skeleton.dart';
import 'package:rewayah_academy/features/admin_suppressions/suppressions_page.dart';

import '../../capture/outil_capture.dart' show chargerPolicesDuDepot;
import '../../support/aucun_mot_coupe.dart';
import '../../support/garde_interface.dart';
import '../../support/harnais.dart' show attendreAvisEchec;
import '../../support/listes_par_pages.dart';
import '../../support/monter_recrutement.dart';
import '../../support/relecture_ratee.dart' show epuiserLesRelances;

/// Un port a l'etat modifiable : traiter fait passer la demande en traitee.
class _Port implements PortSuppressionsAdmin {
  _Port(this.demandes);

  List<DemandeSuppressionAdmin> demandes;
  ResultatTraitementSuppression resultat =
      ResultatTraitementSuppression.traitee;
  Object? erreurTraitement;
  Object? erreurLecture;
  Completer<PageAvecAttente<DemandeSuppressionAdmin>>? retenue;

  /// Tient la reponse d'un traitement, ou la perd : le serveur l'a deja ecrit.
  Completer<void>? reponse;
  int lectures = 0;
  final List<String> traitees = <String>[];

  @override
  Future<PageAvecAttente<DemandeSuppressionAdmin>> lister({
    String? curseur,
  }) async {
    lectures++;
    if (retenue
        case final Completer<PageAvecAttente<DemandeSuppressionAdmin>> r) {
      return r.future;
    }
    if (erreurLecture case final Object e) {
      return Future<PageAvecAttente<DemandeSuppressionAdmin>>.error(e);
    }
    return PageAvecAttente<DemandeSuppressionAdmin>(
      pageDe<DemandeSuppressionAdmin>(demandes, curseur: curseur),
      attendent: demandes
          .where((DemandeSuppressionAdmin d) => d.enAttente)
          .length,
    );
  }

  @override
  Future<ResultatTraitementSuppression> traiter(String id) async {
    traitees.add(id);
    final Object? e = erreurTraitement;
    if (e == null && resultat == ResultatTraitementSuppression.traitee) {
      demandes = <DemandeSuppressionAdmin>[
        for (final DemandeSuppressionAdmin d in demandes)
          if (d.id == id) _traitee(d) else d,
      ];
    }
    await reponse?.future;
    if (e != null) return Future<ResultatTraitementSuppression>.error(e);
    return resultat;
  }
}

DemandeSuppressionAdmin _demande({
  String id = 'd1',
  String prenom = 'Awa',
  String nom = 'Bah',
  StatutSuppression statut = StatutSuppression.enAttente,
  bool delaiEcoule = true,
  AppRole? role = AppRole.guardian,
  String? motif,
  int eleves = 0,
  SituationSuppressionAdmin? situation = const SituationSuppressionAdmin(
    montantsDus: <Montant>[],
    seancesAVenir: 0,
  ),
}) => DemandeSuppressionAdmin(
  id: id,
  statut: statut,
  matricule: 'RA-26-4817',
  prenom: prenom,
  nom: nom,
  role: role,
  motif: motif,
  delaiJours: 14,
  demandeeLe: DateTime(2026, 10, 1, 10),
  echeanceLe: DateTime(2026, 10, 15, 10),
  delaiEcoule: delaiEcoule,
  elevesDuFoyer: eleves,
  situation: statut == StatutSuppression.enAttente ? situation : null,
);

DemandeSuppressionAdmin _traitee(DemandeSuppressionAdmin d) =>
    DemandeSuppressionAdmin(
      id: d.id,
      statut: StatutSuppression.traitee,
      matricule: d.matricule,
      prenom: 'Compte',
      nom: 'supprimé',
      role: d.role,
      delaiJours: d.delaiJours,
      demandeeLe: d.demandeeLe,
      echeanceLe: d.echeanceLe,
      traiteeLe: DateTime(2026, 10, 19, 9),
      delaiEcoule: false,
      elevesDuFoyer: 0,
    );

Future<void> _monter(
  WidgetTester tester,
  PortSuppressionsAdmin? port, {
  bool horsLigne = false,
  ReseauQuiSeCoupe? reseau,
  double largeur = 390,
  double echelle = 1,
  TextDirection? direction,
}) => monterRecrutement(
  tester,
  chemin: '/admin/personnes/suppressions',
  ecran: (_) => const SuppressionsPage(),
  autres: <String>[
    '/admin/personnes/dossiers',
    '/admin/personnes/comptes',
    '/admin/personnes/invitations',
    '/admin/personnes/reprises',
    '/admin/personnes/import',
  ],
  surcharges: <Override>[
    horlogeFormulairesProvider.overrideWithValue(() => DateTime(2026, 10, 19)),
    if (port != null) portSuppressionsAdminProvider.overrideWithValue(port),
  ],
  horsLigne: horsLigne,
  reseau: reseau,
  largeur: largeur,
  echelle: echelle,
  direction: direction,
  avis: true,
);

final Finder _traiter = find.byKey(SuppressionsPage.traiterKey('d1'));
final Finder _raison = find.byKey(SuppressionsPage.raisonKey('d1'));

Finder _dansLaLigne(String id, String texte) => find.descendant(
  of: find.byKey(SuppressionsPage.ligneKey(id)),
  matching: find.textContaining(texte),
);

Future<void> _taper(WidgetTester tester, Finder cible) async {
  await tester.ensureVisible(cible);
  await tester.pump();
  await tester.tap(cible);
  await laisser(tester);
}

/// Ouvre le dossier de la demande [id] depuis sa ligne.
Future<void> _ouvrir(WidgetTester tester, [String id = 'd1']) =>
    _taper(tester, find.byKey(SuppressionsPage.ligneKey(id)));

/// Le bouton destructif de la confirmation (le dernier du libelle).
Finder _confirmer() => find.text(t.admin.suppressions.confirmerAction).last;

Future<void> _ouvrirConfirmation(WidgetTester tester) async {
  await _ouvrir(tester);
  await _taper(tester, _traiter);
}

Future<void> _confirmerTraitement(WidgetTester tester) async {
  await tester.tap(_confirmer());
  await laisser(tester);
}

void main() {
  final a = t.admin.suppressions;

  group('contenu', () {
    testWidgets('une ligne par demande : la personne, ce qui est demande, '
        'l etat ; aucun geste', (tester) async {
      await _monter(
        tester,
        _Port(<DemandeSuppressionAdmin>[
          _demande(motif: 'Nous partons'),
          _demande(id: 'd2', prenom: 'Ali', delaiEcoule: false),
        ]),
      );
      expect(_dansLaLigne('d1', 'Awa Bah'), findsOneWidget);
      expect(_dansLaLigne('d1', a.demande), findsOneWidget);
      expect(
        _dansLaLigne('d1', '${t.admin.comptes.roleTuteur} · 1er oct.'),
        findsOneWidget,
      );
      expect(_dansLaLigne('d1', a.etat.aTraiter), findsOneWidget);
      expect(_dansLaLigne('d2', a.etat.enAttente), findsOneWidget);
      expect(find.text(a.attente(n: 2)), findsOneWidget);
      // Le reste attend le toucher, le geste d'abord.
      expect(find.text('Nous partons'), findsNothing);
      expect(find.text(a.traiter), findsNothing);
      // Une liste de la direction dit toujours combien elle a de lignes.
      expect(trancheMontree(tester), '1-2 sur 2');
    });

    testWidgets('le dossier : qui, matricule, role, dates, motif ; le geste '
        'est ouvert', (tester) async {
      await _monter(
        tester,
        _Port(<DemandeSuppressionAdmin>[_demande(motif: 'Nous partons')]),
      );
      await _ouvrir(tester);
      expect(find.textContaining('Awa Bah'), findsOneWidget);
      expect(
        find.textContaining(identifiantInsecable('RA-26-4817')),
        findsOneWidget,
      );
      expect(find.text(t.admin.comptes.roleTuteur), findsOneWidget);
      expect(find.text('Nous partons'), findsOneWidget);
      expect(find.text(a.etat.aTraiter), findsOneWidget);
      expect(_traiter, findsOneWidget);
      expect(_raison, findsNothing);
      verifierUnSeulBoutonPlein(tester);
    });

    testWidgets('delai non ecoule : la raison remplace le geste', (
      tester,
    ) async {
      await _monter(
        tester,
        _Port(<DemandeSuppressionAdmin>[_demande(delaiEcoule: false)]),
      );
      await _ouvrir(tester);
      expect(_traiter, findsNothing);
      expect(_raison, findsOneWidget);
      expect(find.text(a.etat.enAttente), findsOneWidget);
      // Au milieu d'une phrase, le jour n'a pas de majuscule.
      expect(
        find.text(
          a.delaiEnCours(
            date: dateDansLaPhrase(dateAnneeAuBesoin(DateTime(2026, 10, 15))),
          ),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('jusqu\'au jeudi 15'), findsOneWidget);
    });

    testWidgets('des seances a venir : dites, et le geste n est pas rendu', (
      tester,
    ) async {
      await _monter(
        tester,
        _Port(<DemandeSuppressionAdmin>[
          _demande(
            situation: const SituationSuppressionAdmin(
              montantsDus: <Montant>[],
              seancesAVenir: 2,
            ),
          ),
        ]),
      );
      await _ouvrir(tester);
      expect(find.text(a.seancesTitre), findsOneWidget);
      expect(find.text(a.seancesDetail(n: 2)), findsOneWidget);
      expect(_traiter, findsNothing);
    });

    testWidgets('solde et foyer sont dits avant le geste', (tester) async {
      await _monter(
        tester,
        _Port(<DemandeSuppressionAdmin>[
          _demande(
            eleves: 2,
            situation: const SituationSuppressionAdmin(
              montantsDus: <Montant>[Montant(4500, 'USD')],
              seancesAVenir: 0,
            ),
          ),
        ]),
      );
      await _ouvrir(tester);
      expect(find.text(a.soldeTitre), findsOneWidget);
      expect(find.textContaining('45'), findsWidgets);
      expect(find.text(a.foyerTitre), findsOneWidget);
      expect(find.text(a.foyerDetail(n: 2)), findsOneWidget);
      expect(_traiter, findsOneWidget);
    });

    testWidgets('annulee et traitee : l\'historique, jamais de geste', (
      tester,
    ) async {
      await _monter(
        tester,
        _Port(<DemandeSuppressionAdmin>[
          _traitee(_demande(id: 'd2')),
          _demande(id: 'd3', statut: StatutSuppression.annulee, role: null),
        ]),
      );
      expect(_dansLaLigne('d2', a.etat.traitee), findsOneWidget);
      expect(_dansLaLigne('d3', a.etat.annulee), findsOneWidget);
      expect(_dansLaLigne('d3', t.admin.comptes.roleInconnu), findsOneWidget);
      // Aucune demande en attente : pas de phrase de synthese.
      expect(find.textContaining(a.attente(n: 1)), findsNothing);
      for (final String id in <String>['d2', 'd3']) {
        await _ouvrir(tester, id);
        expect(find.text(a.traiter), findsNothing);
        await revenirALaListe(tester);
      }
    });
  });

  testWidgets('vingt demandes a la fois ; celles qui attendent se comptent sur '
      'toute la liste, et traiter ne change pas de page', (tester) async {
    final _Port p = _Port(<DemandeSuppressionAdmin>[
      for (int i = 1; i <= 25; i++) _demande(id: 'd$i', prenom: 'Attend $i'),
      for (int i = 26; i <= 45; i++) _traitee(_demande(id: 'd$i')),
    ]);
    await _monter(tester, p);
    expect(trancheMontree(tester), '1-20 sur 45');
    expect(find.text(a.attente(n: 25)), findsOneWidget);
    await _taper(tester, pageSuivante);
    expect(trancheMontree(tester), '21-40 sur 45');
    expect(find.textContaining('Attend 21'), findsOneWidget);
    expect(find.text(a.attente(n: 25)), findsOneWidget);
    await _ouvrir(tester, 'd21');
    await _taper(tester, find.byKey(SuppressionsPage.traiterKey('d21')));
    await _confirmerTraitement(tester);
    expect(p.traitees, <String>['d21']);
    await revenirALaListe(tester);
    expect(trancheMontree(tester), '21-40 sur 45');
    expect(find.text(a.attente(n: 24)), findsOneWidget);
    await _taper(tester, pageSuivante);
    expect(trancheMontree(tester), '41-45 sur 45');
    // Plus aucune sur cette page, et la phrase le dit encore.
    expect(find.text(a.attente(n: 24)), findsOneWidget);
    expect(pageSuivante, findsNothing);
  });

  group('etats', () {
    testWidgets('chargement', (tester) async {
      final _Port p = _Port(<DemandeSuppressionAdmin>[])
        ..retenue = Completer<PageAvecAttente<DemandeSuppressionAdmin>>();
      await _monter(tester, p);
      expect(find.byType(Skeleton), findsWidgets);
    });

    testWidgets('vide', (tester) async {
      await _monter(tester, _Port(<DemandeSuppressionAdmin>[]));
      expect(find.byType(EmptyState), findsOneWidget);
      expect(find.text(a.vide), findsOneWidget);
    });

    testWidgets('port absent : disponible au branchement serveur', (
      tester,
    ) async {
      await _monter(tester, null);
      expect(
        find.byKey(const ValueKey<String>('suppressions-indisponible')),
        findsOneWidget,
      );
      expect(find.text(a.indisponiblePhrase), findsOneWidget);
    });

    testWidgets('erreur : un Reessayer relit', (tester) async {
      final _Port p = _Port(<DemandeSuppressionAdmin>[_demande()])
        ..erreurLecture = Exception('panne');
      await _monter(tester, p);
      expect(find.byType(EtatSysteme), findsOneWidget);
      expect(find.text(a.erreur), findsOneWidget);
      final int avant = p.lectures;
      p.erreurLecture = null;
      await tester.tap(find.text(t.commun.reessayer));
      await laisser(tester);
      expect(p.lectures, greaterThan(avant));
      expect(find.byKey(SuppressionsPage.ligneKey('d1')), findsOneWidget);
    });

    testWidgets('hors ligne : ce qui manque est dit', (tester) async {
      final _Port p = _Port(<DemandeSuppressionAdmin>[])
        ..erreurLecture = Exception('reseau');
      await _monter(tester, p, horsLigne: true);
      expect(
        find.byKey(const ValueKey<String>('suppressions-sans-donnees')),
        findsOneWidget,
      );
      expect(find.text(a.sansDonnees), findsOneWidget);
    });

    // Relecture du pilote, 26/12/2026 : « le pied « 1-20 sur 42 » reste ».
    testWidgets(
      'droit retire apres une premiere lecture : ni lignes, ni nombre',
      (tester) async {
        final _Port p = _Port(<DemandeSuppressionAdmin>[
          for (int i = 1; i <= 42; i++) _demande(id: 'd$i'),
        ]);
        await _monter(tester, p);
        expect(trancheMontree(tester), '1-20 sur 42');
        p.erreurLecture = const PermissionInsuffisante('x');
        ProviderScope.containerOf(tester.element(find.byType(SuppressionsPage)))
            .invalidate(suppressionsAdminProvider);
        await laisser(tester);
        expect(find.text(a.refuse), findsOneWidget);
        expect(find.byKey(SuppressionsPage.ligneKey('d1')), findsNothing);
        expect(piedDeListe, findsNothing);
        expect(find.textContaining('42'), findsNothing);
      },
    );

    testWidgets('lecture refusee : une phrase, aucune action', (tester) async {
      final _Port p = _Port(<DemandeSuppressionAdmin>[])
        ..erreurLecture = const PermissionInsuffisante('x');
      await _monter(tester, p);
      expect(find.text(a.refuse), findsOneWidget);
      expect(find.byKey(SuppressionsPage.ligneKey('d1')), findsNothing);
    });
  });

  group('traitement', () {
    testWidgets('traitee, mais la relecture rate : le dossier et la ligne '
        'disent quand meme « Traitée », sans le nom', (tester) async {
      final _Port p = _Port(<DemandeSuppressionAdmin>[
        _demande(motif: 'Nous partons'),
      ]);
      await _monter(tester, p);
      await _ouvrirConfirmation(tester);
      p.erreurLecture = Exception('panne');
      final int avant = p.lectures;
      await _confirmerTraitement(tester);
      expect(p.lectures, greaterThan(avant));
      expect(find.text(a.etat.traitee), findsOneWidget);
      expect(find.text(a.etat.aTraiter), findsNothing);
      expect(_traiter, findsNothing);
      // Le nom et le motif s'effacent avec le compte.
      expect(find.textContaining('Awa'), findsNothing);
      expect(find.textContaining(a.retraits.nomEfface), findsOneWidget);
      expect(find.text('Nous partons'), findsNothing);
      await revenirALaListe(tester);
      expect(_dansLaLigne('d1', a.etat.traitee), findsOneWidget);
      expect(_dansLaLigne('d1', a.retraits.nomEfface), findsOneWidget);
      expect(find.text(a.attente(n: 1)), findsNothing);
    });

    testWidgets('refusee, et la relecture rate : la demande reste a traiter', (
      tester,
    ) async {
      final _Port p = _Port(<DemandeSuppressionAdmin>[_demande()])
        ..resultat = ResultatTraitementSuppression.seancesAVenir;
      await _monter(tester, p);
      await _ouvrirConfirmation(tester);
      p.erreurLecture = Exception('panne');
      await _confirmerTraitement(tester);
      attendreAvisEchec(tester, a.seancesRefus);
      expect(_dansLaLigne('d1', a.etat.aTraiter), findsOneWidget);
    });

    testWidgets('la confirmation dit l irreversible, puis la liste est relue', (
      tester,
    ) async {
      final _Port p = _Port(<DemandeSuppressionAdmin>[
        _demande(
          situation: const SituationSuppressionAdmin(
            montantsDus: <Montant>[Montant(4500, 'USD')],
            seancesAVenir: 0,
          ),
        ),
      ]);
      await _monter(tester, p);
      await _ouvrirConfirmation(tester);
      expect(find.textContaining('Awa Bah'), findsWidgets);
      expect(find.textContaining(a.confirmerConsequence), findsOneWidget);
      // Le solde restant du figure dans la confirmation.
      expect(find.textContaining('45'), findsWidgets);
      expect(p.traitees, isEmpty);
      final int avant = p.lectures;
      await _confirmerTraitement(tester);
      expect(p.traitees, <String>['d1']);
      expect(p.lectures, greaterThan(avant));
      expect(avisEnHaut(a.traitee), findsOneWidget);
      expect(find.text(a.etat.traitee), findsOneWidget);
      expect(_traiter, findsNothing);
      // La liste relue porte le nom que le serveur donne a un compte efface.
      await revenirALaListe(tester);
      expect(_dansLaLigne('d1', 'Compte supprimé'), findsOneWidget);
    });

    testWidgets('renoncer : rien ne part', (tester) async {
      final _Port p = _Port(<DemandeSuppressionAdmin>[_demande()]);
      await _monter(tester, p);
      await _ouvrirConfirmation(tester);
      await tester.tap(find.text(a.confirmerRester).last);
      await laisser(tester);
      expect(p.traitees, isEmpty);
      expect(find.byType(AvisFlottant), findsNothing);
      expect(_traiter, findsOneWidget);
    });

    testWidgets('hors ligne : rien ne part, la phrase le dit', (tester) async {
      final _Port p = _Port(<DemandeSuppressionAdmin>[_demande()]);
      await _monter(tester, p, horsLigne: true);
      await _ouvrirConfirmation(tester);
      await _confirmerTraitement(tester);
      expect(p.traitees, isEmpty);
      attendreAvisEchec(tester, a.horsLigne);
      expect(_traiter, findsOneWidget);
    });

    final Map<ResultatTraitementSuppression, String> refus =
        <ResultatTraitementSuppression, String>{
          ResultatTraitementSuppression.dejaTraitee: a.dejaTraitee,
          ResultatTraitementSuppression.delaiEnCours: a.delaiNonEcoule,
          ResultatTraitementSuppression.seancesAVenir: a.seancesRefus,
          ResultatTraitementSuppression.introuvable: a.introuvable,
        };
    refus.forEach((ResultatTraitementSuppression r, String phrase) {
      testWidgets('refus du serveur ${r.name} : sa phrase, liste relue', (
        tester,
      ) async {
        final _Port p = _Port(<DemandeSuppressionAdmin>[_demande()])
          ..resultat = r;
        await _monter(tester, p);
        await _ouvrirConfirmation(tester);
        final int avant = p.lectures;
        await _confirmerTraitement(tester);
        attendreAvisEchec(tester, phrase);
        expect(find.text(a.traitee), findsNothing);
        expect(p.lectures, greaterThan(avant));
        // Le dossier ouvert n'est plus sur : la liste relue dit ou il en est.
        expect(find.byKey(SuppressionsPage.ligneKey('d1')), findsOneWidget);
      });
    });

    testWidgets('direction sans double verification : refus dit', (
      tester,
    ) async {
      final _Port p = _Port(<DemandeSuppressionAdmin>[_demande()])
        ..erreurTraitement = const PermissionInsuffisante('x');
      await _monter(tester, p);
      await _ouvrirConfirmation(tester);
      await _confirmerTraitement(tester);
      attendreAvisEchec(tester, a.refuse);
      expect(_traiter, findsOneWidget);
    });

    testWidgets('sans reponse, et la liste ne se relit plus : elle dit l heure '
        'ou elle a ete lue', (tester) async {
      final _Port p = _Port(<DemandeSuppressionAdmin>[_demande()])
        ..erreurTraitement = Exception('coupure');
      await _monter(tester, p);
      await _ouvrirConfirmation(tester);
      expect(find.byKey(LectureAncienne.cle), findsNothing);
      p.erreurLecture = TimeoutException('panne');
      await _confirmerTraitement(tester);
      await epuiserLesRelances(tester);
      attendreAvisEchec(tester, a.echec);
      expect(find.byKey(LectureAncienne.cle), findsOneWidget);
    });

    testWidgets('coupure : non confirmee, la liste est relue', (tester) async {
      final _Port p = _Port(<DemandeSuppressionAdmin>[_demande()])
        ..erreurTraitement = Exception('coupure');
      await _monter(tester, p);
      await _ouvrirConfirmation(tester);
      final int avant = p.lectures;
      await _confirmerTraitement(tester);
      attendreAvisEchec(tester, a.echec);
      expect(find.text(a.traitee), findsNothing);
      expect(p.lectures, greaterThan(avant));
      expect(_dansLaLigne('d1', a.etat.aTraiter), findsOneWidget);
    });

    testWidgets('le reseau se coupe pendant l attente : non confirmee, jamais '
        '« rien n est parti »', (tester) async {
      final ReseauQuiSeCoupe reseau = ReseauQuiSeCoupe();
      final _Port p = _Port(<DemandeSuppressionAdmin>[_demande()])
        ..reponse = Completer<void>();
      await _monter(tester, p, reseau: reseau);
      await _ouvrirConfirmation(tester);
      await _confirmerTraitement(tester);
      reseau.couper();
      p.reponse!.completeError(Exception('coupure'));
      await laisser(tester);
      expect(avisEnHaut(a.echec), findsOneWidget);
      expect(find.text(a.horsLigne), findsNothing);
      expect(find.byKey(SuppressionsPage.ligneKey('d1')), findsOneWidget);
    });

    testWidgets('traitee, puis la page suivante avant la reponse : le nombre '
        'ne baisse qu une fois', (tester) async {
      final _Port p = _Port(<DemandeSuppressionAdmin>[
        for (int i = 1; i <= 45; i++) _demande(id: 'd$i'),
      ])..reponse = Completer<void>();
      await _monter(tester, p);
      await _ouvrirConfirmation(tester);
      await _confirmerTraitement(tester);
      await revenirALaListe(tester);
      await tester.ensureVisible(pageSuivante);
      await tester.tap(pageSuivante);
      await laisser(tester);
      // Le serveur a deja ecrit le geste : cette page le compte.
      expect(find.text(a.attente(n: 44)), findsOneWidget);
      p
        ..erreurLecture = Exception('panne')
        ..reponse!.complete();
      final int avant = p.lectures;
      await laisser(tester);
      expect(p.lectures, greaterThan(avant), reason: 'la relecture a rate');
      expect(find.text(a.attente(n: 44)), findsOneWidget);
    });

    testWidgets('revenir a la liste et ouvrir un autre dossier pendant le '
        'traitement : il reste ouvert', (tester) async {
      final _Port p = _Port(<DemandeSuppressionAdmin>[
        _demande(),
        _demande(id: 'd2', prenom: 'Ali'),
      ])..reponse = Completer<void>();
      await _monter(tester, p);
      await _ouvrirConfirmation(tester);
      await _confirmerTraitement(tester);
      expect(_bouton(tester, 'd1').enCours, isTrue);
      await revenirALaListe(tester);
      await _ouvrir(tester, 'd2');
      expect(_bouton(tester, 'd2').enCours, isFalse);
      p.reponse!.complete();
      await laisser(tester);
      expect(avisEnHaut(a.traitee), findsOneWidget);
      expect(find.textContaining('Ali Bah'), findsOneWidget);
      expect(find.text(a.etat.aTraiter), findsOneWidget);
      await revenirALaListe(tester);
      expect(_dansLaLigne('d1', a.etat.traitee), findsOneWidget);
      expect(_dansLaLigne('d2', a.etat.aTraiter), findsOneWidget);
    });

    for (final bool confirme in <bool>[true, false]) {
      testWidgets('quitter la page pendant le traitement '
          '(${confirme ? 'traitee' : 'non confirme'}) : aucune erreur, le '
          'resultat se lit', (tester) async {
        final _Port p = _Port(<DemandeSuppressionAdmin>[_demande()])
          ..reponse = Completer<void>();
        if (!confirme) p.erreurTraitement = Exception('coupure');
        await _monter(tester, p);
        await _ouvrirConfirmation(tester);
        await _confirmerTraitement(tester);
        GoRouter.of(tester.element(find.byType(SuppressionsPage)))
            .go('/admin/personnes/comptes');
        await laisser(tester);
        expect(find.byType(SuppressionsPage), findsNothing);
        p.reponse!.complete();
        await laisser(tester);
        expect(tester.takeException(), isNull);
        expect(avisEnHaut(confirme ? a.traitee : a.echec), findsOneWidget);
      });
    }
  });

  group('gabarits', () {
    setUpAll(chargerPolicesDuDepot);
    for (final TextDirection d in TextDirection.values) {
      testWidgets('320 px, texte x2, ${d.name}', (tester) async {
        await _monter(
          tester,
          _Port(<DemandeSuppressionAdmin>[
            _demande(
              eleves: 1,
              motif: 'Nous déménageons',
              situation: const SituationSuppressionAdmin(
                montantsDus: <Montant>[Montant(4500, 'USD')],
                seancesAVenir: 0,
              ),
            ),
            _demande(id: 'd2', delaiEcoule: false),
          ]),
          largeur: 320,
          echelle: 2,
          direction: d,
        );
        expect(tester.takeException(), isNull);
        verifierEcranSansMotCoupe(tester);
        for (final String id in <String>['d1', 'd2']) {
          await _ouvrir(tester, id);
          expect(tester.takeException(), isNull);
          verifierEcranSansMotCoupe(tester);
          await revenirALaListe(tester);
        }
      });
    }
  });
}

/// Le bouton « Traiter la demande » du dossier ouvert.
ActionPrincipale _bouton(WidgetTester tester, String id) =>
    tester.widget(find.byKey(SuppressionsPage.traiterKey(id)));
