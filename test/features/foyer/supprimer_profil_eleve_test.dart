// SUPPRIMER : la ligne « Supprimer le profil de … » de la fiche d'un enfant.
// Confirmation qui dit la consequence ; succes : le foyer est relu et la page
// y revient ; refus traduits ; hors ligne, rien ne part. Ce qui n'a pas abouti
// se lit en haut de l'ecran, page quittee comprise.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/appairage/service_appairage.dart';
import 'package:rewayah_academy/core/capacites/permission_insuffisante.dart';
import 'package:rewayah_academy/core/capacites/port_retraits_comptes.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/foyer/selection_eleve.dart';
import 'package:rewayah_academy/core/fraicheur/avis_ephemere.dart';
import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart'
    show AttenteVivante;
import 'package:rewayah_academy/core/widgets/confirm_destructive.dart';
import 'package:rewayah_academy/features/foyer/supprimer_profil_eleve.dart';

import '../../support/harnais.dart';
import '../../support/monter_recrutement.dart' show ReseauQuiSeCoupe;

class _Port implements PortRetraitsComptes {
  _Port(this.reponse);
  final Future<ResultatSuppressionEnfant> Function() reponse;
  final List<String> envois = <String>[];

  @override
  Future<ResultatSuppressionEnfant> supprimerProfilEnfant(String eleveId) {
    envois.add(eleveId);
    return reponse();
  }

  @override
  Future<PageCurseur<RetraitCompte>> lister({
    EtatRetraits etat = EtatRetraits.enCours,
    String? curseur,
  }) => throw UnimplementedError();

  @override
  Future<List<ResultatRestauration>> restaurer(List<String> ids) =>
      throw UnimplementedError();

  @override
  Future<List<ResultatRetrait>> retirer(
    List<String> ids, {
    String? motif,
    bool anonymiserMaintenant = false,
  }) => throw UnimplementedError();
}

const ProfilEleveFoyer _yasmine = ProfilEleveFoyer(
  eleveId: 'e1',
  prenom: 'Yasmine',
  nature: NatureProfilEleve.membreDuFoyer,
  mode: InterfaceMode.standard,
  camera: CameraPolicy.allowed,
);

Future<(_Port, List<String>)> _monter(
  WidgetTester tester,
  Future<ResultatSuppressionEnfant> Function() reponse, {
  bool horsLigne = false,
  ReseauQuiSeCoupe? reseau,
  List<String> foyer = const <String>['e1'],
  VoidCallback? onLecture,
}) async {
  final _Port port = _Port(reponse);
  final List<String> chemins = <String>[];
  await tester.pumpWidget(
    hote(
      // En bas de la fiche, comme dans la page : l'avis se pose en haut.
      Scaffold(
        body: Align(
          alignment: Alignment.bottomCenter,
          child: SupprimerProfilEleve(profil: _yasmine, onAller: chemins.add),
        ),
      ),
      avis: true,
      surcharges: <Override>[
        portRetraitsComptesProvider.overrideWithValue(port),
        horsLigneProvider.overrideWith(
          (Ref _) => reseau?.horsLigne ?? Stream<bool>.value(horsLigne),
        ),
        // Le foyer tel que le serveur le rend maintenant.
        elevesDuFoyerProvider.overrideWith((Ref _) async {
          onLecture?.call();
          return <EleveDuFoyer>[
            for (final String id in foyer)
              EleveDuFoyer(
                id: id,
                prenom: 'Yasmine',
                identifiantImmuable: 'STUDENT-AA-000001',
                mode: InterfaceMode.standard,
                camera: CameraPolicy.allowed,
              ),
          ];
        }),
      ],
    ),
  );
  await tester.pumpAndSettle();
  return (port, chemins);
}

ProviderContainer _conteneur(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(Navigator).first));

/// Ce que dit l'avis en haut de l'ecran.
String? _avis(WidgetTester tester) =>
    _conteneur(tester).read(avisEphemereProvider);

/// La personne ouvre une autre page.
Future<void> _quitter(WidgetTester tester) async {
  unawaited(
    tester
        .state<NavigatorState>(find.byType(Navigator).first)
        .pushReplacement<void, void>(
          MaterialPageRoute<void>(
            builder: (BuildContext _) =>
                const Scaffold(body: Center(child: Text('Ailleurs'))),
          ),
        ),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  expect(find.byType(SupprimerProfilEleve), findsNothing);
}

Future<void> _confirmer(WidgetTester tester) async {
  await _envoyer(tester);
  await tester.pumpAndSettle();
}

/// La confirmation, jusqu'a l'envoi : la reponse peut se faire attendre.
Future<void> _envoyer(WidgetTester tester) async {
  await tester.tap(find.text('Supprimer le profil de Yasmine'));
  await tester.pumpAndSettle();
  expect(find.text('Supprimer le profil de Yasmine ?'), findsWidgets);
  expect(find.textContaining('quitte ses classes'), findsWidgets);
  await tester.enterText(
    find.byKey(ConfirmDestructive.champSaisieKey),
    'Yasmine',
  );
  await tester.pump();
  await tester.tap(find.text('Oui, supprimer Yasmine'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  // Deux appuis rapides ne suppriment plus.
  testWidgets('prenom faux : rien ne part, le champ le dit et garde le focus', (
    tester,
  ) async {
    final (_Port port, List<String> chemins) = await _monter(
      tester,
      () async => ResultatSuppressionEnfant.retire,
    );
    await tester.tap(find.text('Supprimer le profil de Yasmine'));
    await tester.pumpAndSettle();
    // Le bouton de la feuille ne porte pas le libelle de la ligne.
    expect(find.text('Oui, supprimer Yasmine'), findsOneWidget);
    // « Supprimer le profil » ne reste que le titre du groupe, derriere.
    expect(find.text('Supprimer le profil'), findsOneWidget);

    // Deuxieme appui rapide, sans rien ecrire : refus.
    await tester.tap(find.text('Oui, supprimer Yasmine'));
    await tester.pumpAndSettle();
    expect(port.envois, isEmpty);
    expect(chemins, isEmpty);
    const String erreur =
        "Ce n'est pas le prénom Yasmine. Écrivez-le pour confirmer la suppression.";
    // Dette (b) : champ vide, la phrase dit quoi ecrire, avec le vrai prenom.
    const String vide = 'Écrivez le prénom Yasmine pour confirmer';
    expect(find.text(vide), findsOneWidget);
    expect(find.text(erreur), findsNothing);
    final EditableText champ = tester.widget<EditableText>(
      find.descendant(
        of: find.byKey(ConfirmDestructive.champSaisieKey),
        matching: find.byType(EditableText),
      ),
    );
    expect(champ.focusNode.hasFocus, isTrue);

    // Un autre prenom : toujours refuse.
    await tester.enterText(
      find.byKey(ConfirmDestructive.champSaisieKey),
      'Hakim',
    );
    await tester.pump();
    expect(find.text(vide), findsNothing, reason: 'la frappe efface l erreur');
    await tester.tap(find.text('Oui, supprimer Yasmine'));
    await tester.pumpAndSettle();
    expect(port.envois, isEmpty);
    expect(find.text(erreur), findsOneWidget);
  });

  testWidgets('prenom juste (casse et espaces libres) : la suppression part', (
    tester,
  ) async {
    final (_Port port, List<String> chemins) = await _monter(
      tester,
      () async => ResultatSuppressionEnfant.retire,
    );
    await tester.tap(find.text('Supprimer le profil de Yasmine'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(ConfirmDestructive.champSaisieKey),
      '  yasmine ',
    );
    await tester.pump();
    await tester.tap(find.text('Oui, supprimer Yasmine'));
    await tester.pumpAndSettle();
    expect(port.envois.single, 'e1');
    expect(chemins.single, Routes.tuteurFoyer);
  });

  testWidgets('succes : le foyer est relu, la page y revient', (tester) async {
    final (_Port port, List<String> chemins) = await _monter(
      tester,
      () async => ResultatSuppressionEnfant.retire,
    );
    await _confirmer(tester);
    expect(port.envois.single, 'e1');
    expect(chemins.single, Routes.tuteurFoyer);
  });

  testWidgets('renoncer : rien ne part', (tester) async {
    final (_Port port, _) = await _monter(
      tester,
      () async => ResultatSuppressionEnfant.retire,
    );
    await tester.tap(find.text('Supprimer le profil de Yasmine'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ne rien changer'));
    await tester.pumpAndSettle();
    expect(port.envois, isEmpty);
  });

  testWidgets('hors foyer : la phrase dit quoi faire', (tester) async {
    final (_, List<String> chemins) = await _monter(
      tester,
      () async => ResultatSuppressionEnfant.horsFoyer,
    );
    await _confirmer(tester);
    expect(chemins, isEmpty);
    expect(_avis(tester), contains('Écrivez à la direction'));
  });

  testWidgets('refus de droit', (tester) async {
    await _monter(
      tester,
      () async => throw const PermissionInsuffisante('SUPPRIMER'),
    );
    await _confirmer(tester);
    expect(
      find.text(
        'Votre compte ne peut pas supprimer ce profil. Écrivez à la direction.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('D2 : refus, mais le profil a deja quitte le foyer (retire '
      'par la direction) : etat propre, le foyer est relu, la page y revient', (
    tester,
  ) async {
    final (_, List<String> chemins) = await _monter(
      tester,
      () async => throw const PermissionInsuffisante('SUPPRIMER'),
      foyer: const <String>[],
    );
    await _confirmer(tester);
    expect(chemins.single, Routes.tuteurFoyer);
    expect(_avis(tester), isNull);
  });

  testWidgets('hors ligne : rien ne part', (tester) async {
    final (_Port port, _) = await _monter(
      tester,
      () async => ResultatSuppressionEnfant.retire,
      horsLigne: true,
    );
    await _confirmer(tester);
    expect(port.envois, isEmpty);
    expect(find.textContaining('le réseau est absent'), findsOneWidget);
  });

  // La reponse se perd apres l'envoi : le profil est peut-etre supprime.
  group('reponse perdue', () {
    const String verifier =
        "La suppression n'a pas pu être confirmée. "
        'Rouvrez le foyer pour vérifier avant de réessayer.';

    testWidgets(
      'reseau coupe pendant l envoi : jamais « rien n est parti », la '
      'phrase dit ou verifier',
      (tester) async {
        final ReseauQuiSeCoupe reseau = ReseauQuiSeCoupe();
        final Completer<ResultatSuppressionEnfant> reponse =
            Completer<ResultatSuppressionEnfant>();
        final (_Port port, List<String> chemins) = await _monter(
          tester,
          () => reponse.future,
          reseau: reseau,
        );
        await _envoyer(tester);
        reseau.couper();
        await tester.pump();
        reponse.completeError(Exception('coupure'));
        await tester.pumpAndSettle();
        expect(port.envois, <String>['e1']);
        expect(chemins, isEmpty);
        expect(find.text(verifier), findsOneWidget);
        expect(find.textContaining("Rien n'est parti"), findsNothing);
      },
    );

    testWidgets(
      'reseau present, le profil n est plus au foyer : c est fait, la '
      'page y revient',
      (tester) async {
        final (_, List<String> chemins) = await _monter(
          tester,
          () async => throw Exception('panne'),
          foyer: const <String>[],
        );
        await _confirmer(tester);
        expect(chemins.single, Routes.tuteurFoyer);
        expect(_avis(tester), isNull);
      },
    );

    testWidgets('reseau present, le profil est encore au foyer : la phrase '
        'reste prudente', (tester) async {
      final (_, List<String> chemins) = await _monter(
        tester,
        () async => throw Exception('panne'),
      );
      await _confirmer(tester);
      expect(chemins, isEmpty);
      expect(find.text(verifier), findsOneWidget);
    });

    testWidgets('page quittee pendant l envoi : la phrase se lit la ou l on '
        'est, la page ne change pas', (tester) async {
      final Completer<ResultatSuppressionEnfant> reponse =
          Completer<ResultatSuppressionEnfant>();
      final (_, List<String> chemins) = await _monter(
        tester,
        () => reponse.future,
      );
      await _envoyer(tester);
      await _quitter(tester);
      reponse.completeError(Exception('coupure'));
      await tester.pumpAndSettle();
      expect(find.text(verifier), findsOneWidget);
      expect(find.text('Ailleurs'), findsOneWidget);
      expect(chemins, isEmpty);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('un second essai reussit : l echec du premier s en va', (
    tester,
  ) async {
    bool panne = true;
    final (_Port port, List<String> chemins) = await _monter(
      tester,
      () async => panne
          ? ResultatSuppressionEnfant.horsFoyer
          : ResultatSuppressionEnfant.retire,
    );
    await _confirmer(tester);
    expect(_avis(tester), isNotNull);
    panne = false;
    await _confirmer(tester);
    expect(port.envois, <String>['e1', 'e1']);
    expect(chemins.single, Routes.tuteurFoyer);
    expect(_avis(tester), isNull);
  });

  testWidgets('page quittee pendant l envoi, profil supprime : le foyer est '
      'relu, personne n est ramene au Foyer', (tester) async {
    final Completer<ResultatSuppressionEnfant> reponse =
        Completer<ResultatSuppressionEnfant>();
    int lectures = 0;
    final (_, List<String> chemins) = await _monter(
      tester,
      () => reponse.future,
      onLecture: () => lectures++,
    );
    final ProviderContainer conteneur = _conteneur(tester);
    conteneur.listen(elevesDuFoyerProvider, (_, _) {});
    await tester.pumpAndSettle();
    expect(lectures, 1);
    await _envoyer(tester);
    await _quitter(tester);
    reponse.complete(ResultatSuppressionEnfant.retire);
    await tester.pumpAndSettle();
    expect(lectures, 2);
    expect(chemins, isEmpty);
    expect(_avis(tester), isNull);
  });

  // H11 (directeur, 18/12/2026 : « les états de chargement partout ») :
  // supprimer un profil est un geste sensible ; pendant l'envoi, la ligne
  // montre l'anneau d'attente partage et ne repart pas. Contre-epreuve du
  // 18/12 : sans `enCours` sur la ligne, aucun anneau.
  testWidgets('pendant l envoi : l anneau d attente sur la ligne, un seul '
      'envoi', (tester) async {
    final Completer<ResultatSuppressionEnfant> reponse =
        Completer<ResultatSuppressionEnfant>();
    final (_Port port, List<String> chemins) = await _monter(
      tester,
      () => reponse.future,
    );
    await tester.tap(find.text('Supprimer le profil de Yasmine'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(ConfirmDestructive.champSaisieKey),
      'Yasmine',
    );
    await tester.pump();
    await tester.tap(find.text('Oui, supprimer Yasmine'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(AttenteVivante), findsOneWidget);
    await tester.tap(
      find.text('Supprimer le profil de Yasmine'),
      warnIfMissed: false,
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(port.envois, hasLength(1));

    reponse.complete(ResultatSuppressionEnfant.retire);
    await tester.pumpAndSettle();
    expect(find.byType(AttenteVivante), findsNothing);
    expect(chemins.single, Routes.tuteurFoyer);
  });
}
