// H21 (directeur, 18/12/2026 : « tu permets a l'enseignant accepte de
// modifier dans son profil la bio ») : « Ma bio et ma fiche ».
//
// - sans bio, le champ « Ma bio » est prerempli par le texte de l'academie
//   (le meme que sa fiche), avec « Écrite par l'académie » ; l'enregistrer
//   tel quel n'ecrit rien (la fiche continue de dire « l'academie ») ;
// - avec une bio, le champ la porte ; la modifier l'envoie ;
// - le serveur refuse un telephone, un courriel ou un lien : la phrase le dit
//   sous le champ, rien n'est ecrit ;
// - plus de 500 caracteres : la phrase le dit, aucun appel ;
// - « Enregistrer » montre son attente ;
// - « Voir ma fiche » ouvre sa fiche publique, seulement quand elle existe ;
// - la phrase d'en-tete est courte, puis « Lire la suite » deplie le reste.
// - Captures (CAPTURE_DIR) : 412 et 1280.
//
// Donnees fictives.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/attente_classe/modele_attente.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/core/widgets/texte_tout_lire.dart';
import 'package:rewayah_academy/features/attente_classe/presentation_familles_page.dart';
import 'package:rewayah_academy/features/nos_enseignants/libelles_nos_enseignants.dart';
import 'package:rewayah_academy/features/nos_enseignants/port_nos_enseignants.dart';
import 'package:rewayah_academy/features/nos_enseignants/routes_nos_enseignants.dart';

import '../../capture/outil_capture.dart'
    show capturerVue, chargerPolicesDuDepot, masquerRubanDebug, sautSansCapture;
import '../../support/aucun_mot_coupe.dart';
import '../../support/garde_interface.dart';
import '../../support/harnais.dart';
import '../../support/monter_recrutement.dart';

const String _moi = 'ens-mariam';

const FicheEnseignantVitrine _ficheSansBio = FicheEnseignantVitrine(
  personne: EnseignantVitrine(
    id: _moi,
    prenom: 'Mariam',
    initiale: 'T',
    genre: 'female',
    langues: <String>['francais', 'english'],
    fuseau: 'Africa/Abidjan',
  ),
  fuseau: 'Africa/Abidjan',
  parcours: ParcoursDeclare(
    langueMaternelle: 'francais',
    memorisation: 'coran_entier',
    riwayat: <String>['hafs'],
  ),
);

const String _maBio =
    "J'enseigne avec patience, et j'aime voir mes élèves progresser.";

class _PortFiche implements PortNosEnseignants {
  _PortFiche(this.laFiche);

  final FicheEnseignantVitrine? laFiche;

  @override
  Future<PageCurseur<EnseignantVitrine>> lister({
    String? recherche,
    String? genre,
    String? langue,
    List<String>? fuseaux,
    String? curseur,
    int taille = taillePageVitrine,
  }) async => const PageCurseur<EnseignantVitrine>.vide();

  @override
  Future<ValeursFiltresVitrine> filtres() async =>
      const ValeursFiltresVitrine();

  @override
  Future<FicheEnseignantVitrine?> fiche(String id) async =>
      id == _moi ? laFiche : null;
}

class _PortPresentation implements PortPresentationEnseignant {
  _PortPresentation({this.mot, this.refuse = false});

  String? mot;
  bool refuse;
  Completer<void>? attente;
  final List<String?> mots = <String?>[];

  @override
  Future<PresentationAuxFamilles> lire() async => PresentationAuxFamilles(
    montre: true,
    confirme: true,
    paysResidence: 'CI',
    mot: mot,
  );

  @override
  Future<void> regler({
    required bool montre,
    String? paysOrigine,
    String? paysResidence,
    String? mot,
  }) async {
    final Completer<void>? a = attente;
    if (a != null) await a.future;
    if (refuse) throw const BioRefusee();
    mots.add(mot);
    this.mot = mot;
  }
}

FicheEnseignantVitrine _avecBio(String bio) => FicheEnseignantVitrine(
  personne: _ficheSansBio.personne,
  fuseau: _ficheSansBio.fuseau,
  mot: bio,
  bioEcrite: true,
  parcours: _ficheSansBio.parcours,
);

Finder _cle(String cle) => find.byKey(ValueKey<String>(cle));

String _texteDuChamp(WidgetTester tester) =>
    tester.widget<TextField>(_cle('presentation-bio')).controller!.text;

Future<void> _page(
  WidgetTester tester,
  _PortPresentation port, {
  FicheEnseignantVitrine? fiche = _ficheSansBio,
  double largeur = 412,
  double hauteur = 3000,
  double echelle = 1,
}) => monterRecrutement(
  tester,
  chemin: '/enseignant/profil/presentation',
  ecran: (_) => const PresentationFamillesPage(),
  autres: <String>[
    '/enseignant/profil',
    RoutesNosEnseignants.fichePour(RoutesNosEnseignants.liste, _moi),
  ],
  largeur: largeur,
  hauteur: hauteur,
  echelle: echelle,
  surcharges: <Override>[
    sourceSessionProvider.overrideWithValue(
      FausseSourceSession(
        const SessionState(
          resolue: true,
          role: AppRole.teacher,
          profileId: _moi,
          accountStatus: AccountStatus.active,
          lectureProfil: LectureProfil.presente,
        ),
      ),
    ),
    portPresentationEnseignantProvider.overrideWithValue(port),
    portNosEnseignantsProvider.overrideWithValue(_PortFiche(fiche)),
  ],
);

/// Le texte de l'academie tel que le champ le porte (sans les isolats
/// bidirectionnels de la fiche).
String _academieDansLeChamp(FicheEnseignantVitrine f) =>
    texteAcademie(f).replaceAll(RegExp('[\u2066-\u2069]'), '');

void main() {
  setUpAll(chargerPolicesDuDepot);
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  final f = t.suiviAttente.presentation;

  group('Ma bio', () {
    testWidgets(
      'sans bio : le texte de l academie, « Écrite par l académie »',
      (WidgetTester tester) async {
        await _page(tester, _PortPresentation());
        expect(find.text(f.titre), findsWidgets);
        expect(find.text(f.bio), findsOneWidget);
        expect(_texteDuChamp(tester), _academieDansLeChamp(_ficheSansBio));
        expect(
          _texteDuChamp(tester),
          "Je m'appelle Mariam. J'habite en Côte d'Ivoire et j'enseigne le "
          "Coran à Rewayah Academy. Je parle français depuis l'enfance\u00a0; "
          "en cours, j'explique en français et anglais.",
        );
        expect(find.text(f.bioAcademie), findsOneWidget);
        expect(find.text(f.bioAide), findsNothing);
        expect(
          find.byKey(PresentationFamillesPage.cleVoirFiche),
          findsOneWidget,
        );
        verifierUnSeulBoutonPlein(tester);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('enregistrer le texte de l academie tel quel n ecrit rien', (
      WidgetTester tester,
    ) async {
      final _PortPresentation port = _PortPresentation();
      await _page(tester, port);
      await tester.ensureVisible(_cle('presentation-enregistrer'));
      await tester.tap(_cle('presentation-enregistrer'));
      await laisser(tester);
      expect(port.mots, <String?>[null]);
      expect(find.text(f.enregistre), findsOneWidget);
    });

    testWidgets('modifier le texte de l academie l ecrit comme bio', (
      WidgetTester tester,
    ) async {
      final _PortPresentation port = _PortPresentation();
      await _page(tester, port);
      await tester.enterText(_cle('presentation-bio'), _maBio);
      await tester.pump();
      // Ce n'est plus le texte de l'academie : la phrase d'aide change.
      expect(find.text(f.bioAcademie), findsNothing);
      expect(find.text(f.bioAide), findsOneWidget);
      await tester.ensureVisible(_cle('presentation-enregistrer'));
      await tester.tap(_cle('presentation-enregistrer'));
      await laisser(tester);
      expect(port.mots, <String?>[_maBio]);
      expect(find.text(f.enregistre), findsOneWidget);
    });

    testWidgets('avec une bio : le champ la porte, sans « académie »', (
      WidgetTester tester,
    ) async {
      final _PortPresentation port = _PortPresentation(mot: _maBio);
      await _page(tester, port, fiche: _avecBio(_maBio));
      expect(_texteDuChamp(tester), _maBio);
      expect(find.text(f.bioAide), findsOneWidget);
      expect(find.text(f.bioAcademie), findsNothing);
      // L'enregistrer tel quel la garde (elle est a lui).
      await tester.ensureVisible(_cle('presentation-enregistrer'));
      await tester.tap(_cle('presentation-enregistrer'));
      await laisser(tester);
      expect(port.mots, <String?>[_maBio]);
    });

    testWidgets('le serveur refuse un telephone : la phrase sous le champ', (
      WidgetTester tester,
    ) async {
      final _PortPresentation port = _PortPresentation(refuse: true);
      await _page(tester, port);
      await tester.enterText(
        _cle('presentation-bio'),
        'Appelez-moi au 06 12 34 56 78.',
      );
      await tester.pump();
      await tester.ensureVisible(_cle('presentation-enregistrer'));
      await tester.tap(_cle('presentation-enregistrer'));
      await laisser(tester);
      expect(port.mots, isEmpty);
      expect(find.text(f.bioRefusee), findsOneWidget);
      expect(
        f.bioRefusee,
        'Votre bio ne peut contenir ni numéro de téléphone, ni adresse de '
        'courriel, ni lien\u00a0: les familles vous écrivent dans '
        "l'application.",
      );
      // Pas de « Changement enregistré », pas d'echec general non plus.
      expect(find.text(f.enregistre), findsNothing);
      expect(find.text(f.erreur), findsNothing);
      // Corriger efface la phrase.
      await tester.enterText(_cle('presentation-bio'), _maBio);
      await laisser(tester);
      expect(find.text(f.bioRefusee), findsNothing);
    });

    testWidgets('plus de 500 caracteres : la phrase, aucun appel', (
      WidgetTester tester,
    ) async {
      final _PortPresentation port = _PortPresentation();
      await _page(tester, port);
      await tester.enterText(_cle('presentation-bio'), 'a' * 501);
      await tester.pump();
      await tester.ensureVisible(_cle('presentation-enregistrer'));
      await tester.tap(_cle('presentation-enregistrer'));
      await laisser(tester);
      expect(port.mots, isEmpty);
      expect(find.text(f.bioTropLongue), findsOneWidget);
    });

    testWidgets('« Enregistrer » montre son attente', (
      WidgetTester tester,
    ) async {
      final _PortPresentation port = _PortPresentation()
        ..attente = Completer<void>();
      await _page(tester, port);
      await tester.ensureVisible(_cle('presentation-enregistrer'));
      await tester.tap(_cle('presentation-enregistrer'));
      await tester.pump();
      expect(
        tester
            .widget<ActionPrincipale>(_cle('presentation-enregistrer'))
            .enCours,
        isTrue,
      );
      port.attente!.complete();
      await laisser(tester);
      expect(
        tester
            .widget<ActionPrincipale>(_cle('presentation-enregistrer'))
            .enCours,
        isFalse,
      );
      expect(find.text(f.enregistre), findsOneWidget);
    });

    testWidgets('« Voir ma fiche » ouvre sa fiche publique', (
      WidgetTester tester,
    ) async {
      await _page(tester, _PortPresentation());
      await tester.ensureVisible(
        find.byKey(PresentationFamillesPage.cleVoirFiche),
      );
      await tester.tap(find.byKey(PresentationFamillesPage.cleVoirFiche));
      await laisser(tester);
      expect(
        find.text(
          'temoin:${RoutesNosEnseignants.fichePour(RoutesNosEnseignants.liste, _moi)}',
        ),
        findsOneWidget,
      );
    });

    testWidgets('sans fiche lisible : la bio reste modifiable, sans lien', (
      WidgetTester tester,
    ) async {
      final _PortPresentation port = _PortPresentation();
      await _page(tester, port, fiche: null);
      expect(find.byKey(PresentationFamillesPage.cleVoirFiche), findsNothing);
      expect(_texteDuChamp(tester), isEmpty);
      expect(find.text(f.bioAide), findsOneWidget);
      await tester.enterText(_cle('presentation-bio'), _maBio);
      await tester.pump();
      await tester.ensureVisible(_cle('presentation-enregistrer'));
      await tester.tap(_cle('presentation-enregistrer'));
      await laisser(tester);
      expect(port.mots, <String?>[_maBio]);
    });

    testWidgets('la phrase d en-tete : courte, puis « Lire la suite »', (
      WidgetTester tester,
    ) async {
      await _page(tester, _PortPresentation());
      expect(find.byType(TexteToutLire), findsOneWidget);
      expect(find.text(f.phrase), findsOneWidget);
      expect(find.text(f.phraseSuite), findsNothing);
      expect(find.text(t.commun.texteLong.lireLaSuite), findsOneWidget);
      await tester.tap(find.byKey(TexteToutLire.cleLien));
      await laisser(tester);
      expect(find.byKey(TexteToutLire.cleSuite), findsOneWidget);
      expect(find.text(f.phraseSuite), findsOneWidget);
    });

    for (final (String nom, double largeur, double echelle)
        in <(String, double, double)>[
          ('320 px, texte x2', 320, 2),
          ('1440 px', 1440, 1),
        ]) {
      testWidgets('$nom : aucun debordement, aucun mot coupe', (
        WidgetTester tester,
      ) async {
        await _page(
          tester,
          _PortPresentation(),
          largeur: largeur,
          echelle: echelle,
        );
        expect(tester.takeException(), isNull);
        verifierEcranSansMotCoupe(tester);
      });
    }
  });

  // Les captures du lot : 412 et 1280, vraies polices. Jamais sans
  // CAPTURE_DIR (CAPTURE_DIR=docs/current/captures/E2E/H21).
  group('Capture : H21 (ma bio)', skip: sautSansCapture, () {
    for (final double largeur in <double>[412, 1280]) {
      testWidgets('bio-1-texte-academie-${largeur.toInt()}', (
        WidgetTester tester,
      ) async {
        masquerRubanDebug();
        await _page(
          tester,
          _PortPresentation(),
          largeur: largeur,
          hauteur: 1100,
        );
        debugPrint(
          'PNG ${await capturerVue(tester, 'bio-1-texte-academie-${largeur.toInt()}')}',
        );
      });

      testWidgets('bio-2-bio-ecrite-${largeur.toInt()}', (
        WidgetTester tester,
      ) async {
        masquerRubanDebug();
        await _page(
          tester,
          _PortPresentation(mot: _maBio),
          fiche: _avecBio(_maBio),
          largeur: largeur,
          hauteur: 1100,
        );
        debugPrint(
          'PNG ${await capturerVue(tester, 'bio-2-bio-ecrite-${largeur.toInt()}')}',
        );
      });

      testWidgets('bio-3-telephone-refuse-${largeur.toInt()}', (
        WidgetTester tester,
      ) async {
        masquerRubanDebug();
        await _page(
          tester,
          _PortPresentation(refuse: true),
          largeur: largeur,
          hauteur: 1100,
        );
        await tester.enterText(
          _cle('presentation-bio'),
          'Je suis disponible pour vos enfants. Appelez-moi au 06 12 34 56 78.',
        );
        await tester.pump();
        await tester.ensureVisible(_cle('presentation-enregistrer'));
        await tester.tap(_cle('presentation-enregistrer'));
        await laisser(tester);
        await tester.ensureVisible(_cle('presentation-bio'));
        await laisser(tester);
        debugPrint(
          'PNG ${await capturerVue(tester, 'bio-3-telephone-refuse-${largeur.toInt()}')}',
        );
      });
    }
  });
}
