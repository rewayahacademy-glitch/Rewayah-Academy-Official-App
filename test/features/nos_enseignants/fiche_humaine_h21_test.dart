// H21 (directeur, 18/12/2026, maquette B, « un mini CV ») : la fiche « Nos
// enseignants » parle a la premiere personne.
//
// 1. Le contrat : `bio_ecrite`, la langue maternelle, les ages des eleves, les
//    debutants.
// 2. Le lieu : « au Nigéria », « en Guinée », « aux États-Unis », « à
//    Maurice »... ; « in the United States » ; « في ».
// 3. Le texte de l'academie, phrase a phrase, en francais exact.
// 4. Les lignes : rien de negatif (« aucune », « non », une lecture sans les
//    regles n'ont pas de ligne), les ages simplement, les riwayat dans l'ordre
//    des dix lecteurs.
// 5. La fiche : un homme qui recite Hafs seul, une femme qui recite quatre
//    riwayat, un prenom en ecriture arabe avec sa bio, une personne sans
//    reponse ; le pied (qui a ecrit quoi) ; l'enseignant accepte ouvre sa
//    propre fiche, jamais celle d'un collegue.
// 6. Captures (CAPTURE_DIR) : 412, 1280 et 1440, vraies polices.
//
// Donnees fictives.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/i18n/isolat_bidi.dart' show isolerSens;
import 'package:rewayah_academy/core/i18n/isolation_bidi.dart';
import 'package:rewayah_academy/core/i18n/prepositions_pays.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/widgets/pays_enseignant.dart';
import 'package:rewayah_academy/core/widgets/texte_tout_lire.dart';
import 'package:rewayah_academy/features/nos_enseignants/fiche_enseignant_vitrine_page.dart';
import 'package:rewayah_academy/features/nos_enseignants/libelles_nos_enseignants.dart';
import 'package:rewayah_academy/features/nos_enseignants/port_nos_enseignants.dart';

import '../../capture/outil_capture.dart';
import '../../support/aucun_mot_coupe.dart';
import '../../support/garde_interface.dart';
import '../../support/harnais.dart';

// ---------------------------------------------------------------------------
// Donnees fictives.

/// Une femme, au Nigeria, qui recite quatre riwayat (la maquette B).
const FicheEnseignantVitrine _sahura = FicheEnseignantVitrine(
  personne: EnseignantVitrine(
    id: 'ens-sahura',
    prenom: 'Sahura',
    initiale: 'B',
    genre: 'female',
    langues: <String>['english', 'ar', 'ha'],
    fuseau: 'Africa/Lagos',
  ),
  fuseau: 'Africa/Lagos',
  parcours: ParcoursDeclare(
    langueMaternelle: 'ar',
    memorisation: 'coran_entier',
    lecture: 'tajwid_enseigne',
    riwayat: <String>['khalaf_an_hamza', 'hafs', 'as_susi', 'warsh'],
    ijaza: 'oui',
    publics: <String>['14_17'],
    debutants: 'oui',
  ),
);

/// Un homme, au Mali, qui recite Hafs seul ; des reponses « non » qui ne
/// donnent aucune ligne.
const FicheEnseignantVitrine _ousmane = FicheEnseignantVitrine(
  personne: EnseignantVitrine(
    id: 'ens-ousmane',
    prenom: 'Ousmane',
    initiale: 'K',
    genre: 'male',
    langues: <String>['francais', 'bm'],
    fuseau: 'Africa/Bamako',
  ),
  fuseau: 'Africa/Bamako',
  parcours: ParcoursDeclare(
    langueMaternelle: 'bm',
    memorisation: 'juz_5',
    lecture: 'lecture_sans_regles_tajwid',
    riwayat: <String>['hafs'],
    ijaza: 'non',
    publics: <String>['6_9', 'adultes'],
    debutants: 'non',
  ),
);

/// Un prenom en ecriture arabe, aux Emirats, avec sa bio.
const String _bioAicha = 'أحب تعليم القرآن للصغار والكبار، بصبر ولطف.';

const FicheEnseignantVitrine _aicha = FicheEnseignantVitrine(
  personne: EnseignantVitrine(
    id: 'ens-aicha',
    prenom: 'عائشة',
    initiale: 'M',
    genre: 'female',
    langues: <String>['ar', 'english'],
    fuseau: 'Asia/Dubai',
  ),
  fuseau: 'Asia/Dubai',
  mot: _bioAicha,
  bioEcrite: true,
  parcours: ParcoursDeclare(
    langueMaternelle: 'ar',
    memorisation: 'de_10_a_29_juz',
    lecture: 'tajwid_applique',
    riwayat: <String>['warsh', 'qalun'],
    publics: <String>['10_13', '14_17', 'adultes'],
  ),
);

/// Une personne sans reponse : son prenom seul.
const FicheEnseignantVitrine _idriss = FicheEnseignantVitrine(
  personne: EnseignantVitrine(id: 'ens-idriss', prenom: 'Idriss'),
);

const Map<String, FicheEnseignantVitrine> _fiches =
    <String, FicheEnseignantVitrine>{
      'ens-sahura': _sahura,
      'ens-ousmane': _ousmane,
      'ens-aicha': _aicha,
      'ens-idriss': _idriss,
    };

class _Port implements PortNosEnseignants {
  final List<String> lues = <String>[];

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
  Future<FicheEnseignantVitrine?> fiche(String id) async {
    lues.add(id);
    return _fiches[id];
  }
}

List<Override> _surcharges(
  _Port port, {
  AppRole role = AppRole.guardian,
  String profileId = 'tuteur-1',
}) => <Override>[
  sourceSessionProvider.overrideWithValue(
    FausseSourceSession(
      SessionState(
        resolue: true,
        role: role,
        profileId: profileId,
        accountStatus: AccountStatus.active,
        lectureProfil: LectureProfil.presente,
      ),
    ),
  ),
  serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
  portNosEnseignantsProvider.overrideWithValue(port),
];

Future<void> _monter(
  WidgetTester tester,
  String id, {
  _Port? port,
  AppRole role = AppRole.guardian,
  String profileId = 'tuteur-1',
  Size taille = const Size(412, 2400),
}) async {
  fixerVueCapture(tester, taille, 1);
  await tester.pumpWidget(
    hote(
      FicheEnseignantVitrinePage(id: id, onRetour: () {}),
      surcharges: _surcharges(
        port ?? _Port(),
        role: role,
        profileId: profileId,
      ),
    ),
  );
  await stabiliser(tester);
}

/// L'espace insecable du francais, avant « ; ».
const String _nb = '\u00a0';

void main() {
  setUpAll(chargerPolicesDuDepot);
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  group('Le contrat du serveur', () {
    test('la bio ecrite, la langue maternelle, les ages, les debutants', () {
      final FicheEnseignantVitrine f = FicheEnseignantVitrine.depuisJson(
        const <String, Object?>{
          'id': 'p1',
          'prenom': 'Sahura',
          'mot': 'Ma bio.',
          'bio_ecrite': true,
          'parcours': <String, Object?>{
            'langue_maternelle': 'ar',
            'publics': <Object?>['14_17', '', 3],
            'debutants': 'oui',
          },
        },
      );
      expect(f.bioEcrite, isTrue);
      expect(f.bio, 'Ma bio.');
      expect(f.parcours.langueMaternelle, 'ar');
      expect(f.parcours.publics, <String>['14_17']);
      expect(f.parcours.debutants, 'oui');
      expect(f.parcours.vide, isFalse);
    });

    test('bio_ecrite faux : aucune bio, la fiche dit l academie', () {
      final FicheEnseignantVitrine f = FicheEnseignantVitrine.depuisJson(
        const <String, Object?>{
          'id': 'p1',
          'prenom': 'Sahura',
          'mot': 'x',
          'bio_ecrite': false,
        },
      );
      expect(f.bioEcrite, isFalse);
      expect(f.bio, isNull);
    });

    test(
      'serveur d avant H21 (sans bio_ecrite) : un mot present est une bio',
      () {
        final FicheEnseignantVitrine avec = FicheEnseignantVitrine.depuisJson(
          const <String, Object?>{
            'id': 'p1',
            'prenom': 'Sahura',
            'mot': 'Ma bio.',
          },
        );
        expect(avec.bio, 'Ma bio.');
        final FicheEnseignantVitrine sans = FicheEnseignantVitrine.depuisJson(
          const <String, Object?>{'id': 'p1', 'prenom': 'Sahura'},
        );
        expect(sans.bio, isNull);
      },
    );
  });

  group('Le lieu du pays', () {
    test('francais : au, en, aux, a, par code ISO', () {
      final Map<String, String> attendus = <String, String>{
        'NG': 'au Nigéria',
        'GN': 'en Guinée',
        'FR': 'en France',
        'US': 'aux États-Unis',
        'AE': 'aux Émirats arabes unis',
        'MU': 'à Maurice',
        'MA': 'au Maroc',
        'SN': 'au Sénégal',
        'ML': 'au Mali',
        'CI': "en Côte d'Ivoire",
        'IR': 'en Iran',
        'GB': 'au Royaume-Uni',
        'KM': 'aux Comores',
        'SG': 'à Singapour',
        'BB': 'à la Barbade',
        'IM': "à l'Île de Man",
        'TD': 'au Tchad',
        'DZ': 'en Algérie',
      };
      for (final MapEntry<String, String> e in attendus.entries) {
        expect(lieuDuPays(e.key), e.value, reason: e.key);
      }
      expect(lieuDuPays('XX'), isNull);
      expect(lieuDuPays(null), isNull);
    });

    test('la table : chaque code a une seule forme', () {
      expect(formeLieuFrancaise('ng'), FormeLieu.au);
      expect(formeLieuFrancaise('PW'), FormeLieu.aux);
      expect(formeLieuAnglaise('GM'), FormeLieu.aux);
      expect(formeLieuAnglaise('NG'), FormeLieu.en);
    });

    test(
      'anglais : « in », et « in the » quand le nom prend l article',
      () async {
        await LocaleSettings.setLocale(AppLocale.en);
        expect(lieuDuPays('NG'), 'in Nigeria');
        expect(lieuDuPays('US'), 'in the United States');
        expect(lieuDuPays('GB'), 'in the United Kingdom');
        expect(lieuDuPays('GM'), 'in the Gambia');
        expect(lieuDuPays('MU'), 'in Mauritius');
      },
    );

    test('arabe : « في » pour tous', () async {
      await LocaleSettings.setLocale(AppLocale.ar);
      expect(lieuDuPays('NG'), 'في \u2068نيجيريا\u2069');
      expect(lieuDuPays('US'), startsWith('في '));
    });
  });

  group('Le texte de l academie', () {
    test('Sahura : trois phrases, en francais exact', () {
      expect(
        texteAcademie(_sahura),
        "Je m'appelle ${isolerDonnee('Sahura')}. "
        "J'habite au Nigéria et j'enseigne le Coran à Rewayah Academy. "
        "Je parle arabe depuis l'enfance$_nb; en cours, j'explique en "
        'anglais, arabe et haoussa.',
      );
    });

    test('Ousmane : au Mali, bambara, francais et bambara', () {
      expect(
        texteAcademie(_ousmane),
        "Je m'appelle ${isolerDonnee('Ousmane')}. "
        "J'habite au Mali et j'enseigne le Coran à Rewayah Academy. "
        "Je parle bambara depuis l'enfance$_nb; en cours, j'explique en "
        'français et bambara.',
      );
    });

    test('sans pays ni langue : le prenom et l academie', () {
      expect(
        texteAcademie(_idriss),
        "Je m'appelle ${isolerDonnee('Idriss')}. "
        "J'enseigne le Coran à Rewayah Academy.",
      );
    });

    test('sans langue maternelle : « En cours, j explique en ... »', () {
      const FicheEnseignantVitrine f = FicheEnseignantVitrine(
        personne: EnseignantVitrine(
          id: 'x',
          prenom: 'Bilal',
          langues: <String>['francais', 'autre'],
        ),
        fuseau: 'Indian/Mauritius',
      );
      expect(
        texteAcademie(f),
        "Je m'appelle ${isolerDonnee('Bilal')}. "
        "J'habite à Maurice et j'enseigne le Coran à Rewayah Academy. "
        "En cours, j'explique en français.",
      );
    });

    test('« une autre langue » maternelle n est jamais nommee', () {
      const FicheEnseignantVitrine f = FicheEnseignantVitrine(
        personne: EnseignantVitrine(id: 'x', prenom: 'Bilal'),
        parcours: ParcoursDeclare(langueMaternelle: 'autre'),
      );
      expect(texteAcademie(f), isNot(contains('autre')));
      expect(texteAcademie(f), isNot(contains("depuis l'enfance")));
    });

    test('en anglais et en arabe', () async {
      await LocaleSettings.setLocale(AppLocale.en);
      expect(
        texteAcademie(_sahura),
        'My name is ${isolerDonnee('Sahura')}. '
        'I live in Nigeria and teach the Quran at Rewayah Academy. '
        'I have spoken Arabic since childhood; in class, I explain in '
        'English, Arabic and Hausa.',
      );
      await LocaleSettings.setLocale(AppLocale.ar);
      final String ar = texteAcademie(_sahura);
      expect(ar, startsWith('اسمي '));
      expect(ar, contains('في \u2068نيجيريا\u2069'));
      expect(ar, contains('العربية'));
    });
  });

  group('Le nom affiche', () {
    test('un prenom en ecriture arabe garde l initiale apres lui', () async {
      expect(
        nomVitrine(_aicha.personne),
        '\u2066${isolerSens('عائشة')} M.\u2069',
      );
      // Un prenom en lettres latines : rien ne change.
      expect(nomVitrine(_sahura.personne), isolerSens('Sahura B.'));
      expect(nomVitrine(_idriss.personne), isolerSens('Idriss'));
      // En arabe, le nom entier suit son premier caractere, comme avant.
      await LocaleSettings.setLocale(AppLocale.ar);
      expect(nomVitrine(_aicha.personne), isolerSens('عائشة M.'));
    });
  });

  group('Les lignes : rien de negatif', () {
    test('memorisation', () {
      expect(memorisationEnLigne('coran_entier'), 'Tout le Coran');
      expect(memorisationEnLigne('juz_5'), '5 juz');
      expect(memorisationEnLigne('moins_10_juz'), 'Moins de 10 juz');
      expect(memorisationEnLigne('de_10_a_29_juz'), 'De 10 à 29 juz');
      expect(memorisationEnLigne('aucune'), isNull);
      expect(memorisationEnLigne(null), isNull);
    });

    test('tajwid, ijaza, debutants', () {
      expect(
        tajwidEnLigne('tajwid_enseigne'),
        "Je l'applique et je sais l'enseigner",
      );
      expect(tajwidEnLigne('tajwid_applique'), "Je l'applique");
      expect(tajwidEnLigne('lecture_sans_regles_tajwid'), isNull);
      expect(ijazaEnLigne('oui'), "J'en ai une");
      expect(ijazaEnLigne('non'), isNull);
      expect(ijazaEnLigne('pret_test'), isNull);
      expect(debutantsEnLigne('oui'), "J'en ai déjà eu");
      expect(debutantsEnLigne('non'), isNull);
    });

    test('les ages, simplement', () {
      expect(
        agesEnLigne(<String>['10_13', '14_17', 'adultes']),
        'Enfants à partir de 10 ans, adolescents et adultes',
      );
      expect(agesEnLigne(<String>['14_17']), 'Adolescents de 14 à 17 ans');
      expect(
        agesEnLigne(<String>['6_9', 'adultes']),
        'Enfants de 6 à 9 ans et adultes',
      );
      expect(
        agesEnLigne(<String>['6_9', '10_13', '14_17', 'adultes']),
        'Enfants à partir de 6 ans, adolescents et adultes',
      );
      expect(
        agesEnLigne(<String>['6_9', '14_17']),
        'Enfants de 6 à 9 ans et adolescents de 14 à 17 ans',
      );
      expect(agesEnLigne(<String>['6_9', '10_13']), 'Enfants de 6 à 13 ans');
      expect(agesEnLigne(<String>['inconnu']), isNull);
      expect(agesEnLigne(const <String>[]), isNull);
    });

    test('les riwayat, dans l ordre des dix lecteurs', () {
      final List<LigneRiwaya> l = riwayatEnTable(_sahura.parcours.riwayat);
      expect(l.map((LigneRiwaya r) => r.riwaya), <String>[
        'Warsh',
        'As-Susi',
        'Hafs',
        'Khalaf',
      ]);
      expect(l.map((LigneRiwaya r) => r.lecteur), <String>[
        "l'imam Nafi",
        "l'imam Abu Amr",
        "l'imam Asim",
        "l'imam Hamza",
      ]);
      expect(riwayatEnTable(<String>['autre', 'inconnue']), isEmpty);
      expect(
        riwayatEnTable(<String>['ad_duri_abi_amr']).single.riwaya,
        'Ad-Duri',
      );
    });
  });

  group('La fiche', () {
    testWidgets('une femme, quatre riwayat : la maquette B', (
      WidgetTester tester,
    ) async {
      await _monter(tester, 'ens-sahura');
      final f = t.nosEnseignants.fiche;
      expect(find.text(t.nosEnseignants.statut.academieF), findsOneWidget);
      expect(find.text(f.salutation), findsOneWidget);
      expect(find.text(texteAcademie(_sahura)), findsOneWidget);
      // Qui je suis.
      expect(find.text(f.quiJeSuis), findsOneWidget);
      expect(find.byKey(FicheEnseignantVitrinePage.clePays), findsOneWidget);
      expect(find.text('Nigéria'), findsOneWidget);
      expect(find.byKey(PaysEnseignant.drapeauKey), findsOneWidget);
      expect(find.text('Arabe'), findsOneWidget);
      expect(find.text('Anglais, arabe, haoussa'), findsOneWidget);
      // Le Coran.
      expect(find.text('Tout le Coran'), findsOneWidget);
      expect(find.text("Je l'applique et je sais l'enseigner"), findsOneWidget);
      expect(find.text("J'en ai une"), findsOneWidget);
      // Les riwayat, puis la note.
      expect(find.text(f.riwayat.titre), findsOneWidget);
      for (final String r in <String>['Warsh', 'As-Susi', 'Hafs', 'Khalaf']) {
        expect(find.text(r), findsOneWidget);
      }
      expect(find.text(f.riwayat.note), findsOneWidget);
      final double warsh = tester.getTopLeft(find.text('Warsh')).dy;
      final double hafs = tester.getTopLeft(find.text('Hafs')).dy;
      expect(warsh, lessThan(hafs));
      // Mes eleves.
      expect(find.text('Adolescents de 14 à 17 ans'), findsOneWidget);
      expect(find.text("J'en ai déjà eu"), findsOneWidget);
      // Le pied, au feminin.
      expect(
        find.text(
          "Présentation écrite par l'académie à partir de ses réponses, "
          "quand elle a rejoint l'académie.",
        ),
        findsOneWidget,
      );
      // Rien de sensible.
      expect(find.textContaining('Bakare'), findsNothing);
      verifierUnSeulBoutonPlein(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('un homme, Hafs seul : les « non » n ont pas de ligne', (
      WidgetTester tester,
    ) async {
      await _monter(tester, 'ens-ousmane');
      final f = t.nosEnseignants.fiche;
      expect(find.text(t.nosEnseignants.statut.academie), findsOneWidget);
      expect(find.text('Mali'), findsOneWidget);
      expect(find.text('Bambara'), findsOneWidget);
      expect(find.text('Français, bambara'), findsOneWidget);
      expect(find.text('5 juz'), findsOneWidget);
      expect(find.text(f.tajwid), findsNothing);
      expect(find.text(f.ijaza), findsNothing);
      expect(find.text(f.debutants), findsNothing);
      expect(find.text('Hafs'), findsOneWidget);
      expect(find.text("l'imam Asim"), findsOneWidget);
      expect(find.text('Enfants de 6 à 9 ans et adultes'), findsOneWidget);
      expect(
        find.text(
          "Présentation écrite par l'académie à partir de ses réponses, "
          "quand il a rejoint l'académie.",
        ),
        findsOneWidget,
      );
    });

    testWidgets('un prenom en ecriture arabe, avec sa bio', (
      WidgetTester tester,
    ) async {
      await _monter(tester, 'ens-aicha');
      final f = t.nosEnseignants.fiche;
      expect(find.byType(TexteToutLire), findsOneWidget);
      expect(find.text(isolerDonnee(_bioAicha)), findsOneWidget);
      // Avec une bio, le texte de l'academie n'est pas montre.
      expect(find.textContaining("Je m'appelle"), findsNothing);
      expect(find.text('Émirats arabes unis'), findsOneWidget);
      expect(find.text('De 10 à 29 juz'), findsOneWidget);
      expect(find.text("Je l'applique"), findsOneWidget);
      expect(
        find.text('Enfants à partir de 10 ans, adolescents et adultes'),
        findsOneWidget,
      );
      // Qalun avant Warsh : l'ordre des lecteurs, pas celui de la reponse.
      expect(
        tester.getTopLeft(find.text('Qalun')).dy,
        lessThan(tester.getTopLeft(find.text('Warsh')).dy),
      );
      expect(
        find.text(f.piedBioF(prenom: isolerDonnee('عائشة'))),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    // H24 (regle 7 du directeur, 18/12/2026) : quatre lignes, puis « Lire la
    // suite », qui ouvre la bio entiere ; plus « Tout lire » a trois lignes.
    testWidgets('une bio longue : quatre lignes, puis « Lire la suite »', (
      WidgetTester tester,
    ) async {
      final String longue = List<String>.filled(
        12,
        'Je transmets le Coran avec patience et rigueur.',
      ).join(' ');
      final _Port port = _PortBio(longue);
      await _monter(tester, 'ens-sahura', port: port);
      Text bio() => tester.widget<Text>(find.text(isolerDonnee(longue)));
      expect(find.byKey(TexteToutLire.cleLien), findsOneWidget);
      expect(bio().maxLines, 4);
      expect(find.text(t.commun.texteLong.lireLaSuite), findsOneWidget);
      expect(find.text(t.commun.texteLong.toutLire), findsNothing);
      await tester.tap(find.byKey(TexteToutLire.cleLien));
      await stabiliser(tester);
      expect(bio().maxLines, isNull);
      expect(find.text(t.commun.texteLong.reduire), findsOneWidget);
      expect(
        find.text(
          t.nosEnseignants.fiche.piedBioF(prenom: isolerDonnee('Sahura')),
        ),
        findsOneWidget,
      );
    });

    testWidgets('une personne sans reponse : son prenom et l academie', (
      WidgetTester tester,
    ) async {
      await _monter(tester, 'ens-idriss');
      expect(find.text(texteAcademie(_idriss)), findsOneWidget);
      expect(find.byKey(FicheEnseignantVitrinePage.cleQuiJeSuis), findsNothing);
      expect(find.byKey(FicheEnseignantVitrinePage.cleCoran), findsNothing);
      expect(find.byKey(FicheEnseignantVitrinePage.cleRiwayat), findsNothing);
      expect(find.byKey(FicheEnseignantVitrinePage.cleEleves), findsNothing);
      expect(find.byKey(FicheEnseignantVitrinePage.clePied), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('l enseignant ouvre sa propre fiche', (
      WidgetTester tester,
    ) async {
      final _Port port = _Port();
      await _monter(
        tester,
        'ens-ousmane',
        port: port,
        role: AppRole.teacher,
        profileId: 'ens-ousmane',
      );
      expect(port.lues, <String>['ens-ousmane']);
      expect(find.text(texteAcademie(_ousmane)), findsOneWidget);
    });

    testWidgets('l enseignant n ouvre pas la fiche d un collegue', (
      WidgetTester tester,
    ) async {
      final _Port port = _Port();
      await _monter(
        tester,
        'ens-sahura',
        port: port,
        role: AppRole.teacher,
        profileId: 'ens-ousmane',
      );
      expect(port.lues, isEmpty);
      expect(find.text(t.nosEnseignants.indisponible), findsOneWidget);
    });

    for (final (String nom, double largeur, double echelle)
        in <(String, double, double)>[
          ('320 px, texte x2', 320, 2),
          ('1440 px', 1440, 1),
        ]) {
      testWidgets('$nom : aucun debordement, aucun mot coupe', (
        WidgetTester tester,
      ) async {
        fixerVueCapture(tester, Size(largeur, 4000), 1);
        await tester.pumpWidget(
          hote(
            MediaQuery(
              data: MediaQueryData(
                size: Size(largeur, 4000),
                textScaler: TextScaler.linear(echelle),
              ),
              child: FicheEnseignantVitrinePage(
                id: 'ens-sahura',
                onRetour: () {},
              ),
            ),
            surcharges: _surcharges(_Port()),
          ),
        );
        await stabiliser(tester);
        expect(tester.takeException(), isNull);
        verifierEcranSansMotCoupe(tester);
      });
    }
  });

  // Les captures du lot : 412, 1280 et 1440, vraies polices. Jamais sans
  // CAPTURE_DIR (CAPTURE_DIR=docs/current/captures/E2E/H21).
  group('Capture : H21 (fiche)', skip: sautSansCapture, () {
    for (final (String nom, String id) in <(String, String)>[
      ('1-femme-quatre-riwayat', 'ens-sahura'),
      ('2-homme-hafs-seul', 'ens-ousmane'),
      ('3-prenom-arabe-avec-bio', 'ens-aicha'),
      ('4-sans-reponse', 'ens-idriss'),
    ]) {
      for (final (double largeur, double hauteur) in <(double, double)>[
        (412, 1900),
        (1280, 1500),
        (1440, 1500),
      ]) {
        testWidgets('fiche-$nom-${largeur.toInt()}', (
          WidgetTester tester,
        ) async {
          masquerRubanDebug();
          fixerVueCapture(tester, Size(largeur, hauteur), 1);
          await tester.pumpWidget(
            hoteCapture(
              FicheEnseignantVitrinePage(id: id, onRetour: () {}),
              surcharges: _surcharges(_Port()),
            ),
          );
          await stabiliser(tester);
          await tester.runAsync(() async {
            for (final Element e in find.byType(Image).evaluate()) {
              await precacheImage((e.widget as Image).image, e);
            }
          });
          await tester.pump();
          expect(tester.takeException(), isNull);
          debugPrint(
            'PNG ${await capturerVue(tester, 'fiche-$nom-${largeur.toInt()}')}',
          );
        });
      }
    }
    testWidgets('fiche-1-femme-quatre-riwayat-412-arabe', (
      WidgetTester tester,
    ) async {
      masquerRubanDebug();
      await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
      addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
      fixerVueCapture(tester, const Size(412, 1900), 1);
      await tester.pumpWidget(
        hoteCapture(
          const FicheEnseignantVitrinePage(id: 'ens-sahura'),
          surcharges: _surcharges(_Port()),
          themeMode: ThemeMode.dark,
        ),
      );
      await stabiliser(tester);
      expect(tester.takeException(), isNull);
      debugPrint(
        'PNG ${await capturerVue(tester, 'fiche-1-femme-quatre-riwayat-412-arabe')}',
      );
    });
  });

  // Captures H24 (regle 7) : une bio longue, repliee a quatre lignes puis
  // « Lire la suite », a 390, 1280 et 1440, en francais et en arabe ; puis
  // depliee. Jamais sans CAPTURE_DIR :
  //   CAPTURE_DIR=docs/current/captures/E2E/h24-petits-defauts flutter test \
  //     --no-pub test/features/nos_enseignants/fiche_humaine_h21_test.dart \
  //     --plain-name h24
  group('Capture : h24 (bio en portion)', skip: sautSansCapture, () {
    const String longueFr =
        "Je m'appelle Sahura et j'enseigne le Coran depuis douze ans. J'ai "
        "appris la lecture avec ma mère, puis j'ai mémorisé le Coran auprès "
        "d'une enseignante de mon quartier. Avec les enfants, je commence "
        'toujours par les lettres, une à une, avec patience. Avec les '
        "adultes, je prends le temps d'expliquer chaque règle du tajwid avant "
        "de la faire appliquer. J'aime voir un élève lire seul sa première "
        'sourate. Je demande à chacun de réviser un peu chaque jour, même '
        'cinq minutes : la régularité compte plus que la durée.';
    const String longueAr =
        'اسمي سهورة وأعلّم القرآن منذ اثني عشر عامًا. تعلّمت القراءة مع '
        'أمي، ثم حفظت القرآن عند معلّمة في حيّنا. مع الصغار أبدأ دائمًا '
        'بالحروف، حرفًا حرفًا، بصبر. ومع الكبار أشرح كل حكم من أحكام '
        'التجويد قبل تطبيقه. أحب أن أرى الطالب يقرأ أول سورة وحده. وأطلب من '
        'كل واحد أن يراجع قليلًا كل يوم، ولو خمس دقائق: المواظبة أهم من '
        'طول الوقت. وفي كل حصة أستمع إلى كل طالب، وأصحّح له بلطف، وأكتب '
        'له ما يراجعه حتى الحصة القادمة. وأحرص على أن يفهم الطالب معنى ما '
        'يقرأ، لأن الفهم يعين على الحفظ ويقرّب القلب من كلام الله. وأحب أن '
        'أتواصل مع الأهل كل شهر لأخبرهم أين وصل أبناؤهم وما الخطوة التالية.';
    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      for (final double largeur in <double>[390, 1280, 1440]) {
        for (final bool ouverte in <bool>[false, true]) {
          final String nom =
              'h24_bio_${ouverte ? 'ouverte' : 'portion'}_'
              '${langue.languageCode}_${largeur.toInt()}';
          testWidgets(nom, (WidgetTester tester) async {
            masquerRubanDebug();
            await tester.runAsync(() => LocaleSettings.setLocale(langue));
            addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
            fixerVueCapture(
              tester,
              Size(largeur, largeur < 600 ? 1700 : 1300),
              1,
            );
            await tester.pumpWidget(
              hoteCapture(
                FicheEnseignantVitrinePage(id: 'ens-sahura', onRetour: () {}),
                surcharges: _surcharges(
                  _PortBio(langue == AppLocale.ar ? longueAr : longueFr),
                ),
              ),
            );
            await stabiliser(tester);
            expect(find.byKey(TexteToutLire.cleLien), findsOneWidget);
            if (ouverte) {
              await tester.ensureVisible(find.byKey(TexteToutLire.cleLien));
              await stabiliser(tester);
              await tester.tap(find.byKey(TexteToutLire.cleLien));
              await stabiliser(tester);
              await tester.drag(
                find.byType(Scrollable).first,
                const Offset(0, 4000),
              );
              await stabiliser(tester);
            }
            expect(tester.takeException(), isNull);
            debugPrint('PNG ${await capturerVue(tester, nom)}');
          });
        }
      }
    }
  });
}

/// Sahura, avec une longue bio ecrite par elle.
class _PortBio extends _Port {
  _PortBio(this.bio);
  final String bio;

  @override
  Future<FicheEnseignantVitrine?> fiche(String id) async =>
      FicheEnseignantVitrine(
        personne: _sahura.personne,
        fuseau: _sahura.fuseau,
        mot: bio,
        bioEcrite: true,
        parcours: _sahura.parcours,
      );
}
