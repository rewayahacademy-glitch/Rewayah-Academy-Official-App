// L'ecran « Mes donnees » du Compte. Les cinq etats (chargement, contenu, vide,
// erreur, hors ligne), le telechargement de la copie, la demande de suppression
// avec sa confirmation, l'annulation, et la rubrique qui n'existe que si le
// port repond.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/capacite_indisponible.dart';
import 'package:rewayah_academy/core/capacites/permission_insuffisante.dart';
import 'package:rewayah_academy/core/capacites/port_mes_donnees.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/fraicheur/avis_ephemere.dart';
import 'package:rewayah_academy/core/fraicheur/avis_flottant.dart';
import 'package:rewayah_academy/core/i18n/dates_appareil.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/tc_telechargement/port_enregistrement_fichier.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/skeleton.dart';
import 'package:rewayah_academy/features/compte/mes_donnees_page.dart';

import '../../router/support_routeur.dart' show stabiliser;
import '../../support/harnais.dart' show coucheAvisDeTest;
import '../../support/monter_recrutement.dart' show ReseauQuiSeCoupe;
import 'support_compte.dart';

final DateTime _demandeeLe = DateTime(2026, 10, 18, 10);

SituationSuppression _vide({
  List<Montant> dus = const <Montant>[],
  int seances = 0,
}) => SituationSuppression(
  delaiJours: 14,
  montantsDus: dus,
  seancesAVenir: seances,
);

SituationSuppression _enCours() => SituationSuppression(
  delaiJours: 14,
  montantsDus: const <Montant>[],
  seancesAVenir: 0,
  demande: DemandeSuppression(
    id: 'd1',
    delaiJours: 14,
    demandeeLe: _demandeeLe,
    echeanceLe: _demandeeLe.add(const Duration(days: 14)),
  ),
);

/// Un port a l'etat modifiable : demander et annuler le font evoluer.
class _FauxPort implements PortMesDonnees {
  _FauxPort({SituationSuppression? depart, this.erreurSituation})
    : etat = depart ?? _vide();

  SituationSuppression etat;
  Object? erreurSituation;
  Object? erreurExport;
  Object? erreurAction;
  Completer<SituationSuppression>? attente;

  /// La reponse a une demande ou a une annulation, rendue par l'essai.
  Completer<void>? reponse;

  /// Faux : ce qui est envoye n'arrive jamais jusqu'a l'academie.
  bool arrive = true;

  /// Ce que rencontrent les lectures qui suivent un envoi.
  Object? erreurEnsuite;
  int lectures = 0;
  final List<String?> demandes = <String?>[];
  int annulations = 0;
  int exports = 0;

  @override
  Future<CopieDonnees> exporter() {
    exports++;
    final Object? e = erreurExport;
    if (e != null) return Future<CopieDonnees>.error(e);
    return Future<CopieDonnees>.value(
      const CopieDonnees(
        octets: <int>[123, 125],
        nomFichier: 'rewayah-mes-donnees-2026-10-18.json',
      ),
    );
  }

  @override
  Future<SituationSuppression> situation() {
    lectures++;
    final Completer<SituationSuppression>? a = attente;
    if (a != null) return a.future;
    final Object? e = erreurSituation;
    if (e != null) return Future<SituationSuppression>.error(e);
    return Future<SituationSuppression>.value(etat);
  }

  @override
  Future<DemandeSuppression> demander({String? motif}) async {
    final Object? e = erreurAction;
    if (e != null) await Future<void>.error(e);
    demandes.add(motif);
    if (arrive) etat = _enCours();
    erreurSituation = erreurEnsuite ?? erreurSituation;
    await reponse?.future;
    return _enCours().demande!;
  }

  @override
  Future<void> annuler() {
    final Object? e = erreurAction;
    if (e != null) return Future<void>.error(e);
    annulations++;
    if (arrive) etat = _vide();
    erreurSituation = erreurEnsuite ?? erreurSituation;
    return reponse?.future ?? Future<void>.value();
  }
}

class _FauxEnregistrement implements PortEnregistrementFichier {
  _FauxEnregistrement({this.destination = 'file:///copie.json'});

  String? destination;
  final List<({String nom, String mime, List<int> octets})> appels =
      <({String nom, String mime, List<int> octets})>[];

  @override
  Future<String?> enregistrerCopie({
    required List<int> octets,
    required String nomFichierPropose,
    required String typeMime,
  }) async {
    appels.add((nom: nomFichierPropose, mime: typeMime, octets: octets));
    return destination;
  }
}

List<Override> _surcharges(
  _FauxPort port,
  _FauxEnregistrement fichier, {
  bool horsLigne = false,
  ReseauQuiSeCoupe? reseau,
}) => <Override>[
  portMesDonneesProvider.overrideWithValue(port),
  portEnregistrementFichierProvider.overrideWithValue(fichier),
  horsLigneProvider.overrideWith(
    (Ref _) => reseau?.horsLigne ?? Stream<bool>.value(horsLigne),
  ),
];

Future<void> _monter(
  WidgetTester tester,
  _FauxPort port,
  _FauxEnregistrement fichier, {
  bool horsLigne = false,
  ReseauQuiSeCoupe? reseau,
  Size taille = const Size(390, 844),
}) => monterEcran(
  tester,
  const MesDonneesPage(),
  surcharges: _surcharges(port, fichier, horsLigne: horsLigne, reseau: reseau),
  taille: taille,
  avis: true,
);

final Finder _telecharger = find.byKey(MesDonneesPage.actionKey);
final Finder _demander = find.byKey(MesDonneesPage.demanderKey);
final Finder _annuler = find.byKey(MesDonneesPage.annulerKey);
final Finder _verifier = find.byKey(MesDonneesPage.verifierKey);

/// La phrase se lit en haut de l'ecran, tout entiere dans la vue.
void _ditEnHaut(WidgetTester tester, String phrase) {
  final Finder avis = find.descendant(
    of: find.byType(AvisFlottant),
    matching: find.text(phrase),
  );
  expect(avis, findsOneWidget, reason: phrase);
  expect(find.text(phrase), findsOneWidget, reason: phrase);
  final Rect vue = Offset.zero & tester.view.physicalSize;
  final Rect place = tester.getRect(avis);
  expect(
    vue.contains(place.topLeft) && vue.contains(place.bottomRight),
    isTrue,
    reason: '$phrase : $place dans $vue',
  );
}

/// Le reseau tombe pendant que [port] garde la reponse : l'appareil ne recoit
/// qu'une erreur.
Future<void> _perdreLaReponse(
  WidgetTester tester,
  _FauxPort port,
  ReseauQuiSeCoupe reseau,
) async {
  reseau.couper();
  await stabiliser(tester);
  port.erreurSituation = Exception('coupure');
  port.reponse!.completeError(Exception('coupure'));
  await stabiliser(tester);
}

Future<void> _retrouverLeReseau(
  WidgetTester tester,
  _FauxPort port,
  ReseauQuiSeCoupe reseau,
) async {
  port.erreurSituation = null;
  reseau.revenir();
  await stabiliser(tester);
}

void main() {
  final d = t.compte.donnees;

  group('contenu', () {
    testWidgets('sans demande : le delai, la copie, la demande possible', (
      WidgetTester tester,
    ) async {
      await _monter(tester, _FauxPort(), _FauxEnregistrement());
      expect(find.text(d.titre), findsWidgets);
      expect(find.text(d.copie.intro), findsOneWidget);
      expect(find.text(d.copie.exclus), findsOneWidget);
      expect(find.text(d.suppression.intro(n: 14)), findsOneWidget);
      expect(find.text(d.suppression.effacement), findsOneWidget);
      expect(find.text(d.suppression.conservation), findsOneWidget);
      // L'etat vide : rien en cours, et la demande reste possible.
      expect(find.byKey(MesDonneesPage.aucuneDemandeKey), findsOneWidget);
      expect(_demander, findsOneWidget);
      expect(_annuler, findsNothing);
      expect(_telecharger, findsOneWidget);
      expect(find.text(d.suppression.soldeTitre), findsNothing);
      expect(find.text(d.suppression.seancesTitre), findsNothing);
    });

    testWidgets(
      'le delai affiche suit la configuration, pas une valeur en dur',
      (WidgetTester tester) async {
        await _monter(
          tester,
          _FauxPort(
            depart: const SituationSuppression(
              delaiJours: 3,
              montantsDus: <Montant>[],
              seancesAVenir: 0,
            ),
          ),
          _FauxEnregistrement(),
        );
        expect(find.text(d.suppression.intro(n: 3)), findsOneWidget);
        expect(find.text(d.suppression.intro(n: 14)), findsNothing);
      },
    );

    testWidgets(
      'un solde et des seances a venir sont dits, la demande reste possible',
      (WidgetTester tester) async {
        await _monter(
          tester,
          _FauxPort(
            depart: _vide(
              dus: const <Montant>[Montant(4500, 'USD')],
              seances: 2,
            ),
          ),
          _FauxEnregistrement(),
        );
        expect(find.text(d.suppression.soldeTitre), findsOneWidget);
        expect(find.textContaining('45'), findsWidgets);
        expect(find.text(d.suppression.seancesTitre), findsOneWidget);
        expect(find.text(d.suppression.seancesDetail(n: 2)), findsOneWidget);
        expect(_demander, findsOneWidget);
      },
    );

    testWidgets('une demande en cours : ses dates et l annulation', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        _FauxPort(depart: _enCours()),
        _FauxEnregistrement(),
      );
      expect(find.text(d.suppression.enCoursTitre), findsOneWidget);
      expect(_annuler, findsOneWidget);
      expect(_demander, findsNothing);
      expect(find.byKey(MesDonneesPage.motifKey), findsNothing);
    });
  });

  group('etats', () {
    testWidgets('chargement : un squelette, la copie reste disponible', (
      WidgetTester tester,
    ) async {
      final _FauxPort port = _FauxPort()
        ..attente = Completer<SituationSuppression>();
      await _monter(tester, port, _FauxEnregistrement());
      expect(find.byType(Skeleton), findsWidgets);
      expect(_telecharger, findsOneWidget);
      expect(_demander, findsNothing);
    });

    testWidgets('erreur : la page reste, un Reessayer relit', (
      WidgetTester tester,
    ) async {
      final _FauxPort port = _FauxPort(erreurSituation: Exception('panne'));
      await _monter(tester, port, _FauxEnregistrement());
      expect(_telecharger, findsOneWidget);
      expect(_demander, findsNothing);
      final int avant = port.lectures;
      port.erreurSituation = null;
      await toucher(tester, find.text(t.commun.reessayer));
      expect(port.lectures, greaterThan(avant));
      expect(_demander, findsOneWidget);
    });

    testWidgets('hors ligne : le bloc dit ce qui manque', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        _FauxPort(erreurSituation: Exception('reseau')),
        _FauxEnregistrement(),
        horsLigne: true,
      );
      expect(find.text(t.sansDonnees.mesDonnees), findsOneWidget);
      expect(_demander, findsNothing);
    });

    testWidgets('permission refusee : une phrase, aucune action', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        _FauxPort(erreurSituation: const PermissionInsuffisante('x')),
        _FauxEnregistrement(),
      );
      expect(find.text(d.suppression.refuse), findsOneWidget);
      expect(_demander, findsNothing);
    });
  });

  group('copie', () {
    testWidgets('telecharge un fichier JSON et le dit', (
      WidgetTester tester,
    ) async {
      final _FauxPort port = _FauxPort();
      final _FauxEnregistrement fichier = _FauxEnregistrement();
      await _monter(tester, port, fichier);
      await toucher(tester, _telecharger);
      expect(port.exports, 1);
      expect(fichier.appels, hasLength(1));
      expect(fichier.appels.single.nom, 'rewayah-mes-donnees-2026-10-18.json');
      expect(fichier.appels.single.mime, 'application/json');
      expect(fichier.appels.single.octets, <int>[123, 125]);
      _ditEnHaut(tester, d.copie.reussi);
    });

    testWidgets('renoncer au selecteur de fichiers n est pas une erreur', (
      WidgetTester tester,
    ) async {
      final _FauxEnregistrement fichier = _FauxEnregistrement(
        destination: null,
      );
      await _monter(tester, _FauxPort(), fichier);
      await toucher(tester, _telecharger);
      expect(fichier.appels, hasLength(1));
      expect(find.byType(AvisFlottant), findsNothing);
    });

    testWidgets('un echec le dit et ne pretend rien d enregistre', (
      WidgetTester tester,
    ) async {
      final _FauxPort port = _FauxPort()..erreurExport = Exception('panne');
      final _FauxEnregistrement fichier = _FauxEnregistrement();
      await _monter(tester, port, fichier);
      await toucher(tester, _telecharger);
      _ditEnHaut(tester, d.copie.echec);
      expect(find.text(d.copie.reussi), findsNothing);
      expect(fichier.appels, isEmpty);
    });

    testWidgets('hors ligne, la phrase dit de se reconnecter', (
      WidgetTester tester,
    ) async {
      final _FauxPort port = _FauxPort()..erreurExport = Exception('reseau');
      await _monter(tester, port, _FauxEnregistrement(), horsLigne: true);
      await toucher(tester, _telecharger);
      _ditEnHaut(tester, d.copie.horsLigne);
    });

    testWidgets('l echec d un essai ne reste pas au-dessus du suivant', (
      WidgetTester tester,
    ) async {
      final _FauxPort port = _FauxPort()..erreurExport = Exception('panne');
      final _FauxEnregistrement fichier = _FauxEnregistrement(
        destination: null,
      );
      await _monter(tester, port, fichier);
      await toucher(tester, _telecharger);
      _ditEnHaut(tester, d.copie.echec);
      // Cette fois la copie arrive, et la personne renonce a l'enregistrer.
      port.erreurExport = null;
      await toucher(tester, _telecharger);
      expect(fichier.appels, hasLength(1));
      expect(find.byType(AvisFlottant), findsNothing);
    });

    testWidgets('un refus du serveur est dit', (WidgetTester tester) async {
      final _FauxPort port = _FauxPort()
        ..erreurExport = const PermissionInsuffisante('x');
      await _monter(tester, port, _FauxEnregistrement());
      await toucher(tester, _telecharger);
      _ditEnHaut(tester, d.copie.refuse);
    });
  });

  group('suppression', () {
    testWidgets('demander passe par une confirmation, envoie le motif', (
      WidgetTester tester,
    ) async {
      final _FauxPort port = _FauxPort();
      await _monter(tester, port, _FauxEnregistrement());
      await tester.enterText(
        find.descendant(
          of: find.byKey(MesDonneesPage.motifKey),
          matching: find.byType(EditableText),
        ),
        '  Nous déménageons  ',
      );
      await toucher(tester, _demander);
      // La confirmation dit la consequence avant d'agir.
      expect(find.text(d.suppression.confirmerQuestion), findsWidgets);
      expect(
        find.text(d.suppression.confirmerConsequence(n: 14)),
        findsOneWidget,
      );
      expect(port.demandes, isEmpty);
      await toucher(tester, find.text(d.suppression.confirmerAction));
      expect(port.demandes, <String?>['Nous déménageons']);
      _ditEnHaut(tester, d.suppression.demandeEnvoyee);
      // La page relit : la demande est en cours, l'annulation est offerte.
      expect(find.text(d.suppression.enCoursTitre), findsOneWidget);
      expect(_annuler, findsOneWidget);
      expect(_demander, findsNothing);
    });

    testWidgets('garder son compte dans la confirmation n envoie rien', (
      WidgetTester tester,
    ) async {
      final _FauxPort port = _FauxPort();
      await _monter(tester, port, _FauxEnregistrement());
      await toucher(tester, _demander);
      await toucher(tester, find.text(d.suppression.confirmerRester));
      expect(port.demandes, isEmpty);
      expect(find.text(d.suppression.demandeEnvoyee), findsNothing);
      expect(_demander, findsOneWidget);
    });

    testWidgets('sans motif, aucun motif n est envoye', (
      WidgetTester tester,
    ) async {
      final _FauxPort port = _FauxPort();
      await _monter(tester, port, _FauxEnregistrement());
      await toucher(tester, _demander);
      await toucher(tester, find.text(d.suppression.confirmerAction));
      expect(port.demandes, <String?>[null]);
    });

    testWidgets('annuler la demande en cours', (WidgetTester tester) async {
      final _FauxPort port = _FauxPort(depart: _enCours());
      await _monter(tester, port, _FauxEnregistrement());
      await toucher(tester, _annuler);
      expect(port.annulations, 1);
      _ditEnHaut(tester, d.suppression.demandeAnnulee);
      expect(_demander, findsOneWidget);
      expect(_annuler, findsNothing);
    });

    // L'academie a repondu : la page montre ce qu'elle a confirme, meme si la
    // situation ne se relit pas.
    testWidgets('demande acceptee, relecture en echec : la demande est en '
        'cours, avec ses dates', (WidgetTester tester) async {
      final _FauxPort port = _FauxPort()..erreurEnsuite = Exception('panne');
      await _monter(tester, port, _FauxEnregistrement());
      await toucher(tester, _demander);
      await toucher(tester, find.text(d.suppression.confirmerAction));
      _ditEnHaut(tester, d.suppression.demandeEnvoyee);
      final DemandeSuppression demande = _enCours().demande!;
      void enCours() {
        expect(find.byKey(MesDonneesPage.aucuneDemandeKey), findsNothing);
        expect(_demander, findsNothing);
        expect(find.text(d.suppression.enCoursTitre), findsOneWidget);
        expect(
          find.text(
            d.suppression.enCoursDetail(
              demandee: dateDeLAppareil(demande.demandeeLe),
              echeance: dateDeLAppareil(demande.echeanceLe),
            ),
          ),
          findsOneWidget,
        );
        expect(_annuler, findsOneWidget);
      }

      enCours();
      // Les relances automatiques s'epuisent.
      await tester.pump(const Duration(minutes: 1));
      await tester.pump(const Duration(minutes: 1));
      enCours();
      expect(find.text(d.suppression.sansReponse), findsNothing);

      // Et s'annule de la meme facon.
      await toucher(tester, _annuler);
      expect(port.annulations, 1);
      _ditEnHaut(tester, d.suppression.demandeAnnulee);
      expect(find.byKey(MesDonneesPage.aucuneDemandeKey), findsOneWidget);
      expect(find.text(d.suppression.enCoursTitre), findsNothing);
      await tester.pump(const Duration(minutes: 2));
    });

    testWidgets('une situation relue remplace celle que l academie venait de '
        'confirmer', (WidgetTester tester) async {
      final _FauxPort port = _FauxPort()..erreurEnsuite = Exception('panne');
      await _monter(tester, port, _FauxEnregistrement());
      await toucher(tester, _demander);
      await toucher(tester, find.text(d.suppression.confirmerAction));
      expect(find.text(d.suppression.enCoursTitre), findsOneWidget);
      // Annulee depuis un autre appareil.
      port
        ..erreurSituation = null
        ..erreurEnsuite = null
        ..etat = _vide();
      ProviderScope.containerOf(tester.element(find.byType(MesDonneesPage)))
          .invalidate(situationSuppressionProvider);
      await stabiliser(tester);
      expect(find.byKey(MesDonneesPage.aucuneDemandeKey), findsOneWidget);
      expect(find.text(d.suppression.enCoursTitre), findsNothing);
    });

    testWidgets('un echec le dit, le compte n a pas change', (
      WidgetTester tester,
    ) async {
      final _FauxPort port = _FauxPort()..erreurAction = Exception('panne');
      await _monter(tester, port, _FauxEnregistrement());
      await toucher(tester, _demander);
      await toucher(tester, find.text(d.suppression.confirmerAction));
      _ditEnHaut(tester, d.suppression.echec);
      expect(find.text(d.suppression.demandeEnvoyee), findsNothing);
      expect(_demander, findsOneWidget);
    });

    testWidgets('hors ligne, rien ne part et la phrase dit de se '
        'reconnecter', (WidgetTester tester) async {
      final _FauxPort port = _FauxPort(depart: _enCours());
      await _monter(tester, port, _FauxEnregistrement(), horsLigne: true);
      await toucher(tester, _annuler);
      expect(port.annulations, 0);
      _ditEnHaut(tester, d.suppression.horsLigne);
      expect(_annuler, findsOneWidget);
    });
  });

  // La reponse se perd apres l'envoi : la demande est peut-etre enregistree. La
  // page ne dit ni qu'elle est partie, ni qu'elle ne l'est pas ; elle le verifie.
  group('reponse perdue', () {
    for (final bool arrive in const <bool>[true, false]) {
      testWidgets('demande ${arrive ? '' : 'non '}enregistree : la page ne '
          'propose que de verifier, puis dit ce qu il en est', (
        WidgetTester tester,
      ) async {
        final ReseauQuiSeCoupe reseau = ReseauQuiSeCoupe();
        final _FauxPort port = _FauxPort()
          ..reponse = Completer<void>()
          ..arrive = arrive;
        await _monter(tester, port, _FauxEnregistrement(), reseau: reseau);
        final Finder motif = find.descendant(
          of: find.byKey(MesDonneesPage.motifKey),
          matching: find.byType(EditableText),
        );
        await tester.enterText(motif, 'Nous déménageons');
        await toucher(tester, _demander);
        await toucher(tester, find.text(d.suppression.confirmerAction));
        await _perdreLaReponse(tester, port, reseau);

        expect(find.text(d.suppression.sansReponse), findsOneWidget);
        expect(find.text(d.suppression.horsLigne), findsNothing);
        expect(find.text(d.suppression.echec), findsNothing);
        // L'ancienne situation n'est plus montree, ni l'envoi repropose.
        expect(find.byKey(MesDonneesPage.aucuneDemandeKey), findsNothing);
        expect(_demander, findsNothing);
        expect(_verifier, findsOneWidget);

        await _retrouverLeReseau(tester, port, reseau);
        expect(_verifier, findsNothing);
        expect(port.demandes, <String?>['Nous déménageons']);
        if (arrive) {
          _ditEnHaut(tester, d.suppression.demandeEnvoyee);
          expect(find.text(d.suppression.enCoursTitre), findsOneWidget);
          expect(_annuler, findsOneWidget);
        } else {
          _ditEnHaut(tester, d.suppression.echec);
          expect(find.byKey(MesDonneesPage.aucuneDemandeKey), findsOneWidget);
          expect(
            tester.widget<EditableText>(motif).controller.text,
            'Nous déménageons',
          );
        }
      });

      testWidgets('annulation ${arrive ? '' : 'non '}enregistree : la page '
          'le verifie et le dit', (WidgetTester tester) async {
        final ReseauQuiSeCoupe reseau = ReseauQuiSeCoupe();
        final _FauxPort port = _FauxPort(depart: _enCours())
          ..reponse = Completer<void>()
          ..arrive = arrive;
        await _monter(tester, port, _FauxEnregistrement(), reseau: reseau);
        await toucher(tester, _annuler);
        await _perdreLaReponse(tester, port, reseau);
        expect(find.text(d.suppression.sansReponse), findsOneWidget);
        expect(find.text(d.suppression.enCoursTitre), findsNothing);
        expect(_annuler, findsNothing);

        await _retrouverLeReseau(tester, port, reseau);
        expect(port.annulations, 1);
        _ditEnHaut(
          tester,
          arrive ? d.suppression.demandeAnnulee : d.suppression.echec,
        );
        expect(_annuler, arrive ? findsNothing : findsOneWidget);
        expect(_demander, arrive ? findsOneWidget : findsNothing);
      });
    }

    testWidgets('reseau present mais aucune reponse : « Verifier ma demande » '
        'relit', (WidgetTester tester) async {
      final _FauxPort port = _FauxPort()..reponse = Completer<void>();
      await _monter(tester, port, _FauxEnregistrement());
      // Un premier essai refuse : sa phrase s'en va avec le second.
      port.erreurAction = const PermissionInsuffisante('x');
      await toucher(tester, _demander);
      await toucher(tester, find.text(d.suppression.confirmerAction));
      _ditEnHaut(tester, d.suppression.refuse);
      port.erreurAction = null;
      await toucher(tester, _demander);
      await toucher(tester, find.text(d.suppression.confirmerAction));
      expect(find.byType(AvisFlottant), findsNothing);
      port.erreurSituation = Exception('panne');
      port.reponse!.completeError(Exception('panne'));
      // Les relances automatiques s'epuisent, la page ne pretend toujours rien.
      await tester.pump(const Duration(minutes: 1));
      await tester.pump(const Duration(minutes: 1));
      expect(find.text(d.suppression.sansReponse), findsOneWidget);
      port.erreurSituation = null;
      await toucher(tester, _verifier);
      _ditEnHaut(tester, d.suppression.demandeEnvoyee);
      expect(find.text(d.suppression.enCoursTitre), findsOneWidget);
    });

    testWidgets('page quittee pendant l envoi : la situation se relit quand '
        'meme, sans erreur', (WidgetTester tester) async {
      final _FauxPort port = _FauxPort()..reponse = Completer<void>();
      final ProviderContainer conteneur = ProviderContainer(
        overrides: _surcharges(port, _FauxEnregistrement()),
      );
      addTearDown(conteneur.dispose);
      // Le Compte, dessous, ecoute la meme situation.
      conteneur.listen(mesDonneesDisponiblesProvider, (_, _) {});
      Widget hoteDe(Widget ecran) => UncontrolledProviderScope(
        container: conteneur,
        child: TranslationProvider(
          child: MaterialApp(
            theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
            builder: coucheAvisDeTest,
            home: ecran,
          ),
        ),
      );
      await tester.pumpWidget(hoteDe(const MesDonneesPage()));
      await stabiliser(tester);
      await toucher(tester, _demander);
      await toucher(tester, find.text(d.suppression.confirmerAction));
      final int lectures = port.lectures;
      await tester.pumpWidget(hoteDe(const SizedBox()));
      await stabiliser(tester);
      port.reponse!.completeError(Exception('coupure'));
      await stabiliser(tester);
      expect(tester.takeException(), isNull);
      expect(port.lectures, lectures + 1);
      expect(
        conteneur.read(situationSuppressionProvider).value?.demande,
        isNotNull,
      );
      // La page ou se lisait « Verifier ma demande » n'est plus la.
      _ditEnHaut(tester, d.suppression.sansReponse);
      expect(
        conteneur.read(avisEphemereProvider.notifier).nature,
        NatureAvis.echec,
      );
    });
  });

  group('lisibilite', () {
    for (final (String nom, Size taille) in <(String, Size)>[
      ('320 px', const Size(320, 700)),
      ('1440 px', const Size(1440, 900)),
    ]) {
      testWidgets('aucun debordement a $nom', (WidgetTester tester) async {
        await _monter(
          tester,
          _FauxPort(
            depart: _vide(
              dus: const <Montant>[Montant(4500, 'USD')],
              seances: 3,
            ),
          ),
          _FauxEnregistrement(),
          taille: taille,
        );
        expect(tester.takeException(), isNull);
        expect(_telecharger, findsOneWidget);
      });
    }
  });

  group('rubrique du Compte', () {
    Future<void> monterRubrique(
      WidgetTester tester,
      PortMesDonnees port, {
      required VoidCallback onOuvrir,
    }) => monterEcran(
      tester,
      Scaffold(body: RubriqueMesDonnees(onOuvrir: onOuvrir)),
      surcharges: <Override>[portMesDonneesProvider.overrideWithValue(port)],
    );

    testWidgets('visible quand le port repond, ouvre l ecran', (
      WidgetTester tester,
    ) async {
      int ouvertures = 0;
      await monterRubrique(tester, _FauxPort(), onOuvrir: () => ouvertures++);
      expect(find.byKey(RubriqueMesDonnees.ligneKey), findsOneWidget);
      await toucher(tester, find.text(d.ligne));
      expect(ouvertures, 1);
    });

    testWidgets('absente quand la capacite n existe pas', (
      WidgetTester tester,
    ) async {
      await monterRubrique(
        tester,
        const MesDonneesIndisponibles(),
        onOuvrir: () {},
      );
      expect(find.byKey(RubriqueMesDonnees.ligneKey), findsNothing);
      expect(find.text(d.ligne), findsNothing);
    });

    testWidgets('absente quand le serveur refuse ce compte', (
      WidgetTester tester,
    ) async {
      await monterRubrique(
        tester,
        _FauxPort(erreurSituation: const PermissionInsuffisante('x')),
        onOuvrir: () {},
      );
      expect(find.byKey(RubriqueMesDonnees.ligneKey), findsNothing);
    });

    // Onze appels refuses en quarante secondes a chaque ouverture du Compte de
    // la direction.
    testWidgets('un refus du serveur n est demande qu une fois', (
      WidgetTester tester,
    ) async {
      final _FauxPort port = _FauxPort(
        erreurSituation: const PermissionInsuffisante('x'),
      );
      await monterRubrique(tester, port, onOuvrir: () {});
      await tester.pump(const Duration(minutes: 1));
      expect(port.lectures, 1);
    });

    test('la relance : aucune sur un refus ou une capacite absente', () {
      expect(
        relanceSituationSuppression(0, const PermissionInsuffisante('x')),
        isNull,
      );
      expect(
        relanceSituationSuppression(0, const CapaciteIndisponible('x')),
        isNull,
      );
      expect(relanceSituationSuppression(0, Exception('panne')), isNotNull);
    });

    testWidgets('presente sur une panne : la page dira l echec', (
      WidgetTester tester,
    ) async {
      await monterRubrique(
        tester,
        _FauxPort(erreurSituation: Exception('panne')),
        onOuvrir: () {},
      );
      expect(find.byKey(RubriqueMesDonnees.ligneKey), findsOneWidget);
    });

    test('une capacite indisponible se dit CapaciteIndisponible', () {
      expect(
        const MesDonneesIndisponibles().situation(),
        throwsA(isA<CapaciteIndisponible>()),
      );
    });
  });

  group('arabe', () {
    test('chaque pluriel de jours et de seances est traduit', () async {
      final Traductions ar = await AppLocale.ar.build();
      final suppression = ar.compte.donnees.suppression;
      final Set<String> intros = <String>{
        for (final int n in <int>[0, 1, 2, 3, 11, 100]) suppression.intro(n: n),
      };
      expect(intros, hasLength(6), reason: 'zero, one, two, few, many, other');
      final Set<String> consequences = <String>{
        for (final int n in <int>[0, 1, 2, 3, 11, 100])
          suppression.confirmerConsequence(n: n),
      };
      expect(consequences, hasLength(6));
      final Set<String> seances = <String>{
        for (final int n in <int>[0, 1, 2, 3, 11, 100])
          suppression.seancesDetail(n: n),
      };
      expect(seances, hasLength(6));
      // Le nombre est isole dans le texte arabe, jamais colle au latin.
      expect(suppression.intro(n: 3), contains('\u2068'));
      expect(
        suppression.soldeDetail(montant: '45 USD'),
        contains('\u206845 USD\u2069'),
      );
    });
  });
}
